#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Bake Eve's fixed body shape into a source FBX and drop the parts that never ship.

Run: blender -b --factory-startup -P tools/closet/bake.py -- <in.fbx> <out.fbx>
Writes <out.fbx> and <out.fbx without extension>.json = {"objects": [kept], "dropped": [...], "keys_removed": N}
plus the stomach numbers (stomach_bump_mm_before, stomach_bump_mm, stomach_max_move_mm, stomach_moved_verts)
and the areola numbers per side L/R (areola_dome_mm_before_*, areola_dome_mm_*, nipple_mm_before_*, nipple_mm_*,
areola_base_mm_before_*, nipple_tip_drop_mm_*, then areola_moved_verts, areola_max_move_mm) when the source holds the
PFR body.
Every FB_* key is set to 0 except FB_AbsSmooth = 1. The mix becomes the mesh. No shape key ships.
Then the PFR body's stomach is smoothed (smooth_stomach, see STOMACH_*): the bump under the navel goes.
The cone round each nipple is flattened (flatten_areola, see AREOLA_* and NIPPLE_*): the nipple keeps its shape.
Dropped: cum, prc and pubic objects, tattoos and every head or face mesh.
The export goes through the Stellar Blade FBX exporter fork, like the source builds (og_export4.py, sf08 exp.py).
Set OG_SBFBX to the fork's io_scene_fbx folder, the one that holds export_fbx_bin.py and sb-json.
The settings are the ones the sources were written with: Y up, -Z forward, bone axes Y and X, no leaf bones,
unit scale applied, object scale kept, SB_FIXA = {} so the BindPose is the plain rest pose.
"""
import json
import os
import re
import sys

# face and head only as a whole word part, so a garment like sf_fighter_headband or surface_gem stays
_DROP = re.compile(r"(^|_)(cum|prc|tat)_|pubic|(^|_)(ci|bq|fb)?(face|head)(_|\d|$)", re.I)

# The stomach smooth (Schizo, 2026-12-19: "the little bump on the stomache pertruding out ... please smooth that
# out"). PFR's base sculpt has a strip under the navel (z 1.09-1.12 m, |y| under 15 mm) that stands proud of the
# stomach. FB_AbsSmooth pulls the abs beside it in by 2-3.6 mm and leaves the strip, so it sticks out of the side
# contour alone. smooth_stomach() moves the front of the stomach straight back (-X) onto a fair surface: a thin
# plate spline x(y, z) fitted to the front round the core. Only skin above that surface moves. Round the navel the
# move is blurred (STOMACH_NAVEL_M).
# World metres, +X front, Y lateral, Z up. Only the PFR body (STOMACH_BODY) is smoothed.
STOMACH_BODY = "fitbase_body"
STOMACH_CORE_M = (0.036, 1.072, 1.140)  # the core: |y| up to the first value, z between the other two
STOMACH_FALL_M = 0.030  # the moves fade out over this distance round the core (smoothstep). Past it nothing moves
STOMACH_FRONT_M = 0.030  # only skin in front of this x is the stomach (the back of the body never moves)
STOMACH_BIN_M = 0.002  # the fit takes one mean point per bin of this size from the front within FALL + 1 cm
STOMACH_SOFT_M = 0.0005  # a move eases in over its first 0.5 mm, so the skin bends where it starts to move
TPS_LAMBDA = 1e-7  # thin plate smoothing (m^2) of every ring fit (ring_fit): close to interpolation
# the bump: the side contour (front-most x per z) against a cubic through the contour at these two z and the slopes
# there (the bump's ends). The old body stands 3.8 mm over it at z 1.107.
STOMACH_BUMP_ENDS_M, STOMACH_BUMP_MAX_MM = (1.075, 1.142), 0.5
STOMACH_TORSO_Y_M = 0.08  # the contour looks at the torso only: the hanging arms lie further out
# The navel's lower lip sits on the bump. Moved alone, the lip goes flat against the still hole and shows a lit rim.
# Round the pit (the deepest skin under the fair surface) the move is a gaussian blur of itself (sigma, first value),
# so the hole goes back with its lip. The blur fades to the plain move between the two radii (y-z distance to the pit).
STOMACH_NAVEL_M = (0.002, 0.008, 0.016)
# The areola flatten (Schizo, 2026-12-19: "The areola is not puffy or pertruding, or shouldn't be"). PFR's breast
# carries a cone round each nipple: its height under the nipple (the plane on NIPPLE_BASE_M, at the tip) is 4.83 mm
# over the breast's fair surface. It falls about 0.35 mm per mm to under 0.1 mm at r 24-26 mm. Under the bra and
# tight tops it shows as a raised disc.
# flatten_areola() works in the plane across the nipple axis (the area-weighted normal of the MI_FitBase_Nipples
# patch, from its centre). The fair surface is a thin plate spline h(x, y) fitted on the skin AREOLA_FIT_M from the
# axis. Skin above it moves down the axis onto it. The nipple moves down whole by the cone's height at its base (a
# plane fitted there, NIPPLE_BASE_M), so it keeps its shape and its height over the skin round it. NIPPLE_SOFT_M is a
# fillet where it meets the skin. Past AREOLA_FIT_M[0] nothing moves.
NIPPLE_MAT = "MI_FitBase_Nipples"
AREOLA_FIT_M = (0.030, 0.045)
AREOLA_FADE_M = 0.004  # the moves fade out by smoothstep over this, inside AREOLA_FIT_M[0]
AREOLA_FRONT_M = (-0.003, 0.012)  # the breast's front skin lies this far under to over the fair surface (the cone
# and the nipple tip lie inside, the back of the breast and the arm far outside)
AREOLA_DEPTH_M = 0.05  # skin within AREOLA_FIT_M[1] of the axis and less than this under the patch centre is the
# breast's front (it lies within 25 mm, the back of the body 85 mm or more under it)
AREOLA_BIN_M = 0.0015  # the fit takes one mean point per bin of this size (split seam vertices are one point)
NIPPLE_BASE_M = (0.0065, 0.008)  # the nipple meets the cone on this ring round the nipple centre (where the slope
# turns from the nipple's 1.1 to the cone's 0.35)
NIPPLE_TOP_M = 0.002  # the nipple centre: the middle of the skin within this of the tip's height
NIPPLE_SOFT_M = 0.0004  # the fillet: the nipple's height over the skin eases in over this either side of 0
# what is left of the dome: the highest skin over the fair surface from AREOLA_DOME_M round the nipple (past it and
# its fillet) to the fade. The old body stands 4.26 mm there (at r 9 mm), the flattened one 0.
AREOLA_DOME_M, AREOLA_DOME_MAX_MM = 0.009, 0.2
NIPPLE_KEEP_MM = 0.2  # the nipple's height over the skin round it changes by at most this
NIPPLE_DROP_TOL_MM = 0.01  # the tip moves down the axis by at most the dome's height under it plus this


def stomach_core_distance(y, z):
    """Distance (m) in the y-z plane from the core box; 0 inside it."""
    import numpy as np

    cy, z0, z1 = STOMACH_CORE_M
    return np.hypot(np.maximum(np.abs(y) - cy, 0), np.maximum(np.maximum(z0 - z, z - z1), 0))


def thin_plate(points, values, lam):
    """2D thin plate spline through points (n, 2) with smoothing lam. Returns f(q (m, 2)) -> (m,)."""
    import numpy as np

    def kernel(a, b):
        r = np.linalg.norm(a[:, None] - b[None], axis=2)
        return np.where(r > 0, r * r * np.log(np.where(r > 0, r, 1.0)), 0.0)

    n = len(points)
    poly = np.c_[np.ones(n), points]
    a = np.zeros((n + 3, n + 3))
    a[:n, :n] = kernel(points, points) + lam * np.eye(n)
    a[:n, n:], a[n:, :n] = poly, poly.T
    sol = np.linalg.solve(a, np.r_[values, np.zeros(3)])
    return lambda q: kernel(q, points) @ sol[:n] + np.c_[np.ones(len(q)), q] @ sol[n:]


def ring_fit(u, w, h, ring, bin_m, lam=TPS_LAMBDA):
    """A fair surface h(u, w): a thin plate spline through the points in ring (mask), one mean point per bin of
    bin_m (split seam vertices are one point). Returns f(q (m, 2)) -> (m,)."""
    import numpy as np

    inv = np.unique(np.round(np.c_[u[ring], w[ring]] / bin_m).astype(int), axis=0, return_inverse=True)[1].ravel()
    count = np.bincount(inv)
    return thin_plate(np.c_[np.bincount(inv, u[ring]), np.bincount(inv, w[ring])] / count[:, None],
                      np.bincount(inv, h[ring]) / count, lam)


def axis_frame(co, centre, axis):
    """The points co (n, 3) in the plane across axis through centre: (x, y, height along the axis)."""
    import numpy as np

    a = np.asarray(axis, float) / np.linalg.norm(axis)
    e1 = np.cross(a, (0.0, 0.0, 1.0))
    e1 /= np.linalg.norm(e1)
    rel = np.asarray(co, float) - np.asarray(centre, float)
    return rel @ e1, rel @ np.cross(a, e1), rel @ a


def smooth_stomach(co):
    """co (n, 3) world metres -> a copy with the front of the stomach moved back onto the fair surface."""
    import numpy as np

    y, z, x = co[:, 1], co[:, 2], co[:, 0]
    dist = stomach_core_distance(y, z)
    front = x > STOMACH_FRONT_M
    fit = ring_fit(y, z, x, front & (dist > 0) & (dist < STOMACH_FALL_M + 0.01), STOMACH_BIN_M)
    near = np.where(front & (dist < STOMACH_FALL_M))[0]
    height = x[near] - fit(np.c_[y[near], z[near]])
    above = np.maximum(height, 0.0)
    k = STOMACH_SOFT_M
    ease = np.where(above < k, above * above / (2 * k), above - k / 2)
    t = 1 - dist[near] / STOMACH_FALL_M
    move = np.zeros(len(co))
    move[near] = t * t * (3 - 2 * t) * ease
    sigma, r0, r1 = STOMACH_NAVEL_M
    pit = near[np.argmin(height)]
    r = np.hypot(y - y[pit], z - z[pit])
    zone = np.where(front & (r < r1))[0]
    yz = np.c_[y[zone], z[zone]]
    inv = np.unique(np.round(yz / (STOMACH_BIN_M / 2)).astype(int), axis=0, return_inverse=True)[1].ravel()
    count = np.bincount(inv)
    cells = np.c_[np.bincount(inv, yz[:, 0]), np.bincount(inv, yz[:, 1])] / count[:, None]
    w = np.exp(-0.5 * (np.linalg.norm(yz[:, None] - cells[None], axis=2) / sigma) ** 2) * count
    blur = w @ (np.bincount(inv, move[zone]) / count) / w.sum(1)
    s = np.clip((r[zone] - r0) / (r1 - r0), 0, 1)
    f = 1 - s * s * (3 - 2 * s)
    move[zone] = f * blur + (1 - f) * move[zone]
    out = co.copy()
    out[:, 0] -= move
    return out


def areola_frame(co, centre, axis):
    """The breast round one nipple in the plane across axis (from centre). Returns (x, y, h, d, front, nipple) for
    every vertex: plane coordinates, height along the axis, height over the fair surface (nan off the front skin),
    the front skin within AREOLA_FIT_M[0] and the nipple centre (x, y)."""
    import numpy as np

    x, y, h = axis_frame(co, centre, axis)
    rho = np.hypot(x, y)
    skin = np.where((rho < AREOLA_FIT_M[1]) & (h > -AREOLA_DEPTH_M))[0]  # the breast's front, not the back
    fit = ring_fit(x, y, h, skin[rho[skin] >= AREOLA_FIT_M[0]], AREOLA_BIN_M)
    d = np.full(len(co), np.nan)
    inside = skin[rho[skin] < AREOLA_FIT_M[0]]
    d[inside] = h[inside] - fit(np.c_[x[inside], y[inside]])
    front = (d > AREOLA_FRONT_M[0]) & (d < AREOLA_FRONT_M[1])
    tip = np.nanmax(np.where(front, d, np.nan))
    top = front & (d > tip - NIPPLE_TOP_M)
    return x, y, h, d, front, (x[top].mean(), y[top].mean())


def nipple_base(x, y, d, front, nipple):
    """The cone's height under the nipple: a plane d(x, y) fitted on the front skin of the NIPPLE_BASE_M ring round
    the nipple centre. Returns (rn, base): each vertex's distance to the nipple centre and the plane's height there."""
    import numpy as np

    rn = np.hypot(x - nipple[0], y - nipple[1])
    ring = front & (rn >= NIPPLE_BASE_M[0]) & (rn < NIPPLE_BASE_M[1])
    assert ring.sum() >= 8, ("too few skin vertices on the nipple base ring", int(ring.sum()))
    p = np.linalg.lstsq(np.c_[np.ones(ring.sum()), x[ring], y[ring]], d[ring], rcond=None)[0]
    return rn, p[0] + p[1] * x + p[2] * y


def areola_numbers(co, centre, axis):
    """(dome mm, nipple mm, tip, base mm): the highest front skin over the fair surface from AREOLA_DOME_M round the
    nipple out to the fit ring, the nipple tip over the cone's base plane, the tip's vertex and the base plane's height
    over the fair surface at the tip (the dome's height under the nipple: what flatten_areola moves the nipple by)."""
    import numpy as np

    x, y, h, d, front, nipple = areola_frame(co, centre, axis)
    rn, base = nipple_base(x, y, d, front, nipple)
    tip = np.nanargmax(np.where(front, d, np.nan))
    dome = front & (rn >= AREOLA_DOME_M) & (np.hypot(x, y) < AREOLA_FIT_M[0] - AREOLA_FADE_M)
    return float(d[dome].max() * 1000), float((d[tip] - base[tip]) * 1000), int(tip), float(base[tip] * 1000)


def flatten_areola(co, centre, axis):
    """co (n, 3) world metres -> a copy with the cone round one nipple moved down the axis onto the breast's fair
    surface. The nipple moves down whole by the cone's base plane (nipple_base); a fillet NIPPLE_SOFT_M wide eases it
    into the skin. Every move goes down the axis. Skin past AREOLA_FIT_M[0] stays. Returns (co, the nipple's vertices:
    they keep their shape, so the slit at the tip may face up the axis)."""
    import numpy as np

    a = np.asarray(axis, float) / np.linalg.norm(axis)
    x, y, h, d, front, nipple = areola_frame(co, centre, axis)
    rn, base = nipple_base(x, y, d, front, nipple)
    n = d - base  # the nipple's height over the skin round it: under 0 past the nipple base
    k = NIPPLE_SOFT_M
    keep = np.where(n >= k, n, np.where(n > -k, (n + k) ** 2 / (4 * k), 0.0))
    keep[rn > 2 * NIPPLE_BASE_M[1]] = 0.0
    move = np.where(front, np.maximum(d - keep, 0.0), 0.0)
    t = np.clip((AREOLA_FIT_M[0] - np.hypot(x, y)) / AREOLA_FADE_M, 0.0, 1.0)
    move *= t * t * (3 - 2 * t)
    return co - np.outer(move, a), front & (keep > 0)


def front_contour(co, tris, zs):
    """Front-most x of the torso's cross-section at each z (the side view's front line). nan where it has none."""
    import numpy as np

    p = co[tris]
    best = np.full(len(zs), -np.inf)
    for i, j in ((0, 1), (1, 2), (2, 0)):
        a, b = p[:, i], p[:, j]
        lo, hi = np.minimum(a[:, 2], b[:, 2]), np.maximum(a[:, 2], b[:, 2])
        for k, zk in enumerate(zs):
            m = (lo <= zk) & (hi >= zk)
            if not m.any():
                continue
            aa, bb = a[m], b[m]
            dz = bb[:, 2] - aa[:, 2]
            s = np.clip((zk - aa[:, 2]) / np.where(dz == 0, 1.0, dz), 0, 1)[:, None]
            q = aa + s * (bb - aa)
            q = q[np.abs(q[:, 1]) < STOMACH_TORSO_Y_M]
            if len(q):
                best[k] = max(best[k], q[:, 0].max())
    return np.where(np.isfinite(best), best, np.nan)


def stomach_bump_mm(co, tris):
    """How far (mm) the side contour stands over the fair cubic between STOMACH_BUMP_ENDS_M."""
    import numpy as np

    z0, z1 = STOMACH_BUMP_ENDS_M
    dz = 0.001
    zs = np.arange(z0 - 2 * dz, z1 + 2.5 * dz, dz)
    xs = front_contour(co, tris, zs)
    i0, i1 = 2, len(zs) - 3
    s0, s1 = ((xs[i + 2] - xs[i - 2]) / (4 * dz) for i in (i0, i1))
    h = zs[i1] - zs[i0]
    t = (zs - zs[i0]) / h
    cubic = ((2 * t ** 3 - 3 * t ** 2 + 1) * xs[i0] + (t ** 3 - 2 * t ** 2 + t) * h * s0
             + (-2 * t ** 3 + 3 * t ** 2) * xs[i1] + (t ** 3 - t ** 2) * h * s1)
    return float(np.max((xs - cubic)[i0:i1 + 1]) * 1000)


def key_value(name):
    return 1.0 if name == "FB_AbsSmooth" else 0.0


def dropped(object_name):
    return bool(_DROP.search(object_name))


def bake_keys(ob):
    """Make the mixed shape the mesh and remove every key. Returns how many keys were removed."""
    keys = ob.data.shape_keys
    if keys is None:
        return 0
    blocks = list(keys.key_blocks)
    for kb in blocks:
        kb.mute = False
        kb.slider_max = max(kb.slider_max, 1.0)  # value clamps to the slider range
        kb.value = key_value(kb.name)
    mix = ob.shape_key_add(name="baked", from_mix=True)
    co = [0.0] * (len(ob.data.vertices) * 3)
    mix.data.foreach_get("co", co)
    for kb in reversed(list(keys.key_blocks)):
        ob.shape_key_remove(kb)
    ob.data.vertices.foreach_set("co", co)
    ob.data.update()
    return len(blocks)


def smooth_body(bpy, ob):
    """Smooth the stomach and flatten the areolas of the baked body in place. The moved corners keep their custom
    normal, turned with the shape (old to new auto normal). UVs, vertex order, weights and every other vertex stay.
    Returns the numbers."""
    import numpy as np

    me = ob.data
    mw = np.array(ob.matrix_world)
    loc = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", loc)
    loc = loc.reshape(-1, 3)
    co = loc @ mw[:3, :3].T + mw[:3, 3]
    me.calc_loop_triangles()
    tris = np.zeros(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get("vertices", tris)
    tris = tris.reshape(-1, 3)
    new = smooth_stomach(co)
    # the nipple patch per side: its area-weighted normal is the nipple axis, the mean of its face centres the origin
    nip = [m.name for m in me.materials].index(NIPPLE_MAT)
    areolas = {}
    for side, sign in (("L", 1), ("R", -1)):
        faces = [p for p in me.polygons if p.material_index == nip and co[list(p.vertices)].mean(0)[1] * sign > 0]
        nrm = sum(np.array(p.normal) * p.area for p in faces) @ np.linalg.inv(mw[:3, :3])
        areolas[side] = (np.mean([co[list(p.vertices)].mean(0) for p in faces], axis=0), nrm / np.linalg.norm(nrm))
    nipple_before = {s: areola_numbers(co, *ca) for s, ca in areolas.items()}
    nipple = np.zeros(len(co), bool)
    for c, a in areolas.values():
        new, whole = flatten_areola(new, c, a)
        nipple |= whole
    moved = np.abs(new - co).max(1) > 0

    def corner_normals():
        n = np.zeros(len(me.loops) * 3)
        me.corner_normals.foreach_get("vector", n)
        return n.reshape(-1, 3)

    custom = corner_normals()
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    before = corner_normals()
    vn = np.zeros(len(me.vertices) * 3)
    me.vertex_normals.foreach_get("vector", vn)
    vn = vn.reshape(-1, 3) @ np.linalg.inv(mw[:3, :3])  # normals go by the inverse transpose
    out = (((new - co) * vn).sum(1) > 0) & ~nipple  # the nipples move whole (the slit at the tip faces anywhere)
    # only the navel's overhang faces back (n_x < 0): the blur gives it thousandths of a mm. Those vertices stay put
    assert np.abs(new - co)[out].max(initial=0) < 1e-5, ("a stomach vertex moves out along its normal", out.sum())
    new[out] = co[out]
    moved = np.abs(new - co).max(1) > 0
    me.vertices.foreach_set("co", ((new - mw[:3, 3]) @ np.linalg.inv(mw[:3, :3]).T).ravel())
    me.update()
    after = corner_normals()
    vi = np.zeros(len(me.loops), dtype=np.int64)
    me.loops.foreach_get("vertex_index", vi)
    turn = moved[vi]
    a, b, c = before[turn], after[turn], custom[turn]
    axis = np.cross(a, b)
    cos = (a * b).sum(1, keepdims=True)
    s2 = (axis * axis).sum(1, keepdims=True)
    k = np.where(s2 > 1e-20, (1 - cos) / np.where(s2 > 1e-20, s2, 1.0), 0.0)
    custom[turn] = c * cos + np.cross(axis, c) + axis * (axis * c).sum(1, keepdims=True) * k  # Rodrigues: a onto b
    me.normals_split_custom_set([tuple(n) for n in custom])
    stomach = stomach_core_distance(co[:, 1], co[:, 2]) < STOMACH_FALL_M
    report = {"stomach_bump_mm_before": round(stomach_bump_mm(co, tris), 2),
              "stomach_bump_mm": round(stomach_bump_mm(new, tris), 2),
              "stomach_max_move_mm": round(float(np.abs(new - co)[stomach].max()) * 1000, 3),
              "stomach_moved_verts": int((moved & stomach).sum())}
    for s, (c, a) in areolas.items():
        after = areola_numbers(new, c, a)
        report["areola_dome_mm_before_" + s], report["areola_dome_mm_" + s] = (round(v[0], 2) + 0.0 for v in
                                                                               (nipple_before[s], after))
        report["nipple_mm_before_" + s], report["nipple_mm_" + s] = (round(v[1], 2) for v in (nipple_before[s], after))
        tip = nipple_before[s][2]
        drop = float((co[tip] - new[tip]) @ a) * 1000
        report["areola_base_mm_before_" + s] = round(nipple_before[s][3], 2)
        report["nipple_tip_drop_mm_" + s] = round(drop, 2)
        assert after[0] <= AREOLA_DOME_MAX_MM, (s, report)
        assert abs(after[1] - nipple_before[s][1]) <= NIPPLE_KEEP_MM, (s, report)
        assert drop <= nipple_before[s][3] + NIPPLE_DROP_TOL_MM, ("the nipple sinks past the dome", s, report)
    report["areola_moved_verts"] = int((moved & ~stomach).sum())
    report["areola_max_move_mm"] = round(float(np.linalg.norm(new - co, axis=1)[~stomach].max()) * 1000, 3)
    assert report["stomach_bump_mm"] <= STOMACH_BUMP_MAX_MM, report
    return report


def export_sbfbx(bpy, objs, arm, path):
    """Write arm + objs with the Stellar Blade exporter fork, same call as og_export4.export_meshes."""
    import importlib.util
    from bpy_extras.io_utils import axis_conversion
    addon = os.environ.get("OG_SBFBX")
    assert addon and os.path.exists(os.path.join(addon, "export_fbx_bin.py")), "set OG_SBFBX to the SB FBX exporter folder"
    spec = importlib.util.spec_from_file_location("sbfbx5", os.path.join(addon, "__init__.py"),
                                                  submodule_search_locations=[addon])
    mod = importlib.util.module_from_spec(spec)
    sys.modules["sbfbx5"] = mod
    spec.loader.exec_module(mod)
    from sbfbx5 import export_fbx_bin

    class Ctx:
        selected_objects = [arm] + list(objs)

        def __getattr__(self, k):
            return getattr(bpy.context, k)

    class Op:
        def report(self, t, m):
            print("REPORT", t, m)

    export_fbx_bin.SB_FIXA = {}
    for o in bpy.context.view_layer.objects:
        if o:  # removed objects can linger as None
            o.select_set(o is arm or o in objs)
    bpy.context.view_layer.objects.active = arm
    export_fbx_bin.save(
        Op(), Ctx(), filepath=path, use_selection=True,
        global_matrix=axis_conversion(to_forward="-Z", to_up="Y").to_4x4(),
        apply_unit_scale=True, global_scale=1.0, apply_scale_options="FBX_SCALE_NONE", axis_up="Y", axis_forward="-Z",
        object_types={"ARMATURE", "MESH"}, use_mesh_modifiers=False, mesh_smooth_type="FACE", use_tspace=True,
        use_triangles=True, add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X",
        use_armature_deform_only=False, bake_anim=False, path_mode="AUTO", embed_textures=False,
        armature_nodetype="NULL", stellar_blade_fix=False, stellar_blade_skeleton="EVE", stellar_blade_show_log=False)


def main():
    import bpy

    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
    factory = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    for name in factory:
        bpy.data.objects.remove(bpy.data.objects[name])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    assert len(arm) == 1, arm
    arm = arm[0]
    kept, gone, removed, stomach = [], [], 0, {}
    for ob in list(bpy.data.objects):
        if ob.type != "MESH":
            continue
        if dropped(ob.name):
            gone.append(ob.name)
            bpy.data.objects.remove(ob)
            continue
        removed += bake_keys(ob)
        if ob.name == STOMACH_BODY:
            stomach = smooth_body(bpy, ob)
        kept.append(ob.name)
    export_sbfbx(bpy, [bpy.data.objects[n] for n in kept], arm, out)
    with open(os.path.splitext(out)[0] + ".json", "w") as f:
        json.dump({"objects": sorted(kept), "dropped": sorted(gone), "keys_removed": removed, **stomach}, f, indent=1)


if __name__ == "__main__":
    main()
