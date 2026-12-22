#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The SBO bra strap's pose gate: the strap, its ring, tab and slider against the posed skin over arm sweeps.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/strap_sweep.py -- <body.fbx> <out.json>
<body.fbx> is underwear.py's output, its <body>_underwear.json beside it. Each pose aims the upper arms (Blender
linear skinning), then every strap vertex is measured by its signed distance to the nearest skin face. The strap
group (strap_group) is the bra over STRAP_OVER_TOP_M above the cup top's highest point (bra.top_curve: 1.362 m at
the 3f ring height) away from the centre front (the strap's front run), the rings and their tabs (the JSON's
bra_ring_tab_v: matched by their rest points, whatever their height) and the bra behind the back over BACK_Z_M
(the back run and the slider). The shoulder top is the bra over TOP_Z_M.
Gated (exit 1 when one fails): rest (GATED): no strap vertex inside the skin, GATE_MIN_M or more off it. The arm
across the chest held low (FOLD) is a body fold (ruling R66): there the inner skin of the upper arm runs 2-8 mm
through the chest skin over the whole strap height (z 1.385-1.405 from |y| 0.065 to 0.115), so nothing on that chest
surface can stay hidden. Those poses are listed as report-only. They fail only when missing or a strap vertex lies
over FOLD_FLOOR_M deep. The other poses are reported only: there the skin of the upper arm folds through the torso
skin on the strap line (rulings R36, R44 and R46).
"""
import json
import os
import sys

STRAP_OVER_TOP_M, BACK_Z_M, TOP_Z_M, MID_Y_M = 0.0035, 1.285, 1.43, 0.05
GATE_MIN_M = 0.0008
MATCH_M = 1e-5  # a ring or tab point from the JSON matches the bra vertex this close to it
# arm aims (world directions of the upper arm): both arms, or the left arm across the chest (forearm aimed too)
ARMS = {"arms_raised": (0.05, 0.35, 1.0)}
ARMS.update({"forward_z%+.2f" % z: (1.0, 0.15, z) for z in (-0.6, -0.3, -0.05, 0.0, 0.3, 0.6, 1.0)})
ACROSS = {"across_z%+.2f" % z: (0.65, -0.72, z) for z in (-0.45, -0.35, -0.25, -0.18, -0.10, 0.0, 0.15, 0.3)}
GATED = ("rest",)
# R66: the across-low poses are a body fold (the arm skin lies 2-8 mm inside the chest skin; moving the strap root down
# would break R62's cup top). FOLD_FLOOR_M 5 mm is R66's floor: b6 measured -2.48 / -3.28 / -4.12 mm there
FOLD, FOLD_FLOOR_M = ("across_z-0.45", "across_z-0.35", "across_z-0.25"), 0.005


def failures(results):
    """The gated poses of results ({pose: {"min_mm": x, "inside": n}}) that fail: missing, a strap vertex inside the
    skin or one closer than GATE_MIN_M. A FOLD pose fails when missing or a strap vertex lies over FOLD_FLOOR_M
    inside the skin."""
    bad = []
    for pose in GATED + FOLD:
        r = results.get(pose)
        floor = -FOLD_FLOOR_M if pose in FOLD else GATE_MIN_M
        if r is None or (pose in GATED and r["inside"] > 0) or r["min_mm"] < floor * 1000 - 1e-6:
            bad.append(pose)
    return bad


def folds(results):
    """The FOLD poses of results with a strap vertex inside the skin: listed as body folds (report-only)."""
    return [p for p in FOLD if p in results and results[p]["inside"] > 0]


def strap_group(p, strap_z, ring_tab=()):
    """Indices into p (the bra's rest vertices, world metres) of the strap group: away from the centre front over
    strap_z, behind the back over BACK_Z_M, plus the vertex at each of the ring_tab points."""
    import numpy as np

    p = np.asarray(p, float)
    keep = (np.abs(p[:, 1]) > MID_Y_M) & ((p[:, 2] > strap_z) | ((p[:, 0] < -0.02) & (p[:, 2] > BACK_Z_M)))
    for q in ring_tab:
        d = np.linalg.norm(p - np.asarray(q, float), axis=1)
        k = int(np.argmin(d))
        assert d[k] <= MATCH_M, ("a ring or tab point is not on the bra", q, float(d[k]))
        keep[k] = True
    return np.nonzero(keep)[0]


def main():
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    from mathutils.bvhtree import BVHTree

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bra import top_curve

    src, out_path = sys.argv[sys.argv.index("--") + 1:][:2]
    strap_z = max(z for _, z in top_curve()) + STRAP_OVER_TOP_M
    with open(os.path.splitext(src)[0] + "_underwear.json") as f:
        ring_tab = json.load(f)["bra_ring_tab_v"]
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False, primary_bone_axis="Y",
                             secondary_bone_axis="X")
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    body = [o for o in bpy.data.objects if o.type == "MESH"][0]
    me = body.data
    names = [m.name for m in me.materials]
    bra = names.index("MI_SBO_Bra")
    skin = {names.index(n) for n in ("MI_Basebody_V02_F2", "MI_FitBase_Detail", "MI_CH_P_EVE_43")}
    pb, aw = arm.pose.bones, arm.matrix_world

    def reset():
        for b in pb:
            b.matrix_basis = Matrix()
        bpy.context.view_layer.update()

    def aim(n, child, d):
        bpy.context.view_layer.update()
        cur = ((aw @ pb[child].head) - (aw @ pb[n].head)).normalized()
        q = cur.rotation_difference(Vector(d).normalized())
        mw = aw @ pb[n].matrix
        h = mw.translation.copy()
        pb[n].matrix = aw.inverted() @ (Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ mw)
        bpy.context.view_layer.update()

    def both(d):
        reset()
        for s, y in (("L", 1), ("R", -1)):
            aim("Bip001-%s-UpperArm" % s, "Bip001-%s-Forearm" % s, (d[0], d[1] * y, d[2]))

    def across(d):
        reset()
        aim("Bip001-L-UpperArm", "Bip001-L-Forearm", d)
        aim("Bip001-L-Forearm", "Bip001-L-Hand", (0.3, -0.9, 0.3))

    poses = {"rest": reset}
    poses.update({k: (lambda d=d: both(d)) for k, d in ARMS.items()})
    poses.update({k: (lambda d=d: across(d)) for k, d in ACROSS.items()})
    mw = body.matrix_world
    rest = np.array([tuple(mw @ v.co) for v in me.vertices])
    bv = np.array(sorted({i for p in me.polygons if p.material_index == bra for i in p.vertices}))
    p = rest[bv]
    strap = bv[strap_group(p, strap_z, ring_tab)]
    top = bv[p[:, 2] > TOP_Z_M]
    out = {"n_strap": int(len(strap)), "n_ring_tab": len(ring_tab), "strap_z_mm": round(strap_z * 1000, 2)}
    dg = bpy.context.evaluated_depsgraph_get()
    for name, pose in poses.items():
        pose()
        dg.update()
        ev = body.evaluated_get(dg)
        em = ev.to_mesh()
        v = np.array([tuple(mw @ x.co) for x in em.vertices])
        tree = BVHTree.FromPolygons([tuple(x) for x in v], [tuple(f.vertices) for f in em.polygons
                                                           if f.material_index in skin])

        def sd(ids):
            r = []
            for i in ids:
                loc, n, _, _ = tree.find_nearest(Vector(v[i]))
                r.append((Vector(v[i]) - loc).dot(n))
            return np.array(r)

        d = sd(strap)
        res = {"min_mm": round(float(d.min()) * 1000, 2), "inside": int((d < 0).sum())}
        for s, nm in ((1, "L"), (-1, "R")):
            ids = [i for i in top if np.sign(rest[i, 1]) == s]
            dt = sd(ids)
            res["top_" + nm] = [round(float(dt.min()) * 1000, 2), int((dt < 0).sum())]
        out[name] = res
        ev.to_mesh_clear()
        print("POSE", name, res)
    reset()
    bad = failures(out)
    out["gate_failures"], out["body_folds"] = bad, folds(out)
    with open(out_path, "w") as f:
        json.dump(out, f, indent=1)
    print("STRAPSWEEP", "fail " + ", ".join(bad) if bad else "pass",
          "| body fold, report-only: " + (", ".join(out["body_folds"]) or "none"))
    if bad:
        sys.exit(1)


if __name__ == "__main__":
    main()
