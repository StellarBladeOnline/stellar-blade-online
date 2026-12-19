#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bra_tex.py: the measured gold and a look for every bra part.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_bra_tex_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import bra  # noqa: E402
import bra_tex  # noqa: E402

# physically-based gold (linear 1.059, 0.773, 0.307), clamped to 1: about sRGB (255, 228, 150)
assert np.allclose(np.array(bra_tex.GOLD) * 255, (255, 228, 150), atol=1.5), np.array(bra_tex.GOLD) * 255
# every part of the bra has a look, the panels are the first seven parts
assert set(bra_tex.LOOK) == set(range(len(bra.PART_NAMES))), sorted(bra_tex.LOOK)
assert bra.PANEL_PARTS == tuple(range(7))
assert os.path.isfile(bra_tex.logo_svg())

print("closet_bra_tex_test ok")
