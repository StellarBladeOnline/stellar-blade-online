#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Give the baked body its soft crotch crease and add the minimal cover layer (pasties, crotch cover).

Run: blender -b --factory-startup -P tools/closet/cover.py -- <baked fitbase.fbx> <out.fbx> <T_FitBase_Nipples_A.png>
  [<panty.fbx> ...]
The .png (build/fb49/tex2) holds the areola pigment the pasties are sized from.
Each panty given (BQ_Panties, CI_Thong from the pieces folder) caps the crease: it stays CAP_GAP_M under its inner
surface, so the crotch cover never shows through it.
OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx> with the slots MI_Basebody_V02_F2, MI_CH_P_EVE_43, MI_FitBase_Detail, MI_SBO_Cover
and <out.fbx without extension>.json (crease and cover numbers). Both go to a temporary name first and are then
moved onto the final name, so a reader never sees half a file.

How the PFR body lays out MI_FitBase_Detail (looked at in renders): one areola ring around each
MI_FitBase_Nipples patch, the navel, one crotch island (vulva, anus, the start of the butt crack and two
inner thigh flaps) and a few small hip islands. The selection works on edge-connected Detail islands:
nipple islands touch MI_FitBase_Nipples faces, the navel is the highest centre island,
the crotch island is the centre island below the navel that holds the vulva box (VULVA_*).
The nipples keep the PFR shape: their faces only move to the MI_Basebody slot.
The vulva becomes a soft crease: a smooth groove with no labia and no slit. Every vertex is placed along a spoke,
a ray in the x-z plane from the lateral axis through SPOKE_X, SPOKE_Z. Per spoke angle an envelope (a convex arc
fitted on the lips beside the slit, see envelope()) bridges the slit. groove_depth() and groove_sigma() give the
Gaussian groove that is cut into it. The row fits are averaged along the spoke angle (smooth_rows).
The hidden inside (faces more than DEEP_M under the body's surface near the centre line) is removed. Its openings
are filled. The middle band of each row (slit, walls, lips, the fill) gets its place on the spoke grid from a
membrane solve (fair, order 1), so it spreads over the groove floor without folding. Vertices closer than JAM_M
are merged and the solve runs again until none are left. Long fill triangles are poked until no edge is longer
than FILL_EDGE_M. The rest of the island lifts to the envelope and takes the groove, by its weight.
Faces with no area and loose vertices are removed. The band normals are smoothed (the shape stays).
The nipple patch and the areola ring keep their shape. They take the body texture (UVs fitted from the body around).
Each pasty covers the areola pigment and a margin (AREOLA_*, PASTY_*): rings of points laid onto the skin from above
along the nipple axis, PUSH_M off it, the outer edge feathered onto the skin (pasty_push). Its rim follows the
pigment edge, smoothed (RIM_HARMONICS). The crotch cover copies the crease round the centre line (CROTCH_COVER_*).
The anus patch copies the crack round the anus as wide as each panty hides it (ANUS_*, HIDE_CAMS). Both sit PUSH_M
off the skin along a smoothed vertex normal and are cut out along a smooth line (rounded_box). No cover vertex but
the pasty rims (on the skin) lies closer than CLEAR_MIN_M to the skin.
Run without a panty the crease is not capped and the anus patch is not checked: the script warns.
"""
import json
import math
import os
import sys

WELD_M = 0.00001  # split seam vertices closer than this are one vertex
CENTRE_M = 0.005  # |lateral| below 0.5 cm is the body's centre line
# The areola pigment is painted in T_FitBase_Nipples_A, the texture of the MI_FitBase_Nipples patch (r 26 mm).
# T_FitBase_Body_A and T_FitBase_Detail_A hold no pigment around the nipple. The areola cone (bake.py, to r 23 mm)
# is shape only.
# The build samples Nipples_A through the patch UVs every AREOLA_SAMPLE_M over the patch, each sample weighted by its
# area. Pigment index: 1 is the mean colour at AREOLA_FULL_M from the patch centre, 0 the mean skin at AREOLA_SKIN_M.
# The pigment centre is the area-weighted centre of index over 0.5 (about 2 mm off the patch centre). Its edge in
# each of AREOLA_SECTORS sectors lies past the sector's 0.5 line (rings of AREOLA_STEP_M) by the fade from 0.5 down to
# AREOLA_LEVEL of the way from the skin to the areola (under that the colour differs from the skin by a few 1/255).
AREOLA_SAMPLE_M, AREOLA_FULL_M, AREOLA_SKIN_M = 0.0003, (0.008, 0.011), (0.019, 0.024)
AREOLA_SECTORS, AREOLA_STEP_M, AREOLA_LEVEL = 32, 0.00025, 0.15
AREOLA_ROUND_M = 0.0003  # the centre of the index 0.5 contour lies within this of the pigment centre (a round areola)
RIM_HARMONICS = 3  # the rim follows the edge smoothed to this many harmonics round the nipple
PASTY_MARGIN_M = (0.001, 0.002)  # the pasty reaches this far past the pigment edge in every direction, no less, no more
PASTY_SEGMENTS = 64  # points per pasty ring (the rim: 1.6 mm apart)
# the feather's rings (from its start to the rim) take this many times PASTY_SEGMENTS points: past the areola edge the
# skin bulges about 0.05 mm over a 1.6 mm chord, more than the feather's last ring stands off it
PASTY_EDGE_SPLIT = 2
PASTY_RINGS_M = (0.0003, 0.007, 0.001)  # ring spacing out to the second value (the nipple), about the spacing past it
PASTY_TOP_M, PASTY_FROM_M = 0.02, 0.001  # a pasty point looks for the skin from this far above the plane and
# comes down onto it from this far above the skin
PASTY_BALL_M = 0.0008  # the pasty is laid on like a ball this big rolled over the skin: it bridges the slit at the
# nipple tip (narrower than the ball) and stays PUSH_M off flat skin
# the pasty's outer edge feathers onto the skin: over this much inside the rim its height off the skin falls from
# PUSH_M to 0 (pasty_push), so no lip shows on flat skin. It is less than PASTY_MARGIN_M[0]: over the pigment the
# pasty keeps its full PUSH_M. PASTY_FEATHER_ROWS rings lie inside the feather (pasty_rows): the edge ramps over
# several rows, not one bevel row
PASTY_FEATHER_M, PASTY_FEATHER_ROWS = 0.0009, 3
# The patch and the areola ring leave their own textures for the body's (MI_Basebody, T_FitBase_Body_A, plain skin
# there): their UVs come from a cubic fit of the body UVs in this ring around the nipple (plane radius, metres).
UV_FIT_M = (0.030, 0.055)
UV_DEPTH_M = 0.030  # and within this along the nipple axis (the breast, not the arm or the other breast)
UV_FIT_MIN = 100  # the ring holds at least this many body UV corners (a few hundred on this body)
# the cover sits this far off the skin along the vertex normals. CI_Tee clears the restored nipple by 0.71 mm.
PUSH_M = 0.0003
TINY_MM2 = 0.05  # faces below this area are not checked for turning over
PUSH_SMOOTH = 4  # rounds of smoothing of the push direction
SLIVER_M = 0.00015  # crease vertices closer than this become one at the end
JAM_M = 0.0005  # band vertices closer than this become one
# vulva box in world metres (+X front, Y lateral, Z up), read from renders and ray profiles of the baked body: the
# painted slit ends at x -0.035, the slit at x -0.041. From x -0.042 back the perineum is a smooth wide groove,
# from x -0.056 the butt crack.
# The inner thigh flaps hang below z 0.915.
VULVA_BACK_M, VULVA_HALF_M, VULVA_LOW_M = -0.058, 0.02, 0.915
# spoke axis (lateral, through the pelvis): the crotch surface lies 52-67 mm from it from the mound to the perineum
SPOKE_X, SPOKE_Z = 0.0, 0.975
SPOKE_R = 0.055  # metres per radian of spoke angle in the membrane solve: keeps the grid near its true scale
RAY_START_M = 0.10  # spoke rays start this far from the axis
ROW_DEG, ROW_FROM, ROW_TO = 0.5, -170.0, -5.0  # spoke angles sampled for the envelope and the hull
CAP_GAP_M = 0.0006  # the crease stays this far under the panties' inner surface (cover push plus 0.3 mm)
CAP_SMOOTH = 4  # the cap grid is smoothed over this many samples on each side
CAP_FROM_M, CAP_REACH_M = 0.003, 0.02  # the cap ray starts this far under the body and reaches this far
ROW_SMOOTH = 4  # row fits are averaged over this many rows on each side
ROW_Y_MM, ROW_HALF_MM = 0.5, 16.0  # lateral samples per spoke, and how far out: past 16 mm the body stays
LIP_FROM_M = 0.005  # the envelope is fitted on the lips from here out; inside lies the slit
DEEP_M = 0.001  # a face this far under the body's own surface is inside (slit walls under the lips, the canal)
DEEP_HALF_M = 0.006  # and within this of the centre line
FILL_EDGE_M = 0.0015  # longest edge in the fill of the removed inside
LIFT_MAX_M = 0.001  # outside the middle band a vertex lifts to the arc by at most this
BAND = 0.55  # the middle band of a spoke row (slit, walls, inner lips): |lateral| below BAND x its lip width
LOBE_Y_M = 0.008  # the lip point of a spoke (lateral offset) that picks its depth and window
# groove depth along the midline as the ray grid measures it (front rays along -X by z, below rays along +Z by x,
# metres). From task-3b-recon-nipples.md (BQ_Panties) capped by Stellar Blade's own panty and inner suit
# (task-3b-recon-reference.md): 0.5-1.2 mm at z 950-942, 0.5-1.0 mm underneath at x 40-10, 0 by x 0.
# Each table is at or under its cap. groove_depth() turns them into a depth along the spoke.
GROOVE_FRONT = ((0.954, 0.0), (0.950, 0.0010), (0.946, 0.0012), (0.930, 0.0012))  # (z, depth), z falling
# 0.7 mm at x 40: there the ray profile reads about 0.3 mm more than the groove (the lip shape beside it)
GROOVE_BELOW = ((0.040, 0.0007), (0.030, 0.0010), (0.010, 0.0010), (0.0, 0.0))  # (x, depth), x falling
GROOVE_SPLIT_Z = 0.930  # above it the front table applies, below it the underneath table
SIGMA_FRONT, SIGMA_BELOW, SIGMA_X = 0.0064, 0.0055, (0.020, 0.030)  # Gaussian sigma; blends over SIGMA_X
WINDOW_Z = (0.958, 0.952)  # the crease starts on the mound: 0 above the first z, full below the second
WINDOW_X = (-0.052, -0.044)  # and ends on the perineum: 0 behind the first x, full in front of the second
# The crotch cover and the anus patch are cut out of a copy of the skin along a smooth line: the zero line of
# rounded_box() over the distances past the box's sides (|lateral| - half width first), corners rounded by the last
# value.
CROTCH_COVER_HALF_M = 0.008  # the crotch cover: the crease within this of the centre line
# The cover ends at x -0.040, behind the painted slit (x -0.035). The crotch cover must stay hidden under both panties.
CROTCH_COVER_TOP_M, CROTCH_COVER_BACK_M, CROTCH_COVER_ROUND_M = 0.958, -0.040, 0.003
# The anus (x -0.051 to -0.074, z 0.930-0.946) lies inside the butt crack. Its patch is a capsule along the crack over
# ANUS_X_M (z under ANUS_TOP_M), as wide as every panty given lets it stay hidden from every HIDE_CAMS camera:
# the widest of ANUS_HALF_M (beside the BQ_Panties strap the skin shows from |y| 2.5-2.7 mm at x -0.061).
ANUS_X_M, ANUS_TOP_M, ANUS_HALF_M = (-0.0765, -0.048), 0.955, (0.004, 0.0035, 0.003, 0.00275, 0.0025, 0.00225)
ANUS_CORE_X_M, ANUS_CORE_HALF_M = (-0.0745, -0.050), 0.0025  # the patch must cover every vertex in here
CUT_MARGIN_M = 0.0015  # the skin copied for a cover reaches this far past its cut line
CUT_SNAP = 0.15  # a cut that crosses an edge this close to one end (share of the edge) moves that end onto the line
# Cameras the cover must stay hidden from under each panty (world metres): (name, eye point or None, direction to the
# eye or None). back, belowback and below are the body stills; backlow, crotchbelow, p_under and rear34 the review
# cameras. shortcut: from close behind (0.6 m) a sliver of 1-2 px (0.4 mm/px) shows in the BQ_Panties strap's notch at
# x -0.060 even at |y| 2 mm, where the anus itself reaches |y| 2.0 mm (x -0.061); refit BQ_Panties' strap there.
HIDE_CAMS = (("back", None, (-1.0, 0.0, 0.0)), ("belowback", (-0.3, 0.0, 0.45), None),
             ("below", (0.25, 0.0, 0.45), None), ("backlow", None, (-0.9389, 0.0, -0.3442)),
             ("crotchbelow", None, (0.0665, 0.0, -0.9978)),
             ("p_under", (0.12, 0.0, 0.55), None), ("rear34L", (-0.45, 0.25, 0.6), None),
             ("rear34R", (-0.45, -0.25, 0.6), None))
CLEAR_MIN_M = 0.00015  # every cover vertex lies at least this far from the skin (PUSH_M is the target)
CLEAR_STEP_M, CLEAR_REACH_M = 0.00001, 0.001  # a cover vertex too close to the skin moves out in these steps,
# at most this far
CLEAR_ROUNDS = 30  # rounds of moving close cover vertices off the skin
ZERO_MM2 = 1e-4  # a face under this has no area (the smallest PFR face, at the nipple tip, has 0.0011 mm2)
NORMAL_SMOOTH = 4  # rounds of smoothing of the band normals (the poked fill on the crease midline)
# the crease as Stellar Blade's own panty and inner suit show it (task-3b-recon-reference.md), on the same ray grid:
# front rays along -X at z (falling), below rays along +Z at x (falling). Caps of the depth in metres.
PROFILE_FRONT = ((0.958, 0.0005), (0.950, 0.0012), (0.942, 0.0012), (0.934, 0.0023), (0.930, 0.0023))
PROFILE_BELOW = ((0.040, 0.0010), (0.010, 0.0010), (0.0, 0.0003))  # 0.3 mm: the recon's "no crease" threshold
RIDGE_HW_FRONT, RIDGE_HW_BELOW = 0.025, 0.014  # the ridges are looked for out to this |y|
# The panty cap may push the crease floor this far below its target on the front (z >= UNDER_FRONT_Z) ...
UNDER_FRONT_Z, UNDER_FRONT_M = 0.934, 0.0003
# ... and this far under the gusset. Without the cap the skin itself lies outside BQ_Panties by up to 2.3 mm and
# outside CI_Thong by up to 2.7 mm at x 0 to -35 mm: both are fitted to the PFR slit, which the crease fills.
# A smaller crotch cover cannot fix that. shortcut: the body follows the two pieces under the gusset (up to 3.6 mm
# deep, x 30 to -42 mm); refit BQ_Panties and CI_Thong to this body, then drop the cap and this limit to 0.3 mm.
UNDER_MAX_M = 0.0036
FOLD_DEG = 57.0  # no edge inside the crease may fold more than this
FOLD_GROW_DEG = 5.0  # or than the body's own fold there plus this
BASE, DETAIL, NIPPLES, COVER = "MI_Basebody_V02_F2", "MI_FitBase_Detail", "MI_FitBase_Nipples", "MI_SBO_Cover"


def side_of(x):
    """x is the lateral coordinate in metres (Blender world Y after import, + is Eve's left)."""
    if abs(x) < CENTRE_M:
        return "C"
    return "L" if x > 0 else "R"


def smooth_target(p, neighbours):
    """Where a smoothed vertex goes: the mean of its neighbours (p itself has no weight)."""
    n = len(neighbours)
    return tuple(sum(q[i] for q in neighbours) / n for i in range(len(p)))


def detail_islands(bm, detail):
    """Edge-connected groups of faces that use the Detail slot."""
    seen, out = set(), []
    for f in bm.faces:
        if f.material_index != detail or f in seen:
            continue
        seen.add(f)
        stack, isl = [f], []
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.material_index == detail and h not in seen:
                        seen.add(h)
                        stack.append(h)
        out.append(isl)
    return out


def fair(adj, pos, free, order=2):
    """Thin plate fill (order 2): positions of the free vertices where the Laplacian of the Laplacian is zero.

    Order 1 is the membrane fill: the Laplacian itself is zero (every free vertex at smooth_target).

    adj maps every free vertex and every neighbour of one to its neighbours. pos holds the fixed positions.
    Every vertex within order rings of a free vertex that is not free stays where it is.
    The Laplacian is smooth_target(v) - v. Order 2 gives a quadratic surface on a regular grid back unchanged.
    Returns {free vertex: (x, y, z)}.
    """
    import numpy as np

    col = {v: i for i, v in enumerate(free)}
    a = np.zeros((len(free), len(free)))
    b = np.zeros((len(free), 3))

    def lap(u):
        row = {u: -1.0}
        for w in adj[u]:
            row[w] = row.get(w, 0.0) + 1.0 / len(adj[u])
        return row

    for i, v in enumerate(free):
        terms = lap(v).items()
        if order == 2:
            terms = [(w, wu * ww) for u, wu in terms for w, ww in lap(u).items()]
        for w, c in terms:
            if w in col:
                a[i, col[w]] += c
            else:
                b[i] -= c * np.asarray(pos[w], dtype=float)
    return {v: tuple(p) for v, p in zip(free, np.linalg.solve(a, b))}


def smoothstep(e0, e1, t):
    """0 at e0, 1 at e1, smooth in between. e1 may lie below e0."""
    x = min(max((t - e0) / (e1 - e0), 0.0), 1.0)
    return x * x * (3 - 2 * x)


def spoke(p):
    """(angle, lateral, distance) of the world point p on the spoke grid round the lateral axis."""
    dx, dz = p[0] - SPOKE_X, p[2] - SPOKE_Z
    return math.atan2(dz, dx), p[1], math.hypot(dx, dz)


def from_spoke(theta, y, r):
    """The world point at this spoke angle, lateral offset and distance from the axis."""
    return SPOKE_X + r * math.cos(theta), y, SPOKE_Z + r * math.sin(theta)


def _table(t, rows):
    """Linear lookup in rows of (key, value) with keys falling. Clamped at both ends."""
    if t >= rows[0][0]:
        return rows[0][1]
    for (k0, v0), (k1, v1) in zip(rows, rows[1:]):
        if t >= k1:
            return v0 + (v1 - v0) * (k0 - t) / (k0 - k1)
    return rows[-1][1]


def groove_depth(x, z):
    """Depth of the soft crease along the spoke (metres) at the midline point x, z.

    The groove is cut along the spoke. A below ray (+Z) sees a spoke depth d as d / |sin| of the spoke angle, a
    front ray (-X) as d / |cos|. So GROOVE_BELOW gives table x |sin| everywhere. On the front above GROOVE_SPLIT_Z
    GROOVE_FRONT x |cos| applies too. Where both rays see the point the smaller depth wins.
    """
    theta = math.atan2(z - SPOKE_Z, x - SPOKE_X)
    d = _table(x, GROOVE_BELOW) * abs(math.sin(theta))
    if z >= GROOVE_SPLIT_Z and x > 0:
        d = min(d, _table(z, GROOVE_FRONT) * abs(math.cos(theta)))
    return d


def groove_sigma(x, z):
    """Gaussian sigma of the crease (metres): SIGMA_FRONT on the front, SIGMA_BELOW underneath behind SIGMA_X."""
    if z >= GROOVE_SPLIT_Z and x > 0:
        return SIGMA_FRONT
    t = min(max((x - SIGMA_X[0]) / (SIGMA_X[1] - SIGMA_X[0]), 0.0), 1.0)
    return SIGMA_BELOW + (SIGMA_FRONT - SIGMA_BELOW) * t


def crease_window(x, z):
    """How much of the crease applies at the lip point x, z of a spoke: 0 on the mound and behind the vulva."""
    return smoothstep(WINDOW_Z[0], WINDOW_Z[1], z) * smoothstep(WINDOW_X[0], WINDOW_X[1], x)


def ridge(ys, out, hw):
    """Crease of one ray profile, as task-3b-recon-reference.md measures it (recon-3b/metrics.py).

    ys: lateral offsets (metres), out: the surface height outward along the ray (metres, None for a miss).
    The ridges are the highest points with 3 mm <= |y| <= hw on each side, the centre the mean of |y| <= 1.1 mm.
    Returns (depth, ridge-to-ridge width) in metres, or None when a side or the centre has no sample.
    """
    c = [v for y, v in zip(ys, out) if v is not None and abs(y) <= 0.0011]
    sides = [[(v, y) for y, v in zip(ys, out) if v is not None and 0.003 <= s * y <= hw] for s in (-1, 1)]
    if not c or not all(sides):
        return None
    (hl, yl), (hr, yr) = (max(q, key=lambda t: t[0]) for q in sides)
    return (hl + hr) / 2 - sum(c) / len(c), yr - yl


def _solve3(m, v):
    """Solve the 3 x 3 system m x = v (Gauss with partial pivoting)."""
    a = [list(row) + [b] for row, b in zip(m, v)]
    for i in range(3):
        k = max(range(i, 3), key=lambda j: abs(a[j][i]))
        a[i], a[k] = a[k], a[i]
        for j in range(i + 1, 3):
            f = a[j][i] / a[i][i]
            a[j] = [x - f * y for x, y in zip(a[j], a[i])]
    x = [0.0] * 3
    for i in (2, 1, 0):
        x[i] = (a[i][3] - sum(a[i][j] * x[j] for j in range(i + 1, 3))) / a[i][i]
    return x


def flatten(bm, sel, scale, order):
    """Fair every inner vertex of sel. Its outer loop (and for order 2 the ring outside it) is pinned.

    30 steps of smooth_target were tried first: they left the nipple tip and the vulva slit, because one
    step moves detail by one edge ring only. The membrane solve (order 1) flattened the nipples but left a flat
    disc with a 34 deg crease at its rim. The thin plate solve (order 2) meets the breast tangentially.
    The vulva keeps the membrane: its rim lies in the thigh folds, where a thin plate overshoots into a spike.
    Returns (verts moved, max offset from smooth_target in m).
    """
    inner = [v for v in dict.fromkeys(v for f in sel for v in f.verts) if all(g in sel for g in v.link_faces)]
    near = set(inner) | {e.other_vert(v) for v in inner for e in v.link_edges}
    adj = {v: [e.other_vert(v) for e in v.link_edges] for v in near}
    pos = {w: tuple(w.co) for v in near for w in adj[v]}
    for v, p in fair(adj, pos, inner, order).items():
        v.co = p
    offset = max((v.co - v.co.__class__(smooth_target(v.co, [e.other_vert(v).co for e in v.link_edges]))).length
                 for v in inner)
    return len(inner), offset * scale


def smooth_cap(g, half):
    """Smooth a grid of caps (rows of values, None where a ray missed) without raising any value.

    Along each axis: the minimum over half places on each side, then the mean of those minima over half places.
    Each minimum in that mean is at most the value in the middle, so the result is never above the input.
    """
    def run(line):
        lo = [None if v is None else min(q for q in line[max(0, i - half):i + half + 1] if q is not None)
              for i, v in enumerate(line)]
        out = []
        for i, v in enumerate(lo):
            near = [q for q in lo[max(0, i - half):i + half + 1] if q is not None]
            out.append(None if v is None else sum(near) / len(near))
        return out

    cols = [run([row[j] for row in g]) for j in range(len(g[0]))]
    return [run([col[i] for col in cols]) for i in range(len(g))]


def smooth_rows(rows, half, fields):
    """Average the given fields of each row over the rows within half places of it. None rows are gaps."""
    out = []
    for k, row in enumerate(rows):
        if row is None:
            out.append(None)
            continue
        near = [q for q in rows[max(0, k - half):k + half + 1] if q is not None]
        out.append(tuple(sum(q[i] for q in near) / len(near) if i in fields else v for i, v in enumerate(row)))
    return out


def clear_along(dist_at, hits, want, step, reach):
    """How far a cover vertex moves along its push direction so it lies want off the skin.

    dist_at(t) is its distance from the skin after a move t, hits the moves at which it would cross the skin.
    The move goes past the last crossing within reach (a vertex pushed through a fold comes back out), then on in
    steps until the vertex is want off the skin. None when that takes more than reach.
    """
    t = max([0.0] + [h + step for h in hits if h <= reach])
    while dist_at(t) < want:
        t += step
        if t > reach:
            return None
    return t


def pasty_push(to_rim):
    """The pasty's height off the skin to_rim metres inside its rim (in the plane across the nipple axis): 0 at the
    rim, rising by smoothstep to PUSH_M over PASTY_FEATHER_M."""
    return PUSH_M * smoothstep(0.0, PASTY_FEATHER_M, to_rim)


def pasty_rows(r0, r, k):
    """(radius, height off the skin) of the pasty rings past the nipple ring r0 out to the rim r (in one direction):
    k rings PUSH_M off the skin out to the feather's start (PASTY_FEATHER_M inside the rim), PASTY_FEATHER_ROWS rings
    evenly inside the feather (pasty_push), then the rim on the skin."""
    start = r - PASTY_FEATHER_M
    rows = [(r0 + (start - r0) * i / k, PUSH_M) for i in range(1, k + 1)]
    n = PASTY_FEATHER_ROWS + 1
    return rows + [(r - PASTY_FEATHER_M * j / n, pasty_push(PASTY_FEATHER_M * j / n)) for j in range(n - 1, 0, -1)] + [
        (r, 0.0)]


def settle(dist_at, want, step, reach):
    """How far a point comes down from above the skin and stays want off it: a pasty laid on from outside.

    dist_at(t) is the point's distance from the skin after coming down t. It comes down in steps while the next
    step stays want off the skin, at most reach. None when it starts closer than want. A slit narrower than twice
    want is bridged: the point stops above its lips.
    """
    if dist_at(0.0) < want:
        return None
    t = 0.0
    while t + step <= reach and dist_at(t + step) >= want:
        t += step
    return t


def _cubic(x, y):
    return [1.0, x, y, x * x, x * y, y * y, x ** 3, x * x * y, x * y * y, y ** 3]


def fit_uv(xy, uv):
    """Least-squares cubic map from plane points (x, y) to texture coordinates (u, v). Returns (x, y) -> (u, v).

    Solves the normal equations by Gauss-Jordan elimination (no numpy: the tests run on a plain Python).
    """
    s = max(abs(c) for p in xy for c in p)  # x, y scaled to about 1 keeps the equations well conditioned
    rows = [_cubic(x / s, y / s) for x, y in xy]
    n = len(rows[0])
    m = [[sum(r[i] * r[j] for r in rows) for j in range(n)] + [sum(r[i] * t[k] for r, t in zip(rows, uv))
                                                                for k in (0, 1)] for i in range(n)]
    for i in range(n):
        p = max(range(i, n), key=lambda k: abs(m[k][i]))
        m[i], m[p] = m[p], m[i]
        m[i] = [a / m[i][i] for a in m[i]]
        for k in range(n):
            if k != i:
                m[k] = [a - m[k][i] * b for a, b in zip(m[k], m[i])]
    return lambda x, y: tuple(sum(a * r[n + k] for a, r in zip(_cubic(x / s, y / s), m)) for k in (0, 1))


def rounded_box(g, r):
    """Signed distance (metres) of a point to a box with corners rounded by r, from g: per side the point's distance
    past that side (negative inside). Negative inside the box, 0 on its rim, which is smooth: no corner is sharper than
    a quarter circle of r."""
    q = [v + r for v in g]
    return math.sqrt(sum(max(v, 0.0) ** 2 for v in q)) + min(max(q), 0.0) - r


def areola_rim(samples, level, start, step, sectors, skin):
    """The areola pigment from samples (x, y, area, index) in the plane across the nipple axis (metres). Index 1 is the
    areola colour, 0 the skin.

    Returns (cx, cy, edges, roundness). (cx, cy) is the area-weighted centre of the samples with index over 0.5 within
    skin[0] of (0, 0) (a dark spot on the skin further out does not pull it). In rings step wide round it, scanning
    out from start, the 0.5 line of sector k (the angles 2 pi k / sectors to 2 pi (k + 1) / sectors) is where the
    area-weighted index first falls under 0.5. edges[k] lies the fade width past it: how far, over all sectors, the
    index takes from 0.5 down to level of the way from the skin (its mean from skin[0] to skin[1] out) to 1.
    The skin varies round the nipple (index -0.5 to 0.4 on this body): the 0.5 line stands clear of it.
    roundness is how far the centre of the 0.5 line lies from (cx, cy).
    """
    hot = [(x, y, a) for x, y, a, i in samples if i > 0.5 and math.hypot(x, y) < skin[0]]
    w = sum(a for _, _, a in hot)
    cx, cy = sum(x * a for x, _, a in hot) / w, sum(y * a for _, y, a in hot) / w
    rings, whole, base = {}, {}, [0.0, 0.0]
    for x, y, a, i in samples:
        r = math.hypot(x - cx, y - cy)
        if skin[0] <= r <= skin[1]:
            base[0] += a * i
            base[1] += a
        if r >= start:
            k = int(math.atan2(y - cy, x - cx) % (2 * math.pi) / (2 * math.pi) * sectors) % sectors
            for key, d in (((k, int((r - start) / step)), rings), (int((r - start) / step), whole)):
                s = d.setdefault(key, [0.0, 0.0])
                s[0] += a * i
                s[1] += a
    last = max(whole)

    def fall(ring, lv):
        j = 0
        while j <= last and (ring(j) is None or ring(j)[0] >= lv * ring(j)[1]):
            j += 1
        return start + j * step

    b = base[0] / base[1]
    fade = fall(whole.get, b + level * (1 - b)) - fall(whole.get, 0.5)
    half = [fall(lambda j, k=k: rings.get((k, j)), 0.5) for k in range(sectors)]
    mid = [2 * math.pi * (k + 0.5) / sectors for k in range(sectors)]
    ox = sum(r * math.cos(t) for r, t in zip(half, mid)) * 2 / sectors
    oy = sum(r * math.sin(t) for r, t in zip(half, mid)) * 2 / sectors
    return cx, cy, [r + fade for r in half], math.hypot(ox, oy)


def loop_fit(values, harmonics):
    """A closed loop of values at the sector middles 2 pi (k + 0.5) / n, kept to its harmonics 0 to harmonics (least
    squares). Returns angle -> value."""
    n = len(values)
    mid = [2 * math.pi * (k + 0.5) / n for k in range(n)]
    co = [(sum(v * math.cos(h * t) for v, t in zip(values, mid)) * (1 if h == 0 else 2) / n,
           sum(v * math.sin(h * t) for v, t in zip(values, mid)) * 2 / n) for h in range(harmonics + 1)]
    return lambda t: sum(c * math.cos(h * t) + s * math.sin(h * t) for h, (c, s) in enumerate(co))


def smooth_normals(normals, adj, free, rounds):
    """Average each free vertex normal with its neighbours' for rounds rounds. The others stay as they are.

    normals maps vertex to (x, y, z), adj vertex to its neighbours. Returns a new map with unit normals for free.
    """
    out = dict(normals)
    for _ in range(rounds):
        nxt = dict(out)
        for v in free:
            s = [sum(c) for c in zip(out[v], *(out[u] for u in adj[v]))]
            n = math.sqrt(sum(c * c for c in s))
            nxt[v] = tuple(c / n for c in s) if n > 0 else out[v]
        out = nxt
    return out


def envelope(ys, rs, lo, hi):
    """Convex arc r = a + c y + b y^2 over one spoke row that bridges the slit. Returns (a, b, c) or None.

    Least squares on the samples with lo <= |y| <= hi (the lips), then a is raised until no sample with |y| <= hi
    lies above the arc. None when either side has fewer than 3 samples in the window. Metres in and out.
    """
    pts = [(y * 1000.0, r) for y, r in zip(ys, rs) if lo <= abs(y) <= hi]  # mm keeps the normal equations sound
    if sum(y < 0 for y, _ in pts) < 3 or sum(y > 0 for y, _ in pts) < 3:
        return None
    m = [[sum((y ** (i + j)) for y, _ in pts) for j in range(3)] for i in range(3)]
    a, c, b = _solve3(m, [sum(y ** i * r for y, r in pts) for i in range(3)])
    c, b = c * 1000.0, b * 1e6
    a += max(0.0, max(r - (a + c * y + b * y * y) for y, r in zip(ys, rs) if abs(y) <= hi))
    return a, b, c


def main():
    import bmesh
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bake import export_sbfbx

    src, out, *rest = sys.argv[sys.argv.index("--") + 1:]
    pigment = [a for a in rest if a.lower().endswith(".png")]
    panties = [a for a in rest if a not in pigment]
    assert len(pigment) == 1, ("give T_FitBase_Nipples_A.png once", pigment)
    if not panties:
        print("\n" + "!" * 100 + "\nWARNING cover.py: no panty given. The crease is not capped: the crotch cover shows"
              " through BQ_Panties and CI_Thong.\nThe anus patch takes its whole box and is not checked against any"
              " panty. Pass build/sbo01/pieces/BQ_Panties.fbx and CI_Thong.fbx.\n" + "!" * 100 + "\n",
              file=sys.stderr, flush=True)
    factory = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    for name in factory:
        bpy.data.objects.remove(bpy.data.objects[name])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    body = [o for o in bpy.data.objects if o.type == "MESH"]
    assert len(arm) == 1 and len(body) == 1, (arm, body)
    arm, body = arm[0], body[0]
    me = body.data
    names = [m.name for m in me.materials]
    assert names == [BASE, "MI_CH_P_EVE_43", DETAIL, NIPPLES], names
    i_base, i_detail, i_nip = names.index(BASE), names.index(DETAIL), names.index(NIPPLES)
    mw = body.matrix_world
    inv = mw.inverted()
    scale = mw.to_scale()[0]  # mesh units to metres
    # the panties the crease must stay under (BQ_Panties, CI_Thong): their inner surface caps the crease
    piece_trees = []  # per panty: the trees of its meshes
    for path in panties:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        dg = bpy.context.evaluated_depsgraph_get()
        piece_trees.append([])
        for o in new:
            if o.type == "MESH":
                m = o.evaluated_get(dg).to_mesh()
                piece_trees[-1].append(BVHTree.FromPolygons([o.matrix_world @ v.co for v in m.vertices],
                                                            [list(f.vertices) for f in m.polygons]))
                o.evaluated_get(dg).to_mesh_clear()
        for o in new:
            bpy.data.objects.remove(o)
    caps_tree = [t for trees in piece_trees for t in trees]

    bm = bmesh.new()
    bm.from_mesh(me)
    # weld rebuilds faces: mark them in a layer (1 nipple, 2 areola, 3 vulva) and collect them again after it.
    # A new layer drops every face reference, so it comes before any is taken.
    mark = bm.faces.layers.int.new("sbo_cover")
    slit = bm.verts.layers.int.new("sbo_slit")

    def centre(faces):
        return sum((mw @ f.calc_center_median() for f in faces), mw.to_translation() * 0) / len(faces)

    nip_faces = [f for f in bm.faces if f.material_index == i_nip]
    nipple_isl, other = [], []
    for isl in detail_islands(bm, i_detail):
        touches = any(g.material_index == i_nip for f in isl for v in f.verts for g in v.link_faces)
        (nipple_isl if touches else other).append(isl)
    assert len(nipple_isl) == 2, len(nipple_isl)
    middle = [isl for isl in other if side_of(centre(isl).y) == "C"]
    navel = max(middle, key=lambda isl: centre(isl).z)
    navel_low = min((mw @ v.co).z for f in navel for v in f.verts)

    def in_box(f):
        p = mw @ f.calc_center_median()
        return p.x >= VULVA_BACK_M and abs(p.y) <= VULVA_HALF_M and p.z >= VULVA_LOW_M

    # the crotch island holds the vulva. A stray centre face elsewhere below the navel is not part of it.
    crotch = [f for isl in middle if isl is not navel and any(in_box(g) for g in isl)
              and max((mw @ v.co).z for g in isl for v in g.verts) < navel_low for f in isl]
    vulva = [f for f in crotch if in_box(f)]
    assert vulva
    for code, faces in ((1, nip_faces), (2, [f for isl in nipple_isl for f in isl]), (3, vulva)):
        for f in faces:
            f[mark] = code
    # the crotch has split seams and small openings: weld and fill them so the patch is one disc
    bmesh.ops.remove_doubles(bm, verts=list(dict.fromkeys(v for f in bm.faces if f[mark] == 3 for v in f.verts)),
                             dist=WELD_M / scale)
    holes = bmesh.ops.holes_fill(bm, edges=[e for f in bm.faces if f[mark] == 3 for e in f.edges if e.is_boundary],
                                 sides=0)["faces"]
    for f in bmesh.ops.triangulate(bm, faces=holes)["faces"]:  # every opening of this body is in the crotch island
        f.material_index = i_detail
        f[mark] = 3

    # the body as it was: spoke rays read its surface
    bm.verts.index_update()
    tree = BVHTree.FromPolygons([mw @ v.co for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    ny = int(round(ROW_HALF_MM / ROW_Y_MM))
    ys = [i * ROW_Y_MM / 1000.0 for i in range(-ny, ny + 1)]
    rows, hulls, caps = [], [], []  # per spoke angle: None or (a, b, c, ymax, depth, sigma, window); the ray distances
    n_rows = int(round((ROW_TO - ROW_FROM) / ROW_DEG)) + 1
    for k in range(n_rows):
        t = math.radians(ROW_FROM + k * ROW_DEG)
        d = Vector((math.cos(t), 0.0, math.sin(t)))
        rs = []
        for y in ys:
            hit = tree.ray_cast(Vector(from_spoke(t, y, RAY_START_M)), -d, RAY_START_M)
            rs.append(None if hit[0] is None else RAY_START_M - hit[3])
        hulls.append(rs)
        cs = []  # the panties' inner surface: the first hit going out from just under the body
        for y, r in zip(ys, rs):
            hits = [] if r is None else [h[3] for tr in caps_tree
                                         if (h := tr.ray_cast(Vector(from_spoke(t, y, r - CAP_FROM_M)), d,
                                                              CAP_REACH_M))[0] is not None]
            cs.append(r - CAP_FROM_M + min(hits) - CAP_GAP_M if hits else None)
        caps.append(cs)
        # the lips end where the row runs off the crotch (a jump onto the thigh): ymax is the last steady sample
        ymax = ROW_HALF_MM / 1000.0
        for sgn in (1, -1):
            j0 = ny + sgn * int(round(LIP_FROM_M * 1000 / ROW_Y_MM))
            j = j0
            while 0 <= j + sgn < len(ys) and rs[j] is not None and rs[j + sgn] is not None \
                    and abs(rs[j + sgn] - rs[j]) < 0.0015:
                j += sgn
            ymax = min(ymax, abs(ys[j]) if rs[j] is not None else 0.0)
        keep = [(y, r) for y, r in zip(ys, rs) if r is not None and abs(y) <= ymax]
        fit = envelope([y for y, _ in keep], [r for _, r in keep], LIP_FROM_M, ymax) if ymax >= LOBE_Y_M else None
        if fit is None:
            rows.append(None)
            continue
        a, b, c = fit
        x_l, _, z_l = from_spoke(t, LOBE_Y_M, a + b * LOBE_Y_M ** 2)
        rows.append((a, b, c, ymax, groove_depth(x_l, z_l), groove_sigma(x_l, z_l), crease_window(x_l, z_l)))

    rows = smooth_rows(rows, ROW_SMOOTH, (0, 1, 2, 3))  # a noisy fit would kink the crease from row to row
    caps = smooth_cap(caps, CAP_SMOOTH)  # a step in the cap (a hem, a fold) would step the crease

    def row_at(theta):
        f = (math.degrees(theta) - ROW_FROM) / ROW_DEG
        i = int(math.floor(f))
        if i < 0 or i + 1 >= len(rows) or rows[i] is None or rows[i + 1] is None:
            return None
        u = f - i
        return tuple(p + (q - p) * u for p, q in zip(rows[i], rows[i + 1]))

    def arc(row, y):
        return row[0] + row[2] * y + row[1] * y * y

    def target(row, y):
        return arc(row, y) - row[4] * math.exp(-y * y / (2 * row[5] * row[5]))

    def weight(row, y):
        return 0.0 if row is None else row[6] * smoothstep(row[3], 0.6 * row[3], abs(y))

    def grid(g, theta, y):
        """Bilinear lookup on the spoke grid, None outside it or where a ray missed."""
        f, j = (math.degrees(theta) - ROW_FROM) / ROW_DEG, y * 1000 / ROW_Y_MM + ny
        i, k = int(math.floor(f)), int(math.floor(j))
        if not (0 <= i < len(g) - 1 and 0 <= k < len(ys) - 1):
            return None
        q = [g[i][k], g[i][k + 1], g[i + 1][k], g[i + 1][k + 1]]
        if None in q:
            return None
        u, t = f - i, j - k
        return (q[0] * (1 - t) + q[1] * t) * (1 - u) + (q[2] * (1 - t) + q[3] * t) * u

    def hull(theta, y):
        """The body's own surface on the spoke grid (first ray hit), None where a ray missed."""
        return grid(hulls, theta, y)

    def capped(theta, y, r):
        """r, kept CAP_GAP_M under the panties' inner surface where they pass over it."""
        c = grid(caps, theta, y)
        return r if c is None else min(r, c)

    def slit_target(theta, y):
        """Where a slit vertex goes: the crease, blended into the body's own surface where the window fades."""
        row, h = row_at(theta), hull(theta, y)
        if row is None:
            return h
        return capped(theta, y, target(row, y)) if h is None else \
            h + row[6] * (capped(theta, y, target(row, y)) - h)

    # the body's own folds (the thigh crease, the lip edges) are not counted against the crease: only new ones
    was = {e: math.degrees(e.calc_face_angle()) for f in bm.faces if f[mark] == 3 for e in f.edges
           if len(e.link_faces) == 2}
    # The hidden inside (the slit walls under the lips, the canal) goes. Its openings are filled.
    # The middle band of every spoke row (slit, walls, inner lips, the fill) is spread by a membrane solve on the
    # spoke grid and laid onto the crease. The rest lifts to the envelope and takes the groove, by its weight.
    def deep(v):
        theta, y, r = spoke(mw @ v.co)
        h = hull(theta, y)
        return abs(y) < DEEP_HALF_M and h is not None and r < h - DEEP_M

    inside = [f for f in bm.faces if f[mark] == 3 and all(deep(v) for v in f.verts)]
    bmesh.ops.delete(bm, geom=inside, context="FACES")
    holes = bmesh.ops.holes_fill(bm, edges=[e for f in bm.faces if f[mark] == 3 for e in f.edges if e.is_boundary],
                                 sides=0)["faces"]
    fill = bmesh.ops.triangulate(bm, faces=holes)["faces"]
    for f in fill:
        f.material_index = i_detail
        f[mark] = 3

    region = dict.fromkeys(f for f in bm.faces if f[mark] == 3)
    inner = [v for v in dict.fromkeys(v for f in region for v in f.verts) if all(g in region for g in v.link_faces)]
    start = {v: spoke(mw @ v.co) for v in inner}
    moved = 0
    for v, (theta, y, r) in start.items():
        row = row_at(theta)
        w = weight(row, y)
        if w <= 0:
            continue
        v[slit] = 1 if row[6] > 0.5 and abs(y) < BAND * row[3] else 2
        if v[slit] == 2:  # a vertex far under the arc out here is on the thigh wall: it only takes the groove
            lift = capped(theta, y, (max(r, arc(row, y)) if arc(row, y) - r < LIFT_MAX_M else r)
                          - row[4] * math.exp(-y * y / (2 * row[5] * row[5])))
            v.co = inv @ Vector(from_spoke(theta, y, r + w * (lift - r)))
            moved += 1

    def place_band():
        """Membrane solve of the band on the spoke grid, then onto the crease. Returns its vertices."""
        free = [v for v in bm.verts if v[slit] == 1]
        adj = {}
        for v in free:
            adj[v] = [e.other_vert(v) for e in v.link_edges]
            for u in adj[v]:
                adj.setdefault(u, [e.other_vert(u) for e in u.link_edges])
        pos = {}
        for u in adj:
            theta, y, _ = spoke(mw @ u.co)
            pos[u] = (theta * SPOKE_R, y, 0.0)
        for v, (sp, y, _) in fair(adj, pos, free, order=1).items():
            theta = sp / SPOKE_R
            r = slit_target(theta, y)
            v.co = inv @ Vector(from_spoke(theta, y, spoke(mw @ v.co)[2] if r is None else r))
        return free

    def jam(dist, verts):
        """Merge the vertices closer than dist, solve again, until none are left. Returns the merge count."""
        done = 0
        for _ in range(50):
            count = len(bm.verts)
            bmesh.ops.remove_doubles(bm, verts=verts(), dist=dist / scale)
            if len(bm.verts) == count:
                return done
            done += count - len(bm.verts)
            place_band()
        raise AssertionError("jammed vertices left after 50 solves")

    place_band()
    # the solve packs the slit walls into tight bands
    merges = jam(JAM_M, lambda: [v for v in bm.verts if v[slit] == 1])
    fill = [f for f in fill if f.is_valid]
    for _ in range(12):  # the fill is a fan of long triangles: poke them, solve again and even out the triangles
        long = [f for f in fill if max(e.calc_length() for e in f.edges) * scale > FILL_EDGE_M]
        if not long:
            break
        new = bmesh.ops.poke(bm, faces=long)["faces"]
        for f in new:
            f.material_index = i_detail
            f[mark] = 3
            for v in f.verts:
                if not v[slit]:
                    v[slit] = 1
        fill = dict.fromkeys([f for f in fill if f.is_valid] + new)
        place_band()
        turned = bmesh.ops.beautify_fill(bm, faces=list(fill), edges=list(dict.fromkeys(
            e for f in fill for e in f.edges if all(g in fill for g in e.link_faces))))["geom"]
        fill = list(dict.fromkeys([f for f in fill if f.is_valid]
                                  + [g for g in turned if isinstance(g, bmesh.types.BMFace)]))
    # the solve can leave slivers between the band and the rest: weld what lies closer than SLIVER_M
    merges += jam(SLIVER_M, lambda: list(dict.fromkeys(v for f in bm.faces if f[mark] == 3 for v in f.verts)))
    # a face whose corners lie in one line (zero area) has no normal: dissolve it
    bmesh.ops.dissolve_degenerate(bm, dist=WELD_M / scale,
                                  edges=list(dict.fromkeys(e for f in bm.faces if f[mark] == 3 for e in f.edges)))
    # a band row with no fit can drop vertices onto the spoke axis inside the mound: a face with no area, alone,
    # and a few loose vertices. The PFR body brings loose vertices of its own in the crotch. All of them go.
    flat = [f for f in bm.faces if f.calc_area() * scale * scale * 1e6 < ZERO_MM2]
    assert all(e.is_boundary for f in flat for e in f.edges), "a face with no area lies inside the surface"
    bmesh.ops.delete(bm, geom=flat, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    free = [v for v in bm.verts if v[slit] == 1]
    n_slit = len(free)
    bm.normal_update()
    # checks: nothing folds or turns over, nothing sinks on the mound, the groove is no deeper than its target
    touched = {f for f in bm.faces if f[mark] == 3 and any(v[slit] for v in f.verts)}
    folds = {e for f in touched for e in f.edges if len(e.link_faces) == 2
             and math.degrees(e.calc_face_angle()) > max(FOLD_DEG, was.get(e, 0.0) + FOLD_GROW_DEG)}
    flipped = 0
    for f in touched:
        theta, y, _ = spoke(mw @ f.calc_center_median())
        if (mw.to_3x3() @ f.normal).dot(Vector((math.cos(theta), 0, math.sin(theta)))) < 0:
            flipped += 1
    sink = 0.0  # how far a vertex on the mound lies under the body's own surface
    for v in start:
        if v.is_valid and (mw @ v.co).z >= 0.954 and (mw @ v.co).x > 0:
            theta, y, r = spoke(mw @ v.co)
            h = hull(theta, y)
            sink = max(sink, 0.0 if h is None else h - r)
    tree = BVHTree.FromBMesh(bm)
    excess = under = under_front = 0.0  # under: how far the panties' cap pushes the floor below the groove target
    for k, row in enumerate(rows):
        if row is None or row[6] < 0.999:  # where the window fades the body's own groove takes over
            continue
        t = math.radians(ROW_FROM + k * ROW_DEG)
        hit = tree.ray_cast(inv @ Vector(from_spoke(t, 0.0, RAY_START_M)),
                            mw.to_3x3().transposed() @ Vector((-math.cos(t), 0, -math.sin(t))))
        if hit[0] is not None:  # the groove floor lies no deeper than its target, or than the panties' cap
            want = capped(t, 0.0, target(row, 0.0))
            excess = max(excess, want - spoke(mw @ hit[0])[2])
            under = max(under, target(row, 0.0) - want)
            if from_spoke(t, 0.0, want)[2] >= UNDER_FRONT_Z:
                under_front = max(under_front, target(row, 0.0) - want)

    def profile(origin, d):
        """Outward height of the skin on one ray grid line: rays along d (world) from origin(y), y in -25..25 mm."""
        py = [i / 1000.0 for i in range(-25, 26)]
        dl = (inv.to_3x3() @ Vector(d)).normalized()
        hits = [tree.ray_cast(inv @ Vector(origin(y)), dl) for y in py]
        return py, [None if h[0] is None else -Vector(d).dot(mw @ h[0]) for h in hits]

    # the crease measured like Stellar Blade's own panties: (view, z or x in mm, depth mm, ridge-to-ridge mm, cap mm)
    profile_rows = []
    for view, table, hw in (("front", PROFILE_FRONT, RIDGE_HW_FRONT), ("below", PROFILE_BELOW, RIDGE_HW_BELOW)):
        for key in range(round(table[0][0] * 1000), round(table[-1][0] * 1000) - 1, -2):
            k = key / 1000.0
            if view == "front":
                py, h = profile(lambda y: (0.5, y, k), (-1.0, 0.0, 0.0))
            else:
                py, h = profile(lambda y: (k, y, 0.4), (0.0, 0.0, 1.0))
            m = ridge(py, h, hw)
            if m is not None:
                profile_rows.append((view, key, round(m[0] * 1000, 2), round(m[1] * 1000, 1),
                                     round(_table(k, table) * 1000, 2)))
    for row in profile_rows:
        print("PROFILE", *row)
    over = [row for row in profile_rows if row[2] > row[4]]
    print("CREASE moved", moved, "band", n_slit, "merged", merges, "removed", len(inside), "folds", len(folds),
          "flipped", flipped,
          "sink mm", round(sink * 1000, 3), "excess mm", round(excess * 1000, 3),
          "under panty mm", round(under * 1000, 3), "front", round(under_front * 1000, 3))
    assert sink <= 0.0001, ("the mound sank", sink)
    assert excess <= 0.0003, ("the groove is deeper than its target", excess)
    assert not folds and not flipped, ("the crease folds", len(folds), flipped)
    assert not over, ("the crease is deeper than Stellar Blade's own panties show", over)
    assert under_front <= UNDER_FRONT_M, ("a panty pushes the front crease below its target", under_front)
    assert under <= UNDER_MAX_M, ("a panty pushes the crease far below its target", under)

    me.materials.append(bpy.data.materials.get(COVER) or bpy.data.materials.new(COVER))
    i_cover = len(me.materials) - 1
    bm.normal_update()
    m3 = mw.to_3x3()
    uv = bm.loops.layers.uv.active
    dvert = bm.verts.layers.deform.active
    # Each pasty covers the areola pigment and PASTY_MARGIN_M, in the plane across the nipple axis (the area-weighted
    # normal of the patch). The pigment is read from T_FitBase_Nipples_A through the patch UVs (areola_rim).
    # The nipple patch and the areola ring keep their shape. They take the body's own texture: their UVs come from the
    # body UVs around them (fit_uv).
    import numpy as np

    image = bpy.data.images.load(os.path.abspath(pigment[0]))
    tw, th = image.size
    texels = np.empty(tw * th * 4, np.float32)
    image.pixels.foreach_get(texels)
    texels = texels.reshape(th, tw, 4)[..., :3]  # row 0 is v 0
    rims, areolas, uv_fit_err = {}, {}, 0.0  # per side (pigment centre, nipple axis, e1, e2) in the world; the edges

    def side_faces(code, s):
        return [f for f in bm.faces if f[mark] == code and side_of(centre([f]).y) == s]

    for s in "LR":
        patch = side_faces(1, s)
        axis = sum(((m3 @ f.normal).normalized() * f.calc_area() for f in patch), Vector()).normalized()
        c = centre(patch)
        e1 = axis.cross(Vector((0.0, 0.0, 1.0))).normalized()
        e2 = axis.cross(e1)
        # one sample in the middle of each piece of a fan triangle cut n x n, weighted by the piece's area
        xy, area, at = [], [], []
        for f in patch:
            for tri in ((f.loops[0], f.loops[i], f.loops[i + 1]) for i in range(1, len(f.loops) - 1)):
                p0, p1, p2 = (mw @ lp.vert.co for lp in tri)
                t0, t1, t2 = (lp[uv].uv for lp in tri)
                n = max(1, math.ceil(max((p1 - p0).length, (p2 - p1).length, (p0 - p2).length) / AREOLA_SAMPLE_M))
                piece = (p1 - p0).cross(p2 - p0).length / 2 / (n * n)
                for i in range(n):
                    for j in range(n - i):
                        for a, b in ((i + 1 / 3, j + 1 / 3), (i + 2 / 3, j + 2 / 3))[:1 if i + j == n - 1 else 2]:
                            d = p0 + (p1 - p0) * (a / n) + (p2 - p0) * (b / n) - c
                            xy.append((d.dot(e1), d.dot(e2)))
                            area.append(piece)
                            at.append(t0 + (t1 - t0) * (a / n) + (t2 - t0) * (b / n))
        at = np.clip(np.array(at), 0.0, 1.0 - 1e-9)
        col = texels[(at[:, 1] * th).astype(int), (at[:, 0] * tw).astype(int)]
        r, w = np.hypot(*np.array(xy).T), np.array(area)
        skin_col, dark = (np.average(col[(r >= lo) & (r <= hi)], axis=0, weights=w[(r >= lo) & (r <= hi)])
                          for lo, hi in (AREOLA_SKIN_M, AREOLA_FULL_M))
        index = (col - skin_col) @ (dark - skin_col) / float((dark - skin_col) @ (dark - skin_col))
        cx, cy, edges, roundness = areola_rim([(x, y, a, float(i)) for (x, y), a, i in zip(xy, area, index)],
                                              AREOLA_LEVEL, AREOLA_FULL_M[0], AREOLA_STEP_M, AREOLA_SECTORS,
                                              AREOLA_SKIN_M)
        print("AREOLA", s, "samples", len(xy), "centre mm", round(cx * 1000, 2), round(cy * 1000, 2),
              "edge mm", round(min(edges) * 1000, 2), round(max(edges) * 1000, 2),
              "round mm", round(roundness * 1000, 3))
        assert roundness <= AREOLA_ROUND_M, ("the areola pigment is not round about its centre", s, roundness)
        c = c + e1 * cx + e2 * cy
        rims[s] = (c, axis, e1, e2)
        areolas[s] = edges

        def plane(v, s=s):
            c, _, e1, e2 = rims[s]
            d = mw @ v.co - c
            return d.dot(e1), d.dot(e2)

        ring = [(plane(lp.vert), tuple(lp[uv].uv)) for f in bm.faces if f.material_index == i_base and not f[mark]
                for lp in f.loops if UV_FIT_M[0] <= math.hypot(*plane(lp.vert)) <= UV_FIT_M[1]
                and abs((mw @ lp.vert.co - c).dot(axis)) < UV_DEPTH_M]
        assert len(ring) >= UV_FIT_MIN, ("too few body UVs round a nipple to fit", s, len(ring))
        uv_at = fit_uv([p for p, _ in ring], [t for _, t in ring])
        uv_fit_err = max([uv_fit_err] + [max(abs(a - b) for a, b in zip(uv_at(*p), t)) for p, t in ring])
        for f in patch + side_faces(2, s):
            f.material_index = i_base
            for lp in f.loops:
                lp[uv].uv = uv_at(*plane(lp.vert))
    # the fit follows the body UVs to within 8 texels of the 4096 body texture (1.0e-3 in the build): a UV seam in
    # the ring it reads would be far off
    assert uv_fit_err < 0.002, ("the body UVs around a nipple do not fit", uv_fit_err)
    bm.normal_update()

    def crotch_line(p):
        return rounded_box((abs(p.y) - CROTCH_COVER_HALF_M, p.z - CROTCH_COVER_TOP_M, CROTCH_COVER_BACK_M - p.x),
                           CROTCH_COVER_ROUND_M)

    def anus_line(half):
        """The anus patch's cut line: a capsule along the crack, half wide."""
        return lambda p: rounded_box((abs(p.y) - half, p.z - ANUS_TOP_M, ANUS_X_M[0] - p.x, p.x - ANUS_X_M[1]), half)

    # the skin copied for each cover: every face with a corner within CUT_MARGIN_M of its widest cut line
    crotch_src = [f for f in bm.faces if f[mark] == 3 and any(crotch_line(mw @ v.co) < CUT_MARGIN_M for v in f.verts)]
    anus_src = [f for f in bm.faces if any(anus_line(ANUS_HALF_M[0])(mw @ v.co) < CUT_MARGIN_M for v in f.verts)]
    assert not set(crotch_src) & set(anus_src)
    # the skin as it is now: the anus patch is checked against it, the cover is pushed off it
    bm.verts.index_update()
    skin = BVHTree.FromPolygons([mw @ v.co for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    cams = [(None if eye is None else Vector(eye), None if d is None else Vector(d).normalized())
            for _, eye, d in HIDE_CAMS]

    def hidden(p):
        """True when the skin and each panty given (one at a time) hide the world point p from every HIDE_CAMS
        camera."""
        for trees in piece_trees:
            for eye, d in cams:
                d = (eye - p).normalized() if eye is not None else d
                if all(t.ray_cast(p + d * 0.00005, d, 5.0)[0] is None for t in [skin] + trees):
                    return False
        return True

    cover_src = crotch_src + anus_src
    verts = {v for f in cover_src for v in f.verts}
    normals = {f: f.normal.copy() for f in cover_src}
    # each cover is a copy of its own (the two copied regions touch in the crack)
    dups = [bmesh.ops.duplicate(bm, geom=[*dict.fromkeys(v for f in src for v in f.verts),
                                          *dict.fromkeys(e for f in src for e in f.edges), *src])
            for src in (crotch_src, anus_src)]
    face_map = {k: v for d in dups for k, v in d["face_map"].items()}
    from_skin = {k: v for d in dups for k, v in d["vert_map"].items() if k not in verts}  # copy vertex: its skin vertex
    # the push direction is the vertex normal smoothed over its ring a few times: on tiny faces (the crease middle)
    # the raw normals disagree. Pushed along them a face can turn over.
    push = {v: v.normal.copy() for v in verts}
    for _ in range(PUSH_SMOOTH):
        push = {v: sum((push[e.other_vert(v)] for e in v.link_edges if e.other_vert(v) in push), push[v]).normalized()
                for v in verts}
    new_verts = {}  # new vertex: its push direction in the world
    for new, old in from_skin.items():
        new.co = old.co + push[old] * (PUSH_M / scale)
        new_verts[new] = (m3 @ push[old]).normalized()

    def crossings(p, d):
        """Distances along the unit world direction d from p at which the ray meets the skin, up to CLEAR_REACH_M."""
        out, t = [], 0.0
        while True:
            h = skin.ray_cast(p + d * (t + 1e-7), d, CLEAR_REACH_M - t)
            if h[0] is None:
                return out
            t += 1e-7 + h[3]
            out.append(t)

    def gap(p):
        return skin.find_nearest(p)[3]

    # a crotch or anus cover vertex the push left close to the skin moves on along its push until it is clear
    for _ in range(CLEAR_ROUNDS):
        moved_any = False
        for v in [v for v in new_verts if gap(mw @ v.co) < PUSH_M - CLEAR_STEP_M]:
            p, d = mw @ v.co, new_verts[v]
            hits = crossings(p, d)
            t = None if hits else clear_along(lambda t: gap(p + d * t), hits, PUSH_M, CLEAR_STEP_M, CLEAR_REACH_M)
            if t is not None:
                v.co = inv @ (p + d * t)
                moved_any = True
        if not moved_any:
            break
    bm.normal_update()
    # no copied face may turn over. A face under TINY_MM2 (slivers in the crease) has no reliable normal: the
    # check skips it. It is smaller than one texel.
    turned = [f for f, n in normals.items() if face_map[f].normal.dot(n) <= 0
              and f.calc_area() * scale * scale * 1e6 >= TINY_MM2]
    assert not turned, ("cover faces turned over", len(turned))
    dup_crotch = [face_map[f] for f in crotch_src]
    dup_anus = [face_map[f] for f in anus_src]

    def on_skin(faces, line):
        """line at the skin point each corner of the copied faces was pushed off: the cut follows the skin."""
        return {v: line(mw @ from_skin[v].co) for f in faces for v in f.verts}

    def inside_points(faces, line):
        """The copy's vertices inside line and the points where its edges cross line (world)."""
        val = on_skin(faces, line)
        pts = [mw @ v.co for v, t in val.items() if t < 0]
        for e in dict.fromkeys(e for f in faces for e in f.edges):
            a, b = e.verts
            if (val[a] < 0) != (val[b] < 0):
                pts.append((mw @ a.co).lerp(mw @ b.co, val[a] / (val[a] - val[b])))
        return pts

    # the anus patch is as wide as each panty lets it stay hidden
    half = next((h for h in ANUS_HALF_M if all(hidden(p) for p in inside_points(dup_anus, anus_line(h)))), None)
    assert half is not None, ("the anus patch shows beside a panty at every width", ANUS_HALF_M)

    def cut(faces, line):
        """Cut the copied faces along the zero line of line (world point, negative inside); the faces outside go.
        A crossing within CUT_SNAP of a corner moves that corner onto the line (no sliver). Returns the faces kept."""
        faces = bmesh.ops.triangulate(bm, faces=faces)["faces"]  # a line crosses a triangle once
        val = on_skin(faces, line)
        assert all(val[v] > 0 for f in faces for e in f.edges if e.is_boundary for v in e.verts), \
            "a cover's cut line runs off the skin copied for it"
        edges = list(dict.fromkeys(e for f in faces for e in f.edges))
        for snap in (True, False):  # first every corner that moves onto the line, then the splits
            for e in [e for e in edges if val[e.verts[0]] * val[e.verts[1]] < 0]:
                a, b = e.verts
                if val[a] * val[b] >= 0:  # an end already moved onto the line
                    continue
                t = val[a] / (val[a] - val[b])
                if snap and min(t, 1 - t) < CUT_SNAP:
                    v, w = (a, b) if t < 0.5 else (b, a)
                    v.co = v.co.lerp(w.co, t if v is a else 1 - t)
                elif not snap:
                    v = bmesh.utils.edge_split(e, a, t)[1]
                else:
                    continue
                val[v] = 0.0
        region = dict.fromkeys(g for v in val for g in v.link_faces)
        for f in list(region):
            on = [v for v in f.verts if val[v] == 0.0]
            if len(on) == 2 and not any(set(e.verts) == set(on) for e in f.edges):
                region[bmesh.utils.face_split(f, on[0], on[1])[0]] = None
        mixed = [f for f in region if min(val[v] for v in f.verts) < 0 < max(val[v] for v in f.verts)]
        assert not mixed, ("cover faces the cut line crosses twice", len(mixed))
        outside = [f for f in region if max(val[v] for v in f.verts) > 0]
        bmesh.ops.delete(bm, geom=outside, context="FACES")
        return [f for f in region if f.is_valid]

    crotch_cover = cut(dup_crotch, crotch_line)
    anus_patch = cut(dup_anus, anus_line(half))
    bm.normal_update()
    # a corner moved onto the cut line must not turn a face over: each faces the way the skin under it does
    turned = [f for f in crotch_cover + anus_patch if f.calc_area() * scale * scale * 1e6 >= TINY_MM2
              and (m3 @ f.normal).dot(skin.find_nearest(mw @ f.calc_center_median())[1]) <= 0]
    assert not turned, ("cut cover faces turned over", len(turned))
    core = [v for v in dict.fromkeys(v for f in anus_src for v in f.verts)
            if ANUS_CORE_X_M[0] <= (mw @ v.co).x <= ANUS_CORE_X_M[1] and abs((mw @ v.co).y) <= ANUS_CORE_HALF_M and (mw @ v.co).z <= ANUS_TOP_M]
    bare = [tuple(mw @ v.co) for v in core if not dups[1]["vert_map"][v].is_valid]
    assert core and not bare, ("the anus patch leaves the anus bare", len(core), bare)

    # The pasty: rings of points in the plane across the nipple axis, each laid onto the skin from above along the
    # axis (drape). It follows the nipple and bridges the slit at its tip. Seen along the axis the rings keep their
    # place: the rim is the pigment edge smoothed plus the middle margin, no face can turn over.
    skin_verts = list(bm.verts)
    skin_kd = KDTree(len(skin_verts))
    for i, v in enumerate(skin_verts):
        skin_kd.insert(mw @ v.co, i)
    skin_kd.balance()
    inner = [i * PASTY_RINGS_M[0] for i in range(1, int(PASTY_RINGS_M[1] / PASTY_RINGS_M[0]) + 1)]

    def drape(p, axis, push=PUSH_M):
        """The world point over the plane point p, at least push off the skin: a ball of PASTY_BALL_M comes down
        along axis until it meets the skin, the point is the ball's bottom less push. Every skin point lies at
        least PASTY_BALL_M from the ball's centre, so at least push from the point."""
        hit = skin.ray_cast(p + axis * PASTY_TOP_M, -axis, 2 * PASTY_TOP_M)[0]
        assert hit is not None, ("no skin under a pasty point", tuple(p))
        if push <= 0.0:  # the rim: on the skin under it
            return hit
        start = hit + axis * (PASTY_FROM_M + PASTY_BALL_M)
        start += axis * clear_along(lambda t: gap(start + axis * t), [], PASTY_BALL_M, CLEAR_STEP_M, PASTY_TOP_M)
        down = settle(lambda t: gap(start - axis * t), PASTY_BALL_M, CLEAR_STEP_M, PASTY_FROM_M + PASTY_BALL_M)
        return start - axis * (down + PASTY_BALL_M - push)

    pasty, margin, reach = [], {}, {}  # per side: (least, most) the rim lies past the pigment edge; its widest
    feathered = set()  # the pasty rims: on the skin (pasty_push 0)
    feather = set()  # the rings inside the feather: between the skin and PUSH_M off it
    for s in "LR":
        c, axis, e1, e2 = rims[s]
        rim = loop_fit(areolas[s], RIM_HARMONICS)
        n = PASTY_SEGMENTS
        angles = [2 * math.pi * j / n for j in range(n)]
        fine = [2 * math.pi * j / (n * PASTY_EDGE_SPLIT) for j in range(n * PASTY_EDGE_SPLIT)]  # the feather's rings
        out_r = [rim(a) + sum(PASTY_MARGIN_M) / 2 for a in angles]
        # rings past the nipple out to the feather's start
        k = max(1, round((sum(out_r) / len(out_r) - PASTY_FEATHER_M - PASTY_RINGS_M[1]) / PASTY_RINGS_M[2]))

        def ring(ang, i):  # ring i past the nipple (pasty_rows) at the angles ang
            out = []
            for a in ang:
                r, push = pasty_rows(PASTY_RINGS_M[1], rim(a) + sum(PASTY_MARGIN_M) / 2, k)[i]
                out.append(drape(c + (e1 * math.cos(a) + e2 * math.sin(a)) * r, axis, push))
            return out

        last = k + PASTY_FEATHER_ROWS  # the rim's index in pasty_rows
        grid = [[drape(c, axis)]] + [[drape(c + (e1 * math.cos(a) + e2 * math.sin(a)) * r, axis) for a in angles]
                                      for r in inner] + [ring(angles, i) for i in range(k - 1)] + \
            [ring(fine, i) for i in range(k - 1, last + 1)]
        rows = []
        for i, row in enumerate(grid):
            rows.append([])
            for p in row:
                v = bm.verts.new(inv @ p)
                for g, w in skin_verts[skin_kd.find(p)[1]][dvert].items():  # the weights of the nearest skin vertex
                    v[dvert][g] = w
                rows[-1].append(v)
        feathered.update(rows[-1])
        feather.update(v for row in rows[-1 - PASTY_FEATHER_ROWS:-1] for v in row)
        first = len(pasty)
        for j in range(n):
            pasty.append(bm.faces.new((rows[0][0], rows[1][j], rows[1][(j + 1) % n])))
        for a, b in zip(rows[1:-1], rows[2:]):
            m = len(a)
            for j in range(m):
                if len(b) == m:
                    pasty.append(bm.faces.new((a[j], b[j], b[(j + 1) % m], a[(j + 1) % m])))
                    continue
                assert len(b) == 2 * m, "the step to the feather's rings doubles the points"
                b0, b1, b2 = (b[(2 * j + t) % len(b)] for t in range(3))
                pasty += [bm.faces.new((a[j], b0, b1)), bm.faces.new((a[j], b1, a[(j + 1) % m])),
                          bm.faces.new((a[(j + 1) % m], b1, b2))]
        # the rim as built, round the pigment centre, against the pigment edge in its sector
        plane = [((mw @ v.co - c).dot(e1), (mw @ v.co - c).dot(e2)) for v in rows[-1]]
        past = [math.hypot(x, y) - areolas[s][int(math.atan2(y, x) % (2 * math.pi) / (2 * math.pi) * AREOLA_SECTORS)
                                                % AREOLA_SECTORS] for x, y in plane]
        margin[s], reach[s] = (min(past), max(past)), max(math.hypot(x, y) for x, y in plane)
        for f in pasty[first:]:
            f.smooth = True
            for lp in f.loops:  # flat UVs across the disc
                d = mw @ lp.vert.co - c
                lp[uv].uv = (0.5 + 0.45 * d.dot(e1) / reach[s], 0.5 + 0.45 * d.dot(e2) / reach[s])
    bm.normal_update()
    new_faces = crotch_cover + anus_patch + pasty
    cover_verts = {v for f in new_faces for v in f.verts}
    edge = feathered | feather
    clear = min(gap(mw @ v.co) for v in cover_verts - edge)
    assert clear >= CLEAR_MIN_M, ("a cover vertex lies on the skin", clear)
    face_clear = min(gap(mw @ f.calc_center_median()) for f in new_faces if not edge & set(f.verts))
    assert face_clear >= CLEAR_MIN_M, ("a cover face lies on the skin", face_clear)
    # the pasty rims feather onto the skin: on it (within CLEAR_STEP_M of 0), never under it, as their faces. The
    # rings inside the feather stand over the skin, never under it, nor do their faces
    def over(p):  # signed: under 0 inside the skin
        loc, nrm = skin.find_nearest(p)[:2]
        return (p - loc).dot(nrm)

    rim_gap = [gap(mw @ v.co) for v in feathered]
    rim_faces = [over(mw @ f.calc_center_median()) for f in pasty if edge & set(f.verts)]
    ramp = [over(mw @ v.co) for v in feather]
    assert rim_gap and max(rim_gap) <= CLEAR_STEP_M and min(rim_faces) >= 0.0 and min(ramp) > 0.0, (
        "a pasty rim off the skin or a rim face under it", max(rim_gap), min(rim_faces), min(ramp))
    print("PASTY rim mm", round(max(rim_gap) * 1000, 4), "rim faces mm", round(min(rim_faces) * 1000, 4),
          "feather rings mm", round(min(ramp) * 1000, 4), round(max(ramp) * 1000, 4))
    # cut corners take the weights of both ends of their edge: every cover vertex is fully weighted
    assert all(abs(sum(v[dvert].values()) - 1.0) < 1e-3 for v in cover_verts), "a cover vertex is not fully weighted"
    # in every direction the rim lies PASTY_MARGIN_M past the pigment edge, measured on the built rim
    print("PASTY margin mm", {s: tuple(round(m * 1000, 3) for m in v) for s, v in margin.items()}, "reach mm",
          {s: round(r * 1000, 3) for s, r in reach.items()}, "faces", len(pasty), "clear mm", round(clear * 1000, 4),
          "uv fit", round(uv_fit_err, 5))
    assert sorted(margin) == ["L", "R"] and all(PASTY_MARGIN_M[0] <= lo and hi <= PASTY_MARGIN_M[1]
                                                for lo, hi in margin.values()), margin
    turned = [f for f in pasty if (m3 @ f.normal).dot(rims[side_of((mw @ f.calc_center_median()).y)][1]) <= 0]
    assert not turned, ("pasty faces turned over", len(turned))
    # the anus patch as built: every corner and centre stays hidden under each panty
    shown = [f for f in anus_patch
             if not all(hidden(mw @ v.co) for v in f.verts) or not hidden(mw @ f.calc_center_median())]
    assert not shown, ("the anus patch shows beside a panty", len(shown))
    for f in new_faces:
        f.material_index = i_cover
    print("COVER cut crotch faces", len(crotch_cover), "anus faces", len(anus_patch), "anus half mm", half * 1000)
    assert not [f for f in bm.faces if f.calc_area() * scale * scale * 1e6 < ZERO_MM2], "faces with no area"
    assert all(v.link_faces for v in bm.verts), "loose vertices"
    bm.to_mesh(me)
    bm.free()
    me.materials.pop(index=i_nip)
    names = [m.name for m in me.materials]
    assert names == [BASE, "MI_CH_P_EVE_43", DETAIL, COVER], names
    i_cover = names.index(COVER)
    assert sum(p.material_index == i_cover for p in me.polygons) == len(new_faces)
    # the FBX carries custom normals: crease and cover faces get the normals of their new shape.
    # Every other corner keeps its own, the nipples too. (A zero vector does not reset a corner in Blender 5.2.)
    nrm = [tuple(n.vector) for n in me.corner_normals]
    with bpy.context.temp_override(object=body, active_object=body):
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    auto = [tuple(n.vector) for n in me.corner_normals]
    marks, band = me.attributes["sbo_cover"].data, me.attributes["sbo_slit"].data
    # the band (the poked fill on the crease midline) has tiny triangles whose normals speckle the shading:
    # its normals are averaged with their neighbours'. The shape stays as it is.
    adj = {}
    for e in me.edges:
        a, b = e.vertices
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    soft = smooth_normals({i: tuple(n.vector) for i, n in enumerate(me.vertex_normals)}, adj,
                          [i for i, b in enumerate(band) if b.value == 1], NORMAL_SMOOTH)
    for p in me.polygons:
        if marks[p.index].value == 3 or p.material_index == i_cover:
            for li in p.loop_indices:
                vi = me.loops[li].vertex_index
                nrm[li] = soft[vi] if marks[p.index].value == 3 and band[vi].value == 1 else auto[li]
    me.normals_split_custom_set(nrm)
    me.attributes.remove(me.attributes["sbo_cover"])
    me.attributes.remove(me.attributes["sbo_slit"])

    report = {"inside_faces_removed": len(inside), "crease_verts": moved, "band_verts": n_slit,
              "band_merged": merges, "mound_sink_mm": round(sink * 1000, 4),
              "groove_excess_mm": round(excess * 1000, 4),
              "groove_under_panty_mm": round(under * 1000, 4),
              "groove_under_panty_front_mm": round(under_front * 1000, 4),
              "crease_profile": [dict(zip(("view", "at_mm", "depth_mm", "ridges_mm", "cap_mm"), r))
                                 for r in profile_rows], "cover_faces": len(new_faces),
              "pasty_faces": len(pasty), "crotch_cover_faces": len(crotch_cover), "anus_patch_faces": len(anus_patch),
              "anus_patch_half_mm": half * 1000,
              "cover_push_mm": PUSH_M * 1000, "cover_clear_min_mm": round(clear * 1000, 4),
              "areola_edge_mm": {s: (round(min(e) * 1000, 2), round(max(e) * 1000, 2)) for s, e in areolas.items()},
              "pasty_margin_mm": {s: tuple(round(m * 1000, 3) for m in v) for s, v in margin.items()},
              "pasty_reach_mm": {s: round(r * 1000, 3) for s, r in reach.items()},
              "nipple_uv_fit": round(uv_fit_err, 6),
              "zero_area_faces_removed": len(flat), "loose_verts_removed": len(loose), "panties": len(panties)}
    stem = os.path.splitext(out)[0]
    export_sbfbx(bpy, [body], arm, stem + ".partial.fbx")
    with open(stem + ".partial.json", "w") as f:
        json.dump(report, f, indent=1)
    os.replace(stem + ".partial.fbx", out)  # another tool may read the body while this one runs
    os.replace(stem + ".partial.json", stem + ".json")
    print("COVER", report)


if __name__ == "__main__":
    main()
