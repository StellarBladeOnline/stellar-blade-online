#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Add the SBO default bra and brief to the covered body (cover.py output).

Run: blender -b --factory-startup -P tools/closet/underwear.py -- <covered body.fbx> <out.fbx>
OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx> with the slots MI_Basebody_V02_F2, MI_CH_P_EVE_43, MI_FitBase_Detail, MI_SBO_Cover, MI_SBO_Bra,
MI_SBO_Panty, the bra textures T_SBO_Bra_A.png, T_SBO_Bra_N.png and T_SBO_Bra_ORM.png (bra_tex.py, 2048) and the
brief textures T_SBO_Brief_A.png, T_SBO_Brief_N.png and T_SBO_Brief_ORM.png (brief_tex.py, 2048) beside it
and <out.fbx without extension>_underwear.json = {"bra_tris": N, "bra_min_clearance_mm": x, "brief_tris": N, ...}.

The bra (bra.py) and the brief (brief.py, in the MI_SBO_Panty slot) are panelled garments: their panels, bands,
piping, straps and hardware come in as new faces. Each vertex takes the weights of the nearest skin face to its
anchor (itself, or the point a hardware piece hangs on), interpolated over that face's vertices (a nearest face
interpolated data transfer), without the arm groups (ARM_GROUPS). For the brief the cover's faces count as skin:
its gusset moves with the cover under it. Strap vertices keep only their clavicle and
Spine2 (STRAP_GROUPS), blended from the skin's weights at each strap end (strap_blend), so the strap root moves
with the ring on the cup.
"""
import json
import os
import re
import sys

BASE, EVE43, DETAIL, COVER, BRA, PANTY = ("MI_Basebody_V02_F2", "MI_CH_P_EVE_43", "MI_FitBase_Detail",
                                          "MI_SBO_Cover", "MI_SBO_Bra", "MI_SBO_Panty")
# vertex groups (bones) of the baked armature
STRAP_GROUPS = {1: ("Bip001-L-Clavicle", "Bip001-Spine2"), -1: ("Bip001-R-Clavicle", "Bip001-Spine2")}
# arm bones the pieces never follow: the skin at the bra's side edge carries up to 0.83 upper arm weight
ARM_GROUPS = re.compile(r"UpperArm|Forearm|Hand|Shoulder")


def keep_weights(mix, drop):
    """mix without the groups in drop, scaled back to its own total. Empty if nothing is left."""
    kept = {g: x for g, x in mix.items() if g not in drop}
    total, left = sum(mix.values()), sum(kept.values())
    return {g: x * total / left for g, x in kept.items()} if left > 0 else {}


def strap_weights(mix, keep):
    """A strap's weights: only the groups keep (its clavicle and Spine2) of mix, scaled to sum 1. With none of
    them in mix the strap hangs half on each."""
    out = {g: x for g, x in mix.items() if g in keep}
    total = sum(out.values())
    if total < 1e-6:
        return {g: 1.0 / len(keep) for g in keep}
    return {g: x / total for g, x in out.items()}


def strap_blend(mix, keep, t):
    """Weights of a strap vertex: mix (the skin under it) blended to strap_weights(mix, keep) by t (0 to 1).
    The sum stays that of mix (1)."""
    strap = strap_weights(mix, keep)
    total = sum(mix.values())
    return {g: (1 - t) * mix.get(g, 0.0) + t * strap.get(g, 0.0) * total for g in set(mix) | set(strap)}


def main():
    import bmesh
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import bra
    import bra_tex
    import brief
    import brief_tex
    from bake import export_sbfbx

    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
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
    assert names == [BASE, EVE43, DETAIL, COVER], names
    skin = {names.index(BASE), names.index(DETAIL)}
    for n in (BRA, PANTY):
        me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    slot = {n: len(names) + i for i, n in enumerate((BRA, PANTY))}
    mw = body.matrix_world
    scale = mw.to_scale()[0]  # mesh units to metres
    inv = mw.inverted()
    gid = {g.name: g.index for g in body.vertex_groups}
    for g in STRAP_GROUPS[1] + STRAP_GROUPS[-1]:
        assert g in gid, g
    garment, bra_stats, *_ = bra.build(body)
    texel = bra.uv_layout(garment)
    pants, brief_stats, *_ = brief.build(body)
    texel_b = brief.uv_layout(pants)

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.index_update()
    bm.normal_update()
    dl = bm.verts.layers.deform.active
    uvl = bm.loops.layers.uv.active
    faces = [f for f in bm.faces if f.material_index in skin]
    skin_tree = BVHTree.FromPolygons([v.co for v in bm.verts], [[v.index for v in f.verts] for f in faces])
    # the brief also takes weights from the cover under its gusset: the two move as one and never cross
    covered = faces + [f for f in bm.faces if f.material_index == names.index(COVER)]
    cover_tree = BVHTree.FromPolygons([v.co for v in bm.verts], [[v.index for v in f.verts] for f in covered])
    drop = {g.index for g in body.vertex_groups if ARM_GROUPS.search(g.name)}
    counts = {}

    # the bra and the brief: their faces in mesh space, UVs from their uv_layout, weights from the skin under each
    # anchor
    pieces = (("bra", BRA, garment, bra_tex, texel, skin_tree, faces),
              ("brief", PANTY, pants, brief_tex, texel_b, cover_tree, covered))
    for name, slot_name, g, tex, tx, src_tree, src in pieces:
        gverts = [bm.verts.new(inv @ Vector(p)) for p in g.v]
        for fc, uv in zip(g.f, g.uv):
            f = bm.faces.new([gverts[i] for i in fc])
            f.material_index, f.smooth = slot[slot_name], True
            for lp, c in zip(f.loops, uv):
                lp[uvl].uv = c
        clear = []
        for v, a, side, t in zip(gverts, g.anchor, g.strap, g.strap_t):
            loc, _, i, _ = src_tree.find_nearest(inv @ Vector(a))
            f = src[i]
            mix = {}
            for u, k in zip(f.verts, poly_3d_calc([u.co for u in f.verts], loc)):
                for gr, x in u[dl].items():
                    mix[gr] = mix.get(gr, 0.0) + k * x
            mix = keep_weights(mix, drop)
            if side:
                mix = strap_blend(mix, [gid[gr] for gr in STRAP_GROUPS[side]], t)
            v[dl].clear()
            for gr, x in mix.items():
                if x > 1e-4:
                    v[dl][gr] = x
            assert v[dl] and abs(sum(v[dl].values()) - 1.0) < 0.01, (name + " vertex weights", dict(v[dl]))
            assert not any(gr in drop for gr in v[dl].keys()), (name + " vertex on an arm group", dict(v[dl]))
            loc, _, i, _ = skin_tree.find_nearest(v.co)
            clear.append((v.co - loc).dot(faces[i].normal) * scale)
        counts[name + "_tris"] = g.tris()
        counts[name + "_min_clearance_mm"] = round(min(clear) * 1000, 3)
        counts[name + "_px_per_cm"] = round(tx * tex.SIZE / 100, 1)
        assert min(clear) > 0, (name + " inside the skin", min(clear))
    counts.update(bra_stats)
    counts.update({"brief_" + k: x for k, x in brief_stats.items()})

    bm.to_mesh(me)
    bm.free()
    names = [m.name for m in me.materials]
    assert names == [BASE, EVE43, DETAIL, COVER, BRA, PANTY], names
    # the FBX carries custom normals: the new faces copied the skin's. They get the normals of their own shape.
    nrm = [tuple(n.vector) for n in me.corner_normals]
    with bpy.context.temp_override(object=body, active_object=body):
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    auto = [tuple(n.vector) for n in me.corner_normals]
    for p in me.polygons:
        if p.material_index in slot.values():
            for li in p.loop_indices:
                nrm[li] = auto[li]
    me.normals_split_custom_set(nrm)

    bra_tex.write(garment, texel, body, os.path.dirname(os.path.abspath(out)))
    brief_tex.write(pants, texel_b, body, os.path.dirname(os.path.abspath(out)))
    tmp = os.path.join(os.path.dirname(os.path.abspath(out)), "~" + os.path.basename(out))
    export_sbfbx(bpy, [body], arm, tmp)
    os.replace(tmp, out)  # another build may read the body: it never sees half a file
    with open(os.path.splitext(out)[0] + "_underwear.json", "w") as f:
        json.dump(counts, f, indent=1)
    print("UNDERWEAR", counts)


if __name__ == "__main__":
    main()
