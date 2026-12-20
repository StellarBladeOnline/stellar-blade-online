#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Bake a garment's maps (garment3d.Garment after garment3d.uv_layout): <prefix>_A.png (base colour, sRGB),
<prefix>_N.png (DirectX normal) and <prefix>_ORM.png (ambient occlusion, roughness, metallic), SIZE square.
Shared by the SBO bra (bra_tex.py) and brief.

Runs in Blender (bpy images read the scans and write the PNGs, numpy does the rest). The fabric scans and the
processed swatches are read from the build folder (OutfitGenerator/build/sbo01: fabrics/ and swatches/).
looks: part id -> (base sRGB 0..255 or None for the measured gold, fabric name or None, tile metres, roughness,
metallic, normal strength). Each part tiles its fabric in uv_local (metres), so a turned island keeps the weave's
direction and size. Strips carry a double topstitch at g.stitch, panels (the parts in panels) a twin coverstitch
from every panel edge and a dip into the seam. The logo letters of an SVG (Inkscape CLI) sit tone-on-tone at
g.logo. Metallic parts get a polished edge wear in roughness. Ambient occlusion: rays from every vertex over the
garment and the body, interpolated over the faces.
"""
import math
import os
import subprocess

import numpy as np

import garment as G

SIZE = 2048
INKSCAPE = "C:/Tools/inkscape-1.4.4/PFiles64/Inkscape/bin/inkscape.com"
GOLD_LINEAR = (1.059, 0.773, 0.307)  # physically-based gold, linear sRGB
STITCH = (0.0025, 0.0050)  # panel coverstitch rows from the panel edge
STITCH_W, STITCH_DASH, STITCH_GAP = 0.00045, 0.0030, 0.0010
AO_RAYS, AO_REACH = 24, 0.03
LOGO_TINT = 0.10  # the logo darkens the base colour this much (tone-on-tone: mainly normal and roughness)
WEAR_ROUGH = 0.20  # metallic edges are this much smoother (gold 0.3 to 0.1 on its sharp edges, spec 0.15-0.25)
WEAR_DEG = (62.0, 85.0)  # edge wear from none to full between these face angles (6-sided wires: none)
# supersampled bake (R67): SS x SS scan samples spread over each bake texel's footprint (footprint_sample), from the
# scan averaged to SS samples per texel (prefilter): each sample stands for its own share of the texel. Chosen by
# measure on the bra (task 3i, RMS against SS 8 in % of full scale, worst part): SS 2 3.05, SS 3 1.44, SS 4 0.95
SS = 4
_FABRICS, _FILTERED = {}, {}  # fabrics() per build folder; filtered() per (scan, texels per tile)


def srgb(linear):
    c = np.clip(np.asarray(linear, float), 0.0, 1.0)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)


GOLD = tuple(srgb(GOLD_LINEAR))  # about (255, 228, 150) / 255


def _image(path):
    """(h, w, 3) float pixels of an image file, rows bottom up, as stored (no colour conversion)."""
    import bpy

    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    px = np.array(img.pixels[:], np.float32).reshape(h, w, img.channels)[..., :3]
    bpy.data.images.remove(img)
    return px


def fabrics(build):
    """name: (base colour, DirectX normal, roughness) tiles of the scans and swatches under build (read once per
    build folder)."""
    key = os.path.abspath(build)
    if key in _FABRICS:
        return _FABRICS[key]
    sw = os.path.join(build, "swatches")
    fb = os.path.join(build, "fabrics")
    files = {
        "bi_stretch": [os.path.join(fb, "polyhaven", "bi_stretch", "bi_stretch_%s_2k.jpg" % k)
                       for k in ("diff", "nor_dx", "rough")],
        "fabric070": [os.path.join(fb, "ambientcg", "Fabric070", "Fabric070_2K-JPG_%s.jpg" % k)
                      for k in ("Color", "NormalDX", "Roughness")],
    }
    for name, stem in (("spandex", "Spandex"), ("rib_elastic", "RibElastic"), ("piping", "Piping"),
                       ("gold_brushed", "GoldBrushed")):
        files[name] = [os.path.join(sw, name, "1024", "T_SBO_%s_%s.png" % (stem, k)) for k in ("B", "N", "ORM")]
    out = {}
    for name, (b, n, r) in files.items():
        rough = _image(r)
        out[name] = (_image(b), _image(n), rough[..., 1] if name in ("spandex", "rib_elastic", "piping",
                                                                     "gold_brushed") else rough[..., 0])
    _FABRICS[key] = out
    return out


def filtered(name, maps, px):
    """The scan's maps (fab[name]) each averaged to px x px texels (prefilter), kept per (name, px) for as long as
    the same maps are passed: the bra and the brief share their scans."""
    hit = _FILTERED.get((name, px))
    if hit is None or hit[0] is not maps:
        hit = _FILTERED[(name, px)] = (maps, [prefilter(m, px) for m in maps])
    return hit[1]


def sample(tile, x, y):
    """Bilinear lookup of a tiling image at (x, y) in tiles (any real numbers), rows bottom up."""
    h, w = tile.shape[:2]
    fx, fy = (np.asarray(x) % 1.0) * w - 0.5, (np.asarray(y) % 1.0) * h - 0.5
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    ax, ay = fx - x0, fy - y0
    if tile.ndim == 3:
        ax, ay = ax[:, None], ay[:, None]
    p = [tile[(y0 + j) % h, (x0 + i) % w] for j in (0, 1) for i in (0, 1)]
    return (p[0] * (1 - ax) + p[1] * ax) * (1 - ay) + (p[2] * (1 - ax) + p[3] * ax) * ay


def prefilter(tile, size):
    """A tiling image (rows x cols [x channels]) averaged down to size x size texels: each output texel the mean of
    the input texels under its own span (a box filter; the spans tile the image exactly, so nothing wraps). A tile
    already at size or smaller comes back as it is."""
    def weights(n_in, n_out):
        edges = np.arange(n_out + 1) * n_in / n_out
        lo, hi = edges[:-1, None], edges[1:, None]
        k = np.arange(n_in)[None, :]
        return np.clip(np.minimum(hi, k + 1) - np.maximum(lo, k), 0.0, None) * n_out / n_in

    h, w = tile.shape[:2]
    if h <= size and w <= size:
        return tile
    out = np.tensordot(weights(h, size), tile, axes=(1, 0))
    return np.moveaxis(np.tensordot(weights(w, size), out, axes=(1, 1)), 0, 1)


def jacobians(tri_uv, tri_local):
    """Per triangle (corners in the packed uv, the same corners in uv_local) the 2 x 2 map from a step in the packed
    uv to the step in uv_local: (n, 2, 2), columns per uv axis. 0 for a triangle with no area in the packed uv."""
    a, b = np.asarray(tri_uv, float), np.asarray(tri_local, float)
    A = np.stack([a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]], axis=2)
    L = np.stack([b[:, 1] - b[:, 0], b[:, 2] - b[:, 0]], axis=2)
    det = A[:, 0, 0] * A[:, 1, 1] - A[:, 0, 1] * A[:, 1, 0]
    inv = np.zeros_like(A)
    ok = np.abs(det) > 1e-20
    inv[ok] = np.linalg.inv(A[ok])
    return L @ inv


def footprint_sample(tiles, x, y, jac, k):
    """The tiles (tiling images) each averaged over k x k samples (sample) on a regular grid over every texel's
    footprint: x, y its centre in tiles, jac (n, 2, 2) the step in tiles per texel along the bake's two axes."""
    o = (np.arange(k) + 0.5) / k - 0.5
    out = [0.0] * len(tiles)
    for oy in o:
        for ox in o:
            xs = x + jac[:, 0, 0] * ox + jac[:, 0, 1] * oy
            ys = y + jac[:, 1, 0] * ox + jac[:, 1, 1] * oy
            out = [acc + sample(t, xs, ys) for acc, t in zip(out, tiles)]
    return [acc / (k * k) for acc in out]


def logo_mask(svg, area, folder, px_h):
    """The letters of the SVG inside area (x0, y0, x1, y1 of its 100 x 100 viewBox, 512 px wide) as an alpha
    mask (rows bottom up), px_h texels high, from the Inkscape CLI."""
    import bpy

    x0, y0, x1, y1 = area
    scale = 512 / 100.0
    png = os.path.join(folder, "~logo_letters.png")
    subprocess.run([INKSCAPE, svg, "--export-type=png", "--export-filename=" + png,
                    "--export-area=%g:%g:%g:%g" % (x0 * scale, y0 * scale, x1 * scale, y1 * scale),
                    "--export-height=%d" % (px_h * 4), "--export-background-opacity=0"], check=True,
                   capture_output=True)
    img = bpy.data.images.load(png)
    w, h = img.size
    a = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[..., 3]
    bpy.data.images.remove(img)
    os.remove(png)
    return a


def vertex_ao(g, body):
    """Ambient occlusion per vertex of g: the share of AO_RAYS rays over its normal's hemisphere that stay free of
    the garment and the body for AO_REACH."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    mw = body.matrix_world
    bv = [mw @ v.co for v in body.data.vertices]
    n0 = len(bv)
    verts = bv + [Vector(p) for p in g.v]
    polys = [list(p.vertices) for p in body.data.polygons] + [[n0 + i for i in fc] for fc in g.f]
    tree = BVHTree.FromPolygons(verts, polys)
    V = np.asarray(g.v)
    N = np.zeros_like(V)
    for fc in g.f:
        p = V[list(fc)]
        N[list(fc)] += np.cross(p[1] - p[0], p[2] - p[0])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    rng = np.random.default_rng(7)
    d = rng.normal(size=(AO_RAYS, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    ao = np.ones(len(V))
    for i, (p, n) in enumerate(zip(V, N)):
        free = 0
        for r in d:
            r = r if r @ n > 0 else -r
            if tree.ray_cast(Vector(p + n * 2e-4), Vector(r), AO_REACH)[0] is None:
                free += 1
        ao[i] = free / AO_RAYS
    return 0.35 + 0.65 * ao


def panel_edge_distance(g, panels):
    """Per vertex of the faces of the parts panels: the distance (metres) to the nearest panel edge (a seam or
    the outline). Other vertices get 1."""
    from mathutils.kdtree import KDTree

    V = np.asarray(g.v)
    owner = {}
    for k, fc in enumerate(g.f):
        if g.part[k] in panels:
            for a, b in zip(fc, fc[1:] + fc[:1]):
                owner.setdefault((min(a, b), max(a, b)), []).append(g.island[k])
    edges = [e for e, isl in owner.items() if len(isl) == 1 or len(set(isl)) > 1]
    pts = []
    for a, b in edges:
        n = max(int(np.linalg.norm(V[a] - V[b]) / 0.0005), 1)
        pts += [V[a] + (V[b] - V[a]) * t for t in np.linspace(0, 1, n + 1)]
    kd = KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(p, i)
    kd.balance()
    d = np.full(len(V), 1.0)
    for i in {i for k, fc in enumerate(g.f) if g.part[k] in panels for i in fc}:
        d[i] = kd.find(V[i])[2]
    return d


def edge_wear(g):
    """Per vertex: 0 (smooth) to 1 (a sharp edge) from the largest angle between the normals of its faces."""
    V = np.asarray(g.v)
    fn = []
    for fc in g.f:
        p = V[list(fc)]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        fn.append(n / max(np.linalg.norm(n), 1e-20))
    near = {}
    for k, fc in enumerate(g.f):
        for i in fc:
            near.setdefault(i, []).append(k)
    out = np.zeros(len(V))
    for i, ks in near.items():
        N = np.asarray([fn[k] for k in ks])
        ang = math.degrees(math.acos(float(np.clip((N @ N.T).min(), -1.0, 1.0))))
        out[i] = min(max((ang - WEAR_DEG[0]) / (WEAR_DEG[1] - WEAR_DEG[0]), 0.0), 1.0)
    return out


def combine_normals(fabric, cos_t, sin_t, relief):
    """The normal map: the fabric normals (tangent, in uv_local) turned by the island's turn (cos_t, sin_t) into
    the packed uv, then the relief normals (stitches, logo, seam dips: computed in the packed uv already) laid on
    them (rnm)."""
    turned = np.dstack([fabric[..., 0] * cos_t - fabric[..., 1] * sin_t,
                        fabric[..., 0] * sin_t + fabric[..., 1] * cos_t, fabric[..., 2]])
    return G.rnm(turned / np.maximum(np.linalg.norm(turned, axis=-1, keepdims=True), 1e-9), relief)


def tip_rows_on(tipd, by_tip, rows, width=STITCH_W):
    """The texels on a varying-width strip's stitch rows: those whose face carries tip distances (by_tip) and lie
    within width of a row's distance (rows, metres) from the strip's nearer tip (tipd)."""
    on = np.zeros(len(tipd), bool)
    for rd in rows:
        on |= by_tip & (np.abs(tipd - rd) < width)
    return on


def write(g, texel, body, folder, looks, panels, prefix, build=None, fab=None, logo=None, ao=None):
    """Bake and write the three maps of the garment g (texel: uv per metre) into folder as <prefix>_A/_N/_ORM.png.
    panels: the part ids that get the coverstitch. build: the folder with fabrics/ and swatches/ (default: folder's
    parent). fab: the fabric tiles (default: fabrics(build)). logo: (svg, area in the viewBox) of the letters
    placed at g.logo. ao: per vertex occlusion (default: vertex_ao)."""
    import bpy

    build = build or os.path.dirname(os.path.abspath(folder))
    fab = fab if fab is not None else fabrics(build)
    tris, owner = [], []
    for k, (fc, uv) in enumerate(zip(g.f, g.uv)):
        for j in range(1, len(fc) - 1):
            tris.append([uv[0], uv[j], uv[j + 1]])
            owner.append((k, j))
    face, bary = G.raster(np.asarray(tris) * SIZE, SIZE)
    mask = face >= 0
    tri_id = face[mask]
    w = bary[mask]
    k_of = np.array([o[0] for o in owner])[tri_id]
    # uv_local metres per bake texel at each texel (its triangle's map): the supersampled bake spreads its samples
    jac = jacobians(tris, [[g.uv_local[k][0], g.uv_local[k][j], g.uv_local[k][j + 1]] for k, j in owner])[tri_id] / SIZE

    def corner_interp(per_corner):
        """Interpolate a per-face-corner array (list of (n_corners, c)) at the texels."""
        tri_vals = np.array([[per_corner[k][0], per_corner[k][j], per_corner[k][j + 1]] for k, j in owner])
        return (tri_vals[tri_id] * w[..., None]).sum(1)

    def per_vertex(vals):
        return corner_interp([vals[list(fc)][:, None] for fc in g.f])[:, 0]

    local = corner_interp([np.asarray(u, float) for u in g.uv_local])
    occl = per_vertex(ao if ao is not None else vertex_ao(g, body))
    is_panel = np.isin(np.asarray(g.part), list(panels))
    d_v = panel_edge_distance(g, panels)
    dist = per_vertex(d_v)
    wear = per_vertex(edge_wear(g))
    part = np.asarray(g.part)[k_of]
    # turn of each face from uv_local to the packed uv: the fabric normals turn with it
    ang = np.zeros(len(g.f))
    for k, (ul, uv) in enumerate(zip(g.uv_local, g.uv)):
        a, b = np.asarray(ul, float), np.asarray(uv, float)
        e0, e1 = a[1] - a[0], b[1] - b[0]
        ang[k] = math.atan2(e1[1], e1[0]) - math.atan2(e0[1], e0[0])
    turn = ang[k_of]
    # seam direction in uv_local per panel face (for the stitch dashes): across the gradient of the edge distance
    grad = np.zeros((len(g.f), 2))
    for k, fc in enumerate(g.f):
        if is_panel[k]:
            a = np.asarray(g.uv_local[k], float)
            dd = d_v[list(fc)][1:3] - d_v[fc[0]]
            try:
                grad[k] = np.linalg.solve(np.c_[a[1:3] - a[0]], dd)
            except np.linalg.LinAlgError:
                pass
    gdir = grad[k_of]
    gdir /= np.maximum(np.linalg.norm(gdir, axis=1, keepdims=True), 1e-9)

    n_tex = len(part)
    col = np.zeros((n_tex, 3))
    nrm = np.tile([0.0, 0.0, 1.0], (n_tex, 1))
    rough = np.zeros(n_tex)
    metal = np.zeros(n_tex)
    height = np.zeros(n_tex)
    for p, (base, name, tile, r, mtl, strength) in looks.items():
        sel = part == p
        if not sel.any():
            continue
        x, y = local[sel, 0] / tile, local[sel, 1] / tile
        if name:
            # the scan averaged to SS samples per bake texel over one tile, then SS x SS of them over each texel's
            # footprint: the texel is the mean of the scan under it (no weave finer than a texel aliases, none blurs)
            px = max(int(round(tile * texel * SIZE)), 8) * SS
            tb, tn, tr = footprint_sample(filtered(name, fab[name], px), x, y, jac[sel] / tile, SS)
            lum = tb.mean(1, keepdims=True)
            detail = lum / max(float(lum.mean()), 1e-6)
            n = tn * 2.0 - 1.0
            n = np.c_[n[:, 0] * strength, -n[:, 1] * strength, np.maximum(n[:, 2], 1e-3)]  # DirectX to y up
            n /= np.linalg.norm(n, axis=1, keepdims=True)
            rr = r + (tr - float(tr.mean())) * 0.5
        else:
            detail = np.ones((sel.sum(), 1))
            n = np.tile([0.0, 0.0, 1.0], (sel.sum(), 1))
            rr = np.full(sel.sum(), r)
        c = np.array(GOLD) if base is None else np.array(base) / 255.0
        col[sel] = np.clip(c * (0.85 + 0.15 * detail), 0, 1)
        nrm[sel] = n
        rough[sel] = np.clip(rr - (WEAR_ROUGH * wear[sel] if mtl > 0 else 0.0), 0.05, 1.0)
        metal[sel] = mtl
    # the logo span on its island: stitch rows that would cross the letters stay off it
    lg = None
    if g.logo is not None and logo is not None:
        isl, u0, v0, su, sv, lh = g.logo
        lsel = np.nonzero(np.asarray(g.island)[k_of] == isl)[0]
        mask_img = logo_mask(logo[0], logo[1], folder, int(lh * texel * SIZE) + 2)
        mh, mw = mask_img.shape
        width = lh * mw / mh
        lg = (lsel, u0, v0, su, sv, lh, width, mask_img)
    # double topstitch on the strips: light thread rows at the stitch v, dashed along u
    # a strip of varying width: its rows at their distances from the nearer tip (g.row, g.stitch_tip) in place of v
    rowd = getattr(g, "row", {})
    by_tip = np.isin(k_of, list(rowd))
    tipd = corner_interp([np.asarray(rowd.get(k, (-1.0,) * len(fc)), float)[:, None]
                          for k, fc in enumerate(g.f)])[:, 0] if rowd else None
    for p, rows in g.stitch.items():
        sel = np.nonzero(part == p)[0]
        u, v = local[sel, 0], local[sel, 1]
        on = np.zeros(len(sel), bool)
        if rowd:
            on |= tip_rows_on(tipd[sel], by_tip[sel], getattr(g, "stitch_tip", {}).get(p, ()))
        for rv in rows:
            row = (np.abs(v - rv) < STITCH_W) & ~by_tip[sel]
            if lg is not None and abs(rv - lg[2]) < lg[5] / 2 + 0.0005:
                row &= ~(np.isin(sel, lg[0]) & (np.abs(u - lg[1]) < lg[6] / 2 + 0.003))
            on |= row
        on &= (u % (STITCH_DASH + STITCH_GAP)) < STITCH_DASH
        idx = sel[on]
        col[idx] = col[idx] * 0.55 + 0.45 * np.array([0.86, 0.86, 0.88])
        height[idx] += 0.0003
        rough[idx] = 0.7
    # panel coverstitch: two rows from every panel edge, dashed along the edge
    sel = np.nonzero(np.isin(part, list(panels)))[0]
    along = local[sel, 0] * -gdir[sel, 1] + local[sel, 1] * gdir[sel, 0]
    on = np.zeros(len(sel), bool)
    for s in STITCH:
        on |= np.abs(dist[sel] - s) < STITCH_W
    on &= (along % (STITCH_DASH + STITCH_GAP)) < STITCH_DASH
    idx = sel[on]
    col[idx] = col[idx] * 0.4 + 0.6 * np.array([0.30, 0.31, 0.34])
    height[idx] += 0.00025
    near = sel[dist[sel] < 0.0012]  # the fabric dips into the seam
    height[near] -= 0.0003 * (1 - dist[near] / 0.0012)
    # the logo letters, tone on tone and raised
    if lg is not None:
        lsel, u0, v0, su, sv, lh, width, mask_img = lg
        xs = su * (local[lsel, 0] - u0) / width + 0.5
        ys = sv * (local[lsel, 1] - v0) / lh + 0.5
        inside = (xs >= 0) & (xs < 1) & (ys >= 0) & (ys < 1)
        a = np.zeros(len(lsel))
        a[inside] = sample(mask_img, xs[inside], ys[inside])
        col[lsel] = col[lsel] * (1 - LOGO_TINT * a[:, None])
        height[lsel] += 0.0004 * a
        rough[lsel] -= 0.12 * a
    # images (rows bottom up)
    img = {}
    for name, vals in (("A", col), ("O", occl), ("R", rough), ("M", metal), ("H", height), ("N", nrm),
                       ("C", np.cos(turn)), ("S", np.sin(turn))):
        full = np.zeros((SIZE, SIZE) + vals.shape[1:])
        full[mask] = vals
        img[name] = G.dilate(full, mask, 8)
    turn_len = np.maximum(np.hypot(img["C"], img["S"]), 1e-9)  # the turn is grown as a direction, never across +-pi
    nn = combine_normals(img["N"], img["C"] / turn_len, img["S"] / turn_len, G.height_normal(img["H"], texel * SIZE))
    nn[~G.dilate(mask.astype(float), mask, 8).astype(bool)] = (0.0, 0.0, 1.0)
    orm = np.dstack([img["O"], img["R"], img["M"]])
    for name, rgb, data in ((prefix + "_A", img["A"], False), (prefix + "_N", G.dx(nn), True),
                            (prefix + "_ORM", orm, True)):
        im = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
        im.colorspace_settings.name = "Non-Color" if data else "sRGB"
        im.pixels.foreach_set(np.dstack([rgb, np.ones((SIZE, SIZE))]).astype(np.float32).ravel())
        im.filepath_raw = os.path.join(folder, name + ".png")
        im.file_format = "PNG"
        im.save()
    return {prefix + "_texels": int(mask.sum())}
