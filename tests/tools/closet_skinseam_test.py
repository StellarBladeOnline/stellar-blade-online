#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/skinseam.py on made-up meshes. A back with a V spine groove (one midline vertex, 4 mm columns):
soften_groove halves the normal turn next to the midline, moves nothing outside its region and fades the move out.
A flat strip cut by a UV seam into two islands: seam_edges finds the seam edges only. seam_blend takes a colour step
of 0.1 across the seam (its median) to under a tenth of it, keeps the texels far from the seam and keeps the skin's own texel
noise (the fitted line does not copy it over). A normal map on a strip whose second island is mirrored in u (its
tangent points the other way): the texels write the same tangent x on both sides, which is a 20 degree world step.
The blend in world vectors takes it under 2 degrees. Without the frames (tangent values blended as they are) the step
stays. A third island of another body place packed 1 texel past island A's seam edge in UV keeps its texels.
Run: python -I tests/tools/closet_skinseam_test.py (needs numpy)"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import neck  # noqa: E402
import skinseam  # noqa: E402


def grid(nx, ny, f):
    """Quad grid of nx x ny vertices, positions f(i, j), as triangles."""
    P = np.array([f(i, j) for j in range(ny) for i in range(nx)], float)
    T = []
    for j in range(ny - 1):
        for i in range(nx - 1):
            a = j * nx + i
            T += [[a, a + 1, a + nx + 1], [a, a + nx + 1, a + nx]]
    return P, np.array(T)


# soften_groove: a back (normal -x) at z 1.0 to 1.45, y -60 to 60 mm in 4 mm columns, with a V groove 5 mm deep and
# 40 mm wide (x forward at the midline). The groove's V turns the normal 14 degrees within 4 mm of the midline
ys = np.arange(-60, 61, 4) / 1000
zs = np.arange(1000, 1451, 5) / 1000
Pb, Tb = grid(len(ys), len(zs), lambda i, j: (-0.06 + 0.005 * max(0.0, 1 - abs(ys[i]) / 0.02), ys[i], zs[j]))
Tb = Tb[:, ::-1]  # outward normals point to -x


def yaw_next_to_midline(P):
    n = neck.weld_normals(P, Tb)
    m = (np.abs(Pb[:, 1] - 0.004) < 1e-6) & (Pb[:, 2] > 1.15) & (Pb[:, 2] < 1.30)
    return float(np.degrees(np.arctan2(np.abs(n[m, 1]), -n[m, 0])).mean())


Pg, hg = skinseam.soften_groove(Pb, Tb)
before, after = yaw_next_to_midline(Pb), yaw_next_to_midline(Pg)
assert before > 10 and after < 0.5 * before, (before, after)
lo, hi = skinseam.GROOVE_Z_M
assert np.array_equal(Pg[(Pb[:, 2] <= lo) | (Pb[:, 2] >= hi)], Pb[(Pb[:, 2] <= lo) | (Pb[:, 2] >= hi)])
assert np.array_equal(Pg[np.abs(Pb[:, 1]) >= skinseam.GROOVE_HALF_M], Pb[np.abs(Pb[:, 1]) >= skinseam.GROOVE_HALF_M])
mid = np.abs(Pb[:, 1]) < 1e-6
end = mid & (np.abs(Pb[:, 2] - (lo + 0.005)) < 1e-6)
assert np.abs(hg[end]).max() < 0.1 * np.abs(hg[mid]).max() and 0 < np.abs(hg).max() < skinseam.GROOVE_MAX_M

# a flat strip 40 x 20 mm (2 mm quads) cut by a UV seam at x = 20 mm. Map 512 texels, 3 texels a mm. Island A at
# texels (20 + 3x, 20 + 3y), island B at (300 + 3 (x - 20), 20 + 3y), or mirrored in u: (300 + 3 (40 - x), ...)
W = 512
xs_, ys_ = np.arange(0, 41, 2), np.arange(0, 21, 2)
P, T = grid(len(xs_), len(ys_), lambda i, j: (xs_[i] / 1000, ys_[j] / 1000, 0.0))


def strip_uv(mirror):
    UV = np.zeros(T.shape + (2,))
    X = P[T]
    right = X[:, :, 0].mean(1) > 0.02 - 1e-9
    for k in range(len(T)):
        for c in range(3):
            x, y = X[k, c, :2] * 1000
            if right[k]:
                UV[k, c] = ((300 + 3 * ((40 - x) if mirror else (x - 20))) / W, (20 + 3 * y) / W)
            else:
                UV[k, c] = ((20 + 3 * x) / W, (20 + 3 * y) / W)
    return UV, right


UV, right = strip_uv(False)
wid = neck.weld(P)
seams = skinseam.seam_edges(wid[T], UV)
assert len(seams[0]) == len(ys_) - 1  # the 10 edges on x = 20 mm, nothing else
assert np.allclose(P[T[seams[0], seams[1]], 0], 0.02) and np.allclose(P[T[seams[3], seams[4]], 0], 0.02)
cy, cx, _ = neck.raster(UV, np.zeros((len(T), 3, 1)), W, W)
used = np.zeros((W, W), bool)
used[cy, cx] = True
rs = np.random.default_rng(3)
img = np.zeros((W, W, 3))
img[:, :256] = 0.5
img[:, 256:] = 0.6
img += 0.01 * rs.standard_normal(img.shape)
X = P[T]
signed = lambda a: np.median(np.subtract(*[r[3] for r in skinseam.seam_reads(a, UV, X, seams)]))
out, n = skinseam.seam_blend(img, UV, X, seams, used)
assert abs(signed(img)) > 0.09 and abs(signed(out)) < 0.01 and n > 0, (signed(img), signed(out))
far = used & (np.abs(np.arange(W)[None, :] - 30) < 10)  # island A 0 to 7 mm from its left end, 13 mm off the seam
assert np.array_equal(out[far], img[far])
near_a = used & (np.arange(W)[None, :] > 73) & (np.arange(W)[None, :] < 80)  # island A, 0 to 2 mm off the seam
noise = lambda a: np.std(a[near_a] - neck.box_mean(a, used, 3)[near_a])
assert 0.9 < noise(out) / noise(img) < 1.1

# normal map, island B mirrored in u: frames (t, b, n) per corner. A's t is +x, B's -x. The world normal tilts 10
# degrees to +x on both sides, so A's texels hold tangent x +0.17. B's should hold -0.17. They hold +0.17 (a step)
UVm, right = strip_uv(True)
seams_m = skinseam.seam_edges(wid[T], UVm)
cy, cx, _ = neck.raster(UVm, np.zeros((len(T), 3, 1)), W, W)
used_m = np.zeros((W, W), bool)
used_m[cy, cx] = True
tx = np.where(right[:, None, None], [-1.0, 0, 0], [1.0, 0, 0]) * np.ones((len(T), 3, 3))
frames = (tx, np.tile([0.0, 1, 0], (len(T), 3, 1)), np.tile([0.0, 0, 1], (len(T), 3, 1)))
s10 = np.sin(np.radians(10))
nimg = np.zeros((W, W, 3))
nimg[:] = neck.encode_normal(np.array([[s10, 0.0]]))[0]
nimg[..., :2] += 0.004 * rs.standard_normal((W, W, 2))
m0 = skinseam.seam_step(skinseam.seam_reads(nimg, UVm, X, seams_m, frames), True)
nout, _ = skinseam.seam_blend(nimg, UVm, X, seams_m, used_m, frames)
m1 = skinseam.seam_step(skinseam.seam_reads(nout, UVm, X, seams_m, frames), True)
assert len(m0) == len(seams_m[0]) and m0.min() > 18 and m1.max() < 2, (m0.min(), m1.max())
# blended as plain values (no frames) the tangent x is the same on both sides already: the world step stays
plain, _ = skinseam.seam_blend(nimg, UVm, X, seams_m, used_m)
assert np.min(skinseam.seam_step(skinseam.seam_reads(plain, UVm, X, seams_m, frames), True)) > 18
# another body place (a 10 x 20 mm patch 0.5 m off) packed in UV 1 texel past island A's seam edge (texel 80): the
# blend leaves its texels (they lie past the seam line and far from the edge on the body)
P3, T3 = grid(6, 11, lambda i, j: (i * 0.002, j * 0.002, 0.5))
Pc, Tc = np.r_[P, P3], np.r_[T, T3 + len(P)]
UVc = np.r_[UV, (np.array([81, 20]) + 3000 * P3[T3][..., :2]) / W]
Xc = Pc[Tc]
seams_c = skinseam.seam_edges(neck.weld(Pc)[Tc], UVc)
cy, cx, cv = neck.raster(UVc, Xc, W, W)
used_c = np.zeros((W, W), bool)
used_c[cy, cx] = True
pos_c = np.zeros((W, W, 3))
pos_c[cy, cx] = cv
other = np.zeros((W, W), bool)
oy, ox, _ = neck.raster(UVc[len(T):], Xc[len(T):], W, W)
other[oy, ox] = True
outc, _ = skinseam.seam_blend(img, UVc, Xc, seams_c, used_c, pos=pos_c)
assert other.sum() > 500 and np.array_equal(outc[other & ~used], img[other & ~used])
assert abs(signed(outc)) < 0.01
# two slots: island B is another slot with its own map (other) at 0.6, island A's map at 0.5. cross_edges finds the
# 10 edges between them. The one-sided blend takes A to B's value at the seam (step under a tenth) and leaves B's map
slot = right.astype(int)
cross = skinseam.cross_edges(wid[T], slot, 0, 1)
assert len(cross[0]) == len(ys_) - 1 and (slot[cross[0]] == 0).all() and (slot[cross[3]] == 1).all()
img_a = np.full((W, W, 3), 0.5) + 0.01 * rs.standard_normal((W, W, 3))
img_b = np.full((W, W, 3), 0.6) + 0.01 * rs.standard_normal((W, W, 3))
img_b0 = img_b.copy()
used_a = np.zeros((W, W), bool)
ay, ax, _ = neck.raster(UV[~right], X[~right], W, W)
used_a[ay, ax] = True
pair = lambda im: [skinseam.seam_reads(im, UV, X, cross)[0], skinseam.seam_reads(img_b, UV, X, cross)[1]]
outx, nx_ = skinseam.seam_blend(img_a, UV, X, cross, used_a, other=img_b)
assert skinseam.seam_step(pair(img_a), False).min() > 0.08 and skinseam.seam_step(pair(outx), False).max() < 0.01
assert np.array_equal(img_b, img_b0) and np.array_equal(outx[far], img_a[far]) and nx_ > 0
# R3 fix 2: pair_blend, both slots change: they meet half way (0.55 at the seam on both sides, step under a tenth),
# texels far from the seam keep their values on both maps. The one-sided blend above leaves A's side at 0.6
used_b = np.zeros((W, W), bool)
by_, bx_, _ = neck.raster(UV[right], X[right], W, W)
used_b[by_, bx_] = True
far_b = used_b & (np.abs(np.arange(W)[None, :] - 345) < 10)  # island B 15 mm past the seam
side = lambda a_, b_: [np.median(skinseam.seam_reads(a_, UV, X, cross)[0][3]),
                       np.median(skinseam.seam_reads(b_, UV, X, cross)[1][3])]
pa, pb, na_, nb_ = skinseam.pair_blend(img_a, img_b, UV, X, cross, used_a, used_b)
assert np.allclose(side(pa, pb), 0.55, atol=0.01) and skinseam.seam_step([skinseam.seam_reads(pa, UV, X, cross)[0],
       skinseam.seam_reads(pb, UV, X, cross)[1]], False).max() < 0.01, side(pa, pb)
assert abs(side(outx, img_b)[0] - 0.6) < 0.01 and na_ > 0 and nb_ > 0
assert np.array_equal(pa[far], img_a[far]) and np.array_equal(pb[far_b], img_b[far_b])
# normal maps: A tilts 10 degrees to +x, B 10 degrees to -x (a 20 degree step). Both meet at 0 (straight up)
na_img = np.zeros((W, W, 3))
na_img[:] = neck.encode_normal(np.array([[s10, 0.0]]))[0]
nb_img = np.zeros((W, W, 3))
nb_img[:] = neck.encode_normal(np.array([[-s10, 0.0]]))[0]
fr1 = (np.tile([1.0, 0, 0], (len(T), 3, 1)), np.tile([0.0, 1, 0], (len(T), 3, 1)), np.tile([0.0, 0, 1], (len(T), 3, 1)))
pna, pnb, _, _ = skinseam.pair_blend(na_img, nb_img, UV, X, cross, used_a, used_b, fr1)
ra, rb = skinseam.seam_reads(pna, UV, X, cross, fr1)[0][3], skinseam.seam_reads(pnb, UV, X, cross, fr1)[1][3]
tilt = lambda r_: np.degrees(np.arccos(np.clip(r_[:, 2], -1, 1))).max()
assert tilt(ra) < 1.0 and tilt(rb) < 1.0, (tilt(ra), tilt(rb))
# R4: detail_shape keeps the skin map (A, 10 degrees to +x) and takes the detail map (B, 10 degrees to -x, its rim
# of 2 texels 25 degrees to -x as Eve's detail map's island rim) to the skin's world normal at the edge: the step
# there falls under 2 degrees, the rim goes, the offset fades out over SHAPE_REACH_M (half way 6 mm in). Texels past
# the reach (B's far end, off the rim) keep their values
rim_b = used_b & ~(neck._shift(used_b, 0, 2) & neck._shift(used_b, 0, -2) & neck._shift(used_b, 2, 0)
                   & neck._shift(used_b, -2, 0))
nb_rim = nb_img.copy()
nb_rim[rim_b] = neck.encode_normal(np.array([[-np.sin(np.radians(25)), 0.0]]))[0]
dsl = right.copy()
dout, dn_, drep = skinseam.detail_shape(nb_rim, UV, X, cross, na_img, fr1, dsl, used_b)
dpair = lambda d_: skinseam.seam_step([skinseam.seam_reads(na_img, UV, X, cross, fr1)[0],
                                       skinseam.seam_reads(d_, UV, X, cross, fr1)[1]], True)
assert dpair(nb_rim).min() > 30 and dpair(dout).max() < 2.0 and dn_ > 0, (dpair(nb_rim).min(), dpair(dout).max())
dtx = lambda c: np.degrees(np.arcsin(neck.decode_normal(dout[30:40, c])[:, 0])).mean()
assert abs(dtx(301) - 10) < 2 and abs(dtx(318) - 0) < 3 and abs(dtx(340) + 10) < 0.5, (dtx(301), dtx(318), dtx(340))
assert np.array_equal(dout[far_b & ~rim_b], nb_rim[far_b & ~rim_b]) and drep["edges_crease"] == 0
# R4 fix (review): only the rim along the shared edge is repaired. B's top rim 30 texels (10 mm) from the edge keeps
# its 25 degrees (plus a few degrees of the field there): repaired it would read near B's own 10
dtop = np.degrees(np.arcsin(neck.decode_normal(dout[20:22, 328:332].reshape(-1, 3))[:, 0])).mean()
assert dtop < -18, dtop
# harmonic and components raise when they do not settle (a chain of 30 vertices, 0 and 1 at its ends)
ci, cj = np.arange(29), np.arange(1, 30)
cfix = np.zeros(30, bool)
cfix[[0, 29]] = True
cval = np.zeros((30, 1))
cval[29] = 1
hx, _ = skinseam.harmonic(ci, cj, np.ones(29), cfix, cval)
assert np.allclose(hx[:, 0], np.arange(30) / 29, atol=1e-5)
assert np.array_equal(skinseam.components(30, ci, cj), np.zeros(30, int))
for call in (lambda: skinseam.harmonic(ci, cj, np.ones(29), cfix, cval, steps=2),
             lambda: skinseam.components(30, ci, cj, rounds=2)):
    try:
        call()
        raise AssertionError("ran without settling")
    except ValueError as e:
        assert "settle" in str(e) or "convergence" in str(e), e
# R4 fix: Eve's detail map turns off over 8 to 10 texels of its island, not 2: B's rim runs from 25 degrees to -x at
# the edge to its own 10 at 9 texels in. With the rim and the reads 6 and 8 texels in (R4) the edge kept a 2.3 degree
# step. The rim repair now reaches 10 texels and the detail side is read after it, as close to the edge as the skin
deep = used_b.copy()
nb_deep = nb_img.copy()
for k in range(9):
    ring_k = deep & ~(neck._shift(deep, 0, 1) & neck._shift(deep, 0, -1) & neck._shift(deep, 1, 0) & neck._shift(deep, -1, 0))
    nb_deep[ring_k] = neck.encode_normal(np.array([[-np.sin(np.radians(25 - 15 * k / 9)), 0.0]]))[0]
    deep &= ~ring_k
gout, _, _ = skinseam.detail_shape(nb_deep, UV, X, cross, na_img, fr1, dsl, used_b)
assert dpair(nb_deep).min() > 30 and dpair(gout).max() < 1.0, (dpair(nb_deep).min(), dpair(gout).max())
# the same strip with B folded 90 degrees up at the seam: every shared edge is a crease (the cleft's floor). B's
# frames turn with it (tangent x up, normal -x). The world normals differ by the fold: the maps' own turns are
# matched instead. A turns 10 degrees off its normal towards B, so B's edge turns 10 degrees towards its tangent x
# (away from A across the fold), 0 at 6 mm in, its own -10 past the reach
Xf = X.copy()
Xf[right] = np.stack([np.full(Xf[right][..., 0].shape, 0.02), Xf[right][..., 1], Xf[right][..., 0] - 0.02], -1)
frf = tuple(np.where(right[:, None, None], np.array(v_)[None, None], f_) for v_, f_ in
            (([0.0, 0, 1], fr1[0]), ([0.0, 1, 0], fr1[1]), ([-1.0, 0, 0], fr1[2])))
fout, _, frep = skinseam.detail_shape(nb_rim, UV, Xf, cross, na_img, frf, dsl, used_b)
ftx = lambda c: np.degrees(np.arcsin(neck.decode_normal(fout[30:40, c])[:, 0])).mean()
assert frep["edges_crease"] == len(cross[0]) and frep["reads"] > 0, frep
assert abs(ftx(301) - 10) < 2 and abs(ftx(318) - 0) < 3 and abs(ftx(340) + 10) < 0.5, (ftx(301), ftx(318), ftx(340))
# colour (no frames, no rim repair): the detail map B at 0.6 takes the skin's 0.5 at the edge, its own value past
# the reach
cout, cn_, crep = skinseam.detail_shape(img_b, UV, X, cross, img_a, None, dsl, used_b, 0)
cstep = lambda d_: skinseam.seam_step([skinseam.seam_reads(img_a, UV, X, cross)[0],
                                       skinseam.seam_reads(d_, UV, X, cross)[1]], False)
assert cstep(img_b).min() > 0.08 and cstep(cout).max() < 0.01 and cn_ > 0 and crep["rim_texels"] == 0
assert np.array_equal(cout[far_b], img_b[far_b])
print("closet_skinseam_test ok")
