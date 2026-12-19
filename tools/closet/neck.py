#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Fit the top neck ring of a curated body onto a character's game head, so the two meet with no seam.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/neck.py --
  <body.fbx> <head.glb> <head base colour .png> <skin map folder> <out.fbx> [--orss <head ORSS .png> <body ORSS .png>]
body.fbx is a curated body build (build/sbo01/body/sbo_eve_body_cover.fbx). head.glb is the glTF export of the game
head (Y up, metres, bind pose). The head colour map is the base colour of the head's skin slot. The skin map folder
holds the character's skin maps (SKIN_MAPS). OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx>, <out.fbx without extension>.json (the numbers below) and the changed skin maps in <out folder>/tex/.
With --orss the body's ORSS map (occlusion, roughness, specular) takes the head's in the neck band the same way.

The body's neck ring is its open boundary loop nearest the head's lowest open loop (the head ring). With as many
vertices on both, each body ring vertex goes onto the head ring vertex nearest in angle round the head ring's centre
(one turn of the order for the whole ring), so the two polylines are one. Else it goes to the head ring at its own
angle. Every body vertex within BAND_M of the ring (distance to the ring polyline) moves by the ring move at its
angle times w = 1 - smoothstep(distance / BAND_M). No other vertex moves.
Normals: the ring corners take the head ring's normal. In the fade each corner's own normal (turned with the surface)
is blended into the head normal at its angle by w. Weights the same way: the head ring vertex's bone weights, blended
into the body's own by w. The head ring's bones must sit where the body's do (BONE_TOL_M), so both land alike.
Colour: the mean head colour 0 to SAMPLE_M above the ring and the body colour 0 to SAMPLE_M under it, per SECTORS
sector round the ring, give a gain per sector. The body texels take it in full to COLOUR_HOLD_M from the ring and
fade it out by COLOUR_FADE_M. One gain per texel, so a texel two triangles share is changed once.
The helpers above main() need numpy only (tests/tools/closet_neck_test.py runs them without Blender).
"""
import json
import os
import struct
import sys

import numpy as np

BAND_M = 0.03  # the shape, normal and weight fade down the neck
COLOUR_HOLD_M, COLOUR_FADE_M = 0.02, 0.06  # the colour gain is full to the hold, gone at the fade
SAMPLE_M = 0.015  # the head and body colour bands either side of the ring
SECTORS = 24  # colour sectors round the ring
BONE_TOL_M = 0.0001  # head ring bones and their children sit this close to the body's
GAP_M = 0.0002  # gap allowed at the ring after the fit (0.2 mm)
MAX_INFLUENCES = 8
WELD_M = 0.00001
SKIN_MAPS = {"MI_Basebody_V02_F2": "T_FitBase_Body_A.png", "MI_FitBase_Detail": "T_FitBase_Detail_A.png"}
DILATE_PX = 4  # the gain also goes this many texels past the band into empty map space (mip and filter bleed)


# ---- rings (numpy) ----
def weld(P):
    """Welded vertex id per vertex: vertices at one spot (UV and normal splits) are one."""
    return np.unique(np.round(np.asarray(P) / WELD_M), axis=0, return_inverse=True)[1].ravel()


def open_loops(P, T):
    """Open boundary loops by welded position: the loops (arrays of welded ids in order), the ids and the positions."""
    wid = weld(P)
    Q = np.zeros((wid.max() + 1, 3))
    Q[wid] = P
    t = wid[np.asarray(T)]
    E = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    E = E[E[:, 0] != E[:, 1]]
    u, c = np.unique(E, axis=0, return_counts=True)
    nb = {}
    for a, b in u[c == 1]:
        nb.setdefault(a, []).append(b)
        nb.setdefault(b, []).append(a)
    seen, out = set(), []
    for s in nb:
        if s in seen or len(nb[s]) != 2:
            continue
        lp, prev, cur = [s], None, s
        seen.add(s)
        while True:
            nx = [x for x in nb[cur] if x != prev]
            if not nx or len(nb[cur]) != 2:
                lp = None
                break
            prev, cur = cur, nx[0]
            if cur == s:
                break
            if cur in seen:
                lp = None
                break
            lp.append(cur)
            seen.add(cur)
        if lp and len(lp) >= 8:
            out.append(np.array(lp))
    return out, wid, Q


def frame(ring):
    """Centre, up normal and two in-plane axes of the best fit plane of a ring."""
    c = ring.mean(0)
    n = np.linalg.svd(ring - c)[2][2]
    if n[2] < 0:
        n = -n
    e1 = np.cross([0.0, 1.0, 0.0], n)
    e1 /= np.linalg.norm(e1)
    return c, n, e1, np.cross(n, e1)


def angles(F, X):
    c, n, e1, e2 = F
    d = np.atleast_2d(X) - c
    return np.arctan2(d @ e2, d @ e1)


def at_angle(F, ring, th):
    """Point of the closed polyline ring at angle th round the frame's centre (in the frame's plane)."""
    c, n, e1, e2 = F
    u = np.cos(th) * e1 + np.sin(th) * e2
    m = np.cross(n, u)
    a, b = ring, np.roll(ring, -1, 0)
    sa, sb = (a - c) @ m, (b - c) @ m
    for i in np.nonzero((sa <= 0) != (sb <= 0))[0]:
        t = sa[i] / (sa[i] - sb[i])
        x = a[i] + t * (b[i] - a[i])
        if (x - c) @ u > 0:
            return x
    raise ValueError("no ring point at angle %.4f" % th)


def seg_dist(X, ring):
    """Distance of each point to the closed polyline ring."""
    a, b = ring, np.roll(ring, -1, 0)
    ab = b - a
    out = np.empty(len(X))
    for s in range(0, len(X), 2048):
        x = X[s:s + 2048]
        t = np.clip(np.einsum("pkj,kj->pk", x[:, None] - a[None], ab) / (ab * ab).sum(1), 0, 1)
        out[s:s + 2048] = np.linalg.norm(x[:, None] - (a[None] + t[..., None] * ab[None]), axis=2).min(1)
    return out


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def by_angle(F, ring):
    return ring[np.argsort(angles(F, ring))]


def ring_gap(X, H, F):
    """Largest distance from the points X (a ring) to the head ring polyline and from the head ring to X's polyline."""
    return float(seg_dist(X, by_angle(F, H)).max()), float(seg_dist(H, by_angle(F, X)).max())


def wrap(x):
    return (x + np.pi) % (2 * np.pi) - np.pi


def interp_angle(th_knots, values, th):
    """Values (k, c) at knot angles, linear in angle round the circle, at the angles th."""
    o = np.argsort(th_knots)
    ks, vs = th_knots[o], values[o]
    ks = np.concatenate([ks[-1:] - 2 * np.pi, ks, ks[:1] + 2 * np.pi])
    vs = np.concatenate([vs[-1:], vs, vs[:1]])
    return np.stack([np.interp(th, ks, vs[:, i]) for i in range(vs.shape[1])], 1)


def fit(P, T, H, band):
    """Move the body ring (of the body P, T) onto the head ring H (ordered loop) and fade the move over band.
    Returns new positions, the fade weight w, the distance to the ring, the ring mask, the ring order (for each ring
    vertex its place in the ring loop), the pair (head ring index per ring loop place, or None) and the frame."""
    P = np.asarray(P, float)
    loops, wid, Q = open_loops(P, T)
    lp = min(loops, key=lambda l: np.linalg.norm(Q[l].mean(0) - H.mean(0)))
    B = Q[lp]
    F = frame(H)
    th_b, th_h = angles(F, B), angles(F, H)
    pair, snap = None, None
    if len(lp) == len(H):  # same count: vertex to vertex, so the two polylines are one
        fo, to = np.argsort(th_b), np.argsort(th_h)
        s = min(range(len(lp)), key=lambda s: np.abs(wrap(th_b[fo] - th_h[np.roll(to, -s)])).sum())
        pair = np.empty(len(lp), int)
        pair[fo] = np.roll(to, -s)
        snap = float(np.degrees(np.abs(wrap(th_b - th_h[pair])).max()))
        goal = H[pair]
    else:
        goal = np.array([at_angle(F, H, t) for t in th_b])
    dl = goal - B
    place = np.full(wid.max() + 1, -1)
    place[lp] = np.arange(len(lp))
    ring_mask = place[wid] >= 0
    dist = np.full(len(P), np.inf)
    near = ~ring_mask & (np.linalg.norm(P - B.mean(0), axis=1) < band + COLOUR_FADE_M + 0.05)
    dist[near] = seg_dist(P[near], B)
    dist[ring_mask] = 0.0
    w = np.where(np.isfinite(dist), 1.0 - smoothstep(dist / band), 0.0)
    new = P.copy()
    inb = np.nonzero(~ring_mask & (w > 0))[0]
    new[inb] += w[inb, None] * interp_angle(th_b, dl, angles(F, P[inb]))
    ring_order = place[wid[ring_mask]]
    new[ring_mask] = goal[ring_order]
    return {"new": new, "w": w, "dist": dist, "ring_mask": ring_mask, "ring_order": ring_order, "pair": pair,
            "frame": F, "snap_deg": snap, "ring_before": B, "move_m": np.linalg.norm(dl, axis=1)}


def ring_values(f, H, V):
    """Per body vertex the head ring value (V, one row per head ring vertex) where it lands: the paired head vertex on
    the ring, else linear in angle between head ring vertices."""
    V = np.asarray(V, float)
    out = interp_angle(angles(f["frame"], H), V, angles(f["frame"], f["new"]))
    if f["pair"] is not None:
        out[f["ring_mask"]] = V[f["pair"][f["ring_order"]]]
    return out


def blend_rows(own, head, w, unit=False):
    """(1 - w) own + w head per row, then made unit length (normals) or made to sum to 1 (weights)."""
    out = (1.0 - w)[:, None] * own + w[:, None] * head
    keep = w == 0
    out[keep] = own[keep]
    if unit:
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)
    return out / np.maximum(out.sum(1, keepdims=True), 1e-12)


def raster(uv, vals, W, H):
    """Texels whose centres fall inside each UV triangle (uv (k, 3, 2), v up, row 0 at v = 0) and the corner values
    (vals (k, 3, c)) blended by barycentric weight there. Returns rows, columns and values."""
    ys, xs, vs = [], [], []
    for t, v in zip(uv, vals):
        p = t * [W, H] - 0.5
        x0, y0 = np.ceil(p.min(0) - 1e-9).astype(int)
        x1, y1 = np.floor(p.max(0) + 1e-9).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, W - 1), min(y1, H - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        gx, gy = gx.ravel(), gy.ravel()
        a, b, c = p
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
        l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
        L = np.c_[l0, l1, 1 - l0 - l1]
        m = (L >= -1e-9).all(1)
        ys.append(gy[m])
        xs.append(gx[m])
        vs.append(L[m] @ v)
    if not ys:
        return np.zeros(0, int), np.zeros(0, int), np.zeros((0, vals.shape[2]))
    return np.concatenate(ys), np.concatenate(xs), np.concatenate(vs)


def sector_means(th, col):
    """Mean colour per sector (SECTORS round the ring). A sector with no sample takes its neighbours' value."""
    k = ((wrap(th) + np.pi) / (2 * np.pi) * SECTORS).astype(int) % SECTORS
    out = np.full((SECTORS, col.shape[1]), np.nan)
    for s in range(SECTORS):
        if (k == s).any():
            out[s] = col[k == s].mean(0)
    good = ~np.isnan(out[:, 0])
    idx = np.arange(SECTORS)
    for i in range(col.shape[1]):
        out[:, i] = np.interp(idx, np.r_[idx[good] - SECTORS, idx[good], idx[good] + SECTORS], np.tile(out[good, i], 3))
    return out


def sector_gain(th_head, col_head, th_body, col_body):
    """Per sector the head colour mean over the body colour mean, smoothed round the ring."""
    g = sector_means(th_head, col_head) / np.maximum(sector_means(th_body, col_body), 1e-6)
    return (np.roll(g, 1, 0) + 2 * g + np.roll(g, -1, 0)) / 4


def sector_angles():
    return -np.pi + (np.arange(SECTORS) + 0.5) * 2 * np.pi / SECTORS


# ---- glb (UE head export: Y up, metres, bind pose) ----
def read_head(path):
    """Positions and normals in Blender's frame (Z up, metres), UV0 (v down), bone names and weights per vertex,
    triangles and the material name of each."""
    from measure import to_blender
    with open(path, "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    base = 20 + n + 8

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        dt = np.dtype({5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}[a["componentType"]])
        stride = bv.get("byteStride") or dt.itemsize * comps
        out = np.ndarray((a["count"], comps), dt, b, base + bv.get("byteOffset", 0) + a.get("byteOffset", 0),
                         (stride, dt.itemsize)).astype(float)
        if a.get("normalized"):
            out /= {5121: 255.0, 5123: 65535.0}[a["componentType"]]
        return out
    nodes = j["nodes"]
    joints = [nodes[k]["name"] for k in j["skins"][0]["joints"]]
    P, N, UV, J, Wt, T, M = [], [], [], [], [], [], []
    off = 0
    for p in j["meshes"][0]["primitives"]:
        at = p["attributes"]
        P.append(to_blender(acc(at["POSITION"])))
        N.append(to_blender(acc(at["NORMAL"])))
        UV.append(acc(at["TEXCOORD_0"]))
        J.append(np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("JOINTS_")], 1).astype(int))
        Wt.append(np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("WEIGHTS_")], 1))
        t = acc(p["indices"]).reshape(-1, 3).astype(int) + off
        T.append(t)
        M += [j["materials"][p["material"]].get("name", "")] * len(t)
        off += len(P[-1])
    Wt = np.concatenate(Wt)
    return {"P": np.concatenate(P), "N": np.concatenate(N), "UV": np.concatenate(UV),
            "names": np.array(joints)[np.concatenate(J)], "w": Wt / Wt.sum(1, keepdims=True),
            "T": np.concatenate(T), "mat": np.array(M)}


def head_ring(head):
    """The head's lowest open loop: positions, unit normals and bone weights ({name: weight}) per welded vertex."""
    loops, wid, Q = open_loops(head["P"], head["T"])
    lp = min(loops, key=lambda l: Q[l][:, 2].mean())
    N, W = [], []
    for k in lp:
        vs = np.nonzero(wid == k)[0]
        n = head["N"][vs].sum(0)
        N.append(n / np.linalg.norm(n))
        ws = [{str(a): float(x) for a, x in zip(head["names"][v], head["w"][v]) if x > 0} for v in vs]
        assert all(set(x) == set(ws[0]) and all(abs(x[k2] - ws[0][k2]) < 1e-4 for k2 in x) for x in ws), ws
        W.append(ws[0])
    return Q[lp], np.array(N), W, wid, lp


def sample_band(P, T, UVt, tex, F, ring, lo, hi, rng, per_mm2=1.0):
    """Texture colour (tex rows bottom up, UVt the UV of each triangle corner, v up) at random points of the
    triangles whose centre lies lo to hi from the ring polyline (signed: + over the ring along the frame normal).
    Returns angles and colours."""
    C = P[T].mean(1)
    d = seg_dist(C, ring) * np.sign((C - F[0]) @ F[1] - np.interp(angles(F, C), *ring_height(F, ring)))
    keep = np.nonzero((d >= lo) & (d <= hi))[0]
    th, col = [], []
    Hh, Ww = tex.shape[:2]
    for t in keep:
        p, u = P[T[t]], UVt[t]
        area = np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) / 2 * 1e6
        k = int(min(40, max(1, area * per_mm2)))
        bc = rng.dirichlet((1, 1, 1), k)
        q, uv = bc @ p, bc @ u
        x = np.clip((uv[:, 0] * Ww).astype(int), 0, Ww - 1)
        y = np.clip((uv[:, 1] * Hh).astype(int), 0, Hh - 1)
        th.append(angles(F, q))
        col.append(tex[y, x, :3])
    return np.concatenate(th), np.concatenate(col)


def ring_height(F, ring):
    """Knots (angles, heights along the frame normal) of the ring, wrapped, for np.interp."""
    th = angles(F, ring)
    h = (ring - F[0]) @ F[1]
    o = np.argsort(th)
    return np.r_[th[o][-1] - 2 * np.pi, th[o], th[o][0] + 2 * np.pi], np.r_[h[o][-1], h[o], h[o][0]]


# ---- build (Blender 5.x) ----
def stop(fails, rep):
    for x in fails:
        print("FAIL", x)
    print("NECK", json.dumps(rep))
    sys.exit(1)


def main():
    import bpy

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bake import export_sbfbx
    from measure import read_glb

    body_fbx, head_glb, head_tex, skin_dir, out = sys.argv[sys.argv.index("--") + 1:][:5]
    out_dir = os.path.dirname(os.path.abspath(out))
    fails, rep = [], {"body": body_fbx, "head": os.path.basename(head_glb), "band_mm": BAND_M * 1000}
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
    nv = len(me.vertices)
    co = np.zeros(nv * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    P = co @ mw[:3, :3].T + mw[:3, 3]
    me.calc_loop_triangles()
    T = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("vertices", T)
    T = T.reshape(-1, 3)

    head = read_head(head_glb)
    H, Hn, Hw, hwid, hlp = head_ring(head)
    # the head ring's bones and their children sit where the body's do, so both land alike in every pose
    hb = read_glb(head_glb)
    hpos = dict(zip(hb["names"], hb["heads"]))
    ring_bones = sorted({b for x in Hw for b in x})
    check = set(ring_bones) | {hb["names"][k] for k, p in enumerate(hb["parent"])
                               if p >= 0 and hb["names"][p] in ring_bones}
    amw = np.array(arm.matrix_world)
    bone_off = {}
    for b in sorted(check):
        if b not in arm.data.bones:
            if b in ring_bones:
                fails.append(f"head ring bone {b} is not in the body's armature")
            continue
        bh = amw[:3, :3] @ np.array(arm.data.bones[b].head_local) + amw[:3, 3]
        bone_off[b] = float(np.linalg.norm(bh - hpos[b]))
    rep["bones_mm"] = {b: round(v * 1000, 4) for b, v in bone_off.items()}
    if max(bone_off.values()) > BONE_TOL_M:
        fails.append(f"head ring bones off the body's by {max(bone_off.values()) * 1000:.3f} mm")

    f = fit(P, T, H, BAND_M)
    ring, w = f["ring_mask"], f["w"]
    F = f["frame"]
    rep["ring_vertices"] = {"body": int(len(f["ring_before"])), "head": int(len(H)), "pair": f["pair"] is not None,
                            "pair_snap_deg": f["snap_deg"]}
    rep["gap_before_mm"] = [round(x * 1000, 3) for x in ring_gap(f["ring_before"], H, F)]
    gap = ring_gap(f["new"][ring], H, F)
    rep["gap_after_mm"] = [round(x * 1000, 4) for x in gap]
    if max(gap) > GAP_M:
        fails.append(f"gap after the fit {max(gap) * 1000:.3f} mm")
    rep["ring_move_mm"] = [round(float(f["move_m"].min()) * 1000, 2), round(float(f["move_m"].max()) * 1000, 2)]
    moved = w > 0
    rep["fade_vertices"] = int(moved.sum())
    out_move = float(np.abs(f["new"][~moved] - P[~moved]).max())
    rep["move_outside_fade_m"] = out_move
    if out_move != 0.0:
        fails.append("a vertex outside the fade moved")
    # no overlap: no fade vertex rises over the head ring at its angle
    rk = ring_height(F, H)
    up = ((f["new"][moved] - F[0]) @ F[1]) - np.interp(angles(F, f["new"][moved]), *rk)
    rep["fade_over_ring_mm"] = round(float(up.max()) * 1000, 4)
    if up.max() > GAP_M:
        fails.append(f"a fade vertex lies {up.max() * 1000:.2f} mm over the head ring")
    slot = np.zeros(len(me.polygons), int)
    me.polygons.foreach_get("material_index", slot)
    names = [m.name for m in me.materials]
    pv = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", pv)
    poly_of_loop = np.repeat(np.arange(len(me.polygons)), [p.loop_total for p in me.polygons])
    rep["fade_slots"] = sorted({names[s] for s in slot[poly_of_loop[moved[pv]]]})

    # normals: read before the move (Blender keeps custom normals relative to the faces)
    cn0 = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn0)
    cn0 = cn0.reshape(-1, 3)
    vn0 = np.zeros(nv * 3)
    me.vertex_normals.foreach_get("vector", vn0)
    vn0 = vn0.reshape(-1, 3)
    inv = np.linalg.inv(mw)
    me.vertices.foreach_set("co", (f["new"] @ inv[:3, :3].T + inv[:3, 3]).ravel())
    me.update()
    vn1 = np.zeros(nv * 3)
    me.vertex_normals.foreach_get("vector", vn1)
    vn1 = vn1.reshape(-1, 3)
    R = mw[:3, :3] / np.linalg.norm(mw[:3, 0])  # mesh to world rotation (uniform scale)
    head_n = ring_values(f, H, Hn) @ R  # world to mesh space
    li = np.nonzero(moved[pv])[0]
    own = cn0[li].copy()
    for k, l in enumerate(li):  # the corner's own normal turned with the surface there
        a, b = vn0[pv[l]], vn1[pv[l]]
        v = np.cross(a, b)
        s = np.linalg.norm(v)
        if s < 1e-9:
            continue
        K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]) / s
        t = np.arctan2(s, a @ b)
        own[k] = (np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K) @ own[k]
    cn1 = cn0.copy()
    cn1[li] = blend_rows(own, head_n[pv[li]], w[pv[li]], unit=True)
    me.normals_split_custom_set(cn1.tolist())
    me.update()
    cn2 = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn2)
    cn2 = cn2.reshape(-1, 3)
    far = ~moved[pv]
    rep["normal_error"] = {"fade": float(np.abs(cn2 - cn1).max()), "outside": float(np.abs(cn2[far] - cn0[far]).max())}
    hr_err = float(np.abs(cn2[ring[pv]] - (head_n[pv] / np.linalg.norm(head_n[pv], axis=1, keepdims=True))[ring[pv]]).max())
    rep["normal_error"]["ring_vs_head"] = hr_err
    if rep["normal_error"]["fade"] > 2e-3 or rep["normal_error"]["outside"] > 2e-3:
        fails.append(f"custom normals were not kept: {rep['normal_error']}")

    # weights: the head ring's, blended into the body's own over the fade
    bones = sorted(set(ring_bones) | {body.vertex_groups[g.group].name for v in np.nonzero(moved)[0]
                                     for g in me.vertices[v].groups})
    col = {b: i for i, b in enumerate(bones)}
    fv = np.nonzero(moved)[0]
    own_w = np.zeros((len(fv), len(bones)))
    for r, v in enumerate(fv):
        for g in me.vertices[v].groups:
            own_w[r, col[body.vertex_groups[g.group].name]] = g.weight
    head_w = np.zeros((len(H), len(bones)))
    for k, x in enumerate(Hw):
        for b, val in x.items():
            head_w[k, col[b]] = val
    hv = ring_values(f, H, head_w)[fv]
    nw = blend_rows(own_w, hv, w[fv])
    for r in range(len(nw)):  # at most MAX_INFLUENCES, small ones dropped
        o = np.argsort(-nw[r])
        nw[r, o[MAX_INFLUENCES:]] = 0
        nw[r, nw[r] < 1e-4] = 0
    nw /= nw.sum(1, keepdims=True)
    vg = {b: body.vertex_groups.get(b) or body.vertex_groups.new(name=b) for b in bones}
    for r, v in enumerate(fv):
        for g in list(me.vertices[v].groups):
            body.vertex_groups[g.group].remove([int(v)])
        for b, x in zip(bones, nw[r]):
            if x > 0:
                vg[b].add([int(v)], float(x), "REPLACE")
    rw = nw[ring[fv]]
    rep["weights"] = {"bones": bones, "ring_vs_head": float(np.abs(rw - hv[ring[fv]]).max())}

    if fails:
        stop(fails, rep)

    # colour (and with --orss the ORSS map): per sector gain from the body's band under the ring to the head's over it
    rng = np.random.default_rng(1)
    head_slot = [m for m in np.unique(head["mat"][np.isin(hwid[head["T"]], hlp).any(1)])]
    assert len(head_slot) == 1, head_slot

    def load(path):
        img = bpy.data.images.load(path)
        a = np.zeros(img.size[0] * img.size[1] * 4, np.float32)
        img.pixels.foreach_get(a)
        return img, a.reshape(img.size[1], img.size[0], 4)
    ht = head["T"][head["mat"] == head_slot[0]]
    huv = head["UV"].copy()
    huv[:, 1] = 1 - huv[:, 1]  # glTF v down, Blender rows bottom up
    uvl = np.zeros(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uvl)
    uvl = uvl.reshape(-1, 2)
    tri_loops = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", tri_loops)
    tri_loops = tri_loops.reshape(-1, 3)
    tri_slot = np.zeros(len(me.loop_triangles), int)
    me.loop_triangles.foreach_get("material_index", tri_slot)
    base = names.index("MI_Basebody_V02_F2")
    bt = tri_slot == base
    wc = np.where(np.isfinite(f["dist"]), 1 - smoothstep((f["dist"] - COLOUR_HOLD_M) / (COLOUR_FADE_M - COLOUR_HOLD_M)), 0)
    os.makedirs(os.path.join(out_dir, "tex"), exist_ok=True)
    layers = [("colour", head_tex, {s: os.path.join(skin_dir, SKIN_MAPS[m]) for s, m in enumerate(names) if m in SKIN_MAPS})]
    if "--orss" in sys.argv:
        k = sys.argv.index("--orss")
        layers.append(("orss", sys.argv[k + 1], {base: sys.argv[k + 2]}))
    rep["colour"] = {"hold_mm": COLOUR_HOLD_M * 1000, "fade_mm": COLOUR_FADE_M * 1000}
    for layer, head_map, body_maps in layers:
        _, htex = load(head_map)
        th_h, c_h = sample_band(head["P"], ht, huv[ht], htex, F, H, 0.0, SAMPLE_M, rng)
        bimg, btex = load(body_maps[base])
        th_b, c_b = sample_band(f["new"], T[bt], uvl[tri_loops[bt]], btex, F, H, -SAMPLE_M, 0.0, rng)
        gain = sector_gain(th_h, c_h, th_b, c_b)
        fac = 1 + wc[:, None] * (interp_angle(sector_angles(), gain, angles(F, f["new"])) - 1)
        lr = rep["colour"][layer] = {"head_mean": (c_h.mean(0) * 255).round(1).tolist(),
                                     "body_mean": (c_b.mean(0) * 255).round(1).tolist(),
                                     "gain_min": gain.min(0).round(4).tolist(), "gain_max": gain.max(0).round(4).tolist(),
                                     "maps": {}}
        for s, mname in enumerate(names):
            hit = (tri_slot == s) & (wc[T] > 0).any(1)
            if not hit.any():
                continue
            if s not in body_maps:
                if mname in SKIN_MAPS:
                    fails.append(f"the {layer} fade reaches slot {mname}, no {layer} map is given for it")
                continue
            img, a = (bimg, btex) if s == base else load(body_maps[s])
            Hh, Ww = a.shape[:2]
            ys, xs, vals = raster(uvl[tri_loops[hit]], fac[T[hit]], Ww, Hh)
            x0, x1, y0, y1 = xs.min() - DILATE_PX, xs.max() + DILATE_PX + 1, ys.min() - DILATE_PX, ys.max() + DILATE_PX + 1
            x0, y0 = max(x0, 0), max(y0, 0)
            g = np.ones((y1 - y0, x1 - x0, 3))
            g[ys - y0, xs - x0] = vals
            done = np.zeros(g.shape[:2], bool)
            done[ys - y0, xs - x0] = True
            # texels no triangle of this slot covers take the gain of a band texel next to them
            uvt = uvl[tri_loops[tri_slot == s]]
            box = ((uvt[..., 0].max(1) * Ww >= x0) & (uvt[..., 0].min(1) * Ww <= x1) &
                   (uvt[..., 1].max(1) * Hh >= y0) & (uvt[..., 1].min(1) * Hh <= y1))
            cy, cx, _ = raster(uvt[box], np.zeros((box.sum(), 3, 1)), Ww, Hh)
            used = np.zeros(g.shape[:2], bool)
            m = (cy >= y0) & (cy < y1) & (cx >= x0) & (cx < x1)
            used[cy[m] - y0, cx[m] - x0] = True
            for _ in range(DILATE_PX):
                for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                    src = np.roll(np.roll(done, dy, 0), dx, 1)
                    take = src & ~done & ~used
                    g[take] = np.roll(np.roll(g, dy, 0), dx, 1)[take]
                    done |= take
            a[y0:y1, x0:x1, :3] = np.clip(a[y0:y1, x0:x1, :3] * g, 0, 1)
            if s == base:  # the band under the ring again, from the changed map: per sector against the head
                th_a, c_a = sample_band(f["new"], T[bt], uvl[tri_loops[bt]], a, F, H, -SAMPLE_M, 0.0, rng)
                hm = sector_means(th_h, c_h)
                lr["sector_diff_255"] = {"before": round(float(np.abs(sector_means(th_b, c_b) - hm).max() * 255), 2),
                                         "after": round(float(np.abs(sector_means(th_a, c_a) - hm).max() * 255), 2)}
            dst = os.path.join(out_dir, "tex", os.path.basename(body_maps[s]))
            img.pixels.foreach_set(a.ravel())
            img.filepath_raw = dst + ".partial.png"
            img.file_format = "PNG"
            img.save()
            os.replace(dst + ".partial.png", dst)
            lr["maps"][os.path.basename(dst)] = {"slot": mname, "texels": int(len(ys)),
                                                 "uv_box_px": [int(xs.min()), int(Hh - 1 - ys.max()), int(xs.max()),
                                                               int(Hh - 1 - ys.min())]}
    if fails:
        stop(fails, rep)

    stem = os.path.splitext(out)[0]
    export_sbfbx(bpy, [body], arm, stem + ".partial.fbx")
    with open(stem + ".partial.json", "w") as fh:
        json.dump(rep, fh, indent=1)
    os.replace(stem + ".partial.fbx", out)
    os.replace(stem + ".partial.json", stem + ".json")
    print("NECK", json.dumps(rep))


if __name__ == "__main__":
    main()
