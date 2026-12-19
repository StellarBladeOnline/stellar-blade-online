#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The SBO brief's maps: T_SBO_Brief_A.png, T_SBO_Brief_N.png and T_SBO_Brief_ORM.png (garment_tex.write), with the
look of each brief part, in the bra's fabrics (bra_tex.py):
- front, back and gusset: Poly Haven bi_stretch (stretch fabric scan);
- side panels and the yoke over the front's V seam: the spandex swatch in a charcoal contrast;
- waistband: the rib_elastic swatch, light grey, with a double topstitch 3 mm in;
- leg bindings: the spandex swatch, light grey, with the double topstitch;
- gold piping and sliders: the measured gold of physically-based/materials.json with the piping and gold_brushed
  swatch normals;
- seam cords: the piping swatch, light grey.
The SBO letters of logo/sbo_logo.svg sit tone-on-tone on the waistband at the left hip.
"""
import brief
import bra_tex
import garment_tex as GT

SIZE = GT.SIZE
# part: (base sRGB 0..255 or None for gold, fabric, tile metres, roughness, metallic, normal strength)
LOOK = {
    brief.FRONT: bra_tex.LOOK[bra_tex.bra.GORE],
    brief.BACK_L: bra_tex.LOOK[bra_tex.bra.GORE],
    brief.BACK_R: bra_tex.LOOK[bra_tex.bra.GORE],
    brief.GUSSET: bra_tex.LOOK[bra_tex.bra.GORE],
    brief.SIDE_L: bra_tex.LOOK[bra_tex.bra.WING_L],
    brief.SIDE_R: bra_tex.LOOK[bra_tex.bra.WING_R],
    brief.YOKE: bra_tex.LOOK[bra_tex.bra.WING_L],
    brief.BAND: bra_tex.LOOK[bra_tex.bra.BAND],
    brief.BIND: bra_tex.LOOK[bra_tex.bra.BIND],
    brief.PIPE: bra_tex.LOOK[bra_tex.bra.PIPE],
    brief.SEAM_PIPE: bra_tex.LOOK[bra_tex.bra.SEAM_PIPE],
    brief.HARDWARE: bra_tex.LOOK[bra_tex.bra.HARDWARE],
}


def write(g, texel, body, folder, build=None):
    """Bake and write the brief's three maps for the garment g (after brief.uv_layout, texel uv per metre)."""
    return GT.write(g, texel, body, folder, LOOK, set(brief.PANEL_PARTS), "T_SBO_Brief", build=build,
                    logo=(bra_tex.logo_svg(), bra_tex.LOGO_AREA))
