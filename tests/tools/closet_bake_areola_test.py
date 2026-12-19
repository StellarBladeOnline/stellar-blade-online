#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bake.py areola flatten: the cone round the nipple goes, the nipple keeps its shape and height.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_bake_areola_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from bake import (AREOLA_DOME_MAX_MM, AREOLA_FIT_M, NIPPLE_DROP_TOL_MM, NIPPLE_KEEP_MM, NIPPLE_SOFT_M,  # noqa: E402
                  areola_frame, areola_numbers, flatten_areola, nipple_base)

# a breast like PFR's round one nipple (world metres): its axis points out, up and to the side like the body's.
# In the plane across the axis: a round breast (radius 90 mm), a cone 5 mm high at the axis falling to 0 at 26 mm
# (0.28 mm per mm at the nipple base) and a nipple 3.6 mm high on it, 6.5 mm round.
axis = np.array([0.84, 0.45, 0.30])
axis /= np.linalg.norm(axis)
centre = np.array([0.16, 0.10, 1.31])
e1 = np.cross(axis, (0.0, 0.0, 1.0))
e1 /= np.linalg.norm(e1)
e2 = np.cross(axis, e1)
r, a = np.meshgrid(np.arange(0.0, 0.050, 0.0005), np.linspace(0, 2 * np.pi, 72, endpoint=False), indexing="ij")
r, a = r.ravel(), a.ravel()
x, y = r * np.cos(a), r * np.sin(a)
fair = -(x * x + y * y) / (2 * 0.09) + 0.03 * x
cone = 0.005 * np.clip(1 - r / 0.026, 0, 1) ** 2
nip = 0.0036 * np.clip(1 - (r / 0.0065) ** 2, 0, 1) ** 2


def body(h):
    front = centre + np.outer(x, e1) + np.outer(y, e2) + np.outer(h, axis)
    return np.r_[front, front - np.outer(np.full(len(h), 0.1), axis)]  # the back of the body: never moves


coned, smooth = body(fair + cone + nip), body(fair + nip)
before, after_ = areola_numbers(coned, centre, axis), areola_numbers(smooth, centre, axis)
assert before[0] > AREOLA_DOME_MAX_MM, before  # the old body fails: the cone stands over the fair surface
assert after_[0] < 0.05, after_

out, nipple = flatten_areola(coned, centre, axis)
move = coned - out
n = len(x)
along = move @ axis
assert np.abs(move - np.outer(along, axis)).max() < 1e-12 and (along >= 0).all()  # only down the axis
assert (along[n:] == 0).all() and (along[:n][r >= AREOLA_FIT_M[0]] == 0).all()  # the back and the skin past it stay
dome, height, _, _ = areola_numbers(out, centre, axis)
assert dome <= AREOLA_DOME_MAX_MM, dome
# the tip: by the cone's base
assert along[before[2]] <= (before[3] + NIPPLE_DROP_TOL_MM) / 1000, (along[before[2]], before[3])
assert abs(height - before[1]) <= NIPPLE_KEEP_MM, (height, before[1])
# the nipple moves down whole (the spread of its move) by the cone's height at its base (r 6.5-8 mm).
# The skin past its fillet lies on the fair surface.
bx, by, _, bd, bfront, bnip = areola_frame(coned, centre, axis)
over = (bd - nipple_base(bx, by, bd, bfront, bnip)[1])[:n]  # the nipple's height over the skin round it
top = nipple[:n] & (over > NIPPLE_SOFT_M[1] + 0.0003)
assert np.ptp(along[:n][top]) < 0.00005, np.ptp(along[:n][top])
# its foot eases into the skin over 1-2 mm of its height (NIPPLE_SOFT_M): a fillet fills the corner, so the foot
# 0.1-0.4 mm up the nipple moves less than its top (no crease rings it)
assert 0.001 <= sum(NIPPLE_SOFT_M) <= 0.002, NIPPLE_SOFT_M
foot = (over > 0.0001) & (over < 0.0004) & (r < 0.008)
assert foot.sum() > 0 and along[:n][foot].max() < along[:n][top].min() - 0.00002, (along[:n][foot].max(),
                                                                                    along[:n][top].min())
assert 0.005 * (1 - 0.008 / 0.026) ** 2 < along[0] < 0.005 * (1 - 0.0065 / 0.026) ** 2, along[0]
err = np.abs((out - smooth)[:n] @ axis)
assert err[(r > 0.009) & (r < AREOLA_FIT_M[0] - 0.004)].max() < 0.00005, err[r > 0.009].max()
# no step and no crater round the nipple: along every spoke the skin falls from the tip to the fair surface
h = ((out - centre) @ axis)[:n] - fair
spokes = h.reshape(-1, 72)
assert (np.diff(spokes[:40], axis=0) <= 1e-9).all()
assert spokes[18:].min() > -0.00002, spokes[18:].min()  # past the fillet (9 mm) nothing sinks under the breast
# a breast with no cone keeps its nipple where it is
same = np.abs(flatten_areola(smooth, centre, axis)[0] - smooth).max()
assert same < 0.0001, same
print("closet_bake_areola_test ok")
