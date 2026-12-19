#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The SBO bra's maps: T_SBO_Bra_A.png, T_SBO_Bra_N.png and T_SBO_Bra_ORM.png (garment_tex.write), with the look of
each bra part:
- upper cups: ambientCG Fabric070 (sport mesh knit) over a darker base, the mesh insert look;
- lower cups and gore: Poly Haven bi_stretch (stretch fabric scan);
- side wings: the spandex swatch in a charcoal contrast;
- underband and straps: the rib_elastic swatch, light grey, with a double topstitch 3 mm in;
- binding: the spandex swatch, light grey, with the double topstitch;
- gold piping and hardware: the measured gold of physically-based/materials.json (linear, clamped to 1) with the
  piping and gold_brushed swatch normals;
- seam cords: the piping swatch, light grey;
- enamel: a dark glossy blue.
The SBO letters of logo/sbo_logo.svg (without the brackets and the diamond) sit tone-on-tone on the band.
"""
import os

import bra
import garment_tex as GT

LOGO_AREA = (33.0, 80.5, 67.0, 92.5)  # the SBO letters in the logo's viewBox (100 x 100)
WEAVE_M = 0.05  # tile period of the fabric scans
GOLD, SIZE = GT.GOLD, GT.SIZE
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


def logo_svg():
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo", "sbo_logo.svg")


def write(g, texel, body, folder, build=None):
    """Bake and write the bra's three maps for the garment g (after bra.uv_layout, texel uv per metre)."""
    return GT.write(g, texel, body, folder, LOOK, set(bra.PANEL_PARTS), "T_SBO_Bra", build=build,
                    logo=(logo_svg(), LOGO_AREA))
