#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/cover.py fair: the thin plate fill removes a bump and keeps the curve around it.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_cover_fair_test.py
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from cover import fair  # noqa: E402

N = 15


def surface(x, y):
    return 0.02 * x * x - 0.01 * y * y  # a saddle: a membrane (harmonic) fill would bend it


grid = [(x, y) for x in range(N) for y in range(N)]
adj = {(x, y): [(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                if 0 <= x + dx < N and 0 <= y + dy < N] for x, y in grid}
free = [(x, y) for x, y in grid if 2 <= x < N - 2 and 2 <= y < N - 2]
pos = {(x, y): (x, y, surface(x, y) + (3.0 if (x, y) in free and abs(x - 7) + abs(y - 7) < 4 else 0.0))
       for x, y in grid}
out = fair(adj, pos, free)
assert set(out) == set(free)
err = max(abs(p[2] - surface(x, y)) + abs(p[0] - x) + abs(p[1] - y) for (x, y), p in out.items())
assert err < 1e-9, err  # the bump is gone and the quadratic surface comes back exactly
print("closet_cover_fair_test ok")
