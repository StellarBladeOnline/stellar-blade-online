#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""online_items.py - writes the items file of the server's Online save (SBO_ONLINE_ITEMS of sbo-api) from SB's own
ItemTable: one line '<ItemTable row name> <MaxAmount> <Id> <outfit slots>' per row, sorted by name, after '#' comment
lines. A row whose Id is 0 gets no third or fourth field (sbo-api takes Ids of 1 to 4294967295). A row with no outfit
slot gets no fourth field.

  python3 -I tools/online_items.py --eve-extract <binary> --paks <SB/Content/Paks> --usmap <file> --oodle <file>
      [--out <file>]
  python3 -I tools/online_items.py --table <ItemTable.json> [--out <file>]

The first form runs eve-extract (json mode, read only) on SB/Content/Local/Data/ItemTable through a folder of links to
the base containers at the root of --paks only, so a mod under ~mods or LogicMods cannot change the list. The work
folder is made under ~/.cache and removed at the end. The second form reads an eve-extract dump of that table.
--out defaults to ~/.config/sbo/online-items.txt. The file is written with mode 600 and replaced in one step; its
folder is made with mode 700 when it is missing. The file holds game data: it stays on this PC, outside both
repositories.

Every row is written, BetaCrystal among them (exit 1 without it or without any outfit row). A row name must pass
sbo-api's item check ([0-9A-Za-z_.-]{1,128}), MaxAmount must be 1 to 1000000000 (sbo-api's MAX_VALUE), Id must be 0 to
4294967295 and ApplyEquipType must be a list, else exit 1 with the row named. sbo-api's relay shows the Id of each
item she wears in the outfit record (outfitOf in api/src/online.ts), as online/mmo/acts/items.lua does from the game.
Without it every outfit shows item 0. The outfit slots mark an official SB cosmetic: sbo-api lets every account wear
it in those slots with no holding (her decision 1 of 2026-12-08). They come from the row's ApplyEquipType: 5 suit,
8 hair, 10 ear, 11 face, joined by commas in that order (Shell.OUTFIT of online/entry/shell.lua). Other equip types give
no word.

Fields, read on build 26123051 (SBItemTableProperty, FStructParams 0x146db2cb0: size 0x1c0, 59 properties):
- MaxAmount: int32 at +0x84, FPropertyParams 0x145e0f120. The game's max count (FUN_141be1440 returns row+0x84).
- MaxAmountOverrideActorStat: byte enum at +0x88, FPropertyParams 0x145e0f020. When it is set and the item goes to
  the player's bucket, FUN_141be1440 returns that actor stat instead of MaxAmount. Seven rows set it (bullets and the
  recovery potion). The file keeps their MaxAmount (999999 in build 26123051). The actor stat's value is not read.
- Id: UInt32 at +0x10, FPropertyParams 0x145e0f2c0 (named "Id" there). The usmap spells it "ID" (an FName ignores
  case), so the dump's rows carry "ID".
- ApplyEquipType: TArray (gen flags 22) at +0x170, FPropertyParams 0x145e0d760. Its inner property (0x145e0d840) is a
  byte enum of ESBEquipType, enumerators at 0x145e2cf70: 5 ESBEquipType_NanoSuit, 8 ESBEquipType_Hair1,
  10 ESBEquipType_Accessory1, 11 ESBEquipType_Accessory2. The dump lists the enumerator names ("ESBEquipType_NanoSuit");
  the tool also takes them after an "ESBEquipType::" prefix.
eve-extract names the fields from the usmap; the tool reads them by those names.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

TABLE = 'SB/Content/Local/Data/ItemTable'
OUT = Path.home() / '.config/sbo/online-items.txt'
ITEM = re.compile(r'[0-9A-Za-z_.-]{1,128}')  # sbo-api's ITEM (api/src/online.ts)
MAX_VALUE = 1_000_000_000  # sbo-api's MAX_VALUE (api/src/online.ts)
MAX_ID = 0xFFFFFFFF  # Id is a UInt32
MONEY = 'BetaCrystal'  # gold, ItemTable row 9001
# ESBEquipType enumerators (0x145e2cf70) to sbo-api's outfit slot words, in the server's order suit, hair, ear, face.
SLOTS = (('ESBEquipType_NanoSuit', 'suit'), ('ESBEquipType_Hair1', 'hair'), ('ESBEquipType_Accessory1', 'ear'),
         ('ESBEquipType_Accessory2', 'face'))
BASE = ('.utoc', '.ucas', '.pak', '.sig')


def fail(msg):
    sys.exit(f'online_items: {msg}')


def rows_of(path):
    try:
        exports = json.loads(Path(path).read_text(encoding='utf-8'))
        table = next(e for e in exports if e.get('Type') == 'DataTable')
        return table['Rows']
    except (OSError, ValueError, StopIteration, KeyError, TypeError) as e:
        fail(f'{path}: no DataTable rows ({e.__class__.__name__})')


def lines_of(rows):
    if MONEY not in rows:
        fail(f'the table has no {MONEY} row')
    out = []
    for name in sorted(rows):
        row = rows[name] if isinstance(rows[name], dict) else {}
        amount, item_id, equip = row.get('MaxAmount'), row.get('ID'), row.get('ApplyEquipType')
        if not ITEM.fullmatch(name):
            fail(f'row {name!r}: the name does not pass the server item check')
        if type(amount) is not int or not 1 <= amount <= MAX_VALUE:
            fail(f'row {name}: MaxAmount {amount!r} is not 1 to {MAX_VALUE}')
        if type(item_id) is not int or not 0 <= item_id <= MAX_ID:
            fail(f'row {name}: ID {item_id!r} is not 0 to {MAX_ID}')
        if type(equip) is not list:
            fail(f'row {name}: ApplyEquipType {equip!r} is not a list')
        types = {str(e).rsplit('::', 1)[-1] for e in equip}
        slots = ','.join(word for kind, word in SLOTS if kind in types)
        out.append(f'{name} {amount} {item_id} {slots}'.rstrip() if item_id else f'{name} {amount}')
    if not any(len(line.split()) == 4 for line in out):
        fail('no row is an outfit piece (ApplyEquipType suit, hair, ear or face)')
    return out


def dump(args):
    work = Path.home() / '.cache'
    work.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='sbo-online-items-', dir=work) as tmp:
        view = Path(tmp, 'paks')
        view.mkdir()
        paks = Path(args.paks)
        for f in sorted(paks.iterdir()):
            if f.is_file() and f.suffix in BASE:
                (view / f.name).symlink_to(f.resolve())
        cmd = [args.eve_extract, '--paks', str(view), '--usmap', args.usmap, '--oodle', args.oodle,
               '--out', str(Path(tmp, 'out')), 'json', TABLE]
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=900)
        if r.returncode != 0 or f'OK\t{TABLE}\t' not in r.stdout:
            fail(f'eve-extract exit {r.returncode}: {(r.stderr or r.stdout).strip()[-400:]}')
        return rows_of(Path(tmp, 'out/json/ItemTable.json'))


def write(out, lines, source):
    out = Path(out).expanduser()
    out.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    text = (f'# The items of the Online save: <SB ItemTable row name> <MaxAmount> [<Id> [<outfit slots>]].\n'
            f'# Written by tools/online_items.py from {source}. Game data: keep it off every repository.\n'
            + ''.join(line + '\n' for line in lines))
    part = out.with_name(out.name + '.part')
    fd = os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, 'w', encoding='ascii') as f:
        f.write(text)
    os.chmod(part, 0o600)  # an old .part keeps its mode through O_CREAT
    os.replace(part, out)


def main(argv):
    p = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    p.add_argument('--table', help='an eve-extract dump of ItemTable')
    p.add_argument('--eve-extract')
    p.add_argument('--paks')
    p.add_argument('--usmap')
    p.add_argument('--oodle')
    p.add_argument('--out', default=str(OUT))
    args = p.parse_args(argv)
    if args.table:
        rows, source = rows_of(args.table), 'an ItemTable dump'
    elif all((args.eve_extract, args.paks, args.usmap, args.oodle)):
        rows, source = dump(args), f'{TABLE} of the base containers'
    else:
        p.error('give --table, or --eve-extract, --paks, --usmap and --oodle')
    lines = lines_of(rows)
    write(args.out, lines, source)
    print(f'{len(lines)} items written to {Path(args.out).expanduser()}')


if __name__ == '__main__':
    main(sys.argv[1:])
