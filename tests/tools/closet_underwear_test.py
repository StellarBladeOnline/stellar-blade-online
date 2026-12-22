#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/underwear.py: the weights of the bra and brief vertices. The brief's weights settle in the review
poses."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import strap_sweep  # noqa: E402
from strap_sweep import BACK_Z_M, FOLD, GATED, MID_Y_M, failures as sweep_failures, folds, strap_group  # noqa: E402
from underwear import (ARM_GROUPS, POSES, cap_weights, clear_mix, keep_weights, min_clearance,  # noqa: E402
                       signed_distance, span_weights, spread, strap_area, strap_blend, strap_weights, tie_needs,
                       tie_weights, weight_jump)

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
assert strap_weights({2: 1.0}, [1, 3, 4, 5], base=[1, 3]) == {1: 0.5, 3: 0.5}  # none kept: evenly on base

# strap_area: the trapezius area of the strap's own side and the middle (clavicle, spine, neck, the shoulder-top
# helper Dm-*-Deltoid-Point), never an upper arm group, the other side or the neck accessory chain
names = ["Bip001-Spine2", "Bip001-L-Clavicle", "Bip001-R-Clavicle", "Dm-L-Deltoid-Point", "Dm-R-Deltoid-Point",
         "Ab-L-UpperArm-Tw0", "Bip001-L-UpperArm", "Ab-L-Shoulder1", "Bip001-Neck", "Ab_NeckAcc01", "Ab-L-Breast",
         "Ab-L-Side"]
assert [names[i] for i in strap_area(names, 1)] == ["Bip001-Spine2", "Bip001-L-Clavicle", "Dm-L-Deltoid-Point",
                                                     "Bip001-Neck", "Ab-L-Side"]
assert [names[i] for i in strap_area(names, -1)] == ["Bip001-Spine2", "Bip001-R-Clavicle", "Dm-R-Deltoid-Point",
                                                      "Bip001-Neck"]

# strap_sweep.failures: a gated pose fails when it is missing, has a strap vertex inside the skin or comes closer
# than GATE_MIN_M. R66: the arm across the chest held low is a body fold (FOLD): the build's b6 depths pass the 5 mm
# floor and are listed by folds(). The other poses never fail
ok = {"min_mm": 0.9, "inside": 0}
assert GATED == ("rest",) and FOLD == ("across_z-0.45", "across_z-0.35", "across_z-0.25"), (GATED, FOLD)
assert strap_sweep.FOLD_FLOOR_M == 0.005
res = {p: dict(ok) for p in GATED}
res.update({p: {"min_mm": d, "inside": 100} for p, d in zip(FOLD, (-2.48, -3.28, -4.12))})
res["arms_raised"] = {"min_mm": -9.0, "inside": 70}
assert sweep_failures(res) == [] and folds(res) == list(FOLD), (sweep_failures(res), folds(res))
res["rest"] = {"min_mm": 1.2, "inside": 2}
del res["across_z-0.45"]
assert sweep_failures(res) == ["rest", "across_z-0.45"], sweep_failures(res)
assert sweep_failures({p: {"min_mm": 0.8, "inside": 0} for p in GATED + FOLD}) == []
# a pose ruled a body fold (FOLD) may lie inside the skin down to FOLD_FLOOR_M, listed by folds(); deeper, or
# missing, it fails
strap_sweep.GATED, strap_sweep.FOLD = ("rest",), ("across_z-0.35", "across_z-0.25")
res = {"rest": dict(ok), "across_z-0.35": {"min_mm": -3.28, "inside": 103}}
assert sweep_failures(res) == ["across_z-0.25"] and folds(res) == ["across_z-0.35"], sweep_failures(res)
res["across_z-0.25"] = {"min_mm": -strap_sweep.FOLD_FLOOR_M * 1000 - 0.1, "inside": 101}
assert sweep_failures(res) == ["across_z-0.25"], sweep_failures(res)
strap_sweep.GATED, strap_sweep.FOLD = GATED, FOLD
# strap_sweep.strap_group: the strap over the cut away from the centre front, the back run, plus the ring and tab
# points from the JSON at any height (a raised ring's lower bar and its tab lie under the cut); never the cup
pts = [(0.03, 0.10, 1.40), (0.03, 0.10, 1.385), (0.03, 0.03, 1.40), (-0.05, 0.10, BACK_Z_M + 0.01), (0.03, 0.10, 1.38)]
assert list(strap_group(pts, 1.39)) == [0, 3]
assert list(strap_group(pts, 1.39, [(0.03, 0.10, 1.385 + 1e-6)])) == [0, 1, 3]
assert MID_Y_M < 0.10
try:
    strap_group(pts, 1.39, [(0.03, 0.12, 1.385)])
    raise RuntimeError("a ring point off the bra must fail")
except AssertionError:
    pass

# strap_blend: the skin's weights at t 0, the strap's at t 1, in between a blend that still sums to 1
mix = {1: 0.2, 2: 0.6, 3: 0.2}
assert strap_blend(mix, [1, 3], 0.0) == {1: 0.2, 2: 0.6, 3: 0.2}
w = strap_blend(mix, [1, 3], 1.0)
assert abs(w[1] - 0.5) < 1e-12 and w[2] == 0.0 and abs(w[3] - 0.5) < 1e-12, w
w = strap_blend(mix, [1, 3], 0.5)
assert abs(sum(w.values()) - 1.0) < 1e-12 and abs(w[2] - 0.3) < 1e-12 and abs(w[1] - 0.35) < 1e-12, w
assert abs(sum(strap_blend({2: 1.0}, [1, 3], 0.25).values()) - 1.0) < 1e-12

# clear_mix: a vertex on group 0 sinks 2 mm into a surface in pose 1; on group 1 it stays 1 mm out. The least share of
# group 1 that keeps it 0.3 mm clear in both poses is 0.8 (on a 0.1 grid)
ys = [np.array([[0.0, 0.0, 0.004], [0.0, 0.0, 0.004]]), np.array([[0.0, 0.0, -0.002], [0.0, 0.0, 0.001]])]
sdist = lambda q, p: p[2]  # noqa: E731
t = clear_mix(np.array([1.0, 0.0]), np.array([0.0, 1.0]), ys, sdist, 0.0003)
assert abs(t - 0.8) < 1e-9, t
assert clear_mix(np.array([0.0, 1.0]), np.array([1.0, 0.0]), ys, sdist, 0.0003) == 0.0  # clear already
# no share clears it: the least deep share
ys_deep = [np.array([[0.0, 0.0, -0.003], [0.0, 0.0, -0.001]])]
assert clear_mix(np.array([1.0, 0.0]), np.array([0.0, 1.0]), ys_deep, sdist, 0.0003) == 1.0

# spread: a change on vertex 0 of a path 0-1-2-3 fades along it, the fixed vertex keeps its own
i, j = np.array([0, 1, 1, 2, 2, 3]), np.array([1, 0, 2, 1, 3, 2])
d = np.zeros((4, 2))
d[0] = (-0.2, 0.2)
fixed = np.array([True, False, False, False])
s = spread(d, fixed, i, j, rings=3)
assert np.allclose(s[0], (-0.2, 0.2)) and abs(s[1, 1]) > abs(s[2, 1]) > abs(s[3, 1]) > 0, s
assert np.allclose(s.sum(1), 0.0)  # a weight change that sums to 0 keeps the sum of the weights
assert np.allclose(spread(d, fixed, i, j, rings=0), d)

# cap_weights: at most n groups, none under the floor, rows sum to 1
w = cap_weights(np.array([[0.5, 0.3, 0.15, 0.05, -0.01], [0.6, 0.4, 0.00005, 0.0, 0.0]]), 3)
assert np.allclose(w.sum(1), 1.0) and (w >= 0).all() and ((w > 0).sum(1) <= 3).all(), w
assert w[0, 3] == 0.0 and w[1, 2] == 0.0 and abs(w[0, 0] / w[0, 1] - 0.5 / 0.3) < 1e-9, w

# the review poses: arms raised, the deep squat, the two wide stances
assert [p[0] for p in POSES] == ["arms", "squat", "wide", "wide45"], POSES

# min_clearance: the least signed distance off the surface nearest() gives. The skin is the plane z 0, the cover a
# patch at z 0.001 over x < 0. A brief point 0.7 mm over the skin there lies inside the cover: only a check against
# the skin and the cover together finds it


def skin(p):
    return (p[0], p[1], 0.0), (0.0, 0.0, 1.0)


def skin_and_cover(p):
    if p[0] < 0 and abs(p[2] - 0.001) < abs(p[2]):
        return (p[0], p[1], 0.001), (0.0, 0.0, 1.0)
    return skin(p)


pts = [(0.01, 0.0, 0.002), (-0.01, 0.0, 0.0007)]
assert np.isclose(min_clearance(pts, skin), 0.0007)
assert np.isclose(min_clearance(pts, skin_and_cover), -0.0003)

# signed_distance: a point 3 mm over the middle vertex of a fan of six faces, one of them folded over (its normal
# down). Whichever face the tree finds first, the sign follows the faces' summed normal: 3 mm over, never under
try:
    from mathutils.bvhtree import BVHTree
except ImportError:
    BVHTree = None
    print('closet_underwear_test: signed_distance not tested: no Blender here')
if BVHTree:
    ring = [(0.01 * np.cos(a), 0.01 * np.sin(a), 0.0) for a in np.linspace(0, 2 * np.pi, 6, endpoint=False)]
    fan = [(0, 1 + i, 1 + (i + 1) % 6) for i in range(6)]
    for k in range(6):
        faces = fan[k:] + fan[:k]
        faces[0] = faces[0][::-1]
        tree = BVHTree.FromPolygons([(0.0, 0.0, 0.0)] + ring, faces)
        sd = signed_distance(tree, (0.0, 0.0, 0.003))
        assert abs(sd[0] - 0.003) < 1e-9 and sd[1].length < 1e-9, (k, sd)
    # off the fold the sign is the face's own: 2 mm under a face reads -2 mm
    assert abs(signed_distance(tree, (0.004, 0.001, -0.002))[0] + 0.002) < 1e-9

# tie_weights: a follower (the brief's sheet under a leg binding) takes the blend of its anchors' rows; the anchors
# keep theirs. tie_needs: a follower's settle change goes to its anchors (bary-weighted mean), which become fixed
w = np.array([[1.0, 0.0], [0.0, 1.0], [0.5, 0.5], [0.3, 0.7]])
fol = [(2, [0, 1], [0.25, 0.75])]
tw = tie_weights(w, fol)
assert np.allclose(tw[2], [0.25, 0.75]) and np.allclose(tw[[0, 1, 3]], w[[0, 1, 3]]) and np.allclose(w[2], 0.5)
d = np.zeros((4, 2))
d[2] = [0.1, -0.1]
fixed = np.array([False, False, True, False])
d2, f2 = tie_needs(d, fixed, fol)
assert np.allclose(d2[0], [0.1, -0.1]) and np.allclose(d2[1], [0.1, -0.1]) and list(f2) == [True, True, True, False]
assert np.allclose(tie_needs(d, np.zeros(4, bool), fol)[0], d), "no need, no change"
# an anchor fixed by its own need too takes the mean of its own need (weight 1) and its followers' (never their sum)
d[0] = [0.3, -0.3]
fixed = np.array([True, False, True, False])
d3, _ = tie_needs(d, fixed, fol)
assert np.allclose(d3[0], (np.array([0.3, -0.3]) + 0.25 * np.array([0.1, -0.1])) / 1.25), d3[0]
assert np.allclose(d3[1], [0.1, -0.1]), d3[1]
# weight_jump: the largest L1 step between the weight rows of two joined vertices. A vertex on the right hip next to
# one on the left (the bridge's anchors under the cleft, task 3i c3) steps 0.9; rows alike, 0; no edges, 0
rows = {0: {"Pelvis": 0.55, "R-Hip": 0.3, "R-Thigh": 0.15}, 1: {"Pelvis": 0.55, "L-Hip": 0.3, "L-Thigh": 0.15},
        2: {"Pelvis": 0.55, "R-Hip": 0.3, "R-Thigh": 0.15}}
assert np.isclose(weight_jump(rows, [(0, 1), (0, 2)]), 0.9)
assert weight_jump(rows, [(0, 2)]) == 0.0 and weight_jump(rows, []) == 0.0

# span_weights: a strip of 5 vertices across the cleft, the left end on the left hip, the right end on the right; the
# three free ones between them take the weights harmonic over the strip's edges: a quarter step each, no jump in the
# middle. The fixed rows stay
w = np.array([[1.0, 0.0], [1.0, 0.0], [0.0, 1.0], [0.0, 1.0], [0.0, 1.0]])
free = np.array([False, True, True, True, False])
ei, ej = np.array([0, 1, 2, 3, 1, 2, 3, 4]), np.array([1, 2, 3, 4, 0, 1, 2, 3])
sw = span_weights(w, free, ei, ej)
assert np.allclose(sw[:, 0], [1.0, 0.75, 0.5, 0.25, 0.0]) and np.allclose(sw.sum(1), 1.0), sw
assert np.allclose(sw[[0, 4]], w[[0, 4]])

print("closet_underwear_test ok")
