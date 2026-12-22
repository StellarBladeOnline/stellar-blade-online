#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/bake.py helpers: which shape key stays on, which objects never ship."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from bake import dropped, key_value  # noqa: E402

assert key_value("FB_AbsSmooth") == 1.0
assert key_value("FB_BreastSize") == 0.0
assert key_value("FB_PubicSize") == 0.0
assert key_value("Basis") == 0.0

# the real object names of the three sources, plus the heads (they ship in their own FBX files)
for n in ["fitbase_cum_butt", "fitbase_cum_chest", "fitbase_cum_crotch", "fitbase_prc_navel1", "fitbase_prc_barbell",
          "fitbase_pubic3", "bq_pubic2", "bq_pubic5", "tat_hips", "tat_lowerback", "tat_thighs",
          "og2_neon_tat_hips", "og2_neon_tat_lowerback", "og2_neon_tat_thighs",
          "ciface", "bqface", "fbface_face", "fbface_tattoo", "fitbase_head", "pfr_head"]:
    assert dropped(n), n
for n in ["fitbase_body", "tee", "skirt", "sf_fighter_gold", "bq_capestatic", "cordA", "sf_fighter_cordA",
          "sf_fighter_capestaticgold", "bq_capestaticgold", "sf_fighter_crowngem", "sf_fighter_enamel",
          "og2_neon_body", "og2_neon_accent", "og2_neon_scarfclasp", "og2_neon_stockings", "sf_fighter_thong",
          "sf_fighter_headband", "surface_gem", "forehead_gem", "bq_headpiece",
          "Armature"]:
    assert not dropped(n), n
print("closet_bake_test ok")
