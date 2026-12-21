#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/cuts_table.py and its output: the header and the Lua list equal the generator's output; every cut
path of the Lua list is a cut of the manifest (tools/characters/data/cuts.json) and the path characters/cut.h makes
for that suit and group (the group's folder, or all for a shared suit); each suit's path is one cut.h reads in both
text forms (it holds /Art/Character/PC/CH_P_EVE_ and ends in .<asset>) and its asset is in the header's table; each
suit has a cut for every skin group of characters/skins.lua; a manifest whose cut sits outside its folder is refused.
Run: python3 -I tests/tools/cuts_table_test.py"""
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = ROOT / 'tools/characters/cuts_table.py'
DATA = ROOT / 'tools/characters/data/cuts.json'
HEADER = ROOT / 'native/src/characters/cuts_table.h'
LIST = ROOT / 'mod/StellarBladeOnline/Scripts/characters/cuts.lua'
SKINS = ROOT / 'mod/StellarBladeOnline/Scripts/characters/skins.lua'
FAILS = []
SUITS, CUTS = 140, 672
SHARED = ['CH_P_EVE_02_TypeB', 'CH_P_EVE_10', 'CH_P_EVE_30', 'CH_P_EVE_30_TypeB', 'CH_P_EVE_45', 'CH_P_EVE_45_TypeB',
          'CH_P_EVE_Nikke_06']


def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)


r = subprocess.run([sys.executable, '-I', str(GEN), '--check'], capture_output=True, text=True)
check(r.returncode == 0, 'the header and the Lua list equal the generator output %s' % r.stdout.strip())

manifest = json.loads(DATA.read_text())['cuts']
cuts = {c['cut'] for c in manifest}
text = LIST.read_text()
suits = {}
for suit, body in re.findall(r"\['([^']+)'\]=\{\n(.*?)\n    \},", text, re.S):
    suits[suit] = dict(re.findall(r"^\s+([a-z_]+)='([^']+)',$", body, re.M))
groups = re.findall(r'^    ([a-z_]+)=\{\s*$', SKINS.read_text()[SKINS.read_text().index('Skins.groups={'):], re.M)
header = HEADER.read_text()
assets = re.findall(r'^    "([^"]+)",$', header.split('kCutSuitCount')[0], re.M)
shared = re.findall(r'^    "([^"]+)",$', header.split('kCutSuitCount')[1], re.M)
# run 2 of plan C: every census suit with a game file (148) but those the build's checks left out
check(len(suits) == SUITS and len(cuts) == CUTS, '%d suits and %d cuts: %d, %d' % (SUITS, CUTS, len(suits), len(cuts)))
for suit, by in suits.items():
    a = suit.rsplit('.', 1)[1]
    check(set(by) == set(groups), '%s has a cut for every skin group' % a)
    for g, p in by.items():
        folder = 'all' if a in shared else g
        check(p in cuts and p == '/Game/Art/Character/SBO/LilyCuts/%s/%s.%s' % (folder, a, a),
              '%s %s: %s is a cut of the manifest at cut.h\'s path' % (a, g, p))
    # cut.h's eve_asset takes the asset after the last '.' of either form once it holds /Art/Character/PC/CH_P_EVE_
    # (cut_test.cpp checks both forms); the table holds the asset
    check('/Art/Character/PC/CH_P_EVE_' in suit and suit.endswith('.' + a) and a in assets,
          '%s: both text forms of its path give an asset of the table' % a)
check(shared == SHARED, 'the cloth-only suits are the shared ones: %s' % shared)

# a manifest whose cut is not in its folder is refused
with tempfile.TemporaryDirectory() as t:
    tree = Path(t)
    for rel in ('tools/characters/cuts_table.py', 'tools/characters/data/cuts.json',
                'mod/StellarBladeOnline/Scripts/characters/skins.lua'):
        (tree / rel).parent.mkdir(parents=True, exist_ok=True); shutil.copy(ROOT / rel, tree / rel)
    (tree / 'native/src/characters').mkdir(parents=True)
    bad = json.loads(DATA.read_text()); bad['cuts'][0]['cut'] = bad['cuts'][0]['cut'].replace('/LilyCuts/', '/LilyCut/')
    (tree / 'tools/characters/data/cuts.json').write_text(json.dumps(bad))
    r = subprocess.run([sys.executable, '-I', str(tree / 'tools/characters/cuts_table.py')], capture_output=True, text=True)
    check(r.returncode != 0 and 'not in its folder' in r.stderr + r.stdout, 'a cut outside its folder is refused')

print('FAILED %d' % len(FAILS) if FAILS else 'ALL OK')
sys.exit(1 if FAILS else 0)
