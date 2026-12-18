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
the crotch island is the centre island below the navel that holds the vulva box. Only the vulva box (VULVA_*) is
flattened: the anus, the butt crack strip and the inner thigh flaps keep their shape under the cover.
Navel and hip islands stay as they are.
Flatten: split seams in the selection are welded and the small crotch openings filled. Each nipple patch is
solved as a thin plate (the Laplacian of the Laplacian is zero, its outer loop and the ring outside it pinned):
it meets the breast tangentially, with no crease at its rim. The nipple tube is then cut out, refilled and solved
again. The vulva is solved as a membrane (every vertex at the mean of its neighbours, its outer loop pinned).
Inner vertices the solve packs closer than 0.5 mm are merged and the solve runs again, until none are left.
The cover copies every nipple and areola face, the faces within PASTY_RADIUS_M of a nipple centre and the whole
crotch island.
"""
import json
import os
import sys

WELD_M = 0.00001  # split seam vertices closer than this are one vertex
CENTRE_M = 0.005  # |lateral| below 0.5 cm is the body's centre line
PASTY_RADIUS_M = 0.022
PUSH_M = 0.0004
JAM_M = 0.0005  # flattened vertices closer than this become one
# vulva box in world metres (+X front, Y lateral, Z up), read from renders of the baked body: the painted slit ends
# at x -0.035. Behind x -0.04 lie the anus and the butt crack strip. The inner thigh flaps hang below z 0.915.
VULVA_BACK_M, VULVA_HALF_M, VULVA_LOW_M = -0.04, 0.02, 0.915
TUBE_M = 0.002  # a nipple vertex further than this off the smoothed breast is part of the nipple tube
CREASE_DEG = 15.0  # max dihedral at the flatten rim (the source has about 9 deg there)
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


def flatten(bm, sel, scale, order):
    """Fair every inner vertex of sel. Its outer loop (and for order 2 the ring outside it) is pinned.

    30 steps of smooth_target were tried first: they left the nipple tip and the vulva slit, because one
    step moves detail by one edge ring only. The membrane solve (order 1) flattened the nipples but left a flat
    disc with a 34 deg crease at its rim. The thin plate solve (order 2) meets the breast tangentially.
    The vulva keeps the membrane: its rim lies in the thigh folds, where a thin plate overshoots into a spike.
    Returns (verts moved, max offset from smooth_target in m).
    """
    inner = [v for v in {v for f in sel for v in f.verts} if all(g in sel for g in v.link_faces)]
    near = set(inner) | {e.other_vert(v) for v in inner for e in v.link_edges}
    adj = {v: [e.other_vert(v) for e in v.link_edges] for v in near}
    pos = {w: tuple(w.co) for v in near for w in adj[v]}
    for v, p in fair(adj, pos, inner, order).items():
        v.co = p
    offset = max((v.co - v.co.__class__(smooth_target(v.co, [e.other_vert(v).co for e in v.link_edges]))).length
                 for v in inner)
    return len(inner), offset * scale


def rim_crease(sel):
    """Max dihedral in degrees over the edges with a vertex on the outer loop of sel."""
    import math

    loop = {v for f in sel for v in f.verts if not all(g in sel for g in v.link_faces)}
    return max((math.degrees(e.link_faces[0].normal.angle(e.link_faces[1].normal))
                for v in loop for e in v.link_edges if len(e.link_faces) == 2), default=0.0)


def main():
    import bmesh
    import bpy
    from mathutils.bvhtree import BVHTree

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
    only = bm.faces.layers.int.new("sbo_cover_only")  # 1: covered, not flattened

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
    for f in crotch:  # nothing nude may stay bare: the anus, the crack strip and the flaps are covered unflattened
        f[only] = not in_box(f)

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

    def solve():
        """Fair the nipples (thin plate) and the vulva (membrane). Returns (sel, verts moved, max offset in m)."""
        sel = {f for f in bm.faces if f[mark]}
        runs = [flatten(bm, {f for f in sel if (f[mark] == 3) == crotch}, scale, order)
                for crotch, order in ((False, 2), (True, 1))]
        return sel, sum(r[0] for r in runs), max(r[1] for r in runs)

    sel = {f for f in bm.faces if f[mark]}
    bm.normal_update()
    crease_src = [rim_crease({f for f in sel if (f[mark] == 3) == crotch}) for crotch in (False, True)]
    src_co = {v: v.co.copy() for f in sel if f[mark] == 1 for v in f.verts}
    sel, moved, offset = solve()
    # the nipple is a tube: the solve packs its rings into a knot that stays a nub. Cut every vertex that stood
    # more than TUBE_M off the smoothed breast. Fill each hole with one ring of quads around a fan and solve again.
    # The solve places every new vertex. A bare fan left a dimple, 3 or more rings a cone (renders).
    tree = BVHTree.FromBMesh(bm)
    tube = [v for v, co in src_co.items() if (tree.find_nearest(co)[0] - co).length * scale > TUBE_M]
    bmesh.ops.delete(bm, geom=tube, context="VERTS")
    fan = bmesh.ops.holes_fill(bm, edges=[e for f in bm.faces if f[mark] == 1 for e in f.edges if e.is_boundary],
                               sides=0)["faces"]
    assert len(fan) == 2, len(fan)
    new = set(bmesh.ops.inset_region(bm, faces=fan, thickness=0.01, use_even_offset=False)["faces"])
    new |= set(bmesh.ops.poke(bm, faces=fan)["faces"])
    for f in new:
        if f.is_valid:
            f[mark] = 1
            f.material_index = i_nip
    sel, moved, offset = solve()
    # the solve packs the inner slit walls into tight bands, where their faces fold:
    # merge the vertices closer than JAM_M and solve again, until no vertex is that close
    for _ in range(50):
        inner = [v for v in {v for f in sel for v in f.verts} if all(g in sel for g in v.link_faces)]
        count = len(bm.verts)
        bmesh.ops.remove_doubles(bm, verts=inner, dist=JAM_M / scale)
        if len(bm.verts) == count:
            break
        sel, moved, offset = solve()
    else:
        raise AssertionError("jammed vertices left after 50 solves")
    bm.normal_update()
    folds = [e for f in sel for e in f.edges if len(e.link_faces) == 2 and e.calc_face_angle() > 1.0]
    print("FOLDS (inner edges over 57 deg)", len(set(folds)), "TUBE verts cut", len(tube))
    crease = [rim_crease({f for f in sel if (f[mark] == 3) == crotch}) for crotch in (False, True)]
    print("CREASE deg (nipples, vulva): source", [round(c, 1) for c in crease_src],
          "flattened", [round(c, 1) for c in crease])
    # only the nipple rim is gated. The vulva rim crosses the slit groove (about 80 deg before and after).
    # Along the groin it rises from 5-23 deg to about 60 deg, under the cover edge.
    assert crease[0] < CREASE_DEG, crease
    nip_faces = [f for f in bm.faces if f[mark] == 1]
    for f in nip_faces:
        f.material_index = i_base

    me.materials.append(bpy.data.materials.get(COVER) or bpy.data.materials.new(COVER))
    i_cover = len(me.materials) - 1
    bm.normal_update()
    centres = [centre([f for f in nip_faces if side_of(centre([f]).y) == s]) for s in "LR"]
    cover_src = {f for f in bm.faces if f[mark] or f[only]
                 or any((mw @ f.calc_center_median() - c).length < PASTY_RADIUS_M for c in centres)}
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
    me.attributes.remove(me.attributes["sbo_cover_only"])

    export_sbfbx(bpy, [body], arm, out)
    report = {"flattened_verts": moved, "max_detail_offset_mm": round(offset * 1000, 4), "cover_faces": len(new_faces)}
    with open(os.path.splitext(out)[0] + ".json", "w") as f:
        json.dump(report, f, indent=1)
    print("COVER", report)


if __name__ == "__main__":
    main()
