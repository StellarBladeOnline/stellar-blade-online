#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Blend a curated body's skin maps across its UV seams and soften its spine groove, so no seam line shows.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/skinseam.py --
  <body.fbx> <map folder> <out.fbx> [--groove] [--detail <detail slot N .png> [--detail-shape]
  [--detail-colour <detail slot A .png>]]
The map folder holds the skin slot's maps (MAPS: base colour, ORSS, normal). Writes <out.fbx>, <out.fbx without
extension>.json (the numbers below) and the changed maps in <out folder>/tex/. OG_SBFBX must point at the Stellar
Blade FBX exporter fork (see bake.py). The body is Eve's curated body or a body built from it (Raven's after neck.py).

Groove (--groove). The shared body's spine groove is a V: one midline vertex, the normals turn 18 to 26 degrees each
side within 4 to 8 mm of it (GROOVE_Z_M up the back). A glossy highlight on the back ends on that V as a hard
vertical line. The back's vertices within GROOVE_HALF_M of the midline move along their normals so the surface bends
as little as it can (soften_groove), faded out C1 over GROOVE_FADE_M at both ends and towards GROOVE_HALF_M. Their
corner normals and those of their neighbours become the new surface's own normals (the back's normals are the
surface's: 0.07 degrees median off). The run fails if a vertex moves more than GROOVE_MAX_M.
Seams. Each UV seam edge of the skin slot (one 3D edge, two UV edges) reads each map SEAM_IN_PX texels inside both
of its faces every SEAM_STEP_M (normal maps as world vectors in the exported mesh's MikkTSpace frames, as Unreal
builds them on import). Both sides take the mean of the two at the seam: the difference (a straight line along the
edge, fitted, so the skin's own pore detail is not copied over; its ends shared with the edges meeting there) goes
into each island from its nearest seam segment, full at the edge and gone SEAM_FEATHER_M in (smoothstep). A texel
past the seam line or more than 1.5 SEAM_FEATHER_M from the edge on the body (another island packed close in UV)
keeps its value. SEAM_PASSES passes. Texels no triangle covers within DILATE_PX of a changed texel take its value
(mip and filter bleed). The run fails if the seam step left after the blend (per edge, from the mean of its reads
each side; p90) is over SEAM_LEFT of the step before.
Detail edge (--detail). The skin slot's edge with DETAIL_SLOT (the hips and groin piece with its own maps): at the
top of the gluteal cleft the two normal maps differ by over 20 degrees. Eve's detail normal map is flat at its island
edge, so a skin side that goes all the way to it turns over 4 mm and still draws the piece's outline. Both sides meet
half way (pair_blend): the detail map's edge takes half the skin's shape normals and the skin half the detail's, each
over SEAM_FEATHER_M, so the step turns over 8 mm. The detail normal map is written as the character's own copy into
<out folder>/tex/ (Eve's stays as it is). The colour and ORSS steps there are under 4/255 (p90; Raven's colour 1.16,
a two-sided blend leaves 0.77 of texel noise). The ORSS step (3.9) is left: carried over in a test it changed no low
light still of the cleft. The run fails if the normal step's p90 is left over SEAM_LEFT of the step before.
Detail shape (--detail-shape, with --detail). The skin map is kept. The detail map takes the skin's shape normals at
the shared edge (detail_shape): Eve's detail map turns up to 17 degrees off in the first 8 to 10 texels of its island
(a thin outline at the top of the gluteal cleft), and a half way blend spreads that into a soft band. The rim texels
(SHAPE_RIM_PX) of the detail faces along the edge take the value of the texels inside them. The world normal
difference of the two maps along the edge (read SEAM_IN_PX texels into both faces, the detail side after the rim
repair) is solved smooth (harmonic) over those faces cut into triangles SHAPE_STEP_M wide, faded out over
SHAPE_REACH_M (shape_field). On edges whose faces meet sharper than SHAPE_CREASE_DEG (the cleft's floor, 65 to 100
degrees) the difference is that of the maps' own turns off the corner normals, the skin's turned with the fold. With
--detail-colour <detail slot base colour .png> the detail slot's base colour map takes the skin's colour the same way
(no rim repair) and is written as the character's own copy too: the colour step along the cleft's floor drew a line in
a low light still (59 to 74 grey). The step gate above applies to both maps.
The helpers above main() need numpy only (tests/tools/closet_skinseam_test.py runs them without Blender).
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from neck import (_shift, cotan_laplacian, decode_normal, dilate, edge_paths, encode_normal, raster,  # noqa: E402
                  smoothstep, weld_normals, welded_mesh)

SLOT = "MI_Basebody_V02_F2"
DETAIL_SLOT = "MI_FitBase_Detail"  # the hips and groin skin piece with its own maps, sewn to the skin slot
MAPS = {"colour": "T_FitBase_Body_A.png", "orss": "T_FitBase_Body_ORSS.png", "normal": "T_FitBase_Body_N.png"}
CHANNELS = {"colour": 3, "orss": 4, "normal": 3}
# the spine groove of Eve's shared body (metres, rest pose): a V with one midline vertex from z 1.08 to 1.36. Below
# it the gluteal cleft starts (kept). Above it Raven's neck band begins (neck.py), Eve's neck is the PFR body's own
GROOVE_Z_M = (1.08, 1.36)
GROOVE_FADE_M = 0.03  # the move fades in and out over this much at both ends
GROOVE_HALF_M = 0.01  # vertices this close to the midline move, the move fades out from half of it
GROOVE_READ_M = 0.012  # the bending is read this far past the moving vertices
GROOVE_MAX_M = 0.004  # the run fails if a vertex moves more (a groove filled, not softened)
SEAM_STEP_M = 0.0003  # read every 0.3 mm along a seam edge (the body maps' texel)
SEAM_IN_PX = 1.5  # read this many texels inside each face (clear of the edge texels' filtering)
SEAM_FEATHER_M = 0.004  # the correction goes this far into each island
SEAM_PASSES = 3  # blend passes (see seam_blend)
SEAM_LEFT = 0.4  # seam step p90 after the blend over the step before: the run fails above it (Raven: 0.26 to 0.32)
DILATE_PX = 4
SHAPE_REACH_M = 0.012  # --detail-shape: the skin's shape normals carry this far into the detail piece
SHAPE_STEP_M = 0.001  # the detail faces near the edge are cut into triangles this small for the solve
SHAPE_READ_M = 0.001  # a boundary vertex takes the edge reads near it (Gaussian, this sigma)
# the rim texels of the solved faces take the value of the texels inside it. Eve's detail normal map turns off in its
# first 8 to 10 texels (17 degrees at the edge): with 6 the rim kept a 5 degree step at the top of the cleft
SHAPE_RIM_PX = 10
# an edge whose two faces meet sharper is a crease of the body (the cleft's floor): the maps' own turns off the corner
# normals are matched there, not the world normals (they differ by the fold)
SHAPE_CREASE_DEG = 30.0


def soften_groove(P, T, z=GROOVE_Z_M, fade=GROOVE_FADE_M, half=GROOVE_HALF_M, read=GROOVE_READ_M):
    """Soften the back's midline groove of the body P, T (y = 0 the mirror plane, -x the back). Vertices facing back
    within half of the midline between z[0] and z[1] move along their normals by g y: g fades in over fade at both ends
    and out from half / 2 to half (smoothstep). y (free on every vertex with g > 0) minimises sum |L X|^2 / M over
    the moving vertices and the body read past them (L the cotangent Laplacian, M the vertex areas). y is solved
    without g: solved with g inside, y grows where g is small and the move ends in a ramp as steep as the groove.
    Returns the new P and the move per vertex (metres, along the outward normal)."""
    wid, Q, t, _ = welded_mesh(P, T)
    n = np.zeros_like(Q)
    n[wid] = weld_normals(P, T)
    back = n[:, 0] < -0.5
    near = np.nonzero(back & (Q[:, 2] > z[0] - read) & (Q[:, 2] < z[1] + read) & (np.abs(Q[:, 1]) < half + read))[0]
    loc = np.full(len(Q), -1)
    loc[near] = np.arange(len(near))
    tl = loc[t[(loc[t] >= 0).all(1)]]
    X, nX = Q[near], n[near]
    L, M = cotan_laplacian(X, tl)
    g = (smoothstep((X[:, 2] - z[0]) / fade) * (1 - smoothstep((X[:, 2] - (z[1] - fade)) / fade))
         * (1 - smoothstep((np.abs(X[:, 1]) - half / 2) / (half / 2))))
    free = np.nonzero(g > 0)[0]
    # rows read: the patch's vertices off its boundary (a boundary vertex's L row misses the faces outside)
    pe = np.sort(np.concatenate([tl[:, [0, 1]], tl[:, [1, 2]], tl[:, [2, 0]]]), 1)
    pu, pc = np.unique(pe, axis=0, return_counts=True)
    rows = np.isin(np.arange(len(X)), tl)
    rows[pu[pc == 1].ravel()] = False
    w = rows / np.maximum(M, 1e-18)
    LX = L @ X
    A = np.zeros((len(free), len(free)))
    b = np.zeros(len(free))
    for k in range(3):
        Ak = L[:, free] * nX[free, k][None, :]
        A += Ak.T @ (w[:, None] * Ak)
        b -= Ak.T @ (w * LX[:, k])
    y = np.linalg.solve(A + 1e-9 * np.median(np.diag(A)) * np.eye(len(free)), b)
    h = np.zeros(len(Q))
    h[near[free]] = g[free] * y
    return P + h[wid][:, None] * n[wid], h[wid]


def seam_edges(Tw, UV):
    """UV seams: edges of the welded triangles Tw (k, 3) whose two faces give them different UVs (UV (k, 3, 2)).
    Returns (f1, a1, b1, f2, a2, b2): the faces on each side and the corners of the edge's two ends in each, the
    ends in the same order on both sides."""
    E = np.concatenate([Tw[:, [0, 1]], Tw[:, [1, 2]], Tw[:, [2, 0]]])
    F = np.tile(np.arange(len(Tw)), 3)
    C = np.repeat([[0, 1], [1, 2], [2, 0]], len(Tw), 0)
    C = np.where((E[:, 0] > E[:, 1])[:, None], C[:, ::-1], C)
    key = np.sort(E, 1)
    o = np.lexsort((key[:, 1], key[:, 0]))
    key, F, C = key[o], F[o], C[o]
    i = np.nonzero((key[1:] == key[:-1]).all(1))[0]
    j = i + 1
    d = (np.abs(UV[F[i], C[i, 0]] - UV[F[j], C[j, 0]]).max(1) + np.abs(UV[F[i], C[i, 1]] - UV[F[j], C[j, 1]]).max(1))
    s = d > 1e-6
    i, j = i[s], j[s]
    return F[i], C[i, 0], C[i, 1], F[j], C[j, 0], C[j, 1]


def bilinear(img, uv):
    """img (h, w, c), rows bottom up, at UV points (n, 2), v up."""
    h, w = img.shape[:2]
    x, y = uv[:, 0] * w - 0.5, uv[:, 1] * h - 0.5
    x0 = np.clip(np.floor(x).astype(int), 0, w - 2)
    y0 = np.clip(np.floor(y).astype(int), 0, h - 2)
    fx, fy = np.clip(x - x0, 0, 1)[:, None], np.clip(y - y0, 0, 1)[:, None]
    return (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x0 + 1] * fx * (1 - fy) + img[y0 + 1, x0] * (1 - fx) * fy
            + img[y0 + 1, x0 + 1] * fx * fy)


def seam_reads(img, UV, X, seams, frames=None, step=SEAM_STEP_M, inset=SEAM_IN_PX):
    """Map values SEAM_IN_PX texels inside both faces of each seam edge, every step along it. UV, X (k, 3, 2 / 3):
    the triangles' corner UVs and positions. frames: (t, b, n) corner frames (k, 3, 3) each for a normal map (values
    are then world vectors). Returns per side the edge index, the place along it (0 to 1), UV, values."""
    h, w = img.shape[:2]
    f1, a1, b1, f2, a2, b2 = seams
    ln = np.linalg.norm(X[f1, b1] - X[f1, a1], axis=1)
    cnt = np.maximum(2, np.ceil(ln / step).astype(int))
    e = np.repeat(np.arange(len(f1)), cnt)
    t = (np.concatenate([np.arange(c) for c in cnt]) + 0.5) / np.repeat(cnt, cnt)
    out = []
    for f, a, b in ((f1, a1, b1), (f2, a2, b2)):
        f, a, b = f[e], a[e], b[e]
        u = UV[f, a] * (1 - t)[:, None] + UV[f, b] * t[:, None]
        c = UV[f].mean(1)
        dp = (c - u) * [w, h]
        uin = u + (c - u) * (inset / np.maximum(np.linalg.norm(dp, axis=1), 1e-9))[:, None]
        v = bilinear(img, uin)
        if frames is not None:
            fr = [x[f, a] * (1 - t)[:, None] + x[f, b] * t[:, None] for x in frames]
            tn = decode_normal(v[:, :3])
            v = tn[:, :1] * fr[0] + tn[:, 1:2] * fr[1] + tn[:, 2:3] * fr[2]
            v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)
        out.append((e, t, u, v, f, a, b))
    return out


def seam_step(reads, normal):
    """Per seam edge the step across it, from the mean of its reads on each side (the skin's own detail averages
    out): degrees between the mean world normals, else the largest channel difference (0 to 1)."""
    e = reads[0][0]
    k = np.maximum(np.bincount(e), 1)
    m1, m2 = (np.stack([np.bincount(e, r[3][:, c]) / k for c in range(r[3].shape[1])], 1) for r in reads)
    if normal:
        m1 /= np.maximum(np.linalg.norm(m1, axis=1, keepdims=True), 1e-12)
        m2 /= np.maximum(np.linalg.norm(m2, axis=1, keepdims=True), 1e-12)
        return np.degrees(np.arccos(np.clip((m1 * m2).sum(1), -1, 1)))
    return np.abs(m1 - m2).max(1)


def cross_edges(Tw, slot, a, b):
    """Edges between a face of slot a and a face of slot b (welded triangles Tw, slot per face). Returns (f1, a1, b1,
    f2, a2, b2) as seam_edges does, the slot a face first."""
    E = np.concatenate([Tw[:, [0, 1]], Tw[:, [1, 2]], Tw[:, [2, 0]]])
    F = np.tile(np.arange(len(Tw)), 3)
    C = np.repeat([[0, 1], [1, 2], [2, 0]], len(Tw), 0)
    C = np.where((E[:, 0] > E[:, 1])[:, None], C[:, ::-1], C)
    key = np.sort(E, 1)
    o = np.lexsort((key[:, 1], key[:, 0]))
    key, F, C = key[o], F[o], C[o]
    i = np.nonzero((key[1:] == key[:-1]).all(1))[0]
    j = i + 1
    swap = slot[F[i]] != a
    i, j = np.where(swap, j, i), np.where(swap, i, j)
    s = (slot[F[i]] == a) & (slot[F[j]] == b)
    i, j = i[s], j[s]
    return F[i], C[i, 0], C[i, 1], F[j], C[j, 0], C[j, 1]


def seam_blend(img, UV, X, seams, used, frames=None, feather=SEAM_FEATHER_M, passes=None, pos=None, other=None):
    """img (h, w, c, rows bottom up) with both sides of each seam edge taking the mean of the two at the seam. UV, X:
    the slot's triangles' corner UVs and positions; seams from seam_edges; used (h, w): texels a triangle of the slot
    covers; frames: (t, b, n) corner frames for a normal map (tangent x, y change); pos (h, w, 3): the body point of
    each used texel (texels farther than 1.5 feather from the edge on the body are not changed). Texels past the
    seam line from the edge's face are not changed. The correction is fitted along each edge as a straight line, its ends averaged with the edges meeting there (one value per seam vertex, so the
    correction runs on along the seam). Each texel takes the correction of its nearest seam segment, full at the
    edge, gone feather in. other (h, w, c): the second side's map, for a seam between two slots with their own maps
    (cross_edges): then only the first side changes, it takes the second side's value at the seam. Returns the new map
    and the texels changed."""
    if passes is None:
        passes = SEAM_PASSES
    if passes > 1:  # each pass re-reads the seam: shared seam vertices and UV scales that differ across a seam
        n = 0       # leave part of a step, the next pass takes most of what is left
        for _ in range(passes):
            img, k = seam_blend(img, UV, X, seams, used, frames, feather, 1, pos, other)
            n = max(n, k)
        return img, n
    h, w = img.shape[:2]
    normal = frames is not None
    reads = seam_reads(img, UV, X, seams, frames)
    if other is not None:  # the second side reads its own map and keeps it: the first side goes all the way to it
        reads = [reads[0]]
        mid = seam_reads(other, UV, X, seams, frames)[1][3].copy()
    else:
        mid = reads[0][3] + reads[1][3]
    if normal:
        mid /= np.maximum(np.linalg.norm(mid, axis=1, keepdims=True), 1e-12)
    elif other is None:
        mid /= 2
    e1, e2 = UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0]
    uv_area = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) * w * h  # texels^2 (np.cross wants 3D in numpy 2)
    tx = np.sqrt(np.median(np.linalg.norm(np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]), axis=1)
                           / np.maximum(uv_area, 1e-18)))
    fpx = feather / tx  # the feather in texels
    nc = 2 if normal else img.shape[2]
    best = np.full((h, w), np.inf)
    cbest = np.zeros((h, w, nc))
    for e, t, u, v, f, a, b in reads:
        if normal:  # the mean world normal in this side's frame at the read point, against its own tangent x, y
            fr = [x[f, a] * (1 - t)[:, None] + x[f, b] * t[:, None] for x in frames]
            own = np.c_[(v * fr[0]).sum(1), (v * fr[1]).sum(1)]
            corr = np.c_[(mid * fr[0]).sum(1), (mid * fr[1]).sum(1)] - own
        else:
            corr = mid - v
        # a straight line along each edge: c0 + c1 t (least squares per edge, per channel)
        k = np.bincount(e, minlength=len(seams[0])).astype(float)
        st, stt = np.bincount(e, t, len(k)), np.bincount(e, t * t, len(k))
        det = np.maximum(k * stt - st * st, 1e-12)
        c0, c1 = np.zeros((len(k), nc)), np.zeros((len(k), nc))
        for ch in range(nc):
            sc, stc = np.bincount(e, corr[:, ch], len(k)), np.bincount(e, t * corr[:, ch], len(k))
            c1[:, ch] = (k * stc - st * sc) / det
            c0[:, ch] = (sc - c1[:, ch] * st) / np.maximum(k, 1)
        # one value per seam vertex of this side (edges meeting there agree), the edge runs straight between its two
        ea = np.unique(e)
        fe, ae, be = f[np.searchsorted(e, ea)], a[np.searchsorted(e, ea)], b[np.searchsorted(e, ea)]
        ua, ub = UV[fe, ae], UV[fe, be]
        pa, pb = X[fe, ae], X[fe, be]
        cen = UV[fe].mean(1) * [w, h]
        keys, inv = np.unique(np.round(np.r_[ua, ub] * 1e6).astype(np.int64), axis=0, return_inverse=True)
        inv = inv.ravel()
        vc = np.zeros((len(keys), nc))
        np.add.at(vc, inv, np.r_[c0[ea], c0[ea] + c1[ea]])
        vc /= np.bincount(inv, minlength=len(keys))[:, None]
        ca, cb = vc[inv[:len(ea)]], vc[inv[len(ea):]]
        # each texel of the slot takes the correction of the nearest seam segment, by its distance to it
        for q0, q1, xa, xb, p0, p1, cc in zip(ua * [w, h], ub * [w, h], ca, cb, pa, pb, cen):
            x0, x1 = int(max(min(q0[0], q1[0]) - fpx - 1, 0)), int(min(max(q0[0], q1[0]) + fpx + 2, w))
            y0, y1 = int(max(min(q0[1], q1[1]) - fpx - 1, 0)), int(min(max(q0[1], q1[1]) + fpx + 2, h))
            if x1 <= x0 or y1 <= y0:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            dq = q1 - q0
            sp = np.clip(((gx - q0[0]) * dq[0] + (gy - q0[1]) * dq[1]) / max(dq @ dq, 1e-12), 0, 1)
            dist = np.hypot(gx - q0[0] - sp * dq[0], gy - q0[1] - sp * dq[1])
            nin = np.array([-dq[1], dq[0]]) / max(np.hypot(*dq), 1e-12)  # towards this side's face
            nin = nin if (cc - q0) @ nin > 0 else -nin
            side = (gx - q0[0]) * nin[0] + (gy - q0[1]) * nin[1] > -0.5  # the island past a near seam is the other side
            upd = (dist < best[y0:y1, x0:x1]) & used[y0:y1, x0:x1] & side
            if pos is not None:  # and near the edge on the body: another island packed close in UV is not this side
                q3 = p0 + sp[..., None] * (p1 - p0)
                upd &= np.linalg.norm(pos[y0:y1, x0:x1] - q3, axis=2) < 1.5 * feather
            best[y0:y1, x0:x1][upd] = dist[upd]
            cbest[y0:y1, x0:x1][upd] = (xa + sp[upd][:, None] * (xb - xa))
    hit = best < fpx
    cor = cbest[hit] * (1 - smoothstep(best[hit] / fpx))[:, None]
    out = img.copy()
    if normal:
        xy = decode_normal(img[hit][:, :3])[:, :2] + cor
        out[hit, :3] = encode_normal(xy)
    else:
        out[hit] = np.clip(img[hit] + cor, 0, 1)
    done = hit.copy()
    dilate(out, done, used, DILATE_PX)
    return out, int(hit.sum())


def pair_blend(a, b, UV, X, cross, used_a, used_b, frames=None, pos_a=None, pos_b=None):
    """The seam between two slots with their own maps a and b (cross_edges, the slot a face first; used_a, used_b and
    pos_a, pos_b per map): both sides meet half way. b goes all the way to a's value at the seam (seam_blend with
    other), then half back to its own (a normal map's tangent x, y halved). Then a goes all the way to that half way b.
    Each side changes up to SEAM_FEATHER_M in from the seam, so the step turns over twice the feather. Returns the
    new a, the new b and the texels changed in each."""
    swap = cross[3:] + cross[:3]
    bf, nb = seam_blend(b, UV, X, swap, used_b, frames, pos=pos_b, other=a)
    if frames is None:
        bh = (b + bf) / 2
    else:
        bh = b.copy()
        k = (bf != b).any(-1)  # the texels the blend changed (the others stay byte for byte)
        bh[k, :3] = encode_normal((decode_normal(b[k, :3])[:, :2] + decode_normal(bf[k, :3])[:, :2]) / 2)
    an, na = seam_blend(a, UV, X, cross, used_a, frames, pos=pos_a, other=bh)
    return an, bh, na, nb


def raster_bary(uv, W, H):
    """Texels whose centres fall inside each UV triangle (uv (k, 3, 2), v up, row 0 at v = 0): rows, columns, the
    triangle and the barycentric weights there (neck.raster with the identity and the triangle's index as values)."""
    k = len(uv)
    vals = np.concatenate([np.broadcast_to(np.eye(3), (k, 3, 3)),
                           np.broadcast_to(np.arange(k, dtype=float)[:, None, None], (k, 3, 1))], 2)
    ys, xs, v = raster(uv, vals, W, H)
    return ys, xs, np.rint(v[:, 3]).astype(int), v[:, :3]


def sub_grid(n):
    """The vertices (i, j) of a triangle cut n times along each edge (barycentric (i/n, j/n, 1 - (i+j)/n)) and its
    n^2 small triangles, as indices into that list."""
    ij = np.array([(i, j) for i in range(n + 1) for j in range(n + 1 - i)])
    idx = {tuple(v): k for k, v in enumerate(ij)}
    tri = []
    for i in range(n):
        for j in range(n - i):
            tri.append((idx[i, j], idx[i + 1, j], idx[i, j + 1]))
            if i + j < n - 1:
                tri.append((idx[i + 1, j + 1], idx[i, j + 1], idx[i + 1, j]))
    return ij, np.array(tri), idx


def sub_weights(n, L):
    """Small-triangle vertex keys (i, j) and weights for barycentric points L (k, 3) of a triangle cut n times."""
    s = np.clip(L[:, :2], 0, 1) * n
    i0 = np.minimum(np.floor(s[:, 0]).astype(int), n - 1)
    j0 = np.minimum(np.floor(s[:, 1]).astype(int), n - 1 - i0)
    u, v = s[:, 0] - i0, s[:, 1] - j0
    up = (u + v > 1) & (i0 + j0 < n - 1)
    K = np.stack([np.c_[i0, j0], np.c_[i0 + 1, j0], np.c_[i0, j0 + 1]], 1)
    Wt = np.c_[1 - u - v, u, v]
    K[up] = np.stack([np.c_[i0 + 1, j0 + 1], np.c_[i0, j0 + 1], np.c_[i0 + 1, j0]], 1)[up]
    Wt[up] = np.c_[u + v - 1, 1 - u, 1 - v][up]
    Wt = np.clip(Wt, 0, None)
    return K, Wt / np.maximum(Wt.sum(1, keepdims=True), 1e-12)


def cotan_edges(X, t):
    """Sparse cotangent Laplacian of the triangles t over X: edge ends i, j and weights w (L[i, j] = L[j, i] = w)."""
    I, J, Wt = [], [], []
    for i, j, k in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        u, v = X[t[:, i]] - X[t[:, k]], X[t[:, j]] - X[t[:, k]]
        I.append(t[:, i])
        J.append(t[:, j])
        Wt.append((u * v).sum(1) / np.maximum(np.linalg.norm(np.cross(u, v), axis=1), 1e-18) / 2)
    I, J, Wt = np.concatenate(I), np.concatenate(J), np.concatenate(Wt)
    lo, hi = np.minimum(I, J), np.maximum(I, J)
    key = lo.astype(np.int64) * len(X) + hi
    u, inv = np.unique(key, return_inverse=True)
    w = np.bincount(inv.ravel(), Wt)
    return u // len(X), u % len(X), np.maximum(w, 1e-6)  # clamped positive: a harmonic solve with no overshoot


def harmonic(i, j, w, fixed, val, steps=5000, tol=1e-7):
    """Values on the free vertices with L x = 0 there (L from i, j, w), val on the fixed ones (PCG, Jacobi)."""
    n = len(val)
    free = ~fixed
    dg = np.bincount(i, w, n) + np.bincount(j, w, n)

    def Lx(x):
        y = np.zeros_like(x)
        d = (x[j] - x[i]) * w[:, None]
        np.add.at(y, i, d)
        np.add.at(y, j, -d)
        return y

    v0 = np.where(fixed[:, None], val, 0)
    b = -Lx(v0)[free]
    pre = 1 / np.maximum(dg[free], 1e-30)[:, None]
    x = np.zeros_like(b)

    def A(z):
        y = np.zeros_like(val)
        y[free] = z
        return Lx(y)[free]

    r = b - A(x)
    z = pre * r
    p = z.copy()
    rz = (r * z).sum(0)
    nb = np.sqrt((b ** 2).sum()) + 1e-30
    for it in range(steps):
        if np.sqrt((r ** 2).sum()) < tol * nb:
            break
        Ap = A(p)
        al = rz / np.where(np.abs((p * Ap).sum(0)) > 1e-300, (p * Ap).sum(0), 1e-300)
        x += al * p
        r -= al * Ap
        z = pre * r
        rz2 = (r * z).sum(0)
        p = z + rz2 / np.where(rz != 0, rz, 1e-300) * p
        rz = rz2
    else:
        if np.sqrt((r ** 2).sum()) >= tol * nb:
            raise ValueError(f"harmonic: no convergence in {steps} steps")
    out = v0.copy()
    out[free] = x
    return out, it


def components(n, i, j, rounds=200):
    """The connected parts of a graph of n vertices and edges (i, j): per vertex the smallest vertex index of its part
    (min label passing with pointer jumping). Raises if the labels do not settle in rounds."""
    lab = np.arange(n)
    for _ in range(rounds):
        l2 = lab.copy()
        np.minimum.at(l2, i, lab[j])
        np.minimum.at(l2, j, lab[i])
        l2 = l2[l2]
        if (l2 == lab).all():
            return lab
        lab = l2
    raise ValueError(f"components: the labels did not settle in {rounds} rounds")


def turn_onto(a, b, v):
    """v (n, 3) turned by the least rotation that takes the unit rows a onto the unit rows b."""
    k = np.cross(a, b)
    c = (a * b).sum(1, keepdims=True)
    return v * c + np.cross(k, v) + k * (k * v).sum(1, keepdims=True) / np.maximum(1 + c, 1e-9)


def shape_field(UV, X, cross, skin, det, frames, dsl, used_d, rim_px=SHAPE_RIM_PX, reach=SHAPE_REACH_M,
                step=SHAPE_STEP_M):
    """The offset that takes the detail map det to the skin map at their shared edge, solved smooth over the detail
    faces (dsl) and faded out over reach. First the rim texels (rim_px) of the detail faces near the edge take the
    value of the texels inside them (used_d: the texels a detail face covers; only the rim along the shared edge). Both maps are read SEAM_IN_PX texels in.
    frames (t, b, n): normal maps (the world normal offset, given back in each texel's tangent x, y); None: plain
    values. On edges whose two faces meet sharper than SHAPE_CREASE_DEG (a crease of the body, the cleft's floor) the
    offset matches the maps' own turns off the corner normals, the skin's turned onto the detail's corner normal.
    Returns the rim-repaired map, per detail texel rows, columns and the correction, and a report."""
    rs = seam_reads(skin, UV, X, cross, frames)[0]
    e, t = rs[0], rs[1]
    f1, a1, b1, f2, a2, b2 = cross
    fn = np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-18)
    crease = np.degrees(np.arccos(np.clip((fn[f1] * fn[f2]).sum(1), -1, 1))) > SHAPE_CREASE_DEG
    rp = X[f2[e], a2[e]] * (1 - t)[:, None] + X[f2[e], b2[e]] * t[:, None]  # read points on the edge
    rep = {"edges_crease": int(crease.sum()), "reads": int(len(rp))}
    # the detail faces near a read, cut into small triangles
    D = np.nonzero(dsl)[0]
    cen = X[D].mean(1)
    rad = np.linalg.norm(X[D] - cen[:, None], axis=2).max(1)
    dd = np.full(len(D), np.inf)
    for k in range(0, len(rp), 256):
        dd = np.minimum(dd, np.linalg.norm(cen[:, None] - rp[None, k:k + 256], axis=2).min(1))
    F = D[dd - rad < reach]
    h, w_ = det.shape[:2]
    ys, xs, ff, L = raster_bary(UV[F], w_, h)
    # the rim: texels of these faces closer than rim_px to their island's edge along the shared edge (not the island's
    # other edges) take the inner texels' value
    base = det.copy()
    inner = used_d.copy()
    for _ in range(rim_px):
        inner &= _shift(inner, 1, 0) & _shift(inner, -1, 0) & _shift(inner, 0, 1) & _shift(inner, 0, -1)
    reg = np.zeros(det.shape[:2], bool)
    reg[ys, xs] = True
    near = np.zeros_like(reg)
    u0, u1 = UV[f2, a2], UV[f2, b2]  # the shared edge in the detail map, sampled every quarter texel
    k = max(int(np.ceil(4 * np.abs((u1 - u0) * [w_, h]).max())), 1)
    q = (u0[:, None] + np.linspace(0, 1, k + 1)[None, :, None] * (u1 - u0)[:, None]).reshape(-1, 2)
    near[np.clip((q[:, 1] * h).astype(int), 0, h - 1), np.clip((q[:, 0] * w_).astype(int), 0, w_ - 1)] = True
    for _ in range(rim_px + 1):
        near |= _shift(near, 1, 0) | _shift(near, -1, 0) | _shift(near, 0, 1) | _shift(near, 0, -1)
    rim = reg & ~inner & near if rim_px else np.zeros_like(reg)
    dilate(base, ~rim & used_d, ~rim, rim_px + 2)
    rep["rim_texels"] = int(rim.sum())
    rd = seam_reads(base, UV, X, cross, frames)[1]
    rv = rs[3] - rd[3]
    if frames is not None and crease.any():
        c_ = crease[e]
        cn = [frames[2][f[e], a[e]] * (1 - t)[:, None] + frames[2][f[e], b[e]] * t[:, None]
              for f, a, b in ((f1, a1, b1), (f2, a2, b2))]
        cs, cd = (x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-12) for x in cn)
        rv[c_] = turn_onto(cs[c_], cd[c_], rs[3][c_] - cs[c_]) - (rd[3][c_] - cd[c_])
    mx = np.max([np.linalg.norm(X[F][:, q] - X[F][:, (q + 1) % 3], axis=1) for q in range(3)], 0)
    N = int(np.ceil(mx.max() / step)) if (mx > 2 * step).any() else 1
    nf = np.where(mx > 2 * step, N, 1)
    grids = {n: sub_grid(n) for n in set(nf.tolist())}
    P, tri, base_i = [], [], []
    off = 0
    for f, n in zip(F, nf):
        ij, tr, _ = grids[n]
        bc = np.c_[ij / n, 1 - ij.sum(1) / n]
        P.append(bc @ X[f])
        tri.append(tr + off)
        base_i.append(off)
        off += len(ij)
    P = np.concatenate(P)
    tri = np.concatenate(tri)
    key = np.round(P / 1e-7).astype(np.int64)
    _, wv = np.unique(key, axis=0, return_inverse=True)
    wv = wv.ravel()
    Q = np.zeros((wv.max() + 1, 3))
    Q[wv] = P
    tw = wv[tri]
    tw = tw[(tw[:, 0] != tw[:, 1]) & (tw[:, 1] != tw[:, 2]) & (tw[:, 2] != tw[:, 0])]
    # boundary: small-grid vertices on a cross edge, given the reads near them (Gaussian)
    on = np.zeros(len(Q), bool)
    for (f, a, b) in zip(f2, a2, b2):
        p0, p1 = X[f, a], X[f, b]
        dq = p1 - p0
        s_ = np.clip(((Q - p0) @ dq) / max(dq @ dq, 1e-18), 0, 1)
        on |= np.linalg.norm(Q - p0 - s_[:, None] * dq, axis=1) < 1e-6
    bi = np.nonzero(on)[0]
    val = np.zeros((len(Q), rv.shape[1]))
    fixed = np.zeros(len(Q), bool)
    sig = SHAPE_READ_M
    for k in range(0, len(bi), 256):
        q = bi[k:k + 256]
        d2 = ((Q[q][:, None] - rp[None]) ** 2).sum(2)
        wq = np.exp(-d2 / (2 * sig * sig)) * (d2 < (2.5 * sig) ** 2)
        sw = wq.sum(1)
        g = sw > 1e-3
        val[q[g]] = (wq[g] @ rv) / sw[g][:, None]
        fixed[q[g]] = True
    i, j, w = cotan_edges(Q, tw)
    # a part of the small mesh with no boundary value stays at 0
    lab = components(len(Q), i, j)
    has = np.zeros(len(Q), bool)
    has[np.unique(lab[fixed])] = True
    fixed |= ~has[lab]
    o, its = harmonic(i, j, w, fixed, val)
    E = np.c_[i, j]
    dist = edge_paths(Q, E, np.nonzero(on & fixed & has[lab])[0])
    o *= (1 - smoothstep(dist / reach))[:, None]
    # per texel: the small triangle it falls in, the offset there (a normal map's in the texel's tangent frame)
    cx = np.zeros((len(ys), 2 if frames is not None else rv.shape[1]))
    for n in grids:
        m = nf[ff] == n
        if not m.any():
            continue
        K, Wt = sub_weights(n, L[m])
        loc = K[..., 0] * (n + 1) - K[..., 0] * (K[..., 0] - 1) // 2 + K[..., 1]  # sub_grid's order
        g = wv[np.array(base_i)[ff[m]][:, None] + loc]
        ov = (o[g] * Wt[..., None]).sum(1)
        if frames is None:
            cx[m] = ov
            continue
        fr = [(L[m][:, :, None] * x[F[ff[m]]]).sum(1) for x in frames]
        cx[m] = np.c_[(ov * fr[0]).sum(1), (ov * fr[1]).sum(1)]
    on_max = float(np.linalg.norm(o, axis=1).max())
    rep.update({"faces": int(len(F)), "cut": N, "small_vertices": int(len(Q)), "boundary": int(fixed.sum()),
                "cg_steps": int(its), "offset_max": round(on_max, 4)})
    if frames is not None:
        rep["offset_deg_max"] = round(float(np.degrees(2 * np.arcsin(min(on_max / 2, 1)))), 2)
    return base, ys, xs, cx, rep


def detail_shape(det, UV, X, cross, skin, frames, dsl, used_d, rim_px=SHAPE_RIM_PX):
    """The detail map with the skin's shape normals (frames given) or values (frames None) carried in from the shared
    edge (shape_field). Returns the map, the texels changed and a report."""
    out, ys, xs, cv, rep = shape_field(UV, X, cross, skin, det, frames, dsl, used_d, rim_px)
    m = np.abs(cv).max(1) > 1e-6
    ys, xs, cv = ys[m], xs[m], cv[m]
    if frames is not None:
        out[ys, xs, :3] = encode_normal(decode_normal(out[ys, xs, :3])[:, :2] + cv)
    else:
        out[ys, xs] = np.clip(out[ys, xs] + cv, 0, 1)
    done = np.zeros(det.shape[:2], bool)
    done[ys, xs] = True
    dilate(out, done, used_d, DILATE_PX)
    rep["texels"] = int(m.sum())
    return out, int(m.sum()), rep


def main():
    import bpy

    from bake import export_sbfbx

    args = sys.argv[sys.argv.index("--") + 1:]
    body_fbx, tex_dir, out = args[:3]
    out_dir = os.path.dirname(os.path.abspath(out))
    fails, rep = [], {"body": body_fbx, "maps": tex_dir}
    factory = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=body_fbx, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    for name in factory:
        bpy.data.objects.remove(bpy.data.objects[name])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    body = [o for o in bpy.data.objects if o.type == "MESH"]
    assert len(arm) == 1 and len(body) == 1, (arm, body)
    arm, body = arm[0], body[0]
    me = body.data
    mw = np.array(body.matrix_world)
    inv = np.linalg.inv(mw)
    R = mw[:3, :3] / np.linalg.norm(mw[:3, 0])

    def geometry():
        co = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        me.calc_loop_triangles()
        tv = np.zeros(len(me.loop_triangles) * 3, int)
        me.loop_triangles.foreach_get("vertices", tv)
        return co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3], tv.reshape(-1, 3)

    P, T = geometry()
    pv = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", pv)
    if "--groove" in args:
        cn0 = np.zeros(len(me.loops) * 3)
        me.corner_normals.foreach_get("vector", cn0)
        cn0 = cn0.reshape(-1, 3)
        P2, hv = soften_groove(P, T)
        moved = hv != 0
        rep["groove"] = {"vertices": int(moved.sum()), "max_mm": round(float(np.abs(hv).max()) * 1000, 3),
                         "z_m": list(GROOVE_Z_M), "half_mm": GROOVE_HALF_M * 1000}
        if np.abs(hv).max() > GROOVE_MAX_M:
            fails.append(f"the groove move {rep['groove']['max_mm']} mm is over {GROOVE_MAX_M * 1000} mm")
        me.vertices.foreach_set("co", (P2 @ inv[:3, :3].T + inv[:3, 3]).ravel())
        me.update()
        # corners of moved vertices and of their neighbours take the new surface's own normals
        near = moved.copy()
        ev = np.zeros(len(me.edges) * 2, int)
        me.edges.foreach_get("vertices", ev)
        ev = ev.reshape(-1, 2)
        near[ev[moved[ev].any(1)].ravel()] = True
        geo = weld_normals(P2, T) @ R
        cn = cn0.copy()
        sel = near[pv]
        cn[sel] = geo[pv[sel]]
        rep["groove"]["normal_turn_max_deg"] = round(float(np.degrees(np.arccos(np.clip(
            (cn[sel] * cn0[sel]).sum(1), -1, 1))).max()), 2)
        me.normals_split_custom_set(cn.tolist())
        me.update()
        P, T = geometry()
    names = [m.name for m in me.materials]
    if SLOT not in names:
        stop([f"the body has no slot {SLOT}"], rep)
    me.calc_tangents(uvmap=me.uv_layers[0].name)
    nl = len(me.loops)
    cn, tg, bs = np.zeros(nl * 3), np.zeros(nl * 3), np.zeros(nl)
    me.loops.foreach_get("normal", cn)
    me.loops.foreach_get("tangent", tg)
    me.loops.foreach_get("bitangent_sign", bs)
    cn, tg = cn.reshape(-1, 3) @ R.T, tg.reshape(-1, 3) @ R.T
    bt = np.cross(cn, tg) * bs[:, None]
    uvl = np.zeros(nl * 2)
    me.uv_layers[0].data.foreach_get("uv", uvl)
    uvl = uvl.reshape(-1, 2)
    tl = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", tl)
    tl = tl.reshape(-1, 3)
    ts = np.zeros(len(me.loop_triangles), int)
    me.loop_triangles.foreach_get("material_index", ts)
    sk = ts == names.index(SLOT)
    L = tl[sk]
    wid = welded_mesh(P, T)[0]
    UV, X = uvl[L], P[pv[L]]
    seams = seam_edges(wid[pv[L]], UV)
    frames = (tg[L], bt[L], cn[L])
    rep["seam_edges"] = int(len(seams[0]))
    os.makedirs(os.path.join(out_dir, "tex"), exist_ok=True)
    used = None
    for layer, fname in MAPS.items():
        src = os.path.join(tex_dir, fname)
        dst = os.path.join(out_dir, "tex", fname)
        if os.path.normcase(os.path.abspath(src)) == os.path.normcase(os.path.abspath(dst)):
            stop([f"the source map {src} is the output map"], rep)
        img = bpy.data.images.load(src)
        a = np.zeros(img.size[0] * img.size[1] * 4, np.float32)
        img.pixels.foreach_get(a)
        a = a.reshape(img.size[1], img.size[0], 4)
        if used is None or used.shape != a.shape[:2]:
            ys, xs, xv = raster(UV, X, a.shape[1], a.shape[0])
            used = np.zeros(a.shape[:2], bool)
            used[ys, xs] = True
            pos = np.zeros(a.shape[:2] + (3,), np.float32)
            pos[ys, xs] = xv
            del ys, xs, xv
        C = CHANNELS[layer]
        fr = frames if layer == "normal" else None
        before = seam_step(seam_reads(a[..., :C], UV, X, seams, fr), layer == "normal")
        b, n = seam_blend(a[..., :C].astype(np.float64), UV, X, seams, used, fr, pos=pos)
        after = seam_step(seam_reads(b, UV, X, seams, fr), layer == "normal")
        dflag = {"normal": "--detail", "colour": "--detail-colour"}.get(layer)
        if dflag in args and DETAIL_SLOT in names:
            # the skin's edge with the detail slot (its own maps): both sides meet half way, the detail map is
            # written as the character's own copy next to the skin maps
            dsrc = args[args.index(dflag) + 1]
            ddst = os.path.join(out_dir, "tex", os.path.basename(dsrc))
            if os.path.normcase(os.path.abspath(dsrc)) == os.path.normcase(os.path.abspath(ddst)):
                stop([f"the source map {dsrc} is the output map"], rep)
            dimg = bpy.data.images.load(dsrc)
            dn = np.zeros(dimg.size[0] * dimg.size[1] * 4, np.float32)
            dimg.pixels.foreach_get(dn)
            dn = dn.reshape(dimg.size[1], dimg.size[0], 4)
            o = np.r_[np.nonzero(sk)[0], np.nonzero(ts == names.index(DETAIL_SLOT))[0]]
            La = tl[o]
            UVa, Xa = uvl[La], P[pv[La]]
            fra = (tg[La], bt[La], cn[La]) if layer == "normal" else None
            cross = cross_edges(wid[pv[La]], ts[o], names.index(SLOT), names.index(DETAIL_SLOT))
            dsl = ts[o] == names.index(DETAIL_SLOT)
            dy, dx, dv = raster(UVa[dsl], Xa[dsl], dn.shape[1], dn.shape[0])
            used_d = np.zeros(dn.shape[:2], bool)
            used_d[dy, dx] = True
            pos_d = np.zeros(dn.shape[:2] + (3,), np.float32)
            pos_d[dy, dx] = dv
            pair = lambda im, dm: [seam_reads(im, UVa, Xa, cross, fra)[0], seam_reads(dm, UVa, Xa, cross, fra)[1]]
            dC = dn[..., :C].astype(np.float64)
            cb = seam_step(pair(b, dC), layer == "normal")
            if "--detail-shape" in args:  # the detail map takes the skin's shape normals, the skin is kept
                dC, nb_, rep.setdefault("detail_shape", {})[layer] = detail_shape(
                    dC, UVa, Xa, cross, b, fra, dsl, used_d, SHAPE_RIM_PX if layer == "normal" else 0)
                na_ = 0
            else:
                b, dC, na_, nb_ = pair_blend(b, dC, UVa, Xa, cross, used, used_d, fra, pos, pos_d)
            ca = seam_step(pair(b, dC), layer == "normal")
            sc = 1 if layer == "normal" else 255
            rep.setdefault("detail_edge", {})[layer] = {
                "edges": int(len(cross[0])), "texels_skin": na_, "texels_detail": nb_, "map": os.path.basename(dsrc),
                "step_p90_before": round(float(np.percentile(cb, 90)) * sc, 3),
                "step_p90_after": round(float(np.percentile(ca, 90)) * sc, 3),
                "step_max_after": round(float(ca.max()) * sc, 3), "unit": "deg" if sc == 1 else "/255"}
            if np.percentile(ca, 90) > SEAM_LEFT * np.percentile(cb, 90):
                fails.append(f"the detail edge {layer} step is left at {rep['detail_edge'][layer]}")
            dn[..., :C] = dC
            dimg.pixels.foreach_set(dn.ravel())
            dimg.filepath_raw = ddst + ".partial.png"
            dimg.file_format = "PNG"
            dimg.save()
            os.replace(ddst + ".partial.png", ddst)
        a[..., :C] = b
        scale = 1 if layer == "normal" else 255
        rep[layer] = {"texels": n, "step_p90_before": round(float(np.percentile(before, 90)) * scale, 3),
                      "step_p90_after": round(float(np.percentile(after, 90)) * scale, 3),
                      "step_max_after": round(float(after.max()) * scale, 3), "unit": "deg" if scale == 1 else "/255"}
        if np.percentile(after, 90) > SEAM_LEFT * np.percentile(before, 90):
            fails.append(f"the {layer} seam step is left at {rep[layer]}")
        img.pixels.foreach_set(a.ravel())
        img.filepath_raw = dst + ".partial.png"
        img.file_format = "PNG"
        img.save()
        os.replace(dst + ".partial.png", dst)
    if fails:
        stop(fails, rep)
    stem = os.path.splitext(out)[0]
    export_sbfbx(bpy, [body], arm, stem + ".partial.fbx")
    with open(stem + ".partial.json", "w") as fh:
        json.dump(rep, fh, indent=1)
    os.replace(stem + ".partial.fbx", out)
    os.replace(stem + ".partial.json", stem + ".json")
    print("SKINSEAM", json.dumps(rep))


def stop(fails, rep):
    for x in fails:
        print("FAIL", x)
    print("SKINSEAM", json.dumps(rep))
    sys.exit(1)


if __name__ == "__main__":
    main()
