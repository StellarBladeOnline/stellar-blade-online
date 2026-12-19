#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bake.py stomach smooth: the bump below the navel goes, the navel and the skin round it stay.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_bake_stomach_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from bake import STOMACH_BUMP_MAX_MM, smooth_stomach, stomach_bump_mm, stomach_core_distance  # noqa: E402
import bake  # noqa: E402

# a front sheet like the body's stomach (world metres: +X front, Y lateral, Z up): round across, an S up the front
ys, zs = np.linspace(-0.09, 0.09, 91), np.linspace(1.00, 1.22, 111)
Y, Z = np.meshgrid(ys, zs, indexing="ij")
base = 0.075 - 2.5 * Y * Y + 0.12 * (Z - 1.11) + 2.0 * (Z - 1.11) ** 3
bump = 0.004 * np.exp(-(Y / 0.012) ** 2 - ((Z - 1.108) / 0.010) ** 2)  # 4 mm, like the strip under PFR's navel
navel = -0.005 * np.exp(-(Y * Y + (Z - 1.126) ** 2) / 0.003 ** 2)


def sheet(x):
    co = np.c_[x.ravel(), Y.ravel(), Z.ravel()]
    back = co * [-1, 1, 1] - [0.05, 0, 0]  # the back of the body: never moves
    n, (a, b) = len(co), Y.shape
    ids = np.arange(a * b).reshape(a, b)
    q = np.c_[ids[:-1, :-1].ravel(), ids[1:, :-1].ravel(), ids[1:, 1:].ravel(), ids[:-1, 1:].ravel()]
    tris = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return np.r_[co, back], np.r_[tris, tris + n]


smooth, tris = sheet(base + navel)
bumped, _ = sheet(base + navel + bump)

assert stomach_bump_mm(smooth, tris) < 0.1, stomach_bump_mm(smooth, tris)
assert stomach_bump_mm(bumped, tris) > STOMACH_BUMP_MAX_MM, stomach_bump_mm(bumped, tris)  # the old body fails

out = smooth_stomach(bumped)
move = out - bumped
assert stomach_bump_mm(out, tris) <= STOMACH_BUMP_MAX_MM, stomach_bump_mm(out, tris)
assert (move[:, 1:] == 0).all() and (move[:, 0] <= 0).all()  # straight back into the body, never out
far = stomach_core_distance(bumped[:, 1], bumped[:, 2]) >= bake.STOMACH_FALL_M
assert (move[far] == 0).all() and (move[bumped[:, 0] < 0] == 0).all()  # outside the falloff and the back stay
# the navel keeps its depth (pit against the rim 6-8 mm round it) and its shape: the bump-free navel's slope up the
# front stays within 0.07. Moving the lip alone onto the fair surface gives 0.10 (the lit rim under the hole)
half = len(out) // 2
r = np.hypot(bumped[:half, 1], bumped[:half, 2] - 1.126)
pit, ring = np.argmin(r), (r > 0.006) & (r < 0.008)
depth = [p[:half, 0][ring].mean() - p[pit, 0] for p in (out, smooth)]
assert abs(depth[0] - depth[1]) < 0.00005, depth
slope = [np.gradient(p[:half, 0].reshape(Y.shape), zs, axis=1) for p in (out, smooth)]
navel_slope_err = np.abs(slope[0] - slope[1]).ravel()[r < 0.008].max()
assert navel_slope_err < 0.07, navel_slope_err
err = np.abs(out - smooth)[:len(out) // 2, 0].max()
assert err < 0.0007, err  # the bump is gone and the stomach round it comes back
assert np.abs(smooth_stomach(smooth) - smooth).max() < 0.0001  # a fair stomach hardly moves

print("closet_bake_stomach_test ok")
