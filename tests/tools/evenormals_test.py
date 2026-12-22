#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/evenormals.py on a made-up skinbake.py manifest. One MA_Skin_EVE MI (BaseNormal) has MICs for two
groups, each with its own baked normal map. One MA_HumanSkin_Ver01 MI (BakedNormal) has one MIC. Every MIC also names
a base colour, a shared ORSS and a game texture. The tool must write each normal map's EVE source into the MIC, drop the
normal maps no MIC names any more and leave the other maps, the MIC paths, the Lua map and the units as they are. A map
given to --keep stays in the manifest and in its MIC. A --keep path that is not a baked normal map and a source under
SBO's folder exit 2.
Run: python3 -I tests/tools/evenormals_test.py"""
import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / 'tools/characters/evenormals.py'
SKIN = '/Game/Art/Character/SBO/Lily/Skin/'
EVE = '/Game/Art/Character/PC/CH_P_EVE_ReferenceBody/'
MI1, MI2 = EVE + 'Materials/MI_CH_P_EVE_BB_V01', '/Game/Art/Character/PC/CH_P_EVE_47/Materials/CH_P_EVE_47_BB'
SRC1, SRC2 = EVE + 'Textures/CH_P_EVE_BaseBody_N', '/Game/Art/Character/PC/CH_P_EVE_47/Textures/CH_P_EVE_47_BB_N'
MICRO = '/Game/Art/Materials/HEad/skin_micro_N'

def tex(kind, source, groups):
    return {'file': '/nowhere/%s.png' % kind, 'kind': kind, 'source': source, 'groups': groups, 'format': 'PF_BC5' if kind == 'N' else 'PF_DXT1'}

def mic(name, normal_param, normal, a):
    return {'mic': SKIN + name, 'object': SKIN + name + '.' + name, 'association': 'GlobalParameter', 'index': -1,
            'textures': {'BaseColor': a, normal_param: normal, 'ORSS Mask': SKIN + 'T_SBO_ORSS', 'MicroNormal': MICRO}}

N1, N1Y, N2 = SKIN + 'T_SBO_lily_BB_N', SKIN + 'T_SBO_lily_yorha_BB_N', SKIN + 'T_SBO_lily_47_N'
MAN = {'textures': {N1: tex('N', SRC1, ['lily']), N1Y: tex('N', SRC1, ['lily_yorha']), N2: tex('N', SRC2, ['lily']),
                    SKIN + 'T_SBO_lily_BB_A': tex('A', EVE + 'Textures/CH_P_EVE_BaseBody_A', ['lily']),
                    SKIN + 'T_SBO_ORSS': tex('ORSS', EVE + 'Textures/CH_P_EVE_BB_V01_ORSS', ['lily', 'lily_yorha'])},
       'mics': {MI1: {'lily': mic('MI_SBO_lily_BB', 'BaseNormal', N1, SKIN + 'T_SBO_lily_BB_A'),
                      'lily_yorha': mic('MI_SBO_lily_yorha_BB', 'BaseNormal', N1Y, SKIN + 'T_SBO_lily_BB_A')},
                MI2: {'lily': mic('MI_SBO_lily_47', 'BakedNormal', N2, SKIN + 'T_SBO_lily_BB_A')}},
       'lua': {'lily': {MI1 + '.MI_CH_P_EVE_BB_V01': SKIN + 'MI_SBO_lily_BB.MI_SBO_lily_BB'}},
       'units': {'CH_P_EVE_BaseBody_A': {'groups': {'lily': {'maps': {'N_' + SRC1 + '_False': N1}}}}}}

def run(man, *extra):
    with tempfile.TemporaryDirectory() as d:
        src, out = Path(d) / 'skin.json', Path(d) / 'out.json'
        src.write_text(json.dumps(man))
        r = subprocess.run([sys.executable, '-I', str(TOOL), '--manifest', str(src), '--out', str(out), *extra], capture_output=True, text=True)
        return r, (json.loads(out.read_text()) if out.exists() else None)

fails = []
def check(ok, what):
    if not ok: fails.append(what)

# every baked normal map goes back to its EVE source
r, got = run(MAN)
check(r.returncode == 0, 'exit %d: %s' % (r.returncode, r.stderr.strip()[-300:]))
if got:
    check(got['mics'][MI1]['lily']['textures']['BaseNormal'] == SRC1, 'MA_Skin_EVE MIC BaseNormal not moved to EVE\'s map')
    check(got['mics'][MI1]['lily_yorha']['textures']['BaseNormal'] == SRC1, 'second group BaseNormal not moved')
    check(got['mics'][MI2]['lily']['textures']['BakedNormal'] == SRC2, 'MA_HumanSkin_Ver01 MIC BakedNormal not moved')
    check(sorted(got['textures']) == sorted(p for p in MAN['textures'] if p not in (N1, N1Y, N2)), 'dropped maps: %s' % sorted(got['textures']))
    for k in ('BaseColor', 'ORSS Mask', 'MicroNormal'):
        check(got['mics'][MI1]['lily']['textures'][k] == MAN['mics'][MI1]['lily']['textures'][k], k + ' changed')
    check({k: v for k, v in got['mics'][MI1]['lily'].items() if k != 'textures'} == {k: v for k, v in MAN['mics'][MI1]['lily'].items() if k != 'textures'},
          'a MIC field other than its textures changed')
    check(got['lua'] == MAN['lua'], 'Lua map changed')
    check(got['units'] == MAN['units'], 'units changed')
    check(got['textures'][SKIN + 'T_SBO_ORSS'] == MAN['textures'][SKIN + 'T_SBO_ORSS'], 'ORSS map entry changed')

# a kept map stays in its MIC and in the manifest, the other group's map still moves
r, got = run(MAN, '--keep', N1)
check(r.returncode == 0, 'keep: exit %d: %s' % (r.returncode, r.stderr.strip()[-300:]))
if got:
    check(got['mics'][MI1]['lily']['textures']['BaseNormal'] == N1, 'kept map not kept in its MIC')
    check(N1 in got['textures'] and got['textures'][N1] == MAN['textures'][N1], 'kept map dropped or changed')
    check(got['mics'][MI1]['lily_yorha']['textures']['BaseNormal'] == SRC1, 'keep: the other group did not move')
    check(N1Y not in got['textures'] and N2 not in got['textures'], 'keep: moved maps not dropped')

# exit 2: --keep names no baked normal map
for bad in (SKIN + 'T_SBO_lily_BB_A', SKIN + 'T_SBO_none_N'):
    r, got = run(MAN, '--keep', bad)
    check(r.returncode == 2 and got is None and 'not a baked normal map' in r.stderr, 'keep %s: exit %d, out written %s, %s' % (bad, r.returncode, got is not None, r.stderr.strip()[-200:]))

# exit 2: a normal map's source under SBO's folder
m = copy.deepcopy(MAN); m['textures'][N2]['source'] = SKIN + 'T_SBO_other_N'
r, got = run(m)
check(r.returncode == 2 and got is None and 'source under' in r.stderr, 'SBO source: exit %d, out written %s, %s' % (r.returncode, got is not None, r.stderr.strip()[-200:]))

if fails:
    print('evenormals_test FAIL\n  ' + '\n  '.join(fails))
    sys.exit(1)
print('evenormals_test OK')
