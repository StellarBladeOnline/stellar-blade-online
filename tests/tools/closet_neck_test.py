#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/neck.py on made-up rings: a body tube of radius 4.64 cm open at the top (44 vertices a ring) and a
head ring of radius 4.46 cm, 0.5 cm lower, tilted 3 degrees, short at the back by 0.9 cm. After the fit the body's
top ring lies on the head ring (gap 0.02 mm or less both ways), no vertex past the fade moves, the move fades out down
the neck, the ring takes the head's weights and normals and the fade blends them into the body's. The body's faces on
the ring continue the head's lowest faces (no crease) and the fade bends no face sharply. The skin fill: with the
neck bent 30 degrees the body under the ring folds far less than with R2's 30 mm straight-line fade. The fill reaches
past 35 mm. Held rows (a reference body's split) stay. A twisted head: the body faces on the ring take each head face's
plane. Neck loops: new edge loops under the ring keep a closed surface and its UV seams, and with the head's rows
in the fit the turn from the head's flare into a flat shoulder spreads over them. A strip whose diagonals are shorter
than its rungs fails. The colour pass: sector means (an empty sector takes its neighbours'), the smoothed sector gain,
the band sampler, the dilation into unused texels, the mirrored head grid, the normal map texel conversions, the ring
UVs and the rasteriser, which fills each texel of a UV triangle with the values at its corners blended by its
barycentric weights. R3: the ORSS 4th channel goes through the band sampler and the gain. The masked box mean. The
skin detail lift: the body's own detail under the mirrored head detail is lifted to its strength, the tone stays.
R2e: the joint fill on a head tube over a body tube in a 45 degree twist and a 30 degree bend. The head skeleton
helpers: the glb joint reader, the quaternion matrix and the axis change into the armature.
Run: python -I tests/tools/closet_neck_test.py (needs numpy)"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import neck  # noqa: E402


def tube(r, z0, z1, rows, n=44, turn=0.0):
    """Tube of n vertices a ring, rows rings from z0 to z1 (metres), open at both ends."""
    a = turn + 2 * np.pi * np.arange(n) / n
    P = np.array([[r * np.cos(t), r * np.sin(t), z] for z in np.linspace(z0, z1, rows) for t in a])
    T = []
    for i in range(rows - 1):
        for k in range(n):
            p, q = i * n + k, i * n + (k + 1) % n
            T += [[p, q, q + n], [p, q + n, p + n]]
    return P, np.array(T)


def head_ring(n=44, turn=0.004):
    a = turn + 2 * np.pi * np.arange(n) / n
    r = 0.0446 - 0.009 * np.clip(-np.cos(a), 0, 1) ** 2  # the nape (-x) 9 mm short
    H = np.c_[r * np.cos(a), r * np.sin(a), np.full(n, 1.465)]
    t = np.radians(3.0)  # tilted about y
    R = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
    c = np.array([0, 0, 1.465])
    return (H - c) @ R.T + c


def head_up(H, tilt_deg=25.0):
    """Up the head's lowest faces: tilted in towards the neck axis by tilt_deg from straight up."""
    r = H - [0, 0, H[:, 2].mean()]
    r[:, 2] = 0
    r /= np.linalg.norm(r, axis=1, keepdims=True)
    t = np.radians(tilt_deg)
    return -np.sin(t) * r + np.cos(t) * np.array([0, 0, 1.0])


P, T = tube(0.0464, 1.30, 1.47, 35)  # rings 5 mm apart
H = head_ring()
Hu = head_up(H)
BAND = 0.03
fit = neck.fit(P, T, H, Hu, BAND)
new, w = fit["new"], fit["w"]
ring = fit["ring_mask"]

# the top ring is found and lands on the head ring vertex for vertex
assert ring.sum() == 44 and np.allclose(P[ring][:, 2], 1.47), ring.sum()
gap = neck.ring_gap(new[ring], H, fit["frame"])
assert max(gap) <= 2e-5, gap
assert fit["pair"] is not None and len(set(fit["pair"].tolist())) == 44
# the move fades out: nothing past the band moves, the band moves less than the ring above it
far = fit["dist"] >= BAND
assert np.abs(new[far] - P[far]).max() == 0.0
assert w[ring].min() == 1.0 and w[far].max() == 0.0
move = np.linalg.norm(new - P, axis=1)
col = np.isclose(np.arctan2(P[:, 1], P[:, 0]), np.pi)  # the nape column, from the ring down
zs = P[col][:, 2]
mv = move[col][np.argsort(-zs)]
assert mv[0] > 0.008 and np.all(np.diff(mv) <= 1e-12), mv[:8]
assert mv[int(round(BAND / 0.005)) + 1] == 0.0
# fair: on the nape column the radius changes smoothly (no ledge): second differences stay small
r = np.hypot(new[col][:, 0], new[col][:, 1])[np.argsort(-zs)]
# Why 2 mm on 5 mm rows: the fit itself makes 1.1 mm here (the head's 25 degree turn is taken over the first rows).
# Without the fade it is 10.8 mm, so the check still fails on a ledge.
assert np.abs(np.diff(r, 2)).max() < 0.002, np.abs(np.diff(r, 2)).max()  # a ledge would be about the whole 9 mm

# head attributes round the ring: the ring takes the paired head value exactly, the fade blends them in
Hw = np.zeros((44, 3))
Hw[:, 0], Hw[:, 1] = 0.6, 0.4  # head: Spine2 0.6, Neck 0.4
Bw = np.zeros((len(P), 3))
Bw[:, 1] = 1.0  # body: Neck 1
Wn = neck.blend_rows(Bw, neck.ring_values(fit, H, Hw), w)
assert np.allclose(Wn[ring], Hw[0]) and np.allclose(Wn[far], Bw[far])
mid = (fit["dist"] > 0.01) & (fit["dist"] < 0.02)
assert mid.any() and np.all((Wn[mid, 0] > 0) & (Wn[mid, 0] < 0.6)) and np.allclose(Wn.sum(1), 1.0)
# normals: one head normal per ring vertex (tilted out and down), the body's own straight out
a = np.arctan2(H[:, 1], H[:, 0])
Hn = np.c_[np.cos(a), np.sin(a), np.full(44, -0.3)]
Hn /= np.linalg.norm(Hn, axis=1, keepdims=True)
Bn = np.c_[P[:, 0], P[:, 1], np.zeros(len(P))]
Bn /= np.linalg.norm(Bn, axis=1, keepdims=True)
N = neck.blend_rows(Bn, neck.ring_values(fit, H, Hn), w, unit=True)
pair = fit["pair"]
assert np.abs(N[ring] - Hn[pair[fit["ring_order"]]]).max() < 1e-9
assert np.allclose(N[far], Bn[far]) and np.allclose(np.linalg.norm(N, axis=1), 1.0)
assert np.all(N[mid, 2] < 0) and np.all(N[mid, 2] > -0.3 / np.sqrt(1.09))

# other vertex counts: the ring goes onto the head polyline at its own angle
H40 = head_ring(40)
fit40 = neck.fit(P, T, H40, head_up(H40), BAND)
assert fit40["pair"] is None
g40 = neck.ring_gap(fit40["new"][fit40["ring_mask"]], H40, fit40["frame"])
# head to body: the head's 40 corners sit off the body's 44 chords by the chord error of the head polyline itself
F40 = fit40["frame"]
on = np.array([neck.at_angle(F40, H40, t) for t in np.sort(neck.angles(F40, fit40["new"][fit40["ring_mask"]]))])
chord = neck.ring_gap(on, H40, F40)[1]
assert g40[0] <= 2e-5 and g40[1] <= chord + 2e-5 and chord < 0.0005, (g40, chord)

# no crease: the body faces on the ring continue the head's lowest faces (head tilted 25 degrees off the tube)
Hp = np.r_[H, H + 0.006 * Hu]
Ht = np.array([[k, (k + 1) % 44, 44 + k] for k in range(44)] + [[(k + 1) % 44, 44 + (k + 1) % 44, 44 + k] for k in range(44)])
crease = neck.crease_deg(new, T, Hp, Ht, H[fit["pair"]])
assert len(crease) == 44 and np.percentile(crease, 90) < 8.0, crease
flat = neck.fit(P, T, H, Hu, BAND, tangent=0.0)  # without the pull the seam keeps the tube's own direction
assert np.percentile(neck.crease_deg(flat["new"], T, Hp, Ht, H[flat["pair"]]), 90) > 20.0
# the across direction of a loop: off the tube's top ring it runs down the tube (the diagonals lean in by a chord)
loops, wid, Q = neck.open_loops(P, T)
top = max(loops, key=lambda l: Q[l][:, 2].mean())
assert neck.across(P, T, wid, top)[:, 2].max() < -0.99
# fair: no edge in the fade bends past 14 degrees (the tube's own edges round the ring: 8.2; the head's 25 degree turn
# is spread over the band). At the fade's end the edges stay under 13 (a smoothstep fade of the move makes 15.2 there)
dh = fit["dist"]
assert neck.dihedral_deg(new, T, dh < BAND + 0.001).max() < 14.0
assert neck.dihedral_deg(new, T, (dh > 0.019) & (dh < BAND + 0.001)).max() < 13.0
# a head whose lowest faces twist: every other upper vertex sits 2 mm out, so each face on the ring has its own plane.
# With the head faces (ring_faces) each body face on a ring edge takes the plane of the head face on that edge;
# with the mean direction across the ring (Hu) alone the twist stays a crease
out = np.c_[H[:, 0], H[:, 1], np.zeros(44)]
out /= np.linalg.norm(out, axis=1, keepdims=True)
Hp2 = np.r_[H, H + 0.006 * Hu + 0.002 * np.where(np.arange(44) % 2, 1.0, -1.0)[:, None] * out]
loops2, wid2, Q2 = neck.open_loops(Hp2, Ht)
lp2 = min(loops2, key=lambda l: Q2[l][:, 2].mean())
H2 = Q2[lp2]
Hf2 = neck.ring_faces(Hp2, Ht, wid2, lp2)
assert np.allclose(np.linalg.norm(Hf2, axis=1), 1.0)
k0 = int(np.nonzero(np.isclose(Hp2, H2[0]).all(1))[0][0]), int(np.nonzero(np.isclose(Hp2, H2[1]).all(1))[0][0])
f0 = [f for f in Ht if set(k0) <= set(f.tolist())][0]
n0 = np.cross(Hp2[f0[1]] - Hp2[f0[0]], Hp2[f0[2]] - Hp2[f0[0]])
assert abs(abs(Hf2[0] @ n0 / np.linalg.norm(n0)) - 1) < 1e-9  # edge 0 runs from loop place 0 to 1
Hu2 = neck.across(Hp2, Ht, wid2, lp2)
tw_hu = neck.fit(P, T, H2, Hu2, BAND)
tw_hf = neck.fit(P, T, H2, Hu2, BAND, Hf=Hf2)
c_hu = neck.crease_deg(tw_hu["new"], T, Hp2, Ht, H2[tw_hu["pair"]])
c_hf = neck.crease_deg(tw_hf["new"], T, Hp2, Ht, H2[tw_hf["pair"]])
assert c_hf.max() < 0.5 * c_hu.max(), (c_hf.max(), c_hu.max())

# neck loops: a head that flares 45 degrees down to the ring and a body that leaves the ring 10 degrees down, its rows
# 3.4, 9.6, 16 and 23 mm out (as a curated body's under its ring)
def flare(prof):
    """Surface of revolution through the (radius, z) points of prof, 44 vertices a ring, normals out of the body."""
    a = 2 * np.pi * np.arange(44) / 44
    X = np.array([[r * np.cos(t), r * np.sin(t), z] for r, z in prof for t in a])
    return X, np.array([t for i in range(len(prof) - 1) for k in range(44) for t in
                        ([i * 44 + k, i * 44 + (k + 1) % 44, (i + 1) * 44 + (k + 1) % 44],
                         [i * 44 + k, (i + 1) * 44 + (k + 1) % 44, (i + 1) * 44 + k])])


s45, s10 = np.sin(np.radians(45)), np.sin(np.radians(10))
Pn, Tn = flare([(0.0464 + x * np.cos(np.radians(10)), 1.47 - x * s10)
                for x in np.r_[0, 3.4, 9.6, 16, 23, np.arange(30, 75, 7)] / 1000])
Tn = Tn[:, [0, 2, 1]]
Phn, Thn = flare([(0.0464 - min(h, 0.008) * s45 - max(h - 0.008, 0) * 0.2, 1.47 + min(h, 0.008) * s45 + max(h - 0.008, 0))
                  for h in np.arange(0, 0.0401, 0.004)])
loopsn, widn, Qn = neck.open_loops(Phn, Thn)
lpn = min(loopsn, key=lambda l: Qn[l][:, 2].mean())
Hn_, Hun, Hfn = Qn[lpn], neck.across(Phn, Thn, widn, lpn), neck.ring_faces(Phn, Thn, widn, lpn)
cuts = (0, 1, 2, 2)
P2, T2, (par, tp, Tnew, ref, rt, gone) = neck.split_mesh(Pn, Tn, np.arange(44), cuts)
assert len(par) == 44 * sum(cuts) and len(gone) == 2 * 44 * 3 and len(Tnew) == 2 * 44 * (2 + 3 + 3)
assert len(P2) == len(Pn) + len(par) and np.all((tp > 0) & (tp < 1))
# each corner's values blend two old corners of one old triangle: the positions come back exactly
assert np.allclose((1 - rt)[..., None] * Pn[Tn[ref[..., 0, 0], ref[..., 0, 1]]] + rt[..., None] * Pn[Tn[ref[..., 1, 0], ref[..., 1, 1]]],
                   P2[Tnew], atol=1e-12)
# a closed surface still: every edge on two triangles but the two open loops, no triangle turned against its old one
E2 = np.sort(np.concatenate([T2[:, [0, 1]], T2[:, [1, 2]], T2[:, [2, 0]]]), 1)
assert np.array_equal(np.unique(np.unique(E2, axis=0, return_counts=True)[1], return_counts=True)[1], [88, len(np.unique(E2, axis=0)) - 88])
def tnorm(X, t):
    return np.cross(X[t[:, 1]] - X[t[:, 0]], X[t[:, 2]] - X[t[:, 0]])
assert (np.einsum("ij,ij->i", tnorm(P2, Tnew), tnorm(Pn, Tn[ref[:, 0, 0, 0]])) > 0).all()
assert np.linalg.norm(tnorm(P2, Tnew), axis=1).min() / 2 > 1e-6  # no sliver: 1 mm2 or more
# a UV seam between two quads stays: u runs round the ring and jumps from 1 back to 0 at vertex 0
k44 = Tn % 44
u = np.where(((k44.max(1) == 43) & (k44.min(1) == 0))[:, None] & (k44 == 0), 1.0, k44 / 44)
un = (1 - rt) * u[ref[..., 0, 0], ref[..., 0, 1]] + rt * u[ref[..., 1, 0], ref[..., 1, 1]]
assert np.ptp(un, axis=1).max() < 2 / 44 + 1e-9
# with the head's rows in the surface's bending the new loops take the turn from the head's 45 degrees to the body's 10
# in steps: the largest edge turn in the 12 mm under the ring drops from 18.9 (R2b's fit) to 11.5 degrees. Without the
# new loops it is 14.3, without the head's rows 21.8 (FAIR_WEIGHT 1.25)
def turn(f, T_):
    return neck.dihedral_deg(f["new"], T_, f["dist"] < 0.0121).max()


t_old = turn(neck.fit(Pn, Tn, Hn_, Hun, BAND, Hf=Hfn), Tn)
f_new = neck.fit(P2, T2, Hn_, Hun, BAND, Hf=Hfn, head=(Phn, Thn))
t_new = turn(f_new, T2)
assert t_new < 0.75 * t_old, (t_new, t_old)
assert f_new["head_rows"] > 0 and np.abs(f_new["new"][:44] - Pn[:44]).max() < 1e-12  # the ring stays on the head ring
# a strip sheared so that some diagonals are shorter than their rungs: the rungs are not sure, so the split fails
Ps = Pn.copy()
a1 = 2 * np.pi * (np.arange(44) + 0.8 * (np.arange(44) < 22)) / 44  # row 2 turned 0.8 of a step on one half
Ps[88:132, :2] = np.linalg.norm(Pn[88:132, :2], axis=1)[:, None] * np.c_[np.cos(a1), np.sin(a1)]
try:
    neck.band_loops(Ps, Tn, np.arange(44), cuts)
    raise AssertionError("a sheared strip passed")
except ValueError as e:
    assert "shorter than the rung" in str(e), e
assert np.percentile(neck.crease_deg(f_new["new"], T2, Phn, Thn, Hn_), 90) < 2.0  # the seam stays smooth
# the shipped chain (this fit, then shoulder_reshape with its defaults: the 4 mm hold, the arc, the volume) keeps the
# turn at the ring: the seam crease stays 1.22 degrees and the largest edge turn in the 12 mm under the ring 12.5
# (11.5 after the fit alone, under 0.75 of R2b's 18.9). The hold is what keeps the seam: with hold 0 the reshape
# moves the first row off the head's planes and the crease rises to 8.3 degrees
sPn = neck.shoulder_reshape(f_new["new"], T2, Hn_, (Phn, Thn))[0]
dn = neck.seg_dist(sPn, Hn_)
assert neck.dihedral_deg(sPn, T2, dn < 0.0121).max() < 0.75 * t_old, neck.dihedral_deg(sPn, T2, dn < 0.0121).max()
assert neck.crease_deg(sPn, T2, Phn, Thn, Hn_).max() < 2.0, neck.crease_deg(sPn, T2, Phn, Thn, Hn_).max()
sP0 = neck.shoulder_reshape(f_new["new"], T2, Hn_, (Phn, Thn), hold=0.0)[0]
assert neck.crease_deg(sP0, T2, Phn, Thn, Hn_).max() > 5.0

# colour sectors: per sector means; a sector with no sample takes its neighbours' mean, linear round the ring
S = neck.SECTORS
mid_th = neck.sector_angles()
th = np.repeat(mid_th, 3)
col = np.repeat(np.arange(S, dtype=float), 3)[:, None] * [1.0, 2.0, 3.0]
keep = np.repeat(np.arange(S), 3) != 5
m = neck.sector_means(th[keep], col[keep])
assert np.allclose(m[5], (m[4] + m[6]) / 2) and np.allclose(m[4], [4, 8, 12]) and not np.isnan(m).any()
# the gain is head over body per sector, smoothed 1-2-1 round the ring
g = neck.sector_gain(th, 2.0 * (col + 1), th, col + 1)
assert np.allclose(g, 2.0)
hc = np.ones((len(th), 3))
hc[np.repeat(np.arange(S), 3) == 0] = 3.0  # one sector of the head three times as bright
g = neck.sector_gain(th, hc, th, np.ones((len(th), 3)))
assert np.allclose(g[0], 2.0) and np.allclose(g[1], 1.5) and np.allclose(g[-1], 1.5) and np.allclose(g[2:-1], 1.0)

# band sampling: the tube's top 15 mm only (its UV v runs up the tube, the map's value is v)
v = (P[:, 2] - 1.30) / 0.17
UVt = np.stack([np.c_[np.zeros(len(P)), v][T[:, i]] for i in range(3)], 1)
tex = np.repeat(((np.arange(64) + 0.5) / 64)[:, None, None], 64, 1).repeat(3, 2)  # rows bottom up
Ft = neck.frame(P[ring])
_, cs = neck.sample_band(P, T, UVt, tex, Ft, P[ring][np.argsort(neck.angles(Ft, P[ring]))], -0.015, 0.0,
                         np.random.default_rng(1))
assert len(cs) and cs.min() >= (0.145 / 0.17) - 1 / 64 and cs.max() <= 1.0, (cs.min(), cs.max())

# dilation: the band's values spread into map texels no triangle uses, never into used ones, no wrap at the edges
img = np.zeros((5, 5, 1))
done = np.zeros((5, 5), bool)
used = np.zeros((5, 5), bool)
img[2, 0], done[2, 0] = 7.0, True
used[1, 0] = True  # a texel of another triangle
neck.dilate(img, done, used, 1)
assert img[2, 1, 0] == 7.0 and img[3, 0, 0] == 7.0 and img[1, 0, 0] == 0.0 and not done[1, 0] and not done[2, 4]

# mirror: the body d under the ring reads the head d over it; an empty cell takes its neighbours' mean
c = neck.DETAIL_CELL_M
ns, nh = int(np.ceil(2 * np.pi * 0.002 / c)), int(np.ceil(neck.DETAIL_M / c))
tg, hg = np.meshgrid(-np.pi + (np.arange(ns) + 0.5) * 2 * np.pi / ns, (np.arange(nh) + 0.5) * c)
hole = (np.abs(hg - 10.5 * c) < c / 4) & (np.abs(tg - tg[0, 7]) < 1e-9)  # one cell with no texel
G = neck.mirror_grid(tg[~hole], hg[~hole], hg[~hole][:, None], 0.002, c, neck.DETAIL_M)
assert G.shape == (nh, ns, 1) and not np.isnan(G).any() and np.isclose(G[10, 7, 0], 10.5 * c)
d = np.array([0.5, 4.5, 9.5]) * 1e-3
assert np.allclose(neck.mirror_read(G, np.full(3, 1.0), d)[:, 0], d, atol=c)

# normal maps: Unreal texels (green down) to tangent x, y (y up) and back; the detail in world from a triangle's frame
t, b, n = neck.tri_frames(np.array([[[0, 0, 0], [1, 0, 0], [0, 0, 1.0]]]), np.array([[[0, 0], [1, 0], [0, 1.0]]]))
assert np.allclose(t, [1, 0, 0]) and np.allclose(b, [0, 0, 1]) and np.allclose(n, [0, -1, 0])
rgb = np.array([[0.6, 0.3, 0.9]])
xy = neck.decode_normal(rgb)[:, :2]
assert xy[0, 0] > 0 and xy[0, 1] > 0 and np.allclose(neck.decode_normal(neck.encode_normal(xy))[:, :2], xy)
assert np.allclose(neck.normal_detail(rgb, t, b), xy[0, 0] * t + xy[0, 1] * b)

# ring UVs: the top ring's corners copy the UV of the row under it (no UV height, as Eve's body). Each gets the UV of
# its place in the map of the faces round that row vertex: u round the tube (a seam where u goes from 1 back to 0),
# v up the tube. Corners that do not copy a neighbour's UV stay as they are.
Pu, Tu = tube(0.0464, 1.30, 1.47, 35)
n = 44
lv = Tu.ravel()
lf = np.repeat(np.arange(len(Tu)), 3)
k = lv % n
wrap_face = np.repeat((Tu % n).max(1) == n - 1, 3) & np.repeat((Tu % n).min(1) == 0, 3)
uv_true = np.c_[np.where(wrap_face & (k == 0), 1.0, k / n), (Pu[lv, 2] - 1.30) / 0.17 * 0.5]
top_v = lv >= 34 * n
uv_copy = uv_true.copy()
uv_copy[top_v, 1] = uv_true[top_v, 1] - 0.005 / 0.17 * 0.5  # the row 5 mm under the ring
ring_u = np.zeros(len(Pu), bool)
ring_u[34 * n:] = True
uv_new, ch = neck.ring_uv(Pu, lv, lf, uv_copy, ring_u)
assert len(ch) == top_v.sum() and set(ch.tolist()) == set(np.nonzero(top_v)[0].tolist())
assert np.abs(uv_new - uv_true).max() < 1e-3, np.abs(uv_new - uv_true).max()
assert np.array_equal(uv_new[~top_v], uv_copy[~top_v])
uv_new, ch = neck.ring_uv(Pu, lv, lf, uv_true, ring_u)  # proper ring UVs: nothing changes
assert len(ch) == 0 and np.array_equal(uv_new, uv_true)

# skin weights round the ring, two bones: Spine2 still, Neck bent 30 degrees about y through (0, 0, 1.46). The head
# tube (1.47 to 1.53 m) starts on the body's top ring. Its Neck weight is 0.15 at the ring and rises 0.02 a mm up the
# head. The body's own Neck weight is 1 at the ring and 0 at 30 mm under it.
Ph, Th = tube(0.0464, 1.47, 1.53, 13)
nh = np.clip(0.15 + 20.0 * (Ph[:, 2] - 1.47), 0, 1)
Hw2 = np.c_[1 - nh, nh]  # columns Spine2, Neck
nb = np.clip((P[:, 2] - 1.44) / 0.03, 0, 1)
own = np.c_[1 - nb, nb]
top = Ph[:44]
fz = neck.fit(P, T, top, head_up(top, 0.0), BAND)  # the body ring already lies on the head ring (the tube P is used)
ring_val = neck.ring_values(fz, top, Hw2[:44])
old = neck.blend_rows(own, ring_val, fz["w"])  # R2: the head ring's weights blended into the body's over 30 mm
new, gd, info = neck.skin_fill(P, T, own, ring, ring_val[ring], head=(Ph, Th, Hw2))
assert np.array_equal(new[ring], Hw2[:44][fz["pair"][fz["ring_order"]]])  # the ring keeps the head's exact weights
assert new.min() >= 0 and np.allclose(new.sum(1), 1.0)
assert np.array_equal(new[gd >= neck.WEIGHT_BAND_M], own[gd >= neck.WEIGHT_BAND_M])
assert np.all(new[(gd > 0) & (gd < 0.02), 1] < 0.15)  # under the ring the Neck share keeps falling, as on the head
assert np.allclose(gd[np.isclose(P[:, 2], 1.445)], 0.025)  # distance along the surface (edge paths)
# the head's Neck slope runs on under the ring: the first body row (5 mm) falls by 0.6 or more of the head's 0.02 a mm
slope = (0.15 - new[np.isclose(P[:, 2], 1.465), 1].mean()) / 5 / 0.02
assert slope > 0.6, slope  # 0.77
# the band is measured along the surface: a cuff that turns back up outside the neck (14 mm from the ring in a
# straight line, 70 mm or more over the surface) keeps its own weights
prof = [(0.0464, z) for z in np.arange(1.47, 1.4099, -0.005)] + [(0.0514, 1.41)] + [(0.0564, z) for z in np.arange(1.41, 1.4601, 0.005)]
a44 = 2 * np.pi * np.arange(44) / 44
Pc = np.array([[r * np.cos(t), r * np.sin(t), z] for r, z in prof for t in a44])
Tc = np.array([t for i in range(len(prof) - 1) for k in range(44) for t in
               ([i * 44 + k, i * 44 + (k + 1) % 44, (i + 1) * 44 + (k + 1) % 44], [i * 44 + k, (i + 1) * 44 + (k + 1) % 44, (i + 1) * 44 + k])])
ownc = np.c_[np.ones(len(Pc)), np.zeros(len(Pc))]
rc = np.arange(len(Pc)) < 44
wc, gc, _ = neck.skin_fill(Pc, Tc, ownc, rc, np.tile([0.85, 0.15], (44, 1)))
outer = np.isclose(np.hypot(Pc[:, 0], Pc[:, 1]), 0.0564)
assert gc[outer].min() > 0.069 and np.array_equal(wc[outer], ownc[outer]) and (wc[~outer & ~rc, 1] > 0).any()


def bend(X, Wn):
    c, t = np.array([0, 0, 1.46]), np.radians(30)
    R = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
    return X + Wn[:, 1:2] * ((X - c) @ R.T + c - X)


def fold(Wb):
    """Largest rise over rest of the angle between two faces of the body in the 30 mm under the ring."""
    keep = fz["dist"] < BAND
    return (neck.dihedral_deg(bend(P, Wb), T, keep) - neck.dihedral_deg(P, T, keep)).max()


f_old, f_new = fold(old), fold(new)
assert f_old > 30.0 and f_new < 0.25 * f_old, (f_old, f_new)  # 34.9 against 4.6
# at the seam the body face against the head face turns no more than the head's own edges in its lowest 15 mm
hk = Ph[:, 2] < 1.4851
head_own = (neck.dihedral_deg(bend(Ph, Hw2), Th, hk) - neck.dihedral_deg(Ph, Th, hk)).max()
seam = neck.crease_deg(bend(P, new), T, bend(Ph, Hw2), Th, bend(P, new)[ring][np.argsort(fz["ring_order"])])
assert seam.max() <= head_own, (seam.max(), head_own)
assert np.abs(bend(P, new)[ring] - bend(Ph, Hw2)[:44][fz["pair"][fz["ring_order"]]]).max() < 1e-9  # no gap posed
# the band reaches past the 30 mm shape fade: on a body with Neck 0.5 all down the neck, rows 35 mm and more under
# the ring change too
own5 = np.full((len(P), 2), 0.5)
w5 = neck.skin_fill(P, T, own5, ring, ring_val[ring], head=(Ph, Th, Hw2))[0]
deep = (gd > 0.035) & (gd < neck.WEIGHT_BAND_M)
assert np.abs(w5[deep] - own5[deep]).max() > 0.01, np.abs(w5[deep] - own5[deep]).max()

# a reference body's split: a row with reference vertices near it divides the share of the cols as they do, the other
# bones keep theirs. A row with no reference near stays
rows = np.array([[0.5, 0.3, 0.2], [0.5, 0.3, 0.2]])
ref_X = np.array([[0.0, 0, 0], [0.001, 0, 0], [1.0, 0, 0]])
ref_rows = np.array([[0.0, 0.6, 0.4], [0.0, 0.2, 0.8], [1.0, 0.0, 0.0]])
split, has = neck.ref_split(rows, np.array([[0.0005, 0, 0], [0.5, 0, 0]]), ref_X, ref_rows, [1, 2], 0.005)
assert has.tolist() == [True, False] and np.allclose(split[0], [0.5, 0.2, 0.3]) and np.array_equal(split[1], rows[1])
# held rows: the fill keeps them exactly and fills round them (rows sum to 1, no negatives): the row 5 mm over the held
# row (Neck 0.4) rises towards it
hm = np.isclose(P[:, 2], 1.445)
hr = np.tile([0.6, 0.4], (hm.sum(), 1))
wh, _, rh = neck.skin_fill(P, T, own, ring, ring_val[ring], head=(Ph, Th, Hw2), hold=(hm, hr))
assert rh["held"] == hm.sum() and np.array_equal(wh[hm], hr) and np.array_equal(wh[ring], new[ring])
assert wh.min() >= 0 and np.allclose(wh.sum(1), 1.0)
up5 = np.isclose(P[:, 2], 1.45)
assert wh[up5, 1].mean() > 0.25, wh[up5, 1].mean()  # 0.35 (0.15 if the solve did not read the held rows)

# clavicle shares over a wider band (spread_columns): columns Spine2, Neck, Clavicle. The body's own Clavicle share is
# 0 to 30 mm under the ring and 0.3 from 40 mm down. The 60 mm fill bends its ramp more than the CLAVICLE_BAND_M fill
# (the ramp's largest change of slope over 5 mm rows). The rows keep their sums, Neck stays, the ring keeps the head's
own3 = np.c_[1 - nb, nb, np.zeros(len(P))]
own3[:, 2] = 0.3 * np.clip((1.43 - P[:, 2]) / 0.01, 0, 1)
own3[:, 0] = 1 - own3[:, 1] - own3[:, 2]
Hw3 = np.c_[Hw2, np.zeros(len(Ph))]
rv3 = np.c_[ring_val, np.zeros(len(ring_val))][ring]
n3, g3, _ = neck.skin_fill(P, T, own3, ring, rv3, head=(Ph, Th, Hw3))
w3, g3w, _ = neck.skin_fill(P, T, own3, ring, rv3, band=neck.CLAVICLE_BAND_M, head=(Ph, Th, Hw3))
s3 = neck.spread_columns(n3, w3, [2], 0)
assert np.allclose(s3.sum(1), n3.sum(1)) and np.array_equal(s3[:, 1], n3[:, 1]) and np.array_equal(s3[ring], n3[ring])
assert np.array_equal(s3[:, 2], w3[:, 2]) and s3.min() >= 0


def ramp_bend(Wc):
    """Largest change of slope (share a mm) of a column between neighbouring 5 mm rows down the tube, 0 to 120 mm."""
    zs = np.round(np.unique(np.round(P[:, 2], 5)), 5)
    m = np.array([Wc[np.isclose(P[:, 2], z)].mean() for z in zs])
    keep = zs >= 1.47 - 0.12
    return np.abs(np.diff(np.diff(m[keep]) / 5)).max()


assert ramp_bend(s3[:, 2]) < 0.7 * ramp_bend(n3[:, 2]), (ramp_bend(s3[:, 2]), ramp_bend(n3[:, 2]))
try:  # the column that takes the difference must not go under 0
    neck.spread_columns(np.array([[0.1, 0.9, 0.0]]), np.array([[0.0, 0.9, 0.5]]), [2], 0)
    raise AssertionError("spread_columns took a column under 0")
except ValueError:
    pass

# shoulder reshape: a flat shoulder (a disc at z = 0, 5 mm rows out to 207 mm) meets a head whose neck flares out 50
# degrees from the horizontal into the ring (radius 57 mm, 45 mm higher up), so the joined mesh turns 54.7 degrees at
# the ring. The ring and the shoulder past RESHAPE_M stay at one height, so a move along the normals can only spread
# that turn over a dip under the ring (the neck runs on down into the shoulder). Without the reshape the turn stays
# 54.7 degrees (16.6 a mm); with it no edge turns more than 30 degrees (26.0) or 8 degrees a mm (6.8). 30 degrees is
# just over half the 54.7: the turn is split over two edges or more. It is not "as smooth as the head" (the head's own
# 5 mm rows turn up to 8.8 degrees). The shipped case further down holds the reshape to that. This case runs without
# the hold, the arc and the volume to show the solve alone. The ring, the head and the body past RESHAPE_M stay put.
# The arc window keeps the front still
n_s, r0, r_top = 44, 0.057, 0.045
a_s = 2 * np.pi * np.arange(n_s) / n_s
z_s = np.linspace(0, 0.06, 13)
r_z = r_top + (r0 - r_top) * np.exp(-z_s / (1.19 * (r0 - r_top)))  # 50 degrees from the horizontal at z = 0
hP = np.array([[r * np.cos(t), r * np.sin(t), z] for r, z in zip(r_z, z_s) for t in a_s])
hT = []
for i in range(len(z_s) - 1):
    for k in range(n_s):
        p_, q_ = i * n_s + k, i * n_s + (k + 1) % n_s
        hT += [[p_, q_, q_ + n_s], [p_, q_ + n_s, p_ + n_s]]
hT = np.array(hT)
rad = r0 + np.arange(0, 0.15, 0.005)
bP = np.array([[r * np.cos(t), r * np.sin(t), 0.0] for r in rad for t in a_s])
bT = []
for i in range(len(rad) - 1):
    for k in range(n_s):
        p_, q_ = i * n_s + k, i * n_s + (k + 1) % n_s
        bT += [[p_, q_ + n_s, q_], [p_, p_ + n_s, q_ + n_s]]
bT = np.array(bT)
ring_s = hP[:n_s]


def max_turn(X):
    """Largest angle between two faces of the body and head joined at the ring. Also the largest per mm across."""
    wid, Q, t, E = neck.welded_mesh(np.r_[X, hP], np.r_[bT, hT + len(X)])
    fn = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]])
    fn /= np.linalg.norm(fn, axis=1, keepdims=True)
    fc = Q[t].mean(1)
    ed = {}
    for f_, tri in enumerate(t):
        for i in range(3):
            ed.setdefault(tuple(sorted((tri[i], tri[(i + 1) % 3]))), []).append(f_)
    pairs = np.array([v for v in ed.values() if len(v) == 2])
    ang = np.degrees(np.arccos(np.clip((fn[pairs[:, 0]] * fn[pairs[:, 1]]).sum(1), -1, 1)))
    per_mm = ang / (np.linalg.norm(fc[pairs[:, 0]] - fc[pairs[:, 1]], axis=1) * 1000)
    return ang.max(), per_mm.max()


assert max_turn(bP)[0] > 54.0
sP, sh = neck.shoulder_reshape(bP, bT, ring_s, (hP, hT), hold=0.0, arc=None, volume=False)
turn_deg, turn_mm = max_turn(sP)
assert turn_deg < 30.0 and turn_mm < 8.0, (turn_deg, turn_mm)
d_s = neck.seg_dist(bP, ring_s)
assert np.array_equal(sP[d_s >= neck.RESHAPE_M], bP[d_s >= neck.RESHAPE_M])  # nothing past the region moves
assert np.array_equal(sP[d_s < 1e-9], bP[d_s < 1e-9])  # the ring stays on the head
# the move fades out: the last row inside the region moves under a tenth of the largest move
edge_row = (d_s > neck.RESHAPE_M - 0.006) & (d_s < neck.RESHAPE_M)
assert np.abs(sh[edge_row]).max() < 0.1 * np.abs(sh).max(), (np.abs(sh[edge_row]).max(), np.abs(sh).max())
# C1 at R: the shipped move's last step (the row 85 mm out to 0 at 90) is under half the step before it (80 to 85 mm):
# 0.08 against 0.38 mm. Without the outer taper it is 0.56 against 0.40 mm, a kink in the slope at 90 mm
hf = np.abs(neck.shoulder_reshape(bP, bT, ring_s, (hP, hT))[1])
h80, h85 = (hf[np.isclose(d_s, x)].max() for x in (neck.RESHAPE_M - 0.010, neck.RESHAPE_M - 0.005))
assert h85 < 0.5 * (h80 - h85), (h80, h85)
# hold: the body this close under the ring stays as it was (here the flat rows past it then have nothing to undo)
shh = neck.shoulder_reshape(bP, bT, ring_s, (hP, hT), hold=0.006, arc=None)[1]
assert np.abs(shh[d_s < 0.006]).max() == 0.0
# the arc window: with it the front (0 degrees) does not move, the side (90 degrees) does
sha = neck.shoulder_reshape(bP, bT, ring_s, (hP, hT), hold=0.0)[1]
th_s = np.degrees(np.abs(neck.angles(neck.frame(ring_s), bP)))
assert np.abs(sha[th_s < neck.RESHAPE_ARC_DEG[0]]).max() == 0.0
assert np.abs(sha[np.abs(th_s - 90) < 10]).max() > 0.002
# the shipped settings (hold, arc, volume): past the hold no edge turns more than 10 degrees (9.1) or 2.5 degrees a mm
# (2.0), about the head's own 8.8 degrees (1.8 a mm) between its 5 mm rows. The rows under the hold keep the turn
# they came with (here the full 54.7 degrees between the head and the first body row). The reshape does not reach
# them: the fit owns them (the shipped chain on the flare above keeps the ring turn)
sPd, shd = neck.shoulder_reshape(bP, bT, ring_s, (hP, hT))


def turn_past(X, lo):
    """Largest turn between two body faces whose corners all lie lo or more from the ring, and per mm across."""
    wid, Q, t, E = neck.welded_mesh(X, bT)
    keep = (neck.seg_dist(Q, ring_s)[t] >= lo - 1e-9).all(1)
    fn = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]])
    fn /= np.linalg.norm(fn, axis=1, keepdims=True)
    ed = {}
    for f_, tri in enumerate(t):
        if keep[f_]:
            for i in range(3):
                ed.setdefault(tuple(sorted((tri[i], tri[(i + 1) % 3]))), []).append(f_)
    pairs = np.array([v for v in ed.values() if len(v) == 2])
    ang = np.degrees(np.arccos(np.clip((fn[pairs[:, 0]] * fn[pairs[:, 1]]).sum(1), -1, 1)))
    fc = Q[t].mean(1)
    return ang.max(), (ang / (np.linalg.norm(fc[pairs[:, 0]] - fc[pairs[:, 1]], axis=1) * 1000)).max()


side = np.abs(th_s - 90) < 30
assert np.abs(shd[(d_s < neck.RESHAPE_HOLD_M) & side]).max() == 0.0
assert max_turn(sPd)[0] > 54.0  # the ring rows' turn stays (54.7)
pd_deg, pd_mm = turn_past(sPd, neck.RESHAPE_HOLD_M)
assert pd_deg < 10.0 and pd_mm < 2.5, (pd_deg, pd_mm)
# volume: the shipped reshape moves as much outward as inward (sum of vertex area times the move is 0), the reshape
# without it only digs in (sum < 0)
_, Mv = neck.cotan_laplacian(bP, bT)
vol_on, vol_off = (Mv * shd).sum(), (Mv * neck.shoulder_reshape(bP, bT, ring_s, (hP, hT), volume=False)[1]).sum()
assert abs(vol_on) < 1e-3 * (Mv * np.abs(shd)).sum() and vol_off < -0.2 * (Mv * np.abs(shd)).sum(), (vol_on, vol_off)

# weld_normals: a tent (two faces meeting at 90 degrees along x) with its ridge vertices split in two copies. Both
# copies take one normal, half way between the faces (straight up). A plain vertex of one face takes that face's
tP = np.array([[0.0, 0, 0], [1.0, 0, 0], [0.0, -1, -1], [1.0, -1, -1], [0.0, 1, -1], [1.0, 1, -1],
               [0, 0, 0], [1.0, 0, 0]])
tT = np.array([[0, 2, 3], [0, 3, 1], [6, 7, 5], [6, 5, 4]])
wn = neck.weld_normals(tP, tT)
assert np.allclose(wn[[0, 1, 6, 7]], [0, 0, 1]) and np.allclose(wn[2], [0, -np.sqrt(0.5), np.sqrt(0.5)]), wn

# clamp_turn: a normal 30 degrees off its own comes back to 10 on their great circle, one 5 degrees off stays
own_n = np.array([[0.0, 0, 1], [0.0, 0, 1]])
tgt = np.array([[np.sin(np.radians(30)), 0, np.cos(np.radians(30))],
                [0, np.sin(np.radians(5)), np.cos(np.radians(5))]])
cl = neck.clamp_turn(own_n, tgt, 10.0)
assert np.allclose(cl[0], [np.sin(np.radians(10)), 0, np.cos(np.radians(10))]) and np.allclose(cl[1], tgt[1]), cl

# rasteriser: a right triangle over a 8x8 map, values 0 / 1 / 0 at its corners
ys, xs, vals = neck.raster(np.array([[[0.0, 0.0], [1.0, 0.0], [0.0, 1.0]]]), np.array([[[0.0], [1.0], [0.0]]]), 8, 8)
assert len(ys) == 36, len(ys)  # texel centres inside or on the triangle
u = (xs + 0.5) / 8
assert np.allclose(vals[:, 0], u)

# R3: an ORSS map has a 4th channel. Raven's head ORSS reads about 149 there, Eve's body 111. The band sampler reads
# as many channels as asked (sample_band ch), so the gain and the mirror carry the 4th channel over the ring too
tex4 = np.dstack([tex, np.full(tex.shape[:2] + (1,), 0.25)])
_, cs4 = neck.sample_band(P, T, UVt, tex4, Ft, P[ring][np.argsort(neck.angles(Ft, P[ring]))], -0.015, 0.0,
                          np.random.default_rng(1), ch=4)
assert cs4.shape[1] == 4 and np.allclose(cs4[:, 3], 0.25) and neck.LAYER_CHANNELS["orss"] == 4
g4 = neck.sector_gain(th, np.c_[col + 1, np.full(len(th), 149.0)], th, np.c_[col + 1, np.full(len(th), 111.0)])
assert np.allclose(g4[:, 3], 149 / 111) and np.allclose(g4[:, :3], 1.0)

# R3: box_mean is the mean over a (2r+1)^2 box of the texels in the mask only (other texels are not read)
img = np.arange(25.0).reshape(5, 5, 1)
msk = np.ones((5, 5), bool)
msk[2, 2] = False
bm = neck.box_mean(img, msk, 1)
assert np.isclose(bm[1, 1, 0], np.mean([0, 1, 2, 5, 6, 7, 10, 11])) and np.isclose(bm[0, 0, 0], np.mean([0, 1, 5, 6]))

# R3: match_detail on a synthetic band under a ring. Texels 0.25 mm, rows 0 to 100 mm under the ring. The body's own
# detail (texel noise round a smooth tone) is half as strong as the head detail mirrored into its top 10 mm. Without
# the lift the detail drops by half 5 to 10 mm under the ring (a smooth band). With it the body's own detail is lifted
# to the mirrored strength from DETAIL_M and fades back to its own by COLOUR_FADE_M. The smooth tone (the box mean) stays.
rs = np.random.default_rng(5)
rows, cols = 400, 120
dd = np.repeat(((np.arange(rows) + 0.5) * 0.00025)[:, None], cols, 1)
tone = 0.5 + 0.1 * np.repeat(np.linspace(0, 1, cols)[None], rows, 0)
own = (tone + 0.01 * rs.standard_normal((rows, cols)))[..., None]
mm = 1 - neck.smoothstep((dd - neck.DETAIL_HOLD_M) / (neck.DETAIL_M - neck.DETAIL_HOLD_M))
prov = own + mm[..., None] * (tone[..., None] + 0.02 * rs.standard_normal((rows, cols, 1)) - own)
usedm = np.ones((rows, cols), bool)
ys_, xs_ = np.nonzero(usedm)
band, gd_, info_ = neck.match_detail(own, prov, usedm, ys_, xs_, dd[ys_, xs_], 4)
new_img = own.copy()
new_img[ys_, xs_] = band
hpn = (new_img - neck.box_mean(new_img, usedm, 4))[..., 0]
hpo = (own - neck.box_mean(own, usedm, 4))[..., 0]
hpm = (prov - neck.box_mean(prov, usedm, 4))[..., 0]
rms = lambda h, lo, hi: np.sqrt((h[(dd >= lo) & (dd < hi)] ** 2).mean())
near = rms(hpm, 0.002, 0.005)
assert rms(hpo, 0.010, 0.020) < 0.6 * near  # the smooth band the lift is for
assert 0.85 < rms(hpn, 0.010, 0.020) / near < 1.15, (rms(hpn, 0.010, 0.020), near)
assert 1.5 < gd_[0] < 2.0 and np.array_equal(new_img[dd >= neck.COLOUR_FADE_M], own[dd >= neck.COLOUR_FADE_M])
assert np.abs(neck.box_mean(new_img - own, usedm, 8)).max() < 0.002  # the tone stays

# R3: cross-fade detail. Two unrelated textures of equal detail blended half and half keep only 0.71 of it (a smoother
# ring 4 to 8 mm under the seam). keep_detail scales the blend's detail back by 1 / sqrt(m^2 + (1 - m)^2). Tone stays.
na, nb = (tone + 0.02 * rs.standard_normal((rows, cols)) for _ in range(2))
mh = np.full((rows, cols), 0.5)
mix = (mh * na + (1 - mh) * nb)[..., None]
kept = mix.copy()
kept[ys_, xs_] = neck.keep_detail(mix, usedm, ys_, xs_, mh[ys_, xs_], 4)
hpa = (na[..., None] - neck.box_mean(na[..., None], usedm, 4))[..., 0]
hpx = (mix - neck.box_mean(mix, usedm, 4))[..., 0]
hpk = (kept - neck.box_mean(kept, usedm, 4))[..., 0]
assert rms(hpx, 0, 0.1) < 0.75 * rms(hpa, 0, 0.1) and 0.95 < rms(hpk, 0, 0.1) / rms(hpa, 0, 0.1) < 1.05
assert np.abs(neck.box_mean(kept - mix, usedm, 8)).max() < 0.002
assert np.array_equal(neck.keep_detail(mix, usedm, ys_, xs_, np.ones(len(ys_)), 4), mix[ys_, xs_])  # m 1: as it is
# R3: lift_band is the main() block on a base slot band: the body's own detail lifted on its share of the mirror blend,
# then the blend's loss given back. A synthetic band (texels 0.25 mm, 0 to 80 mm under the ring): the body's own detail
# is half as strong as the head detail mirrored into its top DETAIL_M. Colour and a normal map (in tangent x, y). The
# detail RMS runs on with no step from 0 to 60 mm: every 2.5 mm row band within 12 percent of the one over it, the top
# 10 mm within 15 percent of the head's. Without the lift (the mirror blend alone) the band drops to 0.7 of the head's
# 4 to 8 mm under the ring and to half past DETAIL_M. A texel the mirror read nothing for (m 0) takes the full lift.
def band_rms(img, lo, hi):
    h = (img - neck.box_mean(img, usedm2, 4))
    sel = (dd2 >= lo) & (dd2 < hi)
    return float(np.sqrt((h[sel] ** 2).sum(-1).mean()))


rows2, cols2 = 320, 120
dd2 = np.repeat(((np.arange(rows2) + 0.5) * 0.00025)[:, None], cols2, 1)
usedm2 = np.ones((rows2, cols2), bool)
ys2, xs2 = np.nonzero(usedm2)
d2 = dd2[ys2, xs2]
m2 = 1 - neck.smoothstep((d2 - neck.DETAIL_HOLD_M) / (neck.DETAIL_M - neck.DETAIL_HOLD_M))
for normal in (False, True):
    rs2 = np.random.default_rng(7)
    if normal:  # tangent x, y detail round a slight tilt, as Unreal normal map texels
        own_xy = 0.05 + 0.02 * rs2.standard_normal((rows2 * cols2, 2))
        mir_xy = 0.05 + 0.04 * rs2.standard_normal((rows2 * cols2, 2))
        own2 = neck.encode_normal(own_xy)
        v2 = neck.encode_normal(own_xy + m2[:, None] * (mir_xy - own_xy))
        as_img = lambda t: neck.decode_normal(t)[:, :2].reshape(rows2, cols2, 2)
    else:
        tone2 = 0.5 + 0.1 * np.linspace(0, 1, cols2)[xs2]
        own2 = np.c_[tone2, tone2, tone2] + 0.01 * rs2.standard_normal((rows2 * cols2, 3))
        v2 = own2 + m2[:, None] * (np.c_[tone2, tone2, tone2] + 0.02 * rs2.standard_normal((rows2 * cols2, 3)) - own2)
        as_img = lambda t: t.reshape(rows2, cols2, 3)
    patch2 = own2.reshape(rows2, cols2, 3).copy()
    out2, g2, _ = neck.lift_band(patch2, own2, v2, m2, d2, usedm2, ys2, xs2, 4, normal)
    assert out2.min() >= 0 and out2.max() <= 1 and (g2 > 1.5).all(), g2
    head2 = band_rms(as_img(v2), 0.0, 0.002)
    for img2, want in ((as_img(v2), False), (as_img(out2), True)):
        r2 = [band_rms(img2, lo, lo + 0.0025) for lo in np.arange(0, 0.06, 0.0025)]
        cont = all(0.88 < b / a < 1.12 for a, b in zip(r2, r2[1:])) and all(0.85 < x / head2 < 1.15 for x in r2[:4])
        assert cont == want, (normal, want, np.round(np.array(r2) / head2, 2))
    assert np.array_equal(out2[d2 >= neck.COLOUR_FADE_M], v2[d2 >= neck.COLOUR_FADE_M])
    if not normal:
        assert np.abs(neck.box_mean(as_img(out2) - as_img(v2), usedm2, 8)).max() < 0.002  # the tone stays
        # columns 0 to 11 had no mirror read (v is the body's own there, m 0): they take the whole lift. With the full
        # m there they would get only the 1 - m share of it (the main() slip this guards against)
        hole = (xs2 < 12) & (d2 < neck.DETAIL_M)
        vh, mh0, mh1 = v2.copy(), m2.copy(), m2.copy()
        vh[hole], mh0[hole] = own2[hole], 0
        hole_img = np.zeros((rows2, cols2), bool)
        hole_img[ys2[hole], xs2[hole]] = True
        for mh_, ok_ in ((mh0, True), (mh1, False)):
            o_h, _, _ = neck.lift_band(patch2, own2, vh, mh_, d2, usedm2, ys2, xs2, 4, False)
            hh = (as_img(o_h) - neck.box_mean(as_img(o_h), usedm2, 4))[hole_img & (dd2 >= 0.002) & (dd2 < 0.005) & (xs2.reshape(rows2, cols2) >= 4)]
            assert (0.85 < np.sqrt((hh ** 2).sum(-1).mean()) / head2 < 1.15) == ok_

# R3 fix 2: front_fair on a made-up throat. Head and body are surfaces of revolution round z, the ring (radius 40 mm)
# at z = 0. The head's meridian meets the ring at pitch 40 degrees, turning 0.7 degrees a mm (its pitch falls 0.7 a mm
# going up). The body under the ring turns 40 degrees in its first 6 mm (pitch 40 to 80), back to 60 by 25 mm and
# stays at 60: the shelf the fit left under the front of Raven's ring. With front_fair (arc None, all round) the body's
# faces turn under 2.5 degrees a mm in the first 6 mm (1.2; before 6.7), the first face row lies within 3 degrees of the
# head's pitch at the ring, nothing folds or tips past 90, the ring and the body past FRONT_M stay put and the move
# fades out to the last row under FRONT_M. With the shipped arc the back (180 degrees) does not move
def revolve(rv, n=44):
    a = 2 * np.pi * np.arange(n) / n
    X = np.array([[r * np.cos(t), r * np.sin(t), v] for r, v in rv for t in a])
    Tr = []
    for i in range(len(rv) - 1):
        for k in range(n):
            p_, q_ = i * n + k, i * n + (k + 1) % n
            Tr += [[p_, q_, q_ + n], [p_, q_ + n, p_ + n]]
    return X, np.array(Tr)


def run_down(p_of_mm, stops_mm, r0=0.04):
    """(r, v) at the arc lengths stops_mm down a meridian from (r0, 0) whose pitch at s mm is p_of_mm(s) degrees."""
    s = np.linspace(0, stops_mm[-1], 4001)
    r, v = neck.pitch_curve(np.radians(p_of_mm(s)), stops_mm[-1] / 1000)
    return np.c_[r0 + np.interp(stops_mm, s, r), np.interp(stops_mm, s, v)]


hs = np.linspace(0, 30, 11)  # head rows 3 mm apart up to 30 mm over the ring: going up the pitch falls 0.7 a mm
hrv = run_down(lambda s: 40 - 0.7 * s, hs) * [-1, -1] + [0.08, 0]  # mirrored up: r0 - dr, +dv
fP, fT = revolve(hrv[::-1])
fb = np.r_[np.arange(0, 30, 2.0), np.arange(30, 125, 5.0)]
bpitch = lambda s: np.interp(s, [0, 6, 25, 200], [40, 80, 60, 60])
fbP, fbT = revolve(run_down(bpitch, fb))
fring = fbP[:44]
assert np.allclose(fring, fP[-44:])


def row_pitch(X):
    """Pitch (degrees) and distance under the ring (mm) of each body face row, read at angle 0."""
    rv = X[::44][:, [0, 2]]
    d = np.diff(rv, axis=0)
    return np.degrees(np.arctan2(d[:, 0], -d[:, 1])), (fb[1:] + fb[:-1]) / 2


def row_turn_per_mm(X, upto):
    p_, s_ = row_pitch(X)
    k_ = np.abs(np.diff(p_)) / np.diff(s_)
    return k_[s_[1:] <= upto].max()


assert row_turn_per_mm(fbP, 6.0) > 6.0
ffP, ffh, ffi = neck.front_fair(fbP, fbT, fring, (fP, fT), arc=None)
assert row_turn_per_mm(ffP, 6.0) < 2.5, row_turn_per_mm(ffP, 6.0)
assert abs(row_pitch(ffP)[0][0] - 40.0) < 3.0, row_pitch(ffP)[0][0]
assert np.degrees(ffi[:, 1]).max() < 90.0 and np.all(np.diff(np.hypot(*(ffP[::44][:, [0, 2]] - [0.04, 0]).T)) > 0)
fd = neck.seg_dist(fbP, fring)
assert np.array_equal(ffP[fd < 1e-9], fbP[fd < 1e-9])
assert np.array_equal(ffP[fd >= neck.FRONT_M], fbP[fd >= neck.FRONT_M])
last = (fd < neck.FRONT_M) & (fd > neck.FRONT_M - 0.0055)
assert ffh[last].max() < 0.2 * ffh.max(), (ffh[last].max(), ffh.max())
_, ffa, _ = neck.front_fair(fbP, fbT, fring, (fP, fT))
fth = np.degrees(np.abs(neck.angles(neck.frame(fring), fbP)))
assert ffa[fth > neck.FRONT_ARC_DEG[1]].max() == 0.0 and ffa[fth < 1].max() > 0.002
# R2e / R2f: SBO's own head (head band 60 mm, ruling R76). A head tube on a body tube (radius 5 cm, rows 2.5 mm apart), the ring at z 0 shared. The
# head's Neck share climbs 0.2 to 0.7 in its lowest 20 mm (as the game head's 0.2 to 0.69), the body's falls from
# 0.2 to 0 over 60 mm (R2d). A second head bone rises from 20 mm up (as Ab-NeckSub). A 45 degree twist (LBS) folds
# the head's lowest 60 mm 13.9 degrees. joint_fill solves the Neck share on both sides as one surface.
def jtube(z0, z1, rows, n=32):
    a = 2 * np.pi * np.arange(n) / n
    P = np.array([[0.05 * np.cos(t), 0.05 * np.sin(t), z] for z in np.linspace(z0, z1, rows) for t in a])
    T = []
    for i in range(rows - 1):
        for k in range(n):
            p, q = i * n + k, i * n + (k + 1) % n
            T += [[p, q, q + n], [p, q + n, p + n]]
    return P, np.array(T)


def jweights(z, on_head):
    if on_head:
        nk, sb = 0.2 + 0.5 * np.clip(z / 0.02, 0, 1), 0.3 * neck.smoothstep((z - 0.02) / 0.03)
    else:
        nk, sb = 0.2 * (1 - neck.smoothstep(-z / 0.06)), 0 * z
    return np.c_[1 - nk - sb, nk, sb]


def jrise(P, T, Wt, keep, deg=45.0):
    t = np.radians(deg)
    R = np.array([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]])
    return (neck.dihedral_deg(P + Wt[:, 1:2] * (P @ R.T - P), T, keep) - neck.dihedral_deg(P, T, keep)).max()


assert neck.HEAD_BAND_M == 0.06, neck.HEAD_BAND_M
# 100 mm of body band is Schizo's pick (R4b): at 120 mm the tendon band 3 to 6 mm under the ring is stronger in a 45
# degree turn (side near 7.35 against 6.37), at 90 mm and under soft patches show on the neck
assert neck.JOINT_BAND_M == 0.10, neck.JOINT_BAND_M
jbP, jbT = jtube(-0.2, 0.0, 81)
jhP, jhT = jtube(0.0, 0.09, 37)
jbW, jhW = jweights(jbP[:, 2], False), jweights(jhP[:, 2], True)
jhk, jbk = jhP[:, 2] < neck.HEAD_BAND_M + 1e-9, jbP[:, 2] > -0.03 - 1e-9
head_before, body_before = jrise(jhP, jhT, jhW, jhk), jrise(jbP, jbT, jbW, jbk)
assert head_before > 12.0, head_before
jbw, jhw, jgd, jhd, jrep = neck.joint_fill(jbP, jbT, jbW, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW), [1], 0, [2])
head_after, body_after = jrise(jhP, jhT, jhw, jhk), jrise(jbP, jbT, jbw, jbk)
# the bound (R2e brief): the head's lowest 60 mm fold no more than the body band's 30 mm under the ring. The joint
# field spreads the 0.5 climb over the 160 mm the bands span in place of 20 mm, so the head's fold falls by four or more
assert head_after <= body_after and head_after < 0.25 * head_before, (head_after, body_after, head_before)
assert body_after < 2 * body_before, (body_after, body_before)
# nothing past HEAD_BAND_M on the head or JOINT_BAND_M on the body changes (exact), the rings agree, rows sum to 1
assert np.array_equal(jhw[jhP[:, 2] >= neck.HEAD_BAND_M - 1e-9], jhW[jhP[:, 2] >= neck.HEAD_BAND_M - 1e-9])
assert np.array_equal(jbw[jbP[:, 2] <= -neck.JOINT_BAND_M + 1e-9], jbW[jbP[:, 2] <= -neck.JOINT_BAND_M + 1e-9])
# the same in millimetres: the row 100 mm under the ring keeps its own weights, the row 97.5 mm under it takes the field
assert np.array_equal(jbw[jbP[:, 2] < -0.0999], jbW[jbP[:, 2] < -0.0999])
assert np.abs(jbw - jbW)[np.abs(jbP[:, 2] + 0.0975) < 1e-9].max() > 0
assert np.array_equal(jhw[np.abs(jhP[:, 2]) < 1e-9], jbw[np.abs(jbP[:, 2]) < 1e-9])
assert np.allclose(jhw.sum(1), 1) and np.allclose(jbw.sum(1), 1) and jhw.min() >= 0 and jbw.min() >= 0
assert jbw[:, 2].max() == 0.0  # the head-only bone stays off the body
# C1 at the ring: the Neck share's slope over the row under the ring and the row over it agree within 30 percent
s_dn = (jbw[np.abs(jbP[:, 2]) < 1e-9, 1].mean() - jbw[np.abs(jbP[:, 2] + 0.0025) < 1e-9, 1].mean()) / 0.0025
s_up = (jhw[np.abs(jhP[:, 2] - 0.0025) < 1e-9, 1].mean() - jhw[np.abs(jhP[:, 2]) < 1e-9, 1].mean()) / 0.0025
assert abs(s_up - s_dn) < 0.3 * abs(s_dn), (s_dn, s_up)
assert jhd[jhP[:, 2] > 0.0299].min() > 0.0299 and jgd[jbP[:, 2] < -0.0999].min() > 0.0999
# R2f: the head bone's share runs across the ring (RING_BONES) on the body to RING_BAND_M only. Solved on the head
# only (head_cols) it leaves the ring with a slope over it and none under it: a head-only nod creases the ring. Across
# the ring it is C1. Past RING_BAND_M under the ring the body keeps its own share (none), so a head-only move does not
# bend the body's 30-60 mm band
assert neck.RING_BONES == ("Bip001-Head",) and neck.RING_BAND_M == 0.03, (neck.RING_BONES, neck.RING_BAND_M)
assert "Bip001-Head" not in neck.HEAD_ONLY_BONES + neck.JOINT_BONES, neck.HEAD_ONLY_BONES


def jslopes(bw, hw, c):
    dn = (bw[np.abs(jbP[:, 2]) < 1e-9, c].mean() - bw[np.abs(jbP[:, 2] + 0.0025) < 1e-9, c].mean()) / 0.0025
    up = (hw[np.abs(jhP[:, 2] - 0.0025) < 1e-9, c].mean() - hw[np.abs(jhP[:, 2]) < 1e-9, c].mean()) / 0.0025
    return dn, up


h_dn, h_up = jslopes(jbw, jhw, 2)
assert h_dn == 0.0 and h_up > 0.5, (h_dn, h_up)
jbw2, jhw2, _, _, jrep2 = neck.joint_fill(jbP, jbT, jbW, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW), [1], 0, [],
                                          ring_cols=[2])
j_dn, j_up = jslopes(jbw2, jhw2, 2)
assert j_dn > 0.5 and abs(j_up - j_dn) < 0.3 * j_dn, (j_dn, j_up)
assert jbw2[jbP[:, 2] <= -neck.RING_BAND_M + 1e-9, 2].max() == 0.0 and jbw2[:, 2].max() > 0.0
assert np.array_equal(jbw2[:, 1], jbw[:, 1]) and jrep2["ring_band_mm"] == 30.0
assert np.array_equal(jhw2[jhP[:, 2] >= neck.HEAD_BAND_M - 1e-9], jhW[jhP[:, 2] >= neck.HEAD_BAND_M - 1e-9])
assert np.array_equal(jbw2[jbP[:, 2] <= -neck.JOINT_BAND_M + 1e-9], jbW[jbP[:, 2] <= -neck.JOINT_BAND_M + 1e-9])
assert np.array_equal(jhw2[np.abs(jhP[:, 2]) < 1e-9], jbw2[np.abs(jbP[:, 2]) < 1e-9])
assert np.allclose(jhw2.sum(1), 1) and np.allclose(jbw2.sum(1), 1) and jbw2.min() >= 0
# R4: the report holds per set of columns the plain solve's lowest value and the rows held at 0 (none here)
assert (jrep2["cut_min_cols"], jrep2["cut_min_ring_cols"], jrep2["zeroed_cols"], jrep2["zeroed_ring_cols"]) == \
    (0.0, 0.0, 0, 0), jrep2
# a column in two sets (or the column that takes the rest) raises
for c_, h_, r_, i_ in (([1], [1], [], 0), ([1], [], [1], 0), ([1], [2], [2], 0), ([1], [2], [], 2)):
    try:
        neck.joint_fill(jbP, jbT, jbW, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW), c_, i_, h_, ring_cols=r_)
        raise AssertionError(f"overlapping sets ran: {c_} {h_} {r_} {i_}")
    except ValueError as e:
        assert "overlap" in str(e), e
# a head share that climbs steeply at the head band's top (0.3 over 40 to 80 mm): a plain solve dips under 0 near
# the ring (-0.011). A cut to 0 leaves a kink where the share leaves 0 (second difference 0.0031 per 2.5 mm row);
# held at 0 and solved again it leaves 0 with no kink (the largest second difference is the band's top, 0.0014)
jzW = jhW.copy()
jzW[:, 2] = 0.3 * np.clip((jhP[:, 2] - 0.04) / 0.04, 0, 1)
jzW[:, 0] = 1 - jzW[:, 1] - jzW[:, 2]
jbz, jhz, _, _, jrz = neck.joint_fill(jbP, jbT, jbW, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jzW), [1], 0, [],
                                      ring_cols=[2])
assert -0.012 < jrz["cut_min_ring_cols"] < -0.009 and jrz["zeroed_ring_cols"] > 0, jrz
assert jhz.min() >= 0 and jbz.min() >= 0
jzs = np.r_[np.unique(jbP[:, 2]), np.unique(jhP[:, 2])[1:]]
jzp = np.r_[[jbz[np.abs(jbP[:, 2] - a) < 1e-9, 2].mean() for a in np.unique(jbP[:, 2])],
            [jhz[np.abs(jhP[:, 2] - a) < 1e-9, 2].mean() for a in np.unique(jhP[:, 2])[1:]]]
jzm = (jzs > -0.035) & (jzs < 0.0501)
assert np.abs(np.diff(jzp[jzm], 2)).max() < 0.002, np.abs(np.diff(jzp[jzm], 2)).max()
# main's joint step (head_joint): the bone sets by name, the head bone across the ring to RING_BAND_M, Ab-NeckSub on
# the head only. Round the sides the head rows go back to the head's own weights from 27 to 48 mm up the head (R4: a
# darker pocket under the chin than R2d). The front midline keeps the solved rows (R4 fix: the throat profile turned
# a corner where they went back) and so does the back (the nape lines of the game head)
jcol = {"Bip001-Spine2": 0, "Bip001-Neck": 1, "Ab-NeckSub": 2, "Bip001-Head": 3}
jhH = 0.1 * neck.smoothstep(jhP[:, 2] / 0.03) * (1 + 0.1 * np.sin(7 * np.arctan2(jhP[:, 1], jhP[:, 0])))
jhW4 = np.c_[jhW[:, 0], jhW[:, 1] - jhH, jhW[:, 2], jhH]  # uneven round the head: a blend there rounds unless it is exact
jbW4 = np.c_[jbW, np.zeros(len(jbW))]
jbw4, jhw4, _, jhd4, jrep4 = neck.head_joint(jbP, jbT, jbW4, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW4), jcol)
assert jrep4["ring_band_mm"] == 30.0 and "cut_min_ring_cols" in jrep4 and "cut_min_head_cols" in jrep4, jrep4
assert jbw4[:, 2].max() == 0.0 and jbw4[np.abs(jbP[:, 2] + 0.01) < 1e-9, 3].min() > 0.0
assert jbw4[jbP[:, 2] <= -neck.RING_BAND_M + 1e-9, 3].max() == 0.0
# the head's ring rows are cut to MAX_INFLUENCES here, the body's later in main by the same prune_rows
assert np.array_equal(jhw4[np.abs(jhP[:, 2]) < 1e-9], neck.prune_rows(jbw4[np.abs(jbP[:, 2]) < 1e-9]))
jth = np.degrees(np.abs(np.arctan2(jhP[:, 1], jhP[:, 0])))  # 0 at the front (+x)
ja = neck.HEAD_OWN_ARC_DEG
# R4b: from 10 to 30 degrees the 100 mm body band left the pocket under the chin a level darker than at 120 mm (89, 90)
assert ja == (9.0, 28.0, 100.0, 130.0), ja
# From 27 to 48 mm, not 30 to 45: the soft fold beside the pocket is then no deeper than it was at 120 mm
assert neck.HEAD_OWN_M == (0.027, 0.048), neck.HEAD_OWN_M
jfront, jside, jback = jth < ja[0] - 1, (jth > ja[1] + 1) & (jth < ja[2] - 1), jth > ja[3] + 1
jup = (jhd4 >= neck.HEAD_OWN_M[1]) & (jhd4 < neck.HEAD_BAND_M)
_, jhs4, _, _, _ = neck.joint_fill(jbP, jbT, jbW4, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW4), [1], 0, [2],
                                   ring_cols=[3])
assert (jside & jup).sum() > 20 and np.array_equal(jhw4[jside & jup], jhW4[jside & jup])
# the front and the back keep the solved rows from half way up the blend, not only past its end
jhalf = (jhd4 >= sum(neck.HEAD_OWN_M) / 2) & (jhd4 < neck.HEAD_BAND_M)
for jm in (jfront, jback):
    assert (jm & jhalf).sum() > 5 and np.abs(jhs4 - jhW4)[jm & jhalf].max() > 0.01
    assert np.abs(jhw4[jm & jhalf] - jhs4[jm & jhalf]).max() < 1e-3
# in the fades round the head (HEAD_OWN_ARC_DEG 1st to 2nd and 3rd to 4th angle) the rows lie part way between
for jlo, jhi in ((ja[0] + 2, ja[1] - 2), (ja[2] + 2, ja[3] - 2)):
    jm = (jth > jlo) & (jth < jhi) & jup & (np.abs(jhs4 - jhW4).max(1) > 0.01)
    jt = ((jhw4 - jhs4) * (jhW4 - jhs4)).sum(1)[jm] / ((jhW4 - jhs4) ** 2).sum(1)[jm]
    assert jm.sum() > 3 and jt.min() > 0.01 and jt.max() < 0.99, (jm.sum(), jt.min(), jt.max())
# under HEAD_OWN_M[0] the solved rows stay everywhere
jlow = (jhd4 < neck.HEAD_OWN_M[0]) & (jhd4 > 0.005)
assert np.abs(jhw4[jlow] - jhs4[jlow]).max() < 1e-3
assert np.allclose(jhw4.sum(1), 1) and (jhw4 > 0).sum(1).max() <= neck.MAX_INFLUENCES
jpast = jhd4 >= neck.HEAD_BAND_M - 1e-9  # past the head band no row changes, not even by rounding
# head_own_rows counts the rows the front blend changed, none of them past the band
assert 0 < jrep4["head_own_rows"] <= (jhw4 != jhs4).any(1).sum(), jrep4["head_own_rows"]
assert np.array_equal(jhw4[jpast], jhW4[jpast]), np.abs(jhw4[jpast] - jhW4[jpast]).max()
# R4b: the body and the head are two meshes. An engine that rebuilds normals from the posed faces reads only one side's
# faces at the ring, so a bend of the weights there turns the two sides' normals apart: a thin line on the ring. The
# weights here climb faster over the ring than under it (the first head row holds 0.01 more Neck share). ring_match
# moves the shares near the ring until both sides turn alike. Read here from the posed tubes themselves (weld_normals)
rmb, rmh = jbw4.copy(), jhw4.copy()
rk = np.abs(jhP[:, 2] - 0.0025) < 1e-9
rmh[rk] += [-0.01, 0.01, 0, 0]
rgroup, rpiv = [0, 1, 0, 2], [np.array([-0.02, 0, -0.03]), np.array([-0.01, 0, 0.08])]
rring, rhring = np.abs(jbP[:, 2]) < 1e-9, np.abs(jhP[:, 2]) < 1e-9
rnorm = np.c_[jbP[:, :2] / 0.05, np.zeros(len(jbP))]


def rapart(bw, hw, pose):
    """Largest angle (degrees) between the body's and the head's own normal over the posed ring."""
    M = neck.pose_matrices(neck.RING_POSES[pose], rpiv)
    n = []
    for P_, T_, W_, k_ in ((jbP, jbT, bw, rring), (jhP, jhT, hw, rhring)):
        Y = sum(W_[:, c:c + 1] * (P_ @ M[g_][:, :3].T + M[g_][:, 3]) for c, g_ in enumerate(rgroup))
        n.append(neck.vertex_normals(Y, T_)[k_])
    return np.degrees(np.arccos(np.clip((n[0] * n[1]).sum(1), -1, 1))).max()


# pose_matrices: a head-only turn leaves the Neck's bones, the Head follows the Neck and each pivot is a fixed point
rM = neck.pose_matrices(((0, 2, 90), (1, 1, 30)), rpiv)
assert np.allclose(rM[0], np.eye(4)[:3]) and np.allclose(rM[1] @ np.r_[rpiv[0], 1], rpiv[0])
assert np.allclose(rM[1][:, :3] @ [1, 0, 0], [0, 1, 0]) and np.allclose(rM[2] @ np.r_[rpiv[1], 1], rM[1] @ np.r_[rpiv[1], 1])
assert np.allclose(neck.pose_matrices(((1, 2, 45),), rpiv)[1], np.eye(4)[:3])
rmatch = lambda b_, h_, into=0: neck.ring_match(jbP, jbT, b_, rring, (jhP, jhT, h_), rnorm, rgroup, rpiv, [1, 3], into)  # noqa: E731
rb, rh, rrep = rmatch(rmb, rmh)
for pose in ("turn_l45", "chin_up30", "chin_down30", "tilt20", "turn_l45h"):
    r0, r1 = rapart(rmb, rmh, pose), rapart(rb, rh, pose)
    assert r1 < 0.1 and (r0 > 4.0 or pose == "turn_l45h" and r0 > 0.3), (pose, r0, r1)
    assert abs(rrep["split_deg_before"][pose] - r0) < 0.05 and abs(rrep["split_deg"][pose] - r1) < 0.05, (pose, rrep)
# exact past the bands, the ring rows agree, the Head share under RING_MATCH_ROOT_M and the other bones stay
assert (neck.RING_MATCH_BODY_M, neck.RING_MATCH_HEAD_M, neck.RING_MATCH_ROOT_M) == (0.07, 0.012, 0.02)
assert np.array_equal(rb[jbP[:, 2] < -0.0699], rmb[jbP[:, 2] < -0.0699]) and not np.array_equal(rb, rmb)
assert np.array_equal(rh[jhP[:, 2] > 0.0124], rmh[jhP[:, 2] > 0.0124])
assert np.array_equal(rb[jbP[:, 2] < -0.0199, 3], rmb[jbP[:, 2] < -0.0199, 3])
assert np.array_equal(rb[:, 2], rmb[:, 2]) and np.abs(rh[:, 2] - rmh[:, 2]).max() < 1e-12
assert np.array_equal(neck.prune_rows(rb[rring]), rh[rhring])
assert np.allclose(rb.sum(1), 1) and np.allclose(rh.sum(1), 1) and rb.min() >= 0 and rh.min() >= 0
# a bend it cannot take out within its limits raises (0.05 more on the first head row)
rbad = rmh.copy()
rbad[rk] += [-0.04, 0.04, 0, 0]
try:
    rmatch(rmb, rbad)
    raise AssertionError("normals over RING_SPLIT_MAX_DEG apart passed")
except ValueError as e:
    assert "turn apart" in str(e), e
# held rows too few to close the solve (a 1 mm margin, rows 2.5 mm apart) raise
try:
    neck.joint_fill(jbP, jbT, jbW, np.abs(jbP[:, 2]) < 1e-9, (jhP, jhT, jhW), [1], 0, [2], margin=0.001)
    raise AssertionError("a 1 mm margin ran")
except ValueError as e:
    assert "margin" in str(e), e
# a 30 degree bend (about x through the ring centre) on the same tubes: joint_fill keeps the head's lowest 60 mm under
# the body's 30 mm band and the body 30-60 mm band within R2d's plus 0.5 degrees (R2b2's gate margin)
def jedges(T):
    k = np.sort(np.r_[T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]], 1)
    f = np.tile(np.arange(len(T)), 3)
    o = np.lexsort((k[:, 1], k[:, 0]))
    k, f = k[o], f[o]
    s = (k[1:] == k[:-1]).all(1)
    return k[1:][s], f[:-1][s], f[1:][s]


def jrot(deg):
    t = np.radians(deg)
    M = np.eye(4)
    M[1:3, 1:3] = [[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]]
    return M


def jband(P, T, W, keep, M):
    """Largest dihedral rise (degrees) over the edges with both ends in keep, posed by the bone matrices M per column
    (the edges of the rest topology: a weld of the posed points could pair them differently)."""
    X = sum(W[:, c:c + 1] * (P @ M[c][:3, :3].T + M[c][:3, 3]) for c in range(W.shape[1]))
    ek, f1, f2 = jedges(T)

    def angle(Y):
        n = np.cross(Y[T[:, 1]] - Y[T[:, 0]], Y[T[:, 2]] - Y[T[:, 0]])
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        return np.degrees(np.arccos(np.clip((n[f1] * n[f2]).sum(1), -1, 1)))
    return (angle(X) - angle(P))[keep[ek].all(1)].max()


BEND = [np.eye(4), jrot(30), np.eye(4)]
jb60 = (jbP[:, 2] <= -0.03 + 1e-9) & (jbP[:, 2] > -0.06 - 1e-9)
bend_ref = jband(jbP, jbT, jbW, jb60, BEND)
bend = [jband(jhP, jhT, jhw, jhk, BEND), jband(jbP, jbT, jbw, jbk, BEND), jband(jbP, jbT, jbw, jb60, BEND)]
assert jband(jhP, jhT, jhW, jhk, BEND) > 30.0 and bend[0] <= bend[1] and bend[2] <= bend_ref + 0.5, (bend, bend_ref)
# the head skeleton: glb_joints reads a skin's joints (names, parents, world matrices from the node TRS and matrices),
# joint_frames maps glb joint frames into the armature with the one axis change the shared bones give
import json  # noqa: E402
import struct  # noqa: E402
import tempfile  # noqa: E402
q90 = [0, 0, np.sin(np.pi / 4), np.cos(np.pi / 4)]  # 90 degrees about z (x, y, z, w)
assert np.allclose(neck.quat_matrix(q90), [[0, -1, 0], [1, 0, 0], [0, 0, 1]])
gj = {"nodes": [{"name": "root", "children": [1]}, {"name": "Neck", "translation": [0, 1, 0], "rotation": q90,
                 "children": [2, 3]}, {"name": "Head", "translation": [1, 0, 0], "scale": [2, 2, 2]},
                {"name": "Sock", "matrix": [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0.5, 1]}],
      "skins": [{"joints": [1, 2, 3]}]}
js = json.dumps(gj).encode()
js += b" " * (-len(js) % 4)
with tempfile.TemporaryDirectory() as tmp:
    gp = os.path.join(tmp, "j.glb")
    with open(gp, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 20 + len(js)) + struct.pack("<II", len(js), 0x4E4F534A) + js)
    gn, gpar, gw = neck.glb_joints(gp)
assert gn == ["Neck", "Head", "Sock"] and gpar == ["", "Neck", "Neck"], (gn, gpar)
assert np.allclose(gw[1][:3, 3], [0, 2, 0]) and np.allclose(gw[1][:3, :3], 2 * neck.quat_matrix(q90))
assert np.allclose(gw[2][:3, 3], [0, 1, 0.5])
amw_t = np.eye(4)
amw_t[:3, 3] = [0.1, 0, 0]
Ct = np.eye(4)
Ct[:3, :3] = neck.quat_matrix([0, np.sin(0.3), 0, np.cos(0.3)])
sw_t = np.array([np.eye(4), gw[0]])
sl_t = [np.linalg.inv(amw_t) @ neck.GLTF_TO_BLENDER @ w @ Ct for w in sw_t]
fr_t, sp_t = neck.joint_frames(amw_t, sl_t, sw_t, gw)
assert sp_t < 1e-12 and np.allclose(fr_t[2], np.linalg.inv(amw_t) @ neck.GLTF_TO_BLENDER @ gw[2] @ Ct)
sl_t[1] = sl_t[1] @ np.diag([1, -1, -1, 1.0])
assert neck.joint_frames(amw_t, sl_t, sw_t, gw)[1] > 1e-4  # two axis changes: the spread shows it
pr = neck.prune_rows(np.array([[0.5, 0.3, 0.15, 0.04, 0.01, 5e-5]]), n=4)
assert np.allclose(pr, [[0.5, 0.3, 0.15, 0.04, 0, 0]] / np.float64(0.99)), pr
# head_rows: the head rows near the ring take every copy of a split vertex. Vertex 3 is a copy of vertex 2 (a UV
# split) and sits only in a triangle past reach: without it the two copies got different rows (R2e fix round 2)
hrP = np.array([[0, 0, 0.001], [0.01, 0, 0.001], [0, 0, 0.02], [0, 0, 0.02], [0.01, 0, 0.04], [0, 0, 0.04]])
hring = np.array([[0, 0, 0], [0.1, 0, 0], [0.1, 0.1, 0], [0, 0.1, 0.0]])
assert neck.head_rows(hrP, np.array([[0, 1, 2], [3, 4, 5]]), hring, 0.01).tolist() == [0, 1, 2, 3]
assert neck.head_rows(hrP, np.array([[0, 1, 2], [3, 4, 5]]), hring, 0.05).tolist() == [0, 1, 2, 3, 4, 5]


# keep_glb_normals on a stand-in for a Blender mesh: the glTF import's 16-bit custom normal is replaced by the glb's
# float normals, read back bit for bit (R2f fix: the shipped head was up to 0.13 deg off the glb's NORMAL)
class FakeAttr:
    def __init__(self, kind, vals):
        self.data_type, self.vals = kind, vals
        self.data = self

    def foreach_set(self, _key, flat):
        self.vals = np.asarray(flat, np.float32).reshape(-1, 3)


class FakeAttrs(dict):
    def new(self, name, kind, domain):
        assert domain == "CORNER"
        self[name] = FakeAttr(kind, None)
        return self[name]

    def remove(self, a):
        del self[next(k for k, v in self.items() if v is a)]


class FakeSeq(list):
    def __init__(self, flat, n):
        super().__init__([0] * n)
        self.flat = flat

    def foreach_get(self, _key, out):
        out[:] = self.flat()


class FakeMesh:
    def __init__(self, co, lv, cn, lossy=False):
        self.attributes = FakeAttrs(custom_normal=FakeAttr("INT16_2D", np.round(cn * 300) / 300))
        self.vertices = FakeSeq(co.ravel, len(co))
        self.loops = FakeSeq(lambda: lv, len(lv))
        # lossy: a read-back that is not the value set
        self.corner_normals = FakeSeq(lambda: (self.attributes["custom_normal"].vals * (1 + 1e-6 * lossy)).ravel(), 0)

    def update(self):
        pass


kP = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0]], float)
kN = np.array([[0.1, 0.2, 0.97], [0.3, -0.1, 0.94], [-0.2, 0.05, 0.977], [0, 0, 1]], np.float32).astype(float)
klv = np.array([0, 1, 2, 1, 3, 2])
km = FakeMesh(kP.astype(np.float32), klv, kN[klv])
assert neck.keep_glb_normals(km, kP, kN) == 6
assert km.attributes["custom_normal"].data_type == "FLOAT_VECTOR"
assert (km.attributes["custom_normal"].vals == kN.astype(np.float32)[klv]).all()
for bad in (FakeMesh(kP[[1, 0, 2, 3]].astype(np.float32), klv, kN[klv]), FakeMesh(kP.astype(np.float32), klv, kN[klv], True)):
    try:
        neck.keep_glb_normals(bad, kP, kN)
        raise AssertionError("keep_glb_normals took a wrong vertex order or a lossy read-back")
    except ValueError:
        pass

# R4c: level_midline on a flat throat with pores whose normal map tilts apart on the two sides of the middle column
# (texels 0.25 mm, rows z 1.38 to 1.44 m, 51 mm wide, body y to the left of the map's middle)
mw_, mt_ = 512, 0.00025
mz_ = 1.38 + (np.arange(mw_) + 0.5 - 100) * mt_  # the body height of each map row
mu_ = np.array([[0.3, 100 / 512], [0.7, 100 / 512], [0.7, 340 / 512], [0.3, 340 / 512]])
mX_ = np.c_[np.full(4, 0.03), (0.5 - mu_[:, 0]) * mw_ * mt_, 1.38 + (mu_[:, 1] * mw_ - 100) * mt_]
mT_ = np.array([[0, 1, 2], [0, 2, 3]])
md_ = np.arange(mw_) + 0.5 - mw_ / 2  # texels right of the midline
pores = np.random.default_rng(7).normal(0, 0.02, (mw_, mw_, 2))
vee = -0.1 * np.sign(md_) * np.exp(-np.abs(md_) / 60)
mxy = pores + np.stack([np.tile(vee, (mw_, 1)), np.zeros((mw_, mw_))], 2)
mimg = np.dstack([neck.encode_normal(mxy.reshape(-1, 2)).reshape(mw_, mw_, 3), np.ones((mw_, mw_))])
mout, mrep = neck.level_midline(mimg, mu_[mT_], mX_[mT_])
mlev = neck.decode_normal(mout.reshape(-1, 4)[:, :3])[:, :2].reshape(mw_, mw_, 2)
throat = (mz_ > neck.MIDLINE_Z_M[1]) & (mz_ < 1.44)
col_ = lambda a, lo, hi: a[throat][:, (md_ > lo) & (md_ < hi), 0].mean()  # noqa: E731
assert abs(col_(mxy, 0, 3) - col_(mxy, -3, 0)) > 0.19  # 11 degrees
assert abs(col_(mlev, 0, 3) - col_(mlev, -3, 0)) < 0.01, (col_(mlev, 0, 3), col_(mlev, -3, 0))
prof = mlev[throat][..., 0].mean(0)[np.abs(md_) < 80]
assert np.abs(np.diff(np.convolve(prof, np.ones(5) / 5, "valid"))).max() < 0.008  # no new step: 0.1 over 48 texels
# the pores stay: what is left of them after the smooth tilt is taken off
inner_ = np.abs(md_) < 48
left = (mlev - mxy)[throat][:, inner_]
assert (left - left.mean(0)).std() < 0.2 * 0.02, (left - left.mean(0)).std()
# past MIDLINE_HALF_M, under MIDLINE_Z_M, off the mesh and in the 4th channel nothing changes
same = (mout == mimg).all(2)
assert same[:, np.abs(md_) > neck.MIDLINE_HALF_M / mt_ + 1].all() and same[(mz_ < neck.MIDLINE_Z_M[0]) | (mz_ > 1.44)].all()
assert (mout[..., 3] == mimg[..., 3]).all() and 10 < mrep["jump_deg_max"] < 14, mrep
assert abs(mrep["texel_mm"] - 0.25) < 1e-6, mrep
fade_ = (mz_ > neck.MIDLINE_Z_M[0]) & (mz_ < neck.MIDLINE_Z_M[1])
assert np.abs(np.diff(np.abs((mlev - mxy)[fade_][:, inner_, 0]).mean(1))).max() < 0.01
try:
    neck.level_midline(mimg, mu_[mT_], mX_[mT_] * [-1, 1, 1])  # a back
    raise AssertionError("level_midline took a map with no front midline")
except ValueError:
    pass
print("closet_neck_test ok")
