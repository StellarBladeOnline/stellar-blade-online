#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/retone.py: the per-channel gain moves the source tone onto the target tone and keeps the detail."""
import json
import os
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
import retone  # noqa: E402

SRC, DST = (198, 154, 132), (175, 135, 126)
rng = np.random.default_rng(3)

# a skin map: the source tone with fine detail round it, alpha 255
detail = rng.normal(1.0, 0.08, (64, 64, 1))
rgb = np.clip(np.array(SRC, float) * detail, 0, 255).round().astype(np.uint8)
img = np.concatenate([rgb, np.full((64, 64, 1), 255, np.uint8)], axis=2)
out = retone.retone(img, retone.gain(SRC, DST))
assert out.dtype == np.uint8 and out.shape == img.shape
assert (out[..., 3] == 255).all()  # alpha untouched
med = np.median(out[..., :3].reshape(-1, 3), axis=0)
assert np.abs(med - DST).max() <= 1, med  # the tone lands on the target
# the detail stays: each channel is the same picture scaled, so its spread scales with the gain
for c in range(3):
    want = np.corrcoef(img[..., c].ravel(), out[..., c].ravel())[0, 1]
    assert want > 0.999, (c, want)
assert retone.retone(img, retone.gain(SRC, SRC)).tolist() == img.tolist()  # same tone: no change

# main: both maps written under the same names, the json records the tones, the gain and the medians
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
    assert np.allclose(j["gain"], np.array(DST) / np.array(SRC)), j["gain"]
    assert np.abs(np.array(j["maps"]["T_A.png"]["median_after"]) - DST).max() <= 1, j["maps"]
    assert not [f for f in os.listdir(dst) if f.endswith(".tmp")]  # temp names replaced

print("closet_retone_test ok")
