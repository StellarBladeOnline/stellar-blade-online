#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/retone.py: a hue + lightness shift moves the source tone's hue and lightness onto the target tone,
keeps each pixel's saturation and keeps the detail."""
import colorsys
import json
import os
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import retone  # noqa: E402

SRC, DST = (198, 154, 132), (175, 135, 126)
rng = np.random.default_rng(3)


def hls(rgb):
    return np.array(colorsys.rgb_to_hls(*(np.asarray(rgb, float) / 255)))


# the numpy HLS matches colorsys both ways (grey, pure colours, random)
px = np.concatenate([rng.integers(0, 256, (500, 3)), [[0, 0, 0], [255, 255, 255], [128, 128, 128], [255, 0, 0],
                                                     [0, 255, 0], [0, 0, 255], [255, 255, 0]]]) / 255.0
ref = np.array([colorsys.rgb_to_hls(*p) for p in px])
assert np.abs(retone.rgb_to_hls(px) - ref).max() < 1e-9
assert np.abs(retone.hls_to_rgb(ref) - px).max() < 1e-9

# a skin map: the source tone with fine detail round it, alpha 255
detail = rng.normal(1.0, 0.08, (64, 64, 1))
rgb = np.clip(np.array(SRC, float) * detail, 0, 255).round().astype(np.uint8)
img = np.concatenate([rgb, np.full((64, 64, 1), 255, np.uint8)], axis=2)
sh = retone.shift(SRC, DST)
out = retone.retone(img, sh)
assert out.dtype == np.uint8 and out.shape == img.shape
assert (out[..., 3] == 255).all()  # alpha untouched
med = np.median(out[..., :3].reshape(-1, 3), axis=0)
h0, h1, h2 = hls(SRC), hls(DST), hls(med)
assert abs(h2[0] - h1[0]) < 0.004 and abs(h2[1] - h1[1]) < 0.004, (h2, h1)  # hue and lightness land on the target
assert abs(h2[2] - h0[2]) < 0.01, (h2, h0)  # saturation stays the source's
s_in, s_out = retone.rgb_to_hls(img[..., :3] / 255.0)[..., 2], retone.rgb_to_hls(out[..., :3] / 255.0)[..., 2]
assert np.median(np.abs(s_out - s_in)) < 0.01  # per pixel too, up to 8-bit rounding
# the detail stays: each channel is still the same picture
for c in range(3):
    corr = np.corrcoef(img[..., c].ravel(), out[..., c].ravel())[0, 1]
    assert corr > 0.99, (c, corr)
assert retone.retone(img, retone.shift(SRC, SRC)).tolist() == img.tolist()  # same tone: no change

# main: both maps written under the same names, the json records the tones, the shift and the medians
from PIL import Image  # noqa: E402

with tempfile.TemporaryDirectory() as d:
    src, dst = os.path.join(d, "src"), os.path.join(d, "out", "tex")
    os.makedirs(src)
    Image.fromarray(img).save(os.path.join(src, "T_A.png"))
    tone = os.path.join(d, "out", "tone.json")
    retone.main([src, dst, tone, "198,154,132", "175,135,126", "T_A.png"])
    back = np.asarray(Image.open(os.path.join(dst, "T_A.png")))
    assert Image.open(os.path.join(dst, "T_A.png")).mode == "RGBA"
    assert back.tolist() == out.tolist()
    j = json.load(open(tone))
    assert j["source_tone"] == list(SRC) and j["target_tone"] == list(DST), j
    assert np.allclose([j["hue_shift"], j["lightness_scale"]], sh, atol=1e-6), j
    assert abs(j["maps"]["T_A.png"]["median_hls_after"][1] - h1[1]) < 0.004, j["maps"]
    assert not [f for f in os.listdir(dst) if f.endswith(".tmp")]  # temp names replaced
    Image.new("L", (4, 4)).save(os.path.join(src, "T_L.png"))
    try:
        retone.main([src, dst, tone, "198,154,132", "175,135,126", "T_L.png"])
        raise AssertionError("grey map accepted")
    except SystemExit as e:
        assert "mode L" in str(e), e

print("closet_retone_test ok")
