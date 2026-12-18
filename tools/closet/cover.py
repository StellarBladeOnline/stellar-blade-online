#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Flatten the nude detail of the baked body and add the minimal cover layer (pasties, crotch cover).

Run: blender -b --factory-startup -P tools/closet/cover.py -- <baked fitbase.fbx> <out.fbx>
OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx> with the slots MI_Basebody_V02_F2, MI_CH_P_EVE_43, MI_FitBase_Detail, MI_SBO_Cover
and <out.fbx without extension>.json = {"flattened_verts": N, "max_detail_offset_mm": x, "cover_faces": N}.

How the PFR body lays out MI_FitBase_Detail (looked at in renders): one areola ring around each
MI_FitBase_Nipples patch, the navel, one crotch island (vulva, anus, the start of the butt crack and two
inner thigh flaps) and a few small hip islands. The selection works on edge-connected Detail islands:
nipple islands touch MI_FitBase_Nipples faces, the navel is the highest centre island,
the vulva islands are the centre islands below the navel. Navel and hip islands stay as they are.
Flatten: split seams in the selection are welded and the small crotch openings filled. The selection's
outer loop is pinned. Every other vertex is solved to the mean of its neighbours (the converged Laplacian).
Inner vertices the solve packs closer than 0.5 mm are merged. Then the solve runs again.
"""
import json
import os
import sys

WELD_M = 0.00001  # split seam vertices closer than this are one vertex
CENTRE_M = 0.005  # |lateral| below 0.5 cm is the body's centre line
PASTY_RADIUS_M = 0.022
PUSH_M = 0.0004
JAM_M = 0.0005  # flattened vertices closer than this become one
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


def flatten(bm, sel, scale):
    """Solve every inner vertex of sel to smooth_target with the outer loop pinned.

    The exact solution is what repeated smooth_target steps converge to. 30 steps were tried first:
    they left the nipple tip and the vulva slit, because one step moves detail by one edge ring only.
    Returns (verts moved, max offset from smooth_target in m).
    """
    import numpy as np

    inner = [v for v in {v for f in sel for v in f.verts} if all(g in sel for g in v.link_faces)]
    idx = {v: i for i, v in enumerate(inner)}
    a = np.zeros((len(inner), len(inner)))
    b = np.zeros((len(inner), 3))
    for v, i in idx.items():
        a[i, i] = len(v.link_edges)
        for e in v.link_edges:
            w = e.other_vert(v)
            if w in idx:
                a[i, idx[w]] -= 1
            else:
                b[i] += w.co
    for v, p in zip(inner, np.linalg.solve(a, b)):
        v.co = p
    offset = max((v.co - v.co.__class__(smooth_target(v.co, [e.other_vert(v).co for e in v.link_edges]))).length
                 for v in inner)
    return len(inner), offset * scale


def main():
    import bmesh
    import bpy

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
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
    assert names == [BASE, "MI_CH_P_EVE_43", DETAIL, NIPPLES], names
    i_base, i_detail, i_nip = names.index(BASE), names.index(DETAIL), names.index(NIPPLES)
    mw = body.matrix_world
    scale = mw.to_scale()[0]  # mesh units to metres

    bm = bmesh.new()
    bm.from_mesh(me)
    # weld rebuilds faces: mark them in a layer (1 nipple, 2 areola, 3 vulva) and collect them again after it.
    # A new layer drops every face reference, so it comes before any is taken.
    mark = bm.faces.layers.int.new("sbo_cover")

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
    vulva = [f for isl in middle if isl is not navel
             and max((mw @ v.co).z for g in isl for v in g.verts) < navel_low for f in isl]
    assert vulva

    for code, faces in ((1, nip_faces), (2, [f for isl in nipple_isl for f in isl]), (3, vulva)):
        for f in faces:
            f[mark] = code
    # the crotch has split seams and small openings: weld and fill them so the patch is one disc that cannot fold
    bmesh.ops.remove_doubles(bm, verts=list({v for f in bm.faces if f[mark] for v in f.verts}), dist=WELD_M / scale)
    holes = bmesh.ops.holes_fill(bm, edges=[e for f in bm.faces if f[mark] for e in f.edges if e.is_boundary],
                                 sides=0)["faces"]
    for f in holes:  # every opening of this body is in the crotch island
        f.material_index = i_detail
        f[mark] = 3
    sel = {f for f in bm.faces if f[mark]}
    moved, offset = flatten(bm, sel, scale)
    # the solve packs the inner slit walls onto one line, where their faces fold: merge them and solve again
    inner = [v for v in {v for f in sel for v in f.verts} if all(g in sel for g in v.link_faces)]
    bmesh.ops.remove_doubles(bm, verts=inner, dist=JAM_M / scale)
    sel = {f for f in bm.faces if f[mark]}
    moved, offset = flatten(bm, sel, scale)
    nip_faces = [f for f in bm.faces if f[mark] == 1]
    vulva = [f for f in bm.faces if f[mark] == 3]
    for f in nip_faces:
        f.material_index = i_base

    me.materials.append(bpy.data.materials.get(COVER) or bpy.data.materials.new(COVER))
    i_cover = len(me.materials) - 1
    bm.normal_update()
    centres = [centre([f for f in nip_faces if side_of(centre([f]).y) == s]) for s in "LR"]
    cover_src = {f for f in bm.faces
                 if any((mw @ f.calc_center_median() - c).length < PASTY_RADIUS_M for c in centres)}
    cover_src |= set(vulva)
    verts = {v for f in cover_src for v in f.verts}
    edges = {e for f in cover_src for e in f.edges}
    dup = bmesh.ops.duplicate(bm, geom=list(verts) + list(edges) + list(cover_src))
    for old, new in dup["vert_map"].items():  # vert_map maps both ways: skip the new to old entries
        if old in verts:
            new.co = old.co + old.normal * (PUSH_M / scale)
    new_faces = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)]
    for f in new_faces:
        f.material_index = i_cover
    bm.to_mesh(me)
    bm.free()
    me.materials.pop(index=i_nip)
    names = [m.name for m in me.materials]
    assert names == [BASE, "MI_CH_P_EVE_43", DETAIL, COVER], names
    i_cover = names.index(COVER)
    assert sum(p.material_index == i_cover for p in me.polygons) == len(new_faces)
    # the FBX carries custom normals: moved and copied faces would keep the old slit and nipple shading.
    # They get the normals of their new shape. Every other corner keeps its own.
    # (A zero vector in normals_split_custom_set does not reset a corner in Blender 5.2.)
    nrm = [tuple(n.vector) for n in me.corner_normals]
    with bpy.context.temp_override(object=body, active_object=body):
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    auto = [tuple(n.vector) for n in me.corner_normals]
    marks = me.attributes["sbo_cover"].data
    for p in me.polygons:
        if marks[p.index].value or p.material_index == i_cover:
            for li in p.loop_indices:
                nrm[li] = auto[li]
    me.normals_split_custom_set(nrm)
    me.attributes.remove(me.attributes["sbo_cover"])

    export_sbfbx(bpy, [body], arm, out)
    report = {"flattened_verts": moved, "max_detail_offset_mm": round(offset * 1000, 4), "cover_faces": len(new_faces)}
    with open(os.path.splitext(out)[0] + ".json", "w") as f:
        json.dump(report, f, indent=1)
    print("COVER", report)


if __name__ == "__main__":
    main()
