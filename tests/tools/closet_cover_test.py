#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/cover.py helpers: which side of Eve a point is on, where a smoothed vertex goes."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from cover import side_of, smooth_target  # noqa: E402

# lateral coordinate in metres: Blender world Y of the imported body, + is Eve's left (Bip001-L-* bones)
assert side_of(-0.08) == "R"
assert side_of(0.08) == "L"
assert side_of(0.002) == "C"
assert side_of(-0.0049) == "C"
assert side_of(0.005) == "L"

t = smooth_target((9.0, 9.0, 9.0), [(0.0, 0.0, 0.0), (2.0, 0.0, 4.0), (0.0, 2.0, 0.0), (2.0, 2.0, -4.0)])
assert t == (1.0, 1.0, 0.0), t
print("closet_cover_test ok")
