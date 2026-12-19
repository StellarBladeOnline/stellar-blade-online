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
# no UV face is mirrored: the planar uvs of the faces turned away from the axis (the back) are flipped in u.
# The upright wall faces project to a line (area 0).
assert all(sum(u[k][0] * u[(k + 1) % len(u)][1] - u[(k + 1) % len(u)][0] * u[k][1] for k in range(len(u))) > -1e-12
           for u in luv)

# chunk_ids: faces of rings past each 10 cm start a new chunk
assert G3.chunk_ids([0.0, 0.06, 0.12, 0.18], 2, 6, 0.1) == [0, 0, 0, 0, 1, 1]
assert G3.chunk_ids([0.0, 0.06], 2, 2, None) == [0, 0]

# squeeze_under: the flat underside of a 10 x 2 rectangle takes 0.15 of its length in v
prof = [(-5, 0), (5, 0), (5, 2), (-5, 2)]
out = G3.squeeze_under([((0, 0), (0, 10), (0, 12), (0, 22), (0, 24))], prof)
assert np.allclose([v for _, v in out[0]], [0, 1.5, 3.5, 13.5, 15.5]), out

# refine: long edges split on the chart, every triangle keeps its turn, the short ones stay


class Cyl:
    axis = (0.0, 0.0)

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
# the top edge is mirrored, peaks over the cups and dips at the front centre
assert math.isclose(bra.z_top(33.0, top), bra.z_top(-33.0, top), abs_tol=1e-6)
assert bra.z_top(40.0, top) > bra.z_top(0.0, top) + 0.05

print("closet_garment3d_test: PASS")
