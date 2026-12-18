#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Write SBO's curated closet catalogue from tools/closet/pieces.json.

Run: python tools/closet/catalogue.py <build/sbo01>
Writes mod/StellarBladeOnline/Scripts/closet/curated/SBO_Curated.dekcns.json, SBO_Curated.closet.json and list.txt
(closet/packs.lua's env.curated reads them before the installed packs).
Each mesh's material slots come by name from <build>/import_log.txt, one "BUILT <path> slots [...]" line a mesh
(UE may reorder slots). With no such log the slots of each exported FBX are read in Blender instead, with a warning:
rerun this once the import wrote its log. Set BLENDER to another blender.exe if needed.
"""
import ast
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "mod" / "StellarBladeOnline" / "Scripts" / "closet" / "curated"
NAME = "SBO_Curated"
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe")

BODY_ID = "SBO_Eve"
FAMILY = "sbo_eve"
BODY_MESH = "/Game/SBO/Closet/Eve/SK_SBO_Eve_Body"
ALL = ["HeadNeck", "TorsoUpper", "TorsoLower", "Pelvis", "ArmUpper", "Forearm", "Hand", "Thigh", "Calf", "Foot"]
# Skin regions by material slot name (UE may reorder slots), the roles of build/fb49/FitBase.closet.json's body
# entry. The cover (pasties and crotch cover) hides only once both TorsoUpper and Pelvis are covered.
SKIN = {"MI_Basebody_V02_F2": ALL, "MI_FitBase_Detail": ALL, "MI_SBO_Cover": ["TorsoUpper", "Pelvis"]}
# Key, slot, name and material slot of the body's default underwear (tools/closet/underwear.py).
UNDERWEAR = [("Bra", "UndergarmentTop", "SBO bra", "MI_SBO_Bra"),
             ("Panty", "UndergarmentBottom", "SBO panty", "MI_SBO_Panty")]
SETS = {"CyberIdol": "Cyber Idol", "BattleQueen": "Battle Queen"}


def piece_mesh(pid):
    return f"/Game/SBO/Closet/Pieces/{pid}/SK_{pid}"


def object_path(package):
    return f"{package}.{package.rsplit('/', 1)[1]}"


def parse_log(text):
    """{package path: [slot names]} of an import log's BUILT lines; a path may carry its .Object."""
    out = {}
    for line in text.splitlines():
        if line.startswith("BUILT ") and " slots [" in line:
            path, slots = line[6:].split(" slots ", 1)
            out[path.strip().split(".")[0]] = list(ast.literal_eval(slots.strip()))
    return out


def _entry(uid, name, description, mesh):
    return {"UniqueFitID": uid, "Requirement": "None", "CharacterID": "Eve", "DisplayName": name,
            "Description": description, "FitMeshType": "Body", "OutfitTypes": [], "OutfitNames": ["Default"],
            "OutfitPaths": [object_path(mesh)],
            "UserConfigs": {k: [] for k in ("ShapeKeys", "MaterialToggles", "ScalarControls", "VectorControls",
                                            "TextureOptions")}}


def catalogue(pieces, slots):
    """(dekcns entries, closet.json doc) for the body and one parts entry a piece. slots: parse_log's map."""
    body = slots[BODY_MESH]
    packs = [_entry(BODY_ID, "SBO Eve", "Eve's curated SBO body with the SBO bra and panty.", BODY_MESH)]
    entries = {BODY_ID: {"Body": FAMILY, "Role": "body", "Primary": True, "Base": True,
                         "Skin": {str(body.index(m)): r for m, r in SKIN.items()},
                         "Pieces": [{"Slot": s, "Key": k, "Name": n, "Materials": [body.index(m)]}
                                    for k, s, n, m in UNDERWEAR],
                         "Defaults": [k for k, *_ in UNDERWEAR]}}
    for p in pieces:
        mesh = piece_mesh(p["id"])
        n = len(slots[mesh])
        assert n > 0, p["id"]
        packs.append(_entry(p["id"], f"{SETS[p['set']]}: {p['name']}", f"{SETS[p['set']]} {p['name'].lower()} "
                            "for Eve's SBO body.", mesh))
        piece = {"Slot": p["slot"], "Name": p["name"], "Materials": list(range(n))}
        if p["occupies"]:
            piece["Occupies"] = p["occupies"]
        if p["covers"]:
            piece["Covers"] = p["covers"]
        piece["OnlyOn"] = [BODY_ID]
        entries[p["id"]] = {"Body": FAMILY, "Role": "parts", "Pieces": [piece]}
    return packs, {"Format": 1, "Entries": entries}


def blender_slots():
    """Inside Blender: print {fbx: [material names of its meshes in order, each once]} as one JSON line."""
    import bpy
    out = {}
    for fbx in sys.argv[sys.argv.index("--") + 2:]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=fbx)
        names = []
        for o in bpy.data.objects:
            for s in o.material_slots if o.type == "MESH" else []:
                if s.material and s.material.name not in names:
                    names.append(s.material.name)
        out[fbx] = names
    print("SLOTS " + json.dumps(out))


def fbx_slots(build, pieces):
    fbx = {BODY_MESH: str(build / "body" / "sbo_eve_body.fbx")}
    fbx.update({piece_mesh(p["id"]): str(build / "pieces" / f"{p['id']}.fbx") for p in pieces})
    run = subprocess.run([BLENDER, "-b", "--factory-startup", "-P", __file__, "--", "--slots", *fbx.values()],
                         capture_output=True, text=True, check=True)
    line = [x for x in run.stdout.splitlines() if x.startswith("SLOTS ")]
    assert line, run.stdout[-2000:] + run.stderr[-2000:]
    got = json.loads(line[-1][6:])
    return {mesh: got[path] for mesh, path in fbx.items()}


def main():
    build = Path(sys.argv[1])
    pieces = json.loads((ROOT / "tools" / "closet" / "pieces.json").read_text())
    log = build / "import_log.txt"
    if log.is_file():
        slots = parse_log(log.read_text())
    else:
        print(f"WARNING: no {log}: material slots read from the exported FBX files in Blender. UE may reorder "
              "them: rerun this after the import.", file=sys.stderr)
        slots = fbx_slots(build, pieces)
    packs, closet = catalogue(pieces, slots)
    OUT.mkdir(parents=True, exist_ok=True)
    pack = (json.dumps(packs, indent=1) + "\n").encode()
    (OUT / f"{NAME}.dekcns.json").write_bytes(pack)
    (OUT / f"{NAME}.closet.json").write_bytes((json.dumps(closet, indent=1) + "\n").encode())
    (OUT / "list.txt").write_bytes(f"{len(pack)} 0 {NAME}.dekcns.json\n".encode())
    for mesh in [BODY_MESH] + [piece_mesh(p["id"]) for p in pieces]:
        print(mesh, slots[mesh])


if __name__ == "__main__":
    if "--slots" in sys.argv:
        blender_slots()
    else:
        main()
