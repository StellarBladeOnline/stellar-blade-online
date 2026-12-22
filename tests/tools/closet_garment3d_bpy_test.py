#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/garment3d.py and garment_tex.py steps that need Blender (mathutils, bpy): the chart sheet's back
seam, the soft nipple point, push_out, solidify, uv_layout, the map bake, uv_layout's sliver fallback,
strip(metric), bra.lift_rings, bra.turn_rings plus bra.binding's keep_off, bra.pipe_hidden and bra.pipe_unseen.

Run it in Blender:
"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python-exit-code 1
-P tests/tools/closet_garment3d_bpy_test.py
"""
import math
import os
import sys
import tempfile

import numpy as np

try:
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
except ImportError:
    print('closet_garment3d_bpy_test: not tested: no Blender here')
    sys.exit(0)

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import bra  # noqa: E402
import garment as G  # noqa: E402
import garment3d as G3  # noqa: E402
import garment_tex as GT  # noqa: E402


def tree_of(verts, faces):
    return BVHTree.FromPolygons([Vector(p) for p in verts], [list(map(int, f)) for f in faces])


# the sheet over a whole turn: the two sides of the cut at th +-pi are one seam, so the sheet's only open edges
# are its bottom and top. The body is not left-right symmetric (the arc lengths to +-pi differ) and the hull of
# a row does not wrap (the field's end columns differ before surface() makes them meet).
n_th, n_z = 96, 9
ths = np.linspace(-math.pi, math.pi, n_th, endpoint=False)
zs = np.linspace(0.0, 0.08, n_z)


def radius(t, z):
    return 0.1 + 0.3 * z * max(math.sin(t), 0.0)


cyl = [(radius(t, z) * math.cos(t), radius(t, z) * math.sin(t), z) for z in zs for t in ths]
quads = [(i * n_th + j, i * n_th + (j + 1) % n_th, (i + 1) * n_th + (j + 1) % n_th, (i + 1) * n_th + j)
         for i in range(n_z - 1) for j in range(n_th)]
body = tree_of(cyl, quads)
chart = G3.Chart(body, (0.0, 0.0), np.radians(np.arange(-180.0, 180.01, 1.0)), np.arange(0.005, 0.0751, 0.0007))
chart.r[:, -1] += 0.001
chart.surface()
assert np.allclose(chart.r[:, 0], chart.r[:, -1])


def vertical(t, z0, z1):
    return [(t, z0 + (z1 - z0) * k / 10) for k in range(11)]


def level(t0, t1, z):
    return [(t0 + (t1 - t0) * k / 40, z) for k in range(41)]


pi = math.pi
outline = [level(-pi, pi, 0.01), vertical(pi, 0.01, 0.07), level(pi, -pi, 0.07), vertical(-pi, 0.07, 0.01)]
sh = G3.sheet(chart, outline, [], 0.006, 0.01, 0.006)
loops = G3.boundary_loops(sh["f"])
assert len(loops) == 2, [len(lp) for lp in loops]
zl = sorted(float(np.ptp(sh["v"][lp, 2])) for lp in loops)
assert zl[1] < 1e-6, zl  # each open loop is level: one bottom, one top
G3.refine(chart, sh)
assert len(G3.boundary_loops(sh["f"])) == 2

# soft_point on a sphere with a Gaussian tip (a nipple 4.5 mm high, sigma 3 mm) under a sheet 1.4 mm off the
# sphere that runs through the tip: afterwards the sheet clears the tip and stands the target height over its fill
R, TIP, SIG = 0.1, 0.0045, 0.003
lat = np.linspace(-0.6, 0.6, 121)
pts = []
for a in lat:
    for b in lat:
        d = np.array([math.cos(a) * math.cos(b), math.sin(b) * math.cos(a), math.sin(a)])
        ang = math.acos(min(d[0], 1.0))
        pts.append(d * (R + TIP * math.exp(-(R * ang) ** 2 / (2 * SIG ** 2))))
grid = [(i * 121 + j, i * 121 + j + 1, (i + 1) * 121 + j + 1, (i + 1) * 121 + j) for i in range(120) for j in range(120)]
sphere = tree_of(pts, grid)
m = 81
sv = []
for a in np.linspace(-0.4, 0.4, m):
    for b in np.linspace(-0.4, 0.4, m):
        sv.append(np.array([math.cos(a) * math.cos(b), math.sin(b) * math.cos(a), math.sin(a)]) * (R + 0.0014))
sv = np.array(sv)
sf = np.array([t for i in range(m - 1) for j in range(m - 1) for t in ((i * m + j, i * m + j + 1, (i + 1) * m + j + 1),
                                                                    (i * m + j, (i + 1) * m + j + 1, (i + 1) * m + j))])
fn = np.cross(sv[sf[:, 1]] - sv[sf[:, 0]], sv[sf[:, 2]] - sv[sf[:, 0]])
sf[(fn * sv[sf].mean(1)).sum(1) < 0] = sf[(fn * sv[sf].mean(1)).sum(1) < 0][:, ::-1]  # faces outward
c, ax = np.array([R, 0.0, 0.0]), np.array([1.0, 0.0, 0.0])
samples = np.array(pts)[np.linalg.norm(np.array(pts) - c, axis=1) < 0.03]
TARGET, CLEAR = 0.0032, 0.0006
before = G3.point_height(sv, sf, c, ax)
lift, height, whole = G3.soft_point(sv, sf, c, ax, 0.008, samples, CLEAR, 0.014, TARGET)
assert lift > 0.003, lift  # the sheet ran through the tip: the bump lifts it
assert whole > lift, (whole, lift)  # the top-up adds to the bump's Gaussian
assert abs(height - TARGET) < 2e-4 and height > before, (before, height)
sheet = tree_of(sv, sf)
gaps = []
for p in samples[np.linalg.norm(samples[:, 1:], axis=1) < 0.014]:
    hit = sheet.ray_cast(Vector(p + ax * 0.05), Vector(-ax), 0.1)
    gaps.append(0.05 - hit[3])
assert min(gaps) > CLEAR - 1e-5, min(gaps)

# push_out: a point inside the sphere comes out to clear along the normal, one far outside stays
u3 = np.array([math.cos(0.3), math.sin(0.3), 0.0])
q = np.array([u3 * (R - 0.002), u3 * (R + 0.01) * (1, -1, 1)])
assert G3.push_out(q, range(2), sphere, 0.001) == 1
assert abs(np.linalg.norm(q[0]) - (R + 0.001)) < 2e-4 and np.isclose(np.linalg.norm(q[1]), R + 0.01)

# push_out passes: in a groove (two walls at 90 degrees) a move off the nearer wall leaves the point 0.99 mm off the
# other; a second pass moves it off that one, so it keeps 1 mm off both
groove = BVHTree.FromPolygons([(-0.05, -0.05, 0.05), (0.05, -0.05, 0.05), (0.05, 0, 0), (-0.05, 0, 0), (-0.05, 0.05, 0.05),
                               (0.05, 0.05, 0.05)], [(0, 1, 2, 3), (3, 2, 5, 4)])
def least_clear(p):
    return min((Vector(p) - loc).dot(n) for loc, n, _, _ in [groove.find_nearest(Vector(p))])
for passes, want in ((1, False), (2, True)):
    q = np.array([[0.0, 0.0002, 0.0012]])
    assert G3.push_out(q, range(1), groove, 0.001, passes) == 1
    assert (least_clear(q[0]) > 0.001 - 1e-6) == want, (passes, least_clear(q[0]))

# taut_path: a strap over the sphere between two points at y 0.03 slides toward the great circle through them (out
# to 0.0315 in its middle after the default rounds); with constrain holding y it keeps its line, only the push off
# the body moves it
ends = [np.array([math.sqrt(R * R - 0.03 ** 2 - z * z), 0.03, z]) for z in (-0.045, 0.045)]
guide = [ends[0], np.array([math.sqrt(R * R - 0.03 ** 2), 0.03, 0.0]), ends[1]]
free, _ = G3.taut_path(sphere, guide, 0.004, 0.001)
kept, nk = G3.taut_path(sphere, guide, 0.004, 0.001, constrain=lambda p: np.c_[p[:, 0], np.full(len(p), 0.03), p[:, 2]])
assert free[len(free) // 2, 1] > 0.031, free[len(free) // 2]
assert np.allclose(kept[:, 1], 0.03, atol=4e-4) and len(nk) == len(kept), kept[:, 1]
assert min(np.linalg.norm(kept[2:-2], axis=1)) > R + 0.001 - 1e-5  # the free points clear the body

# solidify: a closed shell, faces outward, its inner side clear of the body
P, fo, fi, rim, loops = G3.solidify(sv, sf, 0.0006, sphere, 0.0005)
assert len(loops) == 1 and G3.is_closed(fo + fi + rim) and G3.signed_volume(P, fo + fi + rim) > 0
inner = P[len(sv):]
dist = [(Vector(p) - sphere.find_nearest(Vector(p))[0]).dot(sphere.find_nearest(Vector(p))[1]) for p in inner]
assert min(dist) > 0.0005 - 1e-6, min(dist)

# uv_layout: a panel (its inner side too), a strip with caps and a gold lathe: every face unflipped and not
# collapsed, the inner side at its smaller scale, all inside the unit square
g = G3.Garment()
k = len(sf)
g.add(P, fo + fi, [tuple((0.0, 0.0) for _ in fc) for fc in fo + fi], 0, island=[1000] * k + [2000] * k)
prof = G.rounded_profile(0.012, 0.001, 2, 2)
vv, ff, uu = G.sweep(5, prof, lambda i, a, h: (0.3, a, 0.01 * i + h), along=[0.01 * i for i in range(5)])
g.add_strip(vv, G3.cap_ends(vv, ff, len(prof), 5), uu + G3.cap_uvs(prof), [0] * len(ff), 1)
lv, lf, lu = G3.lathe([(0, 0.003), (0.01, 0.003), (0.01, 0.0), (0, 0)], 16, (0.3, 0.1, 0.0), (1, 0, 0), (0, 0, 1))
g.add(lv, lf, lu, 2)
texel = G3.uv_layout(g, flat=(2,))
assert all(G3.uv_area(u) > 0 for u in g.uv)
U = np.array([c for u in g.uv for c in u])
assert U.min() >= 0 and U.max() <= 1
outer = sum(G3.area(u) for u, i in zip(g.uv, g.island) if i == 1000)
back = sum(G3.area(u) for u, i in zip(g.uv, g.island) if i == 2000)
assert abs(back / outer - 0.15 ** 2) < 0.01, back / outer
# a panel with a sliver (a vertex pushed just past its neighbours' edge, as push_out leaves one in a groove): the
# conformal unwrap flips it, so that panel takes the angle based unwrap and no face comes out flipped
sp = [(0.003 * i, 0.003 * j, 1.1 * (0.003 * j - 0.0075) ** 2) for j in range(6) for i in range(6)]
sp[14] = (0.0092715, 0.0077884, -0.000161)
sq = [f for j in range(5) for i in range(5) for f in ((6 * j + i, 6 * j + i + 1, 6 * j + i + 7),
                                                      (6 * j + i, 6 * j + i + 7, 6 * j + i + 6))]
gs = G3.Garment()
gs.add(sp, sq, [tuple((0.0, 0.0) for _ in fc) for fc in sq], 0, island=[1000] * len(sq))
G3.uv_layout(gs)
assert all(G3.uv_area(u) > 0 for u in gs.uv), [k for k, u in enumerate(gs.uv) if not G3.uv_area(u) > 0]

# the bake: synthetic fabric tiles, the given occlusion. Maps come out at SIZE, the normals unit length, the
# panel's colour its look's base colour, the gold metallic
fab = {"plain": (np.full((8, 8, 3), 0.5), np.tile([0.5, 0.5, 1.0], (8, 8, 1)), np.full((8, 8), 0.5))}
looks = {0: ((38, 40, 46), "plain", 0.05, 0.6, 0.0, 1.0), 1: ((172, 174, 178), "plain", 0.05, 0.45, 0.0, 1.0),
         2: (None, None, 0.03, 0.3, 1.0, 0.0)}
g.stitch[1] = [G3.top_v(prof, 0.0)]
folder = tempfile.mkdtemp()
GT.write(g, texel, None, folder, looks, {0}, "T_Test", fab=fab, ao=np.ones(len(g.v)))
import bpy  # noqa: E402

px = {}
for name in ("A", "N", "ORM"):
    path = os.path.join(folder, "T_Test_%s.png" % name)
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "Non-Color"
    assert tuple(img.size) == (GT.SIZE, GT.SIZE)
    px[name] = np.array(img.pixels[:], np.float32).reshape(GT.SIZE, GT.SIZE, 4)[..., :3]
    bpy.data.images.remove(img)
    os.remove(path)
n = px["N"] * 2 - 1
assert np.abs(np.linalg.norm(n, axis=2) - 1).max() < 0.02
k0 = min((k for k, i in enumerate(g.island) if i == 1000),
         key=lambda k: np.linalg.norm(np.mean([g.v[i] for i in g.f[k]], 0) - (R + 0.0014, 0.02, 0.02)))
cu = np.mean(g.uv[k0], 0)
r, c_ = int(cu[1] * GT.SIZE), int(cu[0] * GT.SIZE)
assert np.allclose(px["A"][r, c_] * 255, (38, 40, 46), atol=3), px["A"][r, c_] * 255
kg = next(k for k, p in enumerate(g.part) if p == 2)
cu = np.mean(g.uv[kg], 0)
assert px["ORM"][int(cu[1] * GT.SIZE), int(cu[0] * GT.SIZE), 2] > 0.99

# SphereChart on a sphere of radius 0.1 round the centre: point() is on the sphere along out(); with over it is the
# outside of a shell 3 mm out over the lower half, so a sheet meshed there lies on the shell
def uv_sphere(r, n_lat=32, n_lon=64, lat_max=math.pi):
    vs = [(r * math.sin(a) * math.cos(b), r * math.sin(a) * math.sin(b), -r * math.cos(a))
          for a in np.linspace(1e-3, lat_max, n_lat) for b in np.linspace(0, 2 * math.pi, n_lon, endpoint=False)]
    fs = [(i * n_lon + j, i * n_lon + (j + 1) % n_lon, (i + 1) * n_lon + (j + 1) % n_lon, (i + 1) * n_lon + j)
          for i in range(n_lat - 1) for j in range(n_lon)]
    fs += [(len(vs), (j + 1) % n_lon, j) for j in range(n_lon)]  # the bottom pole
    return vs + [(0.0, 0.0, -r)], fs


ball = tree_of(*uv_sphere(0.1))
shell = tree_of(*uv_sphere(0.103, 16, 64, math.pi / 2))
sc = G3.SphereChart(ball, (0.0, 0.0, 0.0), 0.1)
for pq in ((0.0, 0.0), (0.05, 0.02), (-0.08, 0.06), (0.0, -0.12)):
    p_ = sc.point(*pq)
    assert abs(np.linalg.norm(p_) - 0.1) < 2e-4 and np.allclose(p_ / np.linalg.norm(p_), sc.out(*pq), atol=1e-3)
sco = G3.SphereChart(ball, (0.0, 0.0, 0.0), 0.1, over=shell, over_m=0.01)
assert abs(np.linalg.norm(sco.point(0.03, 0.0)) - 0.103) < 2e-4
assert abs(np.linalg.norm(sco.point(0.0, 0.2)) - 0.1) < 2e-4  # above the shell: the ball
# across: a unit step across the path (0.01, 0) -> (0.02, 0) points along +q
assert np.allclose(sc.across(np.array([0.015, 0.0]), np.array([0.01, 0.0])), [0.0, 1.0], atol=0.05)

# across with a point function (a strip passes its garment surface): the step across maps to a 3D direction
# perpendicular to the path on that surface, here a tilted plane under the centre
def tilted(p_, q_):
    o, d_ = sc.ray(p_, q_)
    n_ = np.array([0.3, 0.1, 1.0])
    return o + d_ * float(np.dot(np.array([0.0, 0.0, -0.1]) - o, n_) / np.dot(d_, n_))


at, step = np.array([0.02, 0.01]), np.array([0.01, 0.004])
perp = sc.across(at, step, tilted)
J = np.c_[(tilted(at[0] + 1e-6, at[1]) - tilted(at[0] - 1e-6, at[1])) / 2e-6,
          (tilted(at[0], at[1] + 1e-6) - tilted(at[0], at[1] - 1e-6)) / 2e-6]
assert abs(np.dot(J @ perp, J @ step)) < 1e-3 * np.linalg.norm(J @ step), "not across the path"
assert abs(np.linalg.norm(J @ perp) - 1.0) < 1e-3, "not a step per metre"

# sheet with a hole: a square in the chart with a square hole, no face inside the hole, the hole's loop returned
sq = [[(-0.06, -0.06), (0.06, -0.06)], [(0.06, -0.06), (0.06, 0.06)], [(0.06, 0.06), (-0.06, 0.06)],
      [(-0.06, 0.06), (-0.06, -0.06)]]
hole = [[(-0.02, -0.02), (-0.02, 0.02)], [(-0.02, 0.02), (0.02, 0.02)], [(0.02, 0.02), (0.02, -0.02)],
        [(0.02, -0.02), (-0.02, -0.02)]]
hs = G3.sheet(sc, sq, [], 0.005, 0.01, 0.01, (), [hole])
cen = hs["th_z"][hs["f"]].mean(1)
assert not np.any((np.abs(cen[:, 0]) < 0.0195) & (np.abs(cen[:, 1]) < 0.0195)), "a face inside the hole"
assert len(hs["holes"]) == 1 and len(G3.boundary_loops(hs["f"])) == 2
assert all(np.isclose(max(abs(a), abs(b)), 0.02, atol=1e-6) for a, b in hs["th_z"][hs["holes"][0]])
assert np.allclose(np.linalg.norm(hs["v"], axis=1), 0.1, atol=3e-4)

# Surface with extend: past the sheet's edge the ray meets the plane of the nearest sheet vertex, not the body
flat_v = [(x, y, -0.105) for x in np.linspace(-0.02, 0.02, 9) for y in np.linspace(-0.02, 0.02, 9)]
flat_f = [(i * 9 + j, (i + 1) * 9 + j, (i + 1) * 9 + j + 1) for i in range(8) for j in range(8)]
flat_f += [(i * 9 + j, (i + 1) * 9 + j + 1, i * 9 + j + 1) for i in range(8) for j in range(8)]
flat_tz = [sc.param(p_) for p_ in flat_v]
plain = G3.Surface(sc, flat_v, flat_f)
ext = G3.Surface(sc, flat_v, flat_f, extend=flat_tz)
pq = sc.param((0.03, 0.0, -0.105))
assert abs(np.linalg.norm(plain.at(*pq)) - 0.1) < 2e-4, "without extend: the body"
assert abs(ext.at(*pq)[2] + 0.105) < 1e-4, "with extend: level with the sheet"
assert np.allclose(ext.at(0.0, 0.0), plain.at(0.0, 0.0)), "on the sheet both agree"

# strip(metric=True): on a plane 105 mm under a SphereChart's centre the chart stretches fast away from the foot
# (tan of the ray angle). Scaled by the chart step per metre at the path, a 20 mm band 30 mm off its path comes out
# 27 mm wide; walked on the surface it keeps 20 mm, its far edge 40 mm from the path
n = 41
pv = [(x, y, -0.105) for x in np.linspace(-0.02, 0.22, n) for y in np.linspace(-0.12, 0.12, n)]
pf = [(i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1) for i in range(n - 1) for j in range(n - 1)]
pc = G3.SphereChart(tree_of(pv, pf), (0.0, 0.0, 0.0), 0.1)
psurf = G3.Surface(pc, pv, pf)
ppath = [pc.param((0.05, y, -0.105)) for y in np.linspace(-0.02, 0.02, 5)]
band = G.rounded_profile(0.02, 0.001, 2, 2)
tips = int(np.argmin([a for a, _ in band])), int(np.argmax([a for a, _ in band]))
po = np.array([psurf.at(*c) for c in ppath])
width = {}
for metric in (False, True):
    bv = np.asarray(G3.strip(psurf, ppath, band, 0.03, 0.0, lambda at, st: st[0] > 0, False, None,
                             metric=metric)[0]).reshape(-1, len(band), 3)
    width[metric] = np.linalg.norm(bv[:, tips[0]] - bv[:, tips[1]], axis=1)
    if metric:
        assert np.allclose(np.linalg.norm(bv[:, tips[1]] - po, axis=1), 0.04, atol=2e-4)
assert width[False].min() > 0.025, width[False]
assert np.allclose(width[True], 0.02, atol=2e-4), width[True]

# bra.lift_rings: rings of a pipe run along x over the plane z 0 (bottoms 1.3 mm up), one dipped to 0.1 mm. It
# lifts whole to keep 0.8 mm (section unchanged), the lift tapers over the next rings, rings past reach stay
ring = np.array([(0.0, 0.0008 * math.cos(a), 0.0008 + 0.0008 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 6,
                                                                                                   endpoint=False)])
z0 = np.full(20, 0.002)
z0[10] = 0.0008
pipe = np.concatenate([ring + (0.005 * k, 0.0, z0[k] - 0.0008) for k in range(20)])
floor = tree_of([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], [(0, 1, 2, 3)])
lv, lift = bra.lift_rings(pipe, 6, floor, 0.0008, reach=4)
lr, pr = np.asarray(lv).reshape(-1, 6, 3), pipe.reshape(-1, 6, 3)
assert lr[:, :, 2].min() > 0.0008 - 1e-7 and abs(lift - 0.0008 * math.sqrt(0.75)) < 1e-6, (lr[:, :, 2].min(), lift)
assert np.allclose(lr - lr[:, :1], pr - pr[:, :1], atol=1e-9), "a ring changed its shape"
up = lr[:, 0, 2] - pr[:, 0, 2]
assert up[10] > up[11] > up[12] > up[13] > 0 and np.allclose(up[:7], 0) and np.allclose(up[14:], 0), up

# bra.binding(keep_off): a binding laid on the plane z -0.105 over a body wall 0.5 mm further out (a crease) ends
# with every vertex BIND_PUSH_M past the clearance off it; without keep_off part of it lies inside the wall
wall = tree_of([(-1, -1, -0.1055), (-1, 1, -0.1055), (1, 1, -0.1055), (1, -1, -0.1055)], [(0, 1, 2, 3)])
assert wall.find_nearest(Vector((0.0, 0.0, -0.2)))[1].z < 0, "the wall faces away from the chart's centre"
for keep, ok in ((None, False), ((wall, 0.0008), True)):
    bind = np.asarray(bra.binding(G3.Garment(), psurf, ppath, lambda at, st: st[0] > 0, None, keep_off=keep)[0])
    off = -(bind[:, 2] + 0.1055)
    assert (off.min() >= 0.0008 + bra.BIND_PUSH_M - 1e-7) == ok, (keep is None, off.min())

# bra.turn_rings: binding rings along x 4 mm over a floor (z 0), their outer tip (+y) 0.5 mm off a wall that leans in
# over them (y + z = Y, a crease) from x 0.016 to 0.024. The rings there turn whole about their inner tip, the outer
# tip down toward the floor, to keep 1 mm off both: the band keeps its shape and its inner edge. The turn tapers
# over 4 rings past those near the wall: rings past that stay
prof = bra.BIND_PROFILE
a_ = [a for a, _ in prof]
inner, outer = int(np.argmax(a_)), int(np.argmin(a_))
down = (prof.index((0.0, 0.0)), prof.index((0.0, bra.BIND_T)))
band = np.concatenate([[(0.002 * k, -a, 0.004 + h) for a, h in prof] for k in range(20)])
Y = band[outer, 1] + band[outer, 2] + 0.0005 * math.sqrt(2)
crease = tree_of([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0), (0.016, Y, 0.0), (0.024, Y, 0.0), (0.024, Y - 0.02,
                  0.02), (0.016, Y - 0.02, 0.02)], [(0, 1, 2, 3), (4, 5, 6, 7)])


def worst(v, k):
    out = []
    for p in np.asarray(v).reshape(-1, len(prof), 3)[k]:
        loc, nn, _, _ = crease.find_nearest(Vector(p))
        out.append((Vector(p) - loc).dot(nn))
    return min(out)


tv, axes, angles = bra.turn_rings([tuple(p) for p in band], len(prof), inner, outer, down, crease, 0.001)
tr, br = np.asarray(tv).reshape(-1, len(prof), 3), band.reshape(-1, len(prof), 3)
assert worst(band, 10) < 0.001 <= worst(tv, 10) + 1e-9, (worst(band, 10), worst(tv, 10))
assert all(worst(tv, k) >= 0.001 - 1e-9 for k in range(20)), [round(worst(tv, k), 6) for k in range(20)]
assert np.allclose(tr[:, inner], br[:, inner], atol=1e-12), "an inner tip moved"
for k in range(20):
    assert np.allclose(np.linalg.norm(tr[k][:, None] - tr[k][None], axis=2),
                       np.linalg.norm(br[k][:, None] - br[k][None], axis=2), atol=1e-12), ("ring changed shape", k)
assert tr[10, outer, 2] < br[10, outer, 2], "the outer tip turns down into the crease"
assert np.allclose(angles[:3], 0) and np.allclose(angles[18:], 0), np.degrees(angles)
assert 0 < abs(angles[10]) <= math.radians(bra.BIND_TURN_DEG), np.degrees(angles)

# bra.seat_sheet: a sheet point (outer side, its inner side 0.6 mm under it) under a binding's underside goes under
# it with its inner side; the inner side then comes back to the floor's clearance and the outer side with it. A point
# far off stays. Where that push leaves the sheet through half the binding's thickness the build stops
floor0 = tree_of([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], [(0, 1, 2, 3)])


def sheet_under(base):
    g = G3.Garment()
    g.v = [(0.001, 0.0, 0.002), (0.001, 0.03, 0.002), (0.001, 0.0, 0.0014), (0.001, 0.03, 0.0014)]
    band = [(0.005 * i, a, base + h) for i in range(-10, 11) for a, h in bra.BIND_PROFILE]
    return g, bra.seat_sheet(g, 2, [band], 0.0001, floor0, 0.0008)


g, st = sheet_under(0.00145)
assert st["moved"] == 1 and st["inner_pushed"] == 1 and st["left_mm"] == 0.0, st
assert abs(g.v[2][2] - 0.0008) < 1e-9 and abs(g.v[0][2] - g.v[2][2] - 0.0006) < 1e-9, g.v
assert g.v[1] == (0.001, 0.03, 0.002) and g.v[3] == (0.001, 0.03, 0.0014), g.v
try:
    sheet_under(0.0008)
    raise RuntimeError("seat_sheet let the sheet through the binding")
except AssertionError:
    pass

# bra.pipe_hidden / pipe_unseen: a band under a body (its top faces straight down, z -0.002 to -0.003) whose outer
# part a plate 17 mm under it hides from below (a thigh over the crease: |y| over 3.2 mm, from x 0.03 on). Rings over
# the plate are hidden 3 mm in from the outer tip (the first top point seen, in 0.5 mm steps), so is ring 5 at x 0.025
# (the view tilted toward the front meets the plate), the others not at all.
# A band facing up is never measured. Piping on the outer tip over the plate is unseen, 3.5 mm in from the tip it is seen
prof = bra.BIND_PROFILE
thigh = tree_of([(0.03, 0.0032, -0.02), (1, 0.0032, -0.02), (1, 1, -0.02), (0.03, 1, -0.02)], [(0, 1, 2, 3)])
under = [(0.005 * k, -a, -0.002 - h) for k in range(20) for a, h in prof]
hid = bra.pipe_hidden(under, prof, thigh, bra.pipe_views())
assert np.allclose(hid[:5], 0.0) and np.allclose(hid[5:], 0.003), hid
assert np.allclose(bra.pipe_hidden([(x, y, -z - 0.006) for x, y, z in under], prof, thigh, bra.pipe_views()), 0.0)
up_band = [(0.005 * k, a, -0.03 + h) for k in range(20) for a, h in prof]
assert np.allclose(bra.pipe_hidden(up_band, prof, thigh, bra.pipe_views()), 0.0)
tip = np.array([(0.005 * k, 0.0063, -0.0025) for k in range(20)])
assert bra.pipe_unseen(tip, 1, under, prof, thigh, bra.pipe_views()) == list(range(5, 20))
assert bra.pipe_unseen(tip - (0.0, 0.0035, 0.0), 1, under, prof, thigh, bra.pipe_views()) == []

print("closet_garment3d_bpy_test ok")
