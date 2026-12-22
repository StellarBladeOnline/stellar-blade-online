#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/brief_tex.py: a look for every brief part, in the bra's fabrics.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_brief_tex_test.py
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import brief  # noqa: E402
import brief_tex  # noqa: E402

assert set(brief_tex.LOOK) == set(range(len(brief.PART_NAMES))), sorted(brief_tex.LOOK)
assert brief.PANEL_PARTS == tuple(range(7))
assert brief_tex.SIZE == 2048
# fabric (38, 40, 46) at roughness 0.6, elastic at 0.45, gold metallic 1.0 at roughness 0.3
assert brief_tex.LOOK[brief.FRONT][0] == (38, 40, 46) and brief_tex.LOOK[brief.FRONT][3] == 0.60
# the waist and leg edges carry the bra's binding (no separate waistband): its look, elastic at 0.45
assert "band" not in brief.PART_NAMES
assert brief_tex.LOOK[brief.BIND] == brief_tex.bra_tex.LOOK[brief_tex.bra_tex.bra.BIND]
assert brief_tex.LOOK[brief.BIND][3] == 0.45
for part in (brief.PIPE, brief.HARDWARE):
    assert brief_tex.LOOK[part][0] is None and brief_tex.LOOK[part][4] == 1.0 and brief_tex.LOOK[part][3] == 0.30
# the side panels are the charcoal contrast: lighter than the front
assert sum(brief_tex.LOOK[brief.SIDE_L][0]) > sum(brief_tex.LOOK[brief.FRONT][0])
# the yoke over the V seam is in the side panels' charcoal (recipe (c))
assert brief_tex.LOOK[brief.YOKE] == brief_tex.LOOK[brief.SIDE_L]

print("closet_brief_tex_test ok")
