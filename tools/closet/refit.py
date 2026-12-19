#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Refit BQ_Panties or CI_Thong to the curated body under the crotch and give it a soft crease.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/refit.py -- <body.fbx> <piece.fbx> <out.fbx>
  [--check <body.fbx>]... [--follow <piece.fbx> <out.fbx>]...
<body.fbx> is the body the piece is fitted to: cover.py's output without the panty cap. Each --check body (the
capped body) is gated like the fit body in the rest pose and with the arms raised (clearance and crotch cover). The
band holds on the fit body only: the cap sinks the skin under the piece. Each --follow piece is worn on the fabric
(CI_ThongTrim on CI_Thong's edges) and rides on it like the piece's own piping. OG_SBFBX must point at the Stellar
Blade FBX exporter fork (see bake.py). Each output is written to a temporary name first and then moved onto the final
name.

Both pieces were fitted to the PFR body, whose vulva was a slit. On the curated body the crease is a soft groove,
so the skin pokes through the gusset. Only the zone round the crotch, the mound and the gusset changes: the core
(zone_weight() 1) and a blend of BLEND_M round it, where the change fades out. Nothing else moves.
The fabric mesh of the piece (FABRIC) drives the fit. Its vertices that face the skin (all of them on a single
sheet, the inner layer of a shell) move along the body normal until their gap to the skin or cover is
designed_gap(): GAP_M plus groove_amp() times crease_shape(), a Gaussian groove on the centre line with a soft lift
of the ridges beside it. In the blend the gap fades from that back to the original. No vertex where fade() is 1 ends
closer than CLEAR_M (clear_floor()). The moves are smoothed over the mesh (Laplacian) between FIT_ROUNDS projections
along the body normal smoothed over the fabric.
Every other vertex in the zone (the outer layer of a shell, piping, hardware, a --follow piece) takes the kernel
average of the moves of the drivers round it. Within ATTACH_M of the fabric it rides on its nearest fabric face
instead (same point on the face, turned with it), blended by ride_share(). A vertex still under clear_floor() is
pushed out, the push smoothed over its mesh; a --follow piece's moves are smoothed between the pushes. Every move is
scaled by fade(), so it reaches 0 at the zone edge without a step.
The groove depth along the crotch is a closed loop: the ray profile of task-3b-recon-reference.md (crease()) is
measured on the refitted piece and each row's amplitude moves by LOOP_GAIN of its miss against CREASE_FRONT /
CREASE_BELOW, then the rows are smoothed (AMP_SMOOTH). The amplitude is interpolated between the rows along the
spoke angle round the crotch.
In the zone each vertex takes the skin's weights at its nearest skin point (see BIND_SHARPEN), so the fabric moves
with the skin in a pose. UVs, materials, topology and every weight outside the zone do not change. The custom normals
of each vertex turn by the rotation from its old vertex normal to its new one. The new one is smoothed over the zone
(smooth_normals()), so the shading follows the new shape without the body's facets or a seam where the refit fades
out.
Gates (all are checked, then the run fails before it writes anything if one missed): the crease on every row of
CREASE_GATE_*; piping and hardware stay outside a shell fabric; no edge steps (edge_steps() under STEP_MAX) and no face
folds (flipped()); in the rest pose and with the arms raised every core driver lies BAND_M off the skin or cover on
the fit body, every vertex in the zone at least CLEAR_MIN_M off it where fade() is 1 and no closer than before where
it fades out, by find_nearest and an inward ray (a ray towards the body that first meets a back face is inside).
No camera of COVER_CAMS sees the crotch cover. The squat, the wide stance, the rear patch, the below crease width
and the rebound weights miss the brief and wait on rulings R-a to R-d: open_items() lists each miss as REFIT OPEN (and
in the JSON under "open"), so a run that passes its gates does not read as closed.
"""
import math
import os
import sys

import numpy as np

# the fabric mesh of each piece: is it a shell (two layers)? If not, it is a single sheet.
FABRIC = {"BQ_Panties": ("sf_fighter_thong", True), "CI_Thong": ("og2_neon_thong", False)}
# The core: below the mound top, in front of the perineum, near the centre line (world metres, x front, y left).
CORE_TOP_Z, CORE_BACK_X, CORE_HALF_Y = 0.975, -0.045, 0.025
BLEND_M = 0.035  # the refit fades back to the original over this distance outside the core
GAP_M = 0.001  # the gap of the skin-facing fabric to the skin or cover in the core, away from the crease
SIGMA_M = 0.005  # Gaussian sigma of the groove across the centre line
# The ridges beside the groove: a soft lift peaking at |y| RIDGE_Y_M, RIDGE_SHARE of the groove amplitude. From below
# the body is round across the crotch, so without the lift the ridges sit 7 mm off the centre (a 14 mm slit).
RIDGE_Y_M, RIDGE_SHARE = 0.011, 1.0
AMP_RANGE_M = (-0.0002, 0.0004)  # the groove amplitude stays in here: floor and ridges stay 0.6-1.4 mm off the body
CLEAR_M = 0.0006  # every vertex in the zone moves out to at least this gap
# Every move of the refit (the fit, the follower average, the push) is scaled by fade(): 1 inside FADE_W of
# zone_weight() and falling smoothly to 0 at the zone edge. Without it a follower moved 2.5 mm at 34 mm from the core
# and 0 at 35 mm: a step over one edge that showed as a notch in CI_ThongTrim.
FADE_W = 0.25
FIT_ROUNDS, SMOOTH_ROUNDS, SMOOTH_LAMBDA = 6, 4, 0.5
NORMAL_FIT_ROUNDS = 4  # rounds of smoothing of the body normals the drivers move along
FOLLOW_RADIUS_M, FOLLOW_SIGMA_M = 0.005, 0.0015  # a follower averages the moves of the drivers this close
PUSH_ROUNDS = 4
NORMAL_ROUNDS = 8  # rounds of smoothing of the new vertex normals in the zone (the shading follows the fit)
ATTACH_M = 0.003  # piping and hardware this close to the fabric ride on it
RIDE_TOL_M = 0.00005  # a riding vertex keeps its distance to the fabric within this
CREASE_ROUNDS = 16  # rounds of the closed loop on the groove amplitude
# the depth moves about 2.3 mm per mm of amplitude, neighbouring rows share it: a full step overshoots
LOOP_GAIN = 0.35
AMP_SMOOTH, AMP_SIDE = 1, 0.15
# Spoke centre: the crotch runs round it from the mound (angle about -15 deg) to the perineum (about -130 deg).
SPOKE_X, SPOKE_Z = 0.0, 0.975
# Crease targets in metres, inside the ranges of task-3b-recon-reference.md: front rows by z (falling), rows from
# below by x (falling). The amplitude is 0 above END_FRONT_Z and behind END_BELOW_X.
CREASE_FRONT = ((0.966, 0.0), (0.958, 0.00025), (0.950, 0.00085), (0.942, 0.0009), (0.934, 0.0012))
# From below the body is round across the crotch at x 0.010 (it falls 1.1 mm at |y| 10 mm): an 18 mm wide crease
# 0.5 mm deep there would need 2.2 mm of gap at its ridges, past BAND_M. So the crease fades from x 0.020 on.
CREASE_BELOW = ((0.040, 0.0006), (0.030, 0.00075), (0.020, 0.0007), (0.010, 0.0004), (0.0, 0.00015))
END_FRONT_Z, END_BELOW_X = 0.972, -0.012
FRONT_ROWS = (0.966, 0.962, 0.958, 0.954, 0.950, 0.946, 0.942, 0.938, 0.934)
BELOW_ROWS = (0.040, 0.035, 0.030, 0.025, 0.020, 0.015, 0.010, 0.005, 0.0)
RAY_Y = tuple(i / 1000 for i in range(-50, 51))  # lateral ray positions, 1 mm apart (the recon grid)
RIDGE_HW_FRONT, RIDGE_HW_BELOW = 0.025, 0.014  # the ridges are looked for out to this |y|
# Gates in mm: (row, lowest depth, highest depth, ridge widths or None). Widths count where the depth tops 0.3 mm.
CREASE_GATE_FRONT = ((0.966, 0.0, 0.5, None), (0.962, 0.0, 0.5, None), (0.958, 0.0, 0.5, None),
                     (0.950, 0.5, 1.2, (20, 28)), (0.946, 0.5, 1.2, (20, 28)), (0.942, 0.5, 1.2, (20, 28)),
                     (0.934, 0.0, 2.3, (20, 28)))
# From below the ridges sit 7-8 mm off the centre line at x 0.030-0.020: the body falls away across the crotch there
# (0.3 mm at |y| 10 mm, 1.1 mm at x 0.010), so ridges further out need more gap than BAND_M allows.
# shortcut: below the width gate is 14 mm (recon target 18-24 mm); a wider crease there needs a body with a flatter
# crotch bottom. open_items() lists every row off the recon range (ruling R-d).
CREASE_GATE_BELOW = ((0.040, 0.5, 1.0, (14, 28)), (0.030, 0.5, 1.0, (14, 28)), (0.020, 0.5, 1.0, (14, 28)),
                     (0.010, 0.0, 1.0, (14, 28)))
# rounded: no second difference (1 mm steps) between the ridges and 2 mm past them above this. The body skin under the
# crease reads 0.35-0.48 mm on the same rows (its facets), the refitted fabric 0.11-0.25 mm.
ROUND_MM = 0.3
BAND_M = (0.0005, 0.0015)  # the core drivers' gap in the rest pose and with the arms raised
CLEAR_MIN_M = 0.0005  # every piece vertex in the zone where fade() is 1, same poses
TOL_M = 0.00005  # where the refit fades out a vertex may not come closer than its own gap before by more than this
POSES = ("rest", "arms", "squat", "wide")
# shortcut: the squat and the wide stance are measured and reported (clearance, cover seen), not gated. Linear
# skinning folds the body through itself there: a garment that is the skin itself moved 0.6 mm out along the posed
# normal lies up to 0.6 mm inside the body (62 of 1284 core vertices at the groin fold in the squat, 28 at the gusset
# in the wide stance). No refit by position and weights alone keeps 0.5 mm there; it takes corrective shapes (no morph
# targets ship) or a ruling (R-a). open_items() lists every miss there. Gate them once that is settled.
REPORT_POSES = ("squat", "wide")
STEP_MAX, EDGE_MIN_M = 1.0, 0.001  # the largest difference of the refit moves at the two ends of an edge per length
COVER = "MI_SBO_Cover"
# Skin weights: both pieces carry weights of their own at the crotch (pelvis 0.85 where the body has 0.95), so in the
# squat the gusset moved up to 45 mm against the skin under it (up to 4.5 mm inside it before the refit). In the zone
# each vertex takes the body's weights at its nearest body point, by its zone_weight(); outside it nothing changes.
BIND_SHARPEN = 2.0  # the skin weights take over fully at zone_weight() 0.5 (the strap over the perineum too)
INFLUENCES = 4  # bones per vertex at most (the strongest stay, renormalised)
WEIGHT_MIN = 0.005  # a weight under this is dropped


def smoothstep(e0, e1, x):
    t = np.clip((np.asarray(x, float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def zone_weight(p):
    """p (N, 3) world metres. 1 in the core, fading to 0 at BLEND_M outside it."""
    p = np.asarray(p, float).reshape(-1, 3)
    out = np.stack([np.maximum(0.0, CORE_BACK_X - p[:, 0]), np.maximum(0.0, np.abs(p[:, 1]) - CORE_HALF_Y),
                    np.maximum(0.0, p[:, 2] - CORE_TOP_Z)], axis=1)
    return 1.0 - smoothstep(0.0, BLEND_M, np.linalg.norm(out, axis=1))


def fade(w):
    """The share of a refit move a vertex takes at zone_weight() w: 1 from FADE_W on, smooth to 0 at w = 0."""
    return smoothstep(0.0, FADE_W, w)


def ride_share(d):
    """How fully a vertex at distance d from the fabric rides on it: 1 up to half ATTACH_M, smooth to 0 at ATTACH_M
    (it takes the kernel average there). A hard cut stepped the gold piping by 1 mm at the gusset edge."""
    return float(1.0 - smoothstep(0.5 * ATTACH_M, ATTACH_M, d))


def clear_floor(g0, f):
    """The least gap of a vertex whose gap before the refit was g0, at fade() f: CLEAR_M at f 1, g0 or less at f 0."""
    lo = np.minimum(np.asarray(g0, float), CLEAR_M)
    return lo + np.asarray(f, float) * (CLEAR_M - lo)


def edge_steps(orig, moved, edges):
    """Largest difference of the moves at the two ends of an edge per edge length (EDGE_MIN_M at least) and that
    edge's middle before the refit. A smooth refit stays low on every edge; a step over one edge reads 1 or more."""
    e = np.asarray(edges, int).reshape(-1, 2)
    d = np.asarray(moved, float) - np.asarray(orig, float)
    if not len(e):
        return 0.0, None
    o = np.asarray(orig, float)
    st = np.linalg.norm(d[e[:, 0]] - d[e[:, 1]], axis=1) / np.maximum(np.linalg.norm(o[e[:, 0]] - o[e[:, 1]], axis=1),
                                                                         EDGE_MIN_M)
    k = int(np.argmax(st))
    return float(st[k]), o[e[k]].mean(0)


def flipped(orig, moved, polys):
    """Faces whose normal turned by more than 90 degrees (Newell normals): folded faces."""
    out = 0
    for p in polys:
        n = []
        for co in (orig, moved):
            c = np.asarray(co, float)[list(p)]
            n.append(np.cross(c, np.roll(c, -1, axis=0)).sum(0))
        out += int(np.dot(n[0], n[1]) < 0.0)
    return out


def spoke_angle(x, z):
    return np.arctan2(np.asarray(z, float) - SPOKE_Z, np.asarray(x, float) - SPOKE_X)


def groove_amp(theta, table):
    """table: [(angle, amplitude)] in any order. Linear in between, the end values past the ends."""
    t = sorted(table)
    return np.interp(theta, [a for a, _ in t], [v for _, v in t])


def crease_shape(y):
    """-1 on the centre line, the Gaussian groove rising to the ridge lift, 0 far out. The lift (y/Y)^2 exp(1 - (y/Y)^2)
    peaks at RIDGE_SHARE on |y| = RIDGE_Y_M and is smooth through y = 0."""
    q = (np.asarray(y, float) / RIDGE_Y_M) ** 2
    return -np.exp(-np.asarray(y, float) ** 2 / (2.0 * SIGMA_M ** 2)) + RIDGE_SHARE * q * np.exp(1.0 - q)


def designed_gap(theta, y, table):
    return GAP_M + groove_amp(theta, table) * crease_shape(y)


def crease(ys, v, sign, hw):
    """Groove on one row (the recon's metrics.ridge): v the hit coordinate, sign makes outward positive.
    Returns (depth mm, ridge-to-ridge width mm, centre). Width is 0 when the depth is under 0.3 mm."""
    ys, w = np.asarray(ys, float), np.asarray(v, float) * sign
    c = np.nanmean(w[np.abs(ys) <= 0.0011])
    left, right = (ys >= -hw) & (ys <= -0.003), (ys >= 0.003) & (ys <= hw)
    if np.all(np.isnan(w[left])) or np.all(np.isnan(w[right])):
        return float("nan"), float("nan"), c * sign
    il, ir = np.nanargmax(np.where(left, w, -np.inf)), np.nanargmax(np.where(right, w, -np.inf))
    d = (w[il] + w[ir]) / 2.0 - c
    return d * 1000.0, (ys[ir] - ys[il]) * 1000.0 if d > 0.0003 else 0.0, c * sign


def roundness(ys, v, hw):
    """Largest second difference in mm of a row sampled 1 mm apart, within |y| <= hw (the crease, not the flanks)."""
    ys, v = np.asarray(ys, float), np.asarray(v, float)
    s = v[np.abs(ys) <= hw + 1e-9]
    s = s[~np.isnan(s)]
    return float(np.max(np.abs(s[:-2] - 2.0 * s[1:-1] + s[2:]))) * 1000.0 if len(s) > 2 else 0.0


def update_amps(amps, depths_mm, targets):
    """One step of the closed loop: each row's amplitude moves by LOOP_GAIN of its miss (metres), clipped to
    AMP_RANGE_M. Rows with no measure keep their amplitude. Then AMP_SMOOTH passes of a 3-row mean (AMP_SIDE on
    each side, ends kept): rows steered one by one alternate, which shows as waves across the mound."""
    miss = np.asarray(targets, float) - np.asarray(depths_mm, float) / 1000.0
    a = np.clip(np.asarray(amps, float) + LOOP_GAIN * np.where(np.isnan(miss), 0.0, miss), *AMP_RANGE_M)
    for _ in range(AMP_SMOOTH):
        a[1:-1] = AMP_SIDE * a[:-2] + (1.0 - 2.0 * AMP_SIDE) * a[1:-1] + AMP_SIDE * a[2:]
    return a


def laplacian(values, edges, free, rounds, lam):
    """Smooth values (N, k) over edges (E, 2): free vertices move to their neighbours' mean by lam per round."""
    v = np.array(values, float)
    e = np.asarray(edges, int).reshape(-1, 2)
    deg = np.bincount(e.ravel(), minlength=len(v)).astype(float)
    move = np.asarray(free, bool) & (deg > 0)
    for _ in range(rounds):
        acc = np.zeros_like(v)
        np.add.at(acc, e[:, 0], v[e[:, 1]])
        np.add.at(acc, e[:, 1], v[e[:, 0]])
        mean = acc / np.maximum(deg, 1.0)[:, None]
        v[move] += lam * (mean[move] - v[move])
    return v


def smooth_normals(vn, edges, w, rounds):
    """Vertex normals smoothed over the mesh where w > 0, blended back by w, unit length. Only edges whose ends face
    the same way count (a shell's rim joins two layers that face apart)."""
    vn = np.asarray(vn, float)
    e = np.asarray(edges, int).reshape(-1, 2)
    e = e[(vn[e[:, 0]] * vn[e[:, 1]]).sum(1) > 0.5]
    w = np.asarray(w, float)
    s = laplacian(vn, e, w > 0, rounds, SMOOTH_LAMBDA)
    out = vn + w[:, None] * (s - vn)
    return out / np.maximum(np.linalg.norm(out, axis=1), 1e-30)[:, None]


def kernel_average(src, val, dst, radius, sigma):
    """Gaussian-weighted mean of val (N, k) at src (N, 3) for each dst point. It fades out smoothly as the nearest src
    goes from half the radius to the radius (0 past it): a cut at the radius stepped the gold piping by 1 mm."""
    src, val, dst = np.asarray(src, float), np.asarray(val, float), np.asarray(dst, float)
    out = np.zeros((len(dst), val.shape[1]))
    for i in range(0, len(dst), 1024):
        d2 = ((dst[i:i + 1024, None, :] - src[None, :, :]) ** 2).sum(-1)
        k = np.where(d2 <= radius * radius, np.exp(-d2 / (2.0 * sigma * sigma)), 0.0)
        s = k.sum(1)
        near = 1.0 - smoothstep(0.5 * radius, radius, np.sqrt(d2.min(1)))
        out[i:i + 1024] = np.where(s[:, None] > 0, near[:, None] * (k @ val) / np.maximum(s, 1e-30)[:, None], 0.0)
    return out


def rotate_between(a, b, vecs):
    """Turn each vecs[i] by the rotation that takes unit a[i] onto unit b[i] (Rodrigues)."""
    a, b, v = (np.asarray(x, float).reshape(-1, 3) for x in (a, b, vecs))
    axis = np.cross(a, b)
    s = np.linalg.norm(axis, axis=1)
    c = np.clip((a * b).sum(1), -1.0, 1.0)
    k = np.where(s[:, None] > 1e-12, axis / np.maximum(s, 1e-30)[:, None], 0.0)
    return v * c[:, None] + np.cross(k, v) * s[:, None] + k * (k * v).sum(1)[:, None] * (1.0 - c)[:, None]


def barycentric(corners, p):
    """Weights of the corners (k, 3) at point p on their polygon: exact on a triangle, by inverse distance otherwise."""
    corners, p = np.asarray(corners, float), np.asarray(p, float)
    if len(corners) == 3:
        a, b, c = corners
        m = np.array([[np.dot(b - a, b - a), np.dot(b - a, c - a)], [np.dot(b - a, c - a), np.dot(c - a, c - a)]])
        if abs(np.linalg.det(m)) > 1e-30:
            v, w = np.linalg.solve(m, [np.dot(p - a, b - a), np.dot(p - a, c - a)])
            out = np.clip([1.0 - v - w, v, w], 0.0, 1.0)
            return out / out.sum()
    inv = 1.0 / np.maximum(np.linalg.norm(corners - p, axis=1), 1e-9)
    return inv / inv.sum()


def blend_weights(own, body, w, influences=INFLUENCES):
    """own, body: {bone: weight}. Returns (1 - w) own + w body, the strongest influences kept, summing to 1."""
    mix = {k: (1.0 - w) * own.get(k, 0.0) + w * body.get(k, 0.0) for k in set(own) | set(body)}
    top = sorted(((v, k) for k, v in mix.items() if v >= WEIGHT_MIN), reverse=True)[:influences]
    total = sum(v for v, _ in top)
    assert total > 0, (own, body, w)
    return {k: v / total for v, k in top}


def row_targets(rows, table):
    """Target depth (metres) on each row from a target table [(coordinate, depth)] with the coordinate falling."""
    t = sorted(table)
    return np.interp(rows, [k for k, _ in t], [v for _, v in t])


# ---------------------------------------------------------------- Blender side
def _import(bpy, path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    new = [o for o in bpy.data.objects if o not in before]
    arm = [o for o in new if o.type == "ARMATURE"]
    assert len(arm) == 1, (path, arm)
    return arm[0], [o for o in new if o.type == "MESH"]


def _world(bpy, o, evaluated):
    if evaluated:
        dg = bpy.context.evaluated_depsgraph_get()
        m = o.evaluated_get(dg).to_mesh()
    else:
        m = o.data
    co = np.empty(len(m.vertices) * 3)
    m.vertices.foreach_get("co", co)
    polys = [tuple(p.vertices) for p in m.polygons]
    if evaluated:
        o.evaluated_get(dg).to_mesh_clear()
    mw = np.array(o.matrix_world)
    co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
    return co, polys


def _tree(bpy, objs, evaluated=True):
    from mathutils.bvhtree import BVHTree
    co, tris = [], []
    for o in objs:
        c, p = _world(bpy, o, evaluated)
        base = len(co)
        co += c.tolist()
        tris += [[base + i for i in t] for t in p]
    return BVHTree.FromPolygons(co, tris)


def _gaps(tree, pts, reach=0.05):
    """Signed gap (metres, + outside) and the body normal at the nearest point, for each point."""
    from mathutils import Vector
    g = np.full(len(pts), np.nan)
    n = np.zeros((len(pts), 3))
    for i, p in enumerate(pts):
        loc, nor, _, d = tree.find_nearest(Vector(p), reach)
        if loc is None:
            continue
        g[i] = d if (Vector(p) - loc).dot(nor) >= 0 else -d
        n[i] = nor
    return g, n


def _inside_by_ray(tree, pts, normals):
    """True where a ray from the point towards the body (against its normal) first meets a back face."""
    from mathutils import Vector
    out = np.zeros(len(pts), bool)
    for i, (p, n) in enumerate(zip(pts, normals)):
        d = -Vector(n)
        if d.length < 0.5:
            continue
        loc, nor, _, _ = tree.ray_cast(Vector(p) - d * 1e-6, d, 0.05)
        out[i] = loc is not None and nor.dot(d) > 0
    return out


def _set_world(o, co):
    mw = np.array(o.matrix_world)
    loc = (np.asarray(co) - mw[:3, 3]) @ np.linalg.inv(mw[:3, :3]).T
    o.data.vertices.foreach_set("co", loc.ravel())
    o.data.update()


def _normals(me):
    vn = np.empty(len(me.vertices) * 3)
    me.vertex_normals.foreach_get("vector", vn)
    cn = np.empty(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn)
    lv = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    return vn.reshape(-1, 3), cn.reshape(-1, 3), lv


def _edges(me):
    e = np.empty(len(me.edges) * 2, int)
    me.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def _rows(tree, which):
    """Ray profiles of the piece: {row: hit coordinate per RAY_Y} (x for front rows, z for rows from below)."""
    from mathutils import Vector
    out = {}
    for r in (FRONT_ROWS if which == "front" else BELOW_ROWS):
        v = []
        for y in RAY_Y:
            o, d = ((0.5, y, r), (-1.0, 0.0, 0.0)) if which == "front" else ((r, y, 0.4), (0.0, 0.0, 1.0))
            loc, _, _, _ = tree.ray_cast(Vector(o), Vector(d), 1.0)
            v.append(np.nan if loc is None else (loc.x if which == "front" else loc.z))
        out[r] = np.array(v)
    return out


def _measure(tree):
    """Per row: (depth mm, width mm, spoke angle of the centre hit, roundness mm)."""
    res = {}
    for which, sign, hw in (("front", 1, RIDGE_HW_FRONT), ("below", -1, RIDGE_HW_BELOW)):
        for r, v in _rows(tree, which).items():
            d, w, c = crease(RAY_Y, v, sign, hw)
            ang = float(spoke_angle(c, r) if which == "front" else spoke_angle(r, c))
            res[(which, r)] = (d, w, ang, roundness(RAY_Y, v, w / 2000.0 + 0.002) if w > 0 else 0.0)
    return res


def _pose(bpy, arms, name):
    """The review poses (review-t3/review2.py) plus a wide stance, set on every armature alike."""
    from mathutils import Matrix, Quaternion, Vector
    main = arms[0]
    pb, aw = main.pose.bones, main.matrix_world
    for a in arms:
        for b in a.pose.bones:
            b.matrix_basis = Matrix()
    bpy.context.view_layer.update()

    def head(n):
        return aw @ pb[n].head

    def turn(n, q):
        bpy.context.view_layer.update()
        mw = aw @ pb[n].matrix
        h = mw.translation.copy()
        pb[n].matrix = aw.inverted() @ (Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ mw)
        bpy.context.view_layer.update()

    def aim(n, child, to):
        bpy.context.view_layer.update()
        turn(n, (head(child) - head(n)).normalized().rotation_difference(Vector(to).normalized()))

    for s, y in (("L", 1), ("R", -1)):
        if name == "arms":
            aim("Bip001-%s-UpperArm" % s, "Bip001-%s-Forearm" % s, (0.05, 0.35 * y, 1))
        elif name == "squat":
            aim("Bip001-%s-Thigh" % s, "Bip001-%s-Calf" % s, (1, 0.35 * y, 0.12))
            aim("Bip001-%s-Calf" % s, "Bip001-%s-Foot" % s, (-0.55, 0.1 * y, -1))
        elif name == "wide":
            aim("Bip001-%s-Thigh" % s, "Bip001-%s-Calf" % s, (0.0, 0.55 * y, -1))
    if name == "squat":
        turn("Bip001-Spine1", Quaternion((0, 1, 0), math.radians(25)))
        for s, y in (("L", 1), ("R", -1)):
            aim("Bip001-%s-UpperArm" % s, "Bip001-%s-Forearm" % s, (1, 0.2 * y, -0.3))
    for a in arms[1:]:
        for b in a.pose.bones:
            if b.name in pb:
                b.matrix_basis = pb[b.name].matrix_basis.copy()
    bpy.context.view_layer.update()


def _clearance(bpy, body, piece, fabric, drivers, core, zone_idx, orig=None):
    """Worst gaps (metres) in the current pose: core drivers (min, max), every zone vertex (min, also per mesh), the
    count of vertices inside (by find_nearest or by the inward ray). With orig (the places before the refit, rest pose
    only) also "short": the zone vertices under CLEAR_MIN_M where fade() is 1, or under their own gap before (if that
    was less) where the refit fades out. Outside the zone the piece keeps its fit to the old body."""
    tree = _tree(bpy, [body])
    out = {"core_min": np.inf, "core_max": -np.inf, "zone_min": np.inf, "inside": 0, "mesh_min": {}, "short": 0}
    for o in piece:
        idx = zone_idx[o.name]
        if not len(idx):
            continue
        co, _ = _world(bpy, o, True)
        g, n = _gaps(tree, co[idx])
        ins = _inside_by_ray(tree, co[idx], n)
        g = np.where(ins, -np.abs(np.nan_to_num(g, nan=1.0)), g)
        out["inside"] += int((g < 0).sum())
        if orig is not None:
            gb, nb = _gaps(tree, orig[o.name][idx])
            gb = np.where(_inside_by_ray(tree, orig[o.name][idx], nb), -np.abs(np.nan_to_num(gb, nan=1.0)), gb)
            f = fade(zone_weight(orig[o.name][idx]))
            need = np.where(f >= 1.0, CLEAR_MIN_M, np.minimum(CLEAR_MIN_M, np.nan_to_num(gb, nan=CLEAR_MIN_M)) - TOL_M)
            out["short"] += int((np.nan_to_num(g, nan=-1.0) < need).sum())
        out["zone_min"] = min(out["zone_min"], float(np.nanmin(g)))
        k = int(np.nanargmin(g))
        out["mesh_min"][o.name] = [round(float(g[k]) * 1000, 3)] + (co[idx[k]] * 1000).round(1).tolist()
        if o is fabric:
            sel = np.isin(idx, drivers[core])
            if sel.any():
                out["core_min"] = min(out["core_min"], float(np.nanmin(g[sel])))
                out["core_max"] = max(out["core_max"], float(np.nanmax(g[sel])))
    return out


# Cameras of the cover gate, as the body stills: (kind, to the camera). An ortho camera gives the direction to it,
# a perspective camera its place.
COVER_CAMS = {"front": ("ortho", (1.0, 0.0, 0.0)), "lowfront": ("persp", (0.45, 0.08, 0.62)),
              "below": ("persp", (0.25, 0.0, 0.45)), "belowback": ("persp", (-0.3, 0.0, 0.45)),
              "back": ("ortho", (-1.0, 0.0, 0.0))}
COVER_TOP_Z = 1.0  # the crotch cover and the rear patch lie under this (the pasties above)
# shortcut: the rear patch (behind REAR_PATCH_X) is reported, not gated. It is 6 mm wide (cover.py, closet-underwear)
# against a 2 mm thong strap in the butt crack, so from the back it shows beside the strap where the cheeks do not
# hide it (BQ_Panties: 8 points in the rest pose on the cap-free body). Narrow the patch in cover.py or rule on it
# (R-c). open_items() lists every pose where it shows.
REAR_PATCH_X = -0.045


def _cover_seen(bpy, body, objs):
    """Points of the crotch cover and the rear patch a camera of COVER_CAMS sees with the piece worn: face centres and
    corners pulled a sixth towards the centre, facing the camera, with nothing between them and the camera. Returns
    {camera: count} for the crotch cover and for the rear patch (behind REAR_PATCH_X at rest)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    co, tris = [], []
    pts = []
    for o in [body] + list(objs):
        c, _ = _world(bpy, o, True)
        m = o.evaluated_get(dg).to_mesh()
        base = len(co)
        co += c.tolist()
        cover = [i for i, mt in enumerate(o.data.materials) if mt and mt.name.startswith(COVER)] if o is body else []
        rest = _world(bpy, o, False)[0] if o is body else None
        for p in m.polygons:
            vs = list(p.vertices)
            tris.append([base + i for i in vs])
            if p.material_index in cover and rest[vs].mean(0)[2] < COVER_TOP_Z:
                cc = c[vs]
                mid = cc.mean(0)
                nrm = np.cross(cc, np.roll(cc, -1, axis=0)).sum(0)
                nrm /= max(np.linalg.norm(nrm), 1e-30)
                rear = bool(rest[vs].mean(0)[0] < REAR_PATCH_X)
                pts += [(q, nrm, rear) for q in [mid] + list(cc + (mid - cc) / 6.0)]
        o.evaluated_get(dg).to_mesh_clear()
    tree = BVHTree.FromPolygons(co, tris)
    out = {"cover": {}, "rear_patch": {}}
    for name, (kind, v) in COVER_CAMS.items():
        seen = [0, 0]
        for q, nrm, rear in pts:
            to = np.asarray(v, float) if kind == "ortho" else np.asarray(v, float) - q
            far = 10.0 if kind == "ortho" else float(np.linalg.norm(to))
            to = to / np.linalg.norm(to)
            if np.dot(to, nrm) <= 0.0:
                continue
            hit = tree.ray_cast(Vector(q + to * 2e-5), Vector(to), far)[0]
            seen[rear] += hit is None
        out["cover"][name], out["rear_patch"][name] = seen
    return out


# The brief's targets no gate holds, each waiting on a ruling (task-4c-report.md, "Open: rulings needed"):
# R-a the squat and the wide stance: every zone vertex 0.5 mm off every body, the core in BAND_M on the fit body, no
#     crotch cover seen. R-b the zone weights are the skin's (against "keep weights"). R-c no rear patch seen in any
#     pose. R-d the below crease at x 0.040-0.010 0.5-1.0 mm deep and 18-24 mm wide (task-3b-recon-reference.md).
# Once a ruling is in progress.md, turn its items into gates or drop them.
RECON_BELOW = ((0.040, 0.030, 0.020, 0.010), (0.5, 1.0), (18, 24))


def open_items(res, fit_body):
    """[(ruling, what, where, value)] for every miss in res (the run's REFIT JSON, mm) against the open targets
    above. fit_body is the file name of the fit body in the keys of res["clearance_mm"]."""
    out = []
    rows, (d0, d1), (w0, w1) = RECON_BELOW
    for r in rows:
        c = res["crease"]["below %.3f" % r]
        if not (d0 <= c["depth_mm"] <= d1 and w0 <= c["width_mm"] <= w1):
            out.append(("R-d", "below crease off the recon range", r, [c["depth_mm"], c["width_mm"]]))
    if res["rebound"]:
        out.append(("R-b", "zone weights are the skin's", res["piece"], res["rebound"]))
    lo, hi = (v * 1000 for v in BAND_M)
    for key, c in res["clearance_mm"].items():
        body, pose = key.rsplit(" ", 1)
        seen = res["cover_seen"][key]
        if any(seen["rear_patch"].values()):
            out.append(("R-c", "rear patch seen", key, seen["rear_patch"]))
        if pose not in REPORT_POSES:
            continue
        if c["zone_min"] < CLEAR_MIN_M * 1000:
            out.append(("R-a", "zone under 0.5 mm", key, c["mesh_min"]))
        if body == fit_body and not lo <= c["core_min"] <= c["core_max"] <= hi:
            out.append(("R-a", "core off the band", key, [c["core_min"], c["core_max"]]))
        if any(seen["cover"].values()):
            out.append(("R-a", "crotch cover seen", key, seen["cover"]))
    return out


def zone_idx_of(co):
    return np.where(zone_weight(co) > 0)[0]


def _vertex_weights(ob):
    names = {g.index: g.name for g in ob.vertex_groups}
    return [{names[g.group]: g.weight for g in v.groups if g.weight > 0} for v in ob.data.vertices]


def _rebind(bpy, piece, owner, body, orig, cur):
    """Give each zone vertex of the piece the skin's weights at the skin point nearest its refitted place cur (blended
    by zone_weight() of its place before, orig). The place before can lie inside the body or across the groin fold.
    The cover is left out: its weights are a coarse copy (nearest skin vertex), so in the squat it crosses the skin."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    bw = _vertex_weights(body)
    cover = [i for i, m in enumerate(body.data.materials) if m and m.name == COVER]
    polys = [tuple(p.vertices) for p in body.data.polygons if p.material_index not in cover]
    bco, _ = _world(bpy, body, False)
    under = BVHTree.FromPolygons(bco.tolist(), polys)
    changed = 0
    for o in piece:
        w = zone_weight(orig[o.name])
        idx = np.where(w > 0)[0]
        if not len(idx):
            continue
        own = _vertex_weights(o)
        for i in idx:
            loc, _, f, _ = under.find_nearest(Vector(cur[o.name][i]), 0.05)
            corner = polys[f]
            near = {}
            for c, k in zip(corner, barycentric(bco[list(corner)], np.array(loc))):
                for g, v in bw[c].items():
                    near[g] = near.get(g, 0.0) + k * v
            new = blend_weights(own[i], near, min(1.0, BIND_SHARPEN * float(w[i])))
            for g in set(own[i]) - set(new):
                o.vertex_groups[g].remove([int(i)])
            for g, v in new.items():
                assert g in owner[o.name].data.bones, ("no bone for", g, o.name)
                vg = o.vertex_groups.get(g) or o.vertex_groups.new(name=g)
                vg.add([int(i)], v, "REPLACE")
            changed += 1
    return changed


def main():
    import argparse

    import bpy

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bake import export_sbfbx

    ap = argparse.ArgumentParser(prog="refit.py")
    ap.add_argument("body")
    ap.add_argument("piece")
    ap.add_argument("out")
    ap.add_argument("--check", action="append", default=[])
    ap.add_argument("--follow", nargs=2, action="append", default=[], metavar=("PIECE", "OUT"))
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:])
    pid = os.path.splitext(os.path.basename(args.piece))[0]
    assert pid in FABRIC, ("no fabric known for", pid)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    body_arm, body = _import(bpy, args.body)
    assert len(body) == 1, body
    body = body[0]
    arm, piece = _import(bpy, args.piece)
    fabric = [o for o in piece if o.name == FABRIC[pid][0]]
    assert len(fabric) == 1, (pid, [o.name for o in piece])
    fabric = fabric[0]
    for o in piece:
        ev, _ = _world(bpy, o, True)
        base, _ = _world(bpy, o, False)
        assert np.abs(ev - base).max() < 2e-5, ("rest pose moves the mesh", o.name)
    # pieces worn on the fabric (CI_ThongTrim on CI_Thong's edges) ride on it like its own piping
    follow = [(_import(bpy, src), out) for src, out in args.follow]
    owner = {o.name: arm for o in piece}
    for (farm, fobjs), _ in follow:
        for o in fobjs:
            assert o.name not in owner, ("mesh name twice", o.name)
            owner[o.name] = farm
    allm = piece + [o for (_, fobjs), _ in follow for o in fobjs]
    under = _tree(bpy, [body])

    # the drivers: the skin-facing vertices of the fabric
    P0, _ = _world(bpy, fabric, False)
    vn, _, _ = _normals(fabric.data)
    wn = vn @ np.linalg.inv(np.array(fabric.matrix_world)[:3, :3])  # normals to world (inverse transpose)
    wn /= np.linalg.norm(wn, axis=1)[:, None]
    g0_all, n0_all = _gaps(under, P0)
    reach = zone_weight(P0) > 0
    facing = (wn * n0_all).sum(1) < 0 if FABRIC[pid][1] else np.ones(len(P0), bool)
    drivers = np.where(reach & facing & ~np.isnan(g0_all))[0]
    D0 = P0[drivers]
    w = zone_weight(D0)
    core = w >= 1.0
    theta, y = spoke_angle(D0[:, 0], D0[:, 2]), D0[:, 1]
    g0 = g0_all[drivers]
    e = _edges(fabric.data)
    pos = -np.ones(len(P0), int)
    pos[drivers] = np.arange(len(drivers))
    e = pos[e]
    e = e[(e >= 0).all(1)]

    # followers: every other vertex of the piece in reach of the zone
    rest = {}
    for o in allm:
        co, _ = _world(bpy, o, False)
        idx = np.where(zone_weight(co) > 0)[0]
        if o is fabric:
            idx = np.setdiff1d(idx, drivers)
        rest[o.name] = (co, idx)

    # piping and hardware within ATTACH_M of the fabric ride on their nearest fabric face (point and turn)
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    fpolys = [tuple(p.vertices) for p in fabric.data.polygons]
    ftree = BVHTree.FromPolygons(P0.tolist(), fpolys)
    attach = {}
    for o in allm:
        co, idx = rest[o.name]
        if o is fabric or not len(idx):
            continue
        rows = []
        for i in idx:
            loc, nor, f, d = ftree.find_nearest(Vector(co[i]), ATTACH_M)
            if loc is not None:
                # on a quad barycentric() is inverse distance: the offset is taken from that point, so rest is exact
                k = barycentric(P0[list(fpolys[f])], np.array(loc))
                rows.append((i, f, k, np.array(nor), co[i] - k @ P0[list(fpolys[f])], ride_share(d)))
        attach[o.name] = rows

    sw = fade(w)
    own = {o.name for o in piece}
    # the push floor of every follower: CLEAR_M where fade() is 1, its own gap before the refit at the zone edge
    floor = {}
    for o in allm:
        co, idx = rest[o.name]
        gz = np.nan_to_num(_gaps(under, co[idx])[0], nan=CLEAR_M)
        floor[o.name] = clear_floor(gz, fade(zone_weight(co[idx])))

    def build(table):
        P = D0.copy()
        for it in range(FIT_ROUNDS):
            g, n = _gaps(under, P)
            gd = np.maximum(g0 + w * (designed_gap(theta, y, table) - g0), clear_floor(g0, sw))
            # along the body normal smoothed over the fabric: where the nearest body point jumps across the leg
            # crease, neighbours moved along normals far apart and the gusset edge stepped
            n = laplacian(n, e, w > 0, NORMAL_FIT_ROUNDS, SMOOTH_LAMBDA)
            n /= np.maximum(np.linalg.norm(n, axis=1), 1e-30)[:, None]
            P += n * np.nan_to_num(gd - g)[:, None]
            if it < FIT_ROUNDS - 1:
                P = D0 + sw[:, None] * laplacian(P - D0, e, w > 0, SMOOTH_ROUNDS, SMOOTH_LAMBDA)
        moved = {}
        for o in [fabric] + [q for q in allm if q is not fabric]:
            co, idx = rest[o.name]
            new = co.copy()
            if o is fabric:
                new[drivers] = P
            if len(idx):
                sf = fade(zone_weight(co[idx]))[:, None]
                new[idx] += sf * kernel_average(D0, P - D0, co[idx], FOLLOW_RADIUS_M, FOLLOW_SIGMA_M)
                fab = moved.get(fabric.name)
                for i, f, k, n0, d0, r in attach.get(o.name, []):
                    c = list(fpolys[f])
                    n1 = np.cross(fab[c[1]] - fab[c[0]], fab[c[2]] - fab[c[0]])
                    n1 = n1 / max(np.linalg.norm(n1), 1e-30) * (1.0 if np.dot(n1, n0) >= 0 else -1.0)
                    new[i] = r * (k @ fab[c] + rotate_between(n0, n1, d0)[0]) + (1.0 - r) * new[i]
                oe = _edges(o.data)
                free = np.zeros(len(co), bool)
                free[idx] = True
                for _ in range(PUSH_ROUNDS):
                    g, n = _gaps(under, new[idx])
                    push = np.zeros_like(co)
                    push[idx] = n * np.maximum(0.0, floor[o.name] - np.nan_to_num(g, nan=CLEAR_M))[:, None]
                    sm = laplacian(push, oe, free, 2, SMOOTH_LAMBDA)
                    new[idx] += np.where(np.linalg.norm(push[idx], axis=1)[:, None] > 0, push[idx], sf * sm[idx])
                    if o.name not in own:
                        # a --follow piece's moves are smoothed over its mesh between pushes: pushes of single
                        # vertices folded CI_ThongTrim faces at the gusset edge
                        mv = laplacian(new - co, oe, free, SMOOTH_ROUNDS, SMOOTH_LAMBDA)
                        new[idx] = co[idx] + sf * mv[idx] + (1.0 - sf) * (new[idx] - co[idx])
                g, n = _gaps(under, new[idx])
                new[idx] += n * np.maximum(0.0, floor[o.name] - np.nan_to_num(g, nan=CLEAR_M))[:, None]
            moved[o.name] = new
        return moved

    def apply(moved):
        for o in allm:
            _set_world(o, moved[o.name])

    def piece_tree():
        return _tree(bpy, piece, evaluated=False)

    # closed loop on the groove amplitude, one amplitude per measured row
    keys = [("front", r) for r in FRONT_ROWS] + [("below", r) for r in BELOW_ROWS]
    targets = np.concatenate([row_targets(FRONT_ROWS, CREASE_FRONT), row_targets(BELOW_ROWS, CREASE_BELOW)])
    orig = {o.name: rest[o.name][0].copy() for o in allm}
    apply(orig)
    m = _measure(piece_tree())
    angle = np.array([m[k][2] for k in keys])
    amps = np.zeros(len(keys))
    ends = [(float(spoke_angle(0.06, END_FRONT_Z)), 0.0), (float(spoke_angle(END_BELOW_X, 0.92)), 0.0)]
    print("REFIT before", {"%s %.3f" % k: (round(m[k][0], 2), round(m[k][1], 1)) for k in keys})
    for rnd in range(CREASE_ROUNDS + 1):
        table = list(zip(angle, amps)) + ends
        moved = build(table)
        apply(moved)
        m = _measure(piece_tree())
        depth = np.array([m[k][0] for k in keys])
        print("REFIT round", rnd, "depth", depth.round(2).tolist(), "amp mm", (amps * 1000).round(2).tolist())
        if rnd < CREASE_ROUNDS:
            amps = update_amps(amps, depth, targets)
            angle = np.array([m[k][2] if not np.isnan(m[k][2]) else angle[i] for i, k in enumerate(keys)])
    apply(orig)
    nrm = {o.name: _normals(o.data) for o in allm}
    apply(moved)
    for o in allm:
        vn0, cn0, lv = nrm[o.name]
        vn1 = smooth_normals(_normals(o.data)[0], _edges(o.data), zone_weight(orig[o.name]), NORMAL_ROUNDS)
        new = rotate_between(vn0[lv], vn1[lv], cn0)
        o.data.normals_split_custom_set((new / np.linalg.norm(new, axis=1)[:, None]).tolist())

    rebound = _rebind(bpy, allm, owner, body, orig, moved)
    fails = []

    def gate(ok, *why):
        if not ok:
            fails.append(why)

    # gates: crease rows
    res = {"rebound": rebound, "piece": pid, "drivers": int(len(drivers)), "core_drivers": int(core.sum()),
           "amp_mm": dict(zip(["%s %.3f" % k for k in keys], (amps * 1000).round(3).tolist())), "crease": {}}
    for which, gates in (("front", CREASE_GATE_FRONT), ("below", CREASE_GATE_BELOW)):
        for r, lo, hi, widths in gates:
            d, wd, _, rd = m[(which, r)]
            res["crease"]["%s %.3f" % (which, r)] = {"depth_mm": round(d, 3), "width_mm": round(wd, 1),
                                                     "round_mm": round(rd, 3)}
            gate(lo <= d <= hi, "crease depth", which, r, d)
            gate(widths is None or d <= 0.3 or widths[0] <= wd <= widths[1], "crease width", which, r, wd)
            gate(rd <= ROUND_MM, "crease not rounded", which, r, rd)
    # gate: piping and hardware stay outside the fabric. A vertex is inside the shell when a ray from it towards the
    # body first meets the fabric from behind (the inward ray test). None outside before may be inside after.
    res["outside_fabric_lost"] = 0
    if FABRIC[pid][1]:
        from mathutils.bvhtree import BVHTree
        polys = [tuple(p.vertices) for p in fabric.data.polygons]
        t0, t1 = (BVHTree.FromPolygons(c.tolist(), polys) for c in (orig[fabric.name], moved[fabric.name]))
        for o in allm:
            idx = zone_idx_of(orig[o.name])
            if o is fabric or not len(idx):
                continue
            _, n = _gaps(under, orig[o.name][idx])
            sunk = ~_inside_by_ray(t0, orig[o.name][idx], n) & _inside_by_ray(t1, moved[o.name][idx], n)
            # a ray grazing the strap in the butt crack can flip on a vertex that kept its distance to the fabric
            d0, d1 = (np.abs(_gaps(t, c[idx], 0.01)[0]) for t, c in ((t0, orig[o.name]), (t1, moved[o.name])))
            lost = int((sunk & ~(np.abs(d1 - d0) <= RIDE_TOL_M)).sum())
            res["outside_fabric_lost"] += lost
            gate(lost == 0, "piping or hardware sinks into the fabric", o.name, lost)
    disp = {o.name: float(np.linalg.norm(moved[o.name] - orig[o.name], axis=1).max() * 1000) for o in allm}
    res["max_move_mm"] = {k: round(v, 3) for k, v in disp.items() if v > 0}
    # gates: the refit is smooth (no step across an edge) and folds no face
    res["edge_step"], res["flipped"] = {}, {}
    for o in allm:
        st, at = edge_steps(orig[o.name], moved[o.name], _edges(o.data))
        fl = flipped(orig[o.name], moved[o.name], [tuple(p.vertices) for p in o.data.polygons])
        res["edge_step"][o.name], res["flipped"][o.name] = round(st, 3), fl
        gate(st <= STEP_MAX, "a step across an edge", o.name, st, at, zone_weight(at)[0] if at is not None else 0)
        gate(fl == 0, "folded faces", o.name, fl)
    # gates: clearance and the cover in every pose, on the fit body and on each check body
    zone_idx = {o.name: zone_idx_of(orig[o.name]) for o in allm}
    res["clearance_mm"], res["cover_seen"] = {}, {}
    checks = [(args.body, body, body_arm)]
    for path in args.check:
        a, b = _import(bpy, path)
        checks.append((path, b[0], a))
    for path, b, a in checks:
        for pose in POSES:
            _pose(bpy, [a, arm] + [f[0][0] for f in follow], pose)
            c = _clearance(bpy, b, allm, fabric, drivers, core, zone_idx, None if pose in REPORT_POSES else orig)
            seen = _cover_seen(bpy, b, allm)
            key = "%s %s" % (os.path.basename(path), pose)
            res["clearance_mm"][key] = {k: (round(v * 1000, 3) if isinstance(v, float) else v) for k, v in c.items()}
            res["cover_seen"][key] = seen
            _pose(bpy, [a, arm] + [f[0][0] for f in follow], "rest")
            if pose in REPORT_POSES:
                continue
            gate(not any(seen["cover"].values()), "crotch cover seen", key, seen)
            gate(c["short"] == 0, "too close to the body", key, c)
            if b is body:
                gate(BAND_M[0] <= c["core_min"] and c["core_max"] <= BAND_M[1], "core off the band", key, c)
    for path, b, a in checks[1:]:
        bpy.data.objects.remove(b)
        bpy.data.objects.remove(a)
    import json
    res["open"] = open_items(res, os.path.basename(args.body))
    print("REFIT", json.dumps(res))
    for o in res["open"]:
        print("REFIT OPEN", o)
    for f in fails:
        print("REFIT GATE FAILED", f)
    assert not fails, "%d gates failed, nothing written" % len(fails)
    for objs, a, out in [(piece, arm, args.out)] + [(fobjs, farm, out) for (farm, fobjs), out in follow]:
        tmp = os.path.splitext(out)[0] + ".partial.fbx"
        export_sbfbx(bpy, objs, a, tmp)
        os.replace(tmp, out)


if __name__ == "__main__":
    main()
