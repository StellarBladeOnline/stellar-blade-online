#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/neck.py on made-up rings: a body tube of radius 4.64 cm open at the top (44 vertices a ring) and a
head ring of radius 4.46 cm, 0.5 cm lower, tilted 3 degrees, short at the back by 0.9 cm. After the fit the body's
top ring lies on the head ring (gap 0.02 mm or less both ways), no vertex past the fade moves, the move fades out down
the neck, the ring takes the head's weights and normals and the fade blends them into the body's. The colour band
rasteriser fills each texel of a UV triangle with the values at its corners blended by its barycentric weights.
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


P, T = tube(0.0464, 1.30, 1.47, 35)  # rings 5 mm apart
H = head_ring()
BAND = 0.03
fit = neck.fit(P, T, H, BAND)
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
fit40 = neck.fit(P, T, H40, BAND)
assert fit40["pair"] is None
assert max(neck.ring_gap(fit40["new"][fit40["ring_mask"]], H40, fit40["frame"])[:1]) <= 2e-5

# rasteriser: a right triangle over a 8x8 map, values 0 / 1 / 0 at its corners
ys, xs, vals = neck.raster(np.array([[[0.0, 0.0], [1.0, 0.0], [0.0, 1.0]]]), np.array([[[0.0], [1.0], [0.0]]]), 8, 8)
assert len(ys) == 36, len(ys)  # texel centres inside or on the triangle
u = (xs + 0.5) / 8
assert np.allclose(vals[:, 0], u)
print("closet_neck_test ok")
