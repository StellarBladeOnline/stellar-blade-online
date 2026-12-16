#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/online_items.py on a fake ItemTable of eight rows (no game data): one line per row sorted by name with the
row's ID as third field (none for ID 0), the outfit slots of an official SB cosmetic as fourth field (suit, hair, ear,
face from ApplyEquipType, none for ID 0 or another equip type), each line passes sbo-api's parser of SBO_ONLINE_ITEMS,
the file has mode 600 even over an old file. A table without BetaCrystal or without any outfit row, a bad row name, a
MaxAmount of 0, a row with no ID or no ApplyEquipType list and an ID above 4294967295 are refused. A fake eve-extract
checks that the tool shows it the base containers of --paks only (no ~mods, no LogicMods) and asks for ItemTable in
json mode.
Run: python3 -I tests/tools/online_items_test.py"""
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / 'tools/online_items.py'
SLOT = r'(?:suit|hair|ear|face)'
# itemLines of SBO-Server api/src/online.ts
SERVER_LINE = re.compile(rf'^(\S+)\s+([1-9]\d{{0,9}})(?:\s+([1-9]\d{{0,9}})(?:\s+({SLOT}(?:,{SLOT})*))?)?$')
# ApplyEquipType as eve-extract writes it: a list of ESBEquipType enumerator names (build 26123051 rows carry no
# "ESBEquipType::" prefix in the list; the tool also takes the prefixed form).
ROWS = {'Suit_02': {'ID': 2, 'MaxAmount': 1, 'ApplyEquipType': ['ESBEquipType_NanoSuit']},
        'BetaCrystal': {'ID': 9001, 'MaxAmount': 100000000, 'ApplyEquipType': []},
        'Bullet_Normal': {'ID': 5, 'MaxAmount': 999999, 'ApplyEquipType': [],
                          'MaxAmountOverrideActorStat': 'ESBActorStatType::ActorStatType_ItemStackBullet1'},
        'Item.Odd-Name_1': {'ID': 7, 'MaxAmount': 15, 'ApplyEquipType': []},
        'No_Id_Row': {'ID': 0, 'MaxAmount': 3, 'ApplyEquipType': ['ESBEquipType_NanoSuit']},
        'Hair_001': {'ID': 41, 'MaxAmount': 1, 'ApplyEquipType': ['ESBEquipType::ESBEquipType_Hair1']},
        'Mask_Two': {'ID': 42, 'MaxAmount': 1,
                     'ApplyEquipType': ['ESBEquipType_Accessory2', 'ESBEquipType_Drone', 'ESBEquipType_Accessory1']},
        'Hair_ShortTail': {'ID': 43, 'MaxAmount': 1, 'ApplyEquipType': ['ESBEquipType_Accessory5']}}
FAILED = []


def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok:
        FAILED.append(what)


def table(folder, rows):
    path = Path(folder, 'ItemTable.json')
    path.write_text(json.dumps([{'Type': 'DataTable', 'Name': 'ItemTable', 'Rows': rows}]))
    return path


def run(*args):
    return subprocess.run([sys.executable, '-I', str(TOOL), *map(str, args)], capture_output=True, text=True)


with tempfile.TemporaryDirectory() as tmp:
    out = Path(tmp, 'conf/items.txt')
    r = run('--table', table(tmp, ROWS), '--out', out)
    check(r.returncode == 0, f'a good table is written ({r.stderr.strip()})')
    text = out.read_text()
    items = [line for line in text.splitlines() if line and not line.startswith('#')]
    check(items == ['BetaCrystal 100000000 9001', 'Bullet_Normal 999999 5', 'Hair_001 1 41 hair', 'Hair_ShortTail 1 43',
                    'Item.Odd-Name_1 15 7', 'Mask_Two 1 42 ear,face', 'No_Id_Row 3', 'Suit_02 1 2 suit'],
          f'one line per row, sorted, with MaxAmount, ID (none for ID 0) and the outfit slots: {items}')
    check(all(SERVER_LINE.match(line) and int(SERVER_LINE.match(line)[3] or 1) <= 0xFFFFFFFF for line in items),
          'every line passes the server parser')
    check(stat.S_IMODE(out.stat().st_mode) == 0o600, 'the file has mode 600')
    check(stat.S_IMODE(out.parent.stat().st_mode) == 0o700, 'a new folder has mode 700')
    check(not Path(str(out) + '.part').exists(), 'no .part file is left')

    out.chmod(0o644)
    Path(str(out) + '.part').write_text('old')
    Path(str(out) + '.part').chmod(0o644)
    check(run('--table', table(tmp, ROWS), '--out', out).returncode == 0, 'a second run replaces the file')
    check(stat.S_IMODE(out.stat().st_mode) == 0o600, 'a replaced file has mode 600')

    for rows, what in (({k: v for k, v in ROWS.items() if k != 'BetaCrystal'}, 'BetaCrystal'),
                       ({**ROWS, 'Bad Name': {'ID': 1, 'MaxAmount': 1, 'ApplyEquipType': []}}, 'Bad Name'),
                       ({**ROWS, 'Zero': {'ID': 1, 'MaxAmount': 0, 'ApplyEquipType': []}}, 'Zero'),
                       ({**ROWS, 'Big': {'ID': 1, 'MaxAmount': 1_000_000_001, 'ApplyEquipType': []}}, 'Big'),
                       ({**ROWS, 'NoId': {'MaxAmount': 1, 'ApplyEquipType': []}}, 'NoId'),
                       ({**ROWS, 'NoEquip': {'ID': 9, 'MaxAmount': 1}}, 'NoEquip'),
                       ({k: v for k, v in ROWS.items() if k not in ('Suit_02', 'Hair_001', 'Mask_Two')}, 'outfit'),
                       ({**ROWS, 'BigId': {'ID': 0x1_0000_0000, 'MaxAmount': 1, 'ApplyEquipType': []}}, 'BigId')):
        bad = Path(tmp, 'bad.txt')
        r = run('--table', table(tmp, rows), '--out', bad)
        check(r.returncode == 1 and what in r.stderr and not bad.exists(), f'{what} is refused: {r.stderr.strip()}')

    # A fake eve-extract: it records what --paks holds and writes the dump where the real one does.
    paks = Path(tmp, 'Paks')
    (paks / '~mods').mkdir(parents=True)
    (paks / 'LogicMods').mkdir()
    for name in ('pakchunk0-WindowsNoEditor.utoc', 'pakchunk0-WindowsNoEditor.ucas', 'global.utoc', 'notes.txt',
                 '~mods/zMod_P.utoc', 'LogicMods/Logic.pak'):
        (paks / name).write_text('')
    seen = Path(tmp, 'seen.json')
    fake = Path(tmp, 'eve-extract')
    fake.write_text(f'''#!{sys.executable} -I
import json, os, sys
a = sys.argv[1:]
paks, out = a[a.index('--paks') + 1], a[a.index('--out') + 1]
json.dump({{'paks': sorted(os.listdir(paks)), 'rest': a[a.index('--out') + 2:]}}, open({str(seen)!r}, 'w'))
os.makedirs(out + '/json')
open(out + '/json/ItemTable.json', 'w').write(open({str(Path(tmp, 'ItemTable.json'))!r}).read())
print('OK\\tSB/Content/Local/Data/ItemTable\\tItemTable.json')
''')
    fake.chmod(0o755)
    table(tmp, ROWS)
    out2 = Path(tmp, 'items2.txt')
    r = run('--eve-extract', fake, '--paks', paks, '--usmap', 'u.usmap', '--oodle', 'o.so', '--out', out2)
    check(r.returncode == 0 and out2.read_text().splitlines()[2:] == items, f'the eve-extract form writes the same lines'
          f' ({r.stderr.strip()})')
    got = json.loads(seen.read_text())
    check(got['paks'] == ['global.utoc', 'pakchunk0-WindowsNoEditor.ucas', 'pakchunk0-WindowsNoEditor.utoc'],
          f'eve-extract sees the base containers only: {got["paks"]}')
    check(got['rest'] == ['json', 'SB/Content/Local/Data/ItemTable'], f'it asks for ItemTable in json mode: {got["rest"]}')

    fake.write_text(f'#!{sys.executable} -I\nimport sys\nprint("FAIL\\tSB/Content/Local/Data/ItemTable\\tno game file")\n')
    r = run('--eve-extract', fake, '--paks', paks, '--usmap', 'u', '--oodle', 'o', '--out', Path(tmp, 'x.txt'))
    check(r.returncode == 1 and not Path(tmp, 'x.txt').exists(), 'a failed extract writes nothing')

sys.exit(f'{len(FAILED)} failed' if FAILED else 0)
