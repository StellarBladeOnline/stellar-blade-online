#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py logo: how logo/sbo_logo.svg is read and drawn.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_underwear_logo_test.py
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from underwear import LOGO_SVG, raster, svg_paths  # noqa: E402

# a square with a square hole (even-odd), drawn at 10 x 10 pixels
sq = svg_paths('<svg xmlns="http://www.w3.org/2000/svg"><path fill="#FF8000" '
               'd="M0 0 H100 V100 H0 Z M30 30 L70 30 L70 70 H30 Z"/></svg>')
assert sq == [((255, 128, 0), [[(0, 0), (100, 0), (100, 100), (0, 100)], [(30, 30), (70, 30), (70, 70), (30, 70)]])], sq
img = raster(sq, 10)
assert img[5, 5, 3] == 0.0 and img[1, 1, 3] == 1.0, (img[5, 5], img[1, 1])
assert abs(img[1, 1, 1] - 128 / 255) < 1e-9
assert img[2, 5, 3] == 1.0 and img[3, 5, 3] == 0.0  # the hole edge at 30 lies on a pixel border

with open(LOGO_SVG) as f:
    logo = svg_paths(f.read())
assert len(logo) == 8 and len(logo[4][1]) == 5  # 4 brackets, the diamond with its 2x2 cut-out, S, B, O
logo_img = raster(logo, 100)
assert logo_img[41, 50, 3] == 1.0  # the diamond stays filled between the four cut-out squares
assert logo_img[36, 45, 3] == 0.0 and logo_img[25, 50, 3] == 1.0  # a cut-out square is open, the diamond is filled
print("closet_underwear_logo_test ok")
