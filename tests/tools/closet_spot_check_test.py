#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/spot_check.py: the limits on the built body's dome and disc, the bra sheet's outer side.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_spot_check_test.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from spot_check import failures, sheet_outer  # noqa: E402

ok = {"dome_mm_L": 0.09, "dome_mm_R": 0.07, "disc_mm_0": 0.13, "standoff_mm_0": 0.01, "disc_mm_1": 0.07,
      "standoff_mm_1": -0.03}
assert failures(ok, 0.2, 0.3) == []
assert failures(dict(ok, dome_mm_R=0.25), 0.2, 0.3) == ["dome_mm_R"]  # the dome limit is the dome's
assert failures(dict(ok, disc_mm_1=0.25), 0.2, 0.3) == []
assert failures(dict(ok, standoff_mm_0=0.31), 0.2, 0.3) == ["standoff_mm_0"]
assert failures({k: v for k, v in ok.items() if k != "disc_mm_0"}, 0.2, 0.3) == ["disc_mm_0"]  # not measured

# a two-sided sheet (outer quad 0-3 facing +z, inner quad 4-7 facing -z, joined by a rim) and a loose strip (8-11):
# the outer side is the sheet's +z half only
faces = [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [8, 9, 10, 11]]
normals = np.array([(0, 0, 1)] * 4 + [(0, 0, -1)] * 4 + [(0, 0, 1)] * 4, float)
assert sorted(sheet_outer(faces, normals, 12, np.tile((0.0, 0.0, 1.0), (12, 1)))) == [0, 1, 2, 3]
# the build runs the check on the FBX it wrote (underwear.spot_gate) and fails on its failures; spot_check.main exits 1
# on them
import spot_check  # noqa: E402
import underwear  # noqa: E402

seen = []
underwear.spot_gate("C:/b/body.fbx", lambda src, out: seen.append((src, out)) or [])
assert seen == [("C:/b/body.fbx", "C:/b/body_spot.json")], seen
try:
    underwear.spot_gate("body.fbx", lambda src, out: ["dome_mm_L"])
except AssertionError as e:
    assert "dome_mm_L" in str(e)
else:
    raise AssertionError("a spot_check failure must fail the build")
real, argv = spot_check.check, sys.argv
try:
    sys.argv = ["blender", "--", "body.fbx", "spot.json"]
    spot_check.check = lambda src, out: seen.append((src, out)) or []
    spot_check.main()
    assert seen[-1] == ("body.fbx", "spot.json"), seen
    spot_check.check = lambda src, out: ["disc_mm_0"]
    try:
        spot_check.main()
    except SystemExit as e:
        assert e.code == 1
    else:
        raise AssertionError("spot_check.main must exit 1 on a failure")
finally:
    spot_check.check, sys.argv = real, argv
print("closet_spot_check_test ok")
