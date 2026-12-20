#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The SBO bikini brief: a panelled stretch brief in the Stellar Blade style, built on the covered body (underwear.py
runs it). It sits beside the SBO bra (bra.py) and shares its pipeline (garment3d.py).

World metres, +X front, +Y Eve's left, Z up. The brief is laid out in a garment3d.SphereChart seen from CENTRE in
the pelvis: rays from there reach the waist, the hips, the seat and the crotch, so one sheet holds front, sides,
back and gusset. CENTRE lies on the vertical axis of the landmark rays: the chart's azimuth is the landmark's th.
Cut (Stellar Blade's own panty proportions): the waist edge 102 mm over the lowest gusset point at the front centre,
163 mm at the back, a side band about 28 mm high at the hip. The leg openings run up the groin folds, over the hip
and down the seat to the gusset; their gusset part follows the fold between crotch and thigh.
Panels: front, a side panel per hip (side seams at SIDE_DEG), a charcoal yoke over the front above a V seam that
runs from the side seams' tops down to the centre front V_DROP_M under the waist edge (recipe (c)), back left and
right (centre back seam), gusset (seams 25 mm in front of and 45 mm behind the lowest point, on the underside).
Edges: the waist edge and both leg openings carry the bra's binding (bra.binding: white, 12 mm, a 1.6 mm gold
piping on its outer edge), one width all round. Along the gusset the two leg bindings run side by side with the
gusset fabric between them. The waist binding carries the SBO letters at the left hip and a gold slider over each hip.
The side seams and the V seam carry a light seam cord.
Fit: the sheet is meshed on the skin, spans the hollows (garment3d.bridge: the cleft, the groin folds) and stands
OUTER_M off the body, less toward its edges (elastic). Over the crotch the fabric settles into a soft crease (crease):
the cover under it is smooth, so the crease is shaped, a hint only. It is SHEET_T thick (garment3d.solidify) and keeps
CLEAR_M off the skin and the cover.
"""
import math

import numpy as np

import bra
import garment as G
import garment3d as G3

CENTRE = (-0.01, 0.0, 1.06)  # chart centre, on the vertical axis of the landmark rays
# the gusset chart (GussetChart): the plane z its sphere rays are read on and the cylinder axis's z in the gap between
# the thighs (it lies 13 mm or more from both thighs from x 0.03 to -0.11)
GUSSET_AXIS_M = (0.925, 0.880)
# the cylinder's share: up from x GUSSET_ZONE_X[0] to full at [1] (the back), full to [2], 0 by [3] (the front); full
# to |y| GUSSET_ZONE_Y[0] at the plane, 0 by [1]
GUSSET_ZONE_X, GUSSET_ZONE_Y = (-0.080, -0.055, -0.004, 0.010), (0.025, 0.035)
PARAM_STEP_M = 1e-7  # GussetChart.param stops once a Newton step moves its chart point less than this
SPHERE_BACK_M = 0.006  # a blended ray starts this far outside the blended point (past the sheet over it)
COVER_M = 0.015  # the sheet is meshed on the cover where the cover lies within this of the skin
SCALE = 0.11  # chart metres per radian
SIDE_DEG = (55.0, 125.0)  # side seams: front and back of each side panel (azimuth)
V_DROP_M = 0.040  # the V seam's point: this far under the waist edge at the centre front (recipe (c))
# waist edge (th degrees, z) on Eve's left from the front centre to the back centre, mirrored
WAIST = ((0.0, 1.023), (15.0, 1.026), (30.0, 1.035), (45.0, 1.048), (55.0, 1.057), (70.0, 1.073), (90.0, 1.086),
         (110.0, 1.091), (125.0, 1.091), (150.0, 1.088), (180.0, 1.084))
# left leg opening, a closed loop: ("w", world point) is the chart ray through it, ("h", (th degrees, z)) the body under
# a horizontal ray from the axis, ("g", (x, y)) the ray through that point of the gusset chart's plane z
# GUSSET_AXIS_M[0] (GussetChart: under the crotch it reaches the crease and the inner thigh). From the front gusset
# corner up the groin fold, over the hip, down the seat to the back gusset corner, then along the crease beside the
# crotch back to the front corner. Along the gusset the bindings run parallel (|y| 0.0164-0.018 from x 0.001 to
# -0.05, on the crease between the crotch and the inner thigh): their outer edges lie 30-34 mm apart from x -0.005 to
# -0.05 (R55 asks 32-35, R64 30 where the thigh caps them: outer_range) with 9-15 mm of gusset fabric between the
# two bindings (GUSSET_GAP_M). They widen to 54 mm at the front corner and 44 mm at x -0.07 toward the back
# corner. From x -0.04 to -0.015 the binding's outer edge lies in the crease: its rings turn up into it and come off
# it whole (bra.binding keep_off: the turn spread over 7 rings each way, the roll faired along the run, 15 degrees per
# 10 mm at most: bra.twist_deg), so the band keeps 11.6 mm or more. The sheet under it follows it (bra.seat): no fabric shows past
# its outer edge. A wider edge (|y| 0.0188 there) runs down the inner thigh under its bulge and narrows the binding
# under 10 mm. From x 0.001 the edge bends out to the front corner on one even arc (the marks 4.7 mm apart, their
# direction turning 5-7 degrees at each): the binding's rings turn 8.5 degrees or less there.
LEG = (("w", (0.022, 0.030, 0.939)), ("w", (0.034, 0.041, 0.951)), ("w", (0.047, 0.051, 0.971)),
       ("h", (42.0, 0.990)), ("h", (SIDE_DEG[0], 1.012)), ("h", (72.0, 1.040)), ("h", (90.0, 1.058)),
       ("h", (108.0, 1.052)), ("h", (SIDE_DEG[1], 1.025)), ("h", (140.0, 0.995)), ("h", (152.0, 0.970)),
       ("w", (-0.110, 0.050, 0.948)), ("w", (-0.075, 0.028, 0.936)), ("g", (-0.050, 0.0174)),
       ("g", (-0.040, 0.0172)), ("g", (-0.030, 0.0172)), ("g", (-0.020, 0.0172)), ("g", (-0.0135, 0.0165)),
       ("g", (-0.0085, 0.0164)), ("g", (-0.0035, 0.0170)), ("g", (0.0014, 0.0180)), ("g", (0.0061, 0.0195)),
       ("g", (0.0107, 0.0215)), ("g", (0.0150, 0.0240)), ("g", (0.0191, 0.0269)))
LEG_CORNERS = (0, 4, 8, 13)  # front gusset corner, front side seam, back side seam, back gusset corner
FRONT_MID, BACK_MID = (0.026, 0.0, 0.930), (-0.046, 0.0, 0.932)  # gusset seams at the centre line
# fine mesh over the crease: discs along the centre line (world points, radius in chart metres)
CREASE_SPOTS = tuple(((x, 0.0, z), 0.012) for x, z in ((0.058, 0.962), (0.050, 0.953), (0.042, 0.944),
                                                         (0.034, 0.936), (0.024, 0.929), (0.012, 0.924),
                                                         (0.0, 0.922)))
# mesh spacing at the edges and seams, inside, band width (chart metres: a chart metre is shorter on the body over
# the seat, so COARSE_M meshes the panels at 4-8 mm edges)
FINE_M, COARSE_M, BAND_M = 0.003, 0.008, 0.004
SPLINE_M = 0.0005  # landmark splines are sampled this fine before the sheet resamples them
NORMAL_RINGS, BRIDGE_STEPS = 6, 1500  # normal smoothing rings, bridge passes
OUTER_M, EDGE_OUTER_M, EDGE_RAMP_M = 0.0022, 0.0015, 0.012  # outer side off the body: inside, at the edges, ramp
# under the crotch the brief stands GUSSET_EXTRA_M further off: the skin there moves most against it (wide stance)
GUSSET_EXTRA_M, GUSSET_R_M = 0.0009, (0.020, 0.035)  # full within the first chart radius, 0 past the second
FAIR_STEPS = 12  # Taubin passes over the moved sheet: the fabric does not follow small bumps of the skin
# R70: the brief keeps CLEAR_M (1 mm) off the skin and the cover at rest, its sheet SHEET_T thick: the outer side
# keeps task 3h's place (0.8 mm clearance and 0.6 mm thick), so the bindings on it keep their 12 mm and the gusset its
# 30 mm where the thigh caps it
CLEAR_M, SHEET_T, SEAM_SINK_M = 0.001, 0.0004, 0.0003
SEAT_LIFT_M = 0.0001  # the sheet sits this far under a leg binding (bra.seat)
FOLLOW_M = 0.001  # sheet vertices this close to a leg binding take its weights (g.follow, underwear.settle_brief)
# seen from the front (FRONT_VIEW: the crotchfront camera, eye and target) the leg bindings at the crease end (rings
# under GUSSET_LOW_M from FRONT_X back) show no wider than the band (front_width)
FRONT_VIEW, FRONT_X = ((1.6, 0.0, 0.62), (0.01, 0.0, 0.935)), -0.06
# the front gusset corner (rings at x CORNER_X, under CORNER_Z_M): the binding's centre path turns CORNER_TURN_DEG or
# less from ring to ring (corner_turn_deg). Only the centre path is gated: the band's rings turn as one, so its inner
# tip, on the inside of the bend, turns more by the band's half width over the bend's radius (9.6 / 9.7 degrees in
# task 3h at 8.3 / 8.4 on the centre). Its stats list the inner and outer tips too
CORNER_X, CORNER_Z_M, CORNER_TURN_DEG = (-0.012, 0.035), 0.945, 9.0
# crease: its depth along the normal (metres) by the chart's p (down the front, then back under the crotch: p 0.062
# at the front's z 0.958, 0.037 at z 0.934, 0.033 under it at x 0.030, 0.016 at x 0.010). Seen from the front a
# depth along the normal shows as depth / n_x, seen from below as depth / n_z: the knots keep both views in range.
# Then half its width, the share of the depth taken from the centre (the rest raises the ridges beside it) and the
# fade of the ridges past CREASE_W_M.
CREASE_P = (0.004, 0.012, 0.024, 0.033, 0.037, 0.040, 0.044, 0.053, 0.062, 0.070)
CREASE_D = (0.0, 0.0013, 0.0009, 0.00055, 0.0012, 0.0003, 0.0003, 0.0008, 0.00015, 0.0)
CREASE_W_M, CREASE_DOWN, CREASE_FADE_M = 0.0115, 0.8, 0.010
FRONT, SIDE_L, SIDE_R, BACK_L, BACK_R, GUSSET, YOKE = range(7)
PANEL_NAMES = ("front", "side_l", "side_r", "back_l", "back_r", "gusset", "yoke")
PANEL_PARTS = tuple(range(7))
BIND, PIPE, SEAM_PIPE, HARDWARE = range(7, 11)
PART_NAMES = PANEL_NAMES + ("binding", "piping", "seam_piping", "hardware")
BIND_W, BIND_T, BIND_LIFT, BIND_IN = bra.BIND_W, bra.BIND_T, bra.BIND_LIFT, bra.BIND_IN  # one set: the bra's binding
PIPE_R, PIPE_SIDES = 0.0008, 6
SLIDER_DEG = 72.0  # gold slider on the waist binding over each hip
SLIDER = (0.014, 0.010, 0.003, 0.001)  # w x h of the wire's centre line, corner radius, wire radius
HW_GAP = 0.0004
LOGO_DEG = (22.0, 34.0)  # band UV start and the logo centre (azimuth, Eve's left hip)
LOGO_H_M = 0.009  # SBO letter height (SB suits: about 9-12 mm); the stitch rows stay off it
STEP_M = 0.010  # sweep ring spacing along a path
BIND_STEP_M = 0.005  # ring spacing of the bindings: the settle (vertex based) meets the groin fold under the piping
CHUNK_M = 0.08  # strips are cut into UV islands this long (0.08 packs the 2048 map at 46 px/cm; 0.10 at 44)
BIND_W_TOL = 0.0005  # every binding ring's width lies within this of BIND_W
# gusset stations (gusset_stations) every 5 mm from the front gusset corner to the back one: the two leg bindings'
# inner edges keep GUSSET_GAP_M of gusset fabric between them at each. Their outer edges lie GUSSET_OUTER_M apart
# where they run parallel (x GUSSET_RUN_X): R55's 32-35 mm. Where the thigh's bulge caps them (x GUSSET_CAP_X: it
# overhangs the crease beside the crotch, so an edge out past |y| 0.0155 there runs under the bulge) R64 lets them
# come to GUSSET_CAP_M (outer_range)
GUSSET_XS = tuple(round(0.020 - 0.005 * i, 3) for i in range(19))
GUSSET_GAP_M, GUSSET_OUTER_M, GUSSET_RUN_X = 0.008, (0.032, 0.035), (-0.050, -0.005)
GUSSET_CAP_X, GUSSET_CAP_M = (-0.040, -0.015), 0.030
GUSSET_LOW_M = 0.96  # a binding crosses a station's plane x under this z along the gusset (over it: the hip)
# R71 (Schizo: "Fabric across the gap"): behind the crotch the gusset spans straight across the buttock cleft from one
# leg edge to the other, as real briefs do, instead of following the body up into the cleft (gusset_bridge). The leg
# bindings lie on that sheet, so they seat on its edge and none hangs below it. The chord's share: 0 at x
# BRIDGE_X[0] (the front crease stays as it is), full from [1] to [2], 0 again by [3] up the seat. The chord drops the
# sheet up to 20 mm under the cleft at x -0.09 (task 3i: 0 binding px under the gusset from the low front camera)
BRIDGE_X = (-0.015, -0.025, -0.090, -0.125)
# the chord's ends faired into the sheet round it (BRIDGE_FAIR Taubin passes over the moved sheet and BRIDGE_FAIR_RINGS
# rings round it): without them the sheet folds where the chord gives way to the seat (a crease across the back gusset
# seen from below). The sheet beside the crease, where the chord stays over the body, keeps its shape
BRIDGE_FAIR, BRIDGE_FAIR_RINGS = 24, 6
# the sheet points the chord took more than BRIDGE_OFF_M off the body (g.bridge): posed they keep brief CLEAR_M or more
# off the skin and the cover (underwear.settle_brief)
BRIDGE_OFF_M = 0.001
# the sheet that spans air (g.span): the bridged gusset and, behind the crotch, the sheet the bridge (G3.bridge) lifted
# more than SPAN_LIFT_M over the buttock cleft (|y| under SPAN_Y_M, z under SPAN_Z_M: up to the lower back's hollow).
# The skin nearest each of its vertices is one cleft wall or the other, a vertex apart: their weights tear it into
# a fold and zigzag facets when the legs spread (task 3i review). underwear.span_weights fairs its weights between
# the sheet's own round it
SPAN_LIFT_M, SPAN_Y_M, SPAN_Z_M = 0.002, 0.04, 1.06
# behind the bridge the sheet within SPAN_RINGS rings of a leg binding stays out of g.span: its own weights lie between
# the binding's (g.follow) and the span's. All the bridged sheet is in g.span: with its edge rings out the squat
# brought it 0.65 mm off the body (bridge_clear 1 mm)
SPAN_RINGS = 3
# the bridged sheet within BRIDGE_MIRROR_T of the chord's width from a leg edge keeps its own weights (bridge_mirror)
BRIDGE_MIRROR_T = 0.2


class GussetChart(G3.SphereChart):
    """The brief's chart: a garment3d.SphereChart from CENTRE, with the crotch seen from below. Under the crotch the
    rays from CENTRE meet the underside only: past |y| 0.016 the inner thigh bulges in under it (a crease between the
    two), out of their reach. There a cylinder about the body x axis takes over: each chart point's sphere ray crosses
    the plane z GUSSET_AXIS_M[0] at A. The cylinder ray leaves the axis (A.x, 0, GUSSET_AXIS_M[1]) in the gap between
    the thighs toward A (in the plane x = A.x), so it meets the underside, the crease and the inner thigh from
    outside. Where it misses the sphere's point stands in. weight() blends the two (GUSSET_ZONE_X, GUSSET_ZONE_Y,
    where both meet the underside close together): the point is the blend of the sphere's and the cylinder's points,
    out() the blend of their outward rays, ray() comes in along it from SPHERE_BACK_M outside the point. Where the
    weight is 0 the chart is the SphereChart's. param() inverts the blended map by Newton steps (to 1 micrometre, or
    to a step under PARAM_STEP_M for a point off the surface)."""

    def weight(self, p, q):
        """The cylinder's share at (p, q), A and the sphere ray's direction: 1 under the crotch, 0 past the zone."""
        d = G3.SphereChart.out(self, p, q)
        if d[2] > -0.3:
            return 0.0, None, d
        a = self.centre + d * (GUSSET_AXIS_M[0] - self.centre[2]) / d[2]
        wx = smoothstep(GUSSET_ZONE_X[0], GUSSET_ZONE_X[1], a[0]) * (1.0 - smoothstep(*GUSSET_ZONE_X[2:], a[0]))
        return wx * (1.0 - smoothstep(*GUSSET_ZONE_Y, abs(a[1]))), a, d

    def _cylinder(self, a):
        """(the cylinder ray's skin point, its direction toward the body) toward A, None where it misses."""
        from mathutils import Vector

        o = np.array([a[0], 0.0, GUSSET_AXIS_M[1]])
        u = (a - o) / np.linalg.norm(a - o)
        hit = self.tree.ray_cast(Vector(o), Vector(u), self.reach)
        if hit[0] is None:
            return None, u
        if self.over is not None:  # the cover over the skin, met first from outside
            c = self.over.ray_cast(Vector(o), Vector(u), self.reach)
            if c[0] is not None and hit[3] - self.over_m <= c[3] <= hit[3]:
                return np.array(c[0]), u
        return np.array(hit[0]), u

    def _sphere(self, p, q):
        """The SphereChart's point at (p, q) (its point() reads out(), which here is the blend's), None where it
        misses."""
        out, self.out = self.out, lambda p, q: G3.SphereChart.out(self, p, q)
        try:
            return G3.SphereChart.point(self, p, q)
        except AssertionError:  # past the crease the sphere ray runs down inside the thigh
            return None
        finally:
            self.out = out

    blend_miss = 0  # points in the blend zone (0 < weight < 1) where the cylinder ray missed: the sphere's point

    def _at(self, p, q):
        """(point, outward direction) at (p, q)."""
        w, a, d = self.weight(p, q)
        c, u = self._cylinder(a) if w > 0.0 else (None, None)
        s = self._sphere(p, q) if w < 1.0 or c is None else None
        if c is None or (s is not None and w <= 0.0):
            assert s is not None, ("brief chart ray missed the body", p, q)
            if w > 0.0:  # the chart jumps from the blend to the sphere's point here: counted in the build's stats
                self.blend_miss += 1
            return s, d
        if s is None or w >= 1.0:
            return c, -u
        n = (1.0 - w) * d - w * u
        return (1.0 - w) * s + w * c, n / np.linalg.norm(n)

    def out(self, p, q):
        return self._at(p, q)[1]

    def ray(self, p, q):
        if self.weight(p, q)[0] <= 0.0:
            return G3.SphereChart.ray(self, p, q)
        pt, n = self._at(p, q)
        return pt + n * SPHERE_BACK_M, -n

    def point(self, p, q):
        return self._at(p, q)[0]

    def param(self, point, steps=30, h=0.0005):
        target = np.asarray(point, float)
        c = np.array(G3.SphereChart.param(self, target))
        if self.weight(*c)[0] <= 0.0:
            return tuple(c)
        for _ in range(steps):
            f = self.point(*c) - target
            if np.linalg.norm(f) < 1e-6:
                break
            J = np.c_[(self.point(c[0] + h, c[1]) - self.point(c[0] - h, c[1])) / (2 * h),
                      (self.point(c[0], c[1] + h) - self.point(c[0], c[1] - h)) / (2 * h)]
            dc = np.linalg.lstsq(J, f, rcond=None)[0]
            c = c - dc
            if np.linalg.norm(dc) < PARAM_STEP_M:  # a landmark off the sheet: the nearest chart point
                break
        else:
            raise AssertionError(("brief chart param did not converge", point))
        return float(c[0]), float(c[1])


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def crease(p, y):
    """The crease's move along the outward normal (metres) at chart p, world y: the centre line sinks by CREASE_DOWN
    of the depth, the ridges at +-CREASE_W_M rise by the rest, both round (cos^2 across the groove), the ridges fading
    out CREASE_FADE_M beyond them. 0 where the crease ends (CREASE_P)."""
    d = float(np.interp(p, CREASE_P, CREASE_D))
    y = abs(y)
    groove = math.cos(math.pi * y / (2 * CREASE_W_M)) ** 2 if y < CREASE_W_M else 0.0
    ridge = 1.0 - smoothstep(CREASE_W_M, CREASE_W_M + CREASE_FADE_M, y)
    return d * ((1.0 - CREASE_DOWN) * ridge - groove)


def bind_widths(runs, every=0.005):
    """(min, max) width of the binding runs (each its verts ring by ring, bra.BIND_PROFILE per ring): the distance
    between the two outer roll tips of a ring, at rings about every metres apart along each run."""
    m = len(bra.BIND_PROFILE)
    ends = int(np.argmin([a for a, _ in bra.BIND_PROFILE])), int(np.argmax([a for a, _ in bra.BIND_PROFILE]))
    out = []
    for v in runs:
        r = np.asarray(v, float).reshape(-1, m, 3)
        mid = r.mean(1)
        s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]
        pick = np.unique(np.searchsorted(s, np.arange(0.0, s[-1], every)))
        out += list(np.linalg.norm(r[pick, ends[0]] - r[pick, ends[1]], axis=1))
    return min(out), max(out)


def gusset_stations(runs, xs=GUSSET_XS, low=GUSSET_LOW_M):
    """(x, outer width, gap) at each x of xs for the two leg bindings (runs: each its verts ring by ring,
    bra.BIND_PROFILE per ring): where each crosses the plane x lowest under low (the gusset), the y distance between
    their outer roll tips (the -across tips, with the piping) and between their inner ones (the gusset fabric between
    them)."""
    m = len(bra.BIND_PROFILE)
    a = [x for x, _ in bra.BIND_PROFILE]
    tips = int(np.argmin(a)), int(np.argmax(a))
    rings = [np.asarray(v, float).reshape(-1, m, 3) for v in runs]
    out = []
    for x in xs:
        cut = []
        for r in rings:
            mid = r.mean(1)
            j = np.roll(np.arange(len(r)), -1)
            d0, d1 = mid[:, 0] - x, mid[j, 0] - x
            hit = np.nonzero((d0 * d1 <= 0) & (d0 != d1) & (np.minimum(mid[:, 2], mid[j, 2]) < low))[0]
            assert len(hit), ("a leg binding misses the gusset station", x)
            at = [r[i] + (r[j[i]] - r[i]) * (d0[i] / (d0[i] - d1[i])) for i in hit]
            cut.append(min(at, key=lambda ring: ring.mean(0)[2]))
        (l, r) = cut
        out.append((x, abs(l[tips[0], 1] - r[tips[0], 1]), abs(l[tips[1], 1] - r[tips[1], 1])))
    return out


def outer_range(x):
    """(least, most) outer width of the leg bindings at gusset station x (R64): GUSSET_CAP_M where the thigh caps the
    edges (GUSSET_CAP_X), else GUSSET_OUTER_M[0]. GUSSET_OUTER_M[1] at most everywhere."""
    lo = GUSSET_CAP_M if GUSSET_CAP_X[0] - 1e-9 <= x <= GUSSET_CAP_X[1] + 1e-9 else GUSSET_OUTER_M[0]
    return lo, GUSSET_OUTER_M[1]


def outer_offset(d_edge, r=1.0):
    """The outer side's distance off the body at d_edge metres from the nearest open edge and r from the crotch in
    the chart: EDGE_OUTER_M at the edge (the elastic hugs the skin), OUTER_M from EDGE_RAMP_M in, plus
    GUSSET_EXTRA_M under the crotch."""
    inner = OUTER_M + GUSSET_EXTRA_M * (1.0 - smoothstep(*GUSSET_R_M, r))
    return EDGE_OUTER_M + (inner - EDGE_OUTER_M) * smoothstep(0.0, EDGE_RAMP_M, d_edge)


def front_width(run, view=FRONT_VIEW, x_from=FRONT_X, z_max=GUSSET_LOW_M, reach=2):
    """The widest (metres) a binding run (its verts ring by ring, bra.BIND_PROFILE per ring) shows seen along view
    (eye, target; a parallel projection) at its rings under z_max from x_from on: at each, the rings within reach
    each way projected, their extent square to the projected line between the first and the last one's middles
    (rings foreshortened into a stack count as one shape)."""
    r = np.asarray(run, float).reshape(-1, len(bra.BIND_PROFILE), 3)
    m, mid = len(r), r.mean(1)
    d = np.subtract(view[1], view[0])
    d /= np.linalg.norm(d)
    worst = 0.0
    for k in range(m):
        if mid[k, 2] > z_max or mid[k, 0] < x_from:
            continue
        js = [(k + o) % m for o in range(-reach, reach + 1)]
        t = mid[js[-1]] - mid[js[0]]
        t -= (t @ d) * d
        p = r[js].reshape(-1, 3)
        p = p - np.outer(p @ d, d)
        if np.linalg.norm(t) < 1e-9:  # the run points at the eye: the stack's widest extent
            worst = max(worst, float(np.linalg.norm(p[:, None] - p[None], axis=2).max()))
            continue
        q = p @ np.cross(d, t / np.linalg.norm(t))
        worst = max(worst, float(q.max() - q.min()))
    return worst


def edge_crossing(loop, x, low=GUSSET_LOW_M):
    """(y, z) where a closed loop of points crosses the plane x lowest under low, or None."""
    a = np.asarray(loop, float)
    b = np.roll(a, -1, 0)
    d0, d1 = a[:, 0] - x, b[:, 0] - x
    hit = np.nonzero((d0 * d1 <= 0) & (d0 != d1))[0]
    pts = [a[i] + (b[i] - a[i]) * (d0[i] / (d0[i] - d1[i])) for i in hit]
    pts = [p for p in pts if p[2] < low]
    return (float(min(pts, key=lambda p: p[2])[1]), float(min(p[2] for p in pts))) if pts else None


def bridge_share(x):
    """gusset_bridge's share at world x: 0 in front of BRIDGE_X[0], full from [1] to [2], 0 behind [3]."""
    xs = BRIDGE_X
    return smoothstep(-xs[0], -xs[1], -x) * (1.0 - smoothstep(-xs[2], -xs[3], -x))


def span_lift(p, lift):
    """True for a sheet point p (world metres) the bridge lifted lift metres over the buttock cleft (g.span)."""
    return lift > SPAN_LIFT_M and p[0] < BRIDGE_X[0] and abs(p[1]) < SPAN_Y_M and p[2] < SPAN_Z_M


def bridge_mirror(v, legs, idx, low=GUSSET_LOW_M):
    """The share of its mirror point's (y to -y) skin weights each vertex of idx takes (g.blend), by its place across
    the chord between the leg edges' lowest points in its plane x (legs as in gusset_bridge): bridge_share(x) times
    half a smoothstep from BRIDGE_MIRROR_T of the chord's width off the nearer edge to the middle. The cleft's own skin
    is split, its two walls on the two hips: one side's weights next to the other's tear the sheet when the legs
    spread; mixed, the two sides meet at the middle. Near a leg edge the sheet keeps its own weights: it moves with
    the binding. (The leg edges' own weights across the chord fold the gusset into the body in the squat.) Returns
    vertex -> share, for shares over 0."""
    out = {}
    for k in idx:
        p = v[k]
        share = bridge_share(p[0])
        ends = [edge_crossing(lp, p[0], low) for lp in legs]
        if share <= 0.0 or None in ends or ends[0][0] == ends[1][0]:
            continue
        t = float(np.clip((p[1] - ends[0][0]) / (ends[1][0] - ends[0][0]), 0.0, 1.0))
        m = share * 0.5 * smoothstep(BRIDGE_MIRROR_T, 0.5, min(t, 1.0 - t))
        if m > 0.0:
            out[int(k)] = m
    return out


def gusset_bridge(v, legs, low=GUSSET_LOW_M):
    """The sheet (v, metres) with the gusset spanning the buttock cleft (R71): each vertex under low between the two leg
    edges (legs: each leg opening's closed loop of points, Eve's left then right) in its plane x comes down to the
    chord from one edge's lowest crossing to the other's, by bridge_share(x), where the chord lies under it. Returns
    (the new positions, the drop per vertex)."""
    v = np.array(v, float)
    drop = np.zeros(len(v))
    for k, p in enumerate(v):
        share = bridge_share(p[0])
        if share <= 0.0 or p[2] >= low:
            continue
        ends = [edge_crossing(lp, p[0], low) for lp in legs]
        if None in ends:
            continue
        (yl, zl), (yr, zr) = ends
        if not min(yl, yr) < p[1] < max(yl, yr):
            continue
        zc = zl + (zr - zl) * (p[1] - yl) / (yr - yl)
        drop[k] = share * max(p[2] - zc, 0.0)
        v[k, 2] -= drop[k]
    return v, drop


def corner_turn_deg(run, k=None, xs=CORNER_X, z_max=CORNER_Z_M):
    """The most (degrees) a binding run (its verts ring by ring, bra.BIND_PROFILE per ring) turns from one ring to the
    next at its rings in x xs under z_max: of its centre path (k None) or of the path of its profile vertex k."""
    r = np.asarray(run, float).reshape(-1, len(bra.BIND_PROFILE), 3)
    p = r.mean(1) if k is None else r[:, k]
    d = np.roll(p, -1, 0) - p
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    turn = np.degrees(np.arccos(np.clip((d * np.roll(d, 1, 0)).sum(1), -1.0, 1.0)))
    mid = r.mean(1)
    sel = (mid[:, 0] >= xs[0]) & (mid[:, 0] <= xs[1]) & (mid[:, 2] < z_max)
    return float(turn[sel].max()) if sel.any() else 0.0


def fair(v, f, fixed, steps, lam=0.5, mu=-0.53):
    """Taubin smoothing of a sheet (v, f): each pass moves every vertex not in fixed by lam, then by mu, toward the
    mean of its neighbours. Small bumps go, the overall shape does not shrink. Returns new positions."""
    v = np.array(v, float)
    i, j = G3.neighbours(f)
    deg = np.maximum(np.bincount(i, minlength=len(v)), 1)[:, None]
    free = np.ones(len(v), bool)
    free[list(fixed)] = False
    for _ in range(steps):
        for k in (lam, mu):
            mean = np.zeros_like(v)
            np.add.at(mean, i, v[j])
            v[free] += k * (mean / deg - v)[free]
    return v


def mirror(item):
    kind, a = item
    if kind == "g":
        return kind, (a[0], -a[1])
    return (kind, (-a[0], a[1])) if kind == "h" else (kind, (a[0], -a[1], a[2]))


def _snap(dense, marks):
    """Indices in the dense loop of the samples nearest each mark, and the loop with those samples set to the marks."""
    d = np.asarray(dense, float)
    idx = []
    for m in marks:
        i = int(np.argmin(np.linalg.norm(d - np.asarray(m), axis=1)))
        dense[i] = tuple(m)
        idx.append(i)
    return idx, dense


def _pieces(dense, idx):
    """Cut a closed loop at the sample indices idx (rising) into pieces, each ending where the next starts."""
    n = len(dense)
    out = []
    for a, b in zip(idx, idx[1:] + [idx[0] + n]):
        out.append([dense[k % n] for k in range(a, b + 1)])
    return out


def layout(to_param):
    """The brief's outline, seams and holes in the chart: to_param((kind, a)) is the chart point of a landmark
    ("h": (th degrees, z), "w": world point). Returns a dict: outline (waist pieces), holes (leg loops as pieces,
    Eve's left then right), lines (seams), gusset (the gusset's outline polygon), yoke (the yoke's outline polygon),
    waist (the closed waist samples from the front centre), legs (each leg's closed samples), seams (the side seams
    and the two arms of the V seam, for the seam cords)."""
    # waist: closed loop from the front side seam on Eve's left round the back, split at the side seams and the back
    left = [("h", tw) for tw in WAIST]
    loop = left + [mirror(it) for it in left[-2:0:-1]]  # 0 .. 180 on the left, then the right side back to 0
    pts = [to_param(it) for it in loop]
    dense = G.catmull_rom(pts, SPLINE_M, closed=True)
    th_of = {tw[0]: k for k, tw in enumerate(WAIST)}
    marks = [pts[th_of[SIDE_DEG[0]]], pts[th_of[SIDE_DEG[1]]], pts[th_of[180.0]],
             pts[len(left) + len(left) - 2 - th_of[SIDE_DEG[1]]], pts[len(left) + len(left) - 2 - th_of[SIDE_DEG[0]]]]
    idx, dense = _snap(dense, marks)
    order = np.argsort(idx)
    assert list(order) == list(range(5)), ("the waist marks must run round the loop in order", idx)
    outline = _pieces(dense, idx)
    w_front = int(np.argmin(np.linalg.norm(np.asarray(dense) - np.asarray(pts[0]), axis=1)))
    waist = dense[w_front:] + dense[:w_front]
    w_side = {(1, 0): marks[0], (1, 1): marks[1], (-1, 1): marks[3], (-1, 0): marks[4]}
    back_top = marks[2]
    holes, legs, corners = [], [], {}
    for side in (1, -1):
        items = LEG if side == 1 else tuple(mirror(it) for it in LEG)
        lp = [to_param(it) for it in items]
        dense = G.catmull_rom(lp, SPLINE_M, closed=True)
        idx, dense = _snap(dense, [lp[k] for k in LEG_CORNERS])
        assert sorted(idx) == idx or sorted(idx) == idx[1:] + idx[:1], ("leg marks out of order", idx)
        holes.append(_pieces(dense, idx))
        legs.append(dense)
        corners[side] = [lp[k] for k in LEG_CORNERS]
    lines = []
    seams = []
    for side in (1, -1):
        for j in (0, 1):  # side seams: straight in the chart from the waist to the leg
            a, b = w_side[(side, j)], corners[side][1 + j]
            seam = [tuple(np.asarray(a) + (np.asarray(b) - np.asarray(a)) * t) for t in np.linspace(0, 1, 9)]
            lines.append([seam])
            seams.append(seam)
    fm, bm = to_param(("w", FRONT_MID)), to_param(("w", BACK_MID))
    front = G.catmull_rom([corners[-1][0], fm, corners[1][0]], SPLINE_M)
    back = G.catmull_rom([corners[-1][3], bm, corners[1][3]], SPLINE_M)
    k = int(np.argmin(np.linalg.norm(np.asarray(back) - np.asarray(bm), axis=1)))
    back[k] = tuple(bm)
    lines.append([front])
    lines.append([back[:k + 1], back[k:]])
    lines.append([[back_top, tuple(bm)]])  # centre back seam
    # V seam: straight in the chart from the top of each front side seam to the point under the front waist centre
    tip = np.asarray(to_param(("h", (0.0, WAIST[0][1] - V_DROP_M))))
    arms = [[tuple(np.asarray(a) + (tip - np.asarray(a)) * t) for t in np.linspace(0, 1, 9)]
            for a in (marks[0], marks[4])]
    arms[1] = arms[1][::-1]  # the right arm from the tip to the right side seam
    lines.append(arms)
    seams += arms
    yoke = outline[4] + arms[0][1:] + arms[1][1:-1]  # front waist (right to left), down to the tip, up to the right
    # gusset polygon: front seam (right to left), Eve's left fold back, back seam (left to right), right fold forward
    gusset = (front + holes[0][3][::-1][1:] + back[::-1][1:] + holes[1][3][1:])
    return dict(outline=outline, holes=holes, lines=lines, gusset=gusset, yoke=yoke, waist=waist, legs=legs,
                seams=seams)


def classify(p, q, gusset, yoke=()):
    """Panel of a chart point (p, q)."""
    if G.point_in_poly((p, q), gusset):
        return GUSSET
    if yoke and G.point_in_poly((p, q), yoke):
        return YOKE
    phi = abs(math.degrees(math.atan2(q, p)))
    if phi < SIDE_DEG[0]:
        return FRONT
    if phi < SIDE_DEG[1]:
        return SIDE_L if q > 0 else SIDE_R
    return BACK_L if q > 0 else BACK_R


def build_sheet(trees, chart, lay):
    """The fitted panel sheet: meshed on the skin, bridged over the hollows, the crease kept, moved off the body.
    Returns (sheet dict, stats)."""
    from mathutils.kdtree import KDTree

    stats = {}
    spots = [(chart.param(p), r) for p, r in CREASE_SPOTS]
    sh = G3.sheet(chart, lay["outline"], lay["lines"], FINE_M, COARSE_M, BAND_M, spots, lay["holes"])
    G3.refine(chart, sh)
    v, f = sh["v"], sh["f"]
    edge = sorted({i for lp in G3.boundary_loops(f) for i in lp})
    rays = np.array([chart.out(*t) for t in sh["th_z"]])
    lift = G3.bridge(v, f, edge, rays, BRIDGE_STEPS)  # along the chart rays: the sheet stays a height field
    v = v + rays * lift[:, None]
    n = G3.smooth_normals(v, f, NORMAL_RINGS)
    shape = np.array([crease(t[0], p[1]) for t, p in zip(sh["th_z"], v)])
    stats["bridge_max_mm"] = round(float(lift.max()) * 1000, 2)
    sh["lift"] = lift
    kd = KDTree(len(edge))
    for k, i in enumerate(edge):
        kd.insert(v[i], k)
    kd.balance()
    off = np.array([outer_offset(kd.find(p)[2], math.hypot(*t)) for p, t in zip(v, sh["th_z"])])
    v += n * (off + shape)[:, None]
    v = fair(v, f, edge, FAIR_STEPS)
    legs = sorted([lp for lp in G3.boundary_loops(f) if v[lp, 2].min() < GUSSET_LOW_M], key=lambda lp: -v[lp, 1].mean())
    assert len(legs) == 2, ("two leg openings under the gusset", len(legs))
    v, drop = gusset_bridge(v, [v[lp] for lp in legs])
    stats["bridge_drop_mm"] = round(float(drop.max()) * 1000, 2)
    sh["bridged"] = np.nonzero(drop > BRIDGE_OFF_M)[0]
    near = drop > 0.0  # the chord's sheet and BRIDGE_FAIR_RINGS rings round it, the leg edges kept
    i, j = G3.neighbours(f)
    for _ in range(BRIDGE_FAIR_RINGS):
        near[i[near[j]]] = True
    near[edge] = False
    v = fair(v, f, np.nonzero(~near)[0], BRIDGE_FAIR)
    sh["mirror"] = bridge_mirror(v, [v[lp] for lp in legs], np.nonzero(drop > 0.0)[0])
    stats["sheet_pushed"] = G3.push_out(v, range(len(v)), trees["clear"], CLEAR_M + SHEET_T, bra.PUSH_PASSES)
    stats["seam_sunk"] = G3.sink_seams(v, f, sh["region"], SEAM_SINK_M)
    G3.push_out(v, range(len(v)), trees["clear"], CLEAR_M + SHEET_T, bra.PUSH_PASSES)
    sh["v"] = v
    return sh, stats


def build(body):
    """The SBO brief on the covered body (Blender object). Returns (Garment, stats, chart, sheet, trees)."""
    from mathutils import Vector

    trees, W, cover = G3.body_trees(body)
    chart = GussetChart(trees["skin"], CENTRE, SCALE, over=trees["cover"], over_m=COVER_M)

    def to_param(item):
        kind, a = item
        if kind == "w":
            return chart.param(a)
        if kind == "g":  # under the crotch: the ray through (x, y) on the gusset chart's plane
            return G3.SphereChart.param(chart, (a[0], a[1], GUSSET_AXIS_M[0]))
        th = math.radians(a[0])
        hit = trees["torso"].ray_cast(Vector((CENTRE[0], CENTRE[1], a[1])), Vector((math.cos(th), math.sin(th), 0.0)),
                                      0.5)[0]
        assert hit is not None, ("brief landmark ray missed the body", a)
        return chart.param(hit)

    lay = layout(to_param)
    sh, stats = build_sheet(trees, chart, lay)
    stats["chart_blend_miss"] = chart.blend_miss
    assert chart.blend_miss == 0, ("the gusset chart jumps to the sphere's point in its blend zone", chart.blend_miss)
    pts, fo, fi, rim, loops = G3.solidify(sh["v"], sh["f"], SHEET_T, trees["clear"], CLEAR_M, bra.PUSH_PASSES)
    m = len(sh["v"])
    sh["v"] = pts[:m]
    assert len(loops) == 3, ("the brief must be open at the waist and the two legs only", len(loops))
    surface = G3.Surface(chart, sh["v"], sh["f"], extend=sh["th_z"])
    g = G3.Garment()
    votes = {}
    for k, r in enumerate(sh["region"]):
        c = sh["th_z"][sh["f"][k]].mean(0)
        votes.setdefault(int(r), []).append(classify(c[0], c[1], lay["gusset"], lay["yoke"]))
    panel_of = {r: max(set(c), key=c.count) for r, c in votes.items()}
    assert sorted(panel_of.values()) == list(PANEL_PARTS), ("one region per panel", panel_of)
    g.add_sheet(pts, fo, fi, rim, loops, sh["f"], sh["region"], panel_of, SHEET_T, CHUNK_M)
    for k, share in sh["mirror"].items():  # outer and inner side
        for j in (k, m + k):
            p = g.v[j]
            g.blend[j] = ((tuple(p), 1.0 - share), ((p[0], -p[1], p[2]), share))

    def inside_waist(at, step):
        return G.point_in_poly(tuple(np.asarray(at) + step * 0.002), lay["waist"])

    # the waist binding, starting at the logo's island
    a0 = int(np.argmin([abs(math.remainder(math.atan2(q, p) - math.radians(LOGO_DEG[0]), 2 * math.pi))
                        for p, q in lay["waist"]]))
    wl = lay["waist"][a0:] + lay["waist"][:a0]
    band_path = G3.even_path(surface, wl + wl[:1], BIND_STEP_M)[:-1]
    keep_off = (trees["clear"], CLEAR_M - bra.BIND_PUSH_M)  # the bindings end CLEAR_M off (BIND_PUSH_M past it)
    bind_runs = [bra.binding(g, surface, band_path, inside_waist, CHUNK_M, (BIND, PIPE), keep_off)]
    _, f0, isl = bind_runs[0][:3]

    def band_point(deg):
        k = int(np.argmin([abs(math.remainder(math.atan2(q, p) - math.radians(deg), 2 * math.pi))
                           for p, q in band_path]))
        i0, i1 = (k - 1) % len(band_path), (k + 1) % len(band_path)
        at = np.asarray(band_path[k])
        perp = chart.across(at, np.asarray(band_path[i1]) - np.asarray(band_path[i0]), surface.at)
        if not inside_waist(at, perp):
            perp = -perp
        c = at + perp * BIND_IN
        nn = surface.normal(*c)
        tang = surface.at(*band_path[i1]) - surface.at(*band_path[i0])
        return surface.at(*c), nn, tang / np.linalg.norm(tang), k

    p_l, n_l, _, k_l = band_point(LOGO_DEG[1])
    s_band = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff([chart.point(*p) for p in band_path], axis=0), axis=1))]
    assert s_band[k_l] < CHUNK_M, "the logo must sit in the band's first UV island"
    first = [f0 + j for j, i in enumerate(isl) if i == isl[0]]
    g.logo = (isl[0],) + g.uv_frame(first, p_l + n_l * (BIND_LIFT + BIND_T), n_l) + (LOGO_H_M,)
    # leg openings: the same binding over each edge
    leg_f0 = len(g.f)  # the leg bindings' faces from here on
    for leg, hole in zip(lay["legs"], lay["holes"]):
        poly = [p for pc in hole for p in pc[:-1]]

        def outside_hole(at, step, poly=poly):
            return not G.point_in_poly(tuple(np.asarray(at) + step * 0.002), poly)

        path = G3.even_path(surface, leg + leg[:1], BIND_STEP_M)[:-1]
        bind_runs.append(bra.binding(g, surface, path, outside_hole, CHUNK_M, (BIND, PIPE), keep_off))
    # the sheet under the leg bindings follows them (bra.seat): outer side and inner side together
    stats.update({"seat_" + k: x for k, x in bra.seat_sheet(g, m, [r[0] for r in bind_runs[1:]], SEAT_LIFT_M,
                                                             trees["clear"], CLEAR_M, bra.PUSH_PASSES).items()})
    # posed, the sheet under a leg binding moves with it (underwear.settle_brief): each sheet vertex (outer side, and
    # its inner side) within FOLLOW_M of a leg binding face follows that face at its nearest point
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc

    leg_f = [list(g.f[i]) for i in range(leg_f0, len(g.f)) if g.part[i] == BIND]
    leg_tree = BVHTree.FromPolygons([Vector(p) for p in g.v], leg_f)
    g.follow = []
    for i in range(m):
        loc, _, fi, d = leg_tree.find_nearest(Vector(g.v[i]))
        if loc is not None and d < FOLLOW_M:
            bw = [float(b) for b in poly_3d_calc([Vector(g.v[j]) for j in leg_f[fi]], loc)]
            g.follow += [(i, leg_f[fi], bw), (m + i, leg_f[fi], bw)]
    stats["follow_verts"] = len(g.follow)
    g.bridge = [int(i) for i in sh["bridged"]] + [m + int(i) for i in sh["bridged"]]  # outer and inner side
    tied = {k for k, _, _ in g.follow}
    bridged = set(sh["bridged"].tolist())
    edge = np.zeros(m, bool)  # the sheet within SPAN_RINGS rings of a leg binding keeps its own weights
    edge[[k for k in tied if k < m]] = True
    i, j = G3.neighbours(sh["f"])
    for _ in range(SPAN_RINGS):
        edge[i[edge[j]]] = True
    span = [i for i in range(m)
            if i in bridged and i not in tied or not edge[i] and span_lift(sh["v"][i], sh["lift"][i])]
    g.span = [k for i in span for k in (i, m + i)]
    stats["span_verts"] = len(g.span)
    # light seam cords on the side seams (from under the waist binding to under the leg binding) and on the V seam
    seam_r = PIPE_R * 0.75
    cord = G.circle(seam_r, 5)
    for seam in lay["seams"]:
        path = G3.even_path(surface, seam, STEP_M)
        v, f, uv, ch = G3.strip(surface, path, cord, 0.0, seam_r * 0.3, 1, False, CHUNK_M)
        g.add_strip(v, G3.cap_ends(v, f, 5, len(path)), uv + G3.cap_uvs(cord), ch, SEAM_PIPE)
    # a gold slider on the band over each hip: a rounded frame with a middle bar
    hw = g.new_island()
    for side in (1, -1):
        c, nn, tang, _ = band_point(side * SLIDER_DEG)
        across = np.cross(nn, tang)
        top = c + nn * (BIND_LIFT + BIND_T + HW_GAP)
        v, f, uv = G3.wire_loop(top, tang, across, nn, SLIDER)
        g.add(v, f, uv, HARDWARE, anchor=c, island=hw)
        half = SLIDER[1] / 2
        v, f, uv = G3.bar(top + nn * SLIDER[3] - across * half, top + nn * SLIDER[3] + across * half, nn, SLIDER[3])
        g.add(v, f, uv, HARDWARE, anchor=c, island=hw)
    stats["tris"] = g.tris()
    for k, name in enumerate(PART_NAMES):
        stats["tris_" + name] = sum(len(fc) - 2 for fc, p in zip(g.f, g.part) if p == k)
    widths = bind_widths([r[0] for r in bind_runs])
    stats["bind_width_mm"] = [round(float(x) * 1000, 2) for x in widths]
    a = [x for x, _ in bra.BIND_PROFILE]
    stats["bind_twist_deg"] = [round(bra.twist_deg(r[0], len(a), int(np.argmax(a)), int(np.argmin(a))), 1)
                               for r in bind_runs]
    assert max(stats["bind_twist_deg"]) <= bra.TWIST_MAX_DEG, ("a binding twists", stats["bind_twist_deg"])
    assert BIND_W - BIND_W_TOL <= widths[0] and widths[1] <= BIND_W + BIND_W_TOL, ("binding width", widths)
    st = gusset_stations([r[0] for r in bind_runs[1:]])
    stats["gusset_mm"] = [[x, round(float(o) * 1000, 1), round(float(gap) * 1000, 1)] for x, o, gap in st]
    assert all(gap >= GUSSET_GAP_M for _, _, gap in st), ("gusset fabric between the leg bindings", stats["gusset_mm"])
    run = [(x, o) for x, o, _ in st if GUSSET_RUN_X[0] <= x <= GUSSET_RUN_X[1]]
    assert all(outer_range(x)[0] <= o <= outer_range(x)[1] for x, o in run), ("gusset outer width", stats["gusset_mm"])
    stats["pipe_lift_mm"] = round(max(r[3] for r in bind_runs) * 1000, 2)
    stats["pipe_seat_mm"] = max(r[4] for r in bind_runs)
    stats["pipe_slope_mm"] = max(r[6] for r in bind_runs)
    stats["pipe_unseen"] = [r[5] for r in bind_runs]
    assert not any(stats["pipe_unseen"]), ("the body hides the leg piping from below", stats["pipe_unseen"])
    for name, k in (("centre", None), ("inner", int(np.argmax(a))), ("outer", int(np.argmin(a)))):
        stats["corner_turn_deg_" + name] = [round(corner_turn_deg(r[0], k), 1) for r in bind_runs[1:]]
    assert max(stats["corner_turn_deg_centre"]) <= CORNER_TURN_DEG, ("the front gusset corner kinks", stats)
    stats["front_width_mm"] = [round(front_width(r[0]) * 1000, 2) for r in bind_runs[1:]]
    assert max(stats["front_width_mm"]) <= (BIND_W + BIND_W_TOL) * 1000, ("a leg binding shows wide from the front",
                                                                          stats["front_width_mm"])
    return g, stats, chart, sh, trees


def uv_layout(g, margin=0.002):
    """The brief's UVs (garment3d.uv_layout): the gold (hardware, piping) squeezed into patches, the inner side small.
    Returns uv units per metre."""
    return G3.uv_layout(g, flat=(HARDWARE, PIPE), inner_scale=0.05, margin=margin)
