#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/garment.py texture helpers (raster, dilate, height_normal, rnm, dx and from_dx) and the bake
helpers of tools/closet/garment_tex.py (srgb, sample, combine_normals).

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_garment_tex_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from garment import dilate, dx, from_dx, height_normal, raster, rnm  # noqa: E402
import garment_tex  # noqa: E402

# two triangles split a 8 x 8 square along its diagonal: every texel belongs to one of them
face, bary = raster([[(0, 0), (8, 0), (8, 8)], [(0, 0), (8, 8), (0, 8)]], 8)
assert (face >= 0).all() and set(np.unique(face)) == {0, 1}
assert face[0, 7] == 0 and face[7, 0] == 1, "row 0 is the bottom (y up)"
assert np.allclose(bary.sum(-1), 1.0)
# the barycentric weights rebuild the texel centre
c = np.array([[0, 0], [8, 0], [8, 8]], float)
p = (bary[0, 7][:, None] * c).sum(0)
assert np.allclose(p, (7.5, 0.5)), p
# a texel outside every triangle stays empty
face2, _ = raster([[(0, 0), (4, 0), (0, 4)]], 8)
assert face2[7, 7] == -1 and face2[0, 0] == 0

# dilate fills the empty texels next to the filled ones, and only those
img = np.zeros((5, 5))
img[2, 2] = 1.0
grown = dilate(img, img > 0, 1)
assert grown[2, 3] == 1.0 and grown[1, 2] == 1.0 and grown[0, 0] == 0.0

# height_normal: a ramp rising along +u tilts the normal to -u. A 45 degree ramp gives x = -z
h = np.tile(np.arange(16, dtype=float), (16, 1)) / 4.0  # 1 unit per 4 texels
n = height_normal(h, 4.0)
assert np.allclose(n[8, 8], (-1 / np.sqrt(2), 0, 1 / np.sqrt(2))), n[8, 8]
# rows run bottom up: a height rising with the row index tilts the normal to -v
nv = height_normal(h.T.copy(), 4.0)
assert nv[8, 8, 1] < -0.7

# rnm: a flat detail keeps the base; a flat base gives the detail
base = np.array([[[0.3, -0.2, np.sqrt(1 - 0.13)]]])
flat = np.array([[[0.0, 0.0, 1.0]]])
assert np.allclose(rnm(base, flat), base) and np.allclose(rnm(flat, base), base)

# dx flips green: +v becomes a dark green. from_dx reads it back
up = np.array([[[0.0, 1.0, 0.0]]])
assert dx(up)[0, 0, 1] == 0.0
assert np.allclose(from_dx(dx(base)), base, atol=1e-6)
# srgb clamps to 0..1
assert np.allclose(garment_tex.srgb([0.0, 1.0, 2.0]), [0.0, 1.0, 1.0])

# sample: bilinear and tiling. Texel centres give their own value, the middle between texels the mean, a whole
# tile further on the same value.
tile = np.array([[0.0, 1.0], [2.0, 3.0]])  # rows bottom up
assert np.isclose(garment_tex.sample(tile, np.array([0.25]), np.array([0.25]))[0], 0.0)
assert np.isclose(garment_tex.sample(tile, np.array([0.75]), np.array([0.75]))[0], 3.0)
assert np.isclose(garment_tex.sample(tile, np.array([0.5]), np.array([0.25]))[0], 0.5)
assert np.isclose(garment_tex.sample(tile, np.array([3.25]), np.array([-0.75]))[0], 0.0)
rgb = np.dstack([tile, tile, tile])
assert np.allclose(garment_tex.sample(rgb, np.array([0.5]), np.array([0.5]))[0], 1.5)

# combine_normals: the relief (stitches, logo: already in the packed uv) is never turned with the island. A flat
# fabric on an island turned 90 degrees keeps the relief as it is. The fabric tilt turns: +u becomes +v.
relief = np.array([[[0.4, 0.0, np.sqrt(1 - 0.16)]]])
c90, s90 = np.zeros((1, 1)), np.ones((1, 1))
assert np.allclose(garment_tex.combine_normals(flat, c90, s90, relief), relief)
tilt = np.array([[[0.4, 0.0, np.sqrt(1 - 0.16)]]])
assert np.allclose(garment_tex.combine_normals(tilt, c90, s90, flat), [[[0.0, 0.4, np.sqrt(1 - 0.16)]]])
# spec: gold edge wear 0.15-0.25 in roughness, logo about 10 % colour contrast
# prefilter: a weave of single-texel stripes averaged to half its texels is flat (no alias); the mean and the
# tiling stay; a tile at or under the size comes back unchanged; a 3:2 reduction keeps each output texel the mean
stripes = np.tile(np.array([0.0, 1.0] * 8), (16, 1))[..., None] * np.ones(3)
half = garment_tex.prefilter(stripes, 8)
assert half.shape == (8, 8, 3) and np.allclose(half, 0.5), half[..., 0]
assert garment_tex.prefilter(stripes, 16) is stripes and garment_tex.prefilter(stripes, 32) is stripes
ramp = np.tile(np.arange(6, dtype=float), (6, 1))
third = garment_tex.prefilter(ramp, 4)
assert np.allclose(third[0], [1 / 3, 5 / 3, 10 / 3, 14 / 3]) and np.isclose(third.mean(), ramp.mean()), third[0]
# jacobians: the step in uv_local per step in the packed uv, per triangle (a turned, scaled triangle; a flat one 0)
jac = garment_tex.jacobians([[(0, 0), (1, 0), (0, 1)], [(0, 0), (1, 0), (2, 0)]],
                            [[(0, 0), (0, 2), (-3, 0)], [(0, 0), (1, 0), (2, 0)]])
assert np.allclose(jac[0], [[0, -3], [2, 0]]) and np.allclose(jac[1], 0.0), jac
# footprint_sample (R67): a texel that spans two stripes of the scan along x is their mean (no alias), across the
# stripes it keeps them (no blur); with no footprint it is the bilinear sample; k 1 is the sample at the centre
st = np.tile(np.array([0.0, 1.0] * 4), (8, 1))  # 8 x 8, stripes one texel wide along x
xs, ys = (np.arange(4) * 2 + 0.5) / 8, np.full(4, 0.3)
wide = np.tile(np.array([[2 / 8, 0.0], [0.0, 0.0]]), (4, 1, 1))  # two scan texels along x per bake texel
got = garment_tex.footprint_sample([st], xs, ys, wide, 4)[0]
assert np.allclose(got, 0.5), got
assert np.allclose(garment_tex.sample(st, xs, ys), 0.0)
along = np.tile(np.array([[0.0, 0.0], [0.0, 2 / 8]]), (4, 1, 1))
assert np.allclose(garment_tex.footprint_sample([st], xs + 1 / 8, ys, along, 4)[0], 1.0)
assert np.allclose(garment_tex.footprint_sample([st], xs, ys, np.zeros((4, 2, 2)), 3)[0], 0.0)
assert np.allclose(garment_tex.footprint_sample([st], xs, ys, wide, 1)[0], 0.0)
# filtered: one prefilter per (scan, size) while the same maps come in; new maps are filtered again
maps = [stripes, stripes[..., 0]]
f1 = garment_tex.filtered("t", maps, 8)
assert garment_tex.filtered("t", maps, 8) is f1 and np.allclose(f1[0], 0.5)
assert garment_tex.filtered("t", [stripes, stripes[..., 0]], 8) is not f1
assert 2 <= garment_tex.SS <= 8
assert 0.15 <= garment_tex.WEAR_ROUGH <= 0.25 and abs(garment_tex.LOGO_TINT - 0.10) < 0.02
# tip_rows_on: a widened band's rows lie 3 and 4.6 mm from its nearer tip wherever it is wide, only on the faces that
# carry tip distances
td = np.array([0.003, 0.0046, 0.0038, 0.003, 0.010])
on = garment_tex.tip_rows_on(td, np.array([True, True, True, False, True]), [0.003, 0.0046])
assert on.tolist() == [True, True, False, False, False], on
print("closet_garment_tex_test ok")
