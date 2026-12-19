#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bra.py nipple bridge: the bra's field bridges the whole areola cone (Chart.smooth_spot on SPOT_FIT),
so no edge of the cone stays in the sheet. bra.sheet_disc_mm sees the cone and passes the bridge.

Run it in Blender:
"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python-exit-code 1
-P tests/tools/closet_bra_spot_test.py
"""
import os
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import bra  # noqa: E402
import garment3d as G3  # noqa: E402

# a breast round the chart axis (0, 0): a round cap (radius 90 mm) on a cylinder 120 mm round, its top at th 0 and
# z Z0. On it PFR's areola: a cone 5 mm high falling to 0 at 26 mm and a nipple 3.6 mm high, 6.5 mm round.
R0, Z0 = 0.12, 1.30


def fair(th, z):
    return R0 - ((R0 * th) ** 2 + (z - Z0) ** 2) / (2 * 0.09)


def body(th, z):
    rr = np.hypot(R0 * th, z - Z0)
    cone = 0.005 * np.clip(1 - rr / 0.026, 0, None) ** 2
    nip = 0.0036 * np.clip(1 - (rr / 0.0065) ** 2, 0, None) ** 2
    return fair(th, z) + cone + nip


ths_m = np.linspace(-0.7, 0.7, 561)
zs_m = np.linspace(Z0 - 0.08, Z0 + 0.08, 321)
T, Z = np.meshgrid(ths_m, zs_m)
Rm = body(T, Z)
verts = np.dstack([Rm * np.cos(T), Rm * np.sin(T), Z]).reshape(-1, 3)
n = len(ths_m)
quads = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(len(zs_m) - 1)
         for j in range(n - 1)]
tree = BVHTree.FromPolygons([Vector(p) for p in verts], quads)

chart = G3.Chart(tree, (0.0, 0.0), np.radians(np.arange(-35.0, 35.01, 0.5)), np.arange(Z0 - 0.06, Z0 + 0.0601, 0.001))
tip = np.array([body(0.0, Z0), 0.0, Z0])
axis = (1.0, 0.0, 0.0)
cells = np.linalg.norm(chart.points() - tip, axis=2)
fair_r = fair(np.repeat(chart.ths[None, :], len(chart.zs), 0), np.repeat(chart.zs[:, None], len(chart.ths), 1))
zone = (cells >= bra.SPOT_DISC_M[0]) & (cells < bra.SPOT_DISC_M[1])

raw = bra.sheet_disc_mm(chart.points().reshape(-1, 3), tip, axis)
assert raw > 1.0, raw  # the cone stands 1.9 mm at 10 mm from the axis: the measure sees it

assert bra.SPOT_FIT[0] >= 0.026 + 0.005, bra.SPOT_FIT  # the fit ring lies 5 mm past the cone's edge
before = chart.r.copy()
chart.smooth_spot(tip, *bra.SPOT_FIT)
over = (chart.r - fair_r)[zone] * 1000
assert over.max() < bra.SPOT_DISC_MAX_MM, ("the bridge keeps the cone's edge", over.max())
assert over.min() > -bra.SPOT_DISC_MAX_MM, ("the bridge sinks under the fair breast", over.min())
outer = cells >= bra.SPOT_FIT[0]
assert np.array_equal(chart.r[outer], before[outer]), "cells on the ring and past it keep the body"
disc = bra.sheet_disc_mm(chart.points().reshape(-1, 3), tip, axis)
assert disc < bra.SPOT_DISC_MAX_MM, disc

print("closet_bra_spot_test ok", round(raw, 3), round(float(over.max()), 3), round(float(over.min()), 3), round(disc, 3))
