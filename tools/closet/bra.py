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
FINE_M, COARSE_M, BAND_M, SPOT_M = 0.0045, 0.0095, 0.004, 0.012
CLEAR_M = 0.0008  # sheet off the skin and the cover
SEAM_SINK_M = 0.0003  # seam lines sink this far toward the skin
GORE, UPPER_L, UPPER_R, LOWER_L, LOWER_R, WING_L, WING_R = range(7)
PANEL_NAMES = ("gore", "upper_l", "upper_r", "lower_l", "lower_r", "wing_l", "wing_r")
# edge treatments (metres)
BAND_W, BAND_T, BAND_LIFT = 0.018, 0.0012, 0.0002  # underband: width, shell thickness, over the sheet
BIND_W, BIND_T, BIND_LIFT, BIND_IN = 0.012, 0.0010, 0.0002, 0.0055  # binding: centre this far inside the edge
PIPE_R, PIPE_SIDES = 0.0008, 6
STRAP_W, STRAP_T, STRAP_CLEAR = 0.012, 0.0010, 0.0008
RING = (0.012, 0.008, 0.0025, 0.001)  # strap ring centre line w x h, corner radius, wire radius
SLIDER = (0.016, 0.008, 0.002, 0.0008)
HW_GAP = 0.002  # hardware sits this far off the fabric under it
MEDAL_R, MEDAL_T = 0.010, 0.003
STEP_M = 0.008  # sweep ring spacing along a path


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


# parts of the built bra (part ids after the panels)
BAND, BIND, PIPE, SEAM_PIPE, STRAP, HARDWARE, ENAMEL = range(7, 14)
PART_NAMES = PANEL_NAMES + ("band", "binding", "piping", "seam_piping", "strap", "hardware", "enamel")
LOGO_DEG = (18.0, 28.0)  # band UV start and the logo centre (th degrees, Eve's left front)
LOGO_H_M = 0.010  # SBO letter height
LIFT_M = 0.0012  # the field sits this far out before the sheet is meshed (the push-out then has little to do)
NIPPLE_SIGMA_M, NIPPLE_CLEAR_M, NIPPLE_POINT_M = 0.008, 0.0006, 0.0032  # soft point: width, clearance, height
SPOT_FIT = (0.015, 0.025)  # the nipple under the sheet: quadric inside 15 mm fitted on the ring to 25 mm
ROW_HULL_DEG = (60.0, 125.0)  # rows bridge across the front (|th| below) and the back (|th| above)
# strap guide rays: x, |y|, z, ray along +x (1), -x (-1) or down (0). Over the shoulder the strap keeps inside
# |y| 0.08 (0.075 over the shoulder blades): further out the skin follows the raised upper arm and rises over a
# strap that follows the clavicle.
SHOULDER = ((0.20, 0.078, 1.42, -1.0), (-0.005, 0.080, None, 0.0), (-0.20, 0.070, 1.40, 1.0),
            (-0.20, 0.074, 1.33, 1.0))


def body_trees(body):
    """BVH trees (world metres) of the covered body: skin (base and detail skin), torso (the skin without the arms)
    and clear (torso plus the pasties: what the bra keeps off), the world vertices and the cover centres."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    me, mw = body.data, body.matrix_world
    W = np.array([mw @ v.co for v in me.vertices])
    names = [m.name for m in me.materials]
    skin_m = {names.index("MI_Basebody_V02_F2"), names.index("MI_FitBase_Detail")}
    cover_m = names.index("MI_SBO_Cover")
    arm = {g.index for g in body.vertex_groups if any(k in g.name for k in ("UpperArm", "Forearm", "Hand", "Shoulder"))}
    aw = np.array([sum(g.weight for g in v.groups if g.group in arm) for v in me.vertices])
    verts = [Vector(p) for p in W]
    skin = [p for p in me.polygons if p.material_index in skin_m]
    torso = [p for p in skin if aw[list(p.vertices)].max() < 0.5]
    cover = [p for p in me.polygons if p.material_index == cover_m]
    t = {k: BVHTree.FromPolygons(verts, [list(p.vertices) for p in ps])
         for k, ps in (("skin", skin), ("torso", torso), ("clear", torso + cover))}
    nips = []
    for side in (1, -1):
        idx = sorted({i for p in cover for i in p.vertices if W[i][2] > 1.1 and W[i][1] * side > 0})
        nips.append(W[idx].mean(0))
    return t, W, nips


def nipple_axis(W, c):
    """The breast normal at a nipple: the least spread direction of the skin within 5 cm, pointing forward."""
    near = W[np.linalg.norm(W - c, axis=1) < 0.05]
    _, vec = np.linalg.eigh(np.cov((near - near.mean(0)).T))
    return vec[:, 0] * np.sign(vec[0, 0])


def build_sheet(trees, W, nips, sigma=NIPPLE_SIGMA_M, point=NIPPLE_POINT_M):
    """The panel sheet: chart, hull field, mesh, soft nipple points. Returns (chart, sheet dict, stats)."""
    stats = {}
    chart = G3.Chart(trees["skin"], AXIS, CHART_TH, CHART_Z, outer=trees["torso"])
    outline, lines, top, _ = layout()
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
    chart.surface()
    spots = [((math.atan2(c[1] - AXIS[1], c[0] - AXIS[0]), c[2]), SPOT_M) for c in nips]
    sh = G3.sheet(chart, to_rad(outline), [to_rad(ln) for ln in lines], FINE_M, COARSE_M, BAND_M, spots)
    G3.refine(chart, sh)
    v = sh["v"]
    stats["sheet_pushed"] = G3.push_out(v, range(len(v)), trees["clear"], CLEAR_M)
    # soft points: first just clear of the nipple under the pasty, then up to the height of SB's tight tops
    n = 25
    ii, jj = np.meshgrid(np.arange(-n, n + 1), np.arange(-n, n + 1), indexing="ij")
    g = np.exp(-(ii ** 2 + jj ** 2) * 1e-6 / (2 * sigma ** 2))
    gain = g[n, n] - G3.thinplate(g, 15)[n, n]  # point height per metre of bump
    skin_pts = W[np.linalg.norm(W - np.mean(nips, axis=0), axis=1) < 0.25]
    for k, c in enumerate(nips):
        ax = nipple_axis(W, c)
        smp = skin_pts[np.linalg.norm(skin_pts - c, axis=1) < 0.03]
        lift = G3.bump(v, sh["f"], c, ax, sigma, smp, NIPPLE_CLEAR_M, 0.014)
        p0 = G3.point_height(v, sh["f"], c, ax)
        if p0 < point:
            rel = v - c
            rho = np.linalg.norm(rel - np.outer(rel @ ax, ax), axis=1)
            v += np.outer((point - p0) / gain * np.exp(-rho ** 2 / (2 * sigma ** 2)), ax)
        stats["nipple_bump_mm_%d" % k] = round(lift * 1000, 2)
        stats["nipple_point_mm_%d" % k] = round(G3.point_height(v, sh["f"], c, ax) * 1000, 2)
    G3.push_out(v, range(len(v)), trees["clear"], CLEAR_M)
    return chart, sh, stats


def _rows(width, first=0.003, second=0.0046):
    """across of the double topstitch rows first and second in from each edge of a strip width wide."""
    h = width / 2
    return [h - first, h - second, -h + second, -h + first]


def _pipe_profile(r, sides, centre=(0.0, 0.0)):
    return G.circle(r, sides, centre)


def _wire_loop(centre, u, w, n, rect, sides=6):
    """A wire bent into a rounded rectangle rect = (w, h, corner radius, wire radius) in the plane (u, w) at centre,
    lifted along n by its wire radius. Returns verts, faces, uvs."""
    cw, ch, cr, wr = rect
    path = G.rounded_rect(cw, ch, cr, 3)
    pts = [np.asarray(centre) + u * x + w * y + n * wr for x, y in path]
    m = len(pts)

    def place(i, a, h):
        t = pts[(i + 1) % m] - pts[i - 1]
        t /= np.linalg.norm(t)
        side = np.cross(t, n)
        return tuple(pts[i] + side * a + n * h)

    return G.sweep(m, _pipe_profile(wr, sides), place, closed_path=True,
                   along=np.r_[0.0, np.cumsum([np.linalg.norm(pts[(i + 1) % m] - pts[i]) for i in range(m - 1)])])


def _bar(a, b, n, r, sides=6):
    """A straight round bar from a to b (open ends capped), lying along n's normal plane."""
    t = (np.asarray(b) - a) / np.linalg.norm(np.asarray(b) - a)
    side = np.cross(t, n)
    pts = [np.asarray(a), np.asarray(b)]

    def place(i, x, h):
        return tuple(pts[i] + side * x + n * h)

    v, f, uv = G.sweep(2, _pipe_profile(r, sides), place, along=[0.0, float(np.linalg.norm(np.asarray(b) - a))])
    f = G3.cap_ends(v, f, sides, 2)
    uv = uv + [tuple((0.0, 0.0) for _ in f[-2]), tuple((0.0, 0.0) for _ in f[-1])]
    return v, f, uv


class Garment:
    """Parts gathered into one mesh: v world points, f faces (tuples), part per face, uv per face corner (metres,
    laid out by uv_layout), island per face (faces of one UV island share it, panels 1000 + region), anchor per
    vertex (the point whose skin weights it takes) and strap per vertex (0, or the side 1 / -1 of a strap: its
    clavicle and Spine2 only)."""

    def __init__(self):
        self.v, self.f, self.part, self.uv, self.island = [], [], [], [], []
        self.anchor, self.strap = [], []
        self.islands = 0
        self.stitch = {}  # part: v of its stitch rows (uv_local) on the top side of the strip
        self.logo = None  # (island, u, v of the logo centre in uv_local, metres)

    def add(self, verts, faces, uvs, part, anchor=None, strap=0, island=None):
        base = len(self.v)
        self.v += [tuple(p) for p in verts]
        self.anchor += [tuple(anchor) if anchor is not None else tuple(p) for p in verts]
        self.strap += [strap] * len(verts)
        if island is None:
            island = self.new_island()
        isl = island if isinstance(island, (list, tuple)) else [island] * len(faces)
        for fc, uv, i in zip(faces, uvs, isl):
            self.f.append(tuple(base + i for i in fc))
            self.uv.append(tuple(uv))
            self.part.append(part)
            self.island.append(i)
        return island

    def new_island(self, n=1):
        """n new island ids (the first when n is 1)."""
        self.islands += n
        return self.islands - n if n == 1 else list(range(self.islands - n, self.islands))

    def add_strip(self, verts, faces, uvs, chunks, part, **kw):
        """A sweep cut into its UV chunks: each chunk its own island (end caps join the nearest chunk)."""
        n = max(chunks) + 1 if chunks else 1
        ids = self.new_island(n)
        ids = ids if isinstance(ids, list) else [ids]
        cid = list(chunks) + [chunks[0] if chunks else 0, chunks[-1] if chunks else 0]
        return self.add(verts, faces, uvs, part, island=[ids[c] for c in cid[:len(faces)]], **kw)

    def tris(self):
        return sum(len(fc) - 2 for fc in self.f)


def strap_path(trees, surface, side, top):
    """3D points of a strap on Eve's side (1 left, -1 right): from the ring at the cup peak over the shoulder to
    the back binding, taut over the skin. Returns (points, normals, ring centre, ring normal, back end)."""
    from mathutils import Vector

    th_f = math.radians(STRAP_DEG) * side
    z_ring = z_top(STRAP_DEG, top) + 0.004 + RING[1] / 2
    ring_n = surface.normal(th_f, z_ring)
    ring_c = surface.at(th_f, z_ring) + ring_n * HW_GAP
    th_b = math.radians(BACK_STRAP_DEG) * side
    z_b = z_top(BACK_STRAP_DEG, top) - BIND_IN
    n_b = surface.normal(th_b, z_b)
    end = surface.at(th_b, z_b) + n_b * (BIND_LIFT + BIND_T + 0.0008)
    guide = [ring_c + ring_n * 0.0 + np.array([0, 0, RING[1] / 2])]
    for x, y, z, d in SHOULDER:
        if d == 0:
            o, ray = Vector((x, y * side, 1.7)), Vector((0, 0, -1))
        else:
            o, ray = Vector((x, y * side, z)), Vector((d, 0, 0))
        hit = trees["skin"].ray_cast(o, ray, 1.0)
        assert hit[0] is not None, ("strap guide missed the body", x, y, z)
        guide.append(np.array(hit[0]))
    guide.append(end)
    pts = np.array(G.catmull_rom([tuple(p) for p in guide], STEP_M))
    clear = STRAP_CLEAR
    fixed = 2
    for _ in range(40):  # taut: pull every point toward its neighbours' middle, then back off the skin
        mid = 0.5 * (pts[:-2] + pts[2:])
        pts[fixed:-fixed] = mid[fixed - 1:len(mid) - fixed + 1]
        G3.push_out(pts, range(fixed, len(pts) - fixed), trees["skin"], clear)
    nrm = []
    for p in pts:
        loc, n, _, _ = trees["skin"].find_nearest(Vector(p))
        nrm.append(np.array(n))
    nrm[0], nrm[-1] = ring_n, n_b
    return pts, np.array(nrm), ring_c, ring_n, end


def build(body):
    """The SBO bra on the covered body (Blender object). Returns (Garment, stats, chart, sheet, trees)."""
    from mathutils import Vector

    trees, W, nips = body_trees(body)
    chart, sh, stats = build_sheet(trees, W, nips)
    outline, lines, top, diag = layout()
    surface = G3.Surface(chart, sh["v"], sh["f"])
    g = Garment()
    sheet_uv = [tuple((0.0, 0.0) for _ in fc) for fc in sh["f"]]  # unwrapped in uv_layout
    base = len(g.v)
    g.add(sh["v"], [tuple(map(int, fc)) for fc in sh["f"]], sheet_uv, GORE)
    votes = {}
    for k, r in enumerate(sh["region"]):  # each panel is its own part and UV island
        fc = sh["f"][k]
        th = sh["th_z"][fc, 0]
        z = sh["th_z"][fc, 1].mean()
        c = classify(math.degrees(math.atan2(np.sin(th).mean(), np.cos(th).mean())), z, top, diag)
        votes.setdefault(int(r), []).append(c)
        g.island[k] = 1000 + int(r)
    panel = {r: max(set(c), key=c.count) for r, c in votes.items()}
    for k, r in enumerate(sh["region"]):
        g.part[k] = panel[int(r)]
    del base
    chunk = 0.10  # strips are cut into UV islands 10 cm long
    # underband round the bottom edge, binding round the top edge with the gold piping on its outer edge
    # the band starts at LOGO_DEG, so the logo sits inside its first UV island
    bottom = G3.even_path(surface, [(math.radians(t), Z_BOTTOM) for t in np.arange(LOGO_DEG[0], LOGO_DEG[0] + 360.0,
                                                                                    0.5)], STEP_M)
    prof = G.rounded_profile(BAND_W, BAND_T, 3, 2)
    v, f, uv, ch = G3.strip(surface, bottom, prof, 0.0, BAND_LIFT, 1, True, chunk)
    isl = g.add_strip(v, f, G3.squeeze_under(uv, prof), ch, BAND)
    g.stitch[BAND] = [G3.top_v(prof, x) for x in _rows(BAND_W)]
    s_band = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff([chart.point(t, z) for t, z in bottom], axis=0), axis=1))]
    k = int(np.argmin([abs(math.remainder(t - math.radians(LOGO_DEG[1]), 2 * math.pi)) for t, _ in bottom]))
    assert s_band[k] < chunk, "the logo must sit in the band's first UV island"
    g.logo = (isl[0], float(s_band[k]), G3.top_v(prof, 0.0))
    top_path = G3.even_path(surface, [(math.radians(t), z) for t, z in top if -180.0 <= t < 180.0], STEP_M)
    prof = G.rounded_profile(BIND_W, BIND_T, 2, 2)
    v, f, uv, ch = G3.strip(surface, top_path, prof, BIND_IN, BIND_LIFT, -1, True, chunk)
    g.add_strip(v, f, G3.squeeze_under(uv, prof), ch, BIND)
    g.stitch[BIND] = [G3.top_v(prof, x) for x in _rows(BIND_W)]
    pipe = _pipe_profile(PIPE_R, PIPE_SIDES, (0.0, BIND_T / 2))
    v, f, uv, ch = G3.strip(surface, top_path, pipe, BIND_IN - BIND_W / 2 - PIPE_R * 0.4, BIND_LIFT, -1, True,
                            chunk)
    g.add_strip(v, f, uv, ch, PIPE)
    seam_r = PIPE_R * 0.75
    for k, ln in enumerate(lines):
        if k % 3 == 2:  # the side seams stay flat (stitched only)
            continue
        pts = [p for pc in ln for p in (pc if pc is ln[0] else pc[1:])]
        path = G3.even_path(surface, to_rad([pts])[0], STEP_M)
        v, f, uv, ch = G3.strip(surface, path, _pipe_profile(seam_r, 5), 0.0, seam_r * 0.3, 1, False, chunk)
        f = G3.cap_ends(v, f, 5, len(path))
        uv = uv + [tuple((0.0, 0.0) for _ in f[-2]), tuple((0.0, 0.0) for _ in f[-1])]
        g.add_strip(v, f, uv, ch, SEAM_PIPE)
    # straps, rings, tabs and back sliders
    hw_isl = g.new_island()
    prof = G.rounded_profile(STRAP_W, STRAP_T, 2, 2)
    stats["strap_clear_min_mm"] = 1e9
    for side in (1, -1):
        pts, nrm, ring_c, ring_n, end = strap_path(trees, surface, side, top)
        tang = np.gradient(pts, axis=0)
        tang /= np.linalg.norm(tang, axis=1, keepdims=True)
        across = np.cross(nrm, tang)
        across /= np.linalg.norm(across, axis=1, keepdims=True)
        up = np.cross(tang, across)
        s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        v, f, uv = G.sweep(len(pts), prof, lambda i, a, h: tuple(pts[i] + across[i] * a + up[i] * h), along=s,
                           chunk=chunk)
        ch = G3.chunk_ids(s, len(prof), len(f), chunk)
        f = G3.cap_ends(v, f, len(prof), len(pts))
        uv = G3.squeeze_under(uv, prof) + [tuple((0.0, 0.0) for _ in f[-2]), tuple((0.0, 0.0) for _ in f[-1])]
        g.add_strip(v, f, uv, ch, STRAP, strap=side)
        g.stitch[STRAP] = [G3.top_v(prof, x) for x in _rows(STRAP_W)]
        # gold ring at the cup peak: its long side across the strap
        t0 = tang[0]
        a0 = np.cross(ring_n, t0)
        a0 /= np.linalg.norm(a0)
        v, f, uv = _wire_loop(ring_c, a0, np.cross(ring_n, a0), ring_n, RING)
        g.add(v, f, uv, HARDWARE, anchor=ring_c, island=hw_isl)
        # tab from the binding up through the ring's lower bar
        th_f = math.radians(STRAP_DEG) * side
        z0, z1 = z_top(STRAP_DEG, top) - BIND_IN, z_top(STRAP_DEG, top) + 0.004 + RING[3]
        tab = G3.even_path(surface, [(th_f, z0), (th_f, z1)], STEP_M / 2)
        v, f, uv, ch = G3.strip(surface, tab, G.rounded_profile(STRAP_W * 0.8, STRAP_T, 2, 2), 0.0,
                                BIND_LIFT + BIND_T + 0.0002, 1, False, chunk)
        f = G3.cap_ends(v, f, len(G.rounded_profile(STRAP_W * 0.8, STRAP_T, 2, 2)), len(tab))
        uv = uv + [tuple((0.0, 0.0) for _ in f[-2]), tuple((0.0, 0.0) for _ in f[-1])]
        g.add_strip(v, f, uv, ch, STRAP)
        # back slider 4 cm up the strap from its end: a flat frame with a middle bar, on the strap
        i = int(np.searchsorted(s, s[-1] - 0.04))
        c = pts[i] + up[i] * STRAP_T
        v, f, uv = _wire_loop(c, across[i], tang[i], up[i], SLIDER)
        g.add(v, f, uv, HARDWARE, anchor=pts[i], strap=side, island=hw_isl)
        half = SLIDER[0] / 2
        v, f, uv = _bar(c - across[i] * half, c + across[i] * half, up[i], SLIDER[3])
        g.add(v, f, uv, HARDWARE, anchor=pts[i], strap=side, island=hw_isl)
        loc_d = [trees["skin"].find_nearest(Vector(p)) for p in pts]
        stats["strap_clear_min_mm"] = min(stats["strap_clear_min_mm"],
                                          round(min((np.array(p) - np.array(l[0])) @ np.array(l[1])
                                                    for p, l in zip(pts, loc_d)) * 1000, 2))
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
    stats["tris"] = g.tris()
    for k, name in enumerate(PART_NAMES):
        stats["tris_" + name] = sum(len(fc) - 2 for fc, p in zip(g.f, g.part) if p == k)
    return g, stats, chart, sh, trees


def uv_layout(g, margin=0.0025):
    """Lay out g.uv in [0, 1]: panels unwrapped (conformal, cut at the seams), every island scaled to metres
    (panels turned so up on the body is up), the hardware squeezed into one gold patch. g.uv_local keeps these
    metres per corner (the fabric and stitch coordinates). Then Blender packs the islands (margin: a fraction of
    the texture). Returns uv units per metre."""
    import bmesh
    import bpy

    pan = [k for k, i in enumerate(g.island) if i >= 1000]
    bm = bmesh.new()
    vmap = {}
    for k in pan:
        for i in g.f[k]:
            if i not in vmap:
                vmap[i] = bm.verts.new(g.v[i])
    bfs = [bm.faces.new([vmap[i] for i in g.f[k]]) for k in pan]
    isl = {f: g.island[k] for f, k in zip(bfs, pan)}
    for e in bm.edges:
        e.seam = len({isl[f] for f in e.link_faces}) > 1
    me = bpy.data.meshes.new("bra_uv")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("bra_uv", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="CONFORMAL", margin=0.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    uvl = me.uv_layers.active.data
    for k, p in zip(pan, me.polygons):
        g.uv[k] = tuple(tuple(uvl[li].uv) for li in p.loop_indices)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    enamel = g.new_island()
    hw = {g.island[k] for k, p in enumerate(g.part) if p == HARDWARE}
    for k, p in enumerate(g.part):
        if p == ENAMEL:
            g.island[k] = enamel
    V = np.asarray(g.v)
    groups = {}
    for k, i in enumerate(g.island):
        groups.setdefault(i, []).append(k)
    boxes = {}
    for i, ks in groups.items():
        uv = [np.asarray(g.uv[k], float) for k in ks]
        if i >= 1000:  # panel: metres, up is +v
            a3 = sum(_area(V[list(g.f[k])]) for k in ks)
            a2 = sum(_area(u) for u in uv)
            sc = math.sqrt(a3 / a2)
            A = np.vstack([u for u in uv])
            Z = np.concatenate([V[list(g.f[k]), 2] for k in ks])
            grad = np.linalg.lstsq(np.c_[A, np.ones(len(A))], Z, rcond=None)[0][:2]
            ang = math.atan2(grad[0], grad[1])
            rot = np.array([[math.cos(ang), -math.sin(ang)], [math.sin(ang), math.cos(ang)]])
            uv = [(u @ rot.T) * sc for u in uv]
        elif i in hw:  # uniform gold: any texel of its patch will do
            A = np.vstack(uv)
            lo, span = A.min(0), np.maximum(A.max(0) - A.min(0), 1e-9)
            uv = [(u - lo) / span * 0.02 for u in uv]
        A = np.vstack(uv)
        lo = A.min(0)
        for k, u in zip(ks, uv):
            g.uv[k] = u - lo
        boxes[i] = A.max(0) - lo
    g.uv_local = list(g.uv)
    x = 0.0  # spread the islands in a row first: Blender packs islands that touch as one
    off = {}
    for i, b in boxes.items():
        off[i] = np.array([x, 0.0])
        x += b[0] + 0.01
    g.uv = [tuple(tuple(np.asarray(c) + off[i]) for c in uv) for uv, i in zip(g.uv, g.island)]
    # pack with Blender (turns islands freely): the fabric follows uv_local, so a turned island keeps its look
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in g.v]
    uvl = bm.loops.layers.uv.new()
    for fc, uv in zip(g.f, g.uv):
        f = bm.faces.new([vs[i] for i in fc])
        for lp, c in zip(f.loops, uv):
            lp[uvl].uv = c
    me = bpy.data.meshes.new("bra_pack")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("bra_pack", me)
    bpy.context.scene.collection.objects.link(ob)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    a0 = sum(_area(u) for u in g.uv)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="ANY", scale=True, merge_overlap=False,
                            margin_method="FRACTION", margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    data = me.uv_layers.active.data
    g.uv = [tuple(tuple(data[li].uv) for li in p.loop_indices) for p in me.polygons]
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return math.sqrt(sum(_area(u) for u in g.uv) / a0)


def _area(p):
    p = np.asarray(p, float)
    if p.shape[1] == 2:
        p = np.c_[p, np.zeros(len(p))]
    return sum(np.linalg.norm(np.cross(p[k] - p[0], p[k + 1] - p[0])) / 2 for k in range(1, len(p) - 1))
