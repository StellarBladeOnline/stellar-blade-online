#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/swatches.py: flatten, fine_only, make_seamless, height_to_normal_dx and orm_pack on synthetic arrays."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from swatches import blur, fine_only, flatten, height_to_normal_dx, make_seamless, orm_pack  # noqa: E402

rng = np.random.default_rng(7)
n = 256
x = np.linspace(0, 1, n)

# a lighting ramp over fine noise flattens to its mean colour, the noise stays
noise = 0.03 * rng.standard_normal((n, n, 3))
ramp = (0.2 + 0.6 * x)[None, :, None] * np.array([1.0, 0.8, 0.6]) + noise
flat = flatten(np.clip(ramp, 0, 1), 32)
cols = flat.mean(axis=0)  # per column mean: the ramp is along x
assert cols.std(axis=0).max() < 0.01, cols.std(axis=0)
assert np.allclose(flat.mean(axis=(0, 1)), ramp.mean(axis=(0, 1)), atol=0.02), flat.mean(axis=(0, 1))
assert (flat - cols[None]).std() > 0.02  # the detail survives

# a tile whose opposite edges do not meet: after make_seamless the wrap step is as small as a step inside
field = blur(rng.standard_normal((n, n)), 3)  # stationary detail, plus a ramp so opposite edges differ
img = 0.5 + 0.15 * field / field.std() + 0.3 * (x[:, None] - x[None, :])
img = np.repeat(img[..., None], 3, axis=2)


def wrap_step(a, axis):
    return np.abs(np.take(a, 0, axis) - np.take(a, -1, axis)).mean()


def inner_step(a, axis):
    return np.abs(np.diff(a, axis=axis)).mean()


for axis in (0, 1):
    assert wrap_step(img, axis) > 10 * inner_step(img, axis), (wrap_step(img, axis), inner_step(img, axis))
s = make_seamless(img)
for axis in (0, 1):
    assert wrap_step(s, axis) < 2 * inner_step(s, axis), (axis, wrap_step(s, axis), inner_step(s, axis))
sx = make_seamless(img, "x")
assert wrap_step(sx, 1) < 2 * inner_step(sx, 1)
assert wrap_step(sx, 0) > 5 * inner_step(sx, 0)  # x only: the rows still do not meet
assert abs(s.std() - img.std()) < 0.3 * img.std()  # the blend keeps the contrast

# fine_only: a tiling blotch and a patch of doubled fine contrast go; the mean colour and the fine weave stay
yy, xx = np.mgrid[0:n, 0:n]
weave = 0.04 * np.sin(2 * np.pi * xx / 4) * np.sin(2 * np.pi * yy / 4)
blotch = 0.1 * np.cos(2 * np.pi * xx / n) * np.cos(2 * np.pi * yy / n)
gain = np.where((abs(xx - 64) < 56) & (abs(yy - 64) < 56), 2.0, 1.0)
src = np.repeat((0.5 + blotch + gain * weave)[..., None], 3, axis=2) * [1.0, 0.4, 0.3]
f = fine_only(src, 6)
assert np.allclose(f.mean(axis=(0, 1)), src.mean(axis=(0, 1)), atol=0.005)
assert blur(f, 12, wrap=True).std(axis=(0, 1)).max() < 0.003  # nothing coarse left
amp = np.sqrt(blur((f - f.mean(axis=(0, 1)))[..., 0] ** 2, 8, wrap=True))
assert amp[64, 64] / amp[192, 192] < 1.3, amp[64, 64] / amp[192, 192]  # was 2: contrast evened out
assert np.corrcoef(f[..., 0].ravel(), weave.ravel())[0, 1] > 0.9

# the channels carry different envelopes (G's weave triples in the patch, R's does not): every channel comes out
# even and the detail is hue-free, else the strong-G patch mottles the linear (GPU-filtered) G
src = (0.5 + blotch)[..., None] + weave[..., None] * np.stack([np.ones((n, n)), np.where(gain > 1, 3.0, 1.0),
                                                                gain], axis=-1)
src = src * [1.0, 0.2, 0.3]
f = fine_only(src, 6)
assert np.allclose(f.mean(axis=(0, 1)), src.mean(axis=(0, 1)), atol=0.005)
rel = f / f.mean(axis=(0, 1)) - 1
amp = np.sqrt(blur(rel ** 2, 8, wrap=True))
assert (amp[64, 64] / amp[192, 192] < 1.3).all(), amp[64, 64] / amp[192, 192]
assert np.allclose(rel[..., 0], rel[..., 1], atol=1e-6) and np.allclose(rel[..., 0], rel[..., 2], atol=1e-6)

# DirectX normals: height rising to the right tilts the normal left (R < 0.5); rising down the image gives G < 0.5
ramp_x = np.tile(np.arange(64.0), (64, 1))
nx = height_to_normal_dx(ramp_x, 0.5)[8:-8, 8:-8]
assert (nx[..., 0] < 0.5).all() and np.allclose(nx[..., 1], 0.5) and (nx[..., 2] > 0.5).all()
ny = height_to_normal_dx(ramp_x.T, 0.5)[8:-8, 8:-8]
assert (ny[..., 1] < 0.5).all() and np.allclose(ny[..., 0], 0.5)
assert np.allclose(np.linalg.norm(nx * 2 - 1, axis=-1), 1)

o = orm_pack(np.full((4, 4), 0.9), np.full((4, 4), 1.4), 1.0)
assert o.shape == (4, 4, 3) and np.allclose(o[..., 0], 0.9) and np.allclose(o[..., 1], 1.0) and np.allclose(o[..., 2], 1)

print("closet_swatches_test: ok")
