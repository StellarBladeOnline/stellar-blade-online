#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The SBO bra: a panelled sport crop in the Stellar Blade style, built on the covered body (underwear.py runs it).

World metres, +X front, +Y Eve's left, Z up. Angles th in the chart of garment3d (0 = front centre).
Panels (one sheet, cut by seams): a centre gore, per side an upper cup and a lower cup split by a diagonal seam
under the nipple, and a wing from the side seam round to the back centre seam.
Edges: the top edge (neckline, armholes, back) carries a 12 mm binding with a 1.6 mm gold piping on its outer edge.
The bottom edge sits under an 18 mm elastic underband (closed shell, rolled edges). The gore sides and the
diagonal cup seams carry a 1.6 mm piping. Straps (12 mm) run from a gold ring at each cup peak, over the bust apex,
straight up over the middle of the trapezius and straight down the back to the back binding, with a gold slider on
the back. A gold medallion sits on the band at the front centre.
The sheet bridges the cleavage and the fold under the breasts (garment3d.hull_field) and shows the nipple as a
soft point (garment3d.soft_point). Its seams sink SEAM_SINK_M toward the skin. It is SHEET_T thick (a closed shell,
garment3d.solidify), its rim under the binding and the band. Every part keeps CLEAR_M off the skin and the cover.
The straps take the cup's weights at the ring and the trapezius area's (underwear.STRAP_AREA) from STRAP_BLEND_M on.
"""
import math

import numpy as np

import garment as G
import garment3d as G3

AXIS = (0.03, 0.0)  # chart axis (x, y): the middle of the chest section
CHART_TH = np.radians(np.arange(-180.0, 180.01, 0.5))
CHART_Z = np.arange(1.212, 1.402, 0.001)
Z_BOTTOM = 1.226  # sheet bottom edge, under the middle of the underband
# top edge (th degrees, z) on Eve's left, mirrored: from the cleavage in front view one curve rising over the cup to
# its highest point right under the strap ring (at the ring's |y|), down under the arm (the armpit skin follows the
# upper arm above z 1.29) and level across the back. TOP_3F (task 3f) rises to the ring at RING_RAISE_M 0. TOP (task
# 3g, drawn for the ring RING_RAISE_TOP_M higher) is in front view a 5 mm round at the gore, then one circle (radius
# about 100 mm) that comes level under the ring, so over |y| 0.03-0.09 it is no lower than 3c's cup top (COVER_3C).
# The ring sits at chart 84.5 deg, the peak under it at 82 deg: the breast top recedes above the bust, so the ring's
# vertical line runs back round the chest as it rises. Past the peak the edge turns down over a 20 mm round into
# the armhole. top_curve() picks one by RING_RAISE_M (a raise between scales TOP).
TOP_3F = ((0.0, 1.318), (8.0, 1.322), (13.6, 1.3321), (19.5, 1.3406), (25.6, 1.3475), (31.6, 1.3527),
          (37.8, 1.3562), (44.9, 1.3581), (50.5, 1.3585), (56.0, 1.3575), (62.0, 1.3535), (67.0, 1.344),
          (72.0, 1.315), (90.0, 1.280), (110.0, 1.272), (140.0, 1.268), (180.0, 1.264))
TOP = ((0.0, 1.318), (1.8, 1.3204), (2.8, 1.3249), (3.9, 1.3293), (5.1, 1.3336), (6.6, 1.3378), (8.2, 1.3418),
       (10.0, 1.3457), (12.0, 1.3495), (14.2, 1.3531), (16.6, 1.3565), (19.3, 1.3597), (22.3, 1.3627),
       (25.4, 1.3655), (28.6, 1.3682), (31.7, 1.3706), (35.1, 1.3728), (38.8, 1.3748), (43.2, 1.3765),
       (47.9, 1.3781), (53.2, 1.3794), (59.0, 1.3804), (65.7, 1.3813), (72.6, 1.3819), (78.3, 1.3822), (82.2, 1.3823),
       (84.1, 1.3819), (86.0, 1.3807), (87.5, 1.3789), (88.7, 1.3763), (89.6, 1.373), (90.3, 1.3695),
       (90.9, 1.3616), (91.4, 1.3537), (91.9, 1.3458), (92.2, 1.3379), (92.5, 1.33), (93.0, 1.322), (93.6, 1.3143),
       (95.0, 1.300), (98.0, 1.287), (102.0, 1.279), (110.0, 1.272), (140.0, 1.268), (180.0, 1.264))
# 3c's cup top in front view (|y|, z) on the B2 body, measured as task 3f's table: the inner cup stays no lower. Only
# 3c's fabric edge: at |y| 0.04-0.06 its table sampled 3c's ring and tab (3c's rings sat inboard), not the edge
COVER_3C = ((0.03, 1.3370), (0.07, 1.3778), (0.08, 1.3733), (0.09, 1.3678))
GORE_DEG = (10.0, 5.5)  # gore side at the bottom edge and at the top edge
SIDE_DEG = (68.0, 70.0)  # side seam at the bottom and at the top edge
DIAG = ((None, 1.262), (38.0, 1.279), (None, 1.298))  # diagonal cup seam: from the gore side to the side seam
STRAP_DEG, BACK_STRAP_DEG = 62.0, 119.0  # strap ring over the bust apex, strap end on the back top edge (|y| 0.098)
# the ring's vertical line: the |y| of the chart point STRAP_DEG, Z_RING_3F_M (task 3f's ring). On the built body
# that is |y| 0.0974 (left) and 0.0972 (right): 3.6 / 4.4 mm inside the pasty centres (|y| 0.1010 / 0.1016) in front
# view. The ring's centre sits on that line at chart height z_ring() (ring_frame), above the edge's peak.
# RING_RAISE_M is the ring height: 0 gives back task 3f's ring (z 1.369) and cup top (TOP_3F), RING_RAISE_TOP_M
# TOP. A raise between scales TOP: the front_shape and cover gates are only drawn for those two. z_ring() reads
# RING_RAISE_M when it is called; Z_RING_M is its value at import.
Z_RING_3F_M, RING_RAISE_M, RING_RAISE_TOP_M = 1.3675, 0.020, 0.020


def z_ring():
    """The ring centre's chart height for the current RING_RAISE_M."""
    return Z_RING_3F_M + RING_RAISE_M


Z_RING_M = z_ring()
TOP_GORE_Z_M = 1.318  # TOP's height at the gore (th 0)
# the cup top in front view (top_front, front_shape): the edge's highest point within FRONT_PEAK_M of the ring's |y|,
# no dip on the way up, over FRONT_RISE[0] of its run from FRONT_FROM_DEG to the ring it climbs at least
# FRONT_RISE[1] degrees (no level shelf) and it turns at most FRONT_TURN_DEG between 2 mm chords (no corner)
FRONT_PEAK_M, FRONT_RISE, FRONT_TURN_DEG, FRONT_FROM_DEG = 0.003, (0.75, 5.0), 8.0, 10.0
# panel mesh: FINE_M within BAND_M of an edge or a seam (and over the nipple spots), COARSE_M inside
FINE_M, COARSE_M, BAND_M, SPOT_M = 0.003, 0.006, 0.015, 0.012
CLEAR_M = 0.0008  # every part off the skin and the cover (the sheet's inner side)
SHEET_T = 0.0006  # sheet thickness: its outer side stands CLEAR_M + SHEET_T off
SEAM_SINK_M = 0.0003  # seam lines sink this far toward the skin
GORE, UPPER_L, UPPER_R, LOWER_L, LOWER_R, WING_L, WING_R = range(7)
PANEL_NAMES = ("gore", "upper_l", "upper_r", "lower_l", "lower_r", "wing_l", "wing_r")
# edge treatments (metres)
BAND_W, BAND_T, BAND_LIFT = 0.018, 0.0012, 0.0002  # underband: width, shell thickness, over the sheet
BIND_W, BIND_T, BIND_LIFT, BIND_IN = 0.012, 0.0010, 0.0006, 0.0055  # binding: centre this far inside the edge
PIPE_R, PIPE_SIDES = 0.0008, 6
RUN_FAIR = 6  # Taubin passes along a binding run (smooth_rings)
# fair_roll: rings of the Gaussian that spreads a twist along a run (3 left the brief's leg bindings 15.1 degrees per
# 10 mm at the front gusset corner, 4 gives 12.9; 5 lifts the piping 1.2 mm off a fold, 8 kinks the corner 9.5 degrees
# per ring)
ROLL_SIGMA = 4.0
TWIST_SPAN_M, TWIST_MAX_DEG = 0.010, 15.0  # a binding twists at most this over any span of its run (twist_deg)
BIND_PUSH_M = 0.0001  # a binding kept off a crease keeps this over the clearance (the built skin differs)
PUSH_PASSES = 4  # push_out passes for a binding kept off a crease: a move off one wall can bring it nearer the other
# where a crease squeezes a binding's outer edge its rings first turn whole about their inner edge, the outer edge
# toward the body (into the crease, BIND_TURN_DEG at most: turn_rings), then lift whole to BIND_SQUEEZE_M short of the
# clearance, then the verts still closer push out (the band narrows by about this, so it stays in BIND_W +- 0.5 mm)
BIND_TURN_DEG, BIND_SQUEEZE_M = 20.0, 0.00045
TURN_REACH = 7  # a ring's turn reaches this many rings each way, tapered
BIND_PROFILE = G.rounded_profile(BIND_W, BIND_T, 2, 2)
# the piping's centre: PIPE_EDGE (across, height) of the binding's outer tip, half its section wrapped round the edge.
# Where a ring turned into a crease (keep_off) the piping slides onto the band's top, PIPE_TOP from the tip (its outer
# side 2.2 mm in, its lowest 0.5 mm sunk), full from PIPE_TOP_DEG of turn: from below the thigh over the crease hides
# the band's outer 2 mm (brief mask renders, crotchbelow's lower half: gold on 63 rows on the edge, 126 at 2 mm in,
# 351 at 3 mm). It turns, lifts and slides with the band, then each ring's piping centre goes onto its place over the
# band's final ring (push_out moved some band verts alone, by up to 0.4 mm). Before it lifts off a fold each lies
# within PIPE_SEAT_M of its place (pipe_seat_mm; R70: 0.4 mm)
PIPE_EDGE, PIPE_TOP, PIPE_TOP_DEG, PIPE_SEAT_M = (-0.4 * PIPE_R, 0.0), (0.003, PIPE_R), 8.0, 0.0004
# where the band faces down (its top's normal within PIPE_DOWN_DEG of straight down: under the crotch from x 0 back to
# the back gusset corner; the front corner's rings face 38-50 degrees off it and are seen from the front) and the body
# hides its outer edge from below (pipe_hidden: straight under plus PIPE_VIEW_DEG toward the front, the crotchbelow
# camera's tilt) the piping goes further onto its top: its centre PIPE_GAP_M plus its radius past the hidden
# part, PIPE_IN_MAX_M from the tip at most. The run's need is spread over PIPE_SPREAD rings each way (the largest
# within them, then a Gaussian over them), so the piping leaves the edge in one even line. R69: 12 rings (task 3h: 6)
# take the S where it leaves the edge (x 0 to -0.015) over twice the run, its slide at most PIPE_SLOPE_MM per 10 mm
# (pipe_slope_mm: 1.0 here, 1.83 with 6). A longer fade alone (6 rings held, 12 faded) left a hidden ring at a run's
# end 5 % short of its need. On b6 the thigh hid up to 3.5 mm from straight under (x -0.03 to -0.01)
# and up to 5 mm from crotchbelow (x -0.09 to -0.07)
PIPE_DOWN_DEG, PIPE_VIEW_DEG, PIPE_VIEW_M = 37.0, 19.4, 0.05
PIPE_GAP_M, PIPE_IN_MAX_M, PIPE_SPREAD, PIPE_SLOPE_MM = 0.0002, 0.005, 12, 1.5
# seat: the sheet under a binding comes SEAT_RAMP_M inside its inner edge in to it (points within SEAT_REACH_M of a
# ring's middle); past its outer tip it tucks under it, across positions from TUCK_M[1] before TUCK_M[0] inside the
# tip on closing in softly
SEAT_RAMP_M, SEAT_REACH_M, TUCK_M = 0.004, 0.012, (0.0003, 0.001)
SEAT_LIFT_M = 0.0001  # the cup sheet sits this far under the top binding's underside (seat, build)
STRAP_W, STRAP_T, STRAP_CLEAR = 0.012, 0.0010, 0.0017  # the centre line this far off: the edges keep 0.8 mm
STRAP_BLEND_M = 0.03  # along this much of each strap end the weights blend from the skin under it to the strap's
RING = (0.014, 0.010, 0.003, 0.001)  # strap ring centre line w x h, corner radius, wire radius (2 mm section)
SLIDER = (0.016, 0.008, 0.002, 0.0008)
HW_GAP = 0.002  # hardware sits this far off the fabric under it
# the strap's front end wraps the ring's top bar: its inner side this far off the wire's axis (the wire radius and a
# 0.2 mm gap), then a tail this long runs down behind it (sewn back on the strap)
WRAP_R, WRAP_TAIL_M = RING[3] + 0.0002, 0.007
MEDAL_R, MEDAL_T = 0.010, 0.003
STEP_M = 0.008  # sweep ring spacing along a path
# the top binding's rings: every TOP_STEP_M (8 mm rings facet the 20 mm round into the armhole and bead its piping)
TOP_STEP_M = 0.004
# R68: the top binding is as wide as task 3c's ring by ring (top_width). TOP_W_3C: 3c's built binding on Eve's left,
# (chart angle degrees, width mm) per ring (each ring's widest span, fix-t3h bw3c). 3c's top edge rose from the gore
# (th 0) to its peak at th 41, came down round the armhole to th 89.8 and ran on level to the back (180): TOP_KEYS_3C.
# The current top edge has its own peak and round end (top_keys: the round ends where the edge falls under
# TOP_ROUND_SHARE of the peak's height over the back, 3c's share at th 89.8); 3c's angles are mapped onto them piece
# by piece. So the band is 12.9 mm at the gore, widest (30.8 mm) on the rise to the peak, about 20 mm under the ring,
# 12-15.4 mm round the armhole and 12-13.6 mm across the back. Each built ring past TOP_W_GORE_DEG keeps within
# TOP_W_TOL_M of it, faired as the rings are
TOP_W_3C = ((3.0, 12.93), (6.8, 13.30), (10.4, 14.01), (13.2, 14.33), (15.3, 14.59), (17.2, 15.10), (19.0, 15.84),
            (20.8, 17.02), (23.0, 18.43), (25.3, 20.36), (27.6, 22.73), (29.9, 25.01), (32.3, 27.85), (35.1, 30.75),
            (38.9, 29.76), (42.7, 27.74), (44.7, 23.66), (46.5, 20.60), (48.5, 20.48), (50.5, 19.49), (52.5, 18.89),
            (54.5, 18.55), (56.6, 18.00), (58.5, 17.41), (60.3, 16.86), (62.0, 16.31), (63.7, 15.74), (65.5, 15.29),
            (67.5, 14.86), (69.8, 14.30), (72.1, 13.81), (74.3, 13.38), (76.3, 12.86), (78.2, 12.55), (80.0, 13.00),
            (81.7, 14.26), (83.5, 15.35), (86.0, 13.59), (89.8, 11.94), (94.4, 12.13), (99.0, 12.21), (103.4, 12.33),
            (107.5, 12.52), (111.7, 12.76), (115.8, 13.06), (120.1, 13.38), (124.2, 13.61), (128.4, 13.62),
            (132.4, 13.58), (136.4, 13.37), (140.4, 13.16), (144.5, 13.02), (149.0, 12.92), (153.6, 12.84),
            (158.5, 12.81), (163.4, 12.79), (168.4, 12.57), (173.7, 12.58), (179.3, 12.77))
TOP_KEYS_3C, TOP_ROUND_SHARE, TOP_W_TOL_M, TOP_W_GORE_DEG = (0.0, 41.0, 89.8, 180.0), 0.131, 0.001, 3.0
# 3c's width on the round into the armhole under the strap ring (th 80-90) is wider than the round's radius: square to
# the edge the rings crossed before their inner tips and the band folded there (task 3i: a pinched square corner, its
# inner edge running back 0.38 of a ring step). The rings fan out there instead (garment3d.fan_frames): their inner
# tips step on at least BIND_FAN of the edge's step. The top edge keeps R62's round and each ring 3c's width (R68)
BIND_FAN = 0.3
# 3c's steep fall past its peak lands in one ring step there (28.4 to 21.0 mm): fanned rings that change length that
# much still fold (their inner tips step back). The width changes TOP_W_STEP_M at most from ring to ring (limit_steps:
# the two rings of a larger step move toward each other by equal shares, so the band keeps its area)
TOP_W_STEP_M = 0.0015


def mirror(pts):
    return [(-t, z) for t, z in pts]


def _cr(points, step):
    """Catmull-Rom through (th degrees, z) points in a metric-ish space (0.1 m per radian)."""
    p = [(math.radians(t) * 0.1, z) for t, z in points]
    return [(math.degrees(a / 0.1), z) for a, z in G.catmull_rom(p, step)]


def top_curve():
    """The whole top edge, th from -180 to 180 (degrees), z. RING_RAISE_M 0 gives TOP_3F, RING_RAISE_TOP_M gives TOP.
    A raise between scales TOP's height over the gore (TOP_GORE_Z_M) so its peak keeps TOP's gap under the ring."""
    def curve(table):
        return _cr(mirror(table[::-1])[:-1] + list(table), 0.001)

    if not RING_RAISE_M:
        return curve(TOP_3F)
    new = curve(TOP)
    if RING_RAISE_M == RING_RAISE_TOP_M:
        return new
    peak = max(z for _, z in new)
    k = (RING_RAISE_M - RING_RAISE_TOP_M + peak - TOP_GORE_Z_M) / (peak - TOP_GORE_Z_M)
    return [(t, TOP_GORE_Z_M + (z - TOP_GORE_Z_M) * k if z > TOP_GORE_Z_M else z) for t, z in new]


def top_keys(top):
    """The top edge's key angles (degrees, Eve's left): the gore (0), its peak, the end of its round into the armhole
    (where it first falls under TOP_ROUND_SHARE of the peak's height over its height at the back) and the back (180)."""
    t = np.array([p[0] for p in top])
    z = np.array([p[1] for p in top])
    t, z = t[t >= 0.0], z[t >= 0.0]
    i = int(np.argmax(z))
    j = i + int(np.argmax(z[i:] < z[-1] + TOP_ROUND_SHARE * (z[i] - z[-1])))
    return 0.0, float(t[i]), float(t[j]), 180.0


def top_width(th_deg, top):
    """The top binding's width (metres) at chart angle th_deg (either side) of the top edge top: TOP_W_3C at 3c's angle
    for th_deg (top_keys mapped onto TOP_KEYS_3C piece by piece)."""
    old = np.interp(abs(th_deg), top_keys(top), TOP_KEYS_3C)
    return float(np.interp(old, [t for t, _ in TOP_W_3C], [w for _, w in TOP_W_3C])) / 1000


def limit_steps(w, most):
    """A closed run's per-ring widths w with no step from ring to ring over most: the two rings of a larger step
    each move half its excess toward the other, pass by pass. The sum stays."""
    w = np.array(w, float)
    for _ in range(10000):
        d = np.roll(w, -1) - w
        k = np.nonzero(np.abs(d) > most + 1e-12)[0]
        if not len(k):
            return w
        k = k[np.argmax(np.abs(d[k]))]
        e = (abs(d[k]) - most) / 2 * np.sign(d[k])
        w[k] += e
        w[(k + 1) % len(w)] -= e
    raise AssertionError("limit_steps does not settle")


def z_top(th_deg, top):
    ths = [p[0] for p in top]
    return float(np.interp(th_deg, ths, [p[1] for p in top]))


def top_front(point, top, th_max=SIDE_DEG[1]):
    """The cup top in front view: (y, z) arrays of the top edge on Eve's left from the gore's top (GORE_DEG) out to
    th_max degrees (default the side seam's top, SIDE_DEG), point(th radians, z) giving the edge's world point."""
    p = np.array([point(math.radians(t), z) for t, z in top if GORE_DEG[1] <= t <= th_max])
    return p[:, 1], p[:, 2]


def cover_margin(y, z, table=COVER_3C):
    """The least height (metres) of the front view (y, z) of the cup top over the table's points (|y|, z): negative
    where the top lies lower than the table."""
    y, z = np.abs(np.asarray(y, float)), np.asarray(z, float)
    order = np.argsort(y)
    return float(min(np.interp(ty, y[order], z[order]) - tz for ty, tz in table))


def front_shape(y, z, y_ring, y_from=None):
    """How the front view (y, z) of the cup top meets FRONT_*, up to the ring's |y| y_ring. Returns (peak: the y of
    its highest point less y_ring, dip: the most it falls on the way to the ring, rise: the least climb in degrees
    over FRONT_RISE[0] of the run from y at FRONT_FROM_DEG (y_from: that start's y) to the ring, turn: the largest
    turn in degrees between 2 mm chords up to the ring), all in metres and degrees."""
    y, z = np.asarray(y, float), np.asarray(z, float)
    near = y <= y_ring + 0.02  # the run up to the ring and a little past it: the peak may lie just outside
    peak = float(y[near][np.argmax(z[near])] - y_ring)
    up = y <= y_ring
    dip = float((np.maximum.accumulate(z[up]) - z[up]).max())
    s = np.r_[0.0, np.cumsum(np.hypot(np.diff(y[up]), np.diff(z[up])))]
    at = np.arange(0.0, s[-1], 0.002)
    ys, zs = np.interp(at, s, y[up]), np.interp(at, s, z[up])
    ang = np.degrees(np.arctan2(np.diff(zs), np.diff(ys)))
    y0 = y[0] if y_from is None else y_from
    span = (ys[1:] >= y0) & (ys[1:] <= y0 + FRONT_RISE[0] * (y_ring - y0))
    return peak, dip, float(ang[span].min()), float(np.abs(np.diff(ang)).max())


def gore_th(z, top):
    zt = z_top(GORE_DEG[1], top)
    return GORE_DEG[0] + (GORE_DEG[1] - GORE_DEG[0]) * (z - Z_BOTTOM) / (zt - Z_BOTTOM)


def diag_curve(top):
    z0, z2 = DIAG[0][1], DIAG[2][1]
    a = (gore_th(z0, top), z0)
    c = (np.interp(z2, [Z_BOTTOM, z_top(SIDE_DEG[1], top)], SIDE_DEG), z2)
    return _cr([a, DIAG[1], c], 0.001)


def side_th(z, top, diag):
    zk = diag[-1][1]
    return float(np.interp(z, [Z_BOTTOM, zk, z_top(SIDE_DEG[1], top)], [SIDE_DEG[0], diag[-1][0], SIDE_DEG[1]]))


def classify(th_deg, z, top, diag):
    """Panel index of a point of the sheet."""
    a, left = abs(th_deg), th_deg >= 0
    if a < gore_th(z, top):
        return GORE
    if a < side_th(z, top, diag):
        zd = float(np.interp(a, [p[0] for p in diag], [p[1] for p in diag]))
        return (UPPER_L if left else UPPER_R) if z > zd else (LOWER_L if left else LOWER_R)
    return WING_L if left else WING_R


def layout():
    """Outline pieces and seam lines of the sheet in (th degrees, z), see garment3d.sheet (radians there)."""
    top = top_curve()

    def seg_bottom(a, b):
        n = max(2, int(abs(b - a) / 0.5))
        return [(a + (b - a) * k / n, Z_BOTTOM) for k in range(n + 1)]

    def vertical(t, z0, z1):
        n = 20
        return [(t, z0 + (z1 - z0) * k / n) for k in range(n + 1)]

    diag = diag_curve(top)
    g0, g1, s0, s1 = GORE_DEG[0], GORE_DEG[1], SIDE_DEG[0], SIDE_DEG[1]
    z180 = z_top(180.0, top)
    top_rl = [p for p in top[::-1]]  # 180 down to -180

    def top_piece(a, b):  # along the top from th a down to th b (a > b)
        return [(a, z_top(a, top))] + [p for p in top_rl if b < p[0] < a] + [(b, z_top(b, top))]

    outline = [seg_bottom(-180.0, -s0), seg_bottom(-s0, -g0), seg_bottom(-g0, g0), seg_bottom(g0, s0),
               seg_bottom(s0, 180.0), vertical(180.0, Z_BOTTOM, z180),
               top_piece(180.0, s1), top_piece(s1, g1), top_piece(g1, -g1), top_piece(-g1, -s1),
               top_piece(-s1, -180.0), vertical(-180.0, z180, Z_BOTTOM)]
    zj, zk = diag[0][1], diag[-1][1]
    lines = []
    for sgn in (1, -1):
        j = (sgn * diag[0][0], zj)
        k = (sgn * diag[-1][0], zk)
        gore = [[(sgn * g0, Z_BOTTOM), j], [j, (sgn * g1, z_top(sgn * g1, top))]]
        side = [[(sgn * s0, Z_BOTTOM), k], [k, (sgn * s1, z_top(sgn * s1, top))]]
        dg = [[(sgn * t, z) for t, z in diag]]
        lines += [gore, dg, side]
    return outline, lines, top, diag


def to_rad(pieces):
    return [[(math.radians(t), z) for t, z in pc] for pc in pieces]


# parts of the built bra (part ids after the panels)
BAND, BIND, PIPE, SEAM_PIPE, STRAP, HARDWARE, ENAMEL = range(7, 14)
PART_NAMES = PANEL_NAMES + ("band", "binding", "piping", "seam_piping", "strap", "hardware", "enamel")
PANEL_PARTS = tuple(range(7))
LOGO_DEG = (20.0, 32.0)  # band UV start and the logo centre (th degrees, Eve's left front)
LOGO_H_M = 0.008  # SBO letter height: the inner stitch rows stay off it
LIFT_M = 0.0012  # the field sits this far out before the sheet is meshed (the push-out then has little to do)
NIPPLE_SIGMA_M, NIPPLE_CLEAR_M, NIPPLE_POINT_M = 0.008, 0.0009, 0.0032  # soft point: width, clearance, height
TIP_GAP_M, TIP_R_M = 0.0003, 0.015  # every skin and pasty point within TIP_R_M of a tip keeps TIP_GAP_M off the bra
# the nipple and its areola under the sheet: the field inside 31 mm is a thin plate spline through the ring to 45 mm
# (Chart.smooth_spot). Both edges are radii round the nipple: in Chart.smooth_spot the straight (3D) distance of a
# chart field point from the nipple point, in sheet_disc_mm the distance from the nipple axis in the plane across
# it. PFR's areola cone falls under 0.1 mm by 26 mm: the ring lies 5 mm past it.
SPOT_FIT = (0.031, 0.045)
# no areola disc: between the nipple and the areola edge (SPOT_DISC_M round the axis) the finished sheet less its
# soft point stands at most SPOT_DISC_MAX_MM over its own fair surface (a mean round the axis) and over the body's
# fair surface past the clearance (at every vertex): sheet_disc_mm.
SPOT_DISC_M, SPOT_DISC_MAX_MM = (0.010, 0.026), 0.3
ROW_HULL_DEG = (60.0, 125.0)  # rows bridge across the front (|th| below) and the back (|th| above)
# strap guide rays: x, z, ray along +x (1), -x (-1) or down (0), at the strap's planned |y| (strap_y): up the front of
# the chest (z None: halfway from the strap's start at the ring to STRAP_TOP_Z_M, so the guide never sits next to a
# raised ring), over the shoulder top, down the back
SHOULDER = ((0.20, None, -1.0), (-0.015, None, 0.0), (-0.20, 1.40, 1.0), (-0.20, 1.33, 1.0))
# over the trapezius the strap keeps |y| STRAP_Y_M: the middle between the side of the neck (|y| about 0.055, where
# the shoulder line starts to fall) and the shoulder point (about 0.15, where it drops to the arm). It runs straight
# up from the ring to there and straight down the back to its end (front and back view), x of the shoulder top
# between them (the shoulder top under the strap at about STRAP_TOP_Z_M).
STRAP_Y_M, STRAP_TOP_X_M, STRAP_TOP_Z_M = 0.101, -0.015, 1.445
# in front view the strap's front run (its swept sections' centres from its start past the wrap to the shoulder top)
# leans at most STRAP_CHORD_DEG off vertical over any STRAP_CHORD_M of it (strap_chord_deg)
STRAP_CHORD_M, STRAP_CHORD_DEG = 0.02, 5.0


def nipples(W, cover):
    """The centres of the pasties (the cover vertices over z 1.1 on each side): Eve's left, then right."""
    out = []
    for side in (1, -1):
        idx = [i for i in cover if W[i][2] > 1.1 and W[i][1] * side > 0]
        out.append(W[idx].mean(0))
    return out


def sheet_disc_mm(v, body, centre, axis, clear, point=0.0, sigma=NIPPLE_SIGMA_M):
    """How far (mm) the sheet points v carry a disc in SPOT_DISC_M round the line through centre along axis, less
    their soft point (a Gaussian point metres high, sigma round the axis, along it). In the plane across the axis.
    Returns (band, standoff):
    band: the highest mean over a 2 mm band round the axis of the sheet over its own fair surface (a thin plate
    spline through the sheet's front on the SPOT_FIT ring, garment3d.ring_fit). A round step shows here: the areola's
    edge, the pasty rim.
    standoff: the highest sheet point over the body's fair surface (the same fit through the body points on the
    ring), measured across that surface, less clear. A dome of the body carried into the sheet shows here, as does
    fabric lifted off the breast."""
    from bake import axis_frame

    def fair(p):
        x, y, h = axis_frame(p, centre, axis)
        rho = np.hypot(x, y)
        front = (rho < SPOT_FIT[1]) & (h > -0.05)  # the cup or the breast, not the back
        return x, y, h, rho, front, G3.ring_fit(x, y, h, front & (rho >= SPOT_FIT[0]), G3.Chart.SPOT_BIN_M)

    x, y, h, rho, front, own = fair(v)
    under = fair(body)[-1]
    zone = front & (rho >= SPOT_DISC_M[0]) & (rho < SPOT_DISC_M[1])
    q, r = np.c_[x[zone], y[zone]], rho[zone]
    h = h[zone] - point * np.exp(-r ** 2 / (2 * sigma ** 2))
    e = 1e-4
    tilt = np.hypot(under(q + (e, 0)) - under(q - (e, 0)), under(q + (0, e)) - under(q - (0, e))) / (2 * e)
    band = h - own(q)
    rings = [band[(r >= b) & (r < b + 0.002)] for b in np.arange(SPOT_DISC_M[0], SPOT_DISC_M[1], 0.002)]
    return (float(max(b.mean() for b in rings if len(b)) * 1000),
            float(((h - under(q)) / np.hypot(1, tilt) - clear).max() * 1000))


def build_sheet(trees, W, nips, sigma=NIPPLE_SIGMA_M, point=NIPPLE_POINT_M):
    """The panel sheet: chart, hull field, mesh, soft nipple points. Returns (chart, sheet dict, stats)."""
    stats = {}
    chart = G3.Chart(trees["skin"], AXIS, CHART_TH, CHART_Z, outer=trees["torso"])
    outline, lines, top, _ = layout()
    axes = [G3.local_normal(W, c) for c in nips]
    for k, c in enumerate(nips):
        stats["nipple_smooth_mm_%d" % k] = round(chart.smooth_spot(c, *SPOT_FIT) * 1000, 2)
    th, zs = chart.ths, chart.zs
    ztop = np.array([z_top(math.degrees(t), top) for t in th])
    cols = (zs[:, None] >= Z_BOTTOM - 0.004) & (zs[:, None] <= ztop[None, :] + 0.004)
    across = (np.abs(th) < math.radians(ROW_HULL_DEG[0])) | (np.abs(th) > math.radians(ROW_HULL_DEG[1]))
    rows = (zs[:, None] >= Z_BOTTOM - 0.004) & across[None, :]
    r0 = chart.r.copy()
    chart.r = G3.hull_field(chart.r, rows, cols, th, zs) + LIFT_M
    stats["hull_lift_max_mm"] = round(float(((chart.r - r0) * cols).max()) * 1000, 1)
    for c in nips:  # the hull lifts the bridged fill unevenly (up to 0.5 mm): bridge it again through the hulled ring
        chart.smooth_spot(c, *SPOT_FIT)
    chart.surface()
    spots = [((math.atan2(c[1] - AXIS[1], c[0] - AXIS[0]), c[2]), SPOT_M) for c in nips]
    sh = G3.sheet(chart, to_rad(outline), [to_rad(ln) for ln in lines], FINE_M, COARSE_M, BAND_M, spots)
    G3.refine(chart, sh)
    v = sh["v"]
    out_clear = CLEAR_M + SHEET_T  # the outer side: the inner one comes SHEET_T inside it (solidify)
    # soft points: first just clear of the nipple under the pasty, then up to the height of SB's tight tops. They
    # come before the push-out: the point already clears the pasty, so the push-out leaves no step at its rim
    skin_pts = W[np.linalg.norm(W - np.mean(nips, axis=0), axis=1) < 0.25]
    for k, c in enumerate(nips):
        smp = skin_pts[np.linalg.norm(skin_pts - c, axis=1) < 0.03]
        lift, height, whole = G3.soft_point(v, sh["f"], c, axes[k], sigma, smp, NIPPLE_CLEAR_M + SHEET_T, 0.014,
                                            point)
        stats["nipple_bump_mm_%d" % k] = round(lift * 1000, 2)
        stats["nipple_lift_mm_%d" % k] = round(whole * 1000, 3)
        stats["nipple_point_mm_%d" % k] = round(height * 1000, 2)
    stats["sheet_pushed"] = G3.push_out(v, range(len(v)), trees["clear"], out_clear)
    stats["seam_sunk"] = G3.sink_seams(v, sh["f"], sh["region"], SEAM_SINK_M)
    G3.push_out(v, range(len(v)), trees["clear"], out_clear)
    return chart, sh, stats


def _pipe_profile(r, sides, centre=(0.0, 0.0)):
    return G.circle(r, sides, centre)


def smooth_rings(v, n, passes=RUN_FAIR, lam=0.5, mu=-0.53):
    """Rings of n verts (a closed sweep, ring by ring) faired along the run: each profile point's track gets
    Taubin passes (no shrink), so a trim over a bumpy surface runs without a wobble. Returns the verts."""
    r = np.asarray(v, float).reshape(-1, n, 3)
    for _ in range(passes):
        for k in (lam, mu):
            r = r + k * ((np.roll(r, 1, 0) + np.roll(r, -1, 0)) / 2 - r)
    return [tuple(p) for p in r.reshape(-1, 3)]


def roll_angles(v, n, inner, outer):
    """Per ring of a closed run (rings of n verts): its tangent (from the ring middles) and the roll (radians) of its
    across line (vertex inner to vertex outer) about that tangent, against a frame carried along the run without
    turning about the tangent (parallel transport). Returns (tangents, rolls): m + 1 rolls for m rings, the last one
    the first ring's again after the frame went once round the run (it differs by the run's holonomy), all unwrapped."""
    r = np.asarray(v, float).reshape(-1, n, 3)
    m = len(r)
    mid = r.mean(1)
    t = np.roll(mid, -1, 0) - np.roll(mid, 1, 0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    a = r[:, outer] - r[:, inner]
    ref = a[0] - (a[0] @ t[0]) * t[0]
    ref /= np.linalg.norm(ref)
    roll = np.zeros(m + 1)
    for j in range(m + 1):
        k, p = j % m, (j - 1) % m
        if j:
            ax = np.cross(t[p], t[k])  # carry ref from ring p to k: the least turn taking t[p] to t[k]
            sa = np.linalg.norm(ax)
            if sa > 1e-12:
                ax /= sa
                ang = math.atan2(sa, float(t[p] @ t[k]))
                ref = ref * math.cos(ang) + np.cross(ax, ref) * math.sin(ang) + ax * (ax @ ref) * (1 - math.cos(ang))
            ref -= (ref @ t[k]) * t[k]
            ref /= np.linalg.norm(ref)
        ak = a[k] - (a[k] @ t[k]) * t[k]
        roll[j] = math.atan2(np.cross(ref, ak) @ t[k], ref @ ak)
    return t, np.unwrap(roll)


def fair_roll(v, n, inner, outer, sigma=ROLL_SIGMA):
    """Rings of n verts (a closed run, ring by ring) turned about the line through each ring's vertex inner along the
    run so that their roll (roll_angles) follows its Gaussian mean over sigma rings: a twist along the run spreads
    out, the band stays on the surface at its inner edge. Returns (verts, the axes (point, unit) and the angles (radians)
    per ring): rotate_rings with them turns anything carried with the band (its piping) the same way."""
    r = np.asarray(v, float).reshape(-1, n, 3)
    m = len(r)
    t, roll = roll_angles(v, n, inner, outer)
    c = roll[m] - roll[0]  # once round the run the roll comes back c higher (the frame's holonomy)
    half = min(int(3 * sigma), m - 1)
    k = np.arange(-half, half + 1)
    w = np.exp(-0.5 * (k / sigma) ** 2)
    w /= w.sum()
    ext = np.r_[roll[m - half:m] - c, roll[:m], roll[:half] + c]
    smooth = np.convolve(ext, w, mode="valid")
    axes = [(r[i, inner].copy(), t[i]) for i in range(m)]
    return rotate_rings(v, n, axes, smooth - roll[:m]), axes, smooth - roll[:m]


def twist_deg(v, n, inner, outer, span=TWIST_SPAN_M):
    """The largest twist (degrees) of a closed run of rings (n verts each) over span of its run: for each ring and the
    first ring span or more on along the ring middles, the angle between their across lines (vertex inner to vertex
    outer) in the plane square to their mean tangent."""
    r = np.asarray(v, float).reshape(-1, n, 3)
    m = len(r)
    mid = r.mean(1)
    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(np.vstack([mid, mid[:1]]), axis=0), axis=1))]
    t = np.roll(mid, -1, 0) - np.roll(mid, 1, 0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    a = r[:, outer] - r[:, inner]
    worst = 0.0
    for i in range(m):
        j = i
        while (s[j % m] - s[i]) % s[-1] < span:
            j += 1
        j %= m
        tm = (t[i] + t[j]) / np.linalg.norm(t[i] + t[j])
        p, q = a[i] - (a[i] @ tm) * tm, a[j] - (a[j] @ tm) * tm
        worst = max(worst, math.degrees(math.acos(np.clip(p @ q / np.linalg.norm(p) / np.linalg.norm(q), -1, 1))))
    return worst


def lift_dir(d, w):
    """The unit direction of a ring's lift from the lifts d (rows) its neighbours need, weighted w: their weighted
    sum, or the largest weighted one alone where opposed lifts cancel (the normals of the two sides of a fold)."""
    u = (d * w[:, None]).sum(0)
    big = np.linalg.norm(d, axis=1) * w
    if np.linalg.norm(u) <= 1e-6 * big.max():
        u = d[int(np.argmax(big))]
    return u / np.linalg.norm(u)


def lift_rings(v, n, tree, clear, reach=4, rounds=3):
    """Rings of n verts (a closed sweep, ring by ring) moved whole along the body normal (BVH tree) until each of
    their verts keeps clear off it: the section keeps its shape. Each ring takes the largest lift within reach rings,
    tapered to 0 at reach, so the run bends smoothly over a fold. Returns (verts, the largest lift in metres)."""
    from mathutils import Vector

    r = np.array(v, float).reshape(-1, n, 3)  # a copy: v stays as it was

    def need(rings):
        out = np.zeros((len(rings), 3))
        for k, ring in enumerate(rings):
            worst, nrm = clear, None
            for p in ring:
                loc, nn, _, _ = tree.find_nearest(Vector(p))
                if loc is not None and (Vector(p) - loc).dot(nn) < worst:
                    worst, nrm = (Vector(p) - loc).dot(nn), np.array(nn)
            if nrm is not None:
                out[k] = nrm * (clear - worst)
        return out

    d = need(r)
    mag = np.linalg.norm(d, axis=1)
    m = len(r)
    lift = np.zeros((m, 3))
    for k in range(m):
        js = [(k + o) % m for o in range(-reach + 1, reach)]
        w = np.array([1.0 - abs(o) / reach for o in range(-reach + 1, reach)])
        a = (mag[js] * w).max()
        if a > 0:
            lift[k] = lift_dir(d[js], w) * a
    r += lift[:, None, :]
    for _ in range(rounds):  # what the smoothed lift left under clear (a normal that turns along the run)
        extra = need(r)
        if not extra.any():
            break
        r += extra[:, None, :]
        lift += extra
    return [tuple(p) for p in r.reshape(-1, 3)], float(np.linalg.norm(lift, axis=1).max())


def rotate_rings(v, n, axes, angles):
    """Rings of n verts (ring by ring) each turned by its angle (radians) about its axis (point, unit direction)."""
    r = np.array(v, float).reshape(-1, n, 3)
    for k, ((p, t), a) in enumerate(zip(axes, angles)):
        if a:
            q = r[k] - p
            r[k] = p + q * math.cos(a) + np.cross(t, q) * math.sin(a) + np.outer(q @ t, t) * (1 - math.cos(a))
    return [tuple(x) for x in r.reshape(-1, 3)]


def turn_rings(v, n, inner, outer, down, tree, clear, reach=4, max_deg=BIND_TURN_DEG, step_deg=1.0):
    """Rings of n verts (a closed sweep, ring by ring) turned whole about the line through each ring's vertex inner
    along the run, its vertex outer toward the body (down: a pair of vertex indices, the first nearer the body), by
    the angle (step_deg steps, max_deg at most) that keeps its verts farthest off the body (BVH tree) where they
    come closer than clear: the outer edge rides up into a crease, the inner edge stays. Each ring takes the largest
    turn within reach rings, tapered to 0 at reach. Returns (verts, the axes (point, unit) and the angles (radians)
    per ring)."""
    from mathutils import Vector

    r = np.array(v, float).reshape(-1, n, 3)
    m = len(r)
    axes, sign = [], []
    for k in range(m):
        t = r[(k + 1) % m, inner] - r[(k - 1) % m, inner]
        t /= np.linalg.norm(t)
        axes.append((r[k, inner].copy(), t))
        sign.append(1.0 if np.cross(t, r[k, outer] - r[k, inner]) @ (r[k, down[0]] - r[k, down[1]]) > 0 else -1.0)

    def worst(k, a):
        out = []
        for p in rotate_rings(r[k], n, [axes[k]], [a]):
            loc, nn, _, _ = tree.find_nearest(Vector(p))
            out.append(clear if loc is None else (Vector(p) - loc).dot(nn))
        return min(out)

    need = np.zeros(m)
    for k in range(m):
        best = worst(k, 0.0)
        for deg in np.arange(step_deg, max_deg + 1e-9, step_deg):
            if best >= clear:
                break
            d = worst(k, sign[k] * math.radians(deg))
            if d > best:
                need[k], best = sign[k] * math.radians(deg), d
    angles = np.zeros(m)
    for k in range(m):
        js = [(k + o) % m for o in range(-reach + 1, reach)]
        w = np.array([1.0 - abs(o) / reach for o in range(-reach + 1, reach)])
        j = int(np.argmax(np.abs(need[js]) * w))
        angles[k] = need[js[j]] * w[j]
    return rotate_rings(v, n, axes, angles), axes, angles


def binding(g, surface, path, inward, chunk, parts=(BIND, PIPE), keep_off=None, metric=True, width=None):
    """The bra's binding over a sheet edge (a closed chart path on the surface): BIND_W wide on the surface
    (strip(metric=True)), or width (metres per path point) wide, its centre BIND_IN
    toward the sheet (inward: strip()'s inward_z) at BIND_W, so its outer edge lies 0.5 mm past the edge at every width,
    with the gold piping on that outer edge. Both are faired along the run (smooth_rings). Adds both strips to g as parts (binding,
    piping) with the binding's stitch rows. Returns
    (binding verts, the binding's first face, its UV islands, the piping's largest lift, pipe_seat_mm with keep_off
    else None, the piping rings the body hides from below (pipe_unseen) with keep_off else None, the piping's slide
    across the band (pipe_slope_mm) with keep_off else None): the binding's verts
    run ring by ring, BIND_PROFILE per ring. keep_off (BVH tree, clearance): where the binding's outer edge runs into a
    crease of that body its rings turn whole about their inner edge, the outer edge into the crease (turn_rings), lift
    whole to BIND_SQUEEZE_M short of the clearance (lift_rings: a pushed vertex alone would narrow the band), then the
    verts still closer move out along its normal (garment3d.push_out), all BIND_PUSH_M past the clearance. The piping
    rolls, turns and lifts with the binding's rings and slides onto its top where they turned (PIPE_TOP) or where the
    body hides the band's outer edge from below (pipe_hidden, PIPE_IN_MAX_M at most), then its rings
    lift whole off the body (BIND_PUSH_M past the clearance too) where its outer edge runs onto a fold."""
    tip = BIND_W / 2 - BIND_IN  # the outer tip past the edge
    scale = None if width is None else np.asarray(width, float) / BIND_W
    offset = BIND_IN if width is None else BIND_W / 2 - tip / scale  # (across + offset) * scale: the tip stays at -tip
    v, f, uv, ch = G3.strip(surface, path, BIND_PROFILE, offset, BIND_LIFT, inward, True, chunk, scale=scale,
                            metric=metric, fan=None if width is None else BIND_FAN)
    v = smooth_rings(v, len(BIND_PROFILE))
    a = [x for x, _ in BIND_PROFILE]  # the +across tip lies BIND_IN inside, the -across tip past the edge
    inner, outer = int(np.argmax(a)), int(np.argmin(a))
    if keep_off is not None:
        tree, clear = keep_off[0], keep_off[1] + BIND_PUSH_M
        v, roll_axes, rolls = fair_roll(v, len(a), inner, outer)
        down = (BIND_PROFILE.index((0.0, 0.0)), BIND_PROFILE.index((0.0, BIND_T)))  # the underside, the top side
        v, axes, angles = turn_rings(v, len(a), inner, outer, down, tree, clear, TURN_REACH)
        turned = np.asarray(v, float).reshape(-1, len(a), 3)
        v = np.array(lift_rings(v, len(a), tree, clear - BIND_SQUEEZE_M)[0])
        shift = (v.reshape(-1, len(a), 3) - turned).mean(1)  # each ring's whole lift: the piping rides with it
        G3.push_out(v, range(len(v)), tree, clear, PUSH_PASSES)
        v = [tuple(p) for p in v]
    f0 = len(g.f)
    uv, row = G3.squeeze_under(uv, BIND_PROFILE), None
    if width is not None:  # the v across stays metres (the rib keeps its size): the stitch rows follow the tips
        uv = G3.metric_v(uv, len(a), scale, True)
        row = G3.tip_distance(BIND_PROFILE, scale, True, len(f))
        g.stitch_tip[parts[0]] = sorted({round(BIND_W / 2 - abs(x), 9) for x in G3.stitch_rows(BIND_W)})
    isl = g.add_strip(v, f, uv, ch, parts[0], row=row)
    g.stitch[parts[0]] = [G3.top_v(BIND_PROFILE, x) for x in G3.stitch_rows(BIND_W)]
    pipe = _pipe_profile(PIPE_R, PIPE_SIDES, (0.0, BIND_T / 2 + PIPE_EDGE[1]))
    pv, pf, puv, pch = G3.strip(surface, path, pipe, BIND_IN - BIND_W / 2 + PIPE_EDGE[0], BIND_LIFT, inward, True,
                                chunk, metric=metric)
    pv = smooth_rings(pv, len(pipe))
    lift, seat_mm, unseen, slope = 0.0, None, None, None
    if keep_off is not None:  # the piping turns and lifts with the band's rings, then onto its top where it turned
        pv = rotate_rings(rotate_rings(pv, len(pipe), roll_axes, rolls), len(pipe), axes, angles)
        pv = np.asarray(pv, float).reshape(-1, len(pipe), 3) + shift[:, None, :]
        t = np.clip(np.abs(np.degrees(angles)) / PIPE_TOP_DEG, 0.0, 1.0)
        r = np.asarray(v, float).reshape(-1, len(a), 3)
        u, h = r[:, inner] - r[:, outer], r[:, down[1]] - r[:, down[0]]
        u /= np.linalg.norm(u, axis=1, keepdims=True)
        h /= np.linalg.norm(h, axis=1, keepdims=True)
        hid = pipe_hidden(v, BIND_PROFILE, keep_off[0], pipe_views())
        need = np.where(hid > 0, np.minimum(hid + PIPE_R + PIPE_GAP_M, PIPE_IN_MAX_M), PIPE_EDGE[0])
        across = np.maximum(PIPE_EDGE[0] + t * (PIPE_TOP[0] - PIPE_EDGE[0]), spread(need, PIPE_SPREAD))
        on_top = np.clip((across - PIPE_EDGE[0]) / (PIPE_TOP[0] - PIPE_EDGE[0]), 0.0, 1.0)
        height = PIPE_EDGE[1] + on_top * (PIPE_TOP[1] - PIPE_EDGE[1])
        pv += ((across - PIPE_EDGE[0])[:, None] * u + (height - PIPE_EDGE[1])[:, None] * h)[:, None, :]
        pv += (r[:, outer] + across[:, None] * u + height[:, None] * h - pv.mean(1))[:, None, :]  # onto its place
        seat_mm = pipe_seat_mm(v, pv, len(a), outer, len(pipe), np.hypot(across, height))
        slope = pipe_slope_mm(across, r.mean(1))
        assert slope <= PIPE_SLOPE_MM, ("the piping slides across the band in a kink", slope)
        assert seat_mm <= PIPE_SEAT_M * 1000, ("the piping left the binding's outer edge", seat_mm)
        pv, lift = lift_rings(pv.reshape(-1, 3), len(pipe), keep_off[0], clear)
        unseen = pipe_unseen(pv, len(pipe), r, BIND_PROFILE, keep_off[0], pipe_views())
    g.add_strip(pv, pf, puv, pch, parts[1])
    return v, f0, isl, lift, seat_mm, unseen, slope


def pipe_slope_mm(across, mid, span=0.010):
    """The most the piping slides across a closed run's band (across: per ring, metres from the outer tip) over span
    along it (mid: the ring middles): mm per span."""
    step = float(np.median(np.linalg.norm(np.roll(mid, -1, 0) - mid, axis=1)))
    return round(float(np.abs(np.roll(across, -1) - across).max()) * span / step * 1000, 3)


def pipe_views(deg=PIPE_VIEW_DEG):
    """The directions from the garment to a viewer below it: straight under, then deg toward the front (+x)."""
    return ((0.0, 0.0, -1.0), (math.sin(math.radians(deg)), 0.0, -math.cos(math.radians(deg))))


def hidden(p, tree, dirs, reach=PIPE_VIEW_M):
    """True when the body (BVH tree) lies within reach of the point p along any of dirs."""
    from mathutils import Vector

    return any(tree.ray_cast(Vector(p), Vector(d), reach)[0] is not None for d in dirs)


def pipe_hidden(v, profile, tree, dirs, down_deg=PIPE_DOWN_DEG, step=0.0005):
    """Per ring of a binding (v ring by ring, profile per ring): how far in from its outer tip (metres, across) the
    body hides its top from a viewer below (hidden along any of dirs) where the band faces down (its top's normal
    within down_deg of straight down). 0 where it does not face down or its outer top corner is seen; the band's width
    where no point of its top is seen."""
    r = np.asarray(v, float).reshape(-1, len(profile), 3)
    a = [x for x, _ in profile]
    top_h = max(h for _, h in profile)
    tops = sorted((i for i, (_, h) in enumerate(profile) if h == top_h), key=lambda i: profile[i][0])
    o, i_ = tops[0], tops[-1]  # the top's outer and inner corners
    nrm = r[:, profile.index((0.0, top_h))] - r[:, profile.index((0.0, 0.0))]
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
    span = profile[i_][0] - profile[o][0]
    out = np.zeros(len(r))
    for k in range(len(r)):
        if -nrm[k, 2] < math.cos(math.radians(down_deg)):
            continue
        lift = nrm[k] * 1e-5  # off the band's own top
        s = 0.0
        while s <= span and hidden(r[k, o] + (r[k, i_] - r[k, o]) * (s / span) + lift, tree, dirs):
            s += step
        out[k] = 0.0 if s == 0.0 else min(s, span) + profile[o][0] - min(a)
    return out


def spread(x, reach):
    """A closed run's values x spread over reach rings each way: the largest within reach, then a Gaussian of sigma
    reach / 3 over that."""
    m = len(x)
    big = np.array([max(x[(k + o) % m] for o in range(-reach, reach + 1)) for k in range(m)])
    k = np.arange(-reach, reach + 1)
    w = np.exp(-0.5 * (k / (reach / 3.0)) ** 2)
    w /= w.sum()
    return np.array([sum(w[j] * big[(i + o) % m] for j, o in enumerate(k)) for i in range(m)])


def pipe_unseen(pv, n_pipe, rings, profile, tree, dirs, down_deg=PIPE_DOWN_DEG):
    """The rings of a piping (pv, n_pipe verts per ring) over a binding's rings (rings: ring by ring, profile per
    ring) that face down (pipe_hidden) whose point farthest off the band's top the body hides from a viewer below
    (hidden along any of dirs): their indices."""
    r = np.asarray(rings, float).reshape(-1, len(profile), 3)
    top_h = max(h for _, h in profile)
    nrm = r[:, profile.index((0.0, top_h))] - r[:, profile.index((0.0, 0.0))]
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
    c = np.asarray(pv, float).reshape(-1, n_pipe, 3).mean(1)
    return [k for k in range(len(r)) if -nrm[k, 2] >= math.cos(math.radians(down_deg))
            and hidden(c[k] + nrm[k] * (PIPE_R + 1e-5), tree, dirs)]


def pipe_seat_mm(v, pv, n, outer, n_pipe, want):
    """How far (mm, the most over the rings) the piping's ring centres (pv, n_pipe per ring) lie from their place:
    want metres (one, or one per ring) from the outer tip (profile vertex outer) of the binding's ring (v, n per ring)."""
    tip = np.asarray(v, float).reshape(-1, n, 3)[:, outer]
    d = np.linalg.norm(np.asarray(pv, float).reshape(-1, n_pipe, 3).mean(1) - tip, axis=1)
    return round(float(np.abs(d - want).max()) * 1000, 3)


def seat(v, rings, profile, lift, ramp=SEAT_RAMP_M, reach=SEAT_REACH_M, tuck=TUCK_M):
    """How far (n x 3 moves) each sheet point of v must go toward the body so that it lies lift or more under the
    underside of a binding over it (rings: the binding's verts ring by ring, profile per ring, its underside the
    profile points at height 0): the sheet under a binding that turned or lifted off it follows it, so its edge
    never shows outside the binding. A point takes the move of the band's underside over it (its across position
    on the underside, its height along the band's normal), full from the band's inner edge out and fading to 0 over
    ramp inside it, blended between the two nearest rings along the run (a ring the point lies past across takes no
    share: the other ring's move is the point's whole move). Points past the outer tip tuck under it
    (tuck: from tuck[1] before tuck[0] inside the tip on, softly). Points farther than reach from every ring stay."""
    r = np.asarray(rings, float).reshape(-1, len(profile), 3)
    under = sorted((i for i, (_, h) in enumerate(profile) if h == 0.0), key=lambda i: -profile[i][0])  # inner first
    top = [i for i, (_, h) in enumerate(profile) if h > 0.0]
    mid = r.mean(1)
    tang = np.roll(mid, -1, 0) - np.roll(mid, 1, 0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True)
    nrm = r[:, top].mean(1) - r[:, under].mean(1)
    nrm -= (nrm * tang).sum(1, keepdims=True) * tang
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
    v = np.asarray(v, float)
    move = np.zeros_like(v)
    near = np.nonzero(np.min(np.linalg.norm(v[:, None, :] - mid[None, ::2, :], axis=2), axis=1) < reach + 0.006)[0]
    for i in near:
        p = v[i]
        d = np.linalg.norm(mid - p, axis=1)
        k = int(np.argmin(d))
        if d[k] > reach:
            continue
        along = (p - mid[k]) @ tang[k]
        j = (k + (1 if along > 0 else -1)) % len(r)
        gap = abs((mid[j] - mid[k]) @ tang[k])
        t = min(abs(along) / gap, 1.0) if gap > 1e-9 else 0.0
        total, share = np.zeros(3), 0.0
        for kk, wk in ((k, 1.0 - t), (j, t)):
            q = r[kk, under]
            across = (q[-1] - q[0]) / np.linalg.norm(q[-1] - q[0])  # from the inner edge out
            s = (p - q[0]) @ across
            if s < -ramp or s > np.linalg.norm(q[-1] - q[0]) + ramp:
                continue
            seg = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
            s0 = seg[-1] - tuck[0] - tuck[1]
            st = s if s <= s0 else s0 + tuck[1] * (1.0 - math.exp(-(s - s0) / tuck[1]))
            base = np.array([np.interp(np.clip(st, 0.0, seg[-1]), seg, q[:, c]) for c in range(3)])
            if s < 0:
                base = q[0] + across * s
            h = (p - base) @ nrm[kk]
            w = 1.0 if s >= 0 else 1.0 - s / -ramp
            w = w * w * (3 - 2 * w)
            total += wk * w * (max(0.0, h + lift) * -nrm[kk] + (st - s) * across)
            share += wk
        move[i] = total / share if share > 0.0 else total
    return move


def seat_sheet(g, m, runs, lift, tree, clear=CLEAR_M, passes=1):
    """The sheet of g (its outer side g.v[:m], its inner side g.v[m:2m]) under the bindings runs (each its verts ring
    by ring, BIND_PROFILE per ring) goes under their undersides (seat, lift): outer and inner side together. Then the
    inner side goes back off the body (BVH tree, clear) and the outer side with it. Where that push took the sheet
    back out it may lie a little over a binding's underside: never through its top (under BIND_T / 2 is left).
    Returns the stats: moved (points), max_mm (the largest move), inner_pushed, left_mm (the most left over)."""
    mv = sum(seat(np.asarray(g.v[:m]), r, BIND_PROFILE, lift) for r in runs)
    out = {"moved": int((np.linalg.norm(mv, axis=1) > 0).sum()),
           "max_mm": round(float(np.linalg.norm(mv, axis=1).max()) * 1000, 2)}
    for i in np.nonzero(np.linalg.norm(mv, axis=1) > 0)[0]:
        g.v[i] = tuple(np.asarray(g.v[i]) + mv[i])
        g.v[m + i] = tuple(np.asarray(g.v[m + i]) + mv[i])
    inner = np.array(g.v[m:2 * m])
    before = inner.copy()
    out["inner_pushed"] = G3.push_out(inner, range(m), tree, clear, passes)
    for i in np.nonzero(np.linalg.norm(inner - before, axis=1) > 0)[0]:
        g.v[m + i] = tuple(inner[i])
        g.v[i] = tuple(np.asarray(g.v[i]) + inner[i] - before[i])
    left = sum(seat(np.asarray(g.v[:m]), r, BIND_PROFILE, 0.0, tuck=(0.0, 1e-7)) for r in runs)
    out["left_mm"] = round(float(np.linalg.norm(left, axis=1).max()) * 1000, 3)
    assert out["left_mm"] < BIND_T * 1000 / 2, ("the sheet shows through a binding", out)
    return out


def _ramp(s, total, length):
    """0 at both ends of a path total long, smoothstep up to 1 at length from each end (s along the path)."""
    t = np.clip(np.minimum(s, total - s) / length, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def strap_y(z, ring, end, front):
    """|y| of the strap's centre line at height z: on the front run (front true) from the ring's |y| straight up to
    STRAP_Y_M at the shoulder top (STRAP_TOP_Z_M), on the back run from there straight down to the end's |y| (ring,
    end: world points)."""
    z_top = STRAP_TOP_Z_M
    yr, ye = abs(ring[1]), abs(end[1])
    if front:
        t = np.clip((z - ring[2]) / (z_top - ring[2]), 0.0, 1.0)
        return yr + (STRAP_Y_M - yr) * t
    t = np.clip((z_top - z) / (z_top - end[2]), 0.0, 1.0)
    return STRAP_Y_M + (ye - STRAP_Y_M) * t


def strap_chord_deg(p, span=STRAP_CHORD_M, step=0.001):
    """The largest lean (degrees off vertical, in front view: y and z) of a chord span metres long along the polyline
    p (points, in order up the strap)."""
    p = np.asarray(p, float)[:, 1:]
    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    at = np.arange(0.0, s[-1] - span + 1e-9, step)
    a, b = (np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])] for t in (at, at + span))
    return float(np.degrees(np.arctan2(np.abs(b[:, 0] - a[:, 0]), b[:, 1] - a[:, 1])).max())


def ring_th(surface, side):
    """The ring centre's chart angle (radians) on Eve's side: where the surface at z_ring() lies at the |y| of the
    chart point STRAP_DEG, Z_RING_3F_M."""
    th = math.radians(STRAP_DEG) * side
    if not RING_RAISE_M:
        return th
    return th_at_y(surface, surface.at(th, Z_RING_3F_M)[1], z_ring(), (40.0, 100.0))


def ring_frame(surface, side, toward):
    """The strap ring on Eve's side (1 left, -1 right): its centre (HW_GAP off the surface at chart height z_ring(),
    where the surface lies at the |y| of the chart point STRAP_DEG, Z_RING_3F_M: one vertical line in front view),
    its normal n and its up axis u (the way to the world point toward, laid into the ring's plane: the strap leaves
    the ring square to its top bar). The wire's long side runs across u, its top bar lies at centre + u * RING[1] / 2,
    lifted along n by the wire radius (garment3d.wire_loop)."""
    th = ring_th(surface, side)
    n = surface.normal(th, z_ring())
    c = surface.at(th, z_ring()) + n * HW_GAP
    u = np.asarray(toward, float) - c
    u -= (u @ n) * n
    return c, n, u / np.linalg.norm(u)


def wrap(bar, n, u, r, tail, step):
    """A strap end wrapped round a bar (centre bar, axis across n and u): from the end of a tail tail long that runs
    up behind the strap (on the -n side), down to the bar, round its underside to its front, r off its axis. Returns
    (points, normals): the normals point away from the bar, so the strap's thickness stacks outward."""
    k = max(int(math.ceil(tail / step)), 1)
    pts = [bar - n * r + u * tail * (1 - i / k) for i in range(k)]
    nrm = [-n] * k
    m = max(int(math.ceil(math.pi * r / (step / 4))), 6)
    for a in np.linspace(math.pi, 0.0, m + 1):
        radial = n * math.cos(a) - u * math.sin(a)
        pts.append(bar + radial * r)
        nrm.append(radial)
    return np.array(pts), np.array(nrm)


def th_at_y(surface, y, z, deg=(30.0, 80.0)):
    """The chart angle (radians, Eve's left for y > 0) where the surface at height z lies at world |y| y: searched
    over deg, where the surface's |y| grows with the angle."""
    ths = np.radians(np.arange(deg[0], deg[1], 0.25)) * np.sign(y)
    ys = np.array([abs(surface.at(t, z)[1]) for t in ths])
    k = int(np.argmax(ys >= abs(y)))
    assert ys[k] >= abs(y) and k > 0, ("no surface at that y", y, z)
    return float(ths[k - 1] + (ths[k] - ths[k - 1]) * (abs(y) - ys[k - 1]) / (ys[k] - ys[k - 1]))


def edge_z(surface, top, y, th_max=STRAP_DEG):
    """The height of the top edge where it lies at world y in front view (between the gore and th_max degrees)."""
    p = np.array([surface.at(math.radians(t) * np.sign(y), z) for t, z in top if GORE_DEG[1] <= t <= th_max])
    k = int(np.argmax(np.abs(p[:, 1]) >= abs(y)))
    assert k > 0 and abs(p[k, 1]) >= abs(y), ("the top edge does not reach that y", y)
    return float(np.interp(abs(y), np.abs(p[k - 1:k + 1, 1]), p[k - 1:k + 1, 2]))


def strap_path(trees, surface, side, top):
    """3D points of a strap on Eve's side (1 left, -1 right): wrapped round the top bar of the ring over the bust
    apex (wrap), from there straight up, over the trapezius at STRAP_Y_M and straight down the back to the back
    binding, taut over the skin (strap_y keeps its line). Returns (points, normals, the index of the first point
    past the wrap, ring centre, ring normal, ring up axis, back end)."""
    from mathutils import Vector

    th_b = math.radians(BACK_STRAP_DEG) * side
    z_b = z_top(BACK_STRAP_DEG, top) - BIND_IN
    n_b = surface.normal(th_b, z_b)
    end = surface.at(th_b, z_b) + n_b * (BIND_LIFT + BIND_T + 0.0008)

    def guides(start):
        out = [start]
        for x, z, d in SHOULDER:
            if d == 0:
                o, ray = Vector((x, strap_y(STRAP_TOP_Z_M, start, end, False) * side, 1.7)), Vector((0, 0, -1))
            else:
                z = (start[2] + STRAP_TOP_Z_M) / 2 if z is None else z
                o, ray = Vector((x, strap_y(z, start, end, d < 0) * side, z)), Vector((d, 0, 0))  # front rays: -x
            hit = trees["skin"].ray_cast(o, ray, 1.0)
            assert hit[0] is not None, ("strap guide missed the body", x, z)
            out.append(np.array(hit[0]))
        return out + [end]

    # the ring's up axis toward the strap's first guide point, so the strap leaves its top bar square
    c0 = ring_frame(surface, side, (0.0, 0.0, 2.0))[0]
    ring_c, ring_n, ring_u = ring_frame(surface, side, guides(c0)[1])
    bar = ring_c + ring_u * RING[1] / 2 + ring_n * RING[3]
    start = bar + ring_n * WRAP_R
    guide = guides(start)

    def keep_line(p):
        q = p.copy()
        q[:, 1] = [strap_y(z, start, end, x > STRAP_TOP_X_M) * side for x, _, z in p]
        return q

    pts, nrm = G3.taut_path(trees["skin"], guide, STEP_M, STRAP_CLEAR, constrain=keep_line)
    nrm[0], nrm[-1] = ring_n, n_b
    wp, wn = wrap(bar, ring_n, ring_u, WRAP_R, WRAP_TAIL_M, STEP_M / 2)
    return (np.r_[wp[:-1], pts], np.r_[wn[:-1], np.array(nrm)], len(wp) - 1, ring_c, ring_n, ring_u, end)


def build(body):
    """The SBO bra on the covered body (Blender object). Returns (Garment, stats, chart, sheet, trees)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    trees, W, cover = G3.body_trees(body)
    nips = nipples(W, cover)
    chart, sh, stats = build_sheet(trees, W, nips)
    outline, lines, top, diag = layout()
    # the sheet's thickness: an inner side SHEET_T inside, closed by a rim under the binding and the band
    pts, fo, fi, rim, loops = G3.solidify(sh["v"], sh["f"], SHEET_T, trees["clear"], CLEAR_M)
    m = len(sh["v"])
    sh["v"] = pts[:m]
    for k, c in enumerate(nips):  # the finished outer side
        stats["nipple_disc_mm_%d" % k], stats["nipple_standoff_mm_%d" % k] = (round(d, 3) for d in sheet_disc_mm(
            sh["v"], W, c, G3.local_normal(W, c), CLEAR_M + SHEET_T, stats["nipple_lift_mm_%d" % k] / 1000))
        assert max(stats["nipple_disc_mm_%d" % k], stats["nipple_standoff_mm_%d" % k]) <= SPOT_DISC_MAX_MM, (
            "the bra shows the areola as a disc", k, stats)
    assert len(loops) == 2, ("the sheet must be open along its top and bottom edge only", len(loops))
    surface = G3.Surface(chart, sh["v"], sh["f"])
    g = G3.Garment()
    g.ring_tab = []  # the vertices of the rings and their tabs (strap_sweep gates them)
    votes = {}  # region: panel, by the vote of its faces
    for k, r in enumerate(sh["region"]):
        fc = sh["f"][k]
        th = sh["th_z"][fc, 0]
        z = sh["th_z"][fc, 1].mean()
        c = classify(math.degrees(math.atan2(np.sin(th).mean(), np.cos(th).mean())), z, top, diag)
        votes.setdefault(int(r), []).append(c)
    panel_of = {r: max(set(c), key=c.count) for r, c in votes.items()}
    chunk = 0.10  # strips are cut into UV islands 10 cm long
    g.add_sheet(pts, fo, fi, rim, loops, sh["f"], sh["region"], panel_of, SHEET_T, chunk)
    # underband round the bottom edge, binding round the top edge with the gold piping on its outer edge
    # the band starts at LOGO_DEG, so the logo sits inside its first UV island
    bottom = G3.even_path(surface, [(math.radians(t), Z_BOTTOM) for t in np.arange(LOGO_DEG[0], LOGO_DEG[0] + 360.0,
                                                                                    0.5)], STEP_M)
    prof = G.rounded_profile(BAND_W, BAND_T, 3, 2)
    v, f, uv, ch = G3.strip(surface, bottom, prof, 0.0, BAND_LIFT, 1, True, chunk)
    f0 = len(g.f)
    isl = g.add_strip(v, f, G3.squeeze_under(uv, prof), ch, BAND)
    g.stitch[BAND] = [G3.top_v(prof, x) for x in G3.stitch_rows(BAND_W)]
    s_band = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff([chart.point(t, z) for t, z in bottom], axis=0), axis=1))]
    k = int(np.argmin([abs(math.remainder(t - math.radians(LOGO_DEG[1]), 2 * math.pi)) for t, _ in bottom]))
    assert s_band[k] < chunk, "the logo must sit in the band's first UV island"
    th_l = math.radians(LOGO_DEG[1])
    n_l = surface.normal(th_l, Z_BOTTOM)
    p_l = surface.at(th_l, Z_BOTTOM) + n_l * (BAND_LIFT + BAND_T)
    first = [f0 + j for j, i in enumerate(isl) if i == isl[0]]
    g.logo = (isl[0],) + g.uv_frame(first, p_l, n_l) + (LOGO_H_M,)
    top_path = G3.even_path(surface, [(math.radians(t), z) for t, z in top if -180.0 <= t < 180.0], TOP_STEP_M)
    if np.linalg.norm(chart.point(*top_path[0]) - chart.point(*top_path[-1])) < TOP_STEP_M / 4:
        top_path = top_path[:-1]  # a last sample on the cut at th +-180 repeats the first: the run closes there
    sched = np.array([top_width(math.degrees(t), top) for t, _ in top_path])
    want = limit_steps(sched, TOP_W_STEP_M)
    stats["top_bind_width_step_mm"] = round(float(np.abs(want - sched).max()) * 1000, 2)  # off 3c's for the steps
    a = [x for x, _ in BIND_PROFILE]

    def widths(run):
        r = np.asarray(run, float).reshape(len(top_path), len(a), 3)
        return np.linalg.norm(r[:, int(np.argmax(a))] - r[:, int(np.argmin(a))], axis=1)
    # against the schedule faired as the rings are (smooth_rings: 3c's steep fall past its peak rounds off) and past
    # the gore's cusp (3c's first ring lay at th TOP_W_GORE_DEG: the two sides' rings meet in a V there). A trial run
    # first: where the rings fan the smoothing along the run draws their tips together (up to 1.07 mm short), so each
    # ring's width is set by the trial's shortfall
    faired = np.array(smooth_rings(np.c_[want, np.zeros((len(want), 2))], 1))[:, 0]
    trial = widths(binding(G3.Garment(), surface, top_path, -1, chunk, width=want)[0])
    run = binding(g, surface, top_path, -1, chunk, width=want * faired / trial)[0]
    got = widths(run)
    stats["top_bind_width_mm"] = [round(float(got.min()) * 1000, 2), round(float(got.max()) * 1000, 2)]
    off = np.abs(got - faired)[np.abs(np.degrees([t for t, _ in top_path])) >= TOP_W_GORE_DEG]
    stats["top_bind_width_off_mm"] = round(float(off.max()) * 1000, 2)
    assert stats["top_bind_width_off_mm"] <= TOP_W_TOL_M * 1000, ("the top binding is not 3c's width", stats)
    # the sheet under the top binding lies under its underside (seat): a sheet fold the binding's rings bridge (the
    # wing round the left armhole stood up to 1.4 mm through its top) goes under it. Outer and inner side together,
    # then the inner side back off the body
    stats.update({"top_seat_" + k: x for k, x in seat_sheet(g, m, [run], SEAT_LIFT_M, trees["clear"]).items()})
    seam_r = PIPE_R * 0.75
    for k, ln in enumerate(lines):
        if k % 3 == 2:  # the side seams stay flat (stitched only)
            continue
        pl = [p for pc in ln for p in (pc if pc is ln[0] else pc[1:])]
        path = G3.even_path(surface, to_rad([pl])[0], STEP_M)
        cord = _pipe_profile(seam_r, 5)
        v, f, uv, ch = G3.strip(surface, path, cord, 0.0, seam_r * 0.3, 1, False, chunk)
        g.add_strip(v, G3.cap_ends(v, f, 5, len(path)), uv + G3.cap_uvs(cord), ch, SEAM_PIPE)
    # straps, rings, tabs and back sliders
    hw_isl = g.new_island()
    prof = G.rounded_profile(STRAP_W, STRAP_T, 2, 2)
    stats["strap_clear_min_mm"] = 1e9
    for side in (1, -1):
        pts, nrm, k0, ring_c, ring_n, ring_u, end = strap_path(trees, surface, side, top)
        tang = np.gradient(pts, axis=0)
        tang /= np.linalg.norm(tang, axis=1, keepdims=True)
        across = np.cross(nrm, tang)
        across /= np.linalg.norm(across, axis=1, keepdims=True)
        up = np.cross(tang, across)
        s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        v, f, uv = G.sweep(len(pts), prof, lambda i, a, h: tuple(pts[i] + across[i] * a + up[i] * h), along=s,
                           chunk=chunk)
        # over the groove between the chest and the deltoid (the raised ring sits at its foot) the strap's edges
        # would dip into the skin: its rings lift whole off it
        v, lift = lift_rings(v, len(prof), trees["clear"], CLEAR_M)
        stats["strap_lift_mm_%d" % (side < 0)] = round(lift * 1000, 2)
        mid = np.asarray(v, float).reshape(-1, len(prof), 3).mean(1)
        run = mid[k0:k0 + int(np.argmax(mid[k0:, 0] < STRAP_TOP_X_M))]  # from the strap's start to the shoulder top
        stats["strap_chord_deg_%d" % (side < 0)] = round(strap_chord_deg(run), 2)
        assert stats["strap_chord_deg_%d" % (side < 0)] <= STRAP_CHORD_DEG, ("the strap leans in front view", stats)
        ch = G3.chunk_ids(s, len(prof), len(f), chunk)
        blend = np.repeat(_ramp(s, s[-1], STRAP_BLEND_M), len(prof))  # cup weights at the ring, wing at the back
        g.add_strip(v, G3.cap_ends(v, f, len(prof), len(pts)), G3.squeeze_under(uv, prof) + G3.cap_uvs(prof), ch,
                    STRAP, strap=side, strap_t=blend)
        g.stitch[STRAP] = [G3.top_v(prof, x) for x in G3.stitch_rows(STRAP_W)]
        # gold ring over the bust apex: its long side across the strap, its top bar inside the strap's wrap
        a0 = np.cross(ring_u, ring_n)
        v, f, uv = G3.wire_loop(ring_c, a0 / np.linalg.norm(a0), ring_u, ring_n, RING)
        n0 = len(g.v)
        g.add(v, f, uv, HARDWARE, anchor=ring_c, island=hw_isl)
        g.ring_tab += range(n0, len(g.v))
        stats["ring_y_mm_%d" % (side < 0)] = round(float(ring_c[1]) * 1000, 2)
        stats["ring_z_mm_%d" % (side < 0)] = round(float(ring_c[2]) * 1000, 2)
        # tab from the binding under the ring straight up (at the ring's world y) round the ring's lower bar
        y_r = float(ring_c[1])
        ring_deg = abs(math.degrees(ring_th(surface, side)))
        stats["ring_deg_%d" % (side < 0)] = round(ring_deg, 2)
        z_edge = edge_z(surface, top, y_r, max(STRAP_DEG, ring_deg + 8.0))
        z1 = float((ring_c - ring_u * (RING[1] / 2 - RING[3]))[2])
        stats["ring_over_edge_mm_%d" % (side < 0)] = round((float(ring_c[2]) - z_edge) * 1000, 2)
        stats["tab_mm_%d" % (side < 0)] = round((z1 - z_edge + BIND_IN) * 1000, 2)
        tab = [(th_at_y(surface, y_r, z, (30.0, 100.0)), z) for z in np.linspace(z_edge - BIND_IN, z1, 7)]
        tab = G3.even_path(surface, tab, STEP_M / 2)
        ends = np.array([surface.at(*tab[0]), surface.at(*tab[-1])])
        stats["tab_lean_deg_%d" % (side < 0)] = round(math.degrees(math.atan2(abs(ends[1, 1] - ends[0, 1]),
                                                                             ends[1, 2] - ends[0, 2])), 2)
        tp = G.rounded_profile(STRAP_W * 0.8, STRAP_T, 2, 2)
        v, f, uv, ch = G3.strip(surface, tab, tp, 0.0, BIND_LIFT + BIND_T + 0.0002, 1, False, chunk)
        n0 = len(g.v)
        g.add_strip(v, G3.cap_ends(v, f, len(tp), len(tab)), uv + G3.cap_uvs(tp), ch, STRAP)
        g.ring_tab += range(n0, len(g.v))
        # back slider 4 cm up the strap from its end: a flat frame with a middle bar, on the strap
        i = int(np.searchsorted(s, s[-1] - 0.04))
        c = pts[i] + up[i] * STRAP_T
        t_i = [float(_ramp(s[i], s[-1], STRAP_BLEND_M))]
        v, f, uv = G3.wire_loop(c, across[i], tang[i], up[i], SLIDER)
        g.add(v, f, uv, HARDWARE, anchor=pts[i], strap=side, island=hw_isl, strap_t=t_i * len(v))
        half = SLIDER[0] / 2
        v, f, uv = G3.bar(c - across[i] * half, c + across[i] * half, up[i], SLIDER[3])
        g.add(v, f, uv, HARDWARE, anchor=pts[i], strap=side, island=hw_isl, strap_t=t_i * len(v))
        loc_d = [trees["skin"].find_nearest(Vector(p)) for p in pts[k0:]]  # the strap past its wrap
        stats["strap_clear_min_mm"] = min(stats["strap_clear_min_mm"],
                                          round(float(min((np.array(p) - np.array(lc[0])) @ np.array(lc[1])
                                                          for p, lc in zip(pts[k0:], loc_d))) * 1000, 2))
    # the cup top in front view: one curve from the gore up to the ring, highest at the ring (FRONT_*)
    for side in (1, -1):
        def point(th, z, side=side):
            return surface.at(th * side, z) * (1.0, side, 1.0)

        y, z = top_front(point, top, max(SIDE_DEG[1], stats["ring_deg_%d" % (side < 0)] + 8.0))
        y0 = point(math.radians(FRONT_FROM_DEG), z_top(FRONT_FROM_DEG, top))[1]
        shape = front_shape(y, z, abs(stats["ring_y_mm_%d" % (side < 0)]) / 1000, y0)
        for name, x in zip(("peak_mm", "dip_mm", "rise_deg", "turn_deg"), (shape[0] * 1000, shape[1] * 1000,
                                                                          shape[2], shape[3])):
            stats["front_%s_%d" % (name, side < 0)] = round(float(x), 2)
        assert (abs(shape[0]) <= FRONT_PEAK_M and shape[1] <= 0.0001 and shape[2] >= FRONT_RISE[1]
                and shape[3] <= FRONT_TURN_DEG), ("the cup top is not one curve up to the ring", side, shape)
        stats["front_peak_z_mm_%d" % (side < 0)] = round(float(z.max()) * 1000, 2)
        stats["cover_3c_mm_%d" % (side < 0)] = round(cover_margin(y, z) * 1000, 2)
        # a lower ring (RING_RAISE_M under the height TOP is drawn for) gives back part of 3f's depth
        assert RING_RAISE_M < RING_RAISE_TOP_M or stats["cover_3c_mm_%d" % (side < 0)] >= 0.0, (
            "the inner cup lies lower than 3c's", side, stats)
    # gold medallion with an enamel inlay on the band at the front centre
    n0 = surface.normal(0.0, Z_BOTTOM)
    c0 = surface.at(0.0, Z_BOTTOM) + n0 * (BAND_LIFT + BAND_T + 0.0002)
    t = MEDAL_T
    prof = [(0.0, t - 0.0004), (0.0035, t - 0.0004), (0.0065, t - 0.0004), (0.0068, t), (0.0085, t),
            (0.0095, t - 0.0003), (MEDAL_R, t - 0.001), (MEDAL_R, 0.0006), (MEDAL_R - 0.0006, 0.0), (0.0, 0.0)]
    v, f, uv = G3.lathe(prof, 32, c0, n0, (0.0, 0.0, 1.0))
    parts = []
    for fc in f:
        q = np.array([v[i] for i in fc]) - c0
        h = q @ n0
        rr = np.linalg.norm(q - np.outer(h, n0), axis=1)
        parts.append(ENAMEL if rr.max() < 0.0066 and h.min() > t - 0.0005 else HARDWARE)
    base = len(g.f)
    g.add(v, f, uv, HARDWARE, anchor=c0 - n0 * (BAND_T + BAND_LIFT), island=hw_isl)
    for k, p in enumerate(parts):
        if p == ENAMEL:
            g.part[base + k] = ENAMEL
    # the nipples stay covered: the faces between the sheet's vertices must not cut in toward the tips either
    tree = BVHTree.FromPolygons([Vector(p) for p in g.v], [list(fc) for fc in g.f])
    for k, c in enumerate(nips):
        near = W[np.linalg.norm(W - c, axis=1) < TIP_R_M]
        gap = min(tree.find_nearest(Vector(p))[3] for p in near)
        stats["nipple_gap_mm_%d" % k] = round(gap * 1000, 3)
        assert gap >= TIP_GAP_M, ("the bra comes too close to a nipple tip", k, gap)
    stats["tris"] = g.tris()
    for k, name in enumerate(PART_NAMES):
        stats["tris_" + name] = sum(len(fc) - 2 for fc, p in zip(g.f, g.part) if p == k)
    return g, stats, chart, sh, trees


def uv_layout(g, margin=0.0025):
    """The bra's UVs (garment3d.uv_layout): the hardware squeezed into gold patches, the enamel an island of its
    own. Returns uv units per metre."""
    return G3.uv_layout(g, flat=(HARDWARE,), split=(ENAMEL,), inner_scale=0.10, margin=margin)
