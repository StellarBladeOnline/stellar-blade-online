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
and <out.fbx without extension>_underwear.json = {"bra_tris": N, "bra_min_clearance_mm": x, "brief_tris": N, ...,
"bra_ring_tab_v": the rest points (world metres) of the bra's rings and tabs, for strap_sweep}.

The bra (bra.py) and the brief (brief.py, in the MI_SBO_Panty slot) are panelled garments: their panels, bands,
piping, straps and hardware come in as new faces. Each vertex takes the weights of the nearest skin face to its
anchor (itself, or the point a hardware piece hangs on), interpolated over that face's vertices (a nearest face
interpolated data transfer), without the arm groups (ARM_GROUPS). For the brief the cover's faces count as skin:
its gusset moves with the cover under it. Strap vertices keep only the trapezius area's groups of the skin under
them (STRAP_AREA: clavicle, spine, neck and the shoulder-top helper, never an upper arm group), blended
from the skin's weights at each strap end (strap_blend), so the strap root moves with the ring on the cup.
Then the brief's weights settle (settle_brief) in the review poses (POSES: arms raised, deep squat, two wide stances):
a gusset vertex under SETTLE_Z_M that comes within SETTLE_CLEAR_M of the posed skin or cover takes a share of the
weights of the skin it meets (clear_mix), spread over its neighbours (spread). The rest shape does not change. Above
SETTLE_Z_M the skin it meets in the squat is the thigh folding onto the belly (a fold of the body itself): no weights
fix that, so it is only counted. The sheet under a leg binding (brief.build's g.follow) keeps the weights of the
binding point over it (tie_weights): posed, it stays under the binding. A sheet vertex that needs to settle passes
its need to the binding over it (tie_needs). The brief's sheet over the buttock cleft (brief.build's g.span) takes
weights harmonic over its faces from the sheet round it (span_weights): it moves as one piece when the legs spread.
"""
import json
import math
import os
import re
import sys

import numpy as np

BASE, EVE43, DETAIL, COVER, BRA, PANTY = ("MI_Basebody_V02_F2", "MI_CH_P_EVE_43", "MI_FitBase_Detail",
                                          "MI_SBO_Cover", "MI_SBO_Bra", "MI_SBO_Panty")
# vertex groups (bones) of the baked armature: a strap with none of STRAP_AREA under it hangs on these
STRAP_GROUPS = {1: ("Bip001-L-Clavicle", "Bip001-Spine2"), -1: ("Bip001-R-Clavicle", "Bip001-Spine2")}
# the groups a strap keeps of the skin under it: the trapezius area over the middle of the shoulder (clavicle, spine,
# neck, Ab-*-Side) and the shoulder-top helper Dm-*-Deltoid-Point (in the rig under Dm-*-Deltoid-A under the upper
# arm). Without the helper the strap sits 0.2 mm off the skin with the arm across the chest low (strap_sweep
# across_z-0.25); the skin there follows the helper. The UpperArm groups (twist bones too) stay out.
STRAP_AREA = re.compile(r"Clavicle|Spine|Bip001-Neck|Deltoid-Point|Side")
# arm bones the pieces never follow: the skin at the bra's side edge carries up to 0.83 upper arm weight
ARM_GROUPS = re.compile(r"UpperArm|Forearm|Hand|Shoulder")
# review poses: per side (y mirrored) a bone aimed so that its child lies in a world direction; the squat also bends
# Spine1 forward (degrees about +Y)
POSES = (("arms", (("UpperArm", "Forearm", (0.05, 0.35, 1.0)),), 0.0),
         ("squat", (("Thigh", "Calf", (1.0, 0.35, 0.12)), ("Calf", "Foot", (-0.55, 0.1, -1.0))), 25.0),
         ("wide", (("Thigh", "Calf", (0.0, 0.55, -1.0)),), 0.0),
         ("wide45", (("Thigh", "Calf", (0.0, 0.45, -1.0)),), 0.0))
SETTLE_Z_M = 0.97  # brief vertices under this world z (the gusset and the groin corners) settle their weights
GUSSET_Z_M = 0.95  # under this, no brief face may cross the posed skin or cover
# SETTLE_CLEAR_M: 0.6 mm, so a binding face's middle (5 mm along the run) stays out where the posed thigh bulges
SETTLE_CLEAR_M, SETTLE_ROUNDS, SETTLE_RINGS, MAX_INFLUENCES = 0.0006, 4, 3, 8


def keep_weights(mix, drop):
    """mix without the groups in drop, scaled back to its own total. Empty if nothing is left."""
    kept = {g: x for g, x in mix.items() if g not in drop}
    total, left = sum(mix.values()), sum(kept.values())
    return {g: x * total / left for g, x in kept.items()} if left > 0 else {}


def min_clearance(points, nearest):
    """The least signed distance of points off a surface: nearest(p) gives the surface's closest point to p and the
    normal of its face there."""
    out = []
    for p in points:
        loc, n = nearest(p)
        out.append(float(np.dot(np.subtract(p, loc), n)))
    return min(out)


def signed_distance(tree, p, tie=1e-6):
    """(signed distance of p off the surface of tree, nearest point, face index). Where the nearest point is an edge
    or a vertex shared by faces facing different ways (a fold of a posed mesh) the sign follows the sum of their
    normals, not whichever face the tree returns first."""
    from mathutils import Vector

    p = Vector(p)
    loc, nrm, fi, d = tree.find_nearest(p)
    n = Vector((0.0, 0.0, 0.0))
    for q, nq, _, _ in tree.find_nearest_range(p, d + tie):
        if (q - loc).length < tie:
            n += nq
    return (p - loc).dot(n.normalized() if n.length > 1e-9 else nrm), loc, fi


def strap_area(names, side):
    """Indices of the groups (names) a strap on Eve's side (1 left, -1 right) keeps: STRAP_AREA, its own side or
    the middle."""
    other = "-R-" if side == 1 else "-L-"
    return [i for i, n in enumerate(names) if STRAP_AREA.search(n) and not ARM_GROUPS.search(n) and other not in n]


def strap_weights(mix, keep, base=None):
    """A strap's weights: only the groups keep of mix, scaled to sum 1. With none of them in mix the strap hangs
    evenly on base (its clavicle and Spine2; default keep)."""
    out = {g: x for g, x in mix.items() if g in keep}
    total = sum(out.values())
    if total < 1e-6:
        base = keep if base is None else base
        return {g: 1.0 / len(base) for g in base}
    return {g: x / total for g, x in out.items()}


def strap_blend(mix, keep, t, base=None):
    """Weights of a strap vertex: mix (the skin under it) blended to strap_weights(mix, keep, base) by t (0 to 1).
    The sum stays that of mix (1)."""
    strap = strap_weights(mix, keep, base)
    total = sum(mix.values())
    return {g: (1 - t) * mix.get(g, 0.0) + t * strap.get(g, 0.0) * total for g in set(mix) | set(strap)}


def clear_mix(w, ws, ys, sdist, clear, steps=10):
    """The share t (0 to 1, in steps) of the weights ws mixed into w ((1 - t) w + t ws) that keeps a vertex clear in
    every pose: ys[q] holds the vertex as each group's bone moves it in pose q (groups x 3), sdist(q, p) is the
    signed distance of p to the posed skin. The smallest t with clear in all poses, else the t whose worst pose is the
    least deep."""
    best_t, best = 0.0, None
    for t in np.linspace(0.0, 1.0, steps + 1):
        m = (1.0 - t) * w + t * ws
        worst = min(sdist(q, m @ y / m.sum()) for q, y in enumerate(ys))
        if worst >= clear:
            return float(t)
        if best is None or worst > best + 1e-6:
            best_t, best = float(t), worst
    return best_t


def spread(d, fixed, i, j, rings, keep=0.6):
    """A weight change d (vertices x groups) set on the fixed vertices, carried rings edges out over the edges (i, j):
    each pass a free vertex takes keep times the mean of its neighbours' change."""
    deg = np.maximum(np.bincount(i, minlength=len(d)), 1)[:, None]
    for _ in range(rings):
        acc = np.zeros_like(d)
        np.add.at(acc, i, d[j])
        d = np.where(fixed[:, None], d, keep * acc / deg)
    return d


# the gusset across the cleft (brief.build's g.bridge): the largest weight step (L1, weight_jump) between two of its
# joined vertices. Task 3i: 0.906 with each vertex on the skin nearest its own place (one buttock or the other, a
# vertex apart: the sheet tears in the wide stance), 0.396 with brief.bridge_mirror (the steps left lie near the leg
# edges, where the sheet keeps its own weights to move with the bindings)
BRIDGE_JUMP = 0.45
# the same step within the sheet over the cleft (brief.build's g.span) once span_weights fairs it: 0.231 (task 3i; the
# largest steps lie where it meets the sheet kept round it)
SPAN_JUMP = 0.3


def span_weights(w, free, i, j):
    """Weights (vertices x groups) with the free vertices' rows harmonic over the edges (i, j, both ways): each the
    mean of its neighbours' rows, the other rows fixed (one linear solve). Over a sheet that spans the cleft (brief
    g.span) the weights then run smoothly from the sheet's own round it, the two hips meeting with no step in the
    middle. Capped to MAX_INFLUENCES."""
    w = np.array(w, float)
    f = np.nonzero(free)[0]
    at = np.full(len(w), -1)
    at[f] = np.arange(len(f))
    e = free[i]
    a, b = at[i[e]], j[e]
    A = np.zeros((len(f), len(f)))
    np.add.at(A, (a, a), 1.0)
    inner = free[b]
    np.add.at(A, (a[inner], at[b[inner]]), -1.0)
    B = np.zeros((len(f), w.shape[1]))
    np.add.at(B, a[~inner], w[b[~inner]])
    w[f] = np.linalg.solve(A, B)
    return cap_weights(w, MAX_INFLUENCES)


def weight_jump(rows, edges):
    """The largest L1 difference between the weight rows (dicts group -> weight) of two vertices an edge joins."""
    return max((sum(abs(rows[a].get(k, 0.0) - rows[b].get(k, 0.0)) for k in set(rows[a]) | set(rows[b]))
                for a, b in edges), default=0.0)


def tie_weights(w, follow):
    """w (vertices x groups) with each follower's row the blend of its anchors' rows. follow: (k, anchors, bary)
    per follower: the brief's sheet under a leg binding moves with the binding face over it."""
    w = w.copy()
    for k, bs, bw in follow:
        w[k] = np.asarray(bw, float) @ w[list(bs)]
    return w


def tie_needs(d, fixed, follow):
    """A follower's weight change (d, fixed: settle_brief's round) moved onto its anchors: each anchor takes the
    bary-weighted mean of its followers' changes, with its own change (weight 1) in that mean when it is fixed too.
    The followers take theirs back through tie_weights."""
    acc, tot = np.zeros_like(d), np.zeros(len(d))
    for k, bs, bw in follow:
        if fixed[k]:
            for b, x in zip(bs, bw):
                acc[b] += x * d[k]
                tot[b] += x
    hit = tot > 0
    d = d.copy()
    own = fixed[hit].astype(float)
    d[hit] = (own[:, None] * d[hit] + acc[hit]) / (own + tot[hit])[:, None]
    fixed = fixed | hit
    return d, fixed


def cap_weights(w, n, floor=1e-4):
    """Weights (vertices x groups) with at most n groups per vertex and none under floor, each row summing to 1."""
    w = np.clip(w, 0.0, None)
    np.put_along_axis(w, np.argsort(-w, 1)[:, n:], 0.0, 1)
    w[w < floor] = 0.0
    return w / w.sum(1, keepdims=True)


def settle_brief(body, arm, panty, piece_slots, drop, follow=(), bridge=(), bridge_clear=0.0):
    """Settle the brief's weights in the review poses (module docstring). panty: the brief's material slot,
    piece_slots: the bra's and the brief's (not skin), drop: the arm group indices. follow: (body vertex, its
    anchors' body vertices, bary) per sheet vertex under a leg binding (brief.build's g.follow): it keeps the
    weights of the binding point over it (tie_weights) and its needs go to the binding (tie_needs). bridge: the body
    vertices of the gusset that spans the cleft (brief.build's g.bridge): in every pose they keep bridge_clear or more
    off the posed skin and cover. Returns stats for the JSON."""
    import bpy
    from mathutils import Matrix, Quaternion, Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc

    me, pb, aw = body.data, arm.pose.bones, arm.matrix_world
    groups = [g.name for g in body.vertex_groups]
    kept = {b.name: b.matrix_basis.copy() for b in pb}

    def rot_world(n, q):
        bpy.context.view_layer.update()
        mw = aw @ pb[n].matrix
        h = mw.translation.copy()
        pb[n].matrix = aw.inverted() @ (Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ mw)

    def evaluated():
        bpy.context.view_layer.update()
        ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        m = ev.to_mesh()
        co = np.array([tuple(ev.matrix_world @ v.co) for v in m.vertices])
        ev.to_mesh_clear()
        return co

    for b in pb:
        b.matrix_basis = Matrix()
    rest = evaluated()
    vids = np.array(sorted({i for p in me.polygons if p.material_index == panty for i in p.vertices}))
    at = {v: k for k, v in enumerate(vids)}
    bfaces = [[at[i] for i in p.vertices] for p in me.polygons if p.material_index == panty]
    sfaces = [list(p.vertices) for p in me.polygons if p.material_index not in piece_slots]
    ii = np.array([f[k] for f in bfaces for k in range(len(f))] + [f[k - 1] for f in bfaces for k in range(len(f))])
    jj = np.array([f[k - 1] for f in bfaces for k in range(len(f))] + [f[k] for f in bfaces for k in range(len(f))])
    w_all = np.zeros((len(me.vertices), len(groups)))
    for v in me.vertices:
        for g in v.groups:
            w_all[v.index, g.group] = g.weight
    x = np.c_[rest[vids], np.ones(len(vids))]
    ys, trees, posed_co = [], [], []
    for _, aims, bend in POSES:
        for b in pb:
            b.matrix_basis = Matrix()
        for side, y in (("L", 1.0), ("R", -1.0)):
            for bone, child, (dx, dy, dz) in aims:
                n, c = "Bip001-%s-%s" % (side, bone), "Bip001-%s-%s" % (side, child)
                bpy.context.view_layer.update()
                cur = ((aw @ pb[c].head) - (aw @ pb[n].head)).normalized()
                rot_world(n, cur.rotation_difference(Vector((dx, dy * y, dz)).normalized()))
        if bend:
            rot_world("Bip001-Spine1", Quaternion((0.0, 1.0, 0.0), math.radians(bend)))
        bpy.context.view_layer.update()
        mats = np.array([np.array(aw @ pb[g].matrix @ arm.data.bones[g].matrix_local.inverted() @ aw.inverted())
                         if g in pb else np.eye(4) for g in groups])
        ys.append(np.einsum("gab,nb->nga", mats, x)[:, :, :3])
        co = evaluated()
        posed_co.append(co)
        trees.append(BVHTree.FromPolygons([Vector(c) for c in co], sfaces))
    for b in pb:
        b.matrix_basis = kept[b.name]
    bpy.context.view_layer.update()

    def sdist(q, p):
        return signed_distance(trees[q], p)[0]

    def posed(w, q):
        return np.einsum("ng,nga->na", w, ys[q]) / w.sum(1, keepdims=True)

    fol = [(at[a], [at[b] for b in bs], bw) for a, bs, bw in follow]
    w0 = w_all[vids]
    w = cap_weights(tie_weights(w0, fol), MAX_INFLUENCES) if fol else w0.copy()
    zone = x[:, 2] < SETTLE_Z_M
    for _ in range(SETTLE_ROUNDS):
        d, fixed = np.zeros_like(w), np.zeros(len(vids), bool)
        for q in range(len(POSES)):
            pts = posed(w, q)
            for k in np.nonzero(zone & ~fixed)[0]:
                sd, loc, fi = signed_distance(trees[q], pts[k])
                if sd >= SETTLE_CLEAR_M:
                    continue
                f = sfaces[fi]
                bary = poly_3d_calc([Vector(posed_co[q][i]) for i in f], loc)
                ws = sum(b * w_all[i] for b, i in zip(bary, f))
                ws[list(drop)] = 0.0
                ws = ws / ws.sum()
                t = clear_mix(w[k], ws, [y[k] for y in ys], sdist, SETTLE_CLEAR_M)
                if t > 0:
                    d[k], fixed[k] = t * (ws - w[k]), True
        if not fixed.any():
            break
        d, fixed = tie_needs(d, fixed, fol)
        w = w + spread(d, fixed, ii, jj, SETTLE_RINGS)
        w = cap_weights(tie_weights(w, fol) if fol else w, MAX_INFLUENCES)
    for k, v in enumerate(vids):
        if np.abs(w[k] - w0[k]).sum() < 1e-6:
            continue
        for g in list(me.vertices[v].groups):
            body.vertex_groups[g.group].remove([int(v)])
        for g in np.nonzero(w[k])[0]:
            body.vertex_groups[int(g)].add([int(v)], float(w[k, g]), "REPLACE")
    stats = {"brief_settled_verts": int((np.abs(w - w0).sum(1) > 1e-6).sum()), "brief_tied_verts": len(fol)}
    fz = np.array([x[f, 2].mean() for f in bfaces])
    for q, (name, _, _) in enumerate(POSES):
        pts = posed(w, q)
        under = np.array([sdist(q, p) < 0 for p in pts])
        crossing = {a for a, _ in BVHTree.FromPolygons([Vector(p) for p in pts], bfaces).overlap(trees[q])}
        gusset = sum(len(bfaces[a]) - 2 for a in crossing if fz[a] < GUSSET_Z_M)
        stats["brief_%s_under" % name] = int(under.sum())
        stats["brief_%s_crossing_tris" % name] = sum(len(bfaces[a]) - 2 for a in crossing)
        stats["brief_%s_gusset_crossing_tris" % name] = gusset
        stats["brief_%s_gusset_under" % name] = int((under & (x[:, 2] < GUSSET_Z_M)).sum())
        stats["brief_%s_shift_max_mm" % name] = round(float(np.linalg.norm(pts - posed(w0, q), axis=1).max()) * 1000, 2)
        assert gusset == 0 and not (under & (x[:, 2] < GUSSET_Z_M)).any(), ("brief gusset in the " + name, stats)
        if len(bridge):
            low = min(sdist(q, pts[at[b]]) for b in bridge)
            stats["brief_%s_bridge_min_mm" % name] = round(low * 1000, 3)
            assert low >= bridge_clear, ("the gusset bridge comes near the body in the " + name, stats)
    return stats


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
    area = {side: strap_area([g.name for g in body.vertex_groups], side) for side in (1, -1)}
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
        if name == "brief":  # the sheet under the leg bindings follows them (settle_brief)
            bm.verts.index_update()
            follow = [(gverts[k].index, [gverts[b].index for b in bs], bw) for k, bs, bw in g.follow]
            bridge = [gverts[k].index for k in g.bridge]
        for n, (v, a, side, t) in enumerate(zip(gverts, g.anchor, g.strap, g.strap_t)):
            mix = {}
            for p, share in g.blend.get(n, ((a, 1.0),)):
                loc, _, i, _ = src_tree.find_nearest(inv @ Vector(p))
                f = src[i]
                for u, k in zip(f.verts, poly_3d_calc([u.co for u in f.verts], loc)):
                    for gr, x in u[dl].items():
                        mix[gr] = mix.get(gr, 0.0) + share * k * x
            mix = keep_weights(mix, drop)
            if side:
                mix = strap_blend(mix, area[side], t, [gid[gr] for gr in STRAP_GROUPS[side]])
            v[dl].clear()
            for gr, x in mix.items():
                if x > 1e-4:
                    v[dl][gr] = x
            assert v[dl] and abs(sum(v[dl].values()) - 1.0) < 0.01, (name + " vertex weights", dict(v[dl]))
            assert not any(gr in drop for gr in v[dl].keys()), (name + " vertex on an arm group", dict(v[dl]))
        if name == "brief" and g.span:  # the sheet over the cleft: weights faired from the sheet round it
            groups = sorted({gr for v in gverts for gr in v[dl].keys()})
            col = {gr: c for c, gr in enumerate(groups)}
            w = np.zeros((len(gverts), len(groups)))
            for k, v in enumerate(gverts):
                for gr, x in v[dl].items():
                    w[k, col[gr]] = x
            pairs = {(min(a, b), max(a, b)) for fc in g.f for a, b in zip(fc, fc[1:] + fc[:1])}
            ei = np.array([a for a, b in pairs] + [b for a, b in pairs])
            ej = np.array([b for a, b in pairs] + [a for a, b in pairs])
            free = np.zeros(len(gverts), bool)
            free[g.span] = True
            w = span_weights(w, free, ei, ej)
            for k in g.span:
                gverts[k][dl].clear()
                for c in np.nonzero(w[k])[0]:
                    gverts[k][dl][groups[c]] = float(w[k, c])
            counts["brief_span_verts"] = len(g.span)
            on = set(g.span)
            jump = weight_jump({k: dict(gverts[k][dl]) for k in on},
                               {(a, b) for a, b in pairs if a in on and b in on})
            counts["brief_span_weight_jump"] = round(jump, 3)
            assert jump <= SPAN_JUMP, ("the sheet over the cleft steps between its vertices' weights", jump)
        if name == "brief":  # the gusset across the cleft moves as one piece: no weight step between its vertices
            on = set(g.bridge)
            edges = {(min(a, b), max(a, b)) for fc in g.f for a, b in zip(fc, fc[1:] + fc[:1]) if a in on and b in on}
            jump = weight_jump({k: dict(gverts[k][dl]) for k in on}, edges)
            counts["brief_bridge_weight_jump"] = round(jump, 3)
            assert jump <= BRIDGE_JUMP, ("the gusset across the cleft steps between the hips' weights", jump)

        def nearest(p, tree=src_tree, src=src):  # the brief's surface under it is the skin and the cover
            loc, _, i, _ = tree.find_nearest(p)
            return loc, src[i].normal

        clear = min_clearance([v.co for v in gverts], nearest) * scale
        counts[name + "_tris"] = g.tris()
        counts[name + "_min_clearance_mm"] = round(clear * 1000, 3)
        counts[name + "_px_per_cm"] = round(tx * tex.SIZE / 100, 1)
        assert clear > 0, (name + " inside the skin or the cover", clear)
        if name == "brief":  # the brief's sheet keeps brief.CLEAR_M at rest (push_out); 1 micrometre of rounding
            assert clear >= brief.CLEAR_M - 1e-6, ("brief closer than CLEAR_M to the skin or the cover", clear)
    counts.update(bra_stats)
    counts["bra_ring_tab_v"] = [[round(float(c), 6) for c in garment.v[i]] for i in garment.ring_tab]  # strap_sweep
    counts.update({"brief_" + k: x for k, x in brief_stats.items()})

    bm.to_mesh(me)
    bm.free()
    names = [m.name for m in me.materials]
    assert names == [BASE, EVE43, DETAIL, COVER, BRA, PANTY], names
    counts.update(settle_brief(body, arm, slot[PANTY], set(slot.values()), drop, follow, bridge, brief.CLEAR_M))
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
    spot_gate(out)


def spot_gate(out, check=None):
    """The areola check (spot_check.check, or check) on the file that ships, into <out without extension>_spot.json:
    fails the build on its failures. It clears the scene: the build is done."""
    if check is None:
        import spot_check

        check = spot_check.check
    bad = check(out, os.path.splitext(out)[0] + "_spot.json")
    assert not bad, ("spot_check", bad)


if __name__ == "__main__":
    main()
