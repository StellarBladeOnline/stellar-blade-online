#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Writes the characters batch from characters/roster.lua and tools/characters/rows/items.json:
native/src/characters/characters_rows.h (the characters batch for rows/rows.h) and
mod/StellarBladeOnline/Scripts/characters/rows/list.lua (each character's aliases and IDs for the Lua side) and
native/src/characters/text.h (each item's name key and its text, characters/text_game.inc adds them to SB's
ItemStringTable).

  python3 -I tools/characters/rows/gen.py          write both files
  python3 -I tools/characters/rows/gen.py --check  exit 1 when either file differs from what the data gives

Per roster row, in roster order: an EquipmentTable Body row SBOChar_<id> (a copy of BS_20, ID equipment + look) that
mounts the row's body, keeps EVE's AnimBP (AnimAssetPath None) and sets bUseHidePonytail, so SB hides EVE's ponytail and
every ACC_HairPin itself; tachy, raven and hazel also hide Hair1 (their hair is in the body). Then an ItemTable suit
item SBOChar_<id> (a copy of BS_20, ID item + look) whose EquipmentAlias names that row, with no EquipableAlias, its own
name key Item_SBOChar_<id>_Name, SB's Lily costume icon for Lily's seven rows (the donor's icon for the others) and
SB's DLC condition group for scarlet (NIKKE) and lily_yorha (NieR). No hair row and no hair item.

Field offsets and their FPropertyParams (in the comments) were read on 2026-12-19 from SB-Win64-Shipping.exe of build
26123051 and again through Ghidra's memory, both the same (SBEquipmentTableProperty 0x146db3a70, SizeOf 0x258;
SBItemTableProperty 0x146db2cb0, SizeOf 0x1c0). Donors, icons, groups and the free IDs come from both 26123051 table
dumps.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
ROSTER = ROOT / 'mod/StellarBladeOnline/Scripts/characters/roster.lua'
DATA = Path(__file__).resolve().parent / 'items.json'
HEADER = ROOT / 'native/src/characters/characters_rows.h'
LIST = ROOT / 'mod/StellarBladeOnline/Scripts/characters/rows/list.lua'
TEXT = ROOT / 'native/src/characters/text.h'
# EquipmentTable fields (offset, rows/rows.h patch kind, FPropertyParams).
MOUNT = (0x30, 'string', 0x145dfcb60)       # MountingResourcePath
ANIM = (0xa4, 'name', 0x145dfc878)          # AnimAssetPath
HIDE_PONYTAIL = (0x224, 'u8', 0x145dfc2d0)  # bUseHidePonytail, a native bool
HIDE_SLOT = (0x225, 'u8', 0x145dfc360)      # HideMeshSlot, ESBEquipmentType
HAIR1 = 5                                   # EquipmentType_Hair1
# ItemTable fields.
NAME = (0x30, 'string', 0x145e0f220)        # Name, an ItemStringTable key
ICON = (0xd0, 'string', 0x145e0edf0)        # Asset2D
EQUIPABLE = (0x144, 'name', 0x145e0d870)    # EquipableAlias
EQUIPMENT = (0x15c, 'name', 0x145e0d818)    # EquipmentAlias
GROUP = (0x1ac, 'name', 0x145e0d400)        # ValidConditionGroup
ICON_PATH = "Texture2D'/Game/Art/UI/Texture/Item/LillyCostume/Deco_Icon_{0}.Deco_Icon_{0}'"


def roster():
    """[(id, name, look, body)] in roster order."""
    rows = []
    for block in re.findall(r"\n    \{id='.*?(?=\n    \{id='|\nlocal BY_ID)", ROSTER.read_text(), re.S):
        id_ = re.search(r"id='(\w+)'", block)[1]
        rows.append((id_, re.search(r"name='([^']+)'", block)[1], int(re.search(r"look=(\d+)", block)[1]),
                     re.search(r"\n\s+body='([^']+)'", block)[1]))
    return rows


def recipe():
    """The batch: [(table, name, donor, id, [(field, value)])], Body rows first, then the items."""
    data, chars = json.loads(DATA.read_text()), roster()
    body, items = [], []
    for id_, _, look, mesh in chars:
        alias = 'SBOChar_' + id_
        patches = [(MOUNT, mesh), (ANIM, 'None'), (HIDE_PONYTAIL, 1)]
        if id_ in data['hide_hair1']: patches.append((HIDE_SLOT, HAIR1))
        body.append(('equipment', alias, data['donor'], data['equipment'] + look, patches))
        patches = [(EQUIPMENT, alias), (EQUIPABLE, 'None'), (NAME, f'Item_{alias}_Name')]
        if id_ in data['icons']: patches.append((ICON, ICON_PATH.format(data['icons'][id_])))
        if id_ in data['groups']: patches.append((GROUP, data['groups'][id_]))
        items.append(('item', alias, data['donor'], data['item'] + look, patches))
    return chars, body + items


def header(rows):
    patches, lines, first = [], [], 0
    for table, name, donor, id_, fields in rows:
        patches.append(f'    // {name} ({"EquipmentTable" if table == "equipment" else "ItemTable"})')
        for (at, kind, params), value in fields:
            text = f'{float(value):g}, nullptr' if kind == 'u8' else f'0, "{value}"'
            patches.append(f'    {{0x{at:x}, Kind::{kind}, {text}}}, // params 0x{params:x}')
        lines.append(f'    {{Table::{table}, "{name}", "{donor}", {id_}u, {first}, {len(fields)}}},')
        first += len(fields)
    return '\n'.join([
        '// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
        '// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
        '// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.',
        '// Generated by tools/characters/rows/gen.py from characters/roster.lua and tools/characters/rows/items.json: do',
        '// not edit it by hand. The characters batch (kCharacters): per roster row an EquipmentTable Body row and an',
        '// ItemTable suit item, both SBOChar_<id> (see the generator for the fields and their reads).',
        '#pragma once', '', '#include "rows/rows.h"', '', 'namespace sbo::lion {', '',
        'constexpr Patch kCharactersPatches[] = {', *patches, '};',
        'constexpr Row kCharactersRecipe[] = {', *lines, '};',
        'constexpr size_t kCharactersRows = sizeof kCharactersRecipe / sizeof kCharactersRecipe[0];',
        'static_assert(kCharactersRows < 256, "a row index fits a byte");',
        'constexpr Batch kCharacters{"characters", kCharactersRecipe, kCharactersRows, kCharactersPatches};', '',
        '} // namespace sbo::lion', ''])


# Each patched field as core/enemy.lua reads it back: its property name, check kind and whether the donor differs.
CHECKS = {MOUNT: ('MountingResourcePath', 's', True), ANIM: ('AnimAssetPath', 'n', False),
          HIDE_PONYTAIL: ('bUseHidePonytail', 'b', True), HIDE_SLOT: ('HideMeshSlot', 'e', True),
          EQUIPMENT: ('EquipmentAlias', 'n', True), EQUIPABLE: ('EquipableAlias', 'n', False),
          NAME: ('Name', 's', True), ICON: ('Asset2D', 's', True), GROUP: ('ValidConditionGroup', 'n', True)}


def lua(chars, rows):
    data = json.loads(DATA.read_text())
    out = ['-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
           '-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
           '-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.',
           '-- Generated by tools/characters/rows/gen.py: do not edit it by hand. The characters batch for the Lua side.',
           '-- BY_ID: by roster id, the alias of both rows (alias), the EquipmentTable ID (equipment), the ItemTable ID',
           '-- (item) and the DLC condition group the item carries (group, or nil). ROWS: the rows as core/enemy.lua\'s',
           '-- Enemy.rows takes them ({table, name, ID, checks}), in the batch\'s order.',
           'local L={BY_ID={']
    for id_, _, look, _ in chars:
        group = data['groups'].get(id_)
        out.append(f"    {id_}={{alias='SBOChar_{id_}',equipment={data['equipment'] + look},item={data['item'] + look}"
                   + (f",group='{group}'" if group else '') + '},')
    out.append('},ROWS={')
    for table, name, _, id_, fields in rows:
        checks = []
        for field, value in fields:
            prop, kind, changed = CHECKS[field]
            v = str(int(value)) if kind in ('b', 'e') else json.dumps(value)  # Double quotes: an icon holds '.
            checks.append(f"{{'{prop}','{kind}',{v},{str(changed).lower()}}}")
        out.append(f"    {{'{'EquipmentTable' if table == 'equipment' else 'ItemTable'}','{name}',{id_},{{"
                   + ','.join(checks) + '}},')
    return '\n'.join(out + ['}}', 'return L', ''])


def text(chars):
    """The name keys and their texts: the roster's name, one text for every culture, as SP's own keys
    (online/modes/sp/text.h). No Game.locres names these keys."""
    keys = [f'    {{u"Item_SBOChar_{id_}_Name", u{json.dumps(name)}}},' for id_, name, _, _ in chars]
    return '\n'.join([
        '// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
        '// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
        '// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.',
        '// characters\' copy of online/modes/sp/text.h\'s ItemStringTable pass. The SBOChar_ items\' name keys (ItemTable',
        '// Name, characters/characters_rows.h) and their texts, added at run time to SB\'s live ItemStringTable by',
        '// characters/text_game.inc. Generated by tools/characters/rows/gen.py from characters/roster.lua: do not edit',
        '// it by hand. The keys are SBO\'s own: no Game.locres names them, so every culture shows the text below.',
        '// tests/native/characters/text_test.cpp checks it on the build machine.',
        '//',
        '// SB\'s item names come from FUN_142632e30 with this table and the key ItemTable Name (+0x30); a missing key',
        '// shows <key> (READS-SUMMARY R9). The table is a UStringTable of the base container (pakchunk0, read 2026-12-19',
        '// with two parsers), loaded at boot as /Game/Local/Localize/ItemStringTable.ItemStringTable (online/modes/sp/',
        '// text.h\'s reads). A key goes in as ImportStrings adds one, under the table\'s two locks. Nothing is removed.',
        '#pragma once', '', '#include <cstddef>', '#include <cstdint>', '#include <string>', '',
        'namespace sbo::chartext {', 'constexpr uint64_t kCheckMs = 250;', '',
        'struct Key {', '  const char16_t *key, *text;', '};',
        'constexpr Key kKeys[] = {', *keys, '};',
        'constexpr size_t kKeyCount = sizeof kKeys / sizeof *kKeys;',
        'constexpr wchar_t kTable[] = L"/Game/Local/Localize/ItemStringTable.ItemStringTable";', '',
        '// What the passes did: whether one ended, the passes that wrote, the keys the last of them added.',
        'struct Passes {', '  bool filled = false;', '  uint32_t passes = 0, added = 0;', '};', '',
        '// One pass. Game: open() true when the table is registered and loaded (held until close(), always called),',
        '// has(key), lock() and unlock() (both of its locks), add(key, text). The table is written until a pass ended,',
        '// then again only when it no longer holds the first key. Only absent keys are added.',
        'template <class Game> void pass(Game &g, Passes &p) {',
        '  if (g.open() && (!p.filled || !g.has(kKeys[0].key))) {',
        '    uint32_t added = 0;', '    g.lock();',
        '    for (const Key &k : kKeys)', '      if (!g.has(k.key))', '        g.add(k.key, k.text), ++added;',
        '    g.unlock();', '    p.filled = true, p.added = added, ++p.passes;', '  }', '  g.close();', '}', '',
        '// The word the game thread publishes. The worker\'s log line for it.',
        'constexpr uint32_t pack(uint32_t passes, uint32_t added) { return passes << 8 | (added & 0xff); }',
        'inline std::string line(uint32_t word) {',
        '  return "chartext ItemStringTable: " + std::to_string(word & 0xff) + " of the characters\' " +',
        '         std::to_string(kKeyCount) + " item names added (pass " + std::to_string(word >> 8) + ")";', '}',
        '} // namespace sbo::chartext', ''])


def main(argv):
    chars, rows = recipe()
    files = {HEADER: header(rows), LIST: lua(chars, rows), TEXT: text(chars)}
    if '--check' in argv:
        stale = [str(p.relative_to(ROOT)) for p, t in files.items() if not p.is_file() or p.read_text() != t]
        if stale: print('stale: ' + ', '.join(stale))
        return 1 if stale else 0
    for p, t in files.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(t)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
