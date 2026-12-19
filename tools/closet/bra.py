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
diagonal cup seams carry a 1.6 mm piping. Straps (12 mm) run from a gold ring at each cup peak over the shoulder to
the back binding, with a gold slider on the back. A gold medallion sits on the band at the front centre.
The sheet bridges the cleavage and the fold under the breasts (garment3d.hull_field) and shows the nipple as a
soft point (garment3d.bump). Every part keeps CLEAR_M off the skin and the cover.
"""
import math

import numpy as np

import garment as G
import garment3d as G3

AXIS = (0.03, 0.0)  # chart axis (x, y): the middle of the chest section
CHART_TH = np.radians(np.arange(-180.0, 180.01, 0.5))
CHART_Z = np.arange(1.212, 1.402, 0.001)
Z_BOTTOM = 1.226  # sheet bottom edge, under the middle of the underband
# top edge (th degrees, z) on Eve's left, mirrored: gore top in the cleavage, over the breast to the cup peak at
# STRAP_DEG, down under the arm (the armpit skin follows the upper arm above z 1.29) and level across the back
TOP = ((0.0, 1.318), (8.0, 1.322), (20.0, 1.355), (33.0, 1.378), (45.0, 1.382), (58.0, 1.360), (72.0, 1.315),
       (90.0, 1.280), (110.0, 1.272), (140.0, 1.268), (180.0, 1.264))
GORE_DEG = (10.0, 5.5)  # gore side at the bottom edge and at the top edge
SIDE_DEG = (68.0, 70.0)  # side seam at the bottom and at the top edge
DIAG = ((None, 1.262), (38.0, 1.279), (None, 1.298))  # diagonal cup seam: from the gore side to the side seam
STRAP_DEG, BACK_STRAP_DEG = 45.0, 140.0  # strap root at the cup peak, strap end on the back top edge
FINE_M, COARSE_M, BAND_M, SPOT_M = 0.003, 0.0065, 0.006, 0.014
CLEAR_M = 0.0008  # sheet off the skin and the cover
SEAM_SINK_M = 0.0003  # seam lines sink this far toward the skin
GORE, UPPER_L, UPPER_R, LOWER_L, LOWER_R, WING_L, WING_R = range(7)
PANEL_NAMES = ("gore", "upper_l", "upper_r", "lower_l", "lower_r", "wing_l", "wing_r")
# edge treatments (metres)
BAND_W, BAND_T, BAND_LIFT = 0.018, 0.0012, 0.0002  # underband: width, shell thickness, over the sheet
BIND_W, BIND_T, BIND_LIFT, BIND_IN = 0.012, 0.0010, 0.0002, 0.0055  # binding: centre this far inside the edge
PIPE_R, PIPE_SIDES = 0.0008, 8
STRAP_W, STRAP_T, STRAP_CLEAR = 0.012, 0.0010, 0.0008
RING = (0.012, 0.008, 0.0025, 0.001)  # strap ring centre line w x h, corner radius, wire radius
SLIDER = (0.016, 0.008, 0.002, 0.0008)
HW_GAP = 0.002  # hardware sits this far off the fabric under it
MEDAL_R, MEDAL_T = 0.010, 0.003
STEP_M = 0.006  # sweep ring spacing along a path


def mirror(pts):
    return [(-t, z) for t, z in pts]


def _cr(points, step):
    """Catmull-Rom through (th degrees, z) points in a metric-ish space (0.1 m per radian)."""
    p = [(math.radians(t) * 0.1, z) for t, z in points]
    return [(math.degrees(a / 0.1), z) for a, z in G.catmull_rom(p, step)]


def top_curve():
    """The whole top edge, th from -180 to 180 (degrees), z."""
    pts = mirror(TOP[::-1])[:-1] + list(TOP)
    return _cr(pts, 0.001)


def z_top(th_deg, top):
    ths = [p[0] for p in top]
    return float(np.interp(th_deg, ths, [p[1] for p in top]))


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
