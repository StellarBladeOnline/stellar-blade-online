#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/garment3d.py field helpers and the bra layout of tools/closet/bra.py.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_garment3d_test.py
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import bra  # noqa: E402
import garment as G  # noqa: E402
import garment3d as G3  # noqa: E402

# upper_hull: a dip between two peaks is lifted onto the chord, the peaks stay
x = np.linspace(0, 1, 11)
y = np.array([0, 1, 0.5, 0.2, 0.5, 2, 0.5, 0.2, 0.1, 0.0, 0.0])
h = G3.upper_hull(x, y)
assert np.all(h >= y - 1e-12)
assert h[1] == 1 and h[5] == 2
assert math.isclose(h[3], 1 + (2 - 1) * (0.3 - 0.1) / (0.5 - 0.1)), h[3]

# ray_hull: a circle of radius 1 with a dent to 0.5 over 20 degrees comes back to the chord of the circle
th = np.radians(np.arange(-60, 60.01, 1.0))
r = np.ones_like(th)
r[np.abs(np.degrees(th)) < 10] = 0.5
rh = G3.ray_hull(th, r)
assert np.all(rh >= r - 1e-12)
assert np.allclose(rh[np.abs(np.degrees(th)) >= 10], 1.0)
# the chord between the dent's edges at +-10 degrees passes cos(10 deg) out at th 0
assert math.isclose(rh[60], math.cos(math.radians(10)), rel_tol=1e-6), rh[60]

# hull_field: rows lift the dent, cells outside the masks keep their value
R = np.tile(r, (5, 1))
mask = np.ones_like(R, bool)
mask[4] = False
F = G3.hull_field(R, mask, mask, th, np.linspace(0, 0.04, 5), rounds=1)
assert math.isclose(F[0, 60], math.cos(math.radians(10)), rel_tol=1e-6)
assert F[4, 60] == 0.5

# thinplate: a bump inside the radius is replaced by the fill of the plane round it
n = 31
ii, jj = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
plane = 0.02 * ii + 0.01 * jj
Hb = plane + 3.0 * np.exp(-((ii - 15) ** 2 + (jj - 15) ** 2) / 4.0)
Fp = G3.thinplate(Hb, 6)
assert np.allclose(Fp[15, 15], plane[15, 15], atol=0.005), (Fp[15, 15], plane[15, 15])
assert Fp[0, 0] == Hb[0, 0]

# lathe: a closed solid with its faces outward (positive volume), about a disc of radius 1 and height 0.25
v, f, luv = G3.lathe([(0, 0.3), (0.6, 0.3), (1.0, 0.2), (1.0, 0.0), (0, 0)], 32, (0, 0, 0), (0, 0, 1), (1, 0, 0))
v = np.array(v)
vol = sum(np.dot(v[fc[0]], np.cross(v[fc[k]], v[fc[k + 1]])) / 6 for fc in f for k in range(1, len(fc) - 1))
assert 0.7 < vol < 0.85, vol
assert all(len(set(fc)) == len(fc) for fc in f)
# no UV face is mirrored or collapsed: the back is mirrored and moved aside, the upright walls unrolled below
assert all(G3.uv_area(u) > 1e-9 for u in luv), min(G3.uv_area(u) for u in luv)
# and none overlap: the uv area adds up to the disc twice (front and back) plus the unrolled walls
fn_ = [np.cross(v[fc[1]] - v[fc[0]], v[fc[-1]] - v[fc[0]]) for fc in f]
walls = sum(G3.area(v[list(fc)]) for fc, n_ in zip(f, fn_) if abs(n_[2]) < 0.5 * np.linalg.norm(n_))
disc = sum(G3.uv_area(u) for u in luv) - walls
assert abs(disc - 2 * np.pi * 32 / (2 * np.pi) * np.sin(2 * np.pi / 32)) < 0.01, disc  # two 32-gons of radius 1
boxes = []
for fc, u, n_ in zip(f, luv, fn_):
    kind = 0 if n_[2] > 0.5 * np.linalg.norm(n_) else 1 if n_[2] < -0.5 * np.linalg.norm(n_) else 2
    boxes.append((kind, np.min(u, 0), np.max(u, 0)))
for k1 in range(3):
    for k2 in range(k1 + 1, 3):
        lo1 = np.min([b[1] for b in boxes if b[0] == k1], 0)
        hi1 = np.max([b[2] for b in boxes if b[0] == k1], 0)
        lo2 = np.min([b[1] for b in boxes if b[0] == k2], 0)
        hi2 = np.max([b[2] for b in boxes if b[0] == k2], 0)
        assert (hi1 < lo2).any() or (hi2 < lo1).any(), (k1, k2)

# cap_uvs: the profile's shape, unflipped for the face order of cap_ends, beside the strip (u < 0), apart
prof = G.rounded_profile(0.012, 0.001, 2, 2)
caps = G3.cap_uvs(prof)
assert all(G3.uv_area(c) > 0 for c in caps) and all(x < 0 for c in caps for x, _ in c)
assert min(y for _, y in caps[1]) > max(y for _, y in caps[0])

# Garment.add turns a closed piece that faces inward outward and keeps its uvs unflipped; is_closed, volume
cube = [(x, y, z) for x in (0, 1) for y in (0, 1) for z in (0, 1)]
out = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
assert G3.is_closed(out) and math.isclose(G3.signed_volume(cube, out), 1.0)
inside = [fc[::-1] for fc in out]
sq = ((0, 0), (1, 0), (1, 1), (0, 1))
g = G3.Garment()
g.add(cube, inside, [sq] * 6, 0)
assert math.isclose(G3.signed_volume(g.v, g.f), 1.0) and all(G3.uv_area(u) > 0 for u in g.uv)
g.add(cube, out[:5], [sq] * 5, 0)  # open: left as it is
assert g.f[6:] == [tuple(8 + i for i in fc) for fc in out[:5]]

# a capped sweep is closed and consistently wound: every directed edge once. Garment.add makes it face outward
# whichever way the frame turns (here across x up runs along the path: the faces come out inward).
prof = G.circle(0.1, 6)
for sgn in (1, -1):
    sv, sf, suv = G.sweep(4, prof, lambda i, a, h: (sgn * a, h, 0.2 * i), along=[0.0, 0.2, 0.4, 0.6])
    sf = G3.cap_ends(sv, sf, len(prof), 4)
    directed = [(fc[k], fc[(k + 1) % len(fc)]) for fc in sf for k in range(len(fc))]
    assert len(set(directed)) == len(directed) and G3.is_closed(sf)
    g = G3.Garment()
    g.add(sv, sf, suv + G3.cap_uvs(prof), 0)
    assert G3.signed_volume(g.v, g.f) > 0 and all(G3.uv_area(u) > 0 for u in g.uv), sgn

# boundary_loops: a 3 x 3 grid of quads has one open loop of 12 vertices
grid = [(i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4) for i in range(3) for j in range(3)]
loops = G3.boundary_loops(grid)
assert len(loops) == 1 and len(loops[0]) == 12

# sink_seams: on a flat sheet in two regions only the inner seam vertices sink, along -normal
P = np.array([(x, y, 0.0) for y in range(3) for x in range(3)], float)
T = np.array([(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4), (3, 4, 7), (3, 7, 6), (4, 5, 8), (4, 8, 7)])
assert G3.sink_seams(P, T, [0, 0, 1, 1, 0, 0, 1, 1], 0.1) == 1
assert np.isclose(P[4, 2], -0.1) and np.allclose(np.delete(P, 4, 0)[:, 2], 0.0)

# chunk_ids: faces of rings past each 10 cm start a new chunk
assert G3.chunk_ids([0.0, 0.06, 0.12, 0.18], 2, 6, 0.1) == [0, 0, 0, 0, 1, 1]
assert G3.chunk_ids([0.0, 0.06], 2, 2, None) == [0, 0]

# squeeze_under: the flat underside of a 10 x 2 rectangle takes 0.15 of its length in v
prof = [(-5, 0), (5, 0), (5, 2), (-5, 2)]
out = G3.squeeze_under([((0, 0), (0, 10), (0, 12), (0, 22), (0, 24))], prof)
assert np.allclose([v for _, v in out[0]], [0, 1.5, 3.5, 13.5, 15.5]), out

# refine: long edges split on the chart, every triangle keeps its turn, the short ones stay


class Cyl(G3.Chart):  # a unit cylinder: Chart's ray, out and across without a body to cast on
    def __init__(self):
        self.axis = (0.0, 0.0)

    def point(self, th, z):
        return np.array([math.cos(th), math.sin(th), z])


n = 6
T, Z = np.meshgrid(np.radians(np.linspace(-30, 30, n)), np.linspace(0, 1, n))
T, Z = T.ravel(), Z.ravel()
f = np.array([t for i in range(n - 1) for j in range(n - 1)
              for t in ((i * n + j, i * n + j + 1, i * n + j + n + 1), (i * n + j, i * n + j + n + 1, i * n + j + n))])
h = np.where(Z < 0.5, 0.5, 0.05)
res = dict(v=np.c_[np.cos(T), np.sin(T), Z], f=f, h=h, th_z=np.c_[T, Z], region=np.zeros(len(f), int))
G3.refine(Cyl(), res, rounds=2)
vv, ff = res["v"], res["f"]
fn = np.cross(vv[ff[:, 1]] - vv[ff[:, 0]], vv[ff[:, 2]] - vv[ff[:, 0]])
assert ((fn[:, :2] * vv[ff].mean(1)[:, :2]).sum(1) > 0).all()
assert len(ff) > len(f) and np.allclose(np.hypot(vv[:, 0], vv[:, 1]), 1.0)
assert len(res["region"]) == len(ff)

# lip: the edge turned 1 mm out past the edge and 60 degrees toward the skin (here the chart's axis), on a cylinder
class Surf:
    chart = Cyl()

    def at(self, th, z):
        return self.chart.point(th, z)

    def normal(self, th, z):
        return np.array([math.cos(th), math.sin(th), 0.0])


path = [(t, 0.5) for t in np.linspace(-0.1, 0.1, 5)]
lv, lf, luv2, lch = G3.lip(Surf(), path, -1)
lv = np.array(lv)
r = np.hypot(lv[:, 0], lv[:, 1])
assert np.isclose(r.min(), 1 - 0.001 * math.sin(math.radians(60)), atol=1e-6), r.min()
assert np.isclose(lv[:, 2].min(), 0.5 - 0.001 * math.cos(math.radians(60)), atol=1e-6), lv[:, 2].min()
assert G3.is_closed(lf) and len(lch) == len(lf)
g = G3.Garment()
g.add(lv, lf, luv2, 0)
assert G3.signed_volume(g.v, g.f) > 0 and all(G3.uv_area(u) > 0 for u in g.uv)

# strip with scale: a 10 mm band on the cylinder, its edge on the path, narrowed to 4 mm at the middle point only
band = [(-0.005, 0.0), (0.005, 0.0), (0.005, 0.001), (-0.005, 0.001)]
sv, sf, suv, sch = G3.strip(Surf(), path, band, 0.005, 0.0, 1, scale=[1, 1, 0.4, 1, 1])
sz = np.array(sv)[:, 2].reshape(len(path), len(band))
assert np.allclose(sz[:, 0], 0.5) and np.allclose(sz.max(1), [0.51, 0.51, 0.504, 0.51, 0.51]), sz

# strip(metric=True) where the surface shrinks away from the path (3 mm of chart give ever less length): the walk
# goes on until it covers the band, so the edge lies 10 mm off the path on the surface (the z of the cylinder)
class Shrink(Surf):
    def at(self, th, z):
        return self.chart.point(th, 0.5 + 0.003 * math.asinh((z - 0.5) / 0.003))


mv = np.array(G3.strip(Shrink(), path, band, 0.005, 0.0, 1, metric=True)[0])[:, 2].reshape(len(path), len(band))
assert np.allclose(mv[:, 0], 0.5) and np.allclose(mv.max(1), 0.51, atol=2e-5), mv.max(1)

# bra.lift_dir: the weighted sum of the needed lifts, or the largest weighted one where opposed lifts cancel
assert np.allclose(bra.lift_dir(np.array([[0, 0, 0.002], [0, 0.001, 0.001]]), np.array([1.0, 0.5])),
                   np.array([0, 0.0005, 0.0025]) / np.linalg.norm([0, 0.0005, 0.0025]))
opp = bra.lift_dir(np.array([[0, 0, 0.001], [0, 0, 0.0], [0, 0, -0.001]]), np.array([0.5, 1.0, 0.5]))
assert np.all(np.isfinite(opp)) and np.allclose(np.abs(opp), [0, 0, 1]), opp
assert np.allclose(bra.lift_dir(np.array([[0, 0.001, 0], [0, -0.002, 0]]), np.array([1.0, 1.0])), [0, -1, 0])

# the bra layout: a closed outline, panels on each side of every seam
outline, lines, top, diag = bra.layout()
for a, b in zip(outline, outline[1:] + outline[:1]):
    assert np.allclose(a[-1], b[0]), (a[-1], b[0])
assert len(outline) == 12 and len(lines) == 6
assert bra.classify(0.0, 1.27, top, diag) == bra.GORE
assert bra.classify(30.0, 1.32, top, diag) == bra.UPPER_L
assert bra.classify(-30.0, 1.24, top, diag) == bra.LOWER_R
assert bra.classify(120.0, 1.25, top, diag) == bra.WING_L
assert bra.classify(-179.0, 1.25, top, diag) == bra.WING_R
# the top edge is mirrored, dips at the front centre and in the chart rises from the gore side to its peak by the
# ring's vertical line (chart 80-88 deg: the breast top recedes above the bust), just under the ring's lower bar
# (within 3 mm of it), then falls to the underarm
assert math.isclose(bra.z_top(33.0, top), bra.z_top(-33.0, top), abs_tol=1e-6)
ths = np.arange(8.0, 92.01, 0.5)
zt = np.array([bra.z_top(t, top) for t in ths])
peak = ths[np.argmax(zt)]
assert 80.0 <= peak <= 88.0 and np.all(np.diff(zt[ths <= peak]) >= -1e-6), peak
assert bra.z_ring() - bra.RING[1] / 2 - 0.003 < zt.max() < bra.z_ring() - bra.RING[1] / 2, zt.max()
assert zt.max() > bra.z_top(0.0, top) + 0.06, zt.max()
assert bra.z_top(95.0, top) < zt.max() - 0.06
# the inner cup stands well over 3f's at chart 30 deg (one rising curve, no shelf), the ring's height is one
# constant: at RING_RAISE_M 0 the top is task 3f's (TOP_3F)
assert bra.z_top(30.0, top) > bra.z_top(30.0, bra._cr(bra.TOP_3F, 0.001)) + 0.015, bra.z_top(30.0, top)
raise_kept = bra.RING_RAISE_M
bra.RING_RAISE_M = 0.0
try:
    top_3f = bra.top_curve()
    assert bra.z_ring() == bra.Z_RING_3F_M, "the ring height follows RING_RAISE_M when it changes"
finally:
    bra.RING_RAISE_M = raise_kept
for t in (0.0, 20.0, 50.5, 72.0, 140.0):
    assert math.isclose(bra.z_top(t, top_3f), bra.z_top(t, bra._cr(bra.TOP_3F, 0.001)), abs_tol=2e-4), t
assert math.isclose(bra.Z_RING_M, bra.Z_RING_3F_M + bra.RING_RAISE_M)
# strap_chord_deg: the front-view lean of 20 mm chords along a strap. Straight up (or leaning only in x, out of the
# front view) reads 0; a 2 mm sideways jog over 10 mm reads about atan(2 / 20) on the chords over it
up = [(0.0, 0.0, 0.001 * k) for k in range(81)]
assert bra.strap_chord_deg(up) < 1e-6 and bra.strap_chord_deg([(0.001 * k, 0.0, 0.001 * k) for k in range(81)]) < 1e-6
jog = [(0.0, 0.0, 0.001 * k) for k in range(51)] + [(0.0, 0.002, 0.06 + 0.001 * k) for k in range(21)]
assert 5.5 < bra.strap_chord_deg(jog) < 5.8 and bra.strap_chord_deg(jog) > bra.STRAP_CHORD_DEG, bra.strap_chord_deg(jog)
# cover_margin: the front view against 3c's cup top (COVER_3C: 3c's fabric edge only, never its ring and tab at |y|
# 0.04-0.06). Task 3f's top lay 5-23 mm lower; the 3g build's front view lies over it
assert all(abs(c[0]) <= 0.035 or abs(c[0]) >= 0.065 for c in bra.COVER_3C), bra.COVER_3C
y3f = [0.03, 0.04, 0.05, 0.06, 0.07, 0.08, 0.09]
assert bra.cover_margin(y3f, [1.3320, 1.3395, 1.3457, 1.3507, 1.3544, 1.3569, 1.3583]) < -0.02
assert bra.cover_margin(y3f, [1.3590, 1.3779, 1.3829, 1.3850, 1.3864, 1.3877, 1.3887]) > 0.0
assert math.isclose(bra.cover_margin([-c[0] for c in bra.COVER_3C], [c[1] for c in bra.COVER_3C]), 0.0, abs_tol=1e-9)

# front_shape: one curve rising to the ring passes; 3e's level shelf (a corner, then flat), 3c's inward peak and a
# kinked rise fail. Front view (y, z) of Eve's left cup top, the ring at y 0.097
yy = np.linspace(0.013, 0.13, 400)
ring_y = 0.097
u = (yy - 0.013) / (ring_y - 0.013)
curve = np.where(u <= 1, 1.3205 + 0.038 * (1 - (1 - u) ** 2), 1.3585 - 3.0 * (yy - ring_y) ** 2)
pk, dp, rise, turn = bra.front_shape(yy, curve, ring_y, 0.02)
assert abs(pk) <= bra.FRONT_PEAK_M and dp <= 1e-4 and rise >= bra.FRONT_RISE[1] and turn <= bra.FRONT_TURN_DEG, (
    pk, dp, rise, turn)
shelf = np.minimum(1.322 + 1.7 * np.clip(yy - 0.0184, 0, None), 1.355) + 0.02 * np.clip(yy - 0.04, 0, 0.057)
pk, dp, rise, turn = bra.front_shape(yy, shelf, ring_y, 0.02)
assert rise < bra.FRONT_RISE[1] and turn > bra.FRONT_TURN_DEG, (rise, turn)
inward = 1.32 + 0.062 * np.exp(-((yy - 0.055) / 0.025) ** 2)
pk, dp, rise, turn = bra.front_shape(yy, inward, ring_y, 0.02)
assert pk < -bra.FRONT_PEAK_M and dp > 0.01, (pk, dp)
kink = np.where(yy < 0.06, curve, curve + 0.012 * (yy - 0.06) / 0.04)
assert bra.front_shape(yy, kink, ring_y, 0.02)[3] > bra.FRONT_TURN_DEG
# top_front: the edge between the gore top and the side seam's top, y and z of its points
fy, fz = bra.top_front(Surf().at, top)
assert np.isclose(fy[0], math.sin(math.radians(bra.GORE_DEG[1])), atol=0.01) and np.all(np.diff(fy) > 0), fy[:3]
# th_at_y and edge_z on the unit cylinder: |y| = sin(th)
assert math.isclose(bra.th_at_y(Surf(), 0.7, 0.5), math.asin(0.7), abs_tol=1e-4)
assert math.isclose(bra.th_at_y(Surf(), -0.7, 0.5), -math.asin(0.7), abs_tol=1e-4)
assert math.isclose(bra.edge_z(Surf(), top, math.sin(math.radians(30.0))), bra.z_top(30.0, top), abs_tol=2e-5)

# ring_frame: the ring's up axis lies in its plane (across its normal), toward the given point
class Tilted(Surf):
    def normal(self, th, z):
        n = np.array([math.cos(th), math.sin(th), 0.8])
        return n / np.linalg.norm(n)


for sd in (1, -1):
    rc, rn, ru = bra.ring_frame(Tilted(), sd, (0.0, 0.0, 2.0))
    assert abs(ru @ rn) < 1e-9 and ru[2] > 0.5 and math.isclose(np.linalg.norm(ru), 1.0), (rn, ru)
    assert np.sign(rc[1]) == sd and math.isclose(rc[2], bra.z_ring() + bra.HW_GAP * rn[2])
    to = rc + np.array([-0.04, 0.0, 0.03])
    ru2 = bra.ring_frame(Tilted(), sd, to)[2]
    lay = (to - rc) - ((to - rc) @ rn) * rn
    assert np.allclose(ru2, lay / np.linalg.norm(lay)), (ru2, lay)

# strap_y: from the ring's |y| straight up to STRAP_Y_M at the shoulder top, then straight down the back to the end's
ring, end = (0.08, -0.097, 1.37), (-0.03, -0.099, 1.26)
assert math.isclose(bra.strap_y(1.37, ring, end, True), 0.097)
assert math.isclose(bra.strap_y(bra.STRAP_TOP_Z_M, ring, end, True), bra.STRAP_Y_M)
assert math.isclose(bra.strap_y(bra.STRAP_TOP_Z_M, ring, end, False), bra.STRAP_Y_M)
assert math.isclose(bra.strap_y(1.26, ring, end, False), 0.099)
ys = [bra.strap_y(z, ring, end, True) for z in np.linspace(1.37, bra.STRAP_TOP_Z_M, 8)]
assert np.all(np.diff(ys) >= 0) and math.degrees(math.atan2(ys[-1] - ys[0], bra.STRAP_TOP_Z_M - 1.37)) < 5.0

# wrap: the strap end runs from its tail behind (-n) round the underside of the bar to the front, r off the bar's
# axis, its normals pointing away from the bar; it ends where the strap starts (in front of the bar)
bar, n_, u_ = np.array([0.1, 0.1, 1.37]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0])
wp, wn = bra.wrap(bar, n_, u_, bra.WRAP_R, bra.WRAP_TAIL_M, 0.004)
assert np.allclose(wp[0], bar - n_ * bra.WRAP_R + u_ * bra.WRAP_TAIL_M) and np.allclose(wp[-1], bar + n_ * bra.WRAP_R)
arc = wp[np.isclose(np.linalg.norm(wp - bar, axis=1), bra.WRAP_R)]
assert len(arc) >= 7 and arc[:, 2].min() < bar[2] - bra.WRAP_R + 1e-9, "round the underside"
assert np.allclose(wn[-1], n_) and np.allclose(wn[0], -n_) and len(wn) == len(wp)
assert all(np.dot(q - bar, m) > 0 for q, m in zip(wp, wn) if np.linalg.norm(q - bar) < bra.WRAP_R + 1e-9)

# SphereChart: param() and out() are inverse, the crotch under centre is p = q = 0, +p is the front, +q Eve's left
sc = G3.SphereChart(None, (0.0, 0.0, 1.0), 0.1)
for pt in ((0.05, 0.02, 0.9), (-0.08, -0.03, 0.95), (0.0, 0.1, 1.05), (0.01, 0.0, 0.5)):
    d = np.subtract(pt, (0.0, 0.0, 1.0))
    assert np.allclose(sc.out(*sc.param(pt)), d / np.linalg.norm(d), atol=1e-9), pt
assert np.allclose(sc.param((0.0, 0.0, 0.5)), (0.0, 0.0))
assert sc.param((0.1, 0.0, 0.9))[0] > 0 and sc.param((0.0, 0.1, 0.9))[1] > 0
assert sc.period is None and sc.s_of(0.3, 0.1) == 0.3 and sc.th_of(0.3, 0.1) == 0.3

# bridge: a groove in a plane is lifted to the plane; on a dome nothing is lowered and its top is not lifted
n_g = 21
gx, gy = np.meshgrid(np.linspace(-1, 1, n_g), np.linspace(-1, 1, n_g))
gf = [(i * n_g + j, i * n_g + j + 1, (i + 1) * n_g + j + 1) for i in range(n_g - 1) for j in range(n_g - 1)]
gf += [(i * n_g + j, (i + 1) * n_g + j + 1, (i + 1) * n_g + j) for i in range(n_g - 1) for j in range(n_g - 1)]
rim = [k for k in range(n_g * n_g) if k // n_g in (0, n_g - 1) or k % n_g in (0, n_g - 1)]
up = np.tile([0.0, 0.0, 1.0], (n_g * n_g, 1))
gv = np.c_[gx.ravel(), gy.ravel(), np.where((np.abs(gx) < 0.25) & (np.abs(gy) < 0.8), -0.2, 0.0).ravel()]
lift = G3.bridge(gv, gf, rim, up, 2000)
assert np.all(lift >= 0) and np.all(lift[rim] == 0)
top = gv[:, 2] + lift
assert np.all(np.abs(top) < 0.02), (top.min(), top.max())
gv[:, 2] = 0.2 - 0.2 * (gv[:, 0] ** 2 + gv[:, 1] ** 2)
lift = G3.bridge(gv, gf, rim, up, 500)
assert np.all(lift >= 0) and lift[n_g * n_g // 2] == 0 and lift.max() < 1e-12

# smooth_normals: a plane keeps its normal; neighbours lists each edge both ways
assert np.allclose(G3.smooth_normals(np.c_[gx.ravel(), gy.ravel(), 0 * gx.ravel()], gf, 3), [0.0, 0.0, 1.0])
i_, j_ = G3.neighbours([(0, 1, 2)])
assert sorted(zip(i_.tolist(), j_.tolist())) == [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]

# stitch_rows: two rows in from each edge of a strip
assert np.allclose(G3.stitch_rows(0.015), [0.0045, 0.0029, -0.0029, -0.0045])

# bra.smooth_rings: a closed run of rings (here 2 points each) with a 1 mm zigzag comes out smoother along the run;
# a run on a circle (no wobble) keeps its place within 0.1 mm
k = np.arange(40)
circle = np.c_[0.05 * np.cos(k * math.pi / 20), 0.05 * np.sin(k * math.pi / 20), np.zeros(40)]
zig = circle + np.c_[np.zeros(40), np.zeros(40), 0.001 * (-1.0) ** k]
rings = np.repeat(zig, 2, axis=0) + np.tile([[0, 0, 0], [0, 0, 0.002]], (40, 1))
out = np.asarray(bra.smooth_rings(rings, 2)).reshape(-1, 2, 3)
assert np.abs(out[:, 0, 2]).max() < 0.0002, np.abs(out[:, 0, 2]).max()
assert np.allclose(out[:, 1, 2] - out[:, 0, 2], 0.002), "the section keeps its height"
still = np.asarray(bra.smooth_rings(np.repeat(circle, 2, axis=0), 2)).reshape(-1, 2, 3)
assert np.abs(np.linalg.norm(still[:, 0, :2], axis=1) - 0.05).max() < 1e-4

# bra.seat: binding rings along x (every 5 mm), underside flat at z 2 mm, the inner edge at +y, the top side +z. A sheet
# point over the underside goes to SEAT lift under it; one well under it stays; one past the ramp inside the inner
# edge stays; points past the outer tip tuck under it in their order, never past TUCK_M[0] inside its end
prof = bra.BIND_PROFILE
band = np.array([(0.005 * i, a, 0.002 + h) for i in range(-10, 11) for a, h in prof])
lift = 0.0001
pts = np.array([(0.001, 0.0, 0.0025), (0.001, 0.003, 0.0), (0.001, 0.0055 + bra.SEAT_RAMP_M + 0.001, 0.0025),
                (0.001, -0.0060, 0.0025), (0.001, -0.0070, 0.0025)])
mv = bra.seat(pts, band, prof, lift)
assert np.allclose(mv[0], (0.0, 0.0, -0.0005 - lift)), mv[0]
assert np.allclose(mv[1], 0.0) and np.allclose(mv[2], 0.0), mv[1:3]
tucked = pts[3:] + mv[3:]
assert np.all(tucked[:, 1] > -0.0055 + bra.TUCK_M[0] - 1e-9) and tucked[0, 1] > tucked[1, 1], tucked
assert np.allclose(tucked[:, 2], 0.002 - lift), tucked
# a point between the inner edge and the ramp's end moves part way
part = bra.seat(np.array([(0.001, 0.0055 + bra.SEAT_RAMP_M / 2, 0.0025)]), band, prof, lift)[0]
assert -0.0005 - lift < part[2] < 0.0, part
# a point half way between two rings, the second of which lies 20 mm off across (out of its range): the first ring's
# move is its whole move, not half of it
jog = np.array([(0.005 * i, a + (0.02 if i > 0 else 0.0), 0.002 + h) for i in range(-10, 11) for a, h in prof])
half = bra.seat(np.array([(0.0025, 0.0, 0.0025)]), jog, prof, lift)[0]
assert np.isclose(half[2], -0.0005 - lift), half

# the bra's top binding (R68): as wide as task 3c's ring by ring. top_keys finds the current top's peak under the ring
# and the end of its round into the armhole; top_width maps 3c's angles onto them: 12.9 mm at the gore, 3c's width at
# its own peak (th 41: 28.6 mm) at the current peak, 30.75 mm at most (on the rise), 3c's back width at the back,
# the same on Eve's right
top = bra.top_curve()
keys = bra.top_keys(top)
assert keys[0] == 0.0 and abs(keys[1] - 82.2) < 1.0 and 95.0 < keys[2] < 105.0 and keys[3] == 180.0, keys
assert math.isclose(bra.top_width(0.0, top), 0.01293) and math.isclose(bra.top_width(180.0, top), 0.01277)
assert abs(bra.top_width(keys[1], top) - 0.0286) < 0.0002, bra.top_width(keys[1], top)
ws = [bra.top_width(t, top) for t in np.arange(0.0, 180.0, 0.25)]
assert abs(max(ws) - 0.03075) < 5e-5 and min(ws) >= 0.0119 and bra.top_width(-60.0, top) == bra.top_width(60.0, top)
assert 0.019 < bra.top_width(bra.STRAP_DEG + 22.5, top) < 0.022  # under the ring (th 84.5): about 20 mm
# strip with an offset and a scale per path point (bra.binding's width): the band's outer edge stays 0.5 mm past the
# path where it is 10 or 25 mm wide
tip, wide = 0.0005, np.array([0.010, 0.010, 0.025, 0.010, 0.010])
sc, wpath = wide / 0.010, [(t, 0.5) for t in np.linspace(-0.1, 0.1, 5)]
wband = [(-0.005, 0.0), (0.005, 0.0), (0.005, 0.001), (-0.005, 0.001)]
wv = np.array(G3.strip(Surf(), wpath, wband, 0.005 - tip / sc, 0.0, 1, scale=sc)[0])[:, 2].reshape(5, len(wband))
assert np.allclose(wv.min(1), 0.5 - tip) and np.allclose(wv.max(1) - wv.min(1), wide), (wv.min(1), wv.max(1))
assert bra.TOP_STEP_M <= 0.004

# strip(fan): a 15 mm band on the inside of a 90 degree bend of 6 mm radius folds (its far tips step back); fanned,
# every far tip steps on at least fan of the path's step, the path edge stays and each ring keeps its 15 mm
cx, cz, rb = 0.0, 0.5, 0.006
arc = [(cx + rb * math.sin(t), cz + rb * math.cos(t)) for t in np.linspace(0, math.pi / 2, 6)]
bend = [(cx - 0.002 * k, cz + rb) for k in range(15, 0, -1)] + arc + [(cx + rb, cz - 0.002 * k) for k in range(1, 16)]
fband = [(0.0, 0.0), (0.015, 0.0), (0.015, 0.001), (0.0, 0.001)]


def toward(at, perp):  # the side of the bend's centre
    return float(np.dot(perp, (cx - at[0], cz - at[1]))) >= 0 if math.hypot(at[0] - cx, at[1] - cz) < rb + 1e-9 \
        else (perp[1] < 0 if at[1] > cz else perp[0] < 0)


def tips_of(fan):
    r = np.array(G3.strip(Surf(), bend, fband, 0.0, 0.0, toward, metric=True, fan=fan)[0]).reshape(len(bend), 4, 3)
    return r[:, 0], r[:, 1]


e0, t0 = tips_of(None)
e1, t1 = tips_of(0.3)
assert G3.fan_ratio(e0, t0, False).min() < 0, G3.fan_ratio(e0, t0, False).min()
assert G3.fan_ratio(e1, t1, False)[:-1].min() >= 0.3 and np.allclose(e1, e0)
assert np.allclose(np.linalg.norm(t1 - e1, axis=1), 0.015, atol=3e-4), np.linalg.norm(t1 - e1, axis=1)
assert np.allclose(t1[0], t0[0]) and np.allclose(t1[-3:], t0[-3:])  # past FAN_REACH the rings stay square
# metric_v: each corner's v times its ring's scale (corners 0 and 3 on a ring, 1 and 2 on the next); tip_distance:
# on the top side the distance from the nearer tip, scaled per ring, -1 off it
mv = G3.metric_v([((0, 1.0), (1, 1.0), (1, 2.0), (0, 2.0))] * 4 + [((1, 1.0), (2, 1.0), (2, 2.0), (1, 2.0))] * 4,
                 4, [1.0, 2.0], True)
assert mv[0] == ((0, 1.0), (1, 2.0), (1, 4.0), (0, 2.0)) and mv[4] == ((1, 2.0), (2, 1.0), (2, 2.0), (1, 4.0)), mv
td = G3.tip_distance([(-0.006, 0.0), (0.006, 0.0), (0.006, 0.001), (0.0, 0.001), (-0.006, 0.001)], [1.0, 2.0],
                     False, 5)
assert td[0] == (-1.0,) * 4 and np.allclose(td[2], (0.0, 0.0, 0.012, 0.006))
assert np.allclose(td[3], (0.006, 0.012, 0, 0))
# Garment.add keeps a strip's tip distances on its own faces, reversed with the corners when it turns the piece
gt = G3.Garment()
gt.add([(0, 0, 0)] * 3, [(0, 1, 2)], [((0, 0), (1, 0), (0, 1))], 0)
gt.add(lv, lf, luv2, 0, row=[(float(k), 0.0, 0.0, 1.0)[:len(fc)] for k, fc in enumerate(lf)])
assert set(gt.row) == set(range(1, len(lf) + 1)) and gt.row[1] == (0.0, 0.0, 0.0, 1.0)[:len(lf[0])]
gr = G3.Garment()
gr.add([tuple(p) for p in lv], [tuple(fc[::-1]) for fc in lf], luv2, 0, row=[(1.0, 2.0, 3.0, 4.0)] * len(lf))
assert gr.row[0] == (4.0, 3.0, 2.0, 1.0)
# bra.limit_steps: a 7 mm step between two rings spreads to TOP_W_STEP_M at most per ring, the sum kept
lw = bra.limit_steps([0.020, 0.020, 0.0284, 0.021, 0.020, 0.020], bra.TOP_W_STEP_M)
assert np.abs(np.diff(np.r_[lw, lw[0]])).max() <= bra.TOP_W_STEP_M + 1e-12 and math.isclose(lw.sum(), 0.1294)

# bra.roll_angles / fair_roll: a band round a circle (radius 50 mm, across radial, flat) has one ring rolled 30 deg
# about its inner edge: fair_roll spreads it (no neighbour pair rolls 10 deg apart) and keeps the inner edges; the
# band without the roll stays as it is
inner, outer = int(np.argmax([a for a, _ in prof])), int(np.argmin([a for a, _ in prof]))
ang = np.arange(60) * 2 * math.pi / 60
rad = np.c_[np.cos(ang), np.sin(ang), 0 * ang]
flat = np.array([0.05 * rad[i] + rad[i] * a + np.array([0, 0, h]) for i in range(60) for a, h in prof])
t, roll = bra.roll_angles(flat, len(prof), inner, outer)
assert np.allclose(roll, roll[0], atol=1e-9) and len(roll) == 61, roll
same = np.asarray(bra.fair_roll(flat, len(prof), inner, outer)[0])
assert np.allclose(same, flat, atol=1e-9)
r = flat.reshape(60, -1, 3).copy()
axis = (r[20, inner].copy(), t[20])
r[20] = np.asarray(bra.rotate_rings(r[20], len(prof), [axis], [math.radians(30)])).reshape(-1, 3)
faired, roll_axes, rolls = bra.fair_roll(r.reshape(-1, 3), len(prof), inner, outer)
faired = np.asarray(faired).reshape(60, -1, 3)
_, roll2 = bra.roll_angles(faired.reshape(-1, 3), len(prof), inner, outer)
assert np.abs(np.diff(roll2)).max() < math.radians(10), np.degrees(np.abs(np.diff(roll2)).max())
assert np.allclose(faired[:, inner], r[:, inner], atol=1e-9)
# fair_roll also returns its turns: the piping (here one point 0.32 mm past the outer tip of each ring, turned with
# ring 20) turned by them stays on the faired band's outer tip, as it was on the twisted one (pipe_seat_mm)
pipe = r[:, outer] + 0.00032 * (r[:, outer] - r[:, inner]) / np.linalg.norm(r[:, outer] - r[:, inner], axis=1)[:, None]
assert bra.pipe_seat_mm(r.reshape(-1, 3), pipe, len(prof), outer, 1, 0.00032) < 1e-6
assert abs(bra.pipe_seat_mm(r.reshape(-1, 3), pipe, len(prof), outer, 1, 0.00012) - 0.2) < 1e-6
carried = np.asarray(bra.rotate_rings(pipe, 1, roll_axes, rolls))
assert bra.pipe_seat_mm(faired.reshape(-1, 3), carried, len(prof), outer, 1, 0.00032) < 1e-6
assert bra.pipe_seat_mm(faired.reshape(-1, 3), pipe, len(prof), outer, 1, 0.00032) > 0.7, "the left-behind piping"

assert 0.0 < bra.SEAT_LIFT_M < bra.BIND_LIFT

# bra.spread: one ring's need on a closed run of 40 reaches reach rings each way at (nearly) its full value, then
# fades; far rings keep 0. The run is closed: a need at ring 0 reaches the last rings too
x = np.zeros(40)
x[0] = 4.0
sp = bra.spread(x, 6)
assert np.all(sp[[0, 1, 2, 38, 39]] > 3.9) and sp[3] > 2.0, sp
assert np.allclose(sp[13:28], 0.0) and np.all(sp >= 0.0) and sp.max() <= 4.0 + 1e-12, sp
assert np.allclose(bra.spread(np.full(40, 2.5), 6), 2.5)
# R69: the piping's spread (PIPE_SPREAD rings, task 3h: 6) holds a 15-ring hidden run's need to its last ring and
# slopes about half as much ring to ring as 3h's
run = np.zeros(80)
run[:15] = 4.0
sl, s6 = bra.spread(run, bra.PIPE_SPREAD), bra.spread(run, 6)
assert np.all(sl[:15] > 4.0 - 1e-2), sl[:15]
assert np.max(np.abs(np.diff(sl))) < 0.6 * np.max(np.abs(np.diff(s6))), "a longer spread slopes less"
assert bra.PIPE_SPREAD == 12

# bra.pipe_slope_mm: rings 2 mm apart round a closed run, the piping 1 mm further across at one ring: 5 mm per 10 mm
mid = np.c_[np.arange(40) * 0.002, np.zeros(40), np.zeros(40)]
across = np.full(40, 0.003)
across[20] = 0.004
assert bra.pipe_slope_mm(across, mid) == 5.0, bra.pipe_slope_mm(across, mid)
assert bra.pipe_slope_mm(np.full(40, 0.003), mid) == 0.0
assert bra.PIPE_SLOPE_MM == 1.5
assert bra.PIPE_IN_MAX_M <= bra.BIND_W / 2 and bra.PIPE_VIEW_DEG > 0, (bra.PIPE_IN_MAX_M, bra.PIPE_VIEW_DEG)

# bra.twist_deg: the flat band round the circle does not twist; rolled 1 degree more at each ring (5.2 mm apart) about
# its inner edge (up to 30, then back) it twists about 2 degrees over 10 mm (the first ring 10 mm or more on: 2 rings)
assert bra.twist_deg(flat, len(prof), inner, outer) < 1e-3
r = flat.reshape(60, -1, 3).copy()
rolled = np.asarray(bra.rotate_rings(flat, len(prof), [(r[i, inner].copy(), t[i]) for i in range(60)],
                                     np.radians(np.minimum(np.arange(60), 60 - np.arange(60))))).reshape(-1, 3)
tw = bra.twist_deg(rolled, len(prof), inner, outer)
assert 1.9 < tw < 2.4, tw  # the rolls turn about each ring's own tangent, the measure about their mean
assert bra.TWIST_MAX_DEG == 15.0 and bra.TWIST_SPAN_M == 0.010

print("closet_garment3d_test: PASS")
