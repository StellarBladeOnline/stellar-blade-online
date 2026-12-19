#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Shared garment helpers for the SBO underwear (bra in underwear.py, brief after it).

Curves: cut lines are splines through landmark points (catmull_rom), resampled by arc length (resample) and
smoothed with 1-2-1 passes (smooth121). Panels: points spread inside a 2D outline with a fine spacing near its
edges and seams and a coarse one inside (fill_points). Edge treatments and hardware are sweeps of a closed profile
along a path (sweep): rounded_profile gives a band or binding with rolled edges, circle a piping tube or a ring
wire, rounded_rect a ring or slider path. Textures: raster() finds the face and barycentric weights under each
texel, height_normal() turns a height map into a tangent normal, rnm() blends two normals, dx() packs a normal
as DirectX (UE). Pure Python except the texture helpers (numpy).
"""
import math


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _len(a):
    return math.sqrt(sum(x * x for x in a))


def _lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def length(points, closed=False):
    """Arc length of a polyline."""
    pts = list(points) + ([points[0]] if closed else [])
    return sum(_len(_sub(b, a)) for a, b in zip(pts, pts[1:]))


def resample(points, step, closed=False):
    """Points every arc length close to step (the count rounds so the spacing is even). Open: keeps both ends.
    Closed: returns the loop without repeating the first point."""
    pts = list(points) + ([points[0]] if closed else [])
    seg = [_len(_sub(b, a)) for a, b in zip(pts, pts[1:])]
    total = sum(seg)
    n = max(1, int(round(total / step)))
    out, i, acc = [], 0, 0.0
    for k in range(n + (0 if closed else 1)):
        s = total * k / n
        while i < len(seg) - 1 and acc + seg[i] < s:
            acc += seg[i]
            i += 1
        t = 0.0 if seg[i] == 0 else min(max((s - acc) / seg[i], 0.0), 1.0)
        out.append(_lerp(pts[i], pts[i + 1], t))
    return out


def catmull_rom(points, step, closed=False, sub=24):
    """Centripetal Catmull-Rom spline through points, resampled every step. Open ends repeat the end point."""
    p = list(points)
    if closed:
        ext = [p[-1]] + p + [p[0], p[1]]
    else:
        ext = [p[0]] + p + [p[-1]]
    dense = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        t0 = 0.0
        t1 = t0 + max(_len(_sub(p1, p0)), 1e-12) ** 0.5
        t2 = t1 + max(_len(_sub(p2, p1)), 1e-12) ** 0.5
        t3 = t2 + max(_len(_sub(p3, p2)), 1e-12) ** 0.5
        for k in range(sub):
            t = t1 + (t2 - t1) * k / sub
            a1 = _lerp(p0, p1, (t - t0) / (t1 - t0))
            a2 = _lerp(p1, p2, (t - t1) / (t2 - t1))
            a3 = _lerp(p2, p3, (t - t2) / (t3 - t2))
            b1 = _lerp(a1, a2, (t - t0) / (t2 - t0))
            b2 = _lerp(a2, a3, (t - t1) / (t3 - t1))
            dense.append(_lerp(b1, b2, (t - t1) / (t2 - t1)))
    if not closed:
        dense.append(tuple(p[-1]))
    return resample(dense, step, closed)


def smooth121(points, passes, closed=False):
    """1-2-1 smoothing along a polyline. Open: the end points stay."""
    p = [tuple(q) for q in points]
    n = len(p)
    for _ in range(passes):
        q = list(p)
        for i in range(n):
            if not closed and i in (0, n - 1):
                continue
            a, b, c = p[(i - 1) % n], p[i], p[(i + 1) % n]
            q[i] = tuple((x + 2 * y + z) / 4 for x, y, z in zip(a, b, c))
        p = q
    return p


def rounded_profile(width, thick, flat_steps, roll_steps):
    """Closed cross-section of a band with rolled edges: (across, height) points, counter-clockwise seen along the
    path. across runs -width/2..width/2, height 0 (the side on the skin) to thick. The long sides are flat with
    flat_steps segments each, the two ends half circles of diameter thick with roll_steps segments each."""
    r = thick / 2
    half = width / 2 - r
    out = []
    for k in range(flat_steps):  # bottom, left to right
        out.append((-half + 2 * half * k / flat_steps, 0.0))
    for k in range(roll_steps):  # right roll, bottom to top
        a = -math.pi / 2 + math.pi * k / roll_steps
        out.append((half + r * math.cos(a), r + r * math.sin(a)))
    for k in range(flat_steps):  # top, right to left
        out.append((half - 2 * half * k / flat_steps, thick))
    for k in range(roll_steps):  # left roll, top to bottom
        a = math.pi / 2 + math.pi * k / roll_steps
        out.append((-half + r * math.cos(a), r + r * math.sin(a)))
    return out


def circle(radius, sides, centre=(0.0, 0.0)):
    """Closed circle of sides points, counter-clockwise."""
    return [(centre[0] + radius * math.cos(2 * math.pi * k / sides),
             centre[1] + radius * math.sin(2 * math.pi * k / sides)) for k in range(sides)]


def rounded_rect(w, h, r, steps):
    """Closed rounded rectangle w x h (centre line), corner radius r, steps segments per corner, counter-clockwise."""
    out = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0.0), (-w / 2 + r, h / 2 - r, 90.0),
                       (-w / 2 + r, -h / 2 + r, 180.0), (w / 2 - r, -h / 2 + r, 270.0)):
        for k in range(steps + 1):
            a = math.radians(a0 + 90.0 * k / steps)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def sweep(rings, profile, place, closed_path=False, along=None, chunk=None):
    """Sweep a closed profile along a path of rings positions.

    place(i, a, h): the 3D point of profile point (a, h) at ring i. along: arc length of each ring (default the ring
    index). chunk: the UV strip restarts every chunk of arc length (long strips split into islands).
    Returns (verts, faces, uvs): faces are quads of vertex indices, uvs one (u, v) per face corner, u along the
    path from the start of its chunk, v round the profile (both in the units of along and the profile).
    """
    m = len(profile)
    along = list(along) if along is not None else list(range(rings))
    if closed_path:  # the closing segment's length, so its u runs past the last ring
        along = along + [along[-1] + _len(_sub(place(0, *profile[0]), place(rings - 1, *profile[0])))]
    vround = [0.0]
    for k in range(m):
        vround.append(vround[-1] + _len(_sub(profile[(k + 1) % m], profile[k])))
    verts = [place(i, a, h) for i in range(rings) for a, h in profile]
    faces, uvs = [], []
    for i in range(rings if closed_path else rings - 1):
        j = (i + 1) % rings
        start = 0.0 if not chunk else math.floor(along[i] / chunk + 1e-9) * chunk
        u0, u1 = along[i] - start, along[i + 1] - start
        for k in range(m):
            k1 = (k + 1) % m
            faces.append((i * m + k, j * m + k, j * m + k1, i * m + k1))
            uvs.append(((u0, vround[k]), (u1, vround[k]), (u1, vround[k + 1]), (u0, vround[k + 1])))
    return verts, faces, uvs


def point_in_poly(p, poly):
    """Even-odd test of a 2D point against a closed polygon."""
    x, y = p
    inside = False
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            inside = not inside
    return inside


def seg_dist(p, a, b):
    """Distance from 2D point p to segment ab."""
    ab, ap = _sub(b, a), _sub(p, a)
    den = ab[0] * ab[0] + ab[1] * ab[1]
    t = 0.0 if den == 0 else min(max((ap[0] * ab[0] + ap[1] * ab[1]) / den, 0.0), 1.0)
    return _len(_sub(p, _lerp(a, b, t)))


def spacing(outline, lines, fine, coarse, band, spots=()):
    """The mesh spacing fill_points uses at a 2D point: a function p -> (spacing, distance to the nearest edge)."""
    segs = [(a, b) for a, b in zip(outline, outline[1:] + outline[:1])]
    for ln in lines:
        segs += list(zip(ln, ln[1:]))
    cell = 2 * band
    grid = {}
    for a, b in segs:
        for i in range(int(math.floor(min(a[0], b[0]) / cell)) - 1, int(math.floor(max(a[0], b[0]) / cell)) + 2):
            for j in range(int(math.floor(min(a[1], b[1]) / cell)) - 1, int(math.floor(max(a[1], b[1]) / cell)) + 2):
                grid.setdefault((i, j), []).append((a, b))

    def at(p):
        near = grid.get((int(math.floor(p[0] / cell)), int(math.floor(p[1] / cell))), ())
        d = min([seg_dist(p, a, b) for a, b in near] + [cell])
        lvl = min([d] + [max(_len(_sub(p, c)) - r, 0.0) for c, r in spots])
        return (fine if lvl < band else fine * 1.5 if lvl < 2 * band else coarse), d
    return at


def fill_points(outline, lines, fine, coarse, band, spots=()):
    """Points inside a 2D outline for a mesh: a hexagonal lattice of spacing fine within band of the outline and of
    the lines (seams inside it, lists of points), coarse further in, fine * 1.5 between band and 2 band.
    spots: (point, radius) discs that take the fine spacing too (detail that must read, a nipple point).
    No point lies within 0.6 of its own spacing of the outline or a line, or of a coarser point."""
    segs = [(a, b) for a, b in zip(outline, outline[1:] + outline[:1])]
    for ln in lines:
        segs += list(zip(ln, ln[1:]))
    xs, ys = [p[0] for p in outline], [p[1] for p in outline]
    cell = 2 * band
    grid = {}  # segments by grid cell, for distances up to cell
    for a, b in segs:
        for i in range(int(math.floor(min(a[0], b[0]) / cell)) - 1, int(math.floor(max(a[0], b[0]) / cell)) + 2):
            for j in range(int(math.floor(min(a[1], b[1]) / cell)) - 1, int(math.floor(max(a[1], b[1]) / cell)) + 2):
                grid.setdefault((i, j), []).append((a, b))

    def dist(p):  # distance to the nearest segment, or cell if none is that close
        near = grid.get((int(math.floor(p[0] / cell)), int(math.floor(p[1] / cell))), ())
        return min([seg_dist(p, a, b) for a, b in near] + [cell])

    def spot(p):
        return min([max(_len(_sub(p, c)) - r, 0.0) for c, r in spots] + [float("inf")])

    out, taken = [], {}
    for h, lo, hi in ((coarse, 2 * band, float("inf")), (fine * 1.5, band, 2 * band), (fine, 0.0, band)):
        dy = h * math.sqrt(3) / 2
        j = 0
        y = min(ys) + dy / 2
        while y < max(ys):
            x = min(xs) + (h / 2 if j % 2 else 0.0) + h / 4
            while x < max(xs):
                p = (x, y)
                if point_in_poly(p, outline):
                    d = dist(p)
                    lvl = min(d, spot(p))
                    key = (int(math.floor(x / coarse)), int(math.floor(y / coarse)))
                    near = [q for di in (-1, 0, 1) for dj in (-1, 0, 1)
                            for q in taken.get((key[0] + di, key[1] + dj), ())]
                    if lo <= lvl < hi and d > 0.6 * h and all(_len(_sub(p, q)) > 0.6 * h for q in near):
                        out.append(p)
                        taken.setdefault(key, []).append(p)
                x += h
            y += dy
            j += 1
    return out


# texture helpers (numpy)

def raster(tris_px, size):
    """Face index (-1 empty) and barycentric weights (size, size, 3) of the triangle under each texel centre.

    tris_px: (n, 3, 2) corner positions in pixels, x right, y up from the bottom row (row 0 is v 0)."""
    import numpy as np

    face = -np.ones((size, size), np.int32)
    bary = np.zeros((size, size, 3), np.float32)
    t = np.asarray(tris_px, float)
    lo = np.clip(np.floor(t.min(axis=1) - 0.5).astype(int), 0, size - 1)
    hi = np.clip(np.ceil(t.max(axis=1) + 0.5).astype(int), 0, size - 1)
    for f in range(len(t)):
        (x0, y0), (x1, y1), (x2, y2) = t[f]
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-12:
            continue
        xs = np.arange(lo[f, 0], hi[f, 0] + 1) + 0.5
        ys = np.arange(lo[f, 1], hi[f, 1] + 1) + 0.5
        gx, gy = np.meshgrid(xs, ys)
        a = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / den
        b = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / den
        c = 1 - a - b
        ins = (a >= -1e-6) & (b >= -1e-6) & (c >= -1e-6)
        r, k = np.nonzero(ins)
        rr, kk = r + lo[f, 1], k + lo[f, 0]
        face[rr, kk] = f
        bary[rr, kk] = np.stack([a[ins], b[ins], c[ins]], -1)
    return face, bary


def dilate(img, mask, steps):
    """Grow the values under mask into the empty texels around it, steps texels (gutter against seams)."""
    import numpy as np

    img, mask = img.copy(), mask.copy()
    for _ in range(steps):
        acc = np.zeros_like(img)
        cnt = np.zeros(mask.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            m = np.roll(mask, (dy, dx), (0, 1))
            acc += np.roll(img, (dy, dx), (0, 1)) * (m[..., None] if img.ndim == 3 else m)
            cnt += m
        grow = (~mask) & (cnt > 0)
        div = np.maximum(cnt, 1)[..., None] if img.ndim == 3 else np.maximum(cnt, 1)
        img[grow] = (acc / div)[grow]
        mask = mask | grow
    return img


def height_normal(height, px_per_unit):
    """Tangent normals (x along +u, y along +v, z out) of a height map, rows bottom up. height in the units of
    px_per_unit (texels per unit)."""
    import numpy as np

    dv, du = np.gradient(height * px_per_unit)
    n = np.dstack([-du, -dv, np.ones_like(height)])
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def rnm(base, detail):
    """Reoriented normal mapping: detail laid onto base. Both (.., 3) unit tangent normals."""
    import numpy as np

    t = base + np.array([0.0, 0.0, 1.0])
    u = detail * np.array([-1.0, -1.0, 1.0])
    r = t * (t * u).sum(-1, keepdims=True) / t[..., 2:3] - u
    return r / np.linalg.norm(r, axis=-1, keepdims=True)


def dx(n):
    """Tangent normals (y along +v) as DirectX colours (green = -y), 0..1."""
    import numpy as np

    return np.clip(np.dstack([n[..., 0], -n[..., 1], n[..., 2]]) * 0.5 + 0.5, 0.0, 1.0)


def from_dx(rgb, strength=1.0):
    """DirectX normal colours (0..1) to tangent normals with y along +v, tilt scaled by strength."""
    import numpy as np

    n = rgb[..., :3] * 2.0 - 1.0
    n = np.dstack([n[..., 0] * strength, -n[..., 1] * strength, np.maximum(n[..., 2], 1e-3)])
    return n / np.linalg.norm(n, axis=-1, keepdims=True)
