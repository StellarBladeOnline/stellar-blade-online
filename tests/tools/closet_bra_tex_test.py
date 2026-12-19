#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bra_tex.py helpers: the measured gold in sRGB and the tiling lookup.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_bra_tex_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import bra_tex  # noqa: E402

# physically-based gold (linear 1.059, 0.773, 0.307), clamped to 1: about sRGB (255, 228, 150)
assert np.allclose(np.array(bra_tex.GOLD) * 255, (255, 228, 150), atol=1.5), np.array(bra_tex.GOLD) * 255
assert np.allclose(bra_tex.srgb([0.0, 1.0, 2.0]), [0.0, 1.0, 1.0])

# sample: bilinear and tiling. Texel centres give their own value, the middle between texels the mean, a whole
# tile further on the same value.
tile = np.array([[0.0, 1.0], [2.0, 3.0]])  # rows bottom up
assert np.isclose(bra_tex.sample(tile, np.array([0.25]), np.array([0.25]))[0], 0.0)
assert np.isclose(bra_tex.sample(tile, np.array([0.75]), np.array([0.75]))[0], 3.0)
assert np.isclose(bra_tex.sample(tile, np.array([0.5]), np.array([0.25]))[0], 0.5)
assert np.isclose(bra_tex.sample(tile, np.array([3.25]), np.array([-0.75]))[0], 0.0)
rgb = np.dstack([tile, tile, tile])
assert np.allclose(bra_tex.sample(rgb, np.array([0.5]), np.array([0.5]))[0], 1.5)

print("closet_bra_tex_test ok")
