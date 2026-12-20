#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Garment build steps on the body (Blender's mathutils and numpy), shared by the SBO bra and brief.

World metres: +X front, Y lateral (+Y Eve's left), Z up.
Chart: cuts are laid out on a cylinder round a vertical axis inside the torso. The chart holds a radius field r
over (th, z): the body under a horizontal ray from the axis outward at angle th and height z. hull_field() lifts it
onto its hull along rows and columns, so the field spans the hollows (the cleavage, the fold under the breasts,
the spine) the way stretched fabric does. s is the arc length along a row of the field from th 0, so a panel
meshed in (s, z) keeps its size on the body (sheet()).
bump(): a Gaussian rise over a point (the nipple) that the field smooths away, just high enough to clear it.
soft_point(): bump(), then a top-up to a target height over the thin plate fill (the nipple point measure).
push_out(): moves sheet points that come closer than clear to the body out along the body normal.
thinplate(): the biharmonic fill of a height grid inside a radius, to measure a point (the nipple) over it.
thin_plate() and ring_fit(): a thin plate spline through scattered heights (the fair surface of a ring round a
spot: the bra's nipple bridge, bake.py's stomach and areola).
sink_seams() sinks the seam lines toward the skin, solidify() gives the sheet its thickness.
Strips on the surface (strip, lip), hardware solids (lathe, wire_loop, bar) and the Garment that gathers them
(closed parts always face outward), uv_layout() and taut_path() for straps are shared too.
"""
import math

import numpy as np

import garment as G


TPS_LAMBDA = 1e-7  # thin plate smoothing (m^2) of every ring fit (ring_fit): close to interpolation


def thin_plate(points, values, lam):
    """2D thin plate spline through points (n, 2) with smoothing lam. Returns f(q (m, 2)) -> (m,)."""
    def kernel(a, b):
        r = np.linalg.norm(a[:, None] - b[None], axis=2)
        return np.where(r > 0, r * r * np.log(np.where(r > 0, r, 1.0)), 0.0)

    n = len(points)
    poly = np.c_[np.ones(n), points]
    a = np.zeros((n + 3, n + 3))
    a[:n, :n] = kernel(points, points) + lam * np.eye(n)
    a[:n, n:], a[n:, :n] = poly, poly.T
    sol = np.linalg.solve(a, np.r_[values, np.zeros(3)])
    return lambda q: kernel(q, points) @ sol[:n] + np.c_[np.ones(len(q)), q] @ sol[n:]


def ring_fit(u, w, h, ring, bin_m, lam=TPS_LAMBDA):
    """A fair surface h(u, w): a thin plate spline through the points in ring (mask), one mean point per bin of
    bin_m (split seam vertices are one point). Returns f(q (m, 2)) -> (m,)."""
    inv = np.unique(np.round(np.c_[u[ring], w[ring]] / bin_m).astype(int), axis=0, return_inverse=True)[1].ravel()
    count = np.bincount(inv)
    return thin_plate(np.c_[np.bincount(inv, u[ring]), np.bincount(inv, w[ring])] / count[:, None],
                      np.bincount(inv, h[ring]) / count, lam)


class Chart:
    """Cylinder chart over the body (see the module text). ths radians, zs metres (rows).

    r: radius from the axis per cell: the first skin hit from the axis (tree), or the last crossing of outer
    (the body without the arms) when that lies further out within OUTER_M (the breast over the fold under it).
    A miss holds the nearest radius of its row. Then the caller smooths spots (smooth_spot), lifts the field onto
    its hull (hull_field) and may smooth the spots again. Last it calls surface(): s and the points follow the
    final field."""

    OUTER_M = 0.08
    period = 2 * math.pi  # th wraps round (the cut at +-pi)
    eps = (0.004, 0.002)  # finite steps in th and z for a normal

    def __init__(self, tree, axis, ths, zs, outer=None, reach=0.4):
        from mathutils import Vector

        self.axis, self.reach = axis, reach
        self.ths, self.zs = np.asarray(ths, float), np.asarray(zs, float)
        r = np.full((len(self.zs), len(self.ths)), np.nan)
        for i, z in enumerate(self.zs):
            for j, t in enumerate(self.ths):
                d = Vector((math.cos(t), math.sin(t), 0.0))
                o = Vector((axis[0], axis[1], z))
                loc = tree.ray_cast(o, d, reach)[0]
                if loc is None:
                    continue
                r[i, j] = first = math.hypot(loc.x - axis[0], loc.y - axis[1])
                last, travel = None, 0.0
                while outer is not None:
                    hit = outer.ray_cast(o, d, reach - travel)
                    if hit[0] is None:
                        break
                    last, travel, o = hit[0], travel + hit[3] + 1e-5, hit[0] + d * 1e-5
                if last is not None:
                    rl = math.hypot(last.x - axis[0], last.y - axis[1])
                    if first < rl < first + self.OUTER_M:
                        r[i, j] = rl
        for i in range(len(self.zs)):
            ok = ~np.isnan(r[i])
            if ok.any() and not ok.all():
                r[i, ~ok] = np.interp(self.ths[~ok], self.ths[ok], r[i, ok])
        self.r = r
        self.surface()

    def points(self):
        """World points of every cell (rows, columns, 3)."""
        c, s_ = np.cos(self.ths)[None, :], np.sin(self.ths)[None, :]
        return np.dstack([self.axis[0] + self.r * c, self.axis[1] + self.r * s_, np.repeat(self.zs[:, None],
                                                                                         len(self.ths), 1)])

    def surface(self):
        """Arc lengths s along each row of the current field, 0 at th 0. A chart over the whole turn (columns at
        -pi and pi) is made periodic first: both end columns take their mean, so the two sides of the cut at th
        +-pi meet (the hull of a row does not wrap round)."""
        if self.ths[0] <= -math.pi + 1e-9 and self.ths[-1] >= math.pi - 1e-9:
            self.r[:, 0] = self.r[:, -1] = 0.5 * (self.r[:, 0] + self.r[:, -1])
        seg = np.linalg.norm(np.diff(self.points(), axis=1), axis=2)
        s = np.concatenate([np.zeros((len(self.zs), 1)), np.cumsum(seg, axis=1)], axis=1)
        self.s = s - s[:, [int(np.argmin(abs(self.ths)))]]

    SPOT_BIN_M = 0.0015  # smooth_spot fits one mean point per bin of this size (angle times radius, z)

    def smooth_spot(self, c, r_in, r_out):
        """Replace the field within r_in of the world point c by a thin plate spline through the field on the ring
        r_in..r_out (fabric that bridges a nipple and its areola: the fill follows the breast's fair curve, a quadric
        over 60 mm does not). The spline runs over angle times radius and z: the arc length s bends over the areola
        it bridges. Returns the largest drop."""
        d = np.linalg.norm(self.points() - np.asarray(c), axis=2)
        i0, j0 = np.unravel_index(np.argmin(d), d.shape)
        u = np.repeat((self.ths - self.ths[j0])[None, :], len(self.zs), 0) * self.r[i0, j0]
        w = np.repeat((self.zs - self.zs[i0])[:, None], len(self.ths), 1)
        inner = d < r_in
        new = ring_fit(u, w, self.r, (d >= r_in) & (d < r_out), self.SPOT_BIN_M)(np.c_[u[inner], w[inner]])
        drop = float((self.r[inner] - new).max())
        self.r[inner] = new
        return drop

    def _row(self, z):
        i = int(np.clip(np.searchsorted(self.zs, z) - 1, 0, len(self.zs) - 2))
        return i, float(np.clip((z - self.zs[i]) / (self.zs[i + 1] - self.zs[i]), 0.0, 1.0))

    def _at(self, F, th, z):
        i, t = self._row(z)
        return float((1 - t) * np.interp(th, self.ths, F[i]) + t * np.interp(th, self.ths, F[i + 1]))

    def s_of(self, th, z):
        return self._at(self.s, th, z)

    def th_of(self, s, z):
        i, t = self._row(z)
        return float((1 - t) * np.interp(s, self.s[i], self.ths) + t * np.interp(s, self.s[i + 1], self.ths))

    def point(self, th, z):
        """World point of the field at th (any turn), z."""
        r = self._at(self.r, math.remainder(th, 2 * math.pi), z)
        return np.array([self.axis[0] + r * math.cos(th), self.axis[1] + r * math.sin(th), z])

    def out(self, th, z):
        """The chart ray's direction at (th, z): outward."""
        return np.array([math.cos(th), math.sin(th), 0.0])

    def ray(self, th, z):
        """Origin and direction of the chart ray at (th, z)."""
        return np.array([self.axis[0], self.axis[1], z]), self.out(th, z)

    def across(self, at, d, point=None):
        """The chart step per metre across a path at (th, z) that runs along the chart step d (either side). point
        is not needed: the cylinder's own radius gives it."""
        r = math.hypot(*(self.point(*at)[:2] - np.asarray(self.axis)))
        e = np.array([d[0] * r, d[1]])
        e /= np.linalg.norm(e)
        return np.array([-e[1] / r, e[0]])


class SphereChart:
    """Chart over a body region seen from a point inside it (centre, in the pelvis for the brief): rays from centre.
    Its coordinates (p, q) are metres on a plane: the ray at (p, q) leaves centre at the angle rho = |(p, q)| / scale
    from straight down, turned atan2(q, p) from +x (an azimuthal equidistant map round -z, so the crotch under
    centre has no seam and no pole). Straight up (rho = pi) is the only point the chart cannot hold. point() is the
    first hit of tree along the ray (the body surface seen from inside), or the last hit of over within over_m past
    it (a shell on the skin, the cover: seen from inside the skin comes first). s_of and th_of are the identity:
    the sheet is meshed in (p, q). period None: nothing wraps round."""

    period = None
    eps = (0.002, 0.002)

    def __init__(self, tree, centre, scale, reach=0.6, over=None, over_m=0.0):
        self.tree, self.centre, self.scale, self.reach = tree, np.asarray(centre, float), scale, reach
        self.over, self.over_m = over, over_m

    def out(self, p, q):
        rho, phi = math.hypot(p, q) / self.scale, math.atan2(q, p)
        return np.array([math.sin(rho) * math.cos(phi), math.sin(rho) * math.sin(phi), -math.cos(rho)])

    def ray(self, p, q):
        return self.centre, self.out(p, q)

    def param(self, point):
        """(p, q) of the ray from centre through a world point."""
        d = np.asarray(point, float) - self.centre
        d /= np.linalg.norm(d)
        rho = math.acos(max(-1.0, min(1.0, -float(d[2]))))
        phi = math.atan2(float(d[1]), float(d[0]))
        return self.scale * rho * math.cos(phi), self.scale * rho * math.sin(phi)

    def point(self, p, q):
        from mathutils import Vector

        d = self.out(p, q)
        loc = self.tree.ray_cast(Vector(self.centre), Vector(d), self.reach)[0]
        assert loc is not None, ("chart ray missed the body", p, q)
        if self.over is not None:
            o, left = loc, self.over_m
            while left > 0:
                hit = self.over.ray_cast(o + Vector(d) * 1e-6, Vector(d), left)
                if hit[0] is None:
                    break
                left -= hit[3] + 1e-6
                o = loc = hit[0]
        return np.array(loc)

    def s_of(self, p, q):
        return p

    def th_of(self, s, q):
        return s

    def across(self, at, d, point=None, h=0.0015):
        """The chart step per metre across a path at (p, q) that runs along the chart step d (either side), from the
        Jacobian of point (default: the chart's own point(); a strip passes the garment surface's) over steps of h:
        fine steps on a faceted body would turn the strip's edges into a saw."""
        point = point or self.point
        c = np.asarray(at, float)
        J = np.c_[(point(c[0] + h, c[1]) - point(c[0] - h, c[1])) / (2 * h),
                  (point(c[0], c[1] + h) - point(c[0], c[1] - h)) / (2 * h)]
        t = J @ np.asarray(d, float)
        a = np.cross(np.cross(J[:, 0], J[:, 1]), t)
        a /= np.linalg.norm(a)
        return np.linalg.lstsq(J, a, rcond=None)[0]


def sheet(chart, outline, lines, fine, coarse, band, spots=(), holes=()):
    """Mesh a panel sheet laid out in the chart.

    The sheet lies on the chart's field (chart.point); n is the outward chart ray.
    holes: closed loops inside the outline (the brief's leg openings), each as pieces like the outline: no face
    inside them; their piece ends are vertices, so a seam can end on one. res["holes"] holds their vertex loops.
    outline: the closed outline as pieces, lists of (th, z), each starting where the last one ended; lines: seams
    inside it, each as pieces the same way; spots: ((th, z), radius) for the fine spacing. Each piece is resampled
    every fine in (s, z) and keeps its ends, so a seam that ends on a piece end of the outline or of another seam
    meets it in one vertex. A piece on the cut at th +-pi is resampled in z, so both sides of the cut get the same
    points: they are merged (the back seam), and the edges along the cut are a seam between the panels.
    Returns a dict: v (n, 3) points, n (n, 3) outward ray directions, th_z (n, 2),
    f (m, 3) triangles (counter-clockwise seen from outside),
    h (n,) target spacing, seam {vertex: (prev, next)} along the lines, lines [[vertex, ...], ...] for each line,
    pieces [[vertex, ...], ...] for each outline piece (both ends included), region (m,) the panel of each face
    (faces joined across edges that are not on a seam).
    Vertices closer than 0.05 mm (the two sides of the cut at th = +-pi) are merged."""
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt

    def on_cut(t):
        return abs(abs(t) - math.pi) < 1e-9

    def join(pieces, marks=None, cut_th=None):
        out = []
        for pc in pieces:
            cut = all(on_cut(t) for t, _ in pc)
            if cut:
                r = [(chart.s_of(pc[0][0], z), z) for _, z in G.resample([(0.0, z) for _, z in pc], fine)]
            else:
                r = G.resample([(chart.s_of(t, z), z) for t, z in pc], fine)
            if marks is not None:
                marks.append(len(out) - (1 if out else 0))
            if cut_th is not None:  # th of the points on the cut: s does not give it back exactly
                cut_th += [pc[0][0] if cut else math.nan] * (len(r) - (1 if out else 0))
                if out and cut:
                    cut_th[len(out) - 1] = pc[0][0]
            out += r[1:] if out else r
        return out

    marks, cut_th = [], []
    out2 = join(outline, marks, cut_th)[:-1]  # the last piece ends where the first starts
    if all(on_cut(t) for t, _ in outline[-1]):
        cut_th[0] = outline[-1][0][0]
    holes2 = [join(h) for h in holes]  # each ends on its first point: a closed polyline
    lines2 = [join(ln) for ln in lines] + holes2
    spots2 = [((chart.s_of(t, z), z), r) for (t, z), r in spots]
    inner = [p for p in G.fill_points(out2, lines2, fine, coarse, band, spots2)
             if not any(G.point_in_poly(p, h) for h in holes2)]
    coords = out2 + [p for ln in lines2 for p in ln] + inner
    edges, k = [], len(out2)
    for ln in lines2:
        edges += [(k + i, k + i + 1) for i in range(len(ln) - 1)]
        k += len(ln)
    vs, _, fs, orig, _, _ = delaunay_2d_cdt([Vector(c) for c in coords], edges, [list(range(len(out2)))], 1,
                                            1e-7, True)
    fs = [f for f in fs if not any(G.point_in_poly(tuple(sum(vs[i][j] for i in f) / 3 for j in range(2)), h)
                                   for h in holes2)]
    used = sorted({i for f in fs for i in f})
    remap = {o: n for n, o in enumerate(used)}
    sz = np.array([[vs[i][0], vs[i][1]] for i in used])
    tri = np.array([[remap[i] for i in f] for f in fs])
    # vertex roles from the input points they came from
    src = [orig[i] for i in used]
    starts, k = [], len(out2)
    for ln in lines2:
        starts.append((k, k + len(ln)))
        k += len(ln)
    on_edge = np.array([any(o < len(out2) for o in s) for s in src])
    line_ids = []
    for a, b in starts:
        pos = {o: n for n, s in enumerate(src) for o in s if a <= o < b}
        line_ids.append([pos[o] for o in range(a, b) if o in pos])
    first = {}
    for n, s in enumerate(src):
        for o in s:
            first.setdefault(o, n)
    out_ids = [first[o] for o in range(len(out2))]
    at = G.spacing(out2, lines2, fine, coarse, band, spots2)
    h = np.array([at(tuple(p))[0] for p in sz])
    th = np.array([chart.th_of(s, z) for s, z in sz])
    for n_, s_ in enumerate(src):
        for o in s_:
            if o < len(out2) and not math.isnan(cut_th[o]):
                th[n_] = cut_th[o]
    v = np.array([chart.point(t, z) for t, (_, z) in zip(th, sz)])
    n = np.array([chart.out(t, z) for t, (_, z) in zip(th, sz)]).reshape(-1, 3)  # the chart ray, out
    # merge the two sides of a cut that land on one point
    from mathutils.kdtree import KDTree

    kd = KDTree(len(v))
    for i, p in enumerate(v):
        kd.insert(p, i)
    kd.balance()
    merge = np.arange(len(v))
    for i, p in enumerate(v):
        merge[i] = min(j for _, j, _ in kd.find_range(p, 5e-5))
    keep = np.unique(merge)
    newid = -np.ones(len(v), int)
    newid[keep] = np.arange(len(keep))
    idx = newid[merge]
    tri = idx[tri]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    seam = {}
    lines_out = []
    for ln in line_ids:
        ln = [int(idx[i]) for i in ln]
        lines_out.append(ln)
        for i, x in enumerate(ln):
            seam[x] = (ln[max(i - 1, 0)], ln[min(i + 1, len(ln) - 1)])
    ring = [int(idx[i]) for i in out_ids]
    ends = marks[1:] + [len(out2)]
    pieces = [ring[a:b] + [ring[b % len(ring)]] for a, b in zip(marks, ends)]
    res = dict(v=v[keep], n=n[keep], th_z=np.c_[th, sz[:, 1]][keep], f=tri, h=h[keep], seam=seam,
               lines=lines_out[:len(lines_out) - len(holes)], pieces=pieces,
               holes=[ln[:-1] for ln in lines_out[len(lines_out) - len(holes):]])
    # faces counter-clockwise from outside: the normal points away from the axis like the skin normal
    fn = np.cross(res["v"][tri[:, 1]] - res["v"][tri[:, 0]], res["v"][tri[:, 2]] - res["v"][tri[:, 0]])
    flip = (fn * res["n"][tri].mean(1)).sum(1) < 0
    tri[flip] = tri[flip][:, ::-1]
    res["f"] = tri
    # panels: faces joined across every edge that is not on a seam line (the cut at th +-pi is one)
    cut = {tuple(sorted(e)) for ln in lines_out for e in zip(ln, ln[1:])}
    on = {i for i in ring if on_cut(res["th_z"][i, 0])}
    cut |= {tuple(sorted((int(a), int(b)))) for f in tri for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0]))
            if a in on and b in on}
    owner = {}
    for k, f in enumerate(tri):
        for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
            owner.setdefault(tuple(sorted((int(a), int(b)))), []).append(k)
    region = -np.ones(len(tri), int)
    for k0 in range(len(tri)):
        if region[k0] >= 0:
            continue
        region[k0] = r = region.max() + 1
        stack = [k0]
        while stack:
            k = stack.pop()
            f = tri[k]
            for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
                e = tuple(sorted((int(a), int(b))))
                if e in cut:
                    continue
                for o in owner[e]:
                    if region[o] < 0:
                        region[o] = r
                        stack.append(o)
    res["region"] = region
    return res


def refine(chart, res, factor=1.6, rounds=4):
    """Split the edges of a sheet (from sheet()) longer than factor times their target spacing h at the point of the
    chart's field, along the edge in (th, z), that lies as far from both ends: the chart's z is no length on the
    body, so where the field is steep in z (under and over the breast, the back) the (s, z) mesh comes out long, and
    the middle in (th, z) would land next to one end. A triangle with one split edge becomes two, with
    two three, with three four. Changes res: v, n, th_z, h, f, region (pieces, lines and seam no longer hold and are
    dropped)."""
    v, f, h = res["v"].copy(), res["f"].copy(), res["h"].copy()
    th, zz, region = res["th_z"][:, 0].copy(), res["th_z"][:, 1].copy(), res["region"].copy()
    period = getattr(chart, "period", 2 * math.pi)
    for _ in range(rounds):
        f = flip_edges(v, f, region)
        opp = {}  # edge: the corners across it (a split point next to one would make a sliver: a flip fixes it)
        for t in f.tolist():
            for j in range(3):
                opp.setdefault((min(t[j], t[(j + 1) % 3]), max(t[j], t[(j + 1) % 3])), []).append(t[(j + 2) % 3])
        e = np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], axis=1)
        e = np.unique(e, axis=0)
        long = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1) > factor * 0.5 * (h[e[:, 0]] + h[e[:, 1]])
        if not long.any():
            break
        mid = {}
        new_v, new_th, new_z, new_h = [], [], [], []
        for a, b in e[long]:
            ta, tb = th[a], th[b]
            if period and abs(ta - tb) > period / 2:  # across the back cut
                tb += math.copysign(period, ta - tb)
            za, zb = zz[a], zz[b]
            lo, hi = 0.0, 1.0
            for _ in range(16):  # bisect: the split point as far from a as from b
                q = 0.5 * (lo + hi)
                p = chart.point(ta + (tb - ta) * q, za + (zb - za) * q)
                lo, hi = (q, hi) if np.linalg.norm(p - v[a]) < np.linalg.norm(p - v[b]) else (lo, q)
            q = 0.5 * (lo + hi)
            t = ta + (tb - ta) * q
            t = math.remainder(t, period) if period else t
            p = chart.point(t, za + (zb - za) * q)
            if min(np.linalg.norm(p - v[c]) for c in opp[(int(a), int(b))]) < 0.35 * np.linalg.norm(v[a] - v[b]):
                continue
            mid[(int(a), int(b))] = len(v) + len(new_v)
            new_v.append(p)
            new_th.append(t)
            new_z.append(za + (zb - za) * q)
            new_h.append(0.5 * (h[a] + h[b]))
        if not new_v:
            break
        v = np.r_[v, np.array(new_v)]
        th, zz, h = np.r_[th, new_th], np.r_[zz, new_z], np.r_[h, new_h]

        def m(a, b):
            return mid.get((min(a, b), max(a, b)))

        nf, nr = [], []
        for (a, b, c), r in zip(f.tolist(), region.tolist()):
            ab, bc, ca = m(a, b), m(b, c), m(c, a)
            k = (ab is not None) + (bc is not None) + (ca is not None)
            # rotate so the split edges come first: ab, then bc
            while k and ab is None or k == 2 and bc is None:
                a, b, c = b, c, a
                ab, bc, ca = bc, ca, ab
            if k == 0:
                tris = [(a, b, c)]
            elif k == 1:
                tris = [(a, ab, c), (ab, b, c)]
            elif k == 2:
                d1 = np.linalg.norm(v[a] - v[bc])
                d2 = np.linalg.norm(v[ab] - v[c])
                tris = [(ab, b, bc)] + ([(a, ab, bc), (a, bc, c)] if d1 < d2 else [(a, ab, c), (ab, bc, c)])
            else:
                tris = [(a, ab, ca), (ab, b, bc), (bc, c, ca), (ab, bc, ca)]
            nf += tris
            nr += [r] * len(tris)
        f, region = np.array(nf), np.array(nr)
    f = flip_edges(v, f, region)
    res.update(v=v, f=f, h=h, region=region, th_z=np.c_[th, zz],
               n=np.array([chart.out(t, z) for t, z in zip(th, zz)]).reshape(-1, 3))
    for k in ("pieces", "lines", "seam", "holes"):
        res.pop(k, None)
    return res


def flip_edges(v, f, region, rounds=20):
    """Delaunay edge flips in 3D: an edge inside a region whose two opposite angles add up to more than 180
    degrees is turned to join those corners, unless that folds a face over. The (s, z) chart is stretched in z
    where the field is steep, so its triangles can be needles on the body. Returns the faces (same count, same
    regions; the winding kept)."""
    f = np.array(f, int).copy()
    v = np.asarray(v, float)

    def angle(p, a, b):
        u, w = v[a] - v[p], v[b] - v[p]
        return math.acos(max(-1.0, min(1.0, float(u @ w) / (np.linalg.norm(u) * np.linalg.norm(w) + 1e-30))))

    def normal(t):
        return np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]])

    for _ in range(rounds):
        owner = {}
        for k, t in enumerate(f):
            for j in range(3):
                owner[(int(t[j]), int(t[(j + 1) % 3]))] = k
        done, flips = set(), 0
        for (a, b), k1 in owner.items():
            k2 = owner.get((b, a))
            if k2 is None or a > b or k1 in done or k2 in done or region[k1] != region[k2]:
                continue
            c = int(next(x for x in f[k1] if x not in (a, b)))
            d = int(next(x for x in f[k2] if x not in (a, b)))
            if c == d or (c, d) in owner or (d, c) in owner or angle(c, a, b) + angle(d, a, b) <= math.pi + 1e-9:
                continue
            n1, n2 = (c, a, d), (d, b, c)
            old = normal(f[k1]) + normal(f[k2])
            if normal(n1) @ old <= 0 or normal(n2) @ old <= 0:
                continue
            f[k1], f[k2] = n1, n2
            done |= {k1, k2}
            flips += 1
        if not flips:
            break
    return f


def upper_hull(x, y):
    """The upper concave envelope of the points (x, y) (x rising), at each x: y lifted onto the hull's chords."""
    hull = []
    for p in zip(x, y):
        while len(hull) >= 2 and ((hull[-1][0] - hull[-2][0]) * (p[1] - hull[-2][1])
                                  - (hull[-1][1] - hull[-2][1]) * (p[0] - hull[-2][0])) >= 0:
            hull.pop()
        hull.append(p)
    return np.interp(x, [h[0] for h in hull], [h[1] for h in hull])


def ray_hull(th, r):
    """Radii of the rays from the origin at angles th (rising) to the boundary of the convex hull of their points
    (r cos th, r sin th) and the origin: a cross-section lifted so it spans its hollows (the cleavage)."""
    pts = np.c_[r * np.cos(th), r * np.sin(th)]
    allp = sorted(map(tuple, np.r_[pts, [[0.0, 0.0]]]))

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(p)
        return h

    lower, upper = half(allp), half(allp[::-1])
    hull = np.array(lower[:-1] + upper[:-1])
    a, b = hull, np.roll(hull, -1, 0)
    d = np.c_[np.cos(th), np.sin(th)]
    out = r.copy()
    for k in range(len(a)):
        e = b[k] - a[k]
        den = d[:, 0] * e[1] - d[:, 1] * e[0]
        ok = np.abs(den) > 1e-15
        t = np.where(ok, (a[k][0] * e[1] - a[k][1] * e[0]) / np.where(ok, den, 1), -1)
        u = np.where(ok, (a[k][0] * d[:, 1] - a[k][1] * d[:, 0]) / np.where(ok, den, 1), -1)
        hit = ok & (t > 0) & (u >= -1e-9) & (u <= 1 + 1e-9)
        out = np.where(hit, np.maximum(out, t), out)
    return out


def _runs(mask):
    """(start, end) of each run of True in a 1D bool array, end exclusive."""
    d = np.diff(np.r_[0, mask.astype(int), 0])
    return list(zip(np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]))


def hull_field(R, rows, cols, ths, zs, rounds=2):
    """Lift the radius field R (rows zs, columns angles ths) onto its hull along every row inside the mask rows
    (ray_hull: a horizontal section) and every column inside the mask cols (upper_hull in z and r: a vertical
    section), a few rounds in turn: the surface spans the hollows across and along the body. Other cells keep
    their value."""
    R = R.copy()
    for _ in range(rounds):
        for i in range(R.shape[0]):
            for a, b in _runs(rows[i]):
                R[i, a:b] = ray_hull(ths[a:b], R[i, a:b])
        for j in range(R.shape[1]):
            for a, b in _runs(cols[:, j]):
                R[a:b, j] = upper_hull(zs[a:b], R[a:b, j])
    return R


def vertex_normals(v, f):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-20)


def neighbours(f):
    """The edges of a face list as two index arrays (i, j), each edge in both directions."""
    f = np.asarray(f, int)
    e = np.unique(np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], axis=1), axis=0)
    return np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]]


def smooth_normals(v, f, rings):
    """Vertex normals averaged over rings of neighbours: across a groove they point out of it, not at its walls."""
    n = vertex_normals(np.asarray(v, float), np.asarray(f, int))
    i, j = neighbours(f)
    for _ in range(rings):
        s = n.copy()
        np.add.at(s, i, n[j])
        n = s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-20)
    return n


def bridge(v, f, fixed, normals, steps):
    """Lift-only fill of a sheet (v, f) along normals: each step every vertex not in fixed rises by the outward part
    of its umbrella (the mean of its neighbours minus itself) when that is positive. A hollow (a cleft, a fold, a
    groove) fills toward a membrane across it, a convex part stays: fabric that spans the hollows of the body.
    Returns the lift per vertex (metres); v is not changed."""
    v, normals = np.asarray(v, float), np.asarray(normals, float)
    i, j = neighbours(f)
    deg = np.maximum(np.bincount(i, minlength=len(v)), 1)[:, None]
    free = np.ones(len(v), bool)
    free[list(fixed)] = False
    h = np.zeros(len(v))
    for _ in range(steps):
        p = v + normals * h[:, None]
        mean = np.zeros_like(v)
        np.add.at(mean, i, p[j])
        d = ((mean / deg - p) * normals).sum(1)
        h = np.where(free, h + np.maximum(d, 0.0), h)
    return h


def push_out(v, idx, tree, clear, passes=1):
    """Move the vertices idx of v that lie closer than clear to the body (BVH tree) out along the body normal, up to
    passes times (in a crease a move off one wall can bring a vertex nearer the other). Returns how many moved."""
    from mathutils import Vector

    moved, todo = set(), list(idx)
    for _ in range(passes):
        again = []
        for i in todo:
            loc, nrm, _, _ = tree.find_nearest(Vector(v[i]))
            if loc is None:
                continue
            d = (Vector(v[i]) - loc).dot(nrm)
            if d < clear:
                v[i] = np.array(loc + nrm * clear)
                moved.add(i)
                again.append(i)
        if not again:
            break
        todo = again
    return len(moved)


def bump(v, f, centre, axis, sigma, samples, clear, reach):
    """Lift the sheet (v, f) near the line through centre along axis by a Gaussian bump (sigma, along axis) just
    high enough that it passes clear over every body point in samples within reach of the line (measured along
    the axis): a soft point over a nipple. v is changed in place. Returns the height (metres)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    c, a = np.asarray(centre, float), np.asarray(axis, float) / np.linalg.norm(axis)

    def rho(p):
        rel = p - c
        return np.linalg.norm(rel - np.outer(rel @ a, a), axis=1)

    tree = BVHTree.FromPolygons([Vector(p) for p in v], [list(map(int, t)) for t in f])
    pts = np.asarray(samples, float)
    pts = pts[(rho(pts) < reach) & ((pts - c) @ a > -0.02)]
    need = 0.0
    for p in pts:
        hit = tree.ray_cast(Vector(p + a * 0.05), Vector(-a), 0.1)
        if hit[0] is None:
            continue
        gap = 0.05 - hit[3]  # the sheet over p, along the axis
        g = math.exp(-float(rho(p[None])[0]) ** 2 / (2 * sigma ** 2))
        need = max(need, (clear - gap) / g)
    g = np.exp(-rho(v) ** 2 / (2 * sigma ** 2))
    v += np.outer(g * need, a)
    return need


def soft_point(v, f, centre, axis, sigma, samples, clear, reach, point):
    """A soft point over a nipple: bump() just clear of the samples, then a Gaussian top-up (sigma) along axis until
    the point stands point metres over its thin plate fill (point_height). v is changed in place.
    Returns (bump height, point height, the whole Gaussian's height) in metres."""
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    lift = top = bump(v, f, centre, a, sigma, samples, clear, reach)
    p0 = point_height(v, f, centre, a)
    if p0 < point:
        n = 25
        ii, jj = np.meshgrid(np.arange(-n, n + 1), np.arange(-n, n + 1), indexing="ij")
        g = np.exp(-(ii ** 2 + jj ** 2) * 1e-6 / (2 * sigma ** 2))
        gain = g[n, n] - thinplate(g, 15)[n, n]  # point height per metre of top-up
        rel = v - np.asarray(centre, float)
        rho = np.linalg.norm(rel - np.outer(rel @ a, a), axis=1)
        top += (point - p0) / gain
        v += np.outer((point - p0) / gain * np.exp(-rho ** 2 / (2 * sigma ** 2)), a)
    return lift, point_height(v, f, centre, a), top


def thinplate(H, r_cells, ring=3):
    """Biharmonic fill of the square grid H (odd size, centre cell in the middle) inside r_cells, pinned on the
    ring cells outside it. Returns the filled grid (H outside)."""
    n = H.shape[0]
    m = n // 2
    ii, jj = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    r = np.hypot(ii - m, jj - m)
    unknown = r < r_cells
    known = (r >= r_cells) & (r < r_cells + ring)
    assert not np.isnan(H[known]).any(), "the pinned ring has no height everywhere"
    act = unknown | known
    idx = -np.ones(H.shape, int)
    idx[act] = np.arange(act.sum())
    lap_pts = np.argwhere(unknown | (r < r_cells + 1.5))
    li = {tuple(p): k for k, p in enumerate(lap_pts)}
    st = ((0, 0, -4.0), (1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0))
    L = np.zeros((len(lap_pts), act.sum()))
    for k, (i, j) in enumerate(lap_pts):
        for di, dj, w in st:
            L[k, idx[i + di, j + dj]] += w
    u_pts = np.argwhere(unknown)
    S = np.zeros((len(u_pts), len(lap_pts)))
    for k, (i, j) in enumerate(u_pts):
        for di, dj, w in st:
            S[k, li[(i + di, j + dj)]] += w
    M = S @ L
    ucol, kcol = idx[unknown], idx[known]
    sol = np.linalg.solve(M[:, ucol], -M[:, kcol] @ H[known])
    F = H.copy()
    F[unknown] = sol
    return F


def point_height(v, f, centre, axis, r_fill=15, half=25):
    """Height (metres) of the surface (v, f) at centre over its thin plate fill inside r_fill mm: rays along -axis
    on a 1 mm grid of half mm each way (the nipple point measure of the recon)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    tree = BVHTree.FromPolygons([Vector(p) for p in v], [list(map(int, t)) for t in f])
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    u = np.cross(a, (0.0, 0.0, 1.0))
    u /= np.linalg.norm(u)
    w = np.cross(a, u)
    H = np.full((2 * half + 1, 2 * half + 1), np.nan)
    for i in range(-half, half + 1):
        for j in range(-half, half + 1):
            o = np.asarray(centre) + a * 0.05 + u * i * 0.001 + w * j * 0.001
            hit = tree.ray_cast(Vector(o), Vector(-a), 0.1)
            if hit[0] is not None:
                H[i + half, j + half] = 0.05 - hit[3]
    return float(H[half, half] - thinplate(H, r_fill)[half, half])


class Surface:
    """The finished sheet as a height field over the chart: at(th, z) is the sheet point on the chart ray, normal(th,
    z) the outward normal there. Where the ray misses the sheet: the chart's field, or with extend (the sheet's chart
    coordinates th_z, one row per vertex) the plane of the sheet at its EXTEND_K vertices nearest in the chart
    (blended, the farthest at weight 0, so the plane moves smoothly along the edge), met by the ray: an edge
    treatment past the sheet's edge stays level with the sheet instead of dropping onto the body (or onto a thigh
    past a fold)."""

    EXTEND_K = 6

    def __init__(self, chart, v, f, extend=None):
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree
        from mathutils.kdtree import KDTree

        self.chart = chart
        self.tree = BVHTree.FromPolygons([Vector(p) for p in v], [list(map(int, t)) for t in f])
        self.kd = None
        if extend is not None:
            self.v, self.n = np.asarray(v, float), vertex_normals(np.asarray(v, float), np.asarray(f, int))
            self.kd = KDTree(len(extend))
            for i, (t, z) in enumerate(extend):
                self.kd.insert((t, z, 0.0), i)
            self.kd.balance()

    def at(self, th, z):
        from mathutils import Vector

        o, d = self.chart.ray(th, z)
        hit = self.tree.ray_cast(Vector(o), Vector(d), 0.5)
        if hit[0] is not None:
            return np.array(hit[0])
        if self.kd is None:
            return self.chart.point(th, z)
        near = self.kd.find_n((th, z, 0.0), self.EXTEND_K)
        w = np.array([(1.0 - dist / max(near[-1][2], 1e-12)) ** 2 for _, _, dist in near]) + 1e-9
        ks = [k for _, k, _ in near]
        p = (self.v[ks] * w[:, None]).sum(0) / w.sum()
        n = (self.n[ks] * w[:, None]).sum(0)
        n /= np.linalg.norm(n)
        dn = float(np.dot(d, n))
        return o + d * float(np.dot(p - o, n)) / dn if abs(dn) > 0.2 else p

    def normal(self, th, z):
        e_th, e_z = self.chart.eps
        n = np.cross(self.at(th + e_th, z) - self.at(th - e_th, z), self.at(th, z + e_z) - self.at(th, z - e_z))
        n /= np.linalg.norm(n)
        return n if n @ self.chart.out(th, z) > 0 else -n


def even_path(surface, thz, step):
    """(th, z) points every step metres along the polyline thz on the surface (both ends kept)."""
    p = np.array([surface.chart.point(t, z) for t, z in thz])
    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    n = max(int(round(s[-1] / step)), 1)
    at = np.linspace(0.0, s[-1], n + 1)
    a = np.asarray(thz, float)
    return list(zip(np.interp(at, s, a[:, 0]), np.interp(at, s, a[:, 1])))


WALK_M = 0.0015  # strip(metric=True): steps of the walk across a ring (as across(): finer steps add the facets)


# fan_frames: passes at most, rings the fan zone reaches round a fold at most, passes on once none folds (they fair
# away the dip a fan leaves in the tips' track)
FAN_ROUNDS, FAN_REACH, FAN_FAIR = 300, 12, 20


def fan_frames(surface, a, frames, walks, across_at, closed, reach, least):
    """Fan a strip's rings (frames: their across directions per path point a, changed in place) where a tight bend
    of the path folds the band: on the inside of a bend tighter than the band is wide its rings, square to the path,
    cross before their far tips (reach metres across), which then step back. The fan zone starts at the rings whose
    far tips step less than least of the path's step forward (fan_ratio) and grows by a ring each way every pass, up
    to FAN_REACH rings round them (a sharp corner elsewhere on the path keeps its rings).
    Each pass fairs the far tips' track in the zone (in the chart, its axes in metres where the path runs) and turns
    each ring there toward its far tip, until none folds and FAN_FAIR passes more. The path edge stays where it is.
    Each ring keeps its length."""
    p = np.array([surface.at(*c) for c in a])
    m = len(a)
    period = surface.chart.period
    h = 1e-4
    mid = a[m // 2]
    unit = np.array([np.linalg.norm(surface.at(mid[0] + h, mid[1]) - surface.at(mid[0] - h, mid[1])),
                     np.linalg.norm(surface.at(mid[0], mid[1] + h) - surface.at(mid[0], mid[1] - h))]) / (2 * h)
    seeds, clean = np.zeros(m, bool), 0

    def grow(mask):
        return mask | np.roll(mask, 1) | np.roll(mask, -1) if closed else \
            mask | np.r_[False, mask[:-1]] | np.r_[mask[1:], False]

    def rel(c, o):  # chart step from o to c, in metres along the chart's axes
        d = np.asarray(c, float) - o
        if period:
            d[0] = math.remainder(d[0], period)
        return d * unit
    for n in range(FAN_ROUNDS):
        walks.clear()
        ends = [across_at(i, reach[i]) for i in range(m)]
        tips = np.array([surface.at(*c) for c in ends])
        bad = fan_ratio(p, tips, closed) < least
        clean = 0 if bad.any() else clean + 1
        if not seeds.any() and not bad.any() or clean > FAN_FAIR:
            return
        seeds |= bad | np.roll(bad, -1)
        zone = seeds
        for _ in range(min(n + 1, FAN_REACH)):
            zone = grow(zone)
        c = np.array([rel(ends[i], a[0]) for i in range(m)])
        for k in np.nonzero(zone)[0]:
            j0, j1 = ((k - 1) % m, (k + 1) % m) if closed else (max(k - 1, 0), min(k + 1, m - 1))
            want = (c[j0] + 2.0 * c[k] + c[j1]) / 4.0 - rel(a[k], a[0])
            d = want / unit
            frames[k] = d * (np.linalg.norm(frames[k]) / max(np.linalg.norm(d), 1e-12))
    raise AssertionError(("fan_frames: the band still folds", np.nonzero(bad)[0].tolist()))


def fan_ratio(path_pts, tips, closed):
    """Per ring of a strip: its far tip's step to the next ring (tips) along the path's own step (path_pts), over
    that step's length squared. Under 0 the band folds there."""
    nxt = (lambda q: np.roll(q, -1, 0)) if closed else (lambda q: np.r_[q[1:], q[-1:]])
    s, e = nxt(path_pts) - path_pts, nxt(tips) - tips
    n2 = (s * s).sum(1)
    return np.where(n2 > 0, (e * s).sum(1) / np.maximum(n2, 1e-18), 1.0)


def strip(surface, path, profile, offset, lift, inward_z, closed=False, chunk=None, scale=None, metric=False,
          fan=None):
    """Sweep the closed profile (across, height) along a chart path (th, z) on the surface. across runs in the
    surface across the path, offset (one, or one per path point) added and positive toward the side where z grows if
    inward_z > 0 (else
    falls), or toward the side for which inward_z(path point, chart step across) is true when it is a function;
    height runs along the surface normal, lift added. scale (one factor per path point) narrows across + offset
    there: a band that tapers, its edge on the path kept where offset puts it at scale 1. metric: across + offset
    is a length on the surface, walked along the ring's across line in WALK_M steps (a band of one width where the
    chart stretches across it); else it is scaled by the chart step per metre at the path point. fan: the rings fan
    out where they would fold (fan_frames, fan its least). Returns sweep()'s verts, faces, uvs (metres) and the chunk
    of each face (chunk_ids)."""
    a = np.asarray(path, float)
    m = len(a)
    period = surface.chart.period
    frames = []
    for i in range(m):
        i0, i1 = (i - 1) % m if closed else max(i - 1, 0), (i + 1) % m if closed else min(i + 1, m - 1)
        d = a[i1] - a[i0]
        if period:
            d[0] = math.remainder(d[0], period)
        perp = surface.chart.across(a[i], d, surface.at)  # chart step per metre across the path
        keep = inward_z(a[i], perp) if callable(inward_z) else perp[1] * inward_z >= 0
        if not keep:
            perp = -perp
        frames.append(perp)
    cache = {}
    sc = np.ones(m) if scale is None else np.asarray(scale, float)
    offs = np.broadcast_to(np.asarray(offset, float), (m,))
    walks = {}

    def across_at(i, d):
        if not metric or d == 0.0:
            return a[i] + frames[i] * d
        sign = 1.0 if d > 0 else -1.0
        n = int(math.ceil(abs(d) / WALK_M)) + 2
        w = walks.get((i, sign), ())
        while len(w) < n + 1 or w[-1] < abs(d):  # walk on where the surface gives less length per step
            assert n < 100 * (abs(d) / WALK_M + 2), ("strip walk does not reach the band edge", a[i], d)
            n = max(n, 2 * (len(w) - 1))
            steps = a[i] + np.outer(np.arange(n + 1) * sign * WALK_M, frames[i])
            p = np.array([surface.at(*c) for c in steps])
            w = walks[(i, sign)] = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        k = np.interp(abs(d), w, np.arange(len(w)))
        return a[i] + frames[i] * (sign * WALK_M * k)

    if fan is not None:
        fan_frames(surface, a, frames, walks, across_at, closed, [max((x + offs[i]) * sc[i] for x, _ in profile)
                                                                   for i in range(m)], fan)

    def place(i, x, h):
        key = (i, round(x + offs[i], 6))
        if key not in cache:
            th, z = across_at(i, (x + offs[i]) * sc[i])
            cache[key] = (surface.at(th, z), surface.normal(th, z))
        p, n = cache[key]
        return tuple(p + n * (h + lift))

    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff([surface.chart.point(t, z) for t, z in a], axis=0), axis=1))]
    v, f, uv = G.sweep(m, profile, place, closed_path=closed, along=s, chunk=chunk)
    return v, f, uv, chunk_ids(s, len(profile), len(f), chunk)


def chunk_ids(along, m, faces, chunk):
    """The UV chunk of each face of a sweep (sweep() with chunk: faces run ring by ring, m per ring)."""
    if not chunk:
        return [0] * faces
    return [int(math.floor(along[k // m] / chunk + 1e-9)) for k in range(faces)]


def metric_v(uvs, m, scale, closed):
    """A sweep's uvs (sweep(): faces ring by ring, m per ring, corners 0 and 3 on ring i, 1 and 2 on the next) with
    each corner's v times its ring's scale (strip(scale)): across a band that scale widens the v stays metres, so its
    fabric keeps its size and its texels per mm."""
    sc = np.asarray(scale, float)
    n = len(sc)
    out = []
    for k, fc in enumerate(uvs):
        i = k // m
        j = (i + 1) % n if closed else min(i + 1, n - 1)
        s = (sc[i], sc[j], sc[j], sc[i])
        out.append(tuple((u, v * s[c]) for c, (u, v) in enumerate(fc)))
    return out


def tip_distance(profile, scale, closed, faces):
    """Per face of a sweep (as metric_v) of the profile scaled across by scale per ring: its corners' distance
    (metres) from the band's nearer tip on its top side (the profile's highest height), -1 for a face off it."""
    m = len(profile)
    sc = np.asarray(scale, float)
    n = len(sc)
    hi = max(h for _, h in profile)
    half = max(abs(x) for x, _ in profile)
    out = []
    for k in range(faces):
        i, q = divmod(k, m)
        j = (i + 1) % n if closed else min(i + 1, n - 1)
        (x0, h0), (x1, h1) = profile[q], profile[(q + 1) % m]
        if abs(h0 - hi) > 1e-12 or abs(h1 - hi) > 1e-12:
            out.append((-1.0,) * 4)
            continue
        out.append(((half - abs(x0)) * sc[i], (half - abs(x0)) * sc[j], (half - abs(x1)) * sc[j],
                    (half - abs(x1)) * sc[i]))
    return out


def cap_ends(verts, faces, m, rings):
    """Close an open sweep (rings of m profile points) with an n-gon at each end, wound like the sweep's walls (every
    edge runs once each way)."""
    first = list(range(m))
    last = [(rings - 1) * m + k for k in range(m)]
    return faces + [tuple(first), tuple(last[::-1])]


def cap_uvs(profile, gap=0.001):
    """UVs of the two caps of cap_ends (metres, the profile's own shape, not mirrored): both beside the strip's
    uvs (u below -gap, where the strip has none), the second above the first."""
    lo = min(h for _, h in profile)
    hi = max(h for _, h in profile)
    w = max(a for a, _ in profile) - min(a for a, _ in profile)
    x0 = -w / 2 - gap
    first = tuple((x0 + a, h - lo) for a, h in profile)
    last = tuple((x0 - a, h - lo + hi - lo + gap) for a, h in profile[::-1])
    return [first, last]


def lathe(profile, sides, centre, axis, ref):
    """Revolve an open profile (radius, height) that starts and ends on the axis (radius 0) round axis through
    centre. ref: a direction across the axis for angle 0. Returns verts, faces (triangles on the axis, quads
    between), uvs (metres, none flipped, none overlapping): the faces that look along the axis planar (radius cos,
    radius sin), the faces that look against it the same mirrored and moved aside, the walls between unrolled
    round the axis (angle times the largest radius, height) below both."""
    n = np.asarray(axis, float) / np.linalg.norm(axis)
    u = np.asarray(ref, float) - n * np.dot(ref, n)
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    c = np.asarray(centre, float)
    inner = profile[1:-1]
    verts = [tuple(c + n * profile[0][1])]
    for k in range(sides):
        ang = 2 * math.pi * k / sides
        d = u * math.cos(ang) + w * math.sin(ang)
        verts += [tuple(c + d * r + n * h) for r, h in inner]
    verts.append(tuple(c + n * profile[-1][1]))
    q, top, bottom = len(inner), 0, len(verts) - 1

    def vid(k, j):
        return 1 + (k % sides) * q + j

    rmax = max(r for r, _ in profile)
    hmax = max(h for _, h in profile)

    def planar(i, back):
        p = np.asarray(verts[i]) - c
        x, y = float(p @ u), float(p @ w)
        return (2.5 * rmax - x, y) if back else (x, y)

    faces, cols = [], []
    for k in range(sides):
        faces.append((top, vid(k, 0), vid(k + 1, 0)))
        for j in range(q - 1):
            faces.append((vid(k, j), vid(k, j + 1), vid(k + 1, j + 1), vid(k + 1, j)))
        faces.append((vid(k, q - 1), bottom, vid(k + 1, q - 1)))
        cols += [k] * (q + 1)
    uvs = []
    for fc, k in zip(faces, cols):
        p = np.asarray([verts[i] for i in fc])
        fn = np.cross(p[1] - p[0], p[-1] - p[0])
        look = np.dot(fn, n) / max(np.linalg.norm(fn), 1e-20)
        if abs(look) >= 0.5:
            uv = [planar(i, look < 0) for i in fc]
        else:  # a wall: unrolled, column k from angle k to k + 1 (the last one ends at a whole turn)
            uv = [(2 * math.pi * (k if (i - 1) // q == k else k + 1) / sides * rmax - math.pi * rmax,
                   float(np.dot(np.asarray(verts[i]) - c, n)) - hmax - rmax - 0.001) for i in fc]
        area = sum(uv[j][0] * uv[(j + 1) % len(uv)][1] - uv[(j + 1) % len(uv)][0] * uv[j][1] for j in range(len(uv)))
        if area < 0:  # keep every UV face unflipped: mirror the face's u about its own middle
            mid = sum(x for x, _ in uv) / len(uv)
            uv = [(2 * mid - x, y) for x, y in uv]
        uvs.append(tuple(uv))
    return verts, faces, uvs


def squeeze_under(uvs, profile, factor=0.15):
    """Shrink the v of a sweep's uvs along the profile's flat underside (its lowest height, the side on the
    skin, never seen) to factor of its length: texels go to the sides that show."""
    m = len(profile)
    lo = min(h for _, h in profile)
    old, new = [0.0], [0.0]
    for k in range(m):
        a, b = profile[k], profile[(k + 1) % m]
        d = math.dist(a, b)
        under = abs(a[1] - lo) < 1e-9 and abs(b[1] - lo) < 1e-9
        old.append(old[-1] + d)
        new.append(new[-1] + d * (factor if under else 1.0))
    return [tuple((u, float(np.interp(v, old, new))) for u, v in fc) for fc in uvs]


def top_v(profile, across, factor=0.15):
    """v (as squeeze_under leaves it) of the point at across on the profile's top side (its highest height)."""
    m = len(profile)
    lo, hi = min(h for _, h in profile), max(h for _, h in profile)
    v = 0.0
    for k in range(m):
        a, b = profile[k], profile[(k + 1) % m]
        d = math.dist(a, b)
        if abs(a[1] - hi) < 1e-9 and abs(b[1] - hi) < 1e-9 and min(a[0], b[0]) <= across <= max(a[0], b[0]):
            return v + d * (across - a[0]) / (b[0] - a[0])
        v += d * (factor if abs(a[1] - lo) < 1e-9 and abs(b[1] - lo) < 1e-9 else 1.0)
    raise ValueError(("across off the top side", across))


def stitch_rows(width, first=0.003, second=0.0046):
    """across of the double topstitch rows first and second in from each edge of a strip width wide."""
    h = width / 2
    return [h - first, h - second, -h + second, -h + first]


def boundary_loops(f):
    """The open edges of a face list, joined into loops of vertex ids (each in its faces' own direction)."""
    directed = {(int(fc[k]), int(fc[(k + 1) % len(fc)])) for fc in f for k in range(len(fc))}
    nxt = {a: b for a, b in directed if (b, a) not in directed}
    loops = []
    while nxt:
        a = next(iter(nxt))
        loop = [a]
        while True:
            b = nxt.pop(loop[-1])
            if b == loop[0]:
                break
            loop.append(b)
        loops.append(loop)
    return loops


def signed_volume(v, f):
    """Volume enclosed by the faces (positive when they face outward)."""
    v = np.asarray(v, float)
    return float(sum(np.dot(v[fc[0]], np.cross(v[fc[k]], v[fc[k + 1]])) for fc in f
                     for k in range(1, len(fc) - 1)) / 6)


def is_closed(f):
    """True when every edge of the faces is used by exactly two of them."""
    use = {}
    for fc in f:
        for k in range(len(fc)):
            e = tuple(sorted((int(fc[k]), int(fc[(k + 1) % len(fc)]))))
            use[e] = use.get(e, 0) + 1
    return all(n == 2 for n in use.values())


def sink_seams(v, f, region, depth):
    """Sink the seam vertices of a sheet (on an edge between faces of two regions, not on the outline) depth along
    -normal: the fabric dips into each panel seam. Returns how many moved."""
    owner = {}
    for k, fc in enumerate(f):
        for a, b in ((fc[0], fc[1]), (fc[1], fc[2]), (fc[2], fc[0])):
            owner.setdefault(tuple(sorted((int(a), int(b)))), []).append(int(region[k]))
    seam = {i for e, r in owner.items() if len(r) == 2 and r[0] != r[1] for i in e}
    seam -= {i for e, r in owner.items() if len(r) == 1 for i in e}
    idx = sorted(seam)
    if idx:
        v[idx] -= vertex_normals(v, f)[idx] * depth
    return len(idx)


def solidify(v, f, thick, tree, clear, passes=1):
    """Give a sheet (v, f: outward faces, open along its outline) a thickness: an inner copy thick inward along
    the vertex normals (its faces reversed), kept clear off the body (BVH tree; where it is pushed, the outer
    point moves out with it), and a rim of quads along every open edge.
    Returns (points: outer then inner, outer faces, inner faces, rim faces, rim loops of outer vertex ids)."""
    v = np.asarray(v, float).copy()
    n = vertex_normals(v, f)
    inner = v - n * thick
    before = inner.copy()
    push_out(inner, range(len(inner)), tree, clear, passes)
    moved = np.linalg.norm(inner - before, axis=1) > 0
    v[moved] = inner[moved] + n[moved] * thick
    m = len(v)
    fo = [tuple(int(i) for i in fc) for fc in f]
    fi = [tuple(int(i) + m for i in fc[::-1]) for fc in f]
    loops = boundary_loops(fo)
    rim = [(b, a, a + m, b + m) for loop in loops for a, b in zip(loop, loop[1:] + loop[:1])]
    return np.r_[v, inner], fo, fi, rim, loops


def lip(surface, path, inward_z, length=0.001, angle=60.0, thick=0.0006, lift=0.0, closed=False, chunk=None):
    """The 1 mm lip edge treatment: the fabric edge on the chart path (th, z) turned length metres out past the
    edge (toward growing z if inward_z > 0) and angle degrees toward the skin, thick metres thick.
    Returns verts, faces, uvs (metres) and chunk ids, as strip() (an open path gets end caps and their uvs)."""
    a = math.radians(angle)
    tip = (length * math.cos(a), -length * math.sin(a))
    prof = [(0.0, 0.0), tip, (tip[0], tip[1] + thick), (0.0, thick)]
    if sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(prof, prof[1:] + prof[:1])) < 0:
        prof = prof[::-1]
    v, f, uv, ch = strip(surface, path, prof, 0.0, lift, inward_z, closed, chunk)
    if not closed:
        f = cap_ends(v, f, len(prof), len(path))
        uv = uv + cap_uvs(prof)
        ch = ch + [ch[0], ch[-1]]
    return v, f, uv, ch


def wire_loop(centre, u, w, n, rect, sides=6):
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

    return G.sweep(m, G.circle(wr, sides), place, closed_path=True,
                   along=np.r_[0.0, np.cumsum([np.linalg.norm(pts[(i + 1) % m] - pts[i]) for i in range(m - 1)])])


def bar(a, b, n, r, sides=6):
    """A straight round bar from a to b with capped ends, lying along n's normal plane. Returns verts, faces,
    uvs."""
    t = (np.asarray(b) - a) / np.linalg.norm(np.asarray(b) - a)
    side = np.cross(t, n)
    pts = [np.asarray(a), np.asarray(b)]
    prof = G.circle(r, sides)

    def place(i, x, h):
        return tuple(pts[i] + side * x + n * h)

    v, f, uv = G.sweep(2, prof, place, along=[0.0, float(np.linalg.norm(np.asarray(b) - a))])
    return v, cap_ends(v, f, sides, 2), uv + cap_uvs(prof)


def taut_path(tree, guide, step, clear, fixed=2, rounds=40, constrain=None):
    """A path through the guide points (Catmull-Rom every step), pulled taut over the body (BVH tree): every point
    but the fixed ones at each end moves toward its neighbours' middle, then back off the body to clear. constrain
    (points -> points), if given, runs between the two each round: a strap that must keep a line (a plane, a fixed
    y) instead of sliding down a slope. Returns (points, body normals under them)."""
    from mathutils import Vector

    pts = np.array(G.catmull_rom([tuple(p) for p in guide], step))
    for _ in range(rounds):
        mid = 0.5 * (pts[:-2] + pts[2:])
        pts[fixed:-fixed] = mid[fixed - 1:len(mid) - fixed + 1]
        if constrain is not None:
            pts[fixed:-fixed] = constrain(pts)[fixed:-fixed]
        push_out(pts, range(fixed, len(pts) - fixed), tree, clear)
    return pts, np.array([np.array(tree.find_nearest(Vector(p))[1]) for p in pts])


def body_trees(body):
    """BVH trees (world metres) of the covered body: skin (base and detail skin), torso (the skin without the arms),
    clear (torso plus the cover: what a garment keeps off) and cover, the world vertices and the vertex ids of the
    cover."""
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
         for k, ps in (("skin", skin), ("torso", torso), ("clear", torso + cover), ("cover", cover))}
    return t, W, sorted({i for p in cover for i in p.vertices})


def local_normal(W, c, r=0.05):
    """The surface normal of the points W at c: the least spread direction of those within r, pointing to +x."""
    near = W[np.linalg.norm(W - c, axis=1) < r]
    _, vec = np.linalg.eigh(np.cov((near - near.mean(0)).T))
    return vec[:, 0] * np.sign(vec[0, 0])


class Garment:
    """Parts gathered into one mesh: v world points, f faces (tuples), part per face, uv per face corner (metres,
    laid out by uv_layout), island per face (faces of one UV island share it; panels 1000 + region, their inner
    side 2000 + region), anchor per vertex (the point whose skin weights it takes), strap per vertex (0, or the
    side 1 / -1 of a strap) and strap_t per vertex (0 keeps the skin weights under the anchor, 1 the strap's own
    bones only; between them a blend). blend: vertex -> ((point, share), ...): that vertex takes the share-weighted
    sum of the skin weights under those points in place of its anchor's."""

    def __init__(self):
        self.v, self.f, self.part, self.uv, self.island = [], [], [], [], []
        self.anchor, self.strap, self.strap_t = [], [], []
        self.blend = {}
        self.islands = 0
        self.stitch = {}  # part: v of its stitch rows (uv_local) on the top side of the strip
        # a strip whose width varies along it (tip_distance): face -> its corners' distance from the strip's nearer
        # tip on its top side (metres, -1 off it); its part's stitch rows at these distances (stitch_tip) in place of v
        self.row, self.stitch_tip = {}, {}
        self.logo = None  # (island, u, v of the logo centre in uv_local, u and v sign to the right and up, height)

    def add(self, verts, faces, uvs, part, anchor=None, strap=0, island=None, strap_t=None, row=None):
        """Add a piece. A closed piece with a negative volume (faces inward, whatever the sweep's direction) is
        turned outward: corner order reversed, u mirrored so that its uvs stay unflipped. row: per face the corners'
        tip distances (g.row). Returns its island."""
        if is_closed(faces) and signed_volume(verts, faces) < 0:
            faces = [tuple(fc[::-1]) for fc in faces]
            uvs = [tuple((-u, w) for u, w in uv[::-1]) for uv in uvs]
            row = None if row is None else [tuple(r[::-1]) for r in row]
        if row is not None:
            self.row.update({len(self.f) + k: tuple(r) for k, r in enumerate(row)})
        base = len(self.v)
        self.v += [tuple(p) for p in verts]
        self.anchor += [tuple(anchor) if anchor is not None else tuple(p) for p in verts]
        self.strap += [strap] * len(verts)
        self.strap_t += list(strap_t) if strap_t is not None else [1.0 if strap else 0.0] * len(verts)
        if island is None:
            island = self.new_island()
        isl = island if isinstance(island, (list, tuple)) else [island] * len(faces)
        for fc, uv, i in zip(faces, uvs, isl):
            self.f.append(tuple(base + int(i) for i in fc))
            self.uv.append(tuple(uv))
            self.part.append(part)
            self.island.append(i)
        return island

    def add_sheet(self, pts, fo, fi, rim, loops, f, region, panel_of, thick, chunk):
        """A solidified panel sheet (solidify(): pts, outer, inner and rim faces, rim loops; f and region of the
        sheet): outer faces on island 1000 + region, inner faces on 2000 + region (both unwrapped by uv_layout),
        the rim quads with uvs along their loop (metres, an island per chunk) and across the thickness. Each face
        takes the part panel_of[region] of its panel (a rim quad: of the panel at its edge)."""
        edge_region = {(int(fc[j]), int(fc[(j + 1) % 3])): int(r) for fc, r in zip(f, region) for j in range(3)}
        rim_uv, rim_isl, rim_part = [], [], []
        k = 0
        for loop in loops:
            p = pts[loop + loop[:1]]
            s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
            ids = self.new_island(int(s[-1] // chunk) + 1)
            ids = ids if isinstance(ids, list) else [ids]
            for j, (a, b) in enumerate(zip(loop, loop[1:] + loop[:1])):
                assert rim[k][:2] == (b, a)
                c = int(s[j] // chunk)
                ua, ub = s[j] - c * chunk, s[j + 1] - c * chunk
                rim_uv.append(((ub, thick), (ua, thick), (ua, 0.0), (ub, 0.0)))
                rim_isl.append(ids[c])
                rim_part.append(panel_of[edge_region[(a, b)]])
                k += 1
        region = [int(r) for r in region]
        isl = [1000 + r for r in region] + [2000 + r for r in region] + rim_isl
        uvs = [tuple((0.0, 0.0) for _ in fc) for fc in fo + fi] + rim_uv  # panels unwrapped in uv_layout
        base = len(self.f)
        self.add(pts, fo + fi + rim, uvs, 0, island=isl)
        self.part[base:] = [panel_of[r] for r in region] * 2 + rim_part

    def new_island(self, n=1):
        """n new island ids (the first when n is 1)."""
        self.islands += n
        return self.islands - n if n == 1 else list(range(self.islands - n, self.islands))

    def add_strip(self, verts, faces, uvs, chunks, part, **kw):
        """A sweep cut into its UV chunks: each chunk its own island (end caps past the chunk list join the first and
        the last chunk)."""
        cid = list(chunks) or [0]
        cid += [cid[0], cid[-1]][:max(len(faces) - len(cid), 0)]
        ids = self.new_island(max(cid) + 1)
        ids = ids if isinstance(ids, list) else [ids]
        return self.add(verts, faces, uvs, part, island=[ids[c] for c in cid[:len(faces)]], **kw)

    def tris(self):
        return sum(len(fc) - 2 for fc in self.f)

    def uv_frame(self, faces, point, normal):
        """uv (as stored) at a world point on the side normal of the faces (face ids), and the signs of u and v to
        the right and up as seen from outside there (right = z cross normal). Returns (u, v, su, sv)."""
        V = np.asarray(self.v)
        best = None
        for k in faces:
            p = V[list(self.f[k])]
            fn = np.cross(p[1] - p[0], p[2] - p[0])
            if np.dot(fn, normal) <= 0.7 * np.linalg.norm(fn):
                continue
            d = np.linalg.norm(p.mean(0) - point)
            if best is None or d < best[0]:
                best = (d, k)
        assert best is not None, "no face looks along the normal there"
        k = best[1]
        p, uv = V[list(self.f[k])], np.asarray(self.uv[k], float)
        A = np.c_[uv - uv.mean(0)]
        J = np.linalg.lstsq(A, p - p.mean(0), rcond=None)[0]  # rows: dP/du, dP/dv
        at = uv.mean(0) + np.linalg.lstsq(J.T, point - p.mean(0), rcond=None)[0]
        right = np.cross((0.0, 0.0, 1.0), normal)
        return float(at[0]), float(at[1]), float(np.sign(J[0] @ right)), float(np.sign(J[1] @ (0.0, 0.0, 1.0)))


def area(p):
    """Area of a planar polygon (2D or 3D corners)."""
    p = np.asarray(p, float)
    if p.shape[1] == 2:
        p = np.c_[p, np.zeros(len(p))]
    return sum(np.linalg.norm(np.cross(p[k] - p[0], p[k + 1] - p[0])) / 2 for k in range(1, len(p) - 1))


def uv_area(uv):
    """Signed area of a UV polygon (positive: not flipped)."""
    return sum(uv[j][0] * uv[(j + 1) % len(uv)][1] - uv[(j + 1) % len(uv)][0] * uv[j][1] for j in range(len(uv))) / 2


def uv_layout(g, flat=(), split=(), inner_scale=0.15, margin=0.0025):
    """Lay out g.uv in [0, 1]: panels (island 1000 and up) unwrapped (conformal, cut at the seams), every island
    scaled to metres (panels turned so up on the body is up; their inner side, island 2000 and up, at inner_scale),
    the faces of the parts flat (one colour, the hardware) squeezed into patches 2 cm wide, the faces of the parts
    split given an island of their own first. g.uv_local keeps these metres per corner (the fabric and stitch
    coordinates). Then Blender packs the islands (margin: a fraction of the texture). Every face must come out
    with a positive UV area (none flipped, none collapsed). Returns uv units per metre."""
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
    me = bpy.data.meshes.new("garment_uv")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("garment_uv", me)
    bpy.context.scene.collection.objects.link(ob)
    for o in bpy.context.scene.objects:  # edit mode takes every selected mesh: the body's UVs stay as they are
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="CONFORMAL", margin=0.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    uvl = me.uv_layers.active.data
    for k, p in zip(pan, me.polygons):
        g.uv[k] = tuple(tuple(uvl[li].uv) for li in p.loop_indices)
    # a sliver (a face under 0.1 mm across) can come out flipped: its panel takes the angle based unwrap instead
    redo = {g.island[k] for k in pan if not uv_area(g.uv[k]) > 1e-12}
    if redo:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
        uvl = me.uv_layers.active.data
        for k, p in zip(pan, me.polygons):
            if g.island[k] in redo:
                g.uv[k] = tuple(tuple(uvl[li].uv) for li in p.loop_indices)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    hw = {g.island[k] for k, p in enumerate(g.part) if p in flat}
    for part in split:
        own = g.new_island()
        for k, p in enumerate(g.part):
            if p == part:
                g.island[k] = own
    V = np.asarray(g.v)
    groups = {}
    for k, i in enumerate(g.island):
        groups.setdefault(i, []).append(k)
    boxes = {}
    for i, ks in groups.items():
        uv = [np.asarray(g.uv[k], float) for k in ks]
        if i >= 1000:  # panel: metres, up is +v
            a3 = sum(area(V[list(g.f[k])]) for k in ks)
            a2 = sum(area(u) for u in uv)
            sc = math.sqrt(a3 / a2) * (inner_scale if i >= 2000 else 1.0)
            A = np.vstack([u for u in uv])
            Z = np.concatenate([V[list(g.f[k]), 2] for k in ks])
            grad = np.linalg.lstsq(np.c_[A, np.ones(len(A))], Z, rcond=None)[0][:2]
            ang = math.atan2(grad[0], grad[1])
            rot = np.array([[math.cos(ang), -math.sin(ang)], [math.sin(ang), math.cos(ang)]])
            uv = [(u @ rot.T) * sc for u in uv]
        elif i in hw:  # one colour: any texel of its patch will do
            A = np.vstack(uv)
            lo, span = A.min(0), np.maximum(A.max(0) - A.min(0), 1e-9)
            uv = [(u - lo) / span * 0.02 for u in uv]
        A = np.vstack(uv)
        lo = A.min(0)
        for k, u in zip(ks, uv):
            g.uv[k] = u - lo
        boxes[i] = A.max(0) - lo
        if g.logo is not None and g.logo[0] == i:  # the logo centre moves with its island
            g.logo = (i, g.logo[1] - lo[0], g.logo[2] - lo[1]) + tuple(g.logo[3:])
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
    me = bpy.data.meshes.new("garment_pack")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("garment_pack", me)
    bpy.context.scene.collection.objects.link(ob)
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    a0 = sum(area(u) for u in g.uv)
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
    bad = [k for k, uv in enumerate(g.uv) if not uv_area(uv) > 1e-12]
    assert not bad, ("faces with a flipped or collapsed UV", len(bad), [(g.part[k], g.island[k], uv_area(g.uv[k]), area(np.asarray(g.v)[list(g.f[k])]), np.round(np.mean(np.asarray(g.v)[list(g.f[k])], 0), 4).tolist()) for k in bad[:10]])
    return math.sqrt(sum(area(u) for u in g.uv) / a0)
