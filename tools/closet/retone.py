#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Re-tone PFR's skin base-colour maps to another character's skin tone by one HLS shift: hue moved, lightness and saturation scaled.

Run: python -I tools/closet/retone.py <src dir> <out dir> <tone.json> <from r,g,b> <to r,g,b> <map.png>...
(numpy + Pillow). Each pixel goes to HLS. Its hue moves by the hue difference of the two tones and its lightness
and saturation are scaled by the two tones' ratios, so the median lands on the target tone. Every pixel gets the
same shift: the painted
detail stays. Alpha stays as it is. Maps must be RGB or RGBA. Each map is written as PNG under its own name
(temp name, then os.replace).
Writes <tone.json>: source_tone, target_tone (RGB and HLS), the shift and per map the median skin colour before
and after.
"""
import json
import os
import sys

import numpy as np


def rgb_to_hls(x):
    """x: ... x 3 floats in 0-1. Returns ... x 3 (h, l, s) like colorsys.rgb_to_hls."""
    r, g, b = x[..., 0], x[..., 1], x[..., 2]
    mx, mn = x.max(-1), x.min(-1)
    d, l = mx - mn, (mx + mn) / 2
    dz = np.where(d == 0, 1, d)
    den = np.where(l <= 0.5, mx + mn, 2 - mx - mn)
    s = np.where(d == 0, 0, d / np.where(den == 0, 1, den))
    h = np.where(mx == r, ((g - b) / dz) % 6, np.where(mx == g, (b - r) / dz + 2, (r - g) / dz + 4)) / 6
    return np.stack([np.where(d == 0, 0, h % 1), l, s], -1)


def hls_to_rgb(x):
    h, l, s = x[..., 0], x[..., 1], x[..., 2]
    q = np.where(l <= 0.5, l * (1 + s), l + s - l * s)
    p = 2 * l - q

    def ch(t):
        t = t % 1
        return np.where(t < 1 / 6, p + (q - p) * 6 * t, np.where(t < 0.5, q, np.where(t < 2 / 3, p + (q - p) * (2 / 3 - t) * 6, p)))

    return np.stack([ch(h + 1 / 3), ch(h), ch(h - 1 / 3)], -1)


def shift(src, dst):
    """Hue shift (turns, -0.5 to 0.5), lightness scale and saturation scale that move tone src onto tone dst (RGB 0-255)."""
    a, b = rgb_to_hls(np.asarray(src, float) / 255), rgb_to_hls(np.asarray(dst, float) / 255)
    return (b[0] - a[0] + 0.5) % 1 - 0.5, b[1] / a[1], (b[2] / a[2] if a[2] else 1.0)


def retone(img, sh):
    """img: H x W x 3 or 4 uint8. Returns the same shape with hue + sh[0], lightness x sh[1] and saturation x sh[2], alpha untouched."""
    out = img.copy()
    for y in range(0, img.shape[0], 512):  # row bands keep a 4096 map's float temporaries small
        hls = rgb_to_hls(img[y:y + 512, :, :3] / 255.0)
        hls[..., 0] = (hls[..., 0] + sh[0]) % 1
        hls[..., 1] = np.clip(hls[..., 1] * sh[1], 0, 1)
        hls[..., 2] = np.clip(hls[..., 2] * sh[2], 0, 1)
        out[y:y + 512, :, :3] = np.clip(np.rint(hls_to_rgb(hls) * 255), 0, 255).astype(np.uint8)
    return out


def median(img):
    return [float(v) for v in np.median(img[..., :3].reshape(-1, 3), axis=0)]


def hls(rgb):
    return [round(float(v), 4) for v in rgb_to_hls(np.asarray(rgb, float) / 255)]


def main(argv):
    from PIL import Image

    src, dst, tone, a, b, *maps = argv
    src_tone, dst_tone = [int(v) for v in a.split(",")], [int(v) for v in b.split(",")]
    sh = shift(src_tone, dst_tone)
    os.makedirs(dst, exist_ok=True)
    rec = {"source_tone": src_tone, "target_tone": dst_tone, "source_hls": hls(src_tone), "target_hls": hls(dst_tone),
           "hue_shift": round(float(sh[0]), 6), "lightness_scale": round(float(sh[1]), 6),
           "saturation_scale": round(float(sh[2]), 6),
           "transform": "per pixel in HLS: h = (h + hue_shift) mod 1, l = l * lightness_scale, s = s * saturation_scale, alpha kept",
           "maps": {}}
    for name in maps:
        im = Image.open(os.path.join(src, name))
        if im.mode not in ("RGB", "RGBA"):
            raise SystemExit(f"{name}: mode {im.mode}, need RGB or RGBA")
        img = np.asarray(im)
        out = retone(img, sh)
        path = os.path.join(dst, name)
        Image.fromarray(out, im.mode).save(path + ".tmp", format="PNG")
        os.replace(path + ".tmp", path)
        mb, ma = median(img), median(out)
        rec["maps"][name] = {"mode": im.mode, "size": list(im.size), "median_before": mb, "median_after": ma,
                             "median_hls_before": hls(mb), "median_hls_after": hls(ma)}
    os.makedirs(os.path.dirname(os.path.abspath(tone)), exist_ok=True)
    with open(tone + ".tmp", "w") as f:
        json.dump(rec, f, indent=1)
    os.replace(tone + ".tmp", tone)
    return rec


if __name__ == "__main__":
    print(json.dumps(main(sys.argv[1:]), indent=1))
