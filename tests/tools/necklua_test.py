#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/necklua.py on a made-up skins.lua and neckband.py manifest: two rows, three suit meshes on two
suffixes. When they agree it exits 0. It must exit 1 when a suit mesh is in one map only, a suffix differs, a row of
Skins.rows has no part, a row lacks the part of a suffix, a part's asset is not its row's band name with the suffix or a
suffix part has no suit in the Lua. A skins.lua without Skins.necks or with a line it cannot read exits 2.
Run: python3 -I tests/tools/necklua_test.py"""
import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / 'tools/characters/necklua.py'
S07, S07B, S47 = ('/Game/Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07.CH_P_EVE_07',
                  '/Game/Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07_Type_B.CH_P_EVE_07_Type_B',
                  '/Game/Art/Character/PC/CH_P_EVE_47/CH_P_EVE_47.CH_P_EVE_47')
SKINS = """local Skins={}
Skins.rows={
    lily='lily',
    lily_shower='lily_rainy',
}
Skins.necks={
    ['%s']='07',
    ['%s']='07',
    ['%s']='Baked',
}
Skins.groups={
    lily={},
}
return Skins
""" % (S07, S07B, S47)

def part(asset): return {'asset': asset, 'fbx': '/nowhere/%s.fbx' % asset}

MAN = {'suit_bands': {S07: '07', S07B: '07', S47: 'Baked'},
       'parts': {'lily': part('SBO_Lily_Artemis_Neck'), 'lily|07': part('SBO_Lily_Artemis_Neck_07'),
                 'lily|Baked': part('SBO_Lily_Artemis_Neck_Baked'), 'lily_shower': part('SBO_Lily_Shower_Neck'),
                 'lily_shower|07': part('SBO_Lily_Shower_Neck_07'),
                 'lily_shower|Baked': part('SBO_Lily_Shower_Neck_Baked')}}

def run(d, skins, man):
    (d / 'skins.lua').write_text(skins, encoding='utf-8')
    (d / 'manifest.json').write_text(json.dumps(man), encoding='utf-8')
    return subprocess.run([sys.executable, '-I', str(TOOL), '--skins', str(d / 'skins.lua'), '--necks',
                           str(d / 'manifest.json')], capture_output=True, text=True)

def main():
    with tempfile.TemporaryDirectory() as t:
        d = Path(t)
        r = run(d, SKINS, MAN)
        assert r.returncode == 0 and r.stdout.strip() == 'NECKLUA OK: 3 suit meshes, 2 rows, 2 suffixes', r.stdout + r.stderr
        # Each disagreement: exit 1 with its line.
        cases = []
        m = copy.deepcopy(MAN); del m['suit_bands'][S07B]
        cases.append(('a mesh in the Lua only', SKINS, m, S07B + ': band 07 in the Lua, None in the manifest'))
        cases.append(('a mesh in the manifest only', SKINS.replace("    ['%s']='07',\n" % S07B, ''), MAN,
                      S07B + ': band None in the Lua, 07 in the manifest'))
        m = copy.deepcopy(MAN); m['suit_bands'][S47] = '07'
        cases.append(('a suffix differs', SKINS, m, S47 + ': band Baked in the Lua, 07 in the manifest'))
        m = copy.deepcopy(MAN); del m['parts']['lily_shower']; del m['parts']['lily_shower|07']
        del m['parts']['lily_shower|Baked']
        cases.append(('a row of Skins.rows without a part', SKINS, m, 'lily_shower: no band in the manifest'))
        m = copy.deepcopy(MAN); del m['parts']['lily|Baked']
        cases.append(('a row without a suffix part', SKINS, m, 'lily: no band Baked in the manifest'))
        m = copy.deepcopy(MAN); m['parts']['lily|07']['asset'] = 'SBO_Lily_Artemis_Neck_7'
        cases.append(('a part named otherwise', SKINS, m, 'lily|07: asset SBO_Lily_Artemis_Neck_7, the Lua loads '
                      'SBO_Lily_Artemis_Neck_07'))
        m = copy.deepcopy(MAN); m['parts']['lily|11'] = part('SBO_Lily_Artemis_Neck_11')
        cases.append(('a suffix part no suit wears', SKINS, m, 'lily|11: no suit wears it in the Lua'))
        for name, skins, man, line in cases:
            r = run(d, skins, man)
            out = r.stdout.splitlines()
            assert r.returncode == 1 and line in out and out[-1].startswith('NECKLUA FAIL'), name + ': ' + r.stdout + r.stderr
        # A skins.lua it cannot read: exit 2.
        for name, skins in (('no Skins.necks', SKINS.replace('Skins.necks=', 'Skins.other=')),
                            ('a line it cannot read', SKINS.replace("='Baked',", "=BAKED,"))):
            r = run(d, skins, MAN)
            assert r.returncode == 2 and r.stderr.startswith('input error:'), name + ': ' + r.stdout + r.stderr
    print('necklua_test ok')

if __name__ == '__main__':
    main()
