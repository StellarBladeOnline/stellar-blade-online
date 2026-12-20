#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/pieces.json: the Cyber Idol and Battle Queen piece catalogue."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "closet"))
from split import plan  # noqa: E402
pieces = json.loads((ROOT / "tools" / "closet" / "pieces.json").read_text())
slots = set(re.findall(r"^\s*\{'(\w+)', \d", (ROOT / "mod/StellarBladeOnline/Scripts/closet/slots.lua").read_text(), re.M))
assert "UndergarmentTop" in slots and "Cape" in slots, "slots.lua parse"

by_set = {"CyberIdol": [], "BattleQueen": []}
for p in pieces:
    by_set[p["set"]].append(p)
assert len(by_set["CyberIdol"]) == 11 and len(by_set["BattleQueen"]) == 10, {k: len(v) for k, v in by_set.items()}

ids = [p["id"] for p in pieces]
assert len(set(ids)) == len(ids), "ids are unique"
byid = {p["id"]: p for p in pieces}
for p in pieces:
    assert re.fullmatch(r"[0-9A-Za-z_.-]{1,128}", p["id"]), p["id"]
    assert p["id"].startswith("CI_" if p["set"] == "CyberIdol" else "BQ_"), p["id"]
    assert ("objects" in p) != ("materials" in p), p["id"]
    assert p["physics"] in ("none", "kawaii", "cloth"), p["id"]
    for s in [p["slot"]] + p["occupies"]:
        assert s in slots, (p["id"], s)
    assert not re.search(r"tattoo", p["id"] + p["name"], re.I), p["id"]
    assert "UndergarmentBottom" not in p["occupies"], p["id"]  # a bottom is a slot, never a claim by another slot

assert [p["id"] for p in by_set["CyberIdol"]] == [
    "CI_NeonAccents", "CI_Collar", "CI_HarnessAndGarters", "CI_Gloves", "CI_MetalHardware", "CI_Scarf",
    "CI_Stockings", "CI_Tee", "CI_Thong", "CI_ThongTrim", "CI_PleatedSkirt"]
assert [p["id"] for p in by_set["BattleQueen"]] == [
    "BQ_Crown", "BQ_Collar", "BQ_Top", "BQ_CapeCloth", "BQ_CapeStatic", "BQ_Gloves", "BQ_Armband", "BQ_ThighBand",
    "BQ_Panties", "BQ_Heels"]
assert [p["name"] for p in by_set["CyberIdol"]] == [
    "Neon accents", "Collar", "Harness and garters", "Gloves", "Metal hardware", "Scarf", "Stockings", "Tee", "Thong",
    "Thong trim", "Pleated skirt"]
assert [p["name"] for p in by_set["BattleQueen"]] == [
    "Crown", "Collar", "Top", "Cape (cloth)", "Cape (static)", "Gloves", "Armband", "Thigh Band", "Panties", "Heels"]
assert byid["CI_Tee"]["occupies"] == ["UndergarmentTop"] and byid["BQ_Top"]["occupies"] == ["UndergarmentTop"]
assert byid["CI_Thong"]["slot"] == "UndergarmentBottom" and byid["BQ_Panties"]["slot"] == "UndergarmentBottom"
for i in ids:
    if i not in ("CI_Thong", "BQ_Panties"):
        assert byid[i]["slot"] != "UndergarmentBottom", i
assert byid["CI_PleatedSkirt"]["physics"] == "kawaii" and byid["CI_Scarf"]["physics"] == "kawaii"
assert byid["BQ_CapeCloth"]["physics"] == "cloth" and byid["BQ_CapeStatic"]["physics"] == "none"
# cords hang from the panties' side clasps (bq11 sidecar, bbox), so they travel with the panties and are cloth
assert byid["BQ_Panties"]["physics"] == "cloth" and sum("cord" in m for m in byid["BQ_Panties"]["materials"]) == 8
assert not any("cord" in m for m in byid["BQ_CapeCloth"]["materials"] + byid["BQ_CapeStatic"]["materials"])
assert byid["BQ_Armband"]["physics"] == "kawaii"  # SF_AnimBP KawaiiPhysics root Ab-L-UpperArmTw1-RibbonRoot
# worn together, a set's pieces may not share a slot (Dress.plan: "<slot> is worn twice") except the declared alternatives
ALTERNATIVES = [{"BQ_CapeCloth", "BQ_CapeStatic"}]
for group in by_set.values():
    for i, a in enumerate(group):
        for b in group[i + 1:]:
            if {a["id"], b["id"]} not in ALTERNATIVES:
                assert not ({a["slot"]} & {b["slot"]}), ("same slot", a["id"], b["id"], a["slot"])
# one piece per object (CI) and per material (BQ)
for key, group in (("objects", by_set["CyberIdol"]), ("materials", by_set["BattleQueen"])):
    seen = [x for p in group for x in p[key]]
    assert len(seen) == len(set(seen)), [x for x in seen if seen.count(x) > 1]
for p in pieces:
    assert not any(re.search(r"tattoo|(^|_)tat_|pubic|cum|prc|MI_Basebody|MI_FitBase|face|head", x, re.I)
                   for x in p.get("objects", []) + p.get("materials", [])), p["id"]

# split.plan: objects whole, materials cut out, body materials never taken, no orphan and no double
P = [{"id": "A", "objects": ["x"]}, {"id": "B", "materials": ["m2"]}]
assert plan(P, {"x": ["m1"], "y": ["m2", "MI_FitBase_Detail"]}) == {"A": {"x": {"m1"}}, "B": {"y": {"m2"}}}
for bad in ({"x": ["m1"], "y": ["m2", "m3"]}, {"x": ["m1", "m2"], "y": ["m2"]}):
    try:
        plan(P, bad)
    except AssertionError:
        continue
    raise SystemExit("plan accepted " + str(bad))
print("closet_pieces_test ok")
