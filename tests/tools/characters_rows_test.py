#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/rows/gen.py and its output: 18 EquipmentTable Body rows and 18 ItemTable suit items, one each per
roster id, each item with its own name key; tachy, raven and hazel hide Hair1; every Body row sets bUseHidePonytail
and keeps EVE's AnimBP; scarlet and lily_yorha carry their DLC groups and no other item does; no hair row or item;
every ID inside its range and used by no other SBO batch header; the header and the Lua list equal the generator's
output."""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HEADER = ROOT / 'native/src/characters/characters_rows.h'
LIST = ROOT / 'mod/StellarBladeOnline/Scripts/characters/rows/list.lua'
GEN = ROOT / 'tools/characters/rows/gen.py'
ROW = re.compile(r'\{Table::(\w+), "([^"]+)", (?:"([^"]+)"|nullptr), (\d+)u?, (\d+), (\d+)\}')
PATCH = re.compile(r'\{0x([0-9a-f]+), Kind::(\w+), ([0-9.]+), (?:"([^"]*)"|nullptr)\}')


def batch():
    text = HEADER.read_text()
    patches = [(int(a, 16), k, float(f), t) for a, k, f, t in PATCH.findall(text.split('kCharactersRecipe')[0])]
    rows = []
    for table, name, donor, id_, first, count in ROW.findall(text):
        rows.append((table, name, donor, int(id_), {at: (f if k == 'u8' else t)
                                                    for at, k, f, t in patches[int(first):int(first) + int(count)]}))
    return rows


def main():
    assert subprocess.run([sys.executable, '-I', str(GEN), '--check']).returncode == 0, 'the files are the output'
    roster = re.findall(r"\n    \{id='(\w+)'", (ROOT / 'mod/StellarBladeOnline/Scripts/characters/roster.lua').read_text())
    assert len(roster) == 18
    rows = batch()
    body = [r for r in rows if r[0] == 'equipment']
    items = [r for r in rows if r[0] == 'item']
    assert len(body) == 18 and len(items) == 18 and len(rows) == 36
    assert [r[1] for r in body] == [r[1] for r in items] == ['SBOChar_' + i for i in roster]
    assert all(r[2] == 'BS_20' for r in rows), 'donor BS_20 (EquipmentTable 40040, ItemTable 2000036)'
    for _, name, _, id_, f in body:
        assert 72000 <= id_ <= 72099
        assert f[0x30].startswith('/Game/') and f[0xa4] == 'None' and f[0x224] == 1.0, name
        assert (f.get(0x225) == 5.0) == (name in ('SBOChar_tachy', 'SBOChar_raven', 'SBOChar_hazel')), name
    keys = set()
    for _, name, _, id_, f in items:
        assert 2002000 <= id_ <= 2002099 and f[0x15c] == name and f[0x144] == 'None'
        assert f[0x30] == f'Item_{name}_Name'
        keys.add(f[0x30])
        group = {'SBOChar_scarlet': 'CG_NikkeDLC_Item', 'SBOChar_lily_yorha': 'CG_NierDLC_Item'}.get(name)
        assert f.get(0x1ac) == group, name
        assert (0xd0 in f) == name.startswith('SBOChar_lily'), name
    assert len(keys) == 18
    assert not any('hair' in r[1].lower() for r in rows), 'no hair row or item'
    # IDs free in every other SBO batch header (the table dumps of 26123051 hold none of them either: read 2026-12-19).
    taken = set()
    for h in (ROOT / 'native/src').rglob('*_rows.h'):
        if h != HEADER:
            taken |= {(t, int(i)) for t, _, _, i, _, _ in ROW.findall(h.read_text())}
    assert not any((r[0], r[3]) in taken for r in rows)
    assert len({(r[0], r[3]) for r in rows}) == 36
    lua = LIST.read_text()
    assert lua.count("alias='SBOChar_") == 18 and "lily_yorha={alias='SBOChar_lily_yorha',equipment=72017,item=2002017,group='CG_NierDLC_Item'}" in lua
    print('characters_rows_test: ok')


if __name__ == '__main__':
    main()
