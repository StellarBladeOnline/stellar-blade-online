#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py: which body faces become the bra or the panty."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from underwear import (CROTCH_HEM_M, CROTCH_KEEP_M, CROTCH_LIFT_M, crotch_lift, keep_weights,  # noqa: E402
                       region_faces, strap_blend, strap_weights)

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

# the arm groups go: the rest keeps the vertex's whole weight in its own proportions
w = keep_weights({"arm": 0.8, "spine": 0.15, "breast": 0.05}, {"arm"})
assert set(w) == {"spine", "breast"} and abs(w["spine"] - 0.75) < 1e-9 and abs(w["breast"] - 0.25) < 1e-9, w
assert keep_weights({"spine": 0.5, "breast": 0.5}, {"arm"}) == {"spine": 0.5, "breast": 0.5}
assert keep_weights({"arm": 1.0}, {"arm"}) == {}  # nothing left: the caller asserts on it

# the crotch lift: full depth on the plate, 0 past CROTCH_LIFT_M, 0 at the leg hem, never more than depth
D = 0.005
assert crotch_lift(D, 0.0, 1.0) == D and crotch_lift(D, CROTCH_KEEP_M, CROTCH_HEM_M) == D
assert crotch_lift(D, CROTCH_LIFT_M, 1.0) == 0.0 and crotch_lift(D, 1.0, 1.0) == 0.0
assert crotch_lift(D, 0.0, 0.0) == 0.0, "the hem closes onto the skin: no lift beside it"
lifts = [crotch_lift(D, CROTCH_KEEP_M + i * (CROTCH_LIFT_M - CROTCH_KEEP_M) / 20, 1.0) for i in range(21)]
assert all(a >= b for a, b in zip(lifts, lifts[1:])), lifts
hems = [crotch_lift(D, 0.0, i * CROTCH_HEM_M / 20) for i in range(21)]
assert all(a <= b <= D for a, b in zip(hems, hems[1:])), hems

# strap_weights: only the clavicle and Spine2 stay, scaled to sum 1; none of them: half on each
w = strap_weights({1: 0.2, 2: 0.6, 3: 0.2}, [1, 3])
assert w == {1: 0.5, 3: 0.5}, w
w = strap_weights({1: 0.3, 2: 0.7}, [1, 3])
assert w == {1: 1.0}, w
assert strap_weights({2: 1.0}, [1, 3]) == {1: 0.5, 3: 0.5}

# strap_blend: the skin's weights at t 0, the strap's at t 1, in between a blend that still sums to 1
mix = {1: 0.2, 2: 0.6, 3: 0.2}
assert strap_blend(mix, [1, 3], 0.0) == {1: 0.2, 2: 0.6, 3: 0.2}
w = strap_blend(mix, [1, 3], 1.0)
assert abs(w[1] - 0.5) < 1e-12 and w[2] == 0.0 and abs(w[3] - 0.5) < 1e-12, w
w = strap_blend(mix, [1, 3], 0.5)
assert abs(sum(w.values()) - 1.0) < 1e-12 and abs(w[2] - 0.3) < 1e-12 and abs(w[1] - 0.35) < 1e-12, w
assert abs(sum(strap_blend({2: 1.0}, [1, 3], 0.25).values()) - 1.0) < 1e-12

print("closet_underwear_test ok")
