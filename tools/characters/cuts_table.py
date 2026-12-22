#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Writes the Lily cut table from tools/characters/data/cuts.json (the cut manifest tools/characters/suitfit.py
writes): native/src/characters/cuts_table.h (the suits with cuts and the suits whose one cut serves every skin group,
by asset name, for characters/cut.h's swap) and mod/StellarBladeOnline/Scripts/characters/cuts.lua (each suit's
object path and its cut per skin group of characters/skins.lua, for the face hook, the size claim and the menu stage).

  python3 -I tools/characters/cuts_table.py          write both files
  python3 -I tools/characters/cuts_table.py --check  exit 1 when either file differs from what the data gives

A cut keeps its suit's object name in /Game/Art/Character/SBO/LilyCuts/<group>/, or in .../all/ when the suit has no
skin material (one cut for every group). Every suit must have a cut for every group of skins.lua.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = Path(__file__).resolve().parent / 'data' / 'cuts.json'
SKINS = ROOT / 'mod/StellarBladeOnline/Scripts/characters/skins.lua'
HEADER = ROOT / 'native/src/characters/cuts_table.h'
LIST = ROOT / 'mod/StellarBladeOnline/Scripts/characters/cuts.lua'
ROOT_PATH = '/Game/Art/Character/SBO/LilyCuts/'
SHARED = 'all'
LICENSE = ['Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
           'SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
           'SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.']


def groups():
    """The skin groups of skins.lua, in its order."""
    text = SKINS.read_text(encoding='utf-8')
    body = text[text.index('Skins.groups={'):]
    return re.findall(r'^    ([a-z_]+)=\{\s*$', body, re.M)


def table():
    """{suit object path: {group: cut object path}} and the asset of each suit, checked against the folder rule."""
    cuts = json.loads(DATA.read_text())['cuts']
    names, out, asset = groups(), {}, {}
    for c in cuts:
        a = c['suit'].rsplit('.', 1)[1]
        if c['cut'] != '%s%s/%s.%s' % (ROOT_PATH, c['folder'], a, a) or c['folder'] not in (c['group'], SHARED):
            sys.exit('%s: cut %s is not in its folder' % (c['suit'], c['cut']))
        if c['group'] not in names: sys.exit('%s: no group %s in skins.lua' % (c['suit'], c['group']))
        out.setdefault(c['suit'], {})[c['group']] = c['cut']; asset[c['suit']] = a
    for suit, by in out.items():
        if set(by) != set(names): sys.exit('%s: cuts for %s, skins.lua has %s' % (suit, sorted(by), names))
        if len({p.split('/')[-2] == SHARED for p in by.values()}) != 1: sys.exit('%s: shared for some groups only' % suit)
    return dict(sorted(out.items())), asset, names


def shared(by): return all(p.split('/')[-2] == SHARED for p in by.values())


def header(cuts, asset):
    names = [asset[s] for s in cuts]
    one = [asset[s] for s, by in cuts.items() if shared(by)]
    lines = ['// ' + l for l in LICENSE] + [
        '// Written by tools/characters/cuts_table.py from tools/characters/data/cuts.json: do not edit. kCutSuits: the',
        '// suits of EVE that have Lily cuts, by asset name, in the containers zSBO_LilyCuts_<folder>_P (one per folder).',
        '// kSharedCuts: those whose one cut serves every Lily row (no skin material: the folder all). characters/cut.h',
        "// finds a suit in either text form of its mesh path. The cut's path: /Game/Art/Character/SBO/LilyCuts/<the",
        "// row's skin group or all>/<asset>.<asset>.", '#pragma once', '', '#include <cstddef>', '', 'namespace sbo::charcut {', '',
        'constexpr const char *kCutSuits[] = {'] + ['    "%s",' % n for n in names] + ['};',
        'constexpr size_t kCutSuitCount = %d;' % len(names),
        'constexpr const char *kSharedCuts[] = {'] + (['    "%s",' % n for n in one] or ['    nullptr,']) + ['};',
        'constexpr size_t kSharedCutCount = %d;' % len(one), '', '} // namespace sbo::charcut', '']
    return '\n'.join(lines)


def lua(cuts, names):
    lines = ['-- ' + l for l in LICENSE] + [
        '-- Written by tools/characters/cuts_table.py from tools/characters/data/cuts.json: do not edit. The Lily cuts of',
        "-- EVE's suits in the containers zSBO_LilyCuts_<folder>_P, one per folder (native/src/characters/cut.h swaps SB's",
        "-- suit for them in SB's dress): suits gives each suit's object path its cut per skin group of characters/skins.lua.",
        '-- A suit with no skin material has one cut for every group, in the folder all.',
        "local Skins=require('characters.skins')", 'local Cuts={}', 'Cuts.suits={']
    for suit, by in cuts.items():
        lines.append("    ['%s']={" % suit)
        lines += ["        %s='%s'," % (g, by[g]) for g in names]
        lines.append('    },')
    lines += ['}', 'local is={}', 'for _,by in pairs(Cuts.suits) do for _,cut in pairs(by) do is[cut]=true end end',
              "-- The cut of SB's suit (its object path) for the Lily row id (a roster id of skins.lua's rows), nil for none.",
              'function Cuts.of(suit,id)', '    local by,group=Cuts.suits[suit],Skins.rows[id]',
              '    return by and group and by[group] or nil', 'end',
              '-- Whether a mesh (its object path) is one of the cuts.', 'function Cuts.is(path) return is[path]==true end',
              'return Cuts', '']
    return '\n'.join(lines)


def main(argv):
    cuts, asset, names = table()
    files = {HEADER: header(cuts, asset), LIST: lua(cuts, names)}
    if '--check' in argv:
        stale = [str(p.relative_to(ROOT)) for p, t in files.items() if not p.is_file() or p.read_text() != t]
        if stale: print('stale: ' + ', '.join(stale))
        return 1 if stale else 0
    for p, t in files.items():
        p.write_text(t)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
