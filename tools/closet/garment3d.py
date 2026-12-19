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
push_out(): moves sheet points that come closer than clear to the body out along the body normal.
thinplate(): the biharmonic fill of a height grid inside a radius, to measure a point (the nipple) over it.
"""
import math

import numpy as np

import garment as G


class Chart:
    """Cylinder chart over the body (see the module text). ths radians, zs metres (rows).

    r: radius from the axis per cell: the first skin hit from the axis (tree), or the last crossing of outer
    (the body without the arms) when that lies further out within OUTER_M (the breast over the fold under it).
    A miss holds the nearest radius of its row. Then the caller smooths spots (smooth_spot) and lifts the field
    onto its hull (hull_field) and calls surface(): s and the points follow the final field."""

    OUTER_M = 0.08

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
        """Arc lengths s along each row of the current field, 0 at th 0."""
        seg = np.linalg.norm(np.diff(self.points(), axis=1), axis=2)
        s = np.concatenate([np.zeros((len(self.zs), 1)), np.cumsum(seg, axis=1)], axis=1)
        self.s = s - s[:, [int(np.argmin(abs(self.ths)))]]

    def smooth_spot(self, c, r_in, r_out):
        """Replace the field within r_in of the world point c by a quadric fitted on the ring r_in..r_out
        (a nipple under fabric that bridges it). Returns the largest drop."""
        d = np.linalg.norm(self.points() - np.asarray(c), axis=2)
        i0, j0 = np.unravel_index(np.argmin(d), d.shape)
        u = self.s - self.s[i0, j0]
        w = np.repeat((self.zs - self.zs[i0])[:, None], len(self.ths), 1)
        ring, inner = (d >= r_in) & (d < r_out), d < r_in

        def basis(m):
            return np.c_[np.ones(m.sum()), u[m], w[m], u[m] ** 2, u[m] * w[m], w[m] ** 2]

        cf = np.linalg.lstsq(basis(ring), self.r[ring], rcond=None)[0]
        new = basis(inner) @ cf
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


def sheet(chart, outline, lines, fine, coarse, band, spots=()):
    """Mesh a panel sheet laid out in the chart.

    The sheet lies on the chart's field (chart.point); n is the outward chart ray.
    outline: the closed outline as pieces, lists of (th, z), each starting where the last one ended; lines: seams
    inside it, each as pieces the same way; spots: ((th, z), radius) for the fine spacing. Each piece is resampled
    every fine in (s, z) and keeps its ends, so a seam that ends on a piece end of the outline or of another seam
    meets it in one vertex. Returns a dict: v (n, 3) points, n (n, 3) outward ray directions, th_z (n, 2),
    f (m, 3) triangles (counter-clockwise seen from outside),
    h (n,) target spacing, seam {vertex: (prev, next)} along the lines, lines [[vertex, ...], ...] for each line,
    pieces [[vertex, ...], ...] for each outline piece (both ends included), region (m,) the panel of each face
    (faces joined across edges that are not on a seam).
    Vertices closer than 0.05 mm (the two sides of the cut at th = +-pi) are merged."""
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt

    def join(pieces, marks=None):
        out = []
        for pc in pieces:
            r = G.resample([(chart.s_of(t, z), z) for t, z in pc], fine)
            if marks is not None:
                marks.append(len(out) - (1 if out else 0))
            out += r[1:] if out else r
        return out

    marks = []
    out2 = join(outline, marks)[:-1]  # the last piece ends where the first starts
    lines2 = [join(ln) for ln in lines]
    spots2 = [((chart.s_of(t, z), z), r) for (t, z), r in spots]
    inner = G.fill_points(out2, lines2, fine, coarse, band, spots2)
    coords = out2 + [p for ln in lines2 for p in ln] + inner
    edges, k = [], len(out2)
    for ln in lines2:
        edges += [(k + i, k + i + 1) for i in range(len(ln) - 1)]
        k += len(ln)
    vs, _, fs, orig, _, _ = delaunay_2d_cdt([Vector(c) for c in coords], edges, [list(range(len(out2)))], 1,
                                            1e-7, True)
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
    v = np.array([chart.point(t, z) for t, (_, z) in zip(th, sz)])
    n = np.c_[np.cos(th), np.sin(th), np.zeros(len(th))]  # the chart ray, out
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
               lines=lines_out, pieces=pieces)
    # faces counter-clockwise from outside: the normal points away from the axis like the skin normal
    fn = np.cross(res["v"][tri[:, 1]] - res["v"][tri[:, 0]], res["v"][tri[:, 2]] - res["v"][tri[:, 0]])
    flip = (fn * res["n"][tri].mean(1)).sum(1) < 0
    tri[flip] = tri[flip][:, ::-1]
    res["f"] = tri
    # panels: faces joined across every edge that is not on a seam line
    cut = {tuple(sorted(e)) for ln in lines_out for e in zip(ln, ln[1:])}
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
    """Split the edges of a sheet (from sheet()) longer than factor times their target spacing h at their middle
    in (th, z), on the chart's field: the chart's z is no length on the body, so where the field is steep in z
    (under and over the breast) the (s, z) mesh comes out long. A triangle with one split edge becomes two, with
    two three, with three four. Changes res: v, n, th_z, h, f, region (pieces, lines and seam no longer hold and are
    dropped)."""
    v, f, h = res["v"].copy(), res["f"].copy(), res["h"].copy()
    th, region = res["th_z"][:, 0].copy(), res["region"].copy()
    for _ in range(rounds):
        e = np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], axis=1)
        e = np.unique(e, axis=0)
        long = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1) > factor * 0.5 * (h[e[:, 0]] + h[e[:, 1]])
        if not long.any():
            break
        mid = {}
        new_v, new_th, new_h = [], [], []
        for a, b in e[long]:
            ta, tb = th[a], th[b]
            if abs(ta - tb) > math.pi:  # across the back cut
                tb += math.copysign(2 * math.pi, ta - tb)
            t = math.remainder(0.5 * (ta + tb), 2 * math.pi)
            mid[(int(a), int(b))] = len(v) + len(new_v)
            new_v.append(chart.point(t, 0.5 * (v[a][2] + v[b][2])))
            new_th.append(t)
            new_h.append(0.5 * (h[a] + h[b]))
        v = np.r_[v, np.array(new_v)]
        th, h = np.r_[th, new_th], np.r_[h, new_h]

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
                q = (a, ab, bc, c)
                d1 = np.linalg.norm(v[a] - v[bc])
                d2 = np.linalg.norm(v[ab] - v[c])
                tris = [(ab, b, bc)] + ([(a, ab, bc), (a, bc, c)] if d1 < d2 else [(a, ab, c), (ab, bc, c)])
                del q
            else:
                tris = [(a, ab, ca), (ab, b, bc), (bc, c, ca), (ab, bc, ca)]
            nf += tris
            nr += [r] * len(tris)
        f, region = np.array(nf), np.array(nr)
    res.update(v=v, f=f, h=h, region=region, th_z=np.c_[th, v[:, 2]], n=np.c_[np.cos(th), np.sin(th), 0 * th])
    for k in ("pieces", "lines", "seam"):
        res.pop(k, None)
    return res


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


def edges_of(f):
    e = np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], axis=1)
    return np.unique(e, axis=0)


def push_out(v, idx, tree, clear):
    """Move the vertices idx of v that lie closer than clear to the body (BVH tree) out along the body normal.
    Returns how many moved."""
    from mathutils import Vector

    moved = 0
    for i in idx:
        loc, nrm, _, _ = tree.find_nearest(Vector(v[i]))
        if loc is None:
            continue
        d = (Vector(v[i]) - loc).dot(nrm)
        if d < clear:
            v[i] = np.array(loc + nrm * clear)
            moved += 1
    return moved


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
    """The finished sheet as a height field over the chart: at(th, z) is the sheet point on the ray from the axis
    (the chart's field where the ray misses the sheet), normal(th, z) the outward normal there."""

    def __init__(self, chart, v, f):
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree

        self.chart = chart
        self.tree = BVHTree.FromPolygons([Vector(p) for p in v], [list(map(int, t)) for t in f])

    def at(self, th, z):
        from mathutils import Vector

        ax = self.chart.axis
        hit = self.tree.ray_cast(Vector((ax[0], ax[1], z)), Vector((math.cos(th), math.sin(th), 0.0)), 0.5)
        return np.array(hit[0]) if hit[0] is not None else self.chart.point(th, z)

    def normal(self, th, z, e_th=0.004, e_z=0.002):
        n = np.cross(self.at(th + e_th, z) - self.at(th - e_th, z), self.at(th, z + e_z) - self.at(th, z - e_z))
        n /= np.linalg.norm(n)
        return n if n[0] * math.cos(th) + n[1] * math.sin(th) > 0 else -n


def even_path(surface, thz, step):
    """(th, z) points every step metres along the polyline thz on the surface (both ends kept)."""
    p = np.array([surface.chart.point(t, z) for t, z in thz])
    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    n = max(int(round(s[-1] / step)), 1)
    at = np.linspace(0.0, s[-1], n + 1)
    a = np.asarray(thz, float)
    return list(zip(np.interp(at, s, a[:, 0]), np.interp(at, s, a[:, 1])))


def strip(surface, path, profile, offset, lift, inward_z, closed=False, chunk=None):
    """Sweep the closed profile (across, height) along a chart path (th, z) on the surface. across runs in the
    surface across the path, offset added and positive toward the side where z grows if inward_z > 0 (else
    falls); height runs along the surface normal, lift added. Returns sweep()'s verts, faces, uvs (metres) and the
    chunk of each face (chunk_ids)."""
    a = np.asarray(path, float)
    m = len(a)
    frames = []
    for i in range(m):
        i0, i1 = (i - 1) % m if closed else max(i - 1, 0), (i + 1) % m if closed else min(i + 1, m - 1)
        dth = math.remainder(a[i1, 0] - a[i0, 0], 2 * math.pi)
        r = math.hypot(*(surface.chart.point(a[i, 0], a[i, 1])[:2] - np.asarray(surface.chart.axis)))
        e = np.array([dth * r, a[i1, 1] - a[i0, 1]])
        e /= np.linalg.norm(e)
        perp = np.array([-e[1] / r, e[0]])  # chart step per metre across the path
        if perp[1] * inward_z < 0:
            perp = -perp
        frames.append(perp)
    cache = {}

    def place(i, x, h):
        key = (i, round(x + offset, 6))
        if key not in cache:
            th, z = a[i] + frames[i] * (x + offset)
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


def cap_ends(verts, faces, m, rings):
    """Close an open sweep (rings of m profile points) with an n-gon at each end, facing out of the tube."""
    first = list(range(m))
    last = [(rings - 1) * m + k for k in range(m)]
    return faces + [tuple(first[::-1]), tuple(last)]


def lathe(profile, sides, centre, axis, ref):
    """Revolve an open profile (radius, height) that starts and ends on the axis (radius 0) round axis through
    centre. ref: a direction across the axis for angle 0. Returns verts, faces (triangles on the axis, quads
    between), uvs (planar, metres: radius * cos, radius * sin; mirrored in u on the faces turned away from the axis,
    so that no UV face is flipped)."""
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

    def uv(i):
        p = np.asarray(verts[i]) - c
        return (float(p @ u), float(p @ w))

    faces = []
    for k in range(sides):
        faces.append((top, vid(k, 0), vid(k + 1, 0)))
        for j in range(q - 1):
            faces.append((vid(k, j), vid(k, j + 1), vid(k + 1, j + 1), vid(k + 1, j)))
        faces.append((vid(k, q - 1), bottom, vid(k + 1, q - 1)))
    uvs = []
    for fc in faces:
        p = np.asarray([verts[i] for i in fc])
        back = np.dot(np.cross(p[1] - p[0], p[-1] - p[0]), n) < 0  # faces away from the axis: mirror u
        uvs.append(tuple((-x, y) if back else (x, y) for x, y in map(uv, fc)))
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
