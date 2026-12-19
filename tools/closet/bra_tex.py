#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Bake the SBO bra's maps: T_SBO_Bra_A.png (base colour, sRGB), T_SBO_Bra_N.png (DirectX normal) and
T_SBO_Bra_ORM.png (ambient occlusion, roughness, metallic), SIZE square, into the bra's packed UVs (bra.uv_layout).

Runs in Blender (bpy images read the scans and write the PNGs, numpy does the rest). The fabric scans and the
processed swatches are read from the build folder next to the output folder: <out>/../fabrics and
<out>/../swatches (OutfitGenerator/build/sbo01). Each part tiles its fabric in uv_local (metres), so a turned island
keeps the weave's direction and size:
- upper cups: ambientCG Fabric070 (sport mesh knit) over a darker base, the mesh insert look;
- lower cups and gore: Poly Haven bi_stretch (stretch fabric scan);
- side wings: the spandex swatch in a charcoal contrast;
- underband and straps: the rib_elastic swatch, light grey, with a double topstitch 3 mm in;
- binding: the spandex swatch, light grey, with the double topstitch;
- gold piping and hardware: the measured gold of physically-based/materials.json (linear, clamped to 1) with the
  piping and gold_brushed swatch normals;
- seam cords: the piping swatch, light grey;
- enamel: a dark glossy blue.
The panels carry a twin coverstitch 2.5 and 5 mm from every panel edge. The SBO letters of logo/sbo_logo.svg
(exported by the Inkscape CLI, without the brackets and the diamond) sit tone-on-tone on the band, LOGO_H_M high.
Ambient occlusion: rays from every vertex over the bra and the body, interpolated over the faces.
"""
import math
import os
import subprocess

import numpy as np

import bra
import garment as G

SIZE = 2048
INKSCAPE = "C:/Tools/inkscape-1.4.4/PFiles64/Inkscape/bin/inkscape.com"
LOGO_AREA = (33.0, 80.5, 67.0, 92.5)  # the SBO letters in the logo's viewBox (100 x 100)
GOLD_LINEAR = (1.059, 0.773, 0.307)  # physically-based gold, linear sRGB
WEAVE_M = 0.05  # tile period of the fabric scans
STITCH = (0.0025, 0.0050)  # panel coverstitch rows from the panel edge
STITCH_W, STITCH_DASH, STITCH_GAP = 0.00045, 0.0030, 0.0010
AO_RAYS, AO_REACH = 24, 0.03


def srgb(linear):
    c = np.clip(np.asarray(linear, float), 0.0, 1.0)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)


GOLD = tuple(srgb(GOLD_LINEAR))  # about (255, 228, 150) / 255
# part: (base sRGB 0..255 or None for gold, fabric, tile metres, roughness, metallic, normal strength)
LOOK = {
    bra.GORE: ((38, 40, 46), "bi_stretch", WEAVE_M, 0.60, 0.0, 1.0),
    bra.LOWER_L: ((38, 40, 46), "bi_stretch", WEAVE_M, 0.60, 0.0, 1.0),
    bra.LOWER_R: ((38, 40, 46), "bi_stretch", WEAVE_M, 0.60, 0.0, 1.0),
    bra.UPPER_L: ((30, 32, 37), "fabric070", WEAVE_M, 0.62, 0.0, 1.0),
    bra.UPPER_R: ((30, 32, 37), "fabric070", WEAVE_M, 0.62, 0.0, 1.0),
    bra.WING_L: ((54, 56, 62), "spandex", 0.10, 0.60, 0.0, 1.0),
    bra.WING_R: ((54, 56, 62), "spandex", 0.10, 0.60, 0.0, 1.0),
    bra.BAND: ((172, 174, 178), "rib_elastic", 0.06, 0.45, 0.0, 1.0),
    bra.BIND: ((178, 180, 184), "spandex", 0.10, 0.45, 0.0, 1.0),
    bra.STRAP: ((172, 174, 178), "rib_elastic", 0.06, 0.45, 0.0, 1.0),
    bra.PIPE: (None, "piping", 0.04, 0.30, 1.0, 1.0),
    bra.SEAM_PIPE: ((178, 180, 184), "piping", 0.04, 0.30, 0.0, 1.0),
    bra.HARDWARE: (None, "gold_brushed", 0.03, 0.30, 1.0, 0.6),
    bra.ENAMEL: ((14, 30, 58), None, 0.03, 0.15, 0.0, 0.0),
}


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
    """name: (base colour, DirectX normal, roughness) tiles of the scans and swatches under build."""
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
    return out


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


def logo_mask(folder, px_h):
    """The SBO letters as an alpha mask (rows bottom up), px_h texels high, from the Inkscape CLI."""
    import bpy

    x0, y0, x1, y1 = LOGO_AREA
    scale = 512 / 100.0  # the SVG is 512 px wide over its viewBox of 100
    png = os.path.join(folder, "~sbo_logo_letters.png")
    subprocess.run([INKSCAPE, bra_logo_svg(), "--export-type=png", "--export-filename=" + png,
                    "--export-area=%g:%g:%g:%g" % (x0 * scale, y0 * scale, x1 * scale, y1 * scale),
                    "--export-height=%d" % (px_h * 4), "--export-background-opacity=0"], check=True,
                   capture_output=True)
    img = bpy.data.images.load(png)
    w, h = img.size
    a = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[..., 3]
    bpy.data.images.remove(img)
    os.remove(png)
    return a


def bra_logo_svg():
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo", "sbo_logo.svg")


def vertex_ao(g, body):
    """Ambient occlusion per vertex of g: the share of AO_RAYS rays over its normal's hemisphere that stay free of
    the bra and the body for AO_REACH."""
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


def panel_edge_distance(g):
    """Per vertex of the panels: the distance (metres) to the nearest panel edge (a seam or the outline)."""
    from mathutils.kdtree import KDTree

    V = np.asarray(g.v)
    owner = {}
    for k, fc in enumerate(g.f):
        if g.part[k] < bra.BAND:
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
    for i in {i for k, fc in enumerate(g.f) if g.part[k] < bra.BAND for i in fc}:
        d[i] = kd.find(V[i])[2]
    return d


def write(g, texel, body, folder, build=None):
    """Bake and write the three maps for the garment g (after bra.uv_layout, texel uv per metre) into folder.
    build: the folder with fabrics/ and swatches/ (default: folder's parent)."""
    import bpy

    build = build or os.path.dirname(os.path.abspath(folder))
    fab = fabrics(build)
    # triangles of every face in pixels, with their face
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
    j_of = np.array([o[1] for o in owner])[tri_id]

    def corner_interp(per_corner):
        """Interpolate a per-face-corner array (list of (n_corners, c)) at the texels."""
        tri_vals = np.array([[per_corner[k][0], per_corner[k][j], per_corner[k][j + 1]] for k, j in owner])
        return (tri_vals[tri_id] * w[..., None]).sum(1)

    local = corner_interp([np.asarray(u, float) for u in g.uv_local])
    ao_v = vertex_ao(g, body)
    ao = corner_interp([ao_v[list(fc)][:, None] for fc in g.f])[:, 0]
    d_v = panel_edge_distance(g)
    dist = corner_interp([d_v[list(fc)][:, None] for fc in g.f])[:, 0]
    part = np.asarray(g.part)[k_of]
    # turn of each face from uv_local to the packed uv: the fabric normals turn with it
    ang = np.zeros(len(g.f))
    for k, (ul, uv) in enumerate(zip(g.uv_local, g.uv)):
        a = np.asarray(ul, float)
        b = np.asarray(uv, float)
        e0, e1 = a[1] - a[0], b[1] - b[0]
        ang[k] = math.atan2(e1[1], e1[0]) - math.atan2(e0[1], e0[0])
    turn = ang[k_of]
    # seam direction in uv_local per panel face (for the stitch dashes): across the gradient of the edge distance
    grad = np.zeros((len(g.f), 2))
    for k, fc in enumerate(g.f):
        if g.part[k] < bra.BAND:
            a = np.asarray(g.uv_local[k], float)
            m = np.c_[a[1:3] - a[0]]
            dd = d_v[list(fc)][1:3] - d_v[fc[0]]
            try:
                grad[k] = np.linalg.solve(m, dd)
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
    for p, (base, name, tile, r, mtl, strength) in LOOK.items():
        sel = part == p
        if not sel.any():
            continue
        x, y = local[sel, 0] / tile, local[sel, 1] / tile
        if name:
            b, nmap, rmap = fab[name]
            tb, tn, tr = sample(b, x, y), sample(nmap, x, y), sample(rmap, x, y)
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
        rough[sel] = np.clip(rr, 0.05, 1.0)
        metal[sel] = mtl
    # double topstitch on the strips: light thread rows at the stitch v, dashed along u
    for p, rows in g.stitch.items():
        sel = np.nonzero(part == p)[0]
        u, v = local[sel, 0], local[sel, 1]
        on = np.zeros(len(sel), bool)
        for rv in rows:
            on |= np.abs(v - rv) < STITCH_W
        on &= (u % (STITCH_DASH + STITCH_GAP)) < STITCH_DASH
        idx = sel[on]
        col[idx] = col[idx] * 0.55 + 0.45 * np.array([0.86, 0.86, 0.88])
        height[idx] += 0.0003
        rough[idx] = 0.7
    # panel coverstitch: two rows from every panel edge, dashed along the edge
    sel = np.nonzero(part < bra.BAND)[0]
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
    # the SBO letters on the band, tone on tone and raised
    isl, u0, v0 = g.logo
    sel = np.nonzero(np.asarray(g.island)[k_of] == isl)[0]
    h_px = int(bra.LOGO_H_M * texel * SIZE) + 2
    mask_img = logo_mask(folder, h_px)
    mh, mw = mask_img.shape
    width = bra.LOGO_H_M * mw / mh
    xs = (local[sel, 0] - u0) / width + 0.5
    ys = -(local[sel, 1] - v0) / bra.LOGO_H_M + 0.5  # up on the band is -v (see bra.build)
    inside = (xs >= 0) & (xs < 1) & (ys >= 0) & (ys < 1)
    a = np.zeros(len(sel))
    a[inside] = sample(mask_img, xs[inside], ys[inside])
    col[sel] = col[sel] * (1 - 0.22 * a[:, None])
    height[sel] += 0.0004 * a
    rough[sel] -= 0.12 * a
    # images (rows bottom up)
    img = {}
    for name, vals in (("A", col), ("O", ao), ("R", rough), ("M", metal), ("H", height), ("N", nrm)):
        full = np.zeros((SIZE, SIZE) + vals.shape[1:])
        full[mask] = vals
        img[name] = G.dilate(full, mask, 8)
    hn = G.height_normal(img["H"], texel * SIZE)
    nn = G.rnm(img["N"] / np.maximum(np.linalg.norm(img["N"], axis=2, keepdims=True), 1e-9), hn)
    # turn the fabric normals from uv_local into the packed uv
    full = np.zeros((SIZE, SIZE))
    full[mask] = turn
    t = G.dilate(full, mask, 8)
    c, s = np.cos(t), np.sin(t)
    nn = np.dstack([nn[..., 0] * c - nn[..., 1] * s, nn[..., 0] * s + nn[..., 1] * c, nn[..., 2]])
    nn[~G.dilate(mask.astype(float), mask, 8).astype(bool)] = (0.0, 0.0, 1.0)
    orm = np.dstack([img["O"], img["R"], img["M"]])
    for name, rgb, data in (("T_SBO_Bra_A", img["A"], False), ("T_SBO_Bra_N", G.dx(nn), True),
                            ("T_SBO_Bra_ORM", orm, True)):
        im = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
        im.colorspace_settings.name = "Non-Color" if data else "sRGB"
        im.pixels.foreach_set(np.dstack([rgb, np.ones((SIZE, SIZE))]).astype(np.float32).ravel())
        im.filepath_raw = os.path.join(folder, name + ".png")
        im.file_format = "PNG"
        im.save()
    return {"bra_tex_texels": int(mask.sum())}
