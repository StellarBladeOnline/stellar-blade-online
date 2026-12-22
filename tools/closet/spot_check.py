#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The built body's areola check: the dome of the skin and the disc of the finished bra, read from the FBX.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/spot_check.py -- <body.fbx> <out.json>
<body.fbx> is underwear.py's output (underwear.py runs check() on it after the export, into <body>_spot.json), with
its <body>_underwear.json beside it (the soft point height per nipple,
nipple_lift_mm_*). The build measures both while it runs (bake.py, bra.py). This check measures them again on the
file that ships:
dome_mm_L/R: bake.areola_numbers on the skin round each pasty (bra.nipples: the cover took the MI_FitBase_Nipples
patch into the body's material), along the skin's normal there (garment3d.local_normal). The dome height, at most
bake.AREOLA_DOME_MAX_MM.
disc_mm_*, standoff_mm_*: bra.sheet_disc_mm on the outer side of the bra's sheet round each pasty (sheet_outer: the
largest piece of the bra, its vertices that face out), against the skin and the cover (at most
bra.SPOT_DISC_MAX_MM).
Exit 1 when one fails (failures).
"""
import json
import os
import sys

SKIN = ("MI_Basebody_V02_F2", "MI_FitBase_Detail", "MI_CH_P_EVE_43")


def failures(res, dome_max, disc_max):
    """The keys of res (spot_check's numbers) over their limit: a dome over dome_max, a disc or standoff over
    disc_max, or a side that was not measured."""
    want = ["dome_mm_L", "dome_mm_R"] + ["%s_mm_%d" % (k, s) for s in (0, 1) for k in ("disc", "standoff")]
    bad = [k for k in want if k not in res]
    bad += [k for k in want if k in res and res[k] > (dome_max if k.startswith("dome") else disc_max)]
    return bad


def sheet_outer(faces, normals, n_verts, out):
    """The vertices of the largest connected piece of faces (vertex index lists) whose normals (per vertex, n_verts
    rows) face along out (per vertex): the bra's sheet without its strips and hardware, its outer side."""
    import numpy as np

    parent = list(range(n_verts))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for f in faces:
        for a, b in zip(f, f[1:]):
            parent[root(a)] = root(b)
    used = sorted({i for f in faces for i in f})
    roots = np.array([root(i) for i in used])
    ids, count = np.unique(roots, return_counts=True)
    piece = np.array(used)[roots == ids[np.argmax(count)]]
    return piece[(np.asarray(normals)[piece] * np.asarray(out)[piece]).sum(1) > 0]


def clear_scene(bpy):
    """Removes the objects, meshes, armatures and materials: the imported FBX keeps its material names (after
    underwear.py's build in the same session they would come in as "MI_SBO_Bra.001")."""
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.armatures, bpy.data.materials):
        for d in list(coll):
            coll.remove(d)


def check(src, out_path):
    """Measures src (underwear.py's FBX) into out_path (JSON). Clears the scene first. Returns failures()."""
    import bpy
    import numpy as np

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import bake
    import bra
    import garment3d as G3

    with open(os.path.splitext(src)[0] + "_underwear.json") as f:
        built = json.load(f)
    clear_scene(bpy)
    bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False, primary_bone_axis="Y",
                             secondary_bone_axis="X")
    body = [o for o in bpy.data.objects if o.type == "MESH"][0]
    me, mw = body.data, np.array(body.matrix_world)
    names = [m.name for m in me.materials]
    co = np.array([tuple(v.co) for v in me.vertices]) @ mw[:3, :3].T + mw[:3, 3]

    def verts(mats):
        ids = {names.index(n) for n in mats}
        return sorted({i for p in me.polygons if p.material_index in ids for i in p.vertices})

    skin = co[verts(SKIN)]
    cover = verts(["MI_SBO_Cover"])
    under = np.r_[skin, co[cover]]
    i_bra = names.index("MI_SBO_Bra")
    bra_f = [list(p.vertices) for p in me.polygons if p.material_index == i_bra]
    vn = np.array([tuple(v.normal) for v in me.vertices]) @ np.linalg.inv(mw[:3, :3])
    res = {}
    for k, c in enumerate(bra.nipples(co, cover)):
        axis = G3.local_normal(skin, c)
        res["dome_mm_" + "LR"[k]] = round(bake.areola_numbers(skin, c, axis)[0], 3)
        disc, stand = bra.sheet_disc_mm(co[sheet_outer(bra_f, vn, len(co), np.tile(axis, (len(co), 1)))], under, c,
                                        G3.local_normal(under, c),
                                        bra.CLEAR_M + bra.SHEET_T, built["nipple_lift_mm_%d" % k] / 1000)
        res["disc_mm_%d" % k], res["standoff_mm_%d" % k] = round(disc, 3), round(stand, 3)
    bad = failures(res, bake.AREOLA_DOME_MAX_MM, bra.SPOT_DISC_MAX_MM)
    res["failures"] = bad
    with open(out_path, "w") as f:
        json.dump(res, f, indent=1)
    print("SPOTCHECK", res)
    return bad


def main():
    if check(*sys.argv[sys.argv.index("--") + 1:][:2]):
        sys.exit(1)


if __name__ == "__main__":
    main()
