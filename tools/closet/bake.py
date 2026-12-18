#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Bake Eve's fixed body shape into a source FBX and drop the parts that never ship.

Run: blender -b --factory-startup -P tools/closet/bake.py -- <in.fbx> <out.fbx>
Writes <out.fbx> and <out.fbx without extension>.json = {"objects": [kept], "dropped": [...], "keys_removed": N}.
Every FB_* key is set to 0 except FB_AbsSmooth = 1. The mix becomes the mesh. No shape key ships.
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
    export_sbfbx(bpy, [bpy.data.objects[n] for n in kept], arm, out)
    with open(os.path.splitext(out)[0] + ".json", "w") as f:
        json.dump({"objects": sorted(kept), "dropped": sorted(gone), "keys_removed": removed}, f, indent=1)


if __name__ == "__main__":
    main()
