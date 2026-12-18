#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/cover.py helpers: sides, smoothing, and the soft crease that replaces the vulva."""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from cover import (crease_window, envelope, from_spoke, groove_depth, groove_sigma, side_of, smooth_cap,  # noqa: E402
                   smooth_rows, smooth_target,
                   smoothstep, spoke)

# lateral coordinate in metres: Blender world Y of the imported body, + is Eve's left (Bip001-L-* bones)
assert side_of(-0.08) == "R"
assert side_of(0.08) == "L"
assert side_of(0.002) == "C"
assert side_of(-0.0049) == "C"
assert side_of(0.005) == "L"

t = smooth_target((9.0, 9.0, 9.0), [(0.0, 0.0, 0.0), (2.0, 0.0, 4.0), (0.0, 2.0, 0.0), (2.0, 2.0, -4.0)])
assert t == (1.0, 1.0, 0.0), t

assert smoothstep(0.0, 1.0, -1.0) == 0.0 and smoothstep(0.0, 1.0, 2.0) == 1.0 and smoothstep(0.0, 1.0, 0.5) == 0.5
assert smoothstep(1.0, 0.0, 0.25) == smoothstep(0.0, 1.0, 0.75)  # reversed edges fall instead of rise

# spokes: angle in the x-z plane round the lateral axis through the pelvis, lateral y, distance from the axis
for p in ((0.06, 0.01, 0.98), (0.02, -0.012, 0.922), (-0.03, 0.0, 0.925)):
    q = from_spoke(*spoke(p))
    assert max(abs(a - b) for a, b in zip(p, q)) < 1e-12, (p, q)
assert spoke((0.0, 0.0, 0.9))[0] < spoke((0.05, 0.0, 0.95))[0] < spoke((0.06, 0.0, 1.0))[0]  # front is up the angle

# groove depth along the midline (metres): nil on the mound, capped by Stellar Blade's own panty, nil behind
mm = 0.001
assert groove_depth(0.050, 0.958) == 0.0 and groove_depth(0.055, 0.970) == 0.0
assert abs(groove_depth(0.047, 0.950) - 1.0 * mm) < 1e-12
assert abs(groove_depth(0.042, 0.946) - 1.2 * mm) < 1e-12 and abs(groove_depth(0.030, 0.934) - 1.2 * mm) < 1e-12
assert abs(groove_depth(0.010, 0.922) - 1.0 * mm) < 1e-12 and abs(groove_depth(0.005, 0.922) - 0.65 * mm) < 1e-12
assert groove_depth(-0.005, 0.922) == 0.0 and groove_depth(-0.03, 0.925) == 0.0
assert groove_depth(-0.045, 0.940) == 0.0  # behind the axis the front table never applies
front = [groove_depth(0.05, 0.960 - i * 0.001) for i in range(30)]
assert all(a <= b for a, b in zip(front, front[1:])), front  # deepens from the mound down to the gusset start
assert max(front) <= 1.2 * mm and max(groove_depth(x * mm, 0.922) for x in range(-40, 30)) <= 1.2 * mm
assert abs(groove_sigma(0.04, 0.95) - 6.4 * mm) < 1e-12 and abs(groove_sigma(0.01, 0.922) - 5.5 * mm) < 1e-12
assert abs(groove_sigma(0.025, 0.925) - 5.95 * mm) < 1e-12

# the window along the spokes: 0 on the mound and behind the vulva, 1 between
assert crease_window(0.05, 0.960) == 0.0 and crease_window(0.045, 0.950) == 1.0 and crease_window(0.0, 0.922) == 1.0
assert crease_window(-0.043, 0.926) == 1.0 and crease_window(-0.052, 0.928) == 0.0
assert 0.0 < crease_window(-0.048, 0.928) < 1.0 and 0.0 < crease_window(0.05, 0.955) < 1.0

# envelope: a convex arc fitted on the lobes beside the slit, never below any sample of the window
ys = [i * 0.5 * mm for i in range(-24, 25)]
arc = [0.05 - 20.0 * y * y for y in ys]  # metres; lower at the sides, like the underside between the thighs
slit = [r - (0.006 if abs(y) < 3 * mm else 0.0) for y, r in zip(ys, arc)]
a, b, c = envelope(ys, slit, 5 * mm, 12 * mm)
assert abs(a - 0.05) < 1e-9 and abs(b + 20.0) < 1e-6 and abs(c) < 1e-9, (a, b, c)
bump = [r + (0.0004 if abs(abs(y) - 7 * mm) < 0.6 * mm else 0.0) for y, r in zip(ys, slit)]
a, b, c = envelope(ys, bump, 5 * mm, 12 * mm)
assert all(a + c * y + b * y * y >= r - 1e-12 for y, r in zip(ys, bump) if abs(y) <= 12 * mm)  # raised over a lobe
assert envelope(ys[:3], slit[:3], 5 * mm, 12 * mm) is None  # too few samples in the window
# the row fits are averaged along the spoke angle: a noisy row no longer kinks the crease. Gaps stay gaps.
rows = [(1.0, 5.0), (3.0, 5.0), None, (2.0, 7.0), (2.0, 7.0)]
out = smooth_rows(rows, 1, (0,))
assert out[2] is None and out[0] == (2.0, 5.0) and out[1] == (2.0, 5.0), out
assert out[3] == (2.0, 7.0) and out[4] == (2.0, 7.0), out
assert smooth_rows(rows, 0, (0, 1)) == rows
# the panty cap is eroded, then averaged: never above the cap it came from, no step left. Misses stay misses.
cap = [[5.0, 5.0, 5.0, 5.0, 5.0], [5.0, 5.0, 2.0, 5.0, 5.0], [5.0, 5.0, 5.0, 5.0, None], [5.0] * 5, [5.0] * 5]
out = smooth_cap(cap, 1)
assert out[2][4] is None
assert all(out[i][j] <= cap[i][j] + 1e-12 for i in range(5) for j in range(5) if cap[i][j] is not None), out
assert out[1][2] == 2.0 and 2.0 < out[0][0] <= 5.0 and out[4][4] == 5.0, out
print("closet_cover_test ok")
