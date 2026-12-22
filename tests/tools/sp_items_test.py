#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/sp/items.py on a fake sbo-catalogue.txt (no SP data): the rewards on sale in catalogue order, each line in the
form sbo-api's readSpItems takes; a kind not for sale, a second line of an id, a bad line and an item that needs a
dropped one left out; every need listed in the file; the ids the same as contract.lua's catalogue (what the mod's buy
sends); no file without version=1; mode 600.
Run: python3 -I tests/tools/sp_items_test.py"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / 'tools/sp/items.py'
CATALOGUE = '\n'.join([
    'version=1',
    'sbo=1',
    'cleared=1:2',
    'tier=1|1|Stage_one|One',
    'item=d1_c1|1|colour|1|-|Colour 1',
    'item=d2_a1|2|accessory|0|d1_c1|Acc | with a bar',
    'item=d1_o1|1|outfit|0|-|Outfit 1',
    'item=d3_t1|3|track|0|d1_o1|Track after the outfit',
    'item=d4_t2|4|track|0|d3_t1|Track after that track',
    'item=d1_c1|1|colour|0|-|Colour 1 again',
    'item=bad id|1|colour|0|-|Space in the id',
    'item=d7_c1|7|colour|0|-|Tier 7',
    'item=d6_p1|6|prime|0|d1_c1,d2_a1|Prime',
    '',
]) + '\n'
SERVER_LINE = re.compile(r'^([0-9A-Za-z_-]{1,40}) (colour|accessory|track|prime) ([1-6]) (\S+)$')


def run(catalogue, out):
    src = out.parent.parent / 'sbo-catalogue.txt'
    src.write_text(catalogue, encoding='utf-8')
    return subprocess.run([sys.executable, '-I', str(TOOL), str(src), '--out', str(out)], capture_output=True,
                          text=True)


with tempfile.TemporaryDirectory() as tmp:
    out = Path(tmp) / 'cfg' / 'sp-items.txt'
    r = run(CATALOGUE, out)
    assert r.returncode == 0, r.stderr
    body = [ln for ln in out.read_text(encoding='utf-8').splitlines() if not ln.startswith('#')]
    assert body == ['d1_c1 colour 1 -', 'd2_a1 accessory 2 d1_c1', 'd6_p1 prime 6 d1_c1,d2_a1'], body
    assert all(SERVER_LINE.match(ln) for ln in body), body
    ids = {ln.split()[0] for ln in body}
    assert all(n in ids for ln in body for n in ln.split()[3].split(',') if n != '-'), 'a need not in the file'
    for iid in ('d1_o1', 'd3_t1', 'd4_t2'):
        assert f'sp items: {iid} left out' in r.stderr, r.stderr
    assert 'd1_c1 left out: named twice' in r.stderr, r.stderr
    if os.name == 'posix':  # Windows keeps no Unix mode bits: chmod there only sets read-only.
        assert (out.stat().st_mode & 0o777) == 0o600 and (out.parent.stat().st_mode & 0o777) == 0o700
    assert '3 rewards written' in r.stdout, r.stdout

    # The ids are the ones contract.lua reads (the mod's buy sends them): the same parse on both sides.
    lua = shutil.which('lua5.4')
    if lua:
        code = ("package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path "
                "local C=require('online.modes.sp.economy.contract') "
                "local c=assert(C.catalogue(io.read('a'))) "
                "for _,it in ipairs(c.items) do print(it.id..' '..it.kind..' '..it.tier) end")
        got = subprocess.run([lua, '-e', code], input=CATALOGUE, capture_output=True, text=True, cwd=ROOT, check=True)
        lua_items = got.stdout.split('\n')
        for ln in body:
            iid, kind, tier, _ = ln.split()
            assert f'{iid} {kind} {tier}' in lua_items, (ln, lua_items)
        lua_ids = [ln.split()[0] for ln in lua_items if ln]
        assert 'bad id' not in lua_ids and 'd7_c1' not in lua_ids, lua_ids
    else:
        print('sp_items_test: lua5.4 not found, the contract.lua check is skipped')

    # Without version=1 no file is written.
    out.unlink()
    r = run('item=d1_c1|1|colour|0|-|Colour 1\n', out)
    assert r.returncode != 0 and 'version=1' in r.stderr and not out.exists(), r.stderr

print('sp_items_test ok')
