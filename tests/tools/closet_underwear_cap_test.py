#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py cap: a pointed tip on a round surface becomes a round cap that clears the tip.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_underwear_cap_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from underwear import cap  # noqa: E402

R, TIP, WIDTH = 0.08, 0.0027, 0.006  # sphere radius, tip height and width (m)
R_CAP, R_BLEND = 0.015, 0.045


def sphere(u, v):
    return math.sqrt(R * R - u * u - v * v) - R  # 0 at the apex, the normal is +z


grid = [(i * 0.003, j * 0.003) for i in range(-16, 17) for j in range(-16, 17)]
pts = [(u, v, sphere(u, v) + TIP * math.exp(-(u * u + v * v) / (2 * WIDTH * WIDTH))) for u, v in grid]
out = cap(pts, (0.0, 0.0, 0.0), (0.0, 0.0, 1.0), R_CAP, R_BLEND)
assert len(out) == len(pts)
for (u, v, h), q in zip(pts, out):
    assert abs(q[0] - u) < 1e-12 and abs(q[1] - v) < 1e-12, "points move along the normal only"
    assert q[2] >= h - 1e-12, ("no point moves down", u, v, h, q[2])
    if math.hypot(u, v) >= R_BLEND:
        assert q[2] == h, "points past r_blend stay"
# inside r_cap the tip is gone: the cap is the sphere lifted by one height (the quadric fits a sphere this small)
lift = [q[2] - sphere(u, v) for (u, v), q in zip(grid, out) if math.hypot(u, v) < R_CAP]
assert max(lift) - min(lift) < 0.0002, (max(lift), min(lift))
assert min(lift) >= TIP * 0.9, min(lift)  # and it clears the tip
print("closet_underwear_cap_test ok")
