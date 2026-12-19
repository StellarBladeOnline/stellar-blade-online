#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py: the weights of the bra and brief vertices."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from underwear import ARM_GROUPS, keep_weights, strap_blend, strap_weights  # noqa: E402

# the arm groups the pieces never follow
assert all(ARM_GROUPS.search(n) for n in ("Bip001-L-UpperArm", "Bip001-R-Forearm", "Bip001-L-Hand", "Ab-L-Shoulder"))
assert not any(ARM_GROUPS.search(n) for n in ("Bip001-Pelvis", "Bip001-L-Thigh", "Bip001-Spine2"))

# the arm groups go: the rest keeps the vertex's whole weight in its own proportions
w = keep_weights({"arm": 0.8, "spine": 0.15, "breast": 0.05}, {"arm"})
assert set(w) == {"spine", "breast"} and abs(w["spine"] - 0.75) < 1e-9 and abs(w["breast"] - 0.25) < 1e-9, w
assert keep_weights({"spine": 0.5, "breast": 0.5}, {"arm"}) == {"spine": 0.5, "breast": 0.5}
assert keep_weights({"arm": 1.0}, {"arm"}) == {}  # nothing left: the caller asserts on it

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
