#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/refit.py helpers: the zone, the crease shape and its ray profile, the loop, smoothing and weights.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_refit_test.py
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import refit as R  # noqa: E402

# zone: 1 in the core, fading over BLEND_M, 0 past it
core = [0.03, 0.0, 0.94]
assert R.zone_weight([core])[0] == 1.0
back = [[R.CORE_BACK_X - d, 0.0, 0.93] for d in (0.0, 0.01, 0.02, 0.03, R.BLEND_M, R.BLEND_M + 0.01)]
w = R.zone_weight(back)
assert w[0] == 1.0 and w[-2] == 0.0 and w[-1] == 0.0, w
assert all(a > b for a, b in zip(w[:4], w[1:5])), w
assert R.zone_weight([[0.03, R.CORE_HALF_Y + R.BLEND_M / 2, 0.94]])[0] == 0.5
assert R.zone_weight([[0.06, 0.0, R.CORE_TOP_Z + R.BLEND_M + 0.001]])[0] == 0.0

# crease shape: -1 on the centre line, ridges peak at +-RIDGE_Y_M, symmetric, fades far out
ys = np.arange(-50, 51) / 1000.0
s = R.crease_shape(ys)
assert abs(s[50] + 1.0) < 1e-12
assert np.allclose(s, s[::-1])
peak = ys[np.argmax(s)]
assert abs(abs(peak) - R.RIDGE_Y_M) <= 0.0015, peak  # the groove flank still rises there: the sum peaks a little out
assert abs(s.max() - R.RIDGE_SHARE) < 0.1, s.max()
assert abs(R.crease_shape([0.05])[0]) < 0.01
assert np.max(np.abs(np.diff(s, 3))) < 0.05  # smooth through the centre: a lift in |y| (a kink) reads 0.49

# designed gap: the floor sits amp under GAP_M, the ridges amp over it; amplitude interpolates along the spoke angle
table = [(-1.0, 0.0002), (-0.5, 0.0004)]
assert abs(R.groove_amp(-0.75, table) - 0.0003) < 1e-12
assert R.groove_amp(-2.0, table) == 0.0002 and R.groove_amp(0.0, table) == 0.0004
g = R.designed_gap(np.full(len(ys), -0.5), ys, table)
assert abs(g[50] - (R.GAP_M - 0.0004)) < 1e-12
assert g.max() > R.GAP_M + 0.0003
assert g.min() >= R.CLEAR_M and g.max() <= R.BAND_M[1]
lo, hi = R.AMP_RANGE_M
assert R.GAP_M - hi >= R.CLEAR_M and R.GAP_M + hi * R.crease_shape(ys).max() <= 0.0014 + 1e-9
assert abs(R.spoke_angle(R.SPOKE_X + 1.0, R.SPOKE_Z) - 0.0) < 1e-12
assert abs(R.spoke_angle(R.SPOKE_X, R.SPOKE_Z - 1.0) + math.pi / 2) < 1e-12

# ray profile metric (the recon's ridge()): a 1 mm groove with ridges 12 mm off the centre
v = 0.001 * np.exp(-((np.abs(ys) - 0.012) / 0.004) ** 2) - 0.0005 * (np.abs(ys) > 0.02) * (np.abs(ys) - 0.02) * 100
d, wd, c = R.crease(ys, v, 1, R.RIDGE_HW_FRONT)
assert abs(d - 1.0) < 0.05 and abs(wd - 24.0) <= 1.0, (d, wd)
d, wd, c = R.crease(ys, -v, -1, R.RIDGE_HW_FRONT)  # the same seen from the other side
assert abs(d - 1.0) < 0.05 and abs(wd - 24.0) <= 1.0, (d, wd)
d, wd, _ = R.crease(ys, np.zeros(len(ys)), 1, R.RIDGE_HW_FRONT)
assert d == 0.0 and wd == 0.0
d, wd, _ = R.crease(ys, 0.0002 * np.exp(-((np.abs(ys) - 0.01) / 0.004) ** 2), 1, R.RIDGE_HW_FRONT)
assert wd == 0.0  # under 0.3 mm a crease has no width
hole = np.where(ys < 0, np.nan, v)
assert math.isnan(R.crease(ys, hole, 1, R.RIDGE_HW_FRONT)[0])

# roundness: a soft groove is round, a slit is not
assert R.roundness(ys, v, 0.014) < R.ROUND_MM
slit = np.where(np.abs(ys) < 0.0015, -0.001, 0.0)
assert R.roundness(ys, slit, 0.014) >= 1.0

# the loop: steps by LOOP_GAIN of the miss, clipped, rows with no measure keep their amplitude
smooth = R.AMP_SMOOTH
R.AMP_SMOOTH = 0  # gain and clip alone
a = R.update_amps([0.0, 0.0, 0.0001, 0.0003], [0.5, float("nan"), 0.0, 3.0], [0.0009, 0.0009, 0.0029, 0.0])
assert abs(a[0] - R.LOOP_GAIN * 0.0004) < 1e-12
assert a[1] == 0.0
assert a[2] == hi and a[3] == lo, a
R.AMP_SMOOTH = smooth
# rows that alternate (each steered alone) come out closer together; the end rows stay
zig = [0.0001, 0.0003, 0.0001, 0.0003, 0.0001]
a = R.update_amps(zig, [float("nan")] * 5, [0.0] * 5)
assert np.ptp(a[1:-1]) < 0.5 * np.ptp(zig[1:-1]), a
assert a[0] == zig[0] and a[-1] == zig[-1]
assert abs(R.row_targets([0.938], R.CREASE_FRONT)[0] - 0.00105) < 1e-9
assert R.row_targets([0.050], R.CREASE_BELOW)[0] == R.CREASE_BELOW[0][1]

# smooth_normals: a kinked strip turns smooth where w > 0, w = 0 keeps its normal, a rim between layers facing
# apart is not crossed
vn = np.array([[0, 0, 1], [0.6, 0, 0.8], [0, 0, 1], [0.6, 0, 0.8], [0, 0, -1]], float)
e = [(0, 1), (1, 2), (2, 3), (3, 4)]
out = R.smooth_normals(vn, e, [0.0, 1.0, 1.0, 1.0, 1.0], 4)
assert np.allclose(np.linalg.norm(out, axis=1), 1.0)
assert np.allclose(out[0], vn[0]) and np.allclose(out[4], vn[4]), out
assert abs(out[1, 0] - out[2, 0]) < 0.5 * 0.6, out

# Laplacian: a free vertex moves to its neighbours' mean, a fixed one stays
vals = np.array([[0.0], [3.0], [0.0]])
out = R.laplacian(vals, [(0, 1), (1, 2)], [False, True, False], 1, 1.0)
assert out[1, 0] == 0.0 and out[0, 0] == 0.0 and out[2, 0] == 0.0
out = R.laplacian(vals, [(0, 1), (1, 2)], [False, True, False], 1, 0.5)
assert out[1, 0] == 1.5

# kernel average: one source in reach gives its value, none in reach gives 0, two average by distance
src = np.array([[0.0, 0.0, 0.0], [0.002, 0.0, 0.0]])
val = np.array([[1.0, 0.0, 0.0], [3.0, 0.0, 0.0]])
k = R.kernel_average(src, val, [[0.001, 0.0, 0.0]], 0.003, 0.001)
assert abs(k[0, 0] - 2.0) < 1e-9, k
k = R.kernel_average(src, val, [[0.0, 0.0, -0.0005], [0.0, 0.1, 0.0]], 0.0015, 0.001)
assert abs(k[0, 0] - 1.0) < 1e-9 and k[1, 0] == 0.0, k
# it fades out towards the radius: no step where the last source leaves reach (a hard cut stepped the gold piping)
line = [[0.0, 0.0, -d / 1000.0] for d in np.arange(0.0, 1.6, 0.05)]
k = R.kernel_average(src[:1], val[:1], line, 0.0015, 0.001)[:, 0]
assert k[0] == 1.0 and k[-1] == 0.0 and np.all(np.diff(k) <= 1e-12), k
assert np.max(np.abs(np.diff(k))) < 0.15, np.diff(k)

# fade: every refit move reaches 0 at the zone edge (w 0) without a step, full from FADE_W on
f = R.fade(np.linspace(0.0, 1.0, 201))
assert f[0] == 0.0 and np.all(f[np.linspace(0.0, 1.0, 201) >= R.FADE_W] == 1.0) and np.all(np.diff(f) >= 0.0)
assert np.max(np.diff(f)) < 0.05, np.max(np.diff(f))
# the clearance floor: CLEAR_M where the fade is full, the gap before (never more) at the zone edge
assert abs(R.clear_floor(-0.0002, 1.0) - R.CLEAR_M) < 1e-12 and abs(R.clear_floor(0.003, 1.0) - R.CLEAR_M) < 1e-12
assert abs(R.clear_floor(0.0003, 0.0) - 0.0003) < 1e-12 and abs(R.clear_floor(0.003, 0.0) - R.CLEAR_M) < 1e-12
assert R.clear_floor(0.0002, 0.5) < R.clear_floor(0.0002, 0.75) < R.CLEAR_M
# riding on the fabric fades between half ATTACH_M and ATTACH_M
assert R.ride_share(0.0) == 1.0 and R.ride_share(0.5 * R.ATTACH_M) == 1.0 and R.ride_share(R.ATTACH_M) == 0.0
assert 0.0 < R.ride_share(0.75 * R.ATTACH_M) < 1.0

# edge steps: a smooth move reads low, one vertex moved alone reads its move over the edge length
strip = np.array([[i * 0.002, 0.0, 0.0] for i in range(6)])
edges = [(i, i + 1) for i in range(5)]
ramp = strip + np.array([[0.0, 0.0, 0.0002 * i] for i in range(6)])
st, at = R.edge_steps(strip, ramp, edges)
assert abs(st - 0.1) < 1e-9, st
notch = strip.copy()
notch[3, 2] += 0.0025
st, at = R.edge_steps(strip, notch, edges)
assert abs(st - 1.25) < 1e-9 and abs(at[0] - 0.005) < 1e-9, (st, at)
# folded faces: a face turned over counts, a face moved or tilted does not
quad = [(0, 1, 2, 3)]
sq = np.array([[0.0, 0.0, 0.0], [0.001, 0.0, 0.0], [0.001, 0.001, 0.0], [0.0, 0.001, 0.0]])
assert R.flipped(sq, sq + 0.01, quad) == 0
assert R.flipped(sq, sq * [1.0, 1.0, 0.0] + [[0, 0, 0], [0, 0, 0.0005], [0, 0, 0.0005], [0, 0, 0]], quad) == 0
assert R.flipped(sq, sq * [1.0, -1.0, 1.0], quad) == 1

# rotation between normals: takes a onto b, keeps lengths, identity when a equals b
a3 = np.array([[0.0, 0.0, 1.0], [1.0, 0.0, 0.0]])
b3 = np.array([[0.0, 1.0, 0.0], [1.0, 0.0, 0.0]])
r = R.rotate_between(a3, b3, a3 * 2.0)
assert np.allclose(r, b3 * 2.0)
r = R.rotate_between(a3, b3, [[1.0, 0.0, 0.0], [0.0, 0.3, 0.4]])
assert np.allclose(r[0], [1.0, 0.0, 0.0]) and np.allclose(r[1], [0.0, 0.3, 0.4])

# barycentric weights of the nearest point on a triangle
tri = np.array([[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]])
assert np.allclose(R.barycentric(tri, [0.25, 0.5, 0.0]), [0.25, 0.25, 0.5])
assert np.allclose(R.barycentric(tri, [0.0, 0.0, 0.0]), [1.0, 0.0, 0.0])
quad = np.array([[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 1.0, 0.0]])
assert abs(R.barycentric(quad, [0.5, 0.5, 0.0]).sum() - 1.0) < 1e-12

# weights: own outside the zone, the skin's inside it, strongest INFLUENCES kept, summing to 1
own = {"Bip001-Pelvis": 0.85, "Ab-L-Thigh-Tw0": 0.15}
skin = {"Bip001-Pelvis": 0.53, "Ab-L-Thigh-Tw0": 0.38, "Ab-L-Thigh-Tw1": 0.07, "Ab-L-Hip-Reg": 0.02}
assert R.blend_weights(own, skin, 0.0) == own
b1 = R.blend_weights(own, skin, 1.0)
assert set(b1) == set(skin) and abs(sum(b1.values()) - 1.0) < 1e-12 and abs(b1["Ab-L-Thigh-Tw0"] - 0.38) < 1e-12
half = R.blend_weights(own, skin, 0.5)
assert abs(half["Bip001-Pelvis"] - 0.69) < 1e-12
many = {"b%d" % i: 0.1 + i * 0.01 for i in range(6)}
cut = R.blend_weights(many, {}, 0.0)
assert len(cut) == R.INFLUENCES and "b0" not in cut and abs(sum(cut.values()) - 1.0) < 1e-12
assert R.blend_weights({"a": 1.0, "dust": 0.001}, {}, 0.0) == {"a": 1.0}

# open items: a run that meets every open target lists none; each miss is listed under its ruling
cams = {k: 0 for k in R.COVER_CAMS}
good = {"core_min": 0.6, "core_max": 1.4, "zone_min": 0.6, "mesh_min": {}}
ok_res = {"piece": "CI_Thong", "rebound": 0,
          "crease": {"below %.3f" % r: {"depth_mm": 0.7, "width_mm": 20.0} for r in R.RECON_BELOW[0]},
          "clearance_mm": {"%s %s" % (b, p): dict(good) for b in ("fit.fbx", "cap.fbx") for p in R.POSES},
          "cover_seen": {"%s %s" % (b, p): {"cover": dict(cams), "rear_patch": dict(cams)}
                         for b in ("fit.fbx", "cap.fbx") for p in R.POSES}}
assert R.open_items(ok_res, "fit.fbx") == []
bad = {"piece": "CI_Thong", "rebound": 5, "crease": {k: dict(v) for k, v in ok_res["crease"].items()},
       "clearance_mm": {k: dict(v) for k, v in ok_res["clearance_mm"].items()},
       "cover_seen": {k: {c: dict(n) for c, n in v.items()} for k, v in ok_res["cover_seen"].items()}}
bad["crease"]["below 0.030"]["width_mm"] = 14.0
bad["clearance_mm"]["cap.fbx squat"]["zone_min"] = -2.5
bad["clearance_mm"]["fit.fbx wide"]["core_min"] = -0.7
bad["clearance_mm"]["cap.fbx rest"]["core_max"] = 4.4  # the band holds on the fit body only
bad["clearance_mm"]["fit.fbx rest"]["zone_min"] = 0.3  # rest is gated elsewhere, not open
bad["cover_seen"]["fit.fbx rest"]["rear_patch"]["back"] = 6
bad["cover_seen"]["fit.fbx squat"]["cover"]["below"] = 4
got = [(o[0], o[1], o[2]) for o in R.open_items(bad, "fit.fbx")]
assert sorted(got) == sorted([("R-d", "below crease off the recon range", 0.030),
                              ("R-b", "zone weights are the skin's", "CI_Thong"),
                              ("R-a", "zone under 0.5 mm", "cap.fbx squat"),
                              ("R-a", "core off the band", "fit.fbx wide"),
                              ("R-c", "rear patch seen", "fit.fbx rest"),
                              ("R-a", "crotch cover seen", "fit.fbx squat")]), got
print("closet_refit_test ok")
