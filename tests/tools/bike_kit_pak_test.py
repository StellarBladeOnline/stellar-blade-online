#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/bike/kit_pak.py's choice, rename and checks on a fake staging list: no retoc, no archive.
Run: python3 tests/tools/bike_kit_pak_test.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools' / 'bike'))
import kit_pak as kp  # noqa: E402

B = 'SB/Content/Mods/Batcycle/'
# The legacy files of Eve On Wheels 2.5.0's two containers, a few of each kind.
FAKE = [B + 'Bike/SM_Batcycle_Body.uasset', B + 'Bike/SM_Batcycle_Body.uexp',
        B + 'Bike/C_BatCycle_Tire_SetA_1_Base_N.uasset', B + 'Bike/C_BatCycle_Tire_SetA_1_Base_N.ubulk',
        B + 'Bike/M_Batcycle_Custo_01_Tire.uasset', B + 'Bike/T_Flowmap_N.uasset', B + 'Label_Batcycle.uasset',
        B + 'Eve_BatcyclePose.uasset', B + 'Eve_BatcyclePose.uexp', B + 'Sound/BC_Eng0.ubulk',
        'SB/Content/Mods/Other/Sound/BC_Eng0.uasset', B + 'Sound/Extra/BC_Eng0.uasset']
FAKE += [B + k + e for k in kp.KEEP for e in ('.uasset', '.uexp')]

fails = 0


def check(name, ok):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name)
    fails += 0 if ok else 1


picked = {p: kp.wanted(p) for p in FAKE if kp.wanted(p)}
check('40 files picked: the 20 kept packages', len(picked) == 40)
check('no Batcycle model, pose or label picked', not any(
    s in p for p in picked for s in ('SM_', 'C_BatCycle', 'M_Batcycle', 'T_Flowmap', 'Label_', 'BatcyclePose')))
check('every pick moves to SBO_Bike', all(d == 'SB/Content/Mods/SBO_Bike/' + p[len(B):] for p, d in picked.items()))
check('a bulk file or another folder stays out', kp.wanted(B + 'Sound/BC_Eng0.ubulk') is None
      and kp.wanted('SB/Content/Mods/Other/Sound/BC_Eng0.uasset') is None
      and kp.wanted(B + 'Sound/Extra/BC_Eng0.uasset') is None)
check('16 sounds and 4 animations kept', len(kp.SOUNDS) == 16 and len(kp.ANIMS) == 4)

head = b'\x22\x00\x00\x00/Game/Mods/Batcycle/Sound/BC_Hit\x00 x /Game/Mods/Batcycle/Sound/BC_Hit.BC_Hit\x00'
data, n = kp.rename(head)
check('the rename keeps the length', len(data) == len(head) and n == 2)
check('the rename leaves no Batcycle folder', b'Batcycle' not in data and data.count(b'/Game/Mods/SBO_Bike/') == 2)
own = '/Game/Mods/SBO_Bike/Sound/BC_Hit'
check('own path and engine imports pass',
      kp.bad_imports(own, data + b'\x00/Script/Engine\x00/Script/CoreUObject\x00') == [])
check('an import of the Batcycle model is caught', kp.bad_imports(
    own, data + b'\x00/Game/Mods/SBO_Bike/Bike/SM_Batcycle_Body\x00') == ['/Game/Mods/SBO_Bike/Bike/SM_Batcycle_Body'])

ROW = 'zSBO_BikeKit_P  0000000000000000000000002 1 ExportBundleData 10 ../../../SB/Content/Mods/SBO_Bike/%s.uasset'
good = '\n'.join([ROW % k for k in kp.KEEP] + ['zSBO_BikeKit_P 0a - ContainerHeader 1264 -'])
check('the full kit listing passes', kp.bad_listing(good) == [])
check('a C_BatCycle package is caught', len(kp.bad_listing(
    good + '\n' + ROW.replace('SBO_Bike/%s', 'Batcycle/Bike/%s') % 'C_BatCycle_Tire_SetA_1_Base_N')) == 1)
check('a package outside the kit is caught', len(kp.bad_listing(good + '\n' + ROW % 'Eve_RidePose')) == 1)
check('a missing package is caught', kp.bad_listing('\n'.join(ROW % k for k in kp.KEEP[1:])) ==
      ['missing ../../../SB/Content/Mods/SBO_Bike/Sound/BC_Boost.uasset'])
sys.exit(1 if fails else 0)
