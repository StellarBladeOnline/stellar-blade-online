#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py: which body faces become the bra or the panty."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from underwear import region_faces  # noqa: E402

A, B = {"A": 1.0}, {"B": 1.0}
# one entry per face: (z, weights) of each of its vertices
faces = [
    [(1.0, A), (1.1, A), (0.9, A)],  # 0: in the band, all on A
    [(1.0, B), (1.1, B), (0.9, B)],  # 1: in the band, all on B
    [(2.0, A), (2.1, A), (1.9, A)],  # 2: above the band
    [(1.0, {"A": 0.6, "B": 0.4})] * 3,  # 3: mostly A
    [(1.0, A), (1.0, B), (1.0, A), (1.0, B)],  # 4: half A, not mostly
    [(0.2, A), (0.9, A), (0.1, A)],  # 5: one vertex in the band, the centre below it
]
assert region_faces(0.5, 1.5, faces, {"A"}) == [0, 3], region_faces(0.5, 1.5, faces, {"A"})
assert region_faces(0.5, 1.5, faces, {"A", "B"}) == [0, 1, 3, 4]
assert region_faces(0.0, 3.0, faces, {"B"}) == [1]
assert region_faces(0.5, 1.5, [[(1.0, {})]], {"A"}) == []  # an unweighted vertex weighs on no group

print("closet_underwear_test ok")
