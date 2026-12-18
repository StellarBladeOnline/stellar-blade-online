#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Split a baked outfit FBX into one FBX per piece of tools/closet/pieces.json (armature + that piece, no body).

Run: blender -b --factory-startup -P tools/closet/split.py -- <baked.fbx> <CyberIdol|BattleQueen> <out_dir>
A piece lists objects (kept whole) or materials (their faces are cut out of whatever object holds them).
Asserts: every garment object (CI) or garment material (BQ) lands in exactly one piece. No piece
carries a body material (MI_Basebody_V02_F2, MI_FitBase_*). Export is bake.export_sbfbx (env OG_SBFBX).
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bake import export_sbfbx  # noqa: E402

BODY = re.compile(r"^(MI_Basebody_V02_F2|MI_FitBase_.*)$")


def plan(pieces, objects):
    """objects = {name: [material names]}. Returns {id: {object: set(material)}} the faces each piece takes.
    Raises when a garment object or material is taken by no piece or by two."""
    out = {p["id"]: {} for p in pieces}
    taken = {}
    for p in pieces:
        for ob, mats in objects.items():
            if "objects" in p:
                want = set(mats) if ob in p["objects"] else set()
            else:
                want = {m for m in mats if m in p["materials"]}
            want = {m for m in want if not BODY.match(m)}
            for m in want:
                assert (ob, m) not in taken, ("two pieces", ob, m, taken[(ob, m)], p["id"])
                taken[(ob, m)] = p["id"]
            if want:
                out[p["id"]].setdefault(ob, set()).update(want)
    for ob, mats in objects.items():
        for m in mats:
            assert BODY.match(m) or (ob, m) in taken, ("no piece", ob, m)
    for p in pieces:
        assert out[p["id"]], ("empty piece", p["id"])
    return out


def main():
    import bpy
    import bmesh

    src, which, out_dir = sys.argv[sys.argv.index("--") + 1:][:3]
    pieces = [p for p in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pieces.json")))
              if p["set"] == which]
    for n in list(bpy.data.objects.keys()):
        bpy.data.objects.remove(bpy.data.objects[n])
    bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False, primary_bone_axis="Y", secondary_bone_axis="X")
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    assert len(arm) == 1
    arm = arm[0]
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        o.name = "src_" + o.name
    objects = {o.name[4:]: [s.material.name for s in o.material_slots] for o in meshes}
    todo = plan(pieces, objects)
    os.makedirs(out_dir, exist_ok=True)
    for p in pieces:
        made = []
        for ob, mats in todo[p["id"]].items():
            src_ob = bpy.data.objects["src_" + ob]
            new = src_ob.copy()
            new.data = src_ob.data.copy()
            new.name = ob
            new.data.name = ob
            bpy.context.scene.collection.objects.link(new)
            bm = bmesh.new()
            bm.from_mesh(new.data)
            slots = [s.material.name for s in new.material_slots]
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if slots[f.material_index] not in mats], context="FACES")
            used = {f.material_index for f in bm.faces}
            bm.to_mesh(new.data)
            bm.free()
            # materials.clear() would reset every face to slot 0, so pop the unused slots (highest first; Blender shifts the faces)
            for i in reversed(range(len(new.data.materials))):
                if i not in used:
                    new.data.materials.pop(index=i)
            assert {q.material_index for q in new.data.polygons} == set(range(len(new.data.materials))), (p["id"], ob)
            names = [s.material.name for s in new.material_slots]
            assert names and not any(BODY.match(n) for n in names), (p["id"], names)
            assert set(names) == set(mats), (p["id"], names, mats)
            made.append(new)
        export_sbfbx(bpy, made, arm, os.path.join(out_dir, p["id"] + ".fbx"))
        print("PIECE", p["id"], [(o.name, len(o.data.polygons)) for o in made])
        for o in made:
            bpy.data.objects.remove(o)


if __name__ == "__main__":
    main()
