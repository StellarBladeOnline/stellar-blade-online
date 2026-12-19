#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/garment.py: curves, panel points and sweeps (pure Python)."""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from garment import (catmull_rom, circle, fill_points, length, point_in_poly, resample,  # noqa: E402
                     rounded_profile, rounded_rect, seg_dist, smooth121, sweep)


def close(a, b, tol=1e-9):
    return all(abs(x - y) < tol for x, y in zip(a, b))


# resample: even spacing, ends kept (open); no repeated point (closed)
line = [(0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (1.0, 2.0, 0.0)]
r = resample(line, 0.5)
assert len(r) == 7 and close(r[0], line[0]) and close(r[-1], line[-1]), r
assert all(abs(length([a, b]) - 0.5) < 1e-9 for a, b in zip(r, r[1:])), r
sq = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
rc = resample(sq, 0.25, closed=True)
assert len(rc) == 16 and close(rc[0], (0.0, 0.0)) and abs(length(rc, closed=True) - 4.0) < 1e-9

# catmull_rom passes through its points and stays smooth: on a circle's points it stays on the circle
pts = [(math.cos(a), math.sin(a)) for a in [2 * math.pi * k / 8 for k in range(8)]]
cr = catmull_rom(pts, 0.05, closed=True)
assert all(abs(math.hypot(*p) - 1.0) < 0.01 for p in cr), max(abs(math.hypot(*p) - 1) for p in cr)
assert abs(length(cr, closed=True) - 2 * math.pi) < 0.04 and length(cr, closed=True) > length(pts, closed=True) + 0.1
op = catmull_rom([(0.0, 0.0), (1.0, 1.0), (2.0, 0.0)], 0.1)
assert close(op[0], (0.0, 0.0)) and close(op[-1], (2.0, 0.0))
assert any(abs(p[0] - 1.0) < 0.06 and abs(p[1] - 1.0) < 0.02 for p in op), "passes through the middle point"

# smooth121 removes a kink, keeps the open ends
zig = [(0.0, 0.0), (1.0, 0.0), (2.0, 1.0), (3.0, 0.0), (4.0, 0.0)]
sm = smooth121(zig, 3)
assert close(sm[0], zig[0]) and close(sm[-1], zig[-1]) and sm[2][1] < 0.5, sm
assert close(smooth121(sq, 1, closed=True)[0], (0.25, 0.25))

# profiles: closed, counter-clockwise, the sizes asked for
prof = rounded_profile(0.012, 0.001, 3, 4)
assert len(prof) == 2 * 3 + 2 * 4
area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(prof, prof[1:] + prof[:1])) / 2
assert area > 0, "counter-clockwise"
assert abs(min(p[0] for p in prof) + 0.006) < 1e-9 and abs(max(p[0] for p in prof) - 0.006) < 1e-9
assert abs(min(p[1] for p in prof)) < 1e-9 and abs(max(p[1] for p in prof) - 0.001) < 1e-9
c8 = circle(0.001, 8)
assert len(c8) == 8 and all(abs(math.hypot(*p) - 0.001) < 1e-12 for p in c8)
rr = rounded_rect(0.012, 0.008, 0.002, 4)
assert abs(max(p[0] for p in rr) - 0.006) < 1e-12 and abs(max(p[1] for p in rr) - 0.004) < 1e-12

# sweep: a square tube along x, 3 rings: 2 x 4 quads; u along the path, v round the profile
sqp = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]
v, f, uv = sweep(3, sqp, lambda i, a, h: (float(i), a, h), along=[0.0, 1.0, 2.0])
assert len(v) == 12 and len(f) == 8 and len(uv) == 8
assert f[0] == (0, 4, 5, 1) and uv[0] == ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)), (f[0], uv[0])
assert uv[3][2][1] == 4.0, "the last profile edge runs to the full perimeter, not back to 0"
# closed path: the last segment joins the last ring to the first. chunk: u restarts every chunk
v, f, uv = sweep(4, sqp, lambda i, a, h: (math.cos(i * math.pi / 2), math.sin(i * math.pi / 2), h),
                 closed_path=True, along=[0.0, 1.0, 2.0, 3.0], chunk=2.0)
assert len(f) == 16 and f[-1] == (15, 3, 0, 12), f[-1]
assert uv[0][0][0] == 0.0 and uv[8][0][0] == 0.0 and uv[8][1][0] == 1.0, "u restarts at the chunk"

# 2D helpers
assert point_in_poly((0.5, 0.5), sq) and not point_in_poly((1.5, 0.5), sq)
assert abs(seg_dist((0.5, 1.0), (0.0, 0.0), (1.0, 0.0)) - 1.0) < 1e-12
assert abs(seg_dist((2.0, 0.0), (0.0, 0.0), (1.0, 0.0)) - 1.0) < 1e-12

# fill_points: fine near the outline and the seam, coarse inside, nothing too close to an edge
box = [(0.0, 0.0), (0.2, 0.0), (0.2, 0.1), (0.0, 0.1)]
seam = [(0.1, 0.0), (0.1, 0.1)]
p = fill_points(box, [seam], 0.003, 0.006, 0.009)
assert all(point_in_poly(q, box) for q in p)
segs = list(zip(box, box[1:] + box[:1])) + [tuple(seam)]
d = [min(seg_dist(q, a, b) for a, b in segs) for q in p]
assert min(d) > 0.0017, min(d)


def spacing(pred):
    sel = [q for q, dd in zip(p, d) if pred(dd)]
    return sum(min(math.hypot(q[0] - s[0], q[1] - s[1]) for s in p if s is not q) for q in sel) / len(sel)


near, far = spacing(lambda x: x < 0.009), spacing(lambda x: x > 0.025)
assert 0.0025 < near < 0.0036 and 0.0054 < far < 0.0066, (near, far)
print("closet_garment_test ok")
