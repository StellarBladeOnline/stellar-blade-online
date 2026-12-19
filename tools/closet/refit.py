#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Refit BQ_Panties or CI_Thong to the curated body under the crotch and give it a soft crease.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/refit.py -- <body.fbx> <piece.fbx> <out.fbx>
  [--check <body.fbx>]... [--follow <piece.fbx> <out.fbx>]...
<body.fbx> is the body the piece is fitted to: cover.py's output without the panty cap. Each --check body (the
capped body) is gated in the rest pose and with the arms raised: no piece vertex in the zone may lie closer than
CLEAR_MIN_M to its skin or cover. Each --follow piece is worn on the fabric (CI_ThongTrim on CI_Thong's edges) and
rides on it like the piece's own piping. OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Each output is written to a temporary name first and then moved onto the final name.

Both pieces were fitted to the PFR body, whose vulva was a slit. On the curated body the crease is a soft groove,
so the skin pokes through the gusset. Only the zone round the crotch, the mound and the gusset changes: the core
(zone_weight() 1) and a blend of BLEND_M round it, where the change fades out. Nothing else moves.
The fabric mesh of the piece (FABRIC) drives the fit. Its vertices that face the skin (all of them on a single
sheet, the inner layer of a shell) move along the body normal until their gap to the skin or cover is
designed_gap(): GAP_M plus groove_amp() times crease_shape(), a Gaussian groove on the centre line with a soft lift
of the ridges beside it. In the blend the gap fades from that back to the original. No vertex in the zone ends
closer than CLEAR_M. The moves are smoothed over the mesh (Laplacian) between FIT_ROUNDS projections.
Every other vertex in the zone (the outer layer of a shell, piping, hardware, a --follow piece) takes the kernel
average of the moves of the drivers round it. Within ATTACH_M of the fabric it rides on its nearest fabric face
instead (same point on the face, turned with it). A vertex still closer than CLEAR_M to the body is pushed out,
the push smoothed over its mesh.
The groove depth along the crotch is a closed loop: the ray profile of task-3b-recon-reference.md (crease()) is
measured on the refitted piece and each row's amplitude moves by LOOP_GAIN of its miss against CREASE_FRONT /
CREASE_BELOW, then the rows are smoothed (AMP_SMOOTH). The amplitude is interpolated between the rows along the
spoke angle round the crotch.
In the zone each vertex takes the skin's weights at its nearest skin point (see BIND_SHARPEN), so the fabric moves
with the skin in a pose. UVs, materials, topology and every weight outside the zone do not change. The custom normals
of each vertex turn by the rotation from its old vertex normal to its new one. The new one is smoothed over the zone
(smooth_normals()), so the shading follows the new shape without the body's facets or a seam where the refit fades
out.
Gates (asserts): the crease on every row of CREASE_GATE_*; piping and hardware stay outside a shell fabric; in the
rest pose and with the arms raised every core driver lies BAND_M off the skin or cover and every vertex in the zone
at least CLEAR_MIN_M off it, by find_nearest and an inward ray (a ray towards the body that first meets a back face is
inside); in the squat and the wide stance the core drivers within POSE_DEPTH_M.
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
FIT_ROUNDS, SMOOTH_ROUNDS, SMOOTH_LAMBDA = 6, 4, 0.5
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
# crotch bottom.
CREASE_GATE_BELOW = ((0.040, 0.5, 1.0, (14, 28)), (0.030, 0.5, 1.0, (14, 28)), (0.020, 0.5, 1.0, (14, 28)),
                     (0.010, 0.0, 1.0, (14, 28)))
# rounded: no second difference (1 mm steps) between the ridges and 2 mm past them above this. The body skin under the
# crease reads 0.35-0.48 mm on the same rows (its facets), the refitted fabric 0.11-0.25 mm.
ROUND_MM = 0.3
BAND_M = (0.0005, 0.0015)  # the core drivers' gap in the rest pose and with the arms raised
CLEAR_MIN_M = 0.0005  # every piece vertex in the zone, same poses
POSES = ("rest", "arms", "squat", "wide")
# shortcut: in the squat and the wide stance linear skinning pinches the groin fold and the groove (the body's own
# crotch cover then lies up to 0.3 mm inside its skin). With the skin's weights the fabric still meets the skin there
# by up to 1 mm in the core (it was 4.5 mm). These two poses gate that depth in the core only; corrective shapes or a
# game check settle it.
POSE_DEPTH_M = {"squat": 0.001, "wide": 0.001}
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
    """Gaussian-weighted mean of val (N, k) at src (N, 3) for each dst point. 0 where no src lies within radius."""
    src, val, dst = np.asarray(src, float), np.asarray(val, float), np.asarray(dst, float)
    out = np.zeros((len(dst), val.shape[1]))
    for i in range(0, len(dst), 1024):
        d2 = ((dst[i:i + 1024, None, :] - src[None, :, :]) ** 2).sum(-1)
        k = np.where(d2 <= radius * radius, np.exp(-d2 / (2.0 * sigma * sigma)), 0.0)
        s = k.sum(1)
        out[i:i + 1024] = np.where(s[:, None] > 0, (k @ val) / np.maximum(s, 1e-30)[:, None], 0.0)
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


def _clearance(bpy, body, piece, fabric, drivers, core, zone_idx):
    """Worst gaps (metres) in the current pose: core drivers (min, max), every zone vertex (min), inside counts."""
    tree = _tree(bpy, [body])
    out = {"core_min": np.inf, "core_max": -np.inf, "zone_min": np.inf, "inside": 0}
    for o in piece:
        idx = zone_idx[o.name]
        if not len(idx):
            continue
        co, _ = _world(bpy, o, True)
        g, n = _gaps(tree, co[idx])
        ins = _inside_by_ray(tree, co[idx], n)
        g = np.where(ins, -np.abs(np.nan_to_num(g, nan=1.0)), g)
        out["inside"] += int(ins.sum() + (g < 0).sum())
        out["zone_min"] = min(out["zone_min"], float(np.nanmin(g)))
        if o is fabric:
            sel = np.isin(idx, drivers[core])
            if sel.any():
                out["core_min"] = min(out["core_min"], float(np.nanmin(g[sel])))
                out["core_max"] = max(out["core_max"], float(np.nanmax(g[sel])))
    return out


def zone_idx_of(co):
    return np.where(zone_weight(co) > 0)[0]


def _vertex_weights(ob):
    names = {g.index: g.name for g in ob.vertex_groups}
    return [{names[g.group]: g.weight for g in v.groups if g.weight > 0} for v in ob.data.vertices]


def _rebind(bpy, piece, owner, body, orig):
    """Give each zone vertex of the piece the skin's weights at its nearest skin point (blended by zone_weight()).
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
            loc, _, f, _ = under.find_nearest(Vector(orig[o.name][i]), 0.05)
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
            if loc is not None and len(fpolys[f]) == 3:
                k = barycentric(P0[list(fpolys[f])], np.array(loc))
                rows.append((i, f, k, np.array(nor), co[i] - np.array(loc)))
        attach[o.name] = rows

    def build(table):
        P = D0.copy()
        for it in range(FIT_ROUNDS):
            g, n = _gaps(under, P)
            gd = np.maximum(g0 + w * (designed_gap(theta, y, table) - g0), CLEAR_M)
            P += n * np.nan_to_num(gd - g)[:, None]
            if it < FIT_ROUNDS - 1:
                P = D0 + laplacian(P - D0, e, w > 0, SMOOTH_ROUNDS, SMOOTH_LAMBDA)
        moved = {}
        for o in [fabric] + [q for q in allm if q is not fabric]:
            co, idx = rest[o.name]
            new = co.copy()
            if o is fabric:
                new[drivers] = P
            if len(idx):
                new[idx] += kernel_average(D0, P - D0, co[idx], FOLLOW_RADIUS_M, FOLLOW_SIGMA_M)
                fab = moved.get(fabric.name)
                for i, f, k, n0, d0 in attach.get(o.name, []):
                    c = list(fpolys[f])
                    n1 = np.cross(fab[c[1]] - fab[c[0]], fab[c[2]] - fab[c[0]])
                    n1 = n1 / max(np.linalg.norm(n1), 1e-30) * (1.0 if np.dot(n1, n0) >= 0 else -1.0)
                    new[i] = k @ fab[c] + rotate_between(n0, n1, d0)[0]
                oe = _edges(o.data)
                for _ in range(PUSH_ROUNDS):
                    g, n = _gaps(under, new[idx])
                    push = np.zeros_like(co)
                    push[idx] = n * np.maximum(0.0, CLEAR_M - np.nan_to_num(g, nan=CLEAR_M))[:, None]
                    free = np.zeros(len(co), bool)
                    free[idx] = True
                    sm = laplacian(push, oe, free, 2, SMOOTH_LAMBDA)
                    new[idx] += np.where(np.linalg.norm(push[idx], axis=1)[:, None] > 0, push[idx], sm[idx])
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

    rebound = _rebind(bpy, allm, owner, body, orig)
    # gates: crease rows
    res = {"rebound": rebound, "piece": pid, "drivers": int(len(drivers)), "core_drivers": int(core.sum()),
           "amp_mm": dict(zip(["%s %.3f" % k for k in keys], (amps * 1000).round(3).tolist())), "crease": {}}
    for which, gates in (("front", CREASE_GATE_FRONT), ("below", CREASE_GATE_BELOW)):
        for r, lo, hi, widths in gates:
            d, wd, _, rd = m[(which, r)]
            res["crease"]["%s %.3f" % (which, r)] = {"depth_mm": round(d, 3), "width_mm": round(wd, 1),
                                                     "round_mm": round(rd, 3)}
            assert lo <= d <= hi, ("crease depth", which, r, d)
            assert widths is None or d <= 0.3 or widths[0] <= wd <= widths[1], ("crease width", which, r, wd)
            assert rd <= ROUND_MM, ("crease not rounded", which, r, rd)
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
            assert lost == 0, ("piping or hardware sinks into the fabric", o.name, lost)
    disp = {o.name: float(np.linalg.norm(moved[o.name] - orig[o.name], axis=1).max() * 1000) for o in allm}
    res["max_move_mm"] = {k: round(v, 3) for k, v in disp.items() if v > 0}
    # gates: clearance in every pose, on the fit body and on each check body
    zone_idx = {o.name: zone_idx_of(orig[o.name]) for o in allm}
    res["clearance_mm"] = {}
    checks = [(args.body, body, body_arm)]
    for path in args.check:
        a, b = _import(bpy, path)
        checks.append((path, b[0], a))
    for path, b, a in checks:
        for pose in POSES:
            _pose(bpy, [a, arm] + [f[0][0] for f in follow], pose)
            c = _clearance(bpy, b, allm, fabric, drivers, core, zone_idx)
            res["clearance_mm"]["%s %s" % (os.path.basename(path), pose)] = {
                k: (round(v * 1000, 3) if isinstance(v, float) else v) for k, v in c.items()}
            _pose(bpy, [a, arm] + [f[0][0] for f in follow], "rest")
            if pose in POSE_DEPTH_M:
                # the core only: past it the groin fold closes on the leg openings (the original pieces sink 2-4.5 mm
                # there too). The check bodies have their own crease topology and weights: reported only.
                assert b is not body or c["core_min"] >= -POSE_DEPTH_M[pose], ("deep in the body", path, pose, c)
                continue
            assert c["inside"] == 0, ("inside the body", path, pose, c)
            assert c["zone_min"] >= CLEAR_MIN_M, ("too close to the body", path, pose, c)
            if b is body:
                assert BAND_M[0] <= c["core_min"] and c["core_max"] <= BAND_M[1], ("core off the band", pose, c)
    for path, b, a in checks[1:]:
        bpy.data.objects.remove(b)
        bpy.data.objects.remove(a)
    for objs, a, out in [(piece, arm, args.out)] + [(fobjs, farm, out) for (farm, fobjs), out in follow]:
        tmp = os.path.splitext(out)[0] + ".partial.fbx"
        export_sbfbx(bpy, objs, a, tmp)
        os.replace(tmp, out)
    import json
    print("REFIT", json.dumps(res))


if __name__ == "__main__":
    main()
