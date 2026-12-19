#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Re-tone PFR's skin base-colour maps to another character's skin tone.

Run: python -I tools/closet/retone.py <src dir> <out dir> <tone.json> <from r,g,b> <to r,g,b> <map.png>...
(numpy + Pillow). Each map is multiplied per channel by to / from, so the source tone lands on the target tone.
Every pixel gets the same gain: the painted detail stays, only hue, value and saturation of the whole map move.
Alpha stays as it is. Each map is written under its own name and format (temp name, then os.replace).
Writes <tone.json>: source_tone, target_tone, gain and per map the median skin colour before and after.
"""
import json
import os
import sys

import numpy as np


def gain(src, dst):
    return np.asarray(dst, float) / np.asarray(src, float)


def retone(img, g):
    """img: H x W x 3 or 4 uint8. Returns the same shape with RGB times g (rounded, clipped), alpha untouched."""
    out = img.copy()
    out[..., :3] = np.clip(np.rint(img[..., :3] * g), 0, 255).astype(np.uint8)
    return out


def median(img):
    return [float(v) for v in np.median(img[..., :3].reshape(-1, 3), axis=0)]


def main(argv):
    from PIL import Image

    src, dst, tone, a, b, *maps = argv
    src_tone, dst_tone = [int(v) for v in a.split(",")], [int(v) for v in b.split(",")]
    g = gain(src_tone, dst_tone)
    os.makedirs(dst, exist_ok=True)
    rec = {"source_tone": src_tone, "target_tone": dst_tone, "gain": [round(float(v), 6) for v in g],
           "transform": "out_rgb = round(in_rgb * gain) per channel, alpha kept", "maps": {}}
    for name in maps:
        im = Image.open(os.path.join(src, name))
        img = np.asarray(im)
        out = retone(img, g)
        path = os.path.join(dst, name)
        Image.fromarray(out, im.mode).save(path + ".tmp", format="PNG")
        os.replace(path + ".tmp", path)
        rec["maps"][name] = {"mode": im.mode, "size": list(im.size), "median_before": median(img),
                             "median_after": median(out)}
    os.makedirs(os.path.dirname(os.path.abspath(tone)), exist_ok=True)
    with open(tone + ".tmp", "w") as f:
        json.dump(rec, f, indent=1)
    os.replace(tone + ".tmp", tone)
    return rec


if __name__ == "__main__":
    print(json.dumps(main(sys.argv[1:]), indent=1))
