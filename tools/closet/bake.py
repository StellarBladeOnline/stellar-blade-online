#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Bake Eve's fixed body shape into a source FBX and drop the parts that never ship.

Run: blender -b --factory-startup -P tools/closet/bake.py -- <in.fbx> <out.fbx>
Writes <out.fbx> and <out.fbx without extension>.json = {"objects": [kept], "dropped": [...], "keys_removed": N}.
Every FB_* key is set to 0 except FB_AbsSmooth = 1, the mix becomes the mesh and no shape key ships.
Dropped: cum, prc and pubic objects, tattoos and every head or face mesh.
The export settings are the ones the source FBX files were written with (Y up, -Z forward, bone axes Y and X,
no leaf bones, unit scale applied, object scale kept).
"""
import json
import os
import re
import sys

_DROP = re.compile(r"(^|_)(cum|prc|tat)_|pubic|face|head", re.I)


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
        kb.value = key_value(kb.name)
    mix = ob.shape_key_add(name="baked", from_mix=True)
    co = [0.0] * (len(ob.data.vertices) * 3)
    mix.data.foreach_get("co", co)
    for kb in reversed(list(keys.key_blocks)):
        ob.shape_key_remove(kb)
    ob.data.vertices.foreach_set("co", co)
    ob.data.update()
    return len(blocks)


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
    kept, gone, removed = [], [], 0
    for ob in list(bpy.data.objects):
        if ob.type != "MESH":
            continue
        if dropped(ob.name):
            gone.append(ob.name)
            bpy.data.objects.remove(ob)
            continue
        removed += bake_keys(ob)
        kept.append(ob.name)
    for ob in bpy.data.objects:
        ob.select_set(ob is arm or ob.name in kept)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.fbx(
        filepath=out, use_selection=True, object_types={"ARMATURE", "MESH"}, use_mesh_modifiers=False,
        axis_up="Y", axis_forward="-Z", apply_unit_scale=True, global_scale=1.0, apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="FACE", use_tspace=True, use_triangles=True, add_leaf_bones=False,
        primary_bone_axis="Y", secondary_bone_axis="X", use_armature_deform_only=False, bake_anim=False,
        path_mode="AUTO", embed_textures=False, armature_nodetype="NULL")
    with open(os.path.splitext(out)[0] + ".json", "w") as f:
        json.dump({"objects": sorted(kept), "dropped": sorted(gone), "keys_removed": removed}, f, indent=1)


if __name__ == "__main__":
    main()
