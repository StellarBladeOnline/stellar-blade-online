#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/catalogue.py: the import log's slot lines and the curated entries made from them."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from catalogue import ALL, BODY_MESH, catalogue, parse_log, piece_mesh  # noqa: E402

log = parse_log("LODS /Game/SBO/Closet/Eve/SK_SBO_Eve_Body 6\n"
                "BUILT /Game/SBO/Closet/Eve/SK_SBO_Eve_Body.SK_SBO_Eve_Body slots ['MI_Basebody_V02_F2', 'MI_CH_P_EVE_43',"
                " 'MI_FitBase_Detail', 'MI_SBO_Panty', 'MI_SBO_Cover', 'MI_SBO_Bra']\n"
                "BUILT /Game/SBO/Closet/Pieces/CI_Tee/SK_CI_Tee slots ['og2_neon_tee', 'og2_neon_hems']\n")
assert log == {BODY_MESH: ["MI_Basebody_V02_F2", "MI_CH_P_EVE_43", "MI_FitBase_Detail", "MI_SBO_Panty",
                           "MI_SBO_Cover", "MI_SBO_Bra"],
               piece_mesh("CI_Tee"): ["og2_neon_tee", "og2_neon_hems"]}, log

tee = {"id": "CI_Tee", "set": "CyberIdol", "name": "Tee", "slot": "Chest", "occupies": ["UndergarmentTop"],
       "covers": []}
packs, closet = catalogue([tee], log)
assert [p["UniqueFitID"] for p in packs] == ["SBO_Eve", "CI_Tee"]
assert packs[1]["OutfitPaths"] == ["/Game/SBO/Closet/Pieces/CI_Tee/SK_CI_Tee.SK_CI_Tee"]
body = closet["Entries"]["SBO_Eve"]
# by slot name, whatever order UE gave
assert [(p["Key"], p["Materials"]) for p in body["Pieces"]] == [("Bra", [5]), ("Panty", [3])], body["Pieces"]
assert body["Defaults"] == ["Bra", "Panty"] and body["Body"] == "sbo_eve"
# skin by slot name too: Cover is slot 4 here, slot 3 the Panty
assert list(body["Skin"].items()) == [("0", ALL), ("2", ALL), ("4", ["TorsoUpper", "Pelvis"])], body["Skin"]
assert closet["Entries"]["CI_Tee"]["Pieces"] == [{"Slot": "Chest", "Name": "Tee", "Materials": [0, 1],
                                                  "Occupies": ["UndergarmentTop"], "OnlyOn": ["SBO_Eve"]}]
print("closet_catalogue_test ok")
