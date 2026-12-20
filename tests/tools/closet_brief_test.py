#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/brief.py without Blender: the crease shape, the edge offset, the fairing, the layout and the panels.

Needs numpy: run it with Blender's Python,
"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" -I tests/tools/closet_brief_test.py
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import brief as B  # noqa: E402
import garment as G  # noqa: E402
import garment3d as G3  # noqa: E402

# crease: none before and after its knots; inside them the centre sinks by CREASE_DOWN of the depth, the ridges at
# +-CREASE_W_M rise by the rest, the ridges fade out CREASE_FADE_M beyond them
assert B.crease(B.CREASE_P[0] - 0.01, 0.0) == 0.0 and B.crease(B.CREASE_P[-1] + 0.01, 0.0) == 0.0
p = B.CREASE_P[4]
d = B.CREASE_D[4]
assert math.isclose(B.crease(p, 0.0), -B.CREASE_DOWN * d)
assert math.isclose(B.crease(p, B.CREASE_W_M), (1 - B.CREASE_DOWN) * d)
assert math.isclose(B.crease(p, -B.CREASE_W_M), B.crease(p, B.CREASE_W_M))
assert B.crease(p, B.CREASE_W_M + B.CREASE_FADE_M) == 0.0
ys = np.linspace(0, B.CREASE_W_M, 23)
prof = [B.crease(p, y) for y in ys]
assert all(b >= a for a, b in zip(prof, prof[1:])), "the groove rises from the centre to the ridge"
assert max(B.CREASE_D) <= 0.0025, "the crease stays a hint"

# outer_offset: the elastic edge hugs the body, the panel stands OUTER_M off it
assert math.isclose(B.outer_offset(0.0), B.EDGE_OUTER_M)
assert math.isclose(B.outer_offset(B.EDGE_RAMP_M), B.OUTER_M)
assert B.EDGE_OUTER_M >= B.CLEAR_M + B.SHEET_T, "push_out would move the edge again"
assert B.CLEAR_M >= 0.001, "R70: 1 mm off the skin and the cover"
assert math.isclose(B.outer_offset(1.0, 0.0), B.OUTER_M + B.GUSSET_EXTRA_M), "under the crotch: further off"
assert math.isclose(B.outer_offset(1.0, B.GUSSET_R_M[1]), B.OUTER_M)
assert math.isclose(B.outer_offset(0.0, 0.0), B.EDGE_OUTER_M), "the edge hugs the body under the crotch too"

# fair: a bump on a plane is flattened, the fixed rim stays, the plane does not move
n = 15
gx, gy = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n))
v = np.c_[gx.ravel(), gy.ravel(), np.zeros(n * n)]
f = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1) for i in range(n - 1) for j in range(n - 1)]
f += [(i * n + j, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(n - 1) for j in range(n - 1)]
rim = [k for k in range(n * n) if k // n in (0, n - 1) or k % n in (0, n - 1)]
bump = v.copy()
bump[n * n // 2, 2] = 0.1
out = B.fair(bump, f, rim, 12)
assert abs(out[n * n // 2, 2]) < 0.02 and np.allclose(out[rim], bump[rim])
assert np.allclose(B.fair(v, f, rim, 12), v)

# layout on a stand-in body: a SphereChart's param for world points, horizontal landmark rays meeting a cylinder of
# radius 0.12 round the chart's vertical axis
chart = G3.SphereChart(None, B.CENTRE, B.SCALE)


def to_param(item):
    kind, a = item
    if kind == "w":
        return chart.param(a)
    if kind == "g":
        return chart.param((a[0], a[1], B.GUSSET_AXIS_M[0]))
    t = math.radians(a[0])
    return chart.param((B.CENTRE[0] + 0.12 * math.cos(t), 0.12 * math.sin(t), a[1]))


# the gusset: its edge runs along the crease beside the crotch on the gusset chart, parallel: from x 0.006 back to
# -0.05 every mark lies at |y| 0.0155-0.018 on the plane, within 2.5 mm of each other
run = [a for k, a in B.LEG[B.LEG_CORNERS[3]:] if k == "g" and -0.05 <= a[0] <= 0.006]
assert len(run) >= 6, run
ys = [a[1] for a in run]
assert 0.0155 <= min(ys) and max(ys) <= 0.018 and max(ys) - min(ys) <= 0.0025, ys
# the gusset chart's cylinder takes over under the crotch past the reach of the sphere's rays. It leaves the sphere's
# chart alone in front of the gusset and out past the crease
gc = B.GussetChart(None, B.CENTRE, B.SCALE)
for (x, y), w in (((-0.03, 0.017), 1.0), ((-0.03, 0.0), 1.0), ((0.03, 0.01), 0.0), ((-0.03, 0.04), 0.0),
                  ((-0.10, 0.01), 0.0)):
    got = gc.weight(*chart.param((x, y, B.GUSSET_AXIS_M[0])))
    assert abs(got[0] - w) < 1e-6, ((x, y), got[0])
    if w:
        assert np.allclose(got[1], (x, y, B.GUSSET_AXIS_M[0]), atol=1e-9), got[1]
# in the blend zone a cylinder miss falls back to the sphere's point (a jump in the chart): counted in blend_miss
gm = B.GussetChart(None, B.CENTRE, B.SCALE)
gm.weight = lambda p, q: (0.5, np.zeros(3), np.array([0.0, 0.0, -1.0]))
gm._cylinder = lambda a: (None, np.array([0.0, 0.0, 1.0]))
gm._sphere = lambda p, q: np.array([0.1, 0.2, 0.3])
assert gm.blend_miss == 0 and np.allclose(gm.point(0.0, 0.0), (0.1, 0.2, 0.3)) and gm.blend_miss == 1
gm.weight = lambda p, q: (0.0, None, np.array([0.0, 0.0, -1.0]))
gm.point(0.0, 0.0)
assert gm.blend_miss == 1 and B.GussetChart(None, B.CENTRE, B.SCALE).blend_miss == 0

lay = B.layout(to_param)
out_, holes = lay["outline"], lay["holes"]
assert len(out_) == 5, "the waist is cut at the four side seams and the centre back"
for a, b in zip(out_, out_[1:] + out_[:1]):
    assert np.allclose(a[-1], b[0])
assert len(holes) == 2
for h in holes:
    assert len(h) == 4, "each leg opening is cut at its gusset corners and side seams"
    for a, b in zip(h, h[1:] + h[:1]):
        assert np.allclose(a[-1], b[0])
# the right leg mirrors the left one (q -> -q)
for a, b in zip(holes[0], holes[1]):
    assert np.allclose(np.array(a)[:, 0], np.array(b)[:, 0], atol=2e-4)
    assert np.allclose(np.array(a)[:, 1], -np.array(b)[:, 1], atol=2e-4)
# each side seam runs from a waist piece end to a leg piece end
ends = [tuple(np.round(pc[0], 9)) for pc in out_] + [tuple(np.round(pc[0], 9)) for h in holes for pc in h]
for seam in lay["seams"][:4]:
    assert tuple(np.round(seam[0], 9)) in ends and tuple(np.round(seam[-1], 9)) in ends
assert len(lay["lines"]) == 4 + 3 + 1, "four side seams, the gusset's seams, the centre back seam, the V seam"
# the V seam: from the top of each front side seam down to one point under the front waist centre, 40 mm down
v_arms = lay["lines"][-1]
assert len(v_arms) == 2 and np.allclose(v_arms[0][-1], v_arms[1][0])
assert np.allclose(v_arms[0][0], out_[0][0]) and np.allclose(v_arms[1][-1], out_[4][0])
assert np.allclose(v_arms[0][-1], to_param(("h", (0.0, B.WAIST[0][1] - 0.040))))
assert lay["seams"][-2:] == v_arms
# no leg opening reaches the waist, the two leg openings do not meet
waist = lay["waist"]
for h in holes:
    assert all(G.point_in_poly(tuple(pt), waist) for pc in h for pt in pc)
assert not any(G.point_in_poly(tuple(pt), [x for pc in holes[1] for x in pc]) for pc in holes[0] for pt in pc)

# the panels: the crotch is gusset, the mound front, the hips side panels, the seat back panels
gus = lay["gusset"]
assert B.classify(*chart.param((0.0, 0.0, 0.92)), gus) == B.GUSSET
assert B.classify(*chart.param((0.07, 0.0, 0.99)), gus, lay["yoke"]) == B.FRONT
# above the V seam the yoke, beside its point the front
assert B.classify(*to_param(("h", (0.0, 1.012))), gus, lay["yoke"]) == B.YOKE
assert B.classify(*to_param(("h", (30.0, 1.030))), gus, lay["yoke"]) == B.YOKE
assert B.classify(*to_param(("h", (0.0, 0.975))), gus, lay["yoke"]) == B.FRONT
assert B.classify(*to_param(("h", (40.0, 1.0))), gus, lay["yoke"]) == B.FRONT
assert B.classify(*chart.param((-0.01, 0.12, 1.06)), gus) == B.SIDE_L
assert B.classify(*chart.param((-0.01, -0.12, 1.06)), gus) == B.SIDE_R
assert B.classify(*chart.param((-0.10, 0.05, 1.00)), gus) == B.BACK_L
assert B.classify(*chart.param((-0.10, -0.05, 1.00)), gus) == B.BACK_R
# Stellar Blade's cut: front top 102 mm and back top 163 mm over the lowest gusset point (0.921)
assert math.isclose(B.WAIST[0][1] - 0.921, 0.102, abs_tol=0.001)
assert math.isclose(B.WAIST[-1][1] - 0.921, 0.163, abs_tol=0.001)
# the side band over the hip (th 90): 25 to 30 mm between the waist and the leg opening
leg90 = [a[1] for k, a in B.LEG if k == "h" and a[0] == 90.0][0]
waist90 = [z for t, z in B.WAIST if t == 90.0][0]
assert 0.025 <= waist90 - leg90 <= 0.030, waist90 - leg90

# every binding run is the bra's (one set, one width all round: no taper toward the gusset)
assert (B.BIND_W, B.BIND_T, B.BIND_LIFT, B.BIND_IN) == (B.bra.BIND_W, B.bra.BIND_T, B.bra.BIND_LIFT, B.bra.BIND_IN)
assert (B.BIND_W, B.BIND_T, B.BIND_LIFT) == (0.012, 0.0010, 0.0006)
assert not hasattr(B, "bind_scale") and not hasattr(B, "GUSSET_BIND_W")
# bind_widths: the roll tip to roll tip distance of a ring, sampled every 5 mm along each run
prof = B.bra.BIND_PROFILE


def ring_run(widths, step=0.001):
    """Verts of a straight run along x, one ring per step, each ring BIND_PROFILE scaled to the given width."""
    return [(i * step, a * w / B.BIND_W, h) for i, w in enumerate(widths) for a, h in prof]


lo, hi = B.bind_widths([ring_run([0.012] * 40)])
assert math.isclose(lo, 0.012, abs_tol=1e-9) and math.isclose(hi, 0.012, abs_tol=1e-9), (lo, hi)
# a ring narrowed to 3 mm at 10 mm (a sampled ring) shows as the minimum; one at 12 mm does not (between samples)
w = [0.012] * 40
w[10] = 0.003
assert math.isclose(B.bind_widths([ring_run(w)])[0], 0.003, abs_tol=1e-9)
w = [0.012] * 40
w[12] = 0.003
assert math.isclose(B.bind_widths([ring_run(w)])[0], 0.012, abs_tol=1e-9)
assert B.bind_widths([ring_run([0.012] * 20), ring_run([0.0115] * 20)]) == B.bind_widths([ring_run([0.0115] * 20),
                                                                                       ring_run([0.012] * 20)])



# where the cylinder ray misses under the crotch (weight 1) the sphere's point stands in
class Miss(B.GussetChart):
    def weight(self, p, q):
        return 1.0, np.zeros(3), np.array([0.0, 0.0, -1.0])

    def _cylinder(self, a):
        return None, np.array([0.0, 0.0, 1.0])

    def _sphere(self, p, q):
        return np.array([1.0, 2.0, 3.0])


pt, n = Miss(None, B.CENTRE, B.SCALE)._at(0.0, 0.0)
assert np.allclose(pt, (1.0, 2.0, 3.0)) and np.allclose(n, (0.0, 0.0, -1.0)), (pt, n)

# gusset_stations: two leg loops, each a low run under the crotch (the gusset, |y| yc) and a high one back over the
# hip (|y| 0.05). At each station it reads the low crossing: outer edges 2 (yc + 6 mm) apart, inner 2 (yc - 6 mm)
def leg_loop(side, yc=0.0105, step=0.001):
    xs = [0.03 - i * step for i in range(111)]
    centres = [(x, yc, 0.92) for x in xs] + [(x, 0.05, 1.0) for x in reversed(xs)]
    return [(x, side * (y - a), z + h) for x, y, z in centres for a, h in prof]


st = B.gusset_stations([leg_loop(1), leg_loop(-1)], xs=(0.02, -0.0305, -0.07))
assert [x for x, _, _ in st] == [0.02, -0.0305, -0.07], st
for _, outer, gap in st:
    assert math.isclose(outer, 0.033, abs_tol=1e-9) and math.isclose(gap, 0.009, abs_tol=1e-9), st
assert B.GUSSET_GAP_M == 0.008 and B.GUSSET_OUTER_M == (0.032, 0.035), (B.GUSSET_GAP_M, B.GUSSET_OUTER_M)  # R55
# R64: 30 mm at least where the thigh caps the edges (x -0.04 to -0.015), 32 elsewhere, 35 at most
assert B.outer_range(-0.015) == B.outer_range(-0.04) == B.outer_range(-0.0275) == (0.030, 0.035)
assert B.outer_range(-0.01) == B.outer_range(-0.045) == B.outer_range(-0.005) == (0.032, 0.035)
assert B.GUSSET_XS[0] == 0.02 and B.GUSSET_XS[-1] == -0.07 and len(B.GUSSET_XS) == 19, B.GUSSET_XS
try:
    B.gusset_stations([leg_loop(1), leg_loop(-1)], xs=(0.05,))
    raise RuntimeError("a station past the bindings must fail")
except AssertionError:
    pass

# front_width: a band laid flat square to the crotchfront view shows its full width (BIND_W); turned on edge to the
# view it shows only its thickness; its rings stacked along the view (the run heads away from the eye) show the ring
# as one shape, BIND_W wide; rings over GUSSET_LOW_M or behind FRONT_X do not count
prof = B.bra.BIND_PROFILE
eye, at = B.FRONT_VIEW
d = np.subtract(at, eye) / np.linalg.norm(np.subtract(at, eye))
side = np.array([0.0, 1.0, 0.0])
up = np.cross(side, d)


def band_along(run_dir, across, low=0.92, x0=0.0):
    run_dir, across = np.asarray(run_dir, float), np.asarray(across, float)
    hgt = np.cross(run_dir, across)
    return [tuple(np.array([x0, 0.0, low]) + run_dir * 0.004 * k + across * a + hgt * h)
            for k in range(-6, 7) for a, h in prof]


assert math.isclose(B.front_width(band_along(up, side)), B.BIND_W, abs_tol=1e-9)
assert math.isclose(B.front_width(band_along(up, d)), B.BIND_T, abs_tol=1e-9)
assert math.isclose(B.front_width(band_along(d, side)), B.BIND_W, abs_tol=1e-6)
assert B.front_width(band_along(up, side, low=1.0)) == 0.0 and B.front_width(band_along(up, side, x0=-0.1)) == 0.0
# a band twisted along the run seen face on at one end, on edge at the other: never wider than the band
tw = []
for k in range(-6, 7):
    a = math.radians(7.5 * (k + 6))
    acr = side * math.cos(a) + d * math.sin(a)
    tw += [tuple(np.array([0.0, 0.0, 0.92]) + up * 0.004 * k + acr * w + np.cross(up, acr) * h) for w, h in prof]
assert B.front_width(tw) <= B.BIND_W + 1e-9, B.front_width(tw)

# R71: the gusset spans the cleft. edge_crossing: where a closed loop crosses a plane x lowest under GUSSET_LOW_M (a
# leg opening along x at |y| 0.02, z 0.92, closed over the hip at z 0.97); None where it misses or crosses over it
leg = [(x, 0.02, 0.92) for x in np.linspace(0.0, -0.12, 25)] + [(x, 0.06, 0.97) for x in np.linspace(-0.12, 0.0, 25)]
assert np.allclose(B.edge_crossing(leg, -0.05), (0.02, 0.92)) and B.edge_crossing(leg, 0.01) is None
assert B.edge_crossing([(x, y, 0.97) for x, y, _ in leg], -0.05) is None
# bridge_share: none at the front crease, full under the crotch and the cleft's foot, none up the seat
assert B.bridge_share(B.BRIDGE_X[0] + 0.001) == 0.0 and B.bridge_share(B.BRIDGE_X[3] - 0.001) == 0.0
assert B.bridge_share(B.BRIDGE_X[1]) == 1.0 and B.bridge_share(B.BRIDGE_X[2]) == 1.0
sh = [B.bridge_share(x) for x in np.linspace(B.BRIDGE_X[2], B.BRIDGE_X[3], 9)]
assert all(b <= a for a, b in zip(sh, sh[1:])) and 0.0 < sh[4] < 1.0
# gusset_bridge: a point up in the cleft between the two edges comes down to the chord (straight across, the edges at
# z 0.92); one already under it, one outside the edges, one in front of the bridge and one over GUSSET_LOW_M stay
right = [(x, -y, z) for x, y, z in leg]
pts = [(-0.05, 0.0, 0.935), (-0.05, 0.01, 0.91), (-0.05, 0.03, 0.935), (-0.01, 0.0, 0.935), (-0.05, 0.0, 0.965)]
moved, drop = B.gusset_bridge(pts, [leg, right])
assert np.allclose(moved[0], (-0.05, 0.0, 0.92)) and math.isclose(drop[0], 0.015), (moved[0], drop[0])
assert np.allclose(moved[1:], pts[1:]) and not drop[1:].any(), moved
# a slanted chord: the edges at z 0.92 and 0.93 give 0.925 half way
lifted = [(x, y, z + 0.01) for x, y, z in right]
assert np.isclose(B.gusset_bridge(pts[:1], [leg, lifted])[0][0, 2], 0.925)
# bridge_mirror: under the crotch (share 1) a vertex on the middle of the chord (y 0 of 0.02 .. -0.02) takes half
# its mirror point's weights; a quarter of the way across, a little (smoothstep from BRIDGE_MIRROR_T); within
# BRIDGE_MIRROR_T of an edge and in front of the bridge (share 0), none
bm = B.bridge_mirror(np.array([(-0.05, 0.0, 0.935), (-0.05, 0.01, 0.935), (-0.05, 0.017, 0.935), (-0.01, 0.0, 0.935)]),
                     [leg, right], [0, 1, 2, 3])
assert np.isclose(bm[0], 0.5) and np.isclose(bm[1], 0.5 * B.smoothstep(B.BRIDGE_MIRROR_T, 0.5, 0.25)), bm
assert 0.0 < bm[1] < 0.1 and 2 not in bm and 3 not in bm, bm

# span_lift: a sheet point behind the front crease the bridge lifted over SPAN_LIFT_M, near the centre line and under
# SPAN_Z_M spans the cleft (g.span); one lifted less, one in front, one out at the hip and one up the back do not
lifted = 2 * B.SPAN_LIFT_M
assert B.span_lift((-0.06, 0.01, 0.93), lifted)
assert not B.span_lift((-0.06, 0.01, 0.93), B.SPAN_LIFT_M / 2) and not B.span_lift((0.0, 0.01, 0.93), lifted)
assert not B.span_lift((-0.06, B.SPAN_Y_M + 0.01, 0.93), lifted)
assert not B.span_lift((-0.06, 0.01, B.SPAN_Z_M + 0.01), lifted)

# corner_turn_deg: a binding run round a circle of 36 rings in the plane z 0.93 (10 degrees per ring) turns 10 degrees
# ring to ring on its centre path; only rings at x CORNER_X under CORNER_Z_M count (none above it: 0)
prof = np.array([(a, h) for a, h in B.bra.BIND_PROFILE])
ring_pts = []
for i in range(36):
    t = math.radians(10.0 * i)
    c, out = np.array([0.012 + 0.03 * math.cos(t), 0.03 * math.sin(t), 0.93]), np.array([math.cos(t), math.sin(t), 0.0])
    ring_pts += [c + a * out + (0.0, 0.0, h) for a, h in prof]
assert abs(B.corner_turn_deg(ring_pts) - 10.0) < 1e-6, B.corner_turn_deg(ring_pts)
assert abs(B.corner_turn_deg(ring_pts, 0) - 10.0) < 1e-6
assert B.corner_turn_deg([p + (0.0, 0.0, 0.1) for p in ring_pts]) == 0.0
assert B.CORNER_TURN_DEG == 9.0

print("closet_brief_test: PASS")
