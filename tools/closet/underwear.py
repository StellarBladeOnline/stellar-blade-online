#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Add the SBO default bra and panty to the covered body (cover.py output).

Run: blender -b --factory-startup -P tools/closet/underwear.py -- <covered body.fbx> <out.fbx>
OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx> with the slots MI_Basebody_V02_F2, MI_CH_P_EVE_43, MI_FitBase_Detail, MI_SBO_Cover, MI_SBO_Bra,
MI_SBO_Panty, the textures T_SBO_Underwear_A.png and T_SBO_Underwear_N.png (2048) beside it
and <out.fbx without extension>_underwear.json = {"bra_faces": N, "bra_min_clearance_mm": x, "panty_faces": N, ...}.

Each piece is a copy of the body faces that weigh mostly on its bones (BRA_GROUPS, PANTY_GROUPS, names of the
baked armature) in its height band. The copy is welded and cut along its bottom and top edge (planes, *_EDGES).
The bra top also dips under each arm (BRA_ARMHOLE). A second cut TRIM_M inside each edge makes the trim loop.
tension() smooths it like fabric. A round cap over each nipple (cap()) and a thin plate over the crotch front
(cover.flatten) iron out the nipple points and the crotch crease.
Then it moves off the skin along its normals and gets a 0.8 mm shell outward. The panty's leg hem closes onto the
skin. Every vertex takes the weights of the nearest skin face, interpolated over that face's vertices (a nearest face
interpolated data transfer), without the arm groups (ARM_GROUPS).
UVs: a cylinder around a vertical axis in the middle of the piece's front to back extent. Front (+X) at u 0.5,
seam at the back. The scale makes the texels under the logo square. Bra in the upper half of the texture,
panty in the lower half, trim faces on a gold strip at the bottom.
Texture: flat dark base with the logo of logo/sbo_logo.svg on the panty front and on the bra centre gore.
"""
import json
import math
import os
import re
import sys
import xml.etree.ElementTree as ET

BASE, EVE43, DETAIL, COVER, BRA, PANTY = ("MI_Basebody_V02_F2", "MI_CH_P_EVE_43", "MI_FitBase_Detail",
                                          "MI_SBO_Cover", "MI_SBO_Bra", "MI_SBO_Panty")
# vertex groups (bones) of the baked armature, world metres (+X front, Y lateral, Z up)
# Spine1 holds the band under the bust, the clavicles the back over the shoulder blades
BRA_GROUPS = ("Ab-L-Breast", "Ab-R-Breast", "Bip001-Spine2", "Bip001-Spine1", "Bip001-L-Clavicle", "Bip001-R-Clavicle")
PANTY_GROUPS = ("Bip001-Pelvis", "Bip001-L-Thigh", "Bip001-R-Thigh", "Ab-L-Thigh-Tw0", "Ab-R-Thigh-Tw0",
                "Ab-L-Hip-Reg", "Ab-R-Hip-Reg", "Ab-L-Venter2", "Ab-R-Venter2")
# (z at x 0, rise per metre to the front) of the bottom and top edge of each piece. The weights pick faces in z
# from the lowest to the highest point of these edges, MARGIN_M wider.
# The bra top rises to the front: over the breasts (top z 1.374, pasties up to 1.341).
BRA_EDGES = ((1.235, 0.0), (1.329, 0.3))
# Under each arm the top dips below the skin that moves with the upper arm (weight over 0.2 from z 1.29 at
# x -0.06 to 0.0, |y| 0.13). A second top plane per side, mirrored in y: z = z0 + a (x - x0) - b (|y| - y0).
BRA_ARMHOLE = (-0.03, 0.12, 1.28, 0.5, 1.0)  # x0, y0, z0, a, b
PANTY_EDGES = ((0.885, 0.0), (1.08, 0.0))  # below the navel (lowest vertex 1.105), under the crotch cover (to 0.896)
X_SPAN_M = (-0.16, 0.2)  # front to back extent of the torso, for the band ends
BRA_OFFSET_M, PANTY_OFFSET_M, SOLID_M = 0.0015, 0.0010, 0.0008
TRIM_M = 0.006  # width of the trim band along the top and bottom edges
MARGIN_M = 0.01  # the weights pick faces this far past the band. The cuts at the edges trim them.
# The skin's breast ends in a cone (about 2.7 mm over a quadric within 1.5 cm of the nipple): a shrink-wrap shows
# it as a point. The bra gets a round cap there, see cap(): quadric inside CAP_M of the pasty centre, blended back
# to its own shape at CAP_BLEND_M.
CAP_M, CAP_BLEND_M = 0.015, 0.045
# tension() leaves a crease down the crotch front (x 0.02 to 0.06, z 0.93 to 0.97, |y| below 0.02, world metres).
# Inside CROTCH_FAIR_M of CROTCH_C the smoothed panty is solved again as a thin plate (cover.flatten). The plate
# blends back to the panty's own shape from CROTCH_KEEP_M out (its pinned rim is jagged and would ripple).
# The plate cuts under the skin's bumps: the offset grows by that depth and fades out at CROTCH_LIFT_M, see
# crotch_lift(). A plate 4.5 cm wide with a fade to 6.5 cm stood out as a round mound with a crease at its rim.
# The wide plate and the long fade blend it into the front. The lift fades to 0 at the leg hem.
CROTCH_C, CROTCH_KEEP_M, CROTCH_FAIR_M, CROTCH_LIFT_M = (0.045, 0.0, 0.955), 0.025, 0.06, 0.14
CROTCH_HEM_M = 0.03  # the crotch lift fades out over this distance to the leg hem
# arm bones the pieces never follow: the skin at the bra's side edge carries up to 0.83 upper arm weight
ARM_GROUPS = re.compile(r"UpperArm|Forearm|Hand|Shoulder")
FILL_STEPS, TAUBIN_STEPS = 200, 80  # smoothing along the normals before the offset, see tension()
TAUBIN = (0.5, -0.53)  # shrink and grow factors of Taubin smoothing
NORMAL_RINGS = 10  # tension() moves vertices along normals averaged over this many rings
CLEAR_M = 0.0005  # tension() keeps every vertex this far off the skin, over the cover (0.4 mm off the skin)
# the panty's leg hem sits this far off the skin, under the cover's height: through a hem gap over the cover the
# cover showed from below. The cover ends 5 mm above the hem (z 0.890), where the panty is well over it.
HEM_M = 0.0001
WELD_M = 0.00001  # split vertices of the body's UV seams
SLIVER_M = 0.0008  # cut vertices closer than this to another vertex merge with it
LOGO_M = {BRA: 0.04, PANTY: 0.06}  # logo width on each piece
TEX = 2048
V_RANGE = {BRA: (0.52, 0.98), PANTY: (0.06, 0.50)}
TRIM_V = 0.02  # middle of the gold strip v 0.0-0.04
DARK, GOLD = (0x16, 0x19, 0x1F), (0xB5, 0x8C, 0x4C)
LOGO_SVG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo", "sbo_logo.svg")


def region_faces(z_min, z_max, weights, groups):
    """Faces whose centre lies in [z_min, z_max] and whose vertices weigh mostly (over half) on groups.

    weights: one entry per face, a list of (z, {group: weight}) for each of its vertices.
    A vertex's share is its weight on groups over its whole weight. The face's share is the mean of its vertices.
    """
    out = []
    for i, verts in enumerate(weights):
        z = sum(v[0] for v in verts) / len(verts)
        if not z_min <= z <= z_max:
            continue
        share = 0.0
        for _, w in verts:
            total = sum(w.values())
            if total > 0:
                share += sum(x for g, x in w.items() if g in groups) / total
        if share / len(verts) > 0.5:
            out.append(i)
    return out


def keep_weights(mix, drop):
    """mix without the groups in drop, scaled back to its own total. Empty if nothing is left."""
    kept = {g: x for g, x in mix.items() if g not in drop}
    total, left = sum(mix.values()), sum(kept.values())
    return {g: x * total / left for g, x in kept.items()} if left > 0 else {}


def cap(points, centre, normal, r_cap, r_blend):
    """Heights over the plane through centre with this normal: a quadric inside r_cap, lifted clear of the points.

    The quadric is fitted to the points at r_cap to r_blend from the centre (r in the plane). Inside r_cap the
    points move to the quadric plus the largest height of any point over it. Out to r_blend they blend back
    (smoothstep) to where they were. No point moves down. Returns the new points (tuples).
    """
    import numpy as np

    p, c, n = np.asarray(points, float), np.asarray(centre, float), np.asarray(normal, float)
    n = n / np.linalg.norm(n)
    t1 = np.cross(n, [0.0, 0.0, 1.0] if abs(n[2]) < 0.9 else [1.0, 0.0, 0.0])
    t1 /= np.linalg.norm(t1)
    t2 = np.cross(n, t1)
    u, v, h = (p - c) @ t1, (p - c) @ t2, (p - c) @ n
    r = np.hypot(u, v)
    quad = np.c_[np.ones_like(u), u, v, u * u, u * v, v * v]
    ring = (r >= r_cap) & (r < r_blend)
    fit = quad @ np.linalg.lstsq(quad[ring], h[ring], rcond=None)[0]
    inner = r < r_blend
    top = fit + max((h - fit)[inner].max(), 0.0)
    t = np.clip((r_blend - r) / (r_blend - r_cap), 0.0, 1.0)
    h_new = np.where(inner, h + t * t * (3 - 2 * t) * (top - h), h)
    return [tuple(q) for q in p + np.outer(h_new - h, n)]


def crotch_lift(depth, d_centre, d_hem):
    """Offset added over the crotch plate at d_centre from CROTCH_C and d_hem from the leg hem (metres).

    depth inside CROTCH_KEEP_M, smoothstep down to 0 at CROTCH_LIFT_M. It also falls to 0 at the hem, over
    CROTCH_HEM_M: the hem closes onto the skin, a lift beside it would flare the leg opening.
    """
    t = min(max((CROTCH_LIFT_M - d_centre) / (CROTCH_LIFT_M - CROTCH_KEEP_M), 0.0), 1.0)
    g = min(d_hem / CROTCH_HEM_M, 1.0)
    return depth * t * t * (3 - 2 * t) * g * g * (3 - 2 * g)


def tension(verts, sink, skin, gap):
    """Smooth bmesh vertices along their normals, like fabric over the skin. None sinks more than sink below its start.

    First FILL_STEPS that only lift (the fabric spans the dips: cleavage, butt crack, the crotch groove),
    then TAUBIN_STEPS of Taubin smoothing, which irons out bumps a few edges wide and does not shrink the shape.
    skin: BVH tree of the skin. gap: room kept to the skin a vertex lifts towards, for this piece and the one there.
    """
    # the walls of a groove face each other: moving along their own normals would close it, not lift it.
    # Normals averaged over a few rings point out of the groove.
    normal = {v: v.normal.copy() for v in verts}
    for _ in range(NORMAL_RINGS):
        normal = {v: sum((normal[e.other_vert(v)] for e in v.link_edges), normal[v]).normalized() for v in verts}
    start = {v: v.co.copy() for v in verts}
    # a lift stops gap short of the skin it points at (the breast over the fold under it, the other cleavage wall)
    room = {}
    for v in verts:  # the ray starts just off the skin so it does not hit the face it starts on
        hit = skin.ray_cast(v.co + normal[v] * (gap * 0.01), normal[v])[3]
        room[v] = float("inf") if hit is None else max(hit - gap, 0.0)
    lift = dict.fromkeys(verts, 0.0)
    for i in range(FILL_STEPS + TAUBIN_STEPS):
        step = {}
        for v in verts:
            ring = [e.other_vert(v).co for e in v.link_edges]
            d = (sum(ring, v.co * 0) / len(ring) - v.co).dot(normal[v])
            h = lift[v] + max(d, 0.0) if i < FILL_STEPS else max(lift[v] + TAUBIN[i % 2] * d, -sink)
            step[v] = min(h, room[v])
        for v, h in step.items():
            lift[v] = h
            v.co = start[v] + normal[v] * h


def islands(faces):
    """Edge-connected groups of the given bmesh faces."""
    pool, out = set(faces), []
    while pool:
        stack, isl = [pool.pop()], []
        while stack:
            f = stack.pop()
            isl.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in pool:
                        pool.remove(g)
                        stack.append(g)
        out.append(isl)
    return out


def svg_paths(text):
    """(rgb, rings) for each <path> of an SVG that uses only absolute M, L, H, V and Z."""
    out = []
    for el in ET.fromstring(text).iter():
        if not el.tag.endswith("path"):
            continue
        fill = el.get("fill")
        rgb = tuple(int(fill[i:i + 2], 16) for i in (1, 3, 5))
        rings, x, y = [], 0.0, 0.0
        toks = re.findall(r"[A-Za-z]|-?\d*\.?\d+", el.get("d"))
        i = 0
        while i < len(toks):
            c = toks[i]
            assert c in "MLHVZ", "only absolute M L H V Z: " + c
            if c == "Z":
                i += 1
                continue
            if c in "ML":
                x, y = float(toks[i + 1]), float(toks[i + 2])
                i += 3
            elif c == "H":
                x = float(toks[i + 1])
                i += 2
            else:
                y = float(toks[i + 1])
                i += 2
            if c == "M":
                rings.append([])
            rings[-1].append((x, y))
        out.append((rgb, rings))
    return out


def raster(paths, px, ss=4):
    """RGBA float array (px, px, 4) of the paths on a 100 x 100 viewBox, rows top down, even-odd fill."""
    import numpy as np

    n = px * ss
    c = (np.arange(n) + 0.5) * (100.0 / n)
    gx, gy = np.meshgrid(c, c)
    img = np.zeros((px, px, 4))
    for rgb, rings in paths:
        inside = np.zeros((n, n), bool)
        for ring in rings:
            for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
                if y0 == y1:
                    continue
                cross = (y0 > gy) != (y1 > gy)
                xs = x0 + (gy - y0) * (x1 - x0) / (y1 - y0)
                inside ^= cross & (gx < xs)
        a = inside.reshape(px, ss, px, ss).mean(axis=(1, 3))[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + np.array(rgb) / 255.0 * a
        img[..., 3:] = img[..., 3:] * (1 - a) + a
    return img


def textures(logos, folder):
    """Write T_SBO_Underwear_A.png and _N.png. logos: (u, v, size in uv) of each logo centre."""
    import bpy
    import numpy as np

    with open(LOGO_SVG) as f:
        paths = svg_paths(f.read())
    col = np.zeros((TEX, TEX, 3)) + np.array(DARK) / 255.0
    col[:int(0.04 * TEX)] = np.array(GOLD) / 255.0  # trim strip
    height = np.zeros((TEX, TEX))
    for u, v, size in logos:
        px = int(round(size * TEX))
        tile = raster(paths, px)[::-1]  # rows bottom up, like the image and v
        r0, c0 = int(round(v * TEX)) - px // 2, int(round(u * TEX)) - px // 2
        a = tile[..., 3:]
        col[r0:r0 + px, c0:c0 + px] = col[r0:r0 + px, c0:c0 + px] * (1 - a) + tile[..., :3] * a
        height[r0:r0 + px, c0:c0 + px] = np.maximum(height[r0:r0 + px, c0:c0 + px], a[..., 0])
    # raised print: tangent normal from the height slope, DirectX green (UE): +y is down the image, v up
    dv, du = np.gradient(height)
    nrm = np.dstack([-du * 2.0, dv * 2.0, np.ones_like(height)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    for name, rgb in (("T_SBO_Underwear_A", col), ("T_SBO_Underwear_N", nrm * 0.5 + 0.5)):
        img = bpy.data.images.new(name, TEX, TEX, alpha=False)
        if name.endswith("_N"):
            img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(np.dstack([rgb, np.ones((TEX, TEX))]).astype(np.float32).ravel())
        img.filepath_raw = os.path.join(folder, name + ".png")
        img.file_format = "PNG"
        img.save()


def main():
    import bmesh
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    from mathutils.kdtree import KDTree

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bake import export_sbfbx
    from cover import flatten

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
    for g in BRA_GROUPS + PANTY_GROUPS:
        assert g in gid, g

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.index_update()
    bm.normal_update()
    dl = bm.verts.layers.deform.active
    uvl = bm.loops.layers.uv.active
    faces = [f for f in bm.faces if f.material_index in skin]
    table = [[((mw @ v.co).z, dict(v[dl])) for v in f.verts] for f in faces]
    skin_tree = BVHTree.FromPolygons([v.co for v in bm.verts], [[v.index for v in f.verts] for f in faces])
    # pasty centres (mesh space): the middle of each side's chest cover, moved onto the skin
    chest = [v.co for v in {v for f in bm.faces if f.material_index == names.index(COVER) for v in f.verts}
             if (mw @ v.co).z > 1.1]
    pasties = [skin_tree.find_nearest(sum(side, Vector()) / len(side))[0]
               for side in ([p for p in chest if (mw @ p).y > 0], [p for p in chest if (mw @ p).y < 0])]
    drop = {g.index for g in body.vertex_groups if ARM_GROUPS.search(g.name)}
    logos, counts = [], {}
    for piece, groups, edges, off in ((BRA, BRA_GROUPS, BRA_EDGES, BRA_OFFSET_M),
                                      (PANTY, PANTY_GROUPS, PANTY_EDGES, PANTY_OFFSET_M)):
        # the weights pick the faces in a band a little wider than the piece. Two cuts then give straight edges.
        ends = [z + k * x for z, k in edges for x in X_SPAN_M]
        sel = [faces[i] for i in region_faces(min(ends) - MARGIN_M, max(ends) + MARGIN_M, table,
                                              {gid[g] for g in groups})]
        verts = {v for f in sel for v in f.verts}
        dup = bmesh.ops.duplicate(bm, geom=list(verts) + list({e for f in sel for e in f.edges}) + sel)
        for g in dup["geom"]:
            if isinstance(g, bmesh.types.BMFace):
                g.material_index = slot[piece]
            if not isinstance(g, bmesh.types.BMVert):
                g.smooth = True  # the skin's sharp edges (nipple fan, seams) would show as creases

        def piece_faces():
            return [f for f in bm.faces if f.material_index == slot[piece]]

        def geom():
            return list({x for f in piece_faces() for x in list(f.verts) + list(f.edges)}) + piece_faces()

        bmesh.ops.remove_doubles(bm, verts=list({v for f in piece_faces() for v in f.verts}),
                                 dist=WELD_M / scale)  # UV seams of the body are split vertices
        # signed distance above an edge plane z = z0 + k x, in metres
        planes = [(Vector((0, 0, z)), Vector((-k, 0, 1)).normalized()) for z, k in edges]
        if piece == BRA:  # more top planes: the armholes
            x0, y0, z0, a, b = BRA_ARMHOLE
            planes += [(Vector((x0, s * y0, z0)), Vector((-a, s * b, 1)).normalized()) for s in (1, -1)]

        def above(p, i):
            return (p - planes[i][0]).dot(planes[i][1])

        # cut in mesh space: the bottom and top edge, then the trim loops TRIM_M inside them
        tops = range(1, len(planes))
        for i, shift, cut_off in ([(i, 0, "outer") for i in tops] + [(0, 0, "inner"), (0, TRIM_M, None)]
                                  + [(i, -TRIM_M, None) for i in tops]):
            co, no = planes[i][0] + planes[i][1] * shift, planes[i][1]
            bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=inv @ co, plane_no=mw.to_3x3().transposed() @ no,
                                   clear_outer=cut_off == "outer", clear_inner=cut_off == "inner")
        # the cuts leave slivers where they pass close to a vertex. They would shade dark.
        bmesh.ops.remove_doubles(bm, verts=list({v for f in piece_faces() for v in f.verts}), dist=SLIVER_M / scale)
        # weight noise leaves small islands beside the piece: keep the parts with at least 2 % of its faces
        new = piece_faces()
        for isl in islands(new):
            if len(isl) < 0.02 * len(new):
                bmesh.ops.delete(bm, geom=isl, context="FACES")
        new = piece_faces()
        nv = list({v for f in new for v in f.verts})
        trim = {f for f in new if above(mw @ f.calc_center_median(), 0) < TRIM_M
                or max(above(mw @ f.calc_center_median(), i) for i in tops) > -TRIM_M}
        hem = {v for v in nv if v.is_boundary and above(mw @ v.co, 0) < SLIVER_M} if piece == PANTY else set()
        bm.normal_update()
        tension(nv, (off - CLEAR_M) / scale, skin_tree, 2 * (off + SOLID_M) / scale)  # the offset comes after it
        bm.normal_update()
        for c in pasties if piece == BRA else ():
            normal = sum((v.normal for v in nv if (v.co - c).length * scale < CAP_M), Vector()).normalized()
            # the breast around the tip, not the chest under it or the other breast
            zone = [v for v in nv if (v.co - c).length * scale < 1.5 * CAP_BLEND_M and v.normal.dot(normal) > 0.6]
            for v, q in zip(zone, cap([v.co for v in zone], c, normal, CAP_M / scale, CAP_BLEND_M / scale)):
                counts["bra_cap_lift_mm"] = max(counts.get("bra_cap_lift_mm", 0.0),
                                                round((Vector(q) - v.co).length * scale * 1000, 3))
                v.co = q
        extra = dict.fromkeys(nv, 0.0)  # offset added over the crotch plate, in mesh units
        if piece == PANTY:
            c = inv @ Vector(CROTCH_C)
            disc = {f for f in new if all((v.co - c).length * scale < CROTCH_FAIR_M for v in f.verts)}
            before = {v: (v.co.copy(), v.normal.copy()) for f in disc for v in f.verts}
            flatten(bm, disc, scale, 2)
            for v, (p, _) in before.items():
                t = min(max((CROTCH_FAIR_M - (p - c).length * scale) / (CROTCH_FAIR_M - CROTCH_KEEP_M), 0.0), 1.0)
                v.co = p.lerp(v.co, t * t * (3 - 2 * t))
            depth = max(max((p - v.co).dot(n) for v, (p, n) in before.items()), 0.0)
            hem_tree = KDTree(len(hem))
            for i, v in enumerate(hem):
                hem_tree.insert(v.co, i)
            hem_tree.balance()
            for v in nv:
                extra[v] = crotch_lift(depth, (v.co - c).length * scale, hem_tree.find(v.co)[2] * scale)
            counts["panty_crotch_lift_mm"] = round(depth * scale * 1000, 3)
        bm.normal_update()
        for v in nv:
            v.co += v.normal * (off / scale + extra[v])
        # in the tight fold under the breasts a lift runs almost along the chest and can end just behind it
        pushed = 0
        for v in nv:
            loc, _, i, _ = skin_tree.find_nearest(v.co)
            if (v.co - loc).dot(faces[i].normal) < CLEAR_M / scale:
                v.co = loc + faces[i].normal * (CLEAR_M / scale)
                pushed += 1
        for v in hem:  # the leg hem closes onto the skin
            loc, _, i, _ = skin_tree.find_nearest(v.co)
            v.co = loc + faces[i].normal * (HEM_M / scale)

        # UVs: cylinder around a vertical axis, front centre at u 0.5, square texels under the logo
        w = [mw @ v.co for v in nv]
        cx, cy = (min(p.x for p in w) + max(p.x for p in w)) / 2, 0.0  # the body is symmetric about y 0
        front = [p for p in w if abs(p.y) < 0.01 and p.x > cx]
        if piece == BRA:  # centre gore: the middle of the front centre line
            z_logo = (min(p.z for p in front) + max(p.z for p in front)) / 2
        else:  # panty front, below the waist edge and its trim
            z_logo = max(p.z for p in front) - TRIM_M - LOGO_M[piece] * 0.7
        near = [p for p in front if abs(p.z - z_logo) < LOGO_M[piece] / 2]
        r_front = sum(p.x - cx for p in near) / len(near)  # radius under the logo
        s = 1.0 / (2 * math.pi * r_front)  # uv per metre
        z0 = min(p.z for p in w)
        v0, v1 = V_RANGE[piece]
        assert (max(p.z for p in w) - z0) * s < v1 - v0, (piece, "taller than its texture half", s)
        for f in new:
            uv = []
            for loop in f.loops:
                p = mw @ loop.vert.co
                uv.append([0.5 + math.atan2(p.y - cy, p.x - cx) / (2 * math.pi), v0 + (p.z - z0) * s])
            if max(c[0] for c in uv) - min(c[0] for c in uv) > 0.5:  # face across the back seam
                for c in uv:
                    c[0] += c[0] < 0.5  # u past 1 repeats into the flat base
            for loop, c in zip(f.loops, uv):
                loop[uvl].uv = (c[0], TRIM_V) if f in trim else c
        logos.append((0.5, v0 + (z_logo - z0) * s, LOGO_M[piece] * s))

        # shell: a copy pushed SOLID_M out along the normals is the outside. The piece flipped is the inside.
        # A quad along each open edge closes them (a, b in the face's own loop order make it face outward).
        bm.normal_update()
        rims = [(lp.vert, lp.link_loop_next.vert, lp[uvl].uv.copy(), lp.link_loop_next[uvl].uv.copy())
                for f in new for lp in f.loops if lp.edge.is_boundary]
        dup = bmesh.ops.duplicate(bm, geom=list(nv) + list({e for f in new for e in f.edges}) + new)
        vmap = dup["vert_map"]
        for v in nv:
            vmap[v].co = v.co + v.normal * (SOLID_M / scale)
        bmesh.ops.reverse_faces(bm, faces=new)
        for a, b, uv1, uv2 in rims:
            f = bm.faces.new((a, b, vmap[b], vmap[a]))
            f.material_index, f.smooth = slot[piece], True
            for lp, uv in zip(f.loops, (uv1, uv2, uv2, uv1)):
                lp[uvl].uv = uv
        # weights: interpolated from the nearest skin face, like a data transfer with nearest face interpolated
        # inside: the flipped copy of the piece, the side that faces the skin. It must stay off the skin.
        name = piece.split("_")[-1].lower()
        inside = {v for f in new for v in f.verts}
        clear = []
        for v in {v for f in piece_faces() for v in f.verts}:
            loc, _, i, _ = skin_tree.find_nearest(v.co)
            f = faces[i]
            mix = {}
            for u, k in zip(f.verts, poly_3d_calc([u.co for u in f.verts], loc)):
                for g, x in u[dl].items():
                    mix[g] = mix.get(g, 0.0) + k * x
            mix = keep_weights(mix, drop)
            v[dl].clear()
            for g, x in mix.items():
                if x > 1e-4:
                    v[dl][g] = x
            assert v[dl], (piece, "vertex without weights")
            if v in inside:
                clear.append((v.co - loc).dot(f.normal) * scale)
        counts[name + "_faces"] = len(piece_faces())
        counts[name + "_min_clearance_mm"] = round(min(clear) * 1000, 3)
        counts[name + "_pushed_off_skin"] = pushed
        assert min(clear) > 0, (piece, "inside the skin", min(clear))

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

    textures(logos, os.path.dirname(os.path.abspath(out)))
    export_sbfbx(bpy, [body], arm, out)
    with open(os.path.splitext(out)[0] + "_underwear.json", "w") as f:
        json.dump(counts, f, indent=1)
    print("UNDERWEAR", counts, "logos (u, v, size)", [tuple(round(x, 4) for x in lg) for lg in logos])


if __name__ == "__main__":
    main()
