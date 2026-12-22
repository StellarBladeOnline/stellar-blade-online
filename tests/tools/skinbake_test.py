#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/skinbake.py on made-up tubes. Her skin is a tube (radius 5 cm, 100 to 140 cm, 48 columns) with a
checker texture in her UV layout, its UV seam at 5 degrees. EVE's skin is the same tube with another tessellation (36 columns) and another UV
layout (her u and v swapped, other margins). The bake must find each EVE texel's place on her tube: her UV within 0.1
of her texels of the one the angle and height give. Her tube has a patch cut away on one side: its texels take her
other side (the mirror), not the patch's edge. A hole in a sheet gets a fan. The open end of a thin tube does not:
a point past it takes the mirror. A band cut away all around leaves its texels to the fill. The seam zone
must give the ring the band's own spot on her body and fade out over 3 cm. The landmark warp must land a landmark on
her own within 0.01 cm and leave skin past 12 cm alone. Its 3D move comes before the match. The hole fill re-tones EVE's texel to her skin (her mean and
spread) and keeps EVE's detail. The paint mask finds painted stripes and leaves out a smooth tone change. It keeps
wide light paint, a stocking's weave and paint where only the plain texel at the same UV is known. It compares a suit
with the plain tone it matches among the plain skins of its layout. A skin painted on its own layout in a tone no plain skin has is baked whole. The normal
seam field writes a shading normal back into a tangent frame that is not square. The ring pin makes the bilinear sample
at a ring vertex equal its target. A ring vertex on its island's border is pinned too. A suit whose ring normals no texel
serves with the other suit's within 6.09 degrees gets a normal map of its own and a MIC keyed by mesh. An EVE MI whose master lacks a name the group sets is left out. A MIC sets only names
of its master's runtime list. MA_HumanSkin_Ver01, MA_Skin_NPC and MA_Skin_Masking take her values in their own names,
by ratio where a name is missing. A name they cannot place fails. Where a master reads the ORSS alpha at the suit's
level, the factor reaches the written map, the ring pins and the seam check. The ORSS is one map for every group. Its ring is pinned to the mean of the groups' band values. Each group's ring error on it is reported and puts the unit on the doubtful list. An NC_E map with only the family's mask is written at 1024 or the unit's size, a glowing or painted one at EVE's size. At 1024 its islands keep a 16 texel dilation. Two NC_E sources whose maps come out the same keep a map each with its own LOD group. A base colour keeps EVE's alpha where EVE's texture is DXT5. An extra source is pinned on her rows (its vertices past them follow within 6 cm). Only its pelvis and buttock skin off her rows joins her surface. A match on it, or on her rows next to it, follows the vertex normals, directly and by the mirror. The foot pose fit finds known numbers again. The toe check fails toes shifted by one. Each other rule of it fails a foot alone. A dimple on a toe is no tip. The toe move keeps the toe seam whole. Bake.feet keeps only the feet that pass. EVE's skin with no match takes the posed foot; a texel between her rows and the foot takes its nearest corner's. Her maps on the posed foot cross fade across its UV island borders inside one EVE island. Cloth: the growth of painted
skin stops at a hard edge, off the body and at its hue and chroma gate. An MI's own mask serves when it holds 95 % of the
grown skin's area. The tone field keeps the cloth's tone offset, is clamped and keeps a dark print, not the skin beside
it. A cloth MI's base colour parameters come by exact ParameterInfo. Each cloth MI with skin gets a MIC per group. Route B
reads the run's plain bake. The self-check finds a texel changed outside the skin. bake_unit() writes a painted unit's paint
map and its source map. It logs the kept twins of a mirrored layout. Raster, dilation, the UV turn
sign and CIEDE2000 are checked too.
Run: python3 -I tests/tools/skinbake_test.py"""
import importlib.util
import shutil
import sys
from pathlib import Path
import numpy as np
try: import PIL  # noqa: F401
except ImportError:
    print('skinbake_test: not tested: no Pillow here'); sys.exit(0)

ROOT = Path(__file__).resolve().parents[2]
sys.argv = [sys.argv[0]]
spec = importlib.util.spec_from_file_location('skinbake', ROOT / 'tools/characters/skinbake.py')
sb = importlib.util.module_from_spec(spec); spec.loader.exec_module(sb)
S = sb.S

def tube(n, z0, z1, rows, uvf, cut=None, a0=0.0):
    """An open tube of radius 5: n + 1 columns from angle a0 (the last one repeats the first at the UV seam), outward
    normals."""
    a = a0 + 2 * np.pi * np.arange(n + 1) / n; zs = np.linspace(z0, z1, rows)
    P = np.array([[5 * np.cos(t), 5 * np.sin(t), z] for z in zs for t in a]); N = S.unit(P * [1, 1, 0])
    uv = np.array([uvf(t, z) for z in zs for t in a]); w = n + 1
    F = [[i * w + k, i * w + k + 1, (i + 1) * w + k + 1] for i in range(rows - 1) for k in range(n)]
    F += [[i * w + k, (i + 1) * w + k + 1, (i + 1) * w + k] for i in range(rows - 1) for k in range(n)]
    F = np.array(F)
    if cut is not None: F = F[~cut(P[F].mean(1))]
    return P, N, uv, F
SEAM = np.radians(5)   # her UV seam at 5 degrees: EVE's triangles at 0 to 10 degrees cross it
her_uv = lambda t, z: (0.1 + 0.8 * (t - SEAM) / (2 * np.pi), 0.1 + 0.8 * (z - 100) / 40)
def her_at(P):
    """Her UV at a point of the tube by its angle and height."""
    t = (np.arctan2(P[:, 1], P[:, 0]) - SEAM) % (2 * np.pi); return np.stack([0.1 + 0.8 * t / (2 * np.pi), 0.1 + 0.8 * (P[:, 2] - 100) / 40], 1)
deg = lambda d: np.radians(d)
def patch(c):   # one side only: angles 20 to 60 degrees, 116 to 124 cm
    t = np.arctan2(c[:, 1], c[:, 0]); return (t > deg(20)) & (t < deg(60)) & (c[:, 2] > 116) & (c[:, 2] < 124)
def ring(c): return (c[:, 2] > 104) & (c[:, 2] < 108)   # all around
P, N, uv, F = tube(48, 100, 140, 81, her_uv, cut=lambda c: patch(c) | ring(c), a0=SEAM)
L = sb.Surface(P, N, uv, F)
assert L.BE.sum() > 0 and L.uvd > 0, 'her surface has no open boundary'

# EVE's tube: other tessellation, her u and v swapped, other margins
ev_uv = lambda t, z: (0.05 + 0.9 * (z - 102) / 36, 0.05 + 0.9 * t / (2 * np.pi))
EP, EN, EUV, EF = tube(36, 102, 138, 73, ev_uv)
V = dict(PL=EP, NL=EN, uv=EUV)
st, t, b = sb.correspond(L, EP, EN)
SZ = 128; ty, tx, tf, tb = sb.raster(EUV, EF, SZ)
luv, tst, J, good = sb.texel_map(L, V, EF, tf, tb, st, t, b, 4, SZ, lambda X, NX: sb.correspond(L, X, NX))
X = (tb[:, :, None] * EP[EF[tf]]).sum(1)
ang = np.degrees(np.arctan2(X[:, 1], X[:, 0])); z = X[:, 2]
inpatch = (ang > 22) & (ang < 58) & (z > 117) & (z < 123); inring = (z > 104.5) & (z < 107.5); clear = ~((ang > 15) & (ang < 65) & (z > 114) & (z < 126)) & ~((z > 103) & (z < 109))
# 1. placement: her UV within 0.1 of her texels (256) of the one angle and height give, across her UV seam too
err = np.abs(luv[clear] - her_at(X[clear])).max(1) * 256
seam = clear & (np.abs(ang - 5) < 5)
assert seam.sum() > 100 and (err[seam[clear]] < 0.1).all(), 'texels across her UV seam off their place'
assert (tst[clear] == 1).all(), f'{int((tst[clear] != 1).sum())} clear texels without a direct match'
assert err.max() < 0.1, f'placement off by {err.max():.3f} of her texels'
# 2. the boundary rule and the mirror: the cut patch takes her other side, at the mirrored angle
assert (tst[inpatch] == 2).all(), f'patch texels: status {np.unique(tst[inpatch])} (2 = mirror expected)'
Xm = X[inpatch] * [1, -1, 1]; errm = np.abs(luv[inpatch] - her_at(Xm)).max(1) * 256
assert errm.max() < 0.1, f'mirror off by {errm.max():.3f} texels'
# 3. a band cut all around: no match, no mirror, left to the fill
assert (tst[inring] == 0).all(), f'ring texels: status {np.unique(tst[inring])} (0 expected)'
# 3b. the hole fans close a hole in a sheet (its normals agree), not the open end of a tube under 16 cm round (her right
# wrist, where one row's skin ends). A point past that end lies off her open edge and takes its mirror twin. A fan
# there would hide the edge: the point would clamp onto the rim as a direct match (the light streaked forearm band).
arm = lambda y, z0, z1, u0, cut=None: (lambda t: (t[0] * [0.4, 0.4, 1] + [0, y, 0], t[1], t[2], t[3]))(
    tube(24, z0, z1, 21, lambda a, z: (u0 + 0.3 * a / (2 * np.pi), 0.1 + 0.02 * (z - 90)), cut=cut))
Pr, Nr, uvr, Fr = arm(20, 90, 100, 0.1)   # her right forearm skin ends at 100 cm (radius 2: 12.6 cm round)
Pl, Nl, uvl, Fl = arm(-20, 90, 110, 0.5, cut=lambda c: (np.arctan2(c[:, 1], c[:, 0]) > 0) & (np.arctan2(c[:, 1], c[:, 0]) < deg(60))
                      & (c[:, 2] > 104) & (c[:, 2] < 105))   # her left one goes on, with a hole in its wall
Lw = sb.Surface(np.r_[Pr, Pl], np.r_[Nr, Nl], np.r_[uvr, uvl], np.r_[Fr, Fl + len(Pr)], holes=sb.HOLE_CM)
assert Lw.patched == 1 and np.abs(Lw.hole_centres[0] - [1.62, -19.07, 104.5]).max() < 0.05, (Lw.patched, Lw.hole_centres)   # its 10 corners' mean
xw = np.array([[2.5, 20.0, 102.0]]); sw, tw, bw = sb.correspond(Lw, xw, np.array([[1.0, 0, 0]]))
assert sw[0] == 2 and np.linalg.norm(Lw.at(tw, bw, Lw.P) - [2.0, -20.0, 102.0]) < 0.05, (sw, Lw.at(tw, bw, Lw.P))

# 4. the Jacobian: her UV step per EVE texel step (u and v swapped, scales 0.8 / 40 cm against 0.9 / 36 cm and 0.8 / 2 pi against 0.9 / 2 pi)
j = J[clear][len(J[clear]) // 2]; expect = np.array([[0, 0.8 / 0.9], [0.8 / 0.9 * 36 / 40, 0]]) / SZ
assert np.abs(j - expect).max() < 0.02 / SZ, (j * SZ, expect * SZ)

# 5. checker bake: each sample lands its cell (supersampled texels away from the cell edges)
yy, xx = np.meshgrid(np.arange(256), np.arange(256), indexing='ij')
cheq = (((xx // 16) + (yy // 16)) % 2).astype(np.float32); tex = np.repeat(cheq[..., None], 4, 2)
val = sb.sample_ss(tex, luv[clear], J[clear], 4)[:, 0]; c = (her_at(X[clear]) * 256) % 16; far = (np.abs(c - 8) < 6).all(1)
want = (((her_at(X[clear])[:, 0] * 256 // 16) + (her_at(X[clear])[:, 1] * 256 // 16)) % 2)
assert np.abs(val[far] - want[far]).max() < 1e-4, 'checker cells off their place'

# 5b. a texel whose own match fails while its corners all have one takes its nearest corner's. The corner statuses are
# mixed here, so each texel seeks its own match. The stand-in match finds none.
F1 = EF[:1]; vst1 = st.copy(); vst1[F1[0, 1]] = 2; assert (st[F1[0]] > 0).all()
ty1, tx1, tf1, tb1 = sb.raster(EUV, F1, 512); none_ = lambda X, NX: (np.zeros(len(X), int), np.full(len(X), -1), np.zeros((len(X), 3)))
l1, s1, _, _ = sb.texel_map(L, V, F1, tf1, tb1, vst1, t, b, 1, 512, none_); k1 = F1[0][tb1.argmax(1)]
assert len(s1) and (s1 == vst1[k1]).all() and np.allclose(l1, L.at(t[k1], b[k1], L.uv)), 'texels left without a match inside matched corners'

# 6. landmark warp: exact at the landmark, nothing past 12 cm
x0 = np.array([[5 * np.cos(deg(200)), 5 * np.sin(deg(200)), 130.0]]); n0 = S.unit(x0 * [1, 1, 0])
s0, t0, b0 = sb.correspond(L, x0, n0); q0 = L.at(t0, b0, L.P)
target = np.array([[5 * np.cos(deg(206)), 5 * np.sin(deg(206)), 130.6]])
d, tt, bb = L.closest(target, S.unit(target * [1, 1, 0])); lk = L.at(tt, bb, L.P)
W = sb.Warp(q0, lk); s1, t1, b1 = sb.correspond(L, x0, n0, W)
assert np.linalg.norm(L.at(t1, b1, L.P) - lk) < 0.01, f'landmark lands {np.linalg.norm(L.at(t1, b1, L.P) - lk):.4f} cm off'
x2 = np.array([[5 * np.cos(deg(200)), 5 * np.sin(deg(200)), 115.0]]); s2, t2, b2 = sb.correspond(L, x2, n0, W); s3, t3, b3 = sb.correspond(L, x2, n0)
assert np.abs(L.at(t2, b2, L.P) - L.at(t3, b3, L.P)).max() < 1e-9, 'the warp moved skin 15 cm away'

# 6b. the 3D move by the landmarks comes before the match: a point over the cut patch moved by it 12 degrees round onto
# skin she has is matched there directly (without it, only by its mirror twin)
xp = np.array([[5 * np.cos(deg(40)), 5 * np.sin(deg(40)), 120.0]]); npn = S.unit(xp * [1, 1, 0])
tgt = np.array([[5 * np.cos(deg(80)), 5 * np.sin(deg(80)), 120.0]]); W2 = sb.Warp(np.zeros((0, 3)), np.zeros((0, 3))); W2.pre = sb.Warp(xp, tgt)
sp_, tp_, bp_ = sb.correspond(L, xp, npn, W2); s0_, _, _ = sb.correspond(L, xp, npn)
assert sp_[0] == 1 and s0_[0] == 2 and np.linalg.norm(L.at(tp_, bp_, L.P) - tgt) < 0.05, (sp_, s0_, L.at(tp_, bp_, L.P))

# 7. seam zone: the ring takes the band's own spot on her body (0.8 cm higher), faded out over 3 cm
top = EP[np.isclose(EP[:, 2], 138.0)][:-1]; tn = S.unit(top * [1, 1, 0])
st_r, t_r, b_r = sb.correspond(L, top, tn); Q = L.at(t_r, b_r, L.P); spot = Q + [0, 0, 0.8]
zone = sb.Zone(top, spot - Q, np.zeros_like(top))
sz, tz, bz = sb.correspond(L, top, tn, None, zone)
assert np.abs(L.at(tz, bz, L.uv) - her_at(spot)).max() * 256 < 0.01, 'the ring is not on the band\'s spot'
plain_ring = np.abs(L.at(t_r, b_r, L.uv) - her_at(spot)).max() * 256
assert plain_ring > 4, f'without the zone the ring is only {plain_ring:.2f} texels off: the test cannot fail'
low = top - [0, 0, 3.2]; sl, tl, bl = sb.correspond(L, low, tn, None, zone); sl0, tl0, bl0 = sb.correspond(L, low, tn)
assert np.abs(L.at(tl, bl, L.P) - L.at(tl0, bl0, L.P)).max() < 1e-9, 'the zone moved skin past 3 cm'
mid = top - [0, 0, 1.5]; sm, tm, bm = sb.correspond(L, mid, tn, None, zone); mv = (L.at(tm, bm, L.P) - L.at(*sb.correspond(L, mid, tn)[1:], L.P))[:, 2]
assert 0.3 < mv.mean() < 0.5, f'half way down the zone the move is {mv.mean():.3f} cm (0.4 expected)'

# 8. hole fill (eve): EVE's texel re-toned to her mean and spread, its detail kept
bk = sb.Bake.__new__(sb.Bake); bk.L = L; bk.fill = 'eve'; rng = np.random.default_rng(1)
her = np.full((256, 256, 3), [0.55, 0.35, 0.28], np.float32) + rng.normal(0, 0.01, (256, 256, 3)).astype(np.float32); bk.dx_base = her
A = np.ones((SZ, SZ, 4), np.float32); A[..., :3] = sb.srgb(np.array([0.7, 0.55, 0.5], np.float32)) + rng.normal(0, 0.004, (SZ, SZ, 3)).astype(np.float32)
ey, ex = ty[inring][:20], tx[inring][:20]; A[ey, ex, :3] = sb.srgb(np.array([0.35, 0.27, 0.25], np.float32))   # a dark detail in the hole
eve_col = sb.lin(A[ty, tx, :3])
vuv = L.at(t, b, L.uv)   # her UV per matched vertex
wl, fill, hd = bk.holes(V, EF, st, vuv, tf, tb, tst, eve_col, A, len(ty))
assert (wl[inring] == 0).all() and (wl[clear & (z > 112)] == 1).all(), 'blend weight of the hole wrong'
herlab = sb.lab(her.reshape(-1, 3)).mean(0); fl = sb.lab(fill[inring]); dark = np.isin(np.arange(len(ty))[inring], np.nonzero(inring)[0][:20])
assert sb.de2000(fl[~dark].mean(0), herlab) < 1.0, f'hole tone {fl[~dark].mean(0)} against hers {herlab}'
assert fl[dark][:, 0].mean() < fl[~dark][:, 0].mean() - 5, 'the dark detail of EVE\'s texel was lost'
bk.fill = 'spread'; wl2, fill2, _ = bk.holes(V, EF, st, vuv, tf, tb, tst, eve_col, A, len(ty))
assert sb.de2000(sb.lab(fill2[inring]).mean(0), herlab) < 2.0 and np.abs(fill2[inring] - fill2[inring].mean(0)).max() < 0.1, 'spread fill is not her skin'

# 9. paint: stripes found, a smooth tone change left out
n = 64; yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing='ij'); ty2, tx2 = yy.ravel(), xx.ravel()
pl = np.tile([65.0, 10.0, 11.0], (n * n, 1)); el = pl + np.c_[6.0 * tx2 / n, np.zeros(n * n), np.zeros(n * n)]   # 6 L* over the square
stripe = (tx2 % 16) < 2; el[stripe] -= [30, 0, 0]
alpha = sb.paint_alpha(el, pl, np.ones(n * n, bool), ty2, tx2, n)
assert alpha[stripe].min() > 0.99 and alpha[~stripe].max() < 0.01, (alpha[stripe].min(), alpha[~stripe].max())
# a black suit area wider than the tone blur (64 texels at 4096, 16 here) is paint to its middle, fully
n = 256; yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing='ij'); ty2, tx2 = yy.ravel(), xx.ravel()
pl = np.tile([65.0, 10.0, 11.0], (n * n, 1)); el = pl.copy(); wide = (tx2 > 60) & (tx2 < 200); el[wide] = [3.0, 0.5, 0.3]
alpha = sb.paint_alpha(el, pl, np.ones(n * n, bool), ty2, tx2, n)
assert (alpha[wide] == 1.0).all() and (alpha[~wide] == 0.0).all(), (alpha[wide].min(), alpha[~wide].max())
# a light suit area as wide (white legwear, dE2000 11.8 off the skin) is paint to its middle too: the tone field starts
# from the texels that look like the plain skin already
el = pl.copy(); el[wide] = [78.0, 4.0, 6.0]
alpha = sb.paint_alpha(el, pl, np.ones(n * n, bool), ty2, tx2, n)
assert (alpha[wide] == 1.0).all() and (alpha[~wide] == 0.0).all(), (alpha[wide].min(), alpha[~wide].max())
# a sheer stocking as wide: its weave leaves diagonal strands of 2 texels every 5 that look like the skin (dE2000 2.7).
# The stocking is paint whole. A band of skin 9 texels wide inside it stays skin.
el = pl.copy(); el[wide] = [52.0, 10.0, 12.0]; el[wide & ((tx2 + ty2) % 5 < 2)] = [62.0, 9.0, 10.0]
band = (tx2 >= 120) & (tx2 < 129); el[band] = pl[band]
alpha = sb.paint_alpha(el, pl, np.ones(n * n, bool), ty2, tx2, n)
inner = (tx2 > 62) & (tx2 < 198) & ((tx2 < 118) | (tx2 > 130))
assert (alpha[inner] == 1.0).all() and (alpha[band] == 0.0).all() and (alpha[~wide] == 0.0).all(), (alpha[inner].min(), alpha[band].max(), alpha[~wide].max())
# shaded light legwear (6.5 to 12 dE2000 off the plain skin) next to suit skin whose tone leans its way (CH_P_EVE_48):
# a texel that reads as skin once that tone is taken out does not feed the tone field, so the field cannot eat the
# legwear pass after pass. The shading next to the skin within the blur still reads as skin on 6 % of the area.
p48 = np.tile([68.7, 13.8, 16.3], (n * n, 1)); el = p48 + 0.3 * ([73.1, 6.0, 5.8] - p48); legs = (tx2 > 60) & (tx2 < 140)
t = 0.7 + 0.3 * (1 + np.sin(tx2 / 9.0) * np.sin(ty2 / 7.0)); el[legs] = p48[legs] + t[legs, None] * ([73.1, 6.0, 5.8] - p48[legs])
alpha = sb.paint_alpha(el, p48, np.ones(n * n, bool), ty2, tx2, n)
assert (alpha[legs] == 1.0).mean() > 0.9 and (alpha[~legs] == 0.0).all(), ((alpha[legs] == 1.0).mean(), alpha[~legs].max())
el = pl.copy(); el[wide] = [52.0, 10.0, 12.0]; el[wide & ((tx2 + ty2) % 5 < 2)] = [62.0, 9.0, 10.0]; el[band] = pl[band]
alpha = sb.paint_alpha(el, pl, np.ones(n * n, bool), ty2, tx2, n)
assert (alpha[inner] == 1.0).all() and (alpha[band] == 0.0).all() and (alpha[~wide] == 0.0).all(), (alpha[inner].min(), alpha[band].max(), alpha[~wide].max())
# texels with no plain skin in 3D (ok false): a line of one texel through paint is paint. Where the plain texel at their
# own UV agrees with the 3D one around them, it is their plain skin: an emblem painted there is found. Where it does
# not agree they stay skin.
ok2 = np.ones(n * n, bool); ok2[(ty2 == 100) & wide] = False
alpha = sb.paint_alpha(el, pl, ok2, ty2, tx2, n)
assert (alpha[inner] == 1.0).all(), alpha[inner].min()
el = pl.copy(); hole = (tx2 >= 20) & (tx2 < 60) & (ty2 >= 20) & (ty2 < 60); emblem = hole & (tx2 >= 35) & (tx2 < 45); el[emblem] = [3.0, 0.5, 0.3]
ok2 = ~hole; plu = pl.copy(); plu[~hole] += [0.5, 0.0, 0.0]
alpha = sb.paint_alpha(el, pl, ok2, ty2, tx2, n, plu)
assert (alpha[emblem] == 1.0).all() and (alpha[~emblem] == 0.0).all(), (alpha[emblem].min(), alpha[~emblem].max())
plu = np.tile([30.0, 40.0, -20.0], (n * n, 1))   # another layout: the plain texel at the same UV is no skin of this place
alpha = sb.paint_alpha(el, pl, ok2, ty2, tx2, n, plu)
assert (alpha[hole] == 0.0).all() and (alpha[~hole] == 0.0).all(), alpha[hole].max()
# the plain skin a suit is painted over: of EVE's plain tones on the layout, the one most of its texels match (a suit
# made from V02_F2 against V02_F1 would read its whole skin as 7 dE2000 off)
f1 = pl + np.c_[np.zeros(n * n), 0.3 * np.sin(tx2 / 7.0), np.zeros(n * n)]; f2 = f1 + [-6.0, 4.0, 5.0]
el = f2.copy(); el[wide] = [78.0, 4.0, 6.0]
k, share = sb.best_plain(el, [f1, f2, np.tile([30.0, 40.0, -20.0], (n * n, 1))])
assert k == 1 and share[1] > 0.4 > share[0], share
# only plain textures on the plain reference's layout take part: a mesh whose vertices at the reference's spots carry
# the same UV0 (EVE's other tone), not one laid out otherwise (a plain skin of a similar tone matches half the texels)
Pq = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [5, 5, 5.0]]); uq = np.array([[0.1, 0.1], [0.2, 0.1], [0.1, 0.2], [0.2, 0.2], [0.9, 0.9]])
assert sb.same_layout(dict(P=Pq, uv=uq), dict(P=Pq[:4] + 1e-4, uv=uq[:4]))
assert not sb.same_layout(dict(P=Pq, uv=uq), dict(P=Pq[:4], uv=uq[:4][::-1]))
assert not sb.same_layout(dict(P=Pq, uv=uq), dict(P=Pq[:4] + 3.0, uv=uq[:4]))   # no spot in common
# 9b. a skin painted on its own layout in a tone no plain skin has (the inner suit's hands) has no plain EVE skin to find
# paint against: Bake.paint() bakes it whole, its dark palm patch too. Its tone on its own layout or its layout in its
# own tone is not enough: a patch painted on a skin of the plain tone is paint, a suit painted all over the plain
# layout is paint whole.
P6, N6, uv6, F6 = tube(48, 100, 140, 81, her_uv, a0=SEAM); Q6, M6, ev6, E6 = tube(36, 102, 138, 73, ev_uv)
import tempfile
td6 = tempfile.mkdtemp()
X6, Y6, D6 = sb.lin(np.float32([0.8, 0.6, 0.5])), sb.lin(np.float32([0.92, 0.8, 0.75])), sb.lin(np.float32([0.35, 0.25, 0.22]))
sb.save_png(td6 + '/plain.png', np.tile(sb.srgb(X6), (64, 64, 1)))
bk6 = sb.Bake.__new__(sb.Bake); bk6.WL = None; bk6.plains = {}
u6 = dict(plain=False, plain_ref=dict(glb='ref.glb', slot='Skin', png=td6 + '/plain.png'))
real6 = sb.glb_slots, sb.land
sb.glb_slots = lambda p, sl: dict(P=P6, N=N6, uv=uv6, F=F6); sb.land = lambda m, WL: (m['P'], m['N'], None, None)
def paint6(P, N, uv, F, tone):
    SZ6 = 128; ty, tx, tf, tb = sb.raster(uv, F, SZ6); X = np.einsum('nk,nkd->nd', tb, P[F[tf]])
    col = np.tile(tone, (len(ty), 1)); blob = (np.abs(X[:, 2] - 120) < 3) & (np.abs(np.arctan2(X[:, 1], X[:, 0]) - 1.0) < 0.4); col[blob] = D6
    return bk6.paint(u6, dict(PL=P, NL=N, uv=uv, Pb=P), F, tf, tb, ty.astype(np.int32), tx.astype(np.int32), SZ6, col), blob
try:
    a6, k6 = paint6(Q6, M6, ev6, E6, Y6); assert k6.sum() > 100 and (a6 == 0).all(), (k6.sum(), a6.max())   # own layout, own tone: whole
    a6, k6 = paint6(Q6, M6, ev6, E6, X6); assert (a6[k6] == 1).mean() > 0.9 and (a6[~k6] == 0).mean() > 0.9, ((a6[k6] == 1).mean(), (a6[~k6] == 0).mean())
    a6, k6 = paint6(P6, N6, uv6, F6, Y6); assert (a6 == 1).mean() > 0.9, (a6 == 1).mean()   # the plain layout painted all over
finally: sb.glb_slots, sb.land = real6

# 9c. a unit's paint share per texel goes to <out>/paint/<unit>.png (8 bits, zero off its texels) and the manifest names
# the file: skincheck.py's EVE-tone control takes a painted MI's skin from it (her knuckles and toes too)
import os
bp_ = sb.Bake.__new__(sb.Bake); bp_.out = tempfile.mkdtemp(); bp_.man = dict(units={'U': {}})
bp_.paint_map('U', np.array([0.0, 0.25, 0.5, 1.0], np.float32), np.array([0, 1, 2, 3]), np.array([3, 2, 1, 0]), 8)
pm_ = sb.image(bp_.man['units']['U']['paint_map'], cache=False)[..., 0]
assert bp_.man['units']['U']['paint_map'] == os.path.join(bp_.out, 'paint', 'U.png') and pm_.shape == (8, 8), bp_.man
assert np.allclose(pm_[[0, 1, 2, 3], [3, 2, 1, 0]], [0, 0.25, 0.5, 1], atol=1 / 255) and pm_.sum() < 1.76 + 1e-6, pm_
# the source of each texel goes to <out>/source/<unit>.png for skincheck.py's tone steps: 0 no match (the fill), 1 her
# surface, 2 the mirror twin, 3 plus the rank of its island on the posed foot (island ids run into the thousands: 1174
# and 4829 on V02_F1; 255 off any island); 0 off the unit's texels too
bp_.source_map('U', np.array([0, 1, 2, 3, 3, 3], np.int8), np.array([-1, -1, -1, 4829, 1174, -1]), np.arange(6), np.zeros(6, int), 8)
sm_ = np.round(sb.image(bp_.man['units']['U']['source_map'], cache=False)[..., 0] * 255)
assert sm_[:6, 0].tolist() == [0, 1, 2, 4, 3, 255] and sm_.sum() == 265 and 'paint_map' in bp_.man['units']['U'], sm_[:6, 0]

# 10. normal seam field: the shading normal written back into a frame that is not square decodes to the turned one
rng = np.random.default_rng(2); Nn = S.unit(rng.normal(size=(50, 3))); Tn = S.unit(Nn + rng.normal(size=(50, 3)) * 0.8); ww = np.where(rng.random(50) < 0.5, -1.0, 1.0)
te = S.unit(np.c_[rng.normal(0, 0.3, (50, 2)), np.ones(50)]); Minv, M = sb.frame_inv(Nn, Tn, ww)
se = S.unit(np.einsum('nij,nj->ni', M, te)); r = rng.normal(0, 0.1, (50, 3)); want = S.rotate(se, r)
tp = S.unit(np.einsum('nij,nj->ni', Minv, want)); got = S.unit(np.einsum('nij,nj->ni', M, tp))
assert (tp[:, 2] > 0).all() and S.angle(got, want).max() < 1e-4, S.angle(got, want).max()
enc = sb.encode_n(tp); x, y = enc[:, 0] * 2 - 1, enc[:, 1] * 2 - 1; dec = np.c_[x, y, np.sqrt(np.clip(1 - x * x - y * y, 0, 1))]
assert np.abs(dec - tp).max() < 1e-6, 'BC5 decode of the written normal'

# 11. raster: every texel centre inside a square of two triangles, once
uvq = np.array([[2, 3], [10, 3], [10, 8], [2, 8]]) / 16.0; ry, rx, rf, rb = sb.raster(uvq, np.array([[0, 1, 2], [0, 2, 3]]), 16)
assert len(ry) == 8 * 5 and len(set(zip(ry.tolist(), rx.tolist()))) == 40 and np.allclose(rb.sum(1), 1), len(ry)

# 12. dilation: 16 texels of border from the island, the island unchanged, the rest filled
img = np.zeros((64, 64, 3), np.float32); m = np.zeros((64, 64), bool); m[20:30, 20:30] = True; img[m] = [0.2, 0.4, 0.6]
out, border = sb.dilate(img, m)
assert np.allclose(out[m], [0.2, 0.4, 0.6]) and border[20 - 16, 25] and not border[20 - 17, 25] and np.allclose(out[0, 0], [0.2, 0.4, 0.6])

# 13. UV turn sign: an island laid mirrored gets w = -1
Pw = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [5, 0, 0], [6, 0, 0], [5, 1, 0.0]]); Nw = np.tile([0, 0, 1.0], (6, 1))
uvw = np.array([[0, 0], [1, 0], [0, 1], [1, 0], [0, 0], [1, 1.0]]); w, _ = sb.winding_w(Pw, Nw, uvw, np.array([[0, 1, 2], [3, 4, 5]]))
assert w[0] == -w[3], w

# 13b. one triangle per UV place: a mirrored layout gives a left and a right triangle of one mesh one place (CH_P_EVE_47's
# legs). The one whose UV keeps EVE's turn (w = 1, the side the texture is drawn for: on 47 the side y < 0 for 7370 of
# its 7371 twins) wins wherever it lies in the mesh, so her skin of that leg shows on both as SB draws them. Same turn:
# the lower y. Across meshes the first mesh still wins. Place C keeps the w = 1 triangle at the higher y: the lower y
# alone (or the first in the file) would keep the other one there.
Pm_ = np.array([[0, 5, 0], [1, 5, 0], [0, 4, 0], [0, -5, 0], [1, -5, 0], [0, -4, 0], [0, 9, 0], [1, 9, 0], [0, 10, 0], [0, -9, 0], [1, -9, 0], [0, -10, 0],
                [0, -5, 0], [1, -5, 0], [0, -6, 0], [0, 5, 0], [1, 5, 0], [0, 6, 0.0]])
uvm_ = np.array([[0.1, 0.1], [0.2, 0.1], [0.1, 0.2]] * 2 + [[0.5, 0.5], [0.6, 0.5], [0.5, 0.6]] * 2 + [[0.3, 0.3], [0.4, 0.3], [0.3, 0.4]] * 2)
Fm_ = np.arange(18).reshape(6, 3)   # place A: y +5 first (its turn mirrored), y -5 second; place B: both turn alike; place C: y -5 first (mirrored), y +5 second
wm_ = sb.winding_w(Pm_, np.tile([0, 0, 1.0], (18, 1)), uvm_, Fm_)[0]; wm_[6:12] = 1.0; assert wm_[0] < 0 < wm_[3] and wm_[12] < 0 < wm_[15], wm_
Vm_ = dict(uv=uvm_, PL=Pm_, w=wm_, mesh=np.zeros(18, int))
first_, inv_ = sb.uv_places(Vm_, Fm_)
assert sorted(first_.tolist()) == [1, 3, 5] and inv_.tolist() == [inv_[0], inv_[0], inv_[2], inv_[2], inv_[4], inv_[4]] and first_[inv_[0]] == 1 \
    and first_[inv_[2]] == 3 and first_[inv_[4]] == 5, (first_, inv_)
first_, _ = sb.uv_places(dict(Vm_, mesh=np.array([0] * 3 + [1] * 15)), Fm_); assert 0 in first_.tolist(), 'a later mesh won a place over the first'

# 15. ring pin: the bilinear sample at each ring UV equals its target as the GPU reads it (texels decoded from sRGB
# first), with the least change to the texels around it and none elsewhere
im = (0.5 + 0.1 * np.random.default_rng(3).random((32, 32, 3))).astype(np.float32); uvp = np.array([[0.31, 0.42], [0.70, 0.20], [0.70, 0.20], [0.74, 0.22]])
tg = np.array([[0.2, 0.25, 0.3], [0.3, 0.2, 0.15], [0.32, 0.22, 0.17], [0.3, 0.2, 0.15]]); pinned, left = sb.pin(im.copy(), uvp, tg, 'srgb')
want = tg.copy(); want[1:3] = tg[1:3].mean(0)   # two suits at one UV: their mean
assert np.abs(sb.bilinear(sb.lin(pinned), uvp) - want).max() < 1e-4, np.abs(sb.bilinear(sb.lin(pinned), uvp) - want).max()
assert left < 1e-4 and (np.abs(pinned - im).max(2) > 0).sum() <= 12 and np.abs(sb.bilinear(sb.lin(im), uvp) - tg).max() > 0.05

# 16. pin only where the texels belong to the ring's own skin: a second layout on one texture that puts its ring on texels
# of skin elsewhere is not pinned there
SZp = 16; Pp = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 50.0], [1, 0, 50], [0, 1, 50]]); Fp = np.array([[0, 1, 2], [3, 4, 5]])
own = np.full(SZp * SZp, -1, np.int32); own[5 * SZp + 5] = 0; own[5 * SZp + 6] = 0; own[10 * SZp + 10] = 1
uvp = np.array([[6 / SZp, 6 / SZp], [10.6 / SZp, 10.6 / SZp]]); Xp = np.array([[0.2, 0.2, 0], [0.2, 0.2, 0]])
assert sb.pin_owned(own, SZp, Fp, Pp, uvp, Xp).tolist() == [True, False]
# a ring vertex on its island's border whose 2 x 2 texels no triangle owns (spot 7 of V02_F1 and V02_F2) is pinned too:
# its texels are the dilation, read by its bilinear sample
assert sb.pin_owned(own, SZp, Fp, Pp, np.array([[2.6 / SZp, 2.6 / SZp]]), Xp[:1]).tolist() == [True]

# 17. the MICs: an EVE MI whose master lacks a name the group sets is left out; a kept one gets a MIC that sets only
# names of its master's runtime list, the group's values, its own features inherited, other EVE values reset to the
# master's default and the master's NC_E texture when the group has none
import json, tempfile
G_ = 'EMaterialParameterAssociation::GlobalParameter'
def mp_(scal, vec, tex):
    return {'CachedExpressionData': {'Parameters': {
        'RuntimeEntries': {'ParameterInfos': [{'Name': k} for k in scal]}, 'ScalarValues': list(scal.values()),
        'RuntimeEntries[1]': {'ParameterInfos': [{'Name': k} for k in vec]}, 'VectorValues': [dict(zip('RGBA', v)) for v in vec.values()],
        'RuntimeEntries[2]': {'ParameterInfos': [{'Name': k} for k in tex]}, 'TextureValues': [{'ObjectPath': p + '.x'} for p in tex.values()]}}}
def mi_(pkg, parent, scal=(), vec=(), tex=()):
    pv = lambda k, v: {'ParameterInfo': {'Name': k, 'Association': G_, 'Index': -1}, 'ParameterValue': v}
    return {'Package': pkg, 'Type': 'MaterialInstanceConstant', 'Properties': {'Parent': {'ObjectPath': parent + '.x'},
            'ScalarParameterValues': [pv(k, v) for k, v in scal], 'VectorParameterValues': [pv(k, dict(zip('RGBA', v))) for k, v in vec],
            'TextureParameterValues': [pv(k, {'ObjectPath': p + '.x'}) for k, p in tex]}}
TX = {k: '/Game/T/' + k.replace(' ', '') for k in sb.TEXPARAMS}
full = mp_({'BaseSSS': 0.0, 'EmissivePower': 0.0, 'SpecularContrast': 0.7}, {'BaseTint': (1, 1, 1, 1)}, dict(TX, **{'NC_E Mask': '/Game/T/T_Black_Linear'}))
lack = mp_({'EmissivePower': 0.0}, {'BaseTint': (1, 1, 1, 1)}, TX)   # no BaseSSS
objs = [{'Package': '/Game/M/MA_Full', 'Type': 'Material', 'Properties': full}, {'Package': '/Game/M/MA_Lack', 'Type': 'Material', 'Properties': lack},
        mi_('/Game/L/MI_Lily', '/Game/M/MA_Full', [('BaseSSS', 0.5), ('EdgeCutting', 0.0)], [('BaseTint', (1.1, 0.97, 0.8, 0))], [('MicroNormal', '/Game/T/skin_n')]),
        mi_('/Game/E/MI_Good', '/Game/M/MA_Full', [('BaseSSS', 0.2), ('EmissivePower', 3.0), ('SpecularContrast', 0.1)], [], [('BaseColor', '/Game/T/EVE_A')]),
        mi_('/Game/E/MI_Bad', '/Game/M/MA_Lack', [('EmissivePower', 1.0)], [], [('BaseColor', '/Game/T/EVE_A')])]
jd = tempfile.mkdtemp(); json.dump(objs, open(jd + '/o.json', 'w'))
bk2 = sb.Bake.__new__(sb.Bake); bk2.pak = sb.Pak([jd], jd); bk2.man = dict(skipped=[], mics={}, lua={}); bk2.fails = []
bk2.plan = dict(dest='/Game/Art/Character/SBO/Lily/Skin', mis=[dict(path=p, meshes=[['x.glb', 'skin']], plain=True) for p in ('/Game/E/MI_Good', '/Game/E/MI_Bad')])
lv = sb.Pak.values(bk2.pak.get('/Game/L/MI_Lily'))
Gd2 = dict(master='/Game/M/MA_Full', vals=lv, tex={'MicroNormal': '/Game/T/skin_n'}, G=dict(mi='/Game/L/MI_Lily'), rows=[dict(name='Artemis')], profile='/Game/L/Profile')
bk2.G = {'lily': Gd2}; us = bk2.units()
assert [x['mi'] for x in bk2.man['skipped']] == ['/Game/E/MI_Bad'] and 'BaseSSS' in bk2.man['skipped'][0]['reason'], bk2.man['skipped']
u2 = next(iter(us.values())); assert [m['path'] for m in u2['mis']] == ['/Game/E/MI_Good'] and u2['mis'][0]['reset'] == {'SpecularContrast': 'S'}
bk2.mics(u2, {}, 'lily', Gd2, {'A': '/Game/S/T_A', ('N', TX['BaseNormal'], False): '/Game/S/T_N', ('ORSS', TX['ORSS Mask'], False): '/Game/S/T_ORSS',
                                ('NCE', '/Game/T/T_Black_Linear', True): None})
e2 = bk2.man['mics']['/Game/E/MI_Good']['lily']; names = sb.Pak.master_params(bk2.pak.get('/Game/M/MA_Full', 'Material'))
assert set(e2['scalars']) | set(e2['vectors']) | set(e2['textures']) <= set(names), e2
assert e2['scalars'] == {'BaseSSS': 0.5, 'SpecularContrast': 0.7} and e2['vectors'] == {'BaseTint': [1.1, 0.97, 0.8, 0]}, e2   # EdgeCutting dropped, EmissivePower inherited
assert e2['parent'] == '/Game/E/MI_Good' and e2['textures']['NC_E Mask'] == '/Game/T/T_Black_Linear' and e2['textures']['MicroNormal'] == '/Game/T/skin_n', e2
assert bk2.man['lua']['lily'] == {'/Game/E/MI_Good.MI_Good': '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_MI_Good.MI_SBO_lily_MI_Good'}
# her decision 4: meshes with a normal map of their own wear a MIC of their own, the same but its BaseNormal, keyed by
# mesh and EVE MI in the Lua map. Two meshes whose own maps came out equal (a TypeB copy) share it, named after the
# plain mesh; the plain key stays the shared MIC's. A mesh with no own map and a source the MI does not read get none.
gl2 = [f'/x/SB/Content/Art/Character/PC/CH_X/{n}.glb' for n in ('CH_X_TypeB', 'CH_X', 'CH_Y')]
o2 = dict(ms=[dict(glb=x, slot='skin') for x in gl2]); u2m = dict(u2, mis=[dict(u2['mis'][0], meshes=[[x, 'skin'] for x in gl2])])
bk2.man = dict(skipped=[], mics={}, lua={})
bk2.mics(u2m, o2, 'lily', Gd2, {'A': '/Game/S/T_A', ('N', TX['BaseNormal'], False): '/Game/S/T_N', ('ORSS', TX['ORSS Mask'], False): '/Game/S/T_ORSS',
                                 ('NCE', '/Game/T/T_Black_Linear', True): None},
         {(TX['BaseNormal'], 0): '/Game/S/T_N_CH_X', (TX['BaseNormal'], 1): '/Game/S/T_N_CH_X', ('/Game/T/Other_N', 2): '/Game/S/T_N_CH_Y'})
per2 = bk2.man['mics']['/Game/E/MI_Good']; assert sorted(per2) == ['lily', 'lily|CH_X'], sorted(per2)
eo2 = per2['lily|CH_X']; mic2 = '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_MI_Good_CH_X'
assert eo2['mic'] == mic2 and eo2['object'] == mic2 + '.MI_SBO_lily_MI_Good_CH_X' and eo2['parent'] == '/Game/E/MI_Good', eo2
assert eo2['textures'] == dict(per2['lily']['textures'], BaseNormal='/Game/S/T_N_CH_X') and per2['lily']['textures']['BaseNormal'] == '/Game/S/T_N', eo2
assert {k: v for k, v in eo2.items() if k not in ('mic', 'object', 'textures', 'meshes')} == {k: v for k, v in per2['lily'].items() if k not in ('mic', 'object', 'textures')}
mo2 = ['/Game/Art/Character/PC/CH_X/CH_X.CH_X', '/Game/Art/Character/PC/CH_X/CH_X_TypeB.CH_X_TypeB']; assert eo2['meshes'] == mo2, eo2['meshes']
assert bk2.man['lua']['lily'] == {'/Game/E/MI_Good.MI_Good': per2['lily']['object'], mo2[0] + '|/Game/E/MI_Good.MI_Good': eo2['object'],
                                  mo2[1] + '|/Game/E/MI_Good.MI_Good': eo2['object']}, bk2.man['lua']['lily']

# 17b. the other skin masters take her values in their own names. MA_HumanSkin_Ver01: her normal map in BakedNormal, her
# NC_E in DMSE, FlattenNormal 0, the stocking mask kept. MA_Skin_NPC: Specular and SSS_Intensity as the suit's value
# times her value over EVE's plain skin's, her ORSS alpha at the suit's level. MA_Skin_Masking: no ORSS or NC_E, its
# pore tiling kept. A name such an MI sets that the table does not cover fails the run.
import os
from PIL import Image
def tx_(p):
    return {'Package': p, 'Type': 'Texture2D', 'SizeX': 4, 'SizeY': 4, 'PixelFormat': 'PF_DXT5', 'Mips': [{}], 'Properties': {'SRGB': False}}
TE = {k: '/Game/T/EVE_' + k.replace(' ', '') for k in sb.TEXPARAMS}
objs = [{'Package': '/Game/M/MA_Skin_EVE', 'Type': 'Material', 'Properties': mp_(
            {'BaseSSS': 1.0, 'BaseSpecularValue': 0.4, 'GlobalRoughness': 0.5, 'EdgeSSS': 1.0}, {'BaseTint': (1, 1, 1, 0)}, dict(TE, **{'NC_E Mask': '/Game/T/T_Black_Linear'}))},
        {'Package': '/Game/M/MA_HumanSkin_Ver01', 'Type': 'Material', 'Properties': mp_(
            {'BaseSSS': 1.0, 'BaseSpecularValue': 0.4, 'GlobalRoughness': 0.5, 'EdgeSSS': 1.0, 'FlattenNormal': 0.0, 'ML_STK_StockingPower': 1.0, 'SpecularContrast': 0.0},
            {'BaseTint': (1, 1, 1, 0)}, {'BaseColor': '/Game/T/Gray', 'BakedNormal': '/Game/T/Flat_N', 'DMSE': '/Game/T/T_Black_Linear',
                                         'MaskTexture': '/Game/T/T_Black_Linear', 'MicroNormal': '/Game/T/Micro', 'ORSS Mask': '/Game/T/T_Black_Linear'})},
        {'Package': '/Game/M/MA_Skin_NPC', 'Type': 'Material', 'Properties': mp_(
            {'GlobalRoughness': 0.5, 'Specular': 0.43, 'SSS_Intensity': 1.0, 'DirtOffset': 0.0}, {'BaseTint': (1, 1, 1, 0)}, TE)},
        {'Package': '/Game/M/MA_Skin_Masking', 'Type': 'Material', 'Properties': mp_(
            {'BaseSSS': 1.0, 'BaseSpecularValue': 0.4, 'EdgeSSS': 1.0, 'PoreTilling': 1.0}, {'BaseTint': (1, 1, 1, 0)},
            {'BaseColor': '/Game/T/Gray', 'BaseNormal': '/Game/T/Flat_N', 'MicroNormal': '/Game/T/Micro', 'Mask': '/Game/T/T_Black_Linear',
             'Specular': '/Game/T/S', 'BaseRoughness': '/Game/T/C'})},
        mi_('/Game/L/MI_Lily', '/Game/M/MA_Skin_EVE', [('BaseSSS', 0.5), ('BaseSpecularValue', 1.0), ('GlobalRoughness', 0.87), ('EdgeSSS', 0.7)],
            [('BaseTint', (1.1, 0.97, 0.8, 0))], [('MicroNormal', '/Game/T/skin_n')]),
        mi_('/Game/E/MI_Ref', '/Game/M/MA_Skin_EVE', [('BaseSSS', 1.04), ('BaseSpecularValue', 0.8)], [], [('BaseColor', '/Game/T/Ref_A'), ('ORSS Mask', '/Game/T/Ref_ORSS')]),
        mi_('/Game/E/MI_47', '/Game/M/MA_HumanSkin_Ver01', [('BaseSSS', 1.07), ('FlattenNormal', 0.56), ('ML_STK_StockingPower', 0.8)], [],
            [('BaseColor', '/Game/T/47_A'), ('BakedNormal', '/Game/T/47_N'), ('DMSE', '/Game/T/Mask01'), ('MaskTexture', '/Game/T/47_STK'), ('ORSS Mask', '/Game/T/47_ORSS')]),
        mi_('/Game/E/MI_47x', '/Game/M/MA_HumanSkin_Ver01', [('SpecularContrast', 0.3)], [], [('BaseColor', '/Game/T/47x_A')]),
        mi_('/Game/E/MI_27', '/Game/M/MA_Skin_NPC', [('Specular', 1.2), ('GlobalRoughness', 0.92)], [], [('BaseColor', '/Game/T/27_A'), ('ORSS Mask', '/Game/T/27_ORSS')]),
        mi_('/Game/E/MI_Inner', '/Game/M/MA_Skin_Masking', [('PoreTilling', 0.0), ('BaseSpecularValue', 0.78)], [],
            [('BaseColor', '/Game/T/Inner_A'), ('Mask', '/Game/T/ORM'), ('Specular', '/Game/T/ORM'), ('BaseRoughness', '/Game/T/ORM')]),
        tx_('/Game/T/Ref_ORSS')]
jd = tempfile.mkdtemp(); json.dump(objs, open(jd + '/o.json', 'w'))
os.makedirs(jd + '/SB/Content/T'); ra = np.full((4, 4, 4), 200, np.uint8); ra[..., 3] = 102; Image.fromarray(ra, 'RGBA').save(jd + '/SB/Content/T/Ref_ORSS.png')
bk4 = sb.Bake.__new__(sb.Bake); bk4.pak = sb.Pak([jd], jd); bk4.man = dict(skipped=[], mics={}, lua={}); bk4.fails = []
bk4.plan = dict(dest='/Game/S', eve_ref=dict(glb='ref.glb', slot='Skin'), mis=[dict(path='/Game/E/' + n, meshes=[[n + '.glb', 'skin']], plain=False)
                                                                            for n in ('MI_47', 'MI_47x', 'MI_27', 'MI_Inner')] + [dict(path='/Game/E/MI_Ref', meshes=[['ref.glb', 'Skin']], plain=True)])
Gd4 = dict(master='/Game/M/MA_Skin_EVE', vals=sb.Pak.values(bk4.pak.get('/Game/L/MI_Lily')), tex={'MicroNormal': '/Game/T/skin_n'}, G=dict(mi='/Game/L/MI_Lily'),
           rows=[dict(name='Artemis')], profile='/Game/L/Profile')
bk4.G = {'lily': Gd4}; us4 = bk4.units()
assert [x['mi'] for x in bk4.man['skipped']] == ['/Game/E/MI_47x'] and len(bk4.fails) == 1 and 'SpecularContrast' in bk4.fails[0], (bk4.man['skipped'], bk4.fails)
mis4 = {m['path'].rsplit('/', 1)[1]: (u, m) for u in us4.values() for m in u['mis']}
assert mis4['MI_47'][1]['tex'] == {'BaseColor': '/Game/T/47_A', 'BaseNormal': '/Game/T/47_N', 'MicroNormal': '/Game/T/Micro', 'NC_E Mask': '/Game/T/Mask01',
                                   'ORSS Mask': '/Game/T/47_ORSS'}, mis4['MI_47'][1]['tex']
assert set(mis4['MI_Inner'][1]['tex']) == {'BaseColor', 'BaseNormal', 'MicroNormal'}, mis4['MI_Inner'][1]['tex']
class TO(dict):   # every baked map named after its role and source
    def __missing__(s, k): return '/Game/S/T_' + '_'.join(str(x) for x in k)
for n, (u4, m4) in mis4.items():
    if n != 'MI_Ref': bk4.mics(dict(u4, mis=[m4]), {}, 'lily', Gd4, TO(A='/Game/S/T_A'))
e47, e27, ein = (bk4.man['mics']['/Game/E/' + n]['lily'] for n in ('MI_47', 'MI_27', 'MI_Inner'))
for n, e in (('MA_HumanSkin_Ver01', e47), ('MA_Skin_NPC', e27), ('MA_Skin_Masking', ein)):
    assert set(e['scalars']) | set(e['vectors']) | set(e['textures']) <= set(sb.Pak.master_params(bk4.pak.get('/Game/M/' + n, 'Material'))), (n, e)
assert e47['textures'] == {'BaseColor': '/Game/S/T_A', 'BakedNormal': '/Game/S/T_N_/Game/T/47_N_False', 'ORSS Mask': '/Game/S/T_ORSS_/Game/T/47_ORSS_False',
                           'MicroNormal': '/Game/T/skin_n', 'DMSE': '/Game/S/T_NCE_/Game/T/Mask01_False'}, e47['textures']   # MaskTexture: the suit's stockings
assert e47['scalars'] == {'BaseSSS': 0.5, 'BaseSpecularValue': 1.0, 'EdgeSSS': 0.7, 'FlattenNormal': 0.0, 'GlobalRoughness': 0.87}, e47['scalars']
assert e47['roles'] == {'BaseColor': 'BaseColor', 'BaseNormal': 'BakedNormal', 'MicroNormal': 'MicroNormal', 'NC_E Mask': 'DMSE', 'ORSS Mask': 'ORSS Mask'}
assert set(e27['scalars']) == {'GlobalRoughness', 'Specular', 'SSS_Intensity'} and abs(e27['scalars']['Specular'] - 1.2 * 1.0 / 0.8) < 1e-9 \
    and abs(e27['scalars']['SSS_Intensity'] - 1.0 * 0.5 / 1.04) < 1e-9 and 'roles' not in e27, e27
assert set(ein['textures']) == {'BaseColor', 'BaseNormal', 'MicroNormal'} and ein['scalars'] == {'BaseSSS': 0.5, 'BaseSpecularValue': 1.0, 'EdgeSSS': 0.7}, ein
# no NC_E map baked (a family without one): the MIC on MA_Skin_NPC sets what her material reads (MA_Skin_EVE's default),
# not MA_Skin_NPC's own default (in SB a mask of EVE's head)
bk4.mics(dict(mis4['MI_27'][0], mis=[mis4['MI_27'][1]]), {}, 'lily', Gd4, TO({'A': '/Game/S/T_A', ('NCE', TE['NC_E Mask'], False): None}))
assert bk4.man['mics']['/Game/E/MI_27']['lily']['textures']['NC_E Mask'] == '/Game/T/T_Black_Linear', bk4.man['mics']['/Game/E/MI_27']['lily']['textures']
bk4.eref = dict(m=dict(uv=np.array([[0.1, 0.1], [0.6, 0.6], [0.9, 0.3]])))
et = np.zeros((5, 4), np.float32); et[:, 3] = [0.2, 0.25, 0.21, 0.9, 0.22]
k27 = bk4.orss_scale(mis4['MI_27'][0], '/Game/T/27_ORSS', et); k47 = bk4.orss_scale(mis4['MI_47'][0], '/Game/T/47_ORSS', et)
assert abs(k27 - 0.22 / (102 / 255)) < 1e-6 and k47 == 1.0 and len(bk4.fails) == 1, (k27, k47, bk4.fails)

# 17c. that factor reaches the ORSS map bake_group() writes, the ring pins and the seam check: EVE's tube baked for one
# group whose band ring is the tube's top. Her ORSS alpha 0.8 times 0.5 is 0.4 on the map; the band's 0.6 times 0.5 is
# 0.3 at the ring; the seam check compares at that level (ORSS 0 off)
s5, t5, b5 = sb.correspond(L, EP, EN); ty5, tx5, tf5, tb5 = sb.raster(EUV, EF, SZ); n5 = len(ty5)
V5 = dict(PL=EP, NL=EN, TL=S.unit(np.stack([-EP[:, 1], EP[:, 0], np.zeros(len(EP))], 1)), w=np.ones(len(EP)), uv=EUV, mesh=np.zeros(len(EP), int), R=np.zeros(len(EP), int))
luv5, tst5, J5, _ = sb.texel_map(L, V5, EF, tf5, tb5, s5, t5, b5, 1, SZ, lambda X, NX: sb.correspond(L, X, NX))
o5 = dict(name='U', SZ=SZ, V=V5, F=EF, ty=ty5.astype(np.int32), tx=tx5.astype(np.int32), tf=tf5.astype(np.int32), tb=tb5, vst=s5, vt=t5, vb=b5,
          luv=luv5, J=J5, tst=tst5, wl=np.ones(n5, np.float32), fill=None, alpha=np.zeros(n5, np.float32), lily=np.tile(np.float32([0.4, 0.3, 0.25]), (n5, 1)),
          orss_l=np.tile(np.float32([0.5, 0.6, 0.7, 0.8]), (n5, 1)), eve_col=np.tile(np.float32([0.5, 0.35, 0.3]), (n5, 1)),
          tuv=np.stack([(tx5 + 0.5) / SZ, (ty5 + 0.5) / SZ], 1).astype(np.float32), ms=[dict(glb='x/e.glb', slot='skin')], orss_a={'/Game/T/E_ORSS': 0.5})
top5 = EP[np.isclose(EP[:, 2], 138.0)][:-1]; _, tt5, bb5 = sb.correspond(L, top5, S.unit(top5 * [1, 1, 0])); nr5 = len(top5)
row5 = dict(name='R', m=dict(uv=np.zeros((nr5, 2))), spots=[[i] for i in range(nr5)],
            tgv={i: dict(col=np.array([[0.4, 0.3, 0.25]]), orss=np.array([[0.5, 0.6, 0.7, 0.6]]), nce=np.zeros((1, 4)), sh=EN[np.isclose(EP[:, 2], 138.0)][i][None])
                 for i in range(nr5)})
her5 = np.ones((32, 32, 4), np.float32) * [0.5, 0.6, 0.7, 0.8]
Gd5 = dict(fam=dict(base=np.full((32, 32, 3), [0.4, 0.3, 0.25], np.float32), orss=her5, nce=None), ring=top5, off=np.zeros_like(top5),
           tgt=dict(p=L.at(tt5, bb5, L.P)), rows=[row5])
td5 = tempfile.mkdtemp()
for nm, v in (('E_A', [0.7, 0.6, 0.55, 1]), ('E_ORSS', [0.3, 0.4, 0.5, 0.2]), ('E_N', [0.5, 0.5, 1, 1])):
    sb.save_png(f'{td5}/{nm}.png', np.full((SZ, SZ, 4), v, np.float32))
class Pak5:
    def png(s, p): return f'{td5}/{p.rsplit("/", 1)[1]}.png'
    def texinfo(s, p): return dict(size=[SZ, SZ], format='PF_DXT1', mips=8, srgb=p.endswith('_A'), compression='TC_Default', lod_group='TEXTUREGROUP_World', lod_bias=0)
bk5 = sb.Bake.__new__(sb.Bake); bk5.pak = Pak5(); bk5.out = td5; bk5.fails = []; bk5.L = L; bk5.warp = None; bk5.ss = 1; bk5.face = None
bk5.dx_base = Gd5['fam']['base']; bk5.dx_orss = her5; bk5.G = {'lily': Gd5}; bk5.plan = dict(dest='/Game/S', eve_ref=dict(glb='ref.glb', slot='Skin'))
bk5.man = dict(textures={}, units={'U': {}}); bk5.mics = lambda *x: None
bk5.normal = lambda o, g, src, *x: (bk5.write(o, g, 'N', src, np.tile(np.float32([0.5, 0.5, 1.0]), (len(o['ty']), 1)), 8), {})
u5 = dict(base='/Game/T/E_A', meshes=[['x/e.glb', 'skin']], mis=[dict(path='/Game/E/MI_X', tex={'BaseColor': '/Game/T/E_A', 'BaseNormal': '/Game/T/E_N', 'ORSS Mask': '/Game/T/E_ORSS'},
                                         glow=False, meshes=[['x/e.glb', 'skin']], orss_a=True)])
to5 = bk5.bake_group(u5, o5, 'lily')
om5 = sb.image(bk5.man['textures'][to5[('ORSS', '/Game/T/E_ORSS', False)]]['file'], cache=False)
far5 = np.einsum('nk,nkd->nd', tb5, EP[EF[tf5]])[:, 2] < 130   # past the seam zone
assert np.abs(om5[ty5[far5], tx5[far5], 3] - 0.4).max() < 1.5 / 255, np.unique(np.round(om5[ty5[far5], tx5[far5], 3] * 255))
rv5, _ = bk5.ring_vertices(o5, top5); assert len(rv5) == nr5 + 1, len(rv5)
# a suit vertex a fraction of a mm off the band ring meets it all the same (CH_P_EVE_07's neck has two at 0.012 and
# 0.048 cm, 11 to 13 degrees off in skincheck.py, which pairs a seam's vertices within 0.05 cm): it is a ring vertex.
# One 0.3 cm off is not
Pr = np.r_[top5[:2], top5[2:3] + [0, 0, 0.012], top5[3:4] + [0.03, 0, 0.036], top5[4:5] + [0, 0, 0.3]]
rvr, spr_ = bk5.ring_vertices(dict(V=dict(PL=Pr)), top5); assert rvr.tolist() == [0, 1, 2, 3] and spr_.tolist() == [0, 1, 2, 3], (rvr, spr_)
# a unit's arrays (1 to 2 GB at 4096) go when its bake ends: the seam zone cached in the unit holds no reference back to
# it. A cycle kept V02_F1's alive into V02_F2's bake, which ran out of the 8 GB address space
import gc, weakref
class _Mark: pass
gc.disable(); oz = {k: v for k, v in o5.items() if k not in ('zones', 'orss_maps')}; oz['mark'] = _Mark(); wm = weakref.ref(oz['mark'])
bk5.zone(u5, oz, 'lily'); assert 'lily' in oz['zones']; del oz; kept = wm() is not None; gc.enable(); assert not kept, 'the seam zone keeps the unit alive'
# where her UV seam splits a spot (two band vertices at one place, her texture differing across it: 1.7 to 2.3 dE2000
# at CH_P_EVE_31's and 40's ring), the ring vertices there are pinned to the mean of both copies: the suit meets each
# within half her own step. The side of the match picked one copy, both copies of the suit took the same one
two5 = dict(row5, m=dict(uv=np.zeros((nr5 + 1, 2))), spots=[[0, nr5]] + [[i] for i in range(1, nr5)],
            tgv={**row5['tgv'], 0: dict(row5['tgv'][0], col=np.array([[0.4, 0.3, 0.25], [0.5, 0.4, 0.35]]), orss=np.array([[0.5, 0.6, 0.7, 0.6], [0.5, 0.6, 0.7, 0.2]]))})
bk5.G = {'lily': dict(Gd5, rows=[two5])}; Zt = bk5.zone(u5, {k: v for k, v in o5.items() if k not in ('zones', 'orss_maps')}, 'lily'); bk5.G = {'lily': Gd5}
s0 = Zt['rings'][1][Zt['ok']] == 0; c0, a0 = Zt['band_at']('col')[s0], Zt['band_at']('orss')[s0][:, 3]
assert s0.any() and np.allclose(c0, [0.45, 0.35, 0.3]) and np.allclose(a0, 0.4) and np.allclose(Zt['band_at']('col')[~s0], [0.4, 0.3, 0.25]), (c0, a0)
assert np.abs(sb.bilinear(om5, EUV[rv5])[:, 3] - 0.3).max() < 0.01, sb.bilinear(om5, EUV[rv5])[:, 3]
sm5 = bk5.man['units']['U']['groups']['lily']['seam']; assert list(sm5) == ['e MI_X R'] and sm5['e MI_X R']['orss_max'] < 0.01, sm5
assert bk5.fails == ['U lily: 1508 texels have no match and no fill'], bk5.fails   # her tube's band cut all around, no fill here

# 17d. her decision 4, the neck ring: a second suit on EVE's tube, the same skin and UVs, whose normals turn 12 degrees
# up within 4 cm of the ring (CH_P_EVE_11's neck). No texel serves both within 6.09 degrees. SB draws it 12 degrees off
# EVE's face there: it gets a normal map of its own, the shared one with its own ring turn and pins in the zone. Both
# suits end within 6.09 degrees, the check's only limit: SB's own seam no longer raises it. On the shared map the second
# suit would stay 12 degrees off; the old hold at its own seam less 0.25 left it at 6.16 under a limit of 12.
up6 = EP[:, 2] > 134.0; N6 = EN.copy(); N6[up6] = S.unit(np.cos(deg(12)) * EN[up6] + np.sin(deg(12)) * np.array([0, 0, 1.0])); n6 = len(EP)
V6 = {k: np.r_[v, v] for k, v in V5.items()}; V6['NL'] = np.r_[EN, N6]; V6['mesh'] = np.repeat([0, 1], n6)
gl6 = [f'x/SB/Content/A/{n}.glb' for n in ('e0', 'e1')]
o6 = dict(o5, V=V6, Fall=np.r_[EF, EF + n6], vst=np.r_[s5, s5], vt=np.r_[t5, t5], vb=np.r_[b5, b5], ms=[dict(glb=x, slot='skin') for x in gl6])
for k in ('owner', 'dil', 'zones', 'orss_maps'): o6.pop(k, None)   # o5's caches of its own bake
ring6 = EN[np.isclose(EP[:, 2], 138.0)][:-1]
Gd6 = dict(Gd5, tgt=dict(Gd5['tgt'], sh=ring6), rows=[dict(row5, tg=dict(sh=ring6))])
td6 = tempfile.mkdtemp()
for nm in ('E_A', 'E_ORSS', 'E_N'): shutil.copyfile(f'{td5}/{nm}.png', f'{td6}/{nm}.png')
bk6 = sb.Bake.__new__(sb.Bake); bk6.__dict__.update({k: v for k, v in bk5.__dict__.items() if k not in ('normal', '_sha')})
bk6.out = td6; bk6.fails = []; bk6.G = {'lily': Gd6}; bk6.man = dict(textures={}, units={'U': {}}); bk6.mics = lambda *x: None
bk6.face = dict(sh={i: ring6[i] for i in range(len(ring6))}, col={i: np.array([0.4, 0.3, 0.25]) for i in range(len(ring6))})   # EVE's face: suit e0's shading
u6 = dict(u5, meshes=[[x, 'skin'] for x in gl6], mis=[dict(u5['mis'][0], meshes=[[x, 'skin'] for x in gl6])])
to6 = bk6.bake_group(u6, o6, 'lily'); res6 = bk6.man['units']['U']['groups']['lily']; sm6 = res6['seam']
assert set(sm6) == {'e0 MI_X R', 'e1 MI_X R'} and all(x['deg_limit'] == sb.LIM['deg'] for x in sm6.values()), sm6
assert sm6['e1 MI_X R']['own_deg_max'] > 11.9 and all(x['deg_max'] < 1.0 for x in sm6.values()), {k: (x['deg_max'], x.get('own_deg_max')) for k, x in sm6.items()}
assert bk6.fails == ['U lily: 1508 texels have no match and no fill'], bk6.fails
gs6, go6 = to6[('N', '/Game/T/E_N', False)], res6['maps']['N_/Game/T/E_N_e1']; assert go6.endswith('T_SBO_lily_U_N_e1') and gs6 != go6, (gs6, go6)
ns6, no6 = (sb.image(bk6.man['textures'][x]['file'], cache=False) for x in (gs6, go6)); rv6, _ = bk6.ring_vertices(o6, Gd6['ring']); r1 = rv6[V6['mesh'][rv6] == 1]
on_shared = S.angle(sb.shading(V6['NL'][r1], V6['TL'][r1], V6['w'][r1], V6['uv'][r1], ns6), S.unit(V6['PL'][r1] * [1, 1, 0]))
assert on_shared.min() > 10, on_shared.min()   # one texel cannot serve both
zone6 = np.einsum('nk,nkd->nd', tb5, EP[EF[tf5]])[:, 2] < 134.0   # past the zone the two maps are one
assert np.array_equal(ns6[ty5[zone6], tx5[zone6]], no6[ty5[zone6], tx5[zone6]]) and not np.array_equal(ns6, no6)

# 17e. her decision of 2026-12-14: one ORSS per unit and source for every group. A second group on EVE's tube whose
# band and family ORSS alpha are 0.68 (the first group's 0.6 and 0.8): both groups' MICs take one map, named without a
# group, its manifest entry naming both. Its ring is pinned to the mean of the groups' targets (0.5 x 0.6 and 0.5 x
# 0.68: 0.32). Each group's ring error against it (0.02) is reported and puts the unit on the doubtful list. It fails
# nothing. Past the zone the groups' maps were one: the shared map keeps it (0.4)
her7 = np.ones((32, 32, 4), np.float32) * [0.5, 0.6, 0.7, 0.68]
row7 = dict(row5, name='R2', tgv={i: dict(x, orss=np.array([[0.5, 0.6, 0.7, 0.68]])) for i, x in row5['tgv'].items()})
td7 = tempfile.mkdtemp()
for nm in ('E_A', 'E_ORSS', 'E_N'): shutil.copyfile(f'{td5}/{nm}.png', f'{td7}/{nm}.png')
bk7 = sb.Bake.__new__(sb.Bake); bk7.__dict__.update({k: v for k, v in bk5.__dict__.items() if k not in ('normal', '_sha')})
bk7.out = td7; bk7.fails = []; bk7.G = {'lily': Gd5, 'two': dict(Gd5, fam=dict(Gd5['fam'], orss=her7), rows=[row7])}
bk7.man = dict(textures={}, units={'U': {}}); mic7 = {}; bk7.mics = lambda u, o, g, Gd, t, own=None: mic7.__setitem__(g, t)
bk7.normal = lambda o, g, src, *x: (bk7.write(o, g, 'N', src, np.tile(np.float32([0.5, 0.5, 1.0]), (len(o['ty']), 1)), 8), {})
o7 = {k: v for k, v in o5.items() if k not in ('owner', 'dil', 'zones', 'orss_maps')}
for g in bk7.G: bk7.bake_group(u5, o7, g)
bk7.orss_doubtful('U'); tag7 = ('ORSS', '/Game/T/E_ORSS', False)
orss7 = [gp for gp, r in bk7.man['textures'].items() if r['kind'] == 'ORSS']
assert len(orss7) == 1 and orss7[0] == '/Game/S/T_SBO_U_ORSS' and bk7.man['textures'][orss7[0]]['groups'] == ['lily', 'two'], \
    {gp: r['groups'] for gp, r in bk7.man['textures'].items()}
assert mic7['lily'][tag7] == mic7['two'][tag7] == orss7[0], mic7
om7 = sb.image(bk7.man['textures'][orss7[0]]['file'], cache=False)
assert np.abs(sb.bilinear(om7, EUV[rv5])[:, 3] - 0.32).max() < 0.01, sb.bilinear(om7, EUV[rv5])[:, 3]
assert np.abs(om7[ty5[far5], tx5[far5], 3] - 0.4).max() < 1.5 / 255, np.unique(np.round(om7[ty5[far5], tx5[far5], 3] * 255))
gr7 = bk7.man['units']['U']['groups']; e7 = {g: gr7[g]['orss_ring_max'] for g in bk7.G}
assert all(0.012 < x < 0.03 for x in e7.values()) and [list(gr7[g]['seam']) for g in bk7.G] == [['e MI_X R'], ['e MI_X R2']], e7
assert bk7.fails == [f'U {g}: 1508 texels have no match and no fill' for g in bk7.G], bk7.fails
assert bk7.man['doubtful'] == [dict(unit='U', check='shared ORSS against each group\'s band at the neck ring', limit=0.01, groups=e7)], bk7.man.get('doubtful')
bk5.orss_doubtful('U'); assert 'doubtful' not in bk5.man, bk5.man['doubtful']   # one group: its own map, no error

# 17f. NC_E: her family's mask alone (no glow on the MI, no texel of EVE's paint) is written at 1024 or the unit's size
# when smaller, not at EVE's size (2048 here); a glowing MI's (EVE's A) and a painted unit's keep EVE's 2048. The
# family's NC_E (B 0.03) reaches the map
td8 = tempfile.mkdtemp()
for nm in ('E_A', 'E_ORSS', 'E_N'): shutil.copyfile(f'{td5}/{nm}.png', f'{td8}/{nm}.png')
for nm in ('E_NCE', 'E_NCEG'): sb.save_png(f'{td8}/{nm}.png', np.full((SZ, SZ, 4), [0.6, 0.0, 0.1, 0.9], np.float32))
class Pak8(Pak5):
    def png(s, p): return f'{td8}/{p.rsplit("/", 1)[1]}.png'
    def texinfo(s, p): return dict(Pak5.texinfo(s, p), size=[2048, 2048] if 'NCE' in p else [SZ, SZ])
nce8 = np.zeros((32, 32, 4), np.float32); nce8[..., 2] = 0.03
Gd8 = dict(Gd5, fam=dict(Gd5['fam'], nce=nce8))
mi8 = [dict(u5['mis'][0], path='/Game/E/MI_' + k, tex=dict(u5['mis'][0]['tex'], **{'NC_E Mask': '/Game/T/E_NCE' + k[1:]}), glow=k == 'PG') for k in ('P', 'PG')]
u8 = dict(u5, mis=mi8)
def nce8_sizes(alpha):
    b = sb.Bake.__new__(sb.Bake); b.__dict__.update({k: v for k, v in bk5.__dict__.items() if k not in ('normal', '_sha')})
    b.pak = Pak8(); b.out = td8; b.fails = []; b.G = {'lily': Gd8}; b.man = dict(textures={}, units={'U': {}}); b.mics = lambda *x: None
    b.normal = lambda o, g, src, *x: (b.write(o, g, 'N', src, np.tile(np.float32([0.5, 0.5, 1.0]), (len(o['ty']), 1)), 8), {})
    o = dict({k: v for k, v in o5.items() if k not in ('owner', 'dil', 'zones', 'orss_maps')}, alpha=alpha)
    t = b.bake_group(u8, o, 'lily'); r = {k[2]: b.man['textures'][t[k]] for k in t if k[0] == 'NCE'}
    return {g: x['size'][0] for g, x in r.items()}, r
s8, r8 = nce8_sizes(np.zeros(n5, np.float32))
assert s8 == {False: SZ, True: 2048}, s8
m8 = sb.image(r8[False]['file'], cache=False); h8 = far5 & (tst5 > 0); assert np.abs(m8[ty5[h8], tx5[h8], 2] - 0.03).max() < 1.5 / 255
pa8 = np.zeros(n5, np.float32); pa8[np.nonzero(far5)[0][:200]] = 1.0   # a painted patch past the zone
s8p, _ = nce8_sizes(pa8); assert s8p == {False: 2048, True: 2048}, s8p
# at 1024 from a 2048 unit the islands keep their texels and are dilated by 16 texels at 1024 (as EVE's 4096 maps are at 4096)
o9 = dict(SZ=2048, name='D'); yy9, xx9 = np.meshgrid(np.arange(200, 280), np.arange(200, 280), indexing='ij'); o9['ty'], o9['tx'] = yy9.ravel(), xx9.ravel()
yb9, xb9 = np.meshgrid(np.arange(1200, 1280), np.arange(1200, 1280), indexing='ij')
o9['ty'], o9['tx'] = np.r_[o9['ty'], yb9.ravel()], np.r_[o9['tx'], xb9.ravel()]; v9 = np.r_[np.full((6400, 4), 0.2), np.full((6400, 4), 0.8)].astype(np.float32)
b9 = sb.Bake.__new__(sb.Bake); b9.pak = Pak8(); b9.out = td8; b9.fails = []; b9.plan = dict(dest='/Game/S'); b9.man = dict(textures={}, units={'D': dict(base='/Game/T/E_A')})
r9 = b9.man['textures'][b9.write(o9, 'lily', 'NCE', '/Game/T/E_NCE', v9, 8, size=min(sb.NCE_SIZE, 2048))]; m9 = sb.image(r9['file'], cache=False)
assert r9['size'] == [1024, 1024] and r9['mips'] == 11 and not b9.fails, (r9['size'], r9['mips'], b9.fails)
assert np.abs(m9[100:140, 100:140] - 0.2).max() < 1 / 255 and np.abs(m9[600:640, 600:640] - 0.8).max() < 1 / 255
assert np.abs(m9[84:156, 84:156] - 0.2).max() < 1 / 255 and np.abs(m9[584:656, 584:656] - 0.8).max() < 1 / 255   # 16 texels around each
# 17g. two family-only NC_E sources of one unit come out byte for byte the same at 1024 (V02_F1: Mask01 in
# TEXTUREGROUP_Project10, CH_P_EVE_50_BB_DCSE in World). Each keeps a map of its own with its source's LOD group. The
# same map with the same settings for a second group is still one map naming both groups
class Pak10(Pak8):
    def texinfo(s, p): return dict(Pak8.texinfo(s, p), lod_group='TEXTUREGROUP_Project10' if p.endswith('_NCE') else 'TEXTUREGROUP_World')
b10 = sb.Bake.__new__(sb.Bake); b10.pak = Pak10(); b10.out = tempfile.mkdtemp(); b10.fails = []; b10.plan = dict(dest='/Game/S'); b10.man = dict(textures={}, units={'D': dict(base='/Game/T/E_A')})
w10 = [b10.write(o9, g, 'NCE', src, v9, 8, multi=True, size=1024) for g, src in (('lily', '/Game/T/E_NCE'), ('lily', '/Game/T/E_NCEG'), ('two', '/Game/T/E_NCE'))]
t10 = b10.man['textures']; assert len(t10) == 2 and w10[0] != w10[1] and w10[2] == w10[0], w10
assert [t10[w]['lod_group'] for w in w10[:2]] == ['TEXTUREGROUP_Project10', 'TEXTUREGROUP_World'] and t10[w10[0]]['groups'] == ['lily', 'two'], t10
assert all(os.path.exists(t10[w]['file']) for w in w10[:2]) and not b10.fails, b10.fails

# 17h. bake_unit() writes a painted unit's paint map and its source map, both named in the manifest's unit. EVE's tube
# gets a mirrored copy (y to -y, the same UVs) of its triangles above 130 cm on the side y > 1 cm, laid after it in the
# same mesh. The copies keep EVE's turn (w = 1) and win their UV places. The log counts the kept twins on the unit's
# triangles before the cut to one per place: on the cut ones their indices ran out (the IndexError on V02_F1). The
# steps from the feet on are stood in for.
c17 = EP[EF].mean(1); k17 = np.nonzero((c17[:, 2] > 130) & (c17[:, 1] > 1))[0]; vk17 = np.unique(EF[k17]); m17 = np.full(len(EP), -1); m17[vk17] = len(EP) + np.arange(len(vk17))
P17, N17, uv17, F17 = np.r_[EP, EP[vk17] * [1, -1, 1]], np.r_[EN, EN[vk17] * [1, -1, 1]], np.r_[EUV, EUV[vk17]], np.r_[EF, m17[EF[k17]]]
td17 = tempfile.mkdtemp(); glb17 = os.path.join(td17, 'e.glb'); open(glb17, 'w').close(); got17 = {}
b17 = sb.Bake.__new__(sb.Bake); b17.L = L; b17.pak = Pak5(); b17.warp = None; b17.ss = 1; b17.cache = {}; b17.WL = None; b17.fill = 'eve'; b17.out = td17
b17.WSIGN = -np.sign(sb.winding_w(EP, EN, EUV, EF)[0].mean())   # EVE's tube turns w = -1, its mirrored copies w = 1
b17.plan = dict(dest='/Game/S', eve_ref=dict(glb=glb17, slot='skin')); b17.man = dict(units={}, textures={})
b17.G = {'lily': dict(ring=np.array([[5, 0, 300], [0, 5, 300], [-5, 0, 300.0]]), G=dict(mi='/G/MI_F'))}   # no seam zone on the tube
b17.feet_texels = lambda V, F, Fall, tf, tb, vst, *a: (vst.copy(), np.zeros((len(vst), 2)), {}, 0, np.full(len(tf), -1))
def faded17(V, F, Fall, ty, tx, tf, tst, *a): got17.update(ty=ty, tx=tx, tst=tst); return np.zeros((len(ty), 3), np.float32), np.zeros((len(ty), 4), np.float32)
b17.faded_maps = faded17; b17.holes = lambda *a: (np.ones(a[-1], np.float32), None, None); b17.bake_group = lambda u, out, g: {}
b17.paint = lambda u, V, F, tf, tb, ty, tx, SZ, eve_col: (tx % 2).astype(np.float32)
real17 = sb.glb_slots, sb.land, sb.regions; n17 = len(sb.LOG)
sb.glb_slots = lambda p, sl: dict(P=P17, N=N17, uv=uv17, F=F17, names=np.full((len(P17), 1), 'Bip001-Spine'), w=np.ones((len(P17), 1)))
sb.land = lambda m, WL: (m['P'], m['N'], S.unit(np.stack([-m['P'][:, 1], m['P'][:, 0], np.zeros(len(m['P']))], 1)), {})
sb.regions = lambda P, *a: np.zeros(len(P), int)
try: b17.bake_unit(dict(name='U', base='/Game/T/E_A', meshes=[[glb17, 'skin']], mis=[dict(path='/Game/E/MI_X')], plain=False))
finally: sb.glb_slots, sb.land, sb.regions = real17
u17 = b17.man['units']['U']; ty17, tx17 = got17['ty'], got17['tx']
pm17, sm17 = (np.round(sb.image(u17[k + '_map'], cache=False)[..., 0] * 255) for k in ('paint', 'source'))
assert (pm17[ty17, tx17] == 255 * (tx17 % 2)).all() and (sm17[ty17, tx17] == got17['tst']).all() and (got17['tst'] == 1).any(), u17
tw17 = f"   {len(k17)} triangles share a UV place with a triangle of their own mesh 1 cm or more away"
assert any(l.startswith(tw17) and l.endswith(f"y < 0 for {len(k17)}, y >= 0 for 0; its UV keeps EVE's turn (w = 1) for {len(k17)}") for l in sb.LOG[n17:]), sb.LOG[n17:]

# 18. a base colour whose EVE texture is DXT5 keeps EVE's alpha texel for texel (a masked suit's skin cut) and is cooked
# DXT5; one whose EVE texture is DXT1 stays RGB and DXT1. No map takes its EVE texture's LOD bias (the inner suit's
# hands and CH_P_EVE_19 have 1): it is written at the size SB cooks to. source_settings keeps EVE's bias
from PIL import Image
td = tempfile.mkdtemp(); ea = np.full((8, 8, 4), 90, np.uint8); ea[..., 3] = 255; ea[2:5, 3:6, 3] = 40
Image.fromarray(ea, 'RGBA').save(td + '/eve.png')
class Pak3:
    def texinfo(s, p): return dict(size=[8, 8], format='PF_DXT5' if 'Cut' in p else 'PF_DXT1', mips=4, srgb=True, compression='TC_Default',
                                   lod_group='TEXTUREGROUP_Character', lod_bias=int('Cut' in p))
    def png(s, p): return td + '/eve.png'
bk3 = sb.Bake.__new__(sb.Bake); bk3.pak = Pak3(); bk3.out = td; bk3.fails = []; bk3.plan = dict(dest='/Game/S'); bk3.man = dict(textures={}, units={})
val = np.random.default_rng(3).random((8, 8, 3)).astype(np.float32); o3 = dict(SZ=8, name='U')
for src, fmt in (('/Game/E/T_Cut_A', 'PF_DXT5'), ('/Game/E/T_Plain_A', 'PF_DXT1')):
    o3['name'] = src.rsplit('/', 1)[1]; gp = bk3.write(o3, 'lily', 'A', src, val, 8, srgb_tex=True, full=True); rec = bk3.man['textures'][gp]
    got = np.asarray(Image.open(rec['file'])); assert rec['format'] == fmt and not bk3.fails, (rec['format'], bk3.fails)
    assert 'lod_bias' not in rec and rec['source_settings']['lod_bias'] == (fmt == 'PF_DXT5'), rec
    assert np.array_equal(got[..., :3], np.round(val * 255).astype(np.uint8)), src
    assert (got.shape[2] == 4 and np.array_equal(got[..., 3], ea[..., 3])) if fmt == 'PF_DXT5' else got.shape[2] == 3, (src, got.shape)
jd3 = tempfile.mkdtemp(); json.dump([dict(tx_('/Game/T/Biased'), Properties={'LODBias': 1}), tx_('/Game/T/Plain')], open(jd3 + '/t.json', 'w'))
assert [sb.Pak([jd3], jd3).texinfo('/Game/T/' + n)['lod_bias'] for n in ('Biased', 'Plain')] == [1, 0]

# 19. the anchor: a source on her layout landed 0.7 cm off her rows. Its vertices on her rows' UV take her point there,
# the ones past her rows' edge move by the pinned offsets, faded out over 6 cm, the ones farther stay
def sheet(xs, ys, z):
    """A grid sheet at height z, UV = x / 20, y / 20."""
    P = np.array([[x, y, z] for x in xs for y in ys]); m = len(ys); i = np.arange((len(xs) - 1) * m).reshape(len(xs) - 1, m)[:, :-1].ravel()
    return P, np.tile([0, 0, 1.0], (len(P), 1)), P[:, :2] / 20, np.r_[np.c_[i, i + m, i + m + 1], np.c_[i, i + m + 1, i + 1]]
Hh = sheet(np.arange(0, 10.01, 0.5), np.arange(0, 10.01, 0.5), 0.0)   # her rows: x and y from 0 to 10 cm
Ps, Ns, uvs, Fs = sheet(np.arange(0.25, 20, 0.5), np.arange(0.25, 10, 0.5), 0.7)
PA, pinned, on_rows = sb.anchor(Ps, uvs, Hh[0], Hh[2], Hh[3])
x_ = Ps[:, 0]
assert (pinned == (x_ < 10)).all(), 'pinned vertices are not the ones on her rows\' UV'
assert np.abs(PA[pinned] - Ps[pinned] * [1, 1, 0]).max() < 1e-9, 'a pinned vertex is off her point at its UV'
assert np.abs(PA[x_ > 16] - Ps[x_ > 16]).max() < 1e-9, 'a vertex over 6 cm past her rows moved'
assert np.abs(PA[np.isclose(x_, 10.25), 2] - 0.7 * (1 - sb.smooth(1 - 0.5 / 6))).max() < 1e-6, PA[np.isclose(x_, 10.25), 2]
assert (on_rows(uvs[Fs].mean(1)) == (Ps[Fs][:, :, 0].mean(1) < 10)).all(), 'off her rows\' UV misread'

# 19b. Bake._extra: of an extra source's triangles off her rows' UV only the pelvis and buttocks (EXTRA_REGIONS) join her
# surface, anchored (an arm there does not: her right forearm keeps its mirror twin). A triangle over her paint darker
# than L* 30 (her crotch) does not join either. Her rows' hole fan stays (a cell cut out past the source's reach); the
# gap the dark triangles leave gets no fan.
bx = sb.Bake.__new__(sb.Bake); bx.plan = dict(lily=dict(extra=[dict(glb='/x/kaya.glb', slot='Skin', feet=True)])); bx.WL = {}; bx.fails = []
H2 = sheet(np.arange(0, 10.01, 0.5), np.arange(0, 12.01, 0.5), 0.0); cut = np.abs(H2[0][H2[3]][:, :, :2].mean(1) - [2.25, 11.25]).max(1) < 0.25
bx.L = sb.Surface(H2[0], H2[1], H2[2], H2[3][~cut], holes=sb.HOLE_CM); assert cut.sum() == 2 and bx.L.patched == 1, bx.L.patched; nrows = bx.L.nF0
cu = (np.arange(256) + 0.5) / 256; box = lambda u, v: (u > 0.6125) & (u < 0.6625) & (v > 0.2125) & (v < 0.2625)   # 2 x 2 grid cells of the source
bx.dx_base = np.full((256, 256, 3), 0.4, np.float32); bx.dx_base[box(cu[None, :], cu[:, None])] = 0.002
names_ = np.array([['b'] * 4] * len(Ps)); w_ = np.tile([1.0, 0, 0, 0], (len(Ps), 1))
saved = sb.glb_slots, sb.land, sb.regions
sb.glb_slots = lambda p, sl: dict(P=Ps, N=Ns, T=Ns, uv=uvs, F=Fs, names=names_, w=w_, W={}, loc={}) if sl == {'skin'} else None
sb.land = lambda m, WL: (m['P'], m['N'], m['T'], {})
sb.regions = lambda P, n, w, W: np.where(P[:, 0] < 15, 'thigh', 'forearm')
try: bx._extra()
finally: sb.glb_slots, sb.land, sb.regions = saved
new = bx.L.F[nrows:bx.L.nF0]; cuv = uvs[Fs].mean(1)
assert bx.L.patched == 1 and len(bx.L.F) - bx.L.nF0 == 4 and np.abs(bx.L.P[bx.L.F[bx.L.nF0:]][:, :, :2].mean((0, 1)) - [2.25, 11.25]).max() < 1e-9, 'hole fans: her rows\' one only'
want = (Ps[Fs][:, :, 0].mean(1) >= 10) & (Ps[Fs][:, :, 0].max(1) < 15) & ~box(cuv[:, 0], cuv[:, 1]); assert box(cuv[:, 0], cuv[:, 1]).sum() == 8
assert len(new) == want.sum() and np.abs(bx.L.P[new] - PA[Fs[want]]).max() < 1e-9, 'extra skin: not the pelvis triangles off her rows, anchored'
assert bx.foot is not None and np.abs(bx.foot['P'] - PA).max() < 1e-9 and not bx.fails, 'the source with feet is not kept, anchored, for the foot pose'
# a match on the extra skin reaches 4 cm as on her rows (her buttocks and lower back take her texels from 3 to 4 cm away)
up_ = np.array([0, 0, 1.0]); zx = bx.L.closest(np.array([[11.25, 7.25, 0.0]]), None, side=False)
sx = bx.L.at(zx[1], zx[2], bx.L.P)[0]; assert bx.L.frow[zx[1][0]] == 10, 'the probe spot is not on the extra skin'
s_e, _, _ = sb.correspond(bx.L, np.array([sx + [0, 0, 2.9], sx + [0, 0, 3.6]]), np.tile(up_, (2, 1)))
s_r, _, _ = sb.correspond(bx.L, np.array([[5.25, 5.25, 3.5]]), up_[None])
assert list(s_e) == [1, 1] and s_r[0] == 1, (s_e, s_r)

# 19c. a match on an extra source's skin follows its vertex normals. The source is coarse: an octagon prism (radius 5,
# radial vertex normals, 45 degree folds) 15 cm off the mid plane. EVE's skin 3.2 to 3.6 cm off it, on its side and on
# the other (by the mirror twin). The closest points pile up on the folds (her texels stretch into streaks). Along the
# normals each point keeps its angle round the prism. A point the normals do not settle (a fold with hard normals)
# keeps its closest point.
Pq, Nq, uvq, Fq = tube(8, 100, 120, 5, lambda a, z: (0.1 + 0.8 * a / (2 * np.pi), 0.1 + 0.04 * (z - 100)))
Lq = sb.Surface(Pq + [0, 15, 0], Nq, uvq, Fq, rows=np.full(len(Fq), 10))
th = np.radians(np.linspace(30, 150, 241)); Xq = np.c_[8.2 * np.cos(th), 15 + 8.2 * np.sin(th), np.full(len(th), 110.0)]; NXq = np.c_[np.cos(th), np.sin(th), 0 * th]
for sign_, want_st in ((1, 1), (-1, 2)):
    sq, tq, bq = sb.correspond(Lq, Xq * [1, sign_, 1], NXq * [1, sign_, 1]); Qq = Lq.at(tq, bq, Lq.P) - [0, 15, 0]
    err = np.abs(np.degrees(np.arctan2(Qq[:, 1], Qq[:, 0]) - th))
    assert (sq == want_st).all() and err.max() < 0.2, (want_st, np.unique(sq), err.max())
dq, tq0, bq0 = Lq.closest(Xq, NXq); Qq0 = Lq.at(tq0, bq0, Lq.P) - [0, 15, 0]
assert np.abs(np.degrees(np.arctan2(Qq0[:, 1], Qq0[:, 0]) - th)).max() > 5, 'the closest points do not pile up: the test cannot fail'
Ph = np.array([[0, 0, 0], [4, 0, 0], [0, 4, 0], [4, 4, 0], [0, 0, 0], [0, 4, 0], [-3, 0, -3], [-3, 4, -3.0]]) + [0, 10, 0]
Nh = np.array([[0, 0, 1.0]] * 4 + [S.unit(np.array([-1, 0, 1.0]))] * 4); Fh = np.array([[0, 1, 3], [0, 3, 2], [4, 5, 7], [4, 7, 6]])
Lh = sb.Surface(Ph, Nh, Ph[:, :2] / 10, Fh, rows=np.full(4, 10)); xh = np.array([[-0.8, 12.0, 2.0]]); nh = S.unit(np.array([[-0.3, 0, 1.0]]))
sh, th_, bh = sb.correspond(Lh, xh, nh); dh, th0, bh0 = Lh.closest(xh, nh)
assert sh[0] == 1 and th_[0] == th0[0] and np.abs(bh - bh0).max() < 1e-12, (sh, th_, th0, bh, bh0)
# nor does a point whose normal line falls past the skin's edge: the steps stop at the edge, the closest point stays
Pk = np.array([[x, y, 0.0] for x in (0, 2, 4) for y in (10, 14)]); Fk = np.array([[0, 2, 3], [0, 3, 1], [2, 4, 5], [2, 5, 3]])
Lk = sb.Surface(Pk, np.tile(S.unit(np.array([0.5, 0, 0.87])), (6, 1)), Pk[:, :2] / 10, Fk, rows=np.full(4, 10)); xk = np.array([[0.5, 12.0, 3.0]])
sk, tk, bk_ = sb.correspond(Lk, xk, np.array([[0, 0, 1.0]])); qk = Lk.at(tk, bk_, Lk.P)
assert sk[0] == 1 and np.abs(qk - [0.5, 12, 0]).max() < 1e-9, (sk, qk)
# her rows' skin within 4 cm of the extra skin follows the normals too: where the two meet they fold. Her rows: a fine
# sheet to x = 0, the extra skin a coarse one bent down 45 degrees from there (on her rows' edge, normals half way).
# EVE's skin 3 cm above the fold: the closest points pile up on her rows' last edge, along the normals they spread.
xs_ = np.arange(0, 4.01, 0.25); Pj = np.array([[x, y, 0.0] for x in xs_ for y in (0, 4.0)]); Fj = []
for i in range(len(xs_) - 1): Fj += [[2 * i, 2 * i + 2, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 1]]
Nj = np.tile([0, 0, 1.0], (len(Pj), 1)); Nj[:2] = S.unit(np.array([-0.38, 0, 0.92])); n0 = len(Pj)
Pj = np.r_[Pj, [[0, 0, 0], [0, 4, 0], [-3, 0, -3], [-3, 4, -3.0]]]; Nj = np.r_[Nj, [S.unit(np.array([-0.38, 0, 0.92]))] * 2 + [S.unit(np.array([-1, 0, 1.0]))] * 2]
Fj = np.r_[Fj, [[n0, n0 + 2, n0 + 3], [n0, n0 + 3, n0 + 1]]]; Lj = sb.Surface(Pj + [0, 10, 0], Nj, Pj[:, :2] / 10 + [0.5, 0], Fj, rows=np.r_[np.zeros(len(Fj) - 2, int), 10, 10])
xj = np.c_[np.linspace(-1.5, 1.5, 61), np.full(61, 12.0), np.full(61, 3.0)]; nj = np.tile(S.unit(np.array([-0.2, 0, 1.0])), (61, 1))
sj, tj, bj = sb.correspond(Lj, xj, nj); qj = Lj.at(tj, bj, Lj.P)
_, tj0, bj0 = Lj.closest(xj, nj); qj0 = Lj.at(tj0, bj0, Lj.P); gap = lambda q: np.diff(np.where(q[:, 0] < 0, q[:, 0] * np.sqrt(2), q[:, 0]))   # steps along the skin
assert (sj == 1).all() and gap(qj).min() > 0.002, (np.unique(sj), gap(qj).min())
assert gap(qj0).min() < 1e-6, 'the closest points do not pile up on her rows\' edge: the test cannot fail'

# 19d. her rows' triangles with a corner within 4 cm of the extra skin's vertices follow the normals (her buttocks and
# lower back take her texels from 3 to 4 cm away), the others do not. Her rows: x 0 to 10 cm, the extra skin x 10 to 12
Hr = sheet(np.arange(0, 10.01, 0.5), np.arange(0, 2.01, 0.5), 0.0); Xr = sheet(np.arange(10, 12.01, 0.5), np.arange(0, 2.01, 0.5), 0.0); nr = len(Hr[3])
Ln = sb.Surface(np.r_[Hr[0], Xr[0]], np.r_[Hr[1], Xr[1]], np.r_[Hr[2], Xr[2] + [0, 0.5]], np.r_[Hr[3], Xr[3] + len(Hr[0])], rows=np.r_[np.zeros(nr, int), np.full(len(Xr[3]), 10)])
fw = sb.follows_normals(Ln); cx = Ln.P[Ln.F[:nr]][:, :, 0].max(1)
assert fw[nr:].all() and (fw[:nr] == (cx > 6.0 + 1e-9)).all(), sorted(set(cx[fw[:nr]].tolist()))[:3]

# 20. the foot pose fit: a made-up flat foot (ankle cF, toe joint cT, the forefoot bent to one side, thin toes, a calf
# part that stays) posed by known numbers is found again from the landed foot
cF, cT = np.array([0, 0, 10.0]), np.array([10.0, 0, 2.0]); rng = np.random.default_rng(5); ax_, lat_, _ = sb.foot_axes(cF, cT)
s_ = rng.uniform(-0.3, 1.4, 500); ang = rng.uniform(0, 2 * np.pi, 500); rad = np.where(s_ < 0, 3.0, np.where(s_ <= 1, 3.0 - 1.5 * s_, 0.6))
Pf = cF + np.outer(s_, cT - cF) + np.outer(1.5 * s_ ** 2 + rad * np.cos(ang), lat_) + np.outer(0.4 * rad * np.sin(ang), np.cross(ax_, lat_))
Pf = np.r_[Pf, np.c_[rng.uniform(-2, 2, 100), rng.uniform(-2, 2, 100), rng.uniform(12, 18, 100)]]
wT_ = np.r_[sb.smooth((s_ - 0.95) / 0.1), np.zeros(100)]; wF_ = np.r_[np.where(s_ >= 0, 1.0, sb.smooth(1 + s_ / 0.3)), np.zeros(100)] - wT_
ptrue = (-12.5, 30.0, 1.1, 0.95, 7.5); Xf = sb.foot_pose(Pf, wF_, wT_, cF, cT, ptrue)
assert np.abs(Xf[-100:] - Pf[-100:]).max() < 1e-9, 'the pose moved skin without Foot or Toe0 weight'
pf, g0, g1 = sb.fit_foot(Pf, wF_, wT_, cF, cT, Xf, n=300)
assert g0 > 0.5 and g1 < 0.01 and np.abs(np.subtract(pf, ptrue)).max() < 0.01, (pf, ptrue, g0, g1)

# 21. the toe check and the toe move. The source foot: a sheet with 5 toe strips, each its own UV island, their bases
# welded to the sheet. EVE's foot: the same a little smaller and 0.05 cm above. Each EVE tip lands on its own toe island;
# toes shifted by one fail the check, so does a foot with 4 tips.
def foot_mesh(sx, sy, tx_, half, z):
    P, uv, F = [], [], []
    def grid(xs, ys, u0, v0):
        n0 = len(P); m = len(ys); P.extend([[x, y, z] for x in xs for y in ys]); uv.extend([[u0 + 0.01 * x, v0 + 0.01 * y] for x in xs for y in ys])
        i = np.arange((len(xs) - 1) * m).reshape(len(xs) - 1, m)[:, :-1].ravel() + n0; F.extend(np.r_[np.c_[i, i + m, i + m + 1], np.c_[i, i + m + 1, i + 1]].tolist())
    grid(sx, sy, 0.1, 0.1)
    for i in range(5): grid(tx_, np.array([2 * i - half, 2 * i, 2 * i + half]), 0.3 + 0.12 * i, 0.6)
    P = np.array(P); return P, np.tile([0, 0, 1.0], (len(P), 1)), np.array(uv), np.array(F)
Pt, Nt, uvt, Ft = foot_mesh(np.arange(-6, 0.01, 0.5), np.arange(-1.2, 9.21, 0.4), np.arange(0, 3.01, 0.25), 0.4, 0.0); Kt = sb.Surface(Pt, Nt, uvt, Ft)
Pe, Ne, _, Fe_ = foot_mesh(np.arange(-5.5, 0.01, 0.5), np.arange(-1, 9.01, 0.5), np.linspace(0, 2.95, 11), 0.35, 0.05)
cFt, latt = np.array([-10.0, 4.3, 5.0]), np.array([0, 1.0, 0]); toe_t = Pt[:, 0] > 0; toe_e = Pe[:, 0] > 0
tips = sb.toe_tips(Pt, Ft, toe_t, cFt, latt); etips = sb.toe_tips(Pe, Fe_, toe_e, cFt, latt)
assert len(tips) == 5 and np.allclose(Pt[tips][:, 0], 3) and np.allclose(Pt[tips][:, 1], [-0.4, 1.6, 3.6, 6.4, 8.4]), Pt[tips]
assert len(etips) == 5 and np.allclose(Pe[etips][:, 1], [-0.35, 1.65, 3.65, 6.35, 8.35]), Pe[etips]
fa_ = 0.5 * np.linalg.norm(np.cross(Pe[Fe_[:, 1]] - Pe[Fe_[:, 0]], Pe[Fe_[:, 2]] - Pe[Fe_[:, 0]]), axis=1); vae = np.zeros(len(Pe)); np.add.at(vae, Fe_.ravel(), np.repeat(fa_ / 3, 3))
good_ = sb.foot_check(Kt, tips, Pe, Ne, Fe_, ~toe_e, toe_e, vae, etips)
assert good_['ok'] and all(t['own_island'] and t['cm'] < 0.2 for t in good_['tips']) and good_['p95'] < 0.06 and good_['turned_toe'] == 0, good_
assert all(0.75 < r < 0.9 for r in good_['ratio']), good_['ratio']
shifted = sb.foot_check(Kt, tips, Pe, Ne, Fe_, ~toe_e, toe_e, vae, etips[1:] + etips[:1])
assert not shifted['ok'] and 'a toe tip off its own island' in shifted['why'], shifted
four = sb.foot_check(Kt, tips[:4], Pe, Ne, Fe_, ~toe_e, toe_e, vae, etips[:4])
assert not four['ok'] and four['why'][0].startswith('toe tips'), four
# the move: each toe island's tip goes onto EVE's, its base stays, the sheet's copies of its welded vertices go with it
islt = np.full(len(Pt), -1); islt[Kt.F.ravel()] = np.repeat(Kt.island, 3); cTt = np.array([0, 4.3, 0])
et_ = Pt[tips] + [0.6, 0.2, 0.3]; Pm = sb.move_toes(Pt, islt, tips, et_, cTt)
assert np.abs(Pm[tips] - et_).max() < 1e-9, 'a toe tip is not on EVE\'s'
pid_ = sb.weld(Pt); assert all(np.abs(Pm[pid_ == w] - Pm[pid_ == w][0]).max() < 1e-12 for w in np.unique(pid_)), 'the toe seam tore'
assert np.abs(Pm[Pt[:, 0] < -0.01] - Pt[Pt[:, 0] < -0.01]).max() < 1e-12, 'the move reached the foot past the toe seam'
# each other rule of the check fails a foot alone: EVE's toes 2.5 times their area, EVE's foot sheet 2.5 cm off the
# source's, the source's sheet ridged under EVE's (its closest points pile up on the ridges: the triangles there turn)
alone = lambda c, why: c['why'] == [why] and not c['ok']
c_ = sb.foot_check(Kt, tips, Pe, Ne, Fe_, ~toe_e, toe_e, vae * np.where(toe_e, 2.5, 1.0), etips); assert alone(c_, 'toe island area ratio'), c_
Pp = Pe.copy(); Pp[~toe_e, 2] += 2.5; c_ = sb.foot_check(Kt, tips, Pp, Ne, Fe_, ~toe_e, toe_e, vae, etips); assert alone(c_, 'match p95'), c_
Pr_ = Pt.copy(); Pr_[(Pt[:, 0] < -0.01) & np.isclose((Pt[:, 0] * 2) % 2, 1), 2] = 0.4; Kr = sb.Surface(Pr_, Nt, uvt, Ft)
Pf_, Nf_, _, Ff_ = foot_mesh(np.arange(-5.5, 0.01, 0.1), np.arange(-1, 9.01, 0.5), np.linspace(0, 2.95, 11), 0.35, 0.05); toe_f = Pf_[:, 0] > 0
Pf_[~toe_f, 2] = 0.6; fa_ = 0.5 * np.linalg.norm(np.cross(Pf_[Ff_[:, 1]] - Pf_[Ff_[:, 0]], Pf_[Ff_[:, 2]] - Pf_[Ff_[:, 0]]), axis=1)
vaf = np.zeros(len(Pf_)); np.add.at(vaf, Ff_.ravel(), np.repeat(fa_ / 3, 3)); etf = sb.toe_tips(Pf_, Ff_, toe_f, cFt, latt)
c_ = sb.foot_check(Kr, tips, Pf_, Nf_, Ff_, ~toe_f, toe_f, vaf, etf); assert alone(c_, 'turned triangles on the foot'), c_
# toe tips look 4 rings round: a dimple on a toe (a vertex farther from the ankle than the 1 ring round it) is no tip
Pd_ = Pt.copy(); Pd_[np.isclose(Pt[:, 0], 1.0) & np.isclose(Pt[:, 1], 4.0), 2] = -0.6
assert sb.toe_tips(Pd_, Ft, toe_t, cFt, latt) == tips, sb.toe_tips(Pd_, Ft, toe_t, cFt, latt)

# 22. Bake.feet keeps only the feet that pass the check (her decision 2: a failing foot keeps --fill eve). The source: a
# sheet under each of EVE's feet (Foot weights), the pose fit stood in by none, the check by one that fails the right foot.
bf = sb.Bake.__new__(sb.Bake); bf.WL = {f'Bip001-{s}-{b}': np.eye(4) for s in 'LR' for b in ('Foot', 'Toe0')}
for s, y in (('L', -10.0), ('R', 10.0)): bf.WL[f'Bip001-{s}-Foot'][:3, 3] = [0, y, 8]; bf.WL[f'Bip001-{s}-Toe0'][:3, 3] = [8, y, 2]
Ps1 = sheet(np.arange(0, 6.01, 1.0), np.arange(-2, 2.01, 1.0), 2.0); n1 = len(Ps1[0])
bf.foot = dict(P=np.r_[Ps1[0] + [0, -10, 0], Ps1[0] + [0, 10, 0]], N=np.r_[Ps1[1], Ps1[1]], uv=np.r_[Ps1[2], Ps1[2] + [0.5, 0]], F=np.r_[Ps1[3], Ps1[3] + n1],
               names=np.array([['Bip001-L-Foot'] * 4] * n1 + [['Bip001-R-Foot'] * 4] * n1), w=np.tile([1.0, 0, 0, 0], (2 * n1, 1)))
Pv = np.r_[Ps1[0] + [0.5, -10, 0.05], Ps1[0] + [0.5, 10, 0.05]]
Vf = dict(PL=Pv, NL=np.tile([0, 0, 1.0], (2 * n1, 1)), R=np.full(2 * n1, 'foot'), toe=np.zeros(2 * n1, bool), mesh=np.zeros(2 * n1, int))
saved = sb.fit_foot, sb.foot_check
sb.fit_foot = lambda *a, **k: ((0.0, 0.0, 1.0, 1.0, 0.0), 1.0, 0.5)
sb.foot_check = lambda K, kt, X, NX, Fe, *a: dict(tips=[], ratio=[], turned_foot=0.0, turned_toe=0.0, p95=0.1, matched=1.0,
                                                 ok=bool(X[Fe][:, :, 1].mean() < 0), why=[] if X[Fe][:, :, 1].mean() < 0 else ['match p95'])
try: Kf, rep = bf.feet(Vf, np.r_[Ps1[3], Ps1[3] + n1], np.zeros(2 * n1, int))
finally: sb.fit_foot, sb.foot_check = saved
assert rep['L']['ok'] and not rep['R']['ok'], rep
assert Kf is not None and len(Kf.P) == len(bf.foot['P']) and (Kf.P[Kf.F][:, :, 1] < 0).all(), 'a foot that fails its check is kept'

# 23. Bake.feet_texels: EVE's skin with no match on her surface (her rows end at x = 10) takes the posed foot (it starts
# at 10.5) per texel, at the foot's UV (status 3). A texel in the gap between them whose corners matched one on each
# takes its nearest corner's status and UV. The foot has two UV islands (a toe past x = 15, laid elsewhere in her UV):
# each texel gets the island its UV falls on.
Lr = sheet(np.arange(0, 10.01, 0.5), np.arange(0, 10.01, 0.5), 0.0); Ka = sheet(np.arange(10.5, 15.01, 0.5), np.arange(0, 10.01, 0.5), 0.0)
Kb = sheet(np.arange(15.0, 20.01, 0.5), np.arange(0, 10.01, 0.5), 0.0); KUV = ([0, 0.5], [-0.7, 0.5])   # her UV = place / 20 plus these
bt = sb.Bake.__new__(sb.Bake); bt.L = sb.Surface(*Lr); bt.ss = 1
Kf2 = sb.Surface(np.r_[Ka[0], Kb[0]], np.r_[Ka[1], Kb[1]], np.r_[Ka[2] + KUV[0], Kb[2] + KUV[1]], np.r_[Ka[3], Kb[3] + len(Ka[0])])
bt.feet = lambda V, F, vst: (Kf2, {'L': {}})
xe = np.r_[np.arange(0.5, 9.6, 1.0), np.arange(10.8, 19.9, 1.0)]; Pg = np.array([[x, y, 0.05] for x in xe for y in np.arange(3.0, 9.01, 1.0)]); mg = 7
ig = np.arange((len(xe) - 1) * mg).reshape(len(xe) - 1, mg)[:, :-1].ravel(); Fg = np.r_[np.c_[ig, ig + mg, ig + mg + 1], np.c_[ig, ig + mg + 1, ig + 1]]
Vg = dict(PL=Pg, NL=np.tile([0, 0, 1.0], (len(Pg), 1)), uv=Pg[:, :2] / 25 + 0.1)
vs_, vt_, vb_ = sb.correspond(bt.L, Pg, Vg['NL']); assert ((vs_ == 1) == (Pg[:, 0] < 10)).all(), vs_
ty_, tx_, tf_, tb_ = sb.raster(Vg['uv'], Fg, 512); lu_, ts_, J_, _ = sb.texel_map(bt.L, Vg, Fg, tf_, tb_, vs_, vt_, vb_, 1, 512, lambda X, NX: sb.correspond(bt.L, X, NX))
Xt = (tb_[:, :, None] * Pg[Fg[tf_]]).sum(1); assert ((ts_ == 0) == (Xt[:, 0] > 10)).all(), 'her rows do not end at x = 10'
vsm_, vuv_, _, nlost_, fisl_ = bt.feet_texels(Vg, Fg, Fg, tf_, tb_, vs_, vt_, vb_, ts_, lu_, J_, 512)
onk = (Xt[:, 0] > 10.8) & (np.abs(Xt[:, 0] - 15) > 0.05); gapk = (Xt[:, 0] > 10.02) & (Xt[:, 0] < 10.48); toe = Xt[:, 0] > 15
assert (vsm_[Pg[:, 0] > 10] == 3).all() and (ts_[onk] == 3).all(), 'the foot texels'
assert np.abs(lu_[onk] - (Xt[onk, :2] / 20 + np.where(toe[onk, None], KUV[1], KUV[0]))).max() < 1e-6, 'the foot texels\' UV'
kc = Fg[tf_[gapk]][np.arange(gapk.sum()), tb_[gapk].argmax(1)]
assert gapk.sum() > 20 and nlost_ >= gapk.sum() and (ts_[gapk] == vsm_[kc]).all() and np.allclose(lu_[gapk], vuv_[kc]) and set(ts_[gapk]) == {1, 3}, 'the gap texels'
ia_, ib_ = Kf2.island[0], Kf2.island[-1]; assert ia_ != ib_, 'the test needs two foot islands'
assert (fisl_[(ts_ == 3) & ~toe] == ia_).all() and (fisl_[onk & toe] == ib_).all() and (fisl_[ts_ != 3] == -1).all(), 'the foot island of a texel'

# 23b. island_at: a UV off the foot's raster (a texel's UV blended across a concave border, a thin triangle no texel
# centre falls in) takes the island of the nearest rastered texel within 16 texels at 2048 (V02_F1: 4166 of 645215 foot
# texels off the raster, all within 14.3 texels), not an island of its own (-1). Past 16 texels it stays -1.
K23 = sb.Surface(np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [3, 0, 0], [4, 0, 0], [3, 1, 0.0]]), np.tile([0, 0, 1.0], (6, 1)),
                 np.array([[0.1, 0.1], [0.2, 0.1], [0.1, 0.2], [0.3, 0.1], [0.4, 0.1], [0.3, 0.2]]), np.array([[0, 1, 2], [3, 4, 5]]))
assert K23.island[0] != K23.island[1], 'the test needs two islands'
q23 = np.array([[0.15, 0.12], [0.2, 0.1 + 0.2 / 2048], [0.19 + 8 * np.sqrt(2) / 2048, 0.11], [0.3 - 3 / 2048, 0.11], [0.25, 0.15], [0.6, 0.6]])
assert sb.island_at(K23, q23).tolist() == [K23.island[0], K23.island[0], K23.island[0], K23.island[1], -1, -1], sb.island_at(K23, q23)

# 24. her maps on the posed foot cross fade across its UV island borders (her texels jump there: the toe bases). A strip
# of 80 x 30 texels of one EVE island reads two islands of the foot: x under 40 a dark one, the rest a light one. Her
# colour meets half way at the border and stays itself past the fade and on the strip's edge row (EVE's UV seam, read
# by both its sides). Status 1 texels are not touched. Neither are texels of another EVE island beside it.
SZ_ = 4096; yy_, xx_ = np.meshgrid(np.arange(30), np.arange(80), indexing='ij'); tyb, txb = (yy_.ravel() + 10), (xx_.ravel() + 10)
fl_ = np.where(txb < 50, 0, 1); dxi = np.zeros((64, 64, 3), np.float32); dxi[:, :32] = 0.1; dxi[:, 32:] = 0.5
lb = np.where((fl_ == 0)[:, None], [0.25, 0.5], [0.75, 0.5]); bh_ = sb.Bake.__new__(sb.Bake); bh_.dx_base = dxi; bh_.dx_orss = np.repeat(dxi[..., :1], 4, 2); bh_.ss = 1
for st_ in (3, 1):
    lily_, orss_ = bh_.her_maps(tyb, txb, np.full(len(tyb), st_, np.int8), lb, np.zeros((len(tyb), 2, 2)), fl_, np.zeros(len(tyb), int), SZ_)
    b0 = lily_[(txb == 49) & (tyb == 25), 0][0]; b1 = lily_[(txb == 50) & (tyb == 25), 0][0]
    if st_ == 3:
        w_ = sb.ISLAND_FADE * SZ_ // 4096
        assert abs(b0 - b1) < 0.03 and abs(b0 - 0.3) < 0.03 and abs(orss_[(txb == 49) & (tyb == 25), 0][0] - b0) < 1e-6, (b0, b1)
        assert lily_[(txb == 44) & (tyb == 14), 0][0] > 0.2, 'four rows from the edge: not cross faded'   # the nearest other island, not the empty texels
        assert np.isclose(lily_[(txb == 49) & (tyb == 10), 0][0], 0.1), 'the edge row (EVE\'s UV seam) is cross faded'
        a13 = 0.5 * (1 - sb.smooth(13 / w_)); v13 = (1 - a13) * 0.1 + a13 * 0.5   # 13 texels in
        assert abs(lily_[(txb == 37) & (tyb == 25), 0][0] - v13) < 0.005, 'the fade is no smoothstep over the width'
        assert np.allclose(lily_[np.abs(txb - 49.5) > w_ + 1, 0], np.where(txb < 50, 0.1, 0.5)[np.abs(txb - 49.5) > w_ + 1]), 'the fade reaches too far'
    else: assert np.isclose(b0, 0.1) and np.isclose(b1, 0.5), 'status 1 texels were cross faded'
# where her surface (status 1) meets the mirror twin (status 2) her texels jump too (her mirrored left forearm against her
# own right wrist on CH_P_EVE_63, 1.7 L*): the two cross fade the same way. So do her surface and the posed foot
for st2 in (2, 3):
    tsm = np.where(txb < 50, 1, st2).astype(np.int8)
    lily_, orss_ = bh_.her_maps(tyb, txb, tsm, lb, np.zeros((len(tyb), 2, 2)), np.where(tsm == 3, 7, -1), np.zeros(len(tyb), int), SZ_)
    b0 = lily_[(txb == 49) & (tyb == 25), 0][0]; b1 = lily_[(txb == 50) & (tyb == 25), 0][0]
    assert abs(b0 - b1) < 0.03 and abs(b0 - 0.3) < 0.03 and abs(lily_[(txb == 37) & (tyb == 25), 0][0] - v13) < 0.005, (st2, b0, b1)
# by tiles of 4 texels (each with the texels its fades read around it) it comes out as in one piece
mt_ = [np.c_[np.where(fl_ == 0, 0.1, 0.5), txb / 100.0].astype(np.float32)]
for fr_ in (fl_, np.where((txb - 40) ** 2 + (tyb - 25) ** 2 < 30, 2, fl_)):
    assert np.array_equal(sb.blend_islands(tyb, txb, fr_, np.zeros(len(tyb), int), mt_, 8, txb == 30, tile=4)[0],
                          sb.blend_islands(tyb, txb, fr_, np.zeros(len(tyb), int), mt_, 8, txb == 30, tile=10 ** 6)[0]), 'the tiles differ from one piece'
# the fade's width scales with the texture: 16 texels at 2048 (the same 1.2 cm on EVE's feet)
lily_, _ = bh_.her_maps(tyb, txb, np.full(len(tyb), 3, np.int8), lb, np.zeros((len(tyb), 2, 2)), fl_, np.zeros(len(tyb), int), 2048)
a13 = 0.5 * (1 - sb.smooth(13 / 16)); assert abs(lily_[(txb == 37) & (tyb == 25), 0][0] - ((1 - a13) * 0.1 + a13 * 0.5)) < 0.005, 'the fade at 2048 is not 16 texels wide'
assert np.isclose(lily_[(txb == 32) & (tyb == 25), 0][0], 0.1), 'the fade at 2048 reaches past 16 texels'
# a UV seam of one of the unit's meshes along x = 49 inside the EVE island: both its sides keep what they read there
lily_, _ = bh_.her_maps(tyb, txb, np.full(len(tyb), 3, np.int8), lb, np.zeros((len(tyb), 2, 2)), fl_, np.zeros(len(tyb), int), SZ_, txb == 49)
at_ = lambda x: lily_[(txb == x) & (tyb == 25), 0][0]
assert np.isclose(at_(49), 0.1) and np.isclose(at_(50), 0.5) and 0.1 < at_(44) < 0.3, ('the cross fade reaches a mesh\'s UV seam', at_(49), at_(50), at_(44))
# seam_texels: a strip of two quads cut in UV at x = 1 (its middle vertices twice, on two UV islands): the texels on
# the two UV edges of the cut, none elsewhere
Ps_ = np.array([[0, 0, 0], [0, 1, 0], [1, 0, 0], [1, 1, 0], [1, 0, 0], [1, 1, 0], [2, 0, 0], [2, 1, 0.0]])
uvs_ = np.array([[0.1, 0.1], [0.1, 0.3], [0.3, 0.1], [0.3, 0.3], [0.5, 0.1], [0.5, 0.3], [0.7, 0.1], [0.7, 0.3]])
Fs_ = np.array([[0, 2, 3], [0, 3, 1], [4, 6, 7], [4, 7, 5]]); sm = sb.seam_texels(dict(Pb=Ps_, uv=uvs_, mesh=np.zeros(8, int)), Fs_, 100)
ys_, xs_ = np.nonzero(sm); assert set(xs_.tolist()) == {30, 50} and ys_.min() == 10 and ys_.max() == 30, (sorted(set(xs_.tolist())), ys_.min(), ys_.max())
# two toes side by side in one EVE island, 5 empty texels between them: no cross fade across the gap
sg = (txb < 45) | (txb >= 50); lily_, _ = bh_.her_maps(tyb[sg], txb[sg], np.full(sg.sum(), 3, np.int8), lb[sg], np.zeros((sg.sum(), 2, 2)), fl_[sg], np.zeros(sg.sum(), int), SZ_)
assert np.isclose(lily_[(txb[sg] == 43) & (tyb[sg] == 25), 0][0], 0.1), 'cross faded across a gap'
# the other side is read at the mirror image: the light island grows lighter away from the border (x = 40 reads x = 60)
dxg = dxi.copy(); dxg[:, 32:] = (0.5 + 0.4 * np.arange(32) / 32)[None, :, None]; bh_.dx_base = dxg
lg = np.where((fl_ == 0)[:, None], [0.25, 0.5], np.c_[0.5 + 0.005 * (txb - 50), np.full(len(txb), 0.5)])
lily_, _ = bh_.her_maps(tyb, txb, np.full(len(tyb), 3, np.int8), lg, np.zeros((len(tyb), 2, 2)), fl_, np.zeros(len(tyb), int), SZ_)
a10 = 0.5 * (1 - sb.smooth(10 / w_)); c60 = sb.bilinear(dxg, lg[(txb == 60) & (tyb == 25)])[0, 0]
assert abs(lily_[(txb == 40) & (tyb == 25), 0][0] - ((1 - a10) * 0.1 + a10 * c60)) < 0.003, 'the other side is not read at the mirror image'
bh_.dx_base = dxi
# a ragged border: a texel of the light island alone in the dark one (x = 30). Its dark neighbour two texels off has its
# mirror image on the dark island: it takes that light texel instead
fr = fl_.copy(); fr[(txb == 30) & (tyb == 25)] = 1; lr = np.where((fr == 0)[:, None], [0.25, 0.5], [0.75, 0.5])
lily_, _ = bh_.her_maps(tyb, txb, np.full(len(tyb), 3, np.int8), lr, np.zeros((len(tyb), 2, 2)), fr, np.zeros(len(tyb), int), SZ_)
assert lily_[(txb == 28) & (tyb == 25), 0][0] > 0.2, 'a ragged border is not cross faded'
# EVE's island ends at x = 55, a third foot island (0.9) starts at x = 70: the nearest other foot island is sought in
# the texel's own EVE island (x = 58)
fl3 = np.digitize(txb, [50, 70]); bh_.dx_base = np.repeat([[[0.1] * 3, [0.5] * 3, [0.9] * 3]], 64, 0).repeat(21, 1)[:, :63].astype(np.float32)
lily_, _ = bh_.her_maps(tyb, txb, np.full(len(tyb), 3, np.int8), np.c_[(fl3 + 0.5) / 3, np.full(len(tyb), 0.5)], np.zeros((len(tyb), 2, 2)), fl3, (txb >= 55).astype(int), SZ_)
at_ = lambda x: lily_[(txb == x) & (tyb == 25), 0][0]
assert at_(48) > 0.2 and at_(58) > 0.55, ('the other island of its own EVE island', at_(48), at_(58))
# 24b. Bake.faded_maps gives her_maps the unit's own EVE islands and its meshes' UV seams. Mesh A, a tube laid from u 0.1
# to 0.45 (its last column at its first one's place: a UV seam), reads foot island 0. Mesh B carries on from u 0.45 to
# 0.8 (one EVE island with A by their shared UVs) and reads foot island 1. Mesh C, laid a tenth of a texel past B
# (another EVE island, its texels next to B's), reads foot island 2. A and B meet on A's UV seam: both sides keep what they read there. B does not fade
# into C. Each texel: status 3, its foot island's colour (0.1, 0.5, 0.9).
def grid_(u0, u1, place, mesh, nu=8, nv=6):
    us = np.linspace(u0, u1, nu); vs = np.linspace(0.2, 0.6, nv); uv = np.array([[u, v] for u in us for v in vs])
    i = np.arange((nu - 1) * nv).reshape(nu - 1, nv)[:, :-1].ravel(); F = np.r_[np.c_[i, i + nv, i + nv + 1], np.c_[i, i + nv + 1, i + 1]]
    return dict(uv=uv, Pb=np.array([place(u, v) for u, v in uv]), mesh=np.full(len(uv), mesh)), F
tubeA = lambda u, v: [np.cos(2 * np.pi * (u - 0.1) / 0.35), np.sin(2 * np.pi * (u - 0.1) / 0.35), 10 * v]   # u 0.45 at u 0.1's place
parts_ = [grid_(0.1, 0.45, tubeA, 0), grid_(0.45, 0.8, lambda u, v: [5 + 10 * u, 0, 10 * v], 1), grid_(0.8 + 0.1 / 1024, 1.0, lambda u, v: [20 + 10 * u, 0, 10 * v], 2)]
Vm = {k: np.concatenate([p_[0][k] for p_ in parts_]) for k in ('uv', 'Pb', 'mesh')}; o_ = np.cumsum([0] + [len(p_[0]['uv']) for p_ in parts_])
Fm = np.concatenate([p_[1] + o_[i] for i, p_ in enumerate(parts_)]); SZm = 1024
tym, txm, tfm, _ = sb.raster(Vm['uv'], Fm, SZm); flm = Vm['mesh'][Fm[tfm, 0]]
bh_.dx_base = np.repeat([[[0.1] * 3, [0.5] * 3, [0.9] * 3]], 64, 0).repeat(21, 1)[:, :63].astype(np.float32); bh_.dx_orss = np.repeat(bh_.dx_base[..., :1], 4, 2)
lily_, _ = bh_.faded_maps(Vm, Fm, Fm, tym, txm, tfm, np.full(len(tym), 3, np.int8), np.c_[(flm + 0.5) / 3, np.full(len(tym), 0.5)], np.zeros((len(tym), 2, 2)), flm, SZm)
row_ = tym == 400; col = lambda x: lily_[row_ & (txm == x), 0][0]   # A's seam on texel 460, B's last texel 818, C's first 819
assert [round(float(col(x)), 3) for x in (459, 460, 461)] == [0.1, 0.1, 0.5], ('A\'s UV seam', [col(x) for x in (459, 460, 461)])
assert np.isclose(col(818), 0.5) and np.isclose(col(819), 0.9), ('B faded into C, another EVE island', col(818), col(819))
assert 0.12 < col(455) < 0.3, ('no cross fade inside the EVE island of A and B: the test cannot fail', col(455))

# 25. painted skin in cloth textures. The growth: from seeds in a skin tone, through neighbours under dE2000 2, takes in
# skin whose tone drifts away (a stocking's darker base), stops at a hard edge, at texels off the body and where the
# hue or the chroma leaves the seeds' (a smooth ramp into grey or green cloth)
Lg = np.zeros((40, 64, 3)); Lg[...] = [70.0, 15.0, 20.0]
Lg[:10, :] = np.c_[np.linspace(70, 50, 64), np.full(64, 15.0), np.full(64, 20.0)][None]   # rows 0-9: drifts 20 L* darker in 0.32 steps
Lg[10:20, :32] = [70.0, 15.0, 20.0]; Lg[10:20, 32:] = [40.0, 0.0, 0.0]                       # rows 10-19: a hard edge at column 32
C_ = np.linspace(25, 2, 64); Lg[20:30, :] = np.c_[np.full(64, 70.0), 0.6 * C_, 0.8 * C_][None]   # rows 20-29: chroma 25 down to 2 (grey)
h_ = np.radians(np.linspace(53, 150, 64)); Lg[30:40, :] = np.c_[np.full(64, 70.0), 25 * np.cos(h_), 25 * np.sin(h_)][None]   # rows 30-39: hue turns to green
assert (sb.de2000(Lg[:, :-1].reshape(-1, 3), Lg[:, 1:].reshape(-1, 3)).reshape(40, 63)[[0, 25, 35]] < 2).all(), 'the ramps step under dE2000 2'
seed_ = np.zeros((40, 64), bool); seed_[:, :3] = True; on_ = np.ones((40, 64), bool); on_[5, 40:] = False
gw, steps_ = sb.grow_skin(Lg, seed_, on_)
assert gw[:10].sum() == 10 * 64 - 24 and not gw[5, 40:].any(), 'the darker skin or the off-body texels'
assert gw[10:20, :32].all() and not gw[10:20, 32:].any(), 'the hard edge'
cg = np.hypot(Lg[20, :, 1], Lg[20, :, 2]); assert (gw[20] == (cg >= 0.5 * 25)).all(), 'the chroma gate'
hg = np.degrees(h_) - np.degrees(np.arctan2(20, 15)); assert (gw[30] == (hg < 20)).all() and gw[30, :10].all() and not gw[30, -10:].any(), 'the hue gate'   # the seeds' median hue
assert sb.grow_skin(Lg, np.zeros((40, 64), bool), on_)[0].sum() == 0, 'grown with no seed'
# an MI's own mask serves when it holds 95 % of the grown skin's area on its slots, else the grown skin
gr_ = np.zeros(100, bool); gr_[:50] = True; cm_ = np.ones(100); own_ = np.zeros(100, bool); own_[2:80] = True
assert sb.pick_mask(gr_, own_, cm_) == (True, 0.96)
cm_[:2] = 10.0; assert sb.pick_mask(gr_, own_, cm_)[0] is False, 'by area'
assert sb.pick_mask(np.zeros(100, bool), own_, cm_) == (False, 0.0), 'a mask with no grown skin under it serves'
# the tone field: cloth skin painted at k times EVE's plain skin keeps k over her skin; a ratio past 4 is clamped; a
# dark print stripe inside the mask keeps the cloth (weight 0), the skin right beside it takes her skin at k
SZc = 64; yy_, xx_ = np.mgrid[8:56, 8:56]; tyc, txc = yy_.ravel(), xx_.ravel(); rng_ = np.random.default_rng(3)
plain_ = (0.45 + 0.1 * rng_.random((len(tyc), 3))).astype(np.float32); kk = np.array([0.7, 0.6, 0.65], np.float32)
T_, w_ = sb.tone_field(plain_ * kk, plain_, tyc, txc, SZc)
assert np.abs(T_ - kk).max() < 1e-4 and (w_ > 0.999).all(), (np.abs(T_ - kk).max(), w_.min())
T_, _ = sb.tone_field(np.minimum(plain_ * 10, 1), plain_ * 0.2, tyc, txc, SZc); assert np.isclose(T_.max(), 4.0), T_.max()
cl_ = plain_ * kk; st_ = np.abs(txc - 30) <= 1; cl_[st_] = 0.02
T_, w_ = sb.tone_field(cl_, plain_, tyc, txc, SZc)
assert (w_[st_] == 0).all() and (w_[~st_] > 0.999).all() and np.abs(T_[~st_] - kk).max() < 1e-4, 'the print stripe or the skin beside it'
# the base colour parameters of a cloth MI, by exact ParameterInfo: a layer parameter its chain sets (Raven's), the
# global one, none where a child sets another texture, else the master's global default (MI_CH_EVE_01_UV01); the
# subsurface profile override. A layered master lists textures only.
L0 = 'EMaterialParameterAssociation::LayerParameter'
def mic_(pkg, parent, tex, ssp=False):
    return {'Package': pkg, 'Type': 'MaterialInstanceConstant', 'Properties': dict({'Parent': {'ObjectPath': parent + '.x'}, 'TextureParameterValues': [
        {'ParameterInfo': {'Name': n, 'Association': a, 'Index': i}, 'ParameterValue': {'ObjectPath': p + '.0'}} for n, a, i, p in tex]}, **({'bOverrideSubsurfaceProfile': True} if ssp else {}))}
lay = {'CachedExpressionData': {'Parameters': {'RuntimeEntries[2]': {'ParameterInfos': [{'Name': 'Basecolor', 'Association': G_, 'Index': -1}]},
                                               'TextureValues': [{'ObjectPath': '/Game/T/Default.0'}]}}}
dflt = {'CachedExpressionData': {'Parameters': {'RuntimeEntries[2]': {'ParameterInfos': [{'Name': 'Basecolor', 'Association': G_, 'Index': -1}]},
                                                'TextureValues': [{'ObjectPath': '/Game/T/Cloth_D.0'}]}}}
objc = [{'Package': '/Game/M/MA_Layered', 'Type': 'Material', 'Properties': lay}, {'Package': '/Game/M/MA_Default', 'Type': 'Material', 'Properties': dflt},
        mic_('/Game/C/MI_Raven', '/Game/M/MA_Layered', [('Basecolor', L0, 0, '/Game/T/Cloth_D'), ('ORM', G_, -1, '/Game/T/ORM')]),
        mic_('/Game/C/MI_Stocking', '/Game/M/MA_Default', [('Basecolor', G_, -1, '/Game/T/Cloth_D')], ssp=True),
        mic_('/Game/C/MI_Parent', '/Game/M/MA_Default', [('Basecolor', G_, -1, '/Game/T/Cloth_D')]),
        mic_('/Game/C/MI_Child', '/Game/C/MI_Parent', [('Basecolor', G_, -1, '/Game/T/Other_D')]),
        mic_('/Game/C/MI_UV01', '/Game/M/MA_Default', [])]
jdc = tempfile.mkdtemp(); json.dump(objc, open(jdc + '/o.json', 'w')); pkc = sb.Pak([jdc], jdc)
assert sb.cloth_params(pkc, '/Game/C/MI_Raven', '/Game/T/Cloth_D') == ([('Basecolor', 'LayerParameter', 0)], False)
assert sb.cloth_params(pkc, '/Game/C/MI_Stocking', '/Game/T/Cloth_D') == ([('Basecolor', 'GlobalParameter', -1)], True)
assert sb.cloth_params(pkc, '/Game/C/MI_Child', '/Game/T/Cloth_D') == ([], False), 'a texture the child replaces'
assert sb.cloth_params(pkc, '/Game/C/MI_UV01', '/Game/T/Cloth_D') == ([('Basecolor', 'GlobalParameter', -1)], False), 'the master default'
assert sb.Pak.master_params(pkc.get('/Game/M/MA_Layered', 'Material')) == {'Basecolor': ('T', '/Game/T/Default')}
# a cloth MIC per MI with changed skin on its slots and per group: parent the cloth MI, its base colour parameters set to
# the map, her profile only where the MI overrides one, the Lua key the cloth MI's object path; none for an MI without skin
bkc = sb.Bake.__new__(sb.Bake); bkc.pak = pkc; bkc.plan = dict(dest='/Game/S', cloth=[dict(texture='/Game/T/Cloth_D', mis=[
    dict(path=p, meshes=[['x.glb', 'cloth']]) for p in ('/Game/C/MI_Raven', '/Game/C/MI_Stocking', '/Game/C/MI_UV01', '/Game/C/MI_Child')])])
bkc.fails = []; bkc.man = dict(mics={}, lua={}, units={}, textures={}, skipped=[])
bkc.G = {g: dict(G=dict(mi='/Game/L/MI_Lily'), rows=[dict(name='Artemis')], profile='/Game/L/Lily_Profile') for g in ('lily', 'lily_yorha')}
cus = bkc.cloth_units(); assert len(cus) == 1 and [m['path'] for m in cus[0]['mis']] == ['/Game/C/MI_Raven', '/Game/C/MI_Stocking', '/Game/C/MI_UV01'], cus
assert len(bkc.fails) == 1 and 'MI_Child' in bkc.fails[0], bkc.fails
bkc.cloth_mics(cus[0], {'lily': '/Game/S/T_SBO_Cloth_D_A', 'lily_yorha': '/Game/S/T_SBO_Cloth_D_A'}, [True, True, False])
er_ = bkc.man['mics']['/Game/C/MI_Raven']['lily']; es_ = bkc.man['mics']['/Game/C/MI_Stocking']['lily_yorha']
assert '/Game/C/MI_UV01' not in bkc.man['mics'] and set(bkc.man['mics']['/Game/C/MI_Raven']) == {'lily', 'lily_yorha'}
assert er_['textures'] == {'Basecolor': '/Game/S/T_SBO_Cloth_D_A'} and (er_['association'], er_['index']) == ('LayerParameter', 0) and er_['scalars'] == {} and er_['vectors'] == {}
assert er_['override_profile'] is False and er_['profile'] == '' and es_['override_profile'] is True and es_['profile'] == '/Game/L/Lily_Profile', (er_, es_)
assert er_['parent'] == '/Game/C/MI_Raven' and er_['parent_master'] == '/Game/M/MA_Layered' and er_['roles'] == {'BaseColor': 'Basecolor'}
assert bkc.man['lua']['lily']['/Game/C/MI_Raven.MI_Raven'] == '/Game/S/MI_SBO_lily_MI_Raven.MI_SBO_lily_MI_Raven'
assert [d['mi'] for d in bkc.man['doubtful']] == ['/Game/C/MI_Raven'], 'a layer parameter MIC is not on the doubtful list'
# route B: the plain unit's map of the group as this run baked it; none when the run did not bake it
bkc.man['units'] = {'V02': dict(base='/Game/T/V02_A', groups={'lily': dict(maps={'A': '/Game/S/T_V02'})}), 'Cl': dict(kind='cloth', base='/Game/T/V02_A')}
bkc.man['textures'] = {'/Game/S/T_V02': dict(file='/x/T_V02.png')}; bkc.pak.png = lambda p: '/png' + p
assert bkc.route_b('/png/Game/T/V02_A', 'lily') == '/x/T_V02.png' and bkc.route_b('/png/Game/T/V02_A', 'lily_yorha') is None and bkc.route_b('/png/Game/T/X', 'lily') is None
# the self-check on the written file: a texel changed outside the skin fails, the DXT5 alpha too
Ac = np.zeros((16, 16, 4), np.float32); Ac[..., :3] = 0.5; Ac[..., 3] = 0.6; tdc = tempfile.mkdtemp(); ok_c = Ac.copy(); ok_c[4, 4, :3] = 0.3
for name_, img_, fmt_, want in (('good', ok_c, 'PF_DXT1', []), ('bad', ok_c, 'PF_DXT5', ['the DXT5 alpha changed']), ('out', ok_c, 'PF_DXT1', ['1 texels outside the skin changed'])):
    im_ = img_.copy()
    if name_ == 'bad': im_[0, 0, 3] = 0.2
    if name_ == 'out': im_[9, 9, :3] = 0.1
    sb.save_png(f'{tdc}/{name_}.png', im_); bkc.fails = []; bkc.man = dict(textures={f'/G/{name_}': dict(file=f'{tdc}/{name_}.png', format=fmt_)}, units={'U': {}})
    bkc.cloth_checks(dict(name='U', SZ=16), Ac, np.array([4]), np.array([4]), np.array([0]), np.array([1.0], np.float32), np.ones((1, 3), np.float32),
                     {'lily': sb.lin(np.full((1, 3), 0.3, np.float32))}, {'lily': f'/G/{name_}'}, np.array(['belly']))
    assert bkc.man['units']['U']['checks'][f'/G/{name_}']['fails'] == want, (name_, bkc.man['units']['U']['checks'])

# 14. CIEDE2000 (Sharma, Wu, Dalal pairs 1, 7, 17)
A_ = np.array([[50, 2.6772, -79.7751], [50, 0, 0], [22.7233, 20.0904, -46.6940]]); B_ = np.array([[50, 0, -82.7485], [50, -1, 2], [23.0331, 14.9730, -42.5619]])
assert np.allclose(sb.de2000(A_, B_), [2.0425, 2.3669, 2.0373], atol=1e-4)
print('skinbake_test ok')
