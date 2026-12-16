#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/sp/items.py - writes the SP items file of the SBO server (SBO_SP_ITEMS of sbo-api) from Survival Protocol's
sbo-catalogue.txt: one line '<id> <kind> <tier> <needs or ->' per reward on sale, after '#' comment lines.

  python3 -I tools/sp/items.py <SP folder>/sbo-catalogue.txt [--out <file>]

--out defaults to ~/.config/sbo/sp-items.txt. The file is written with mode 600 and replaced in one step; its folder is
made with mode 700 when it is missing. Point SBO_SP_ITEMS at it and restart sbo-api.

The item lines are read as online/modes/sp/economy/contract.lua reads them: item=<id>|<tier 1-6>|<kind>|<owned 0/1>|
<needs: ids comma-separated, or ->|<name>, after a first line version=1. A line that does not parse is skipped, as the
mod skips it. Kept: the kinds rules.lua prices (colour, accessory, track, prime). sbo-api stops at start on a kind not
for sale, on an id named twice and on a need the file does not list. So an item of another kind, a second line of an
id and an item that needs a dropped one are left out, each named on stderr. The ids are the ones the mod's buy sends.
"""
import argparse
import os
import re
import sys
import tempfile
from pathlib import Path

OUT = Path.home() / '.config/sbo/sp-items.txt'
WORD = re.compile(r'[0-9A-Za-z_-]{1,40}')  # contract.lua's word(), sbo-api's ID (api/src/sp_rules.ts)
ITEM = re.compile(r'item=([^|]*)\|([^|]*)\|([^|]*)\|([^|]*)\|([^|]*)\|(.*)')
SALE = ('colour', 'accessory', 'track', 'prime')  # rules.lua's Rules.price


def fail(msg):
    sys.exit(f'sp items: {msg}')


def parse(text):
    """The catalogue's items in file order: [(id, tier, kind, needs)], or exit 1 without version=1."""
    lines = [ln for ln in text.splitlines() if re.match(r'[A-Za-z0-9_]+=', ln)]
    if not lines or lines[0] != 'version=1':
        fail('the catalogue does not start with version=1')
    items = []
    for ln in lines:
        m = ITEM.fullmatch(ln)
        if not m:
            continue
        iid, tier, kind, owned, needs, name = m.groups()
        need = [] if needs == '-' else [n for n in needs.split(',') if n]
        if not (WORD.fullmatch(iid) and re.fullmatch(r'\d+', tier) and 1 <= int(tier) <= 6 and WORD.fullmatch(kind)
                and owned in ('0', '1') and name and (needs == '-' or need) and all(WORD.fullmatch(n) for n in need)):
            continue
        items.append((iid, int(tier), kind, need))
    return items


def lines_of(items, warn):
    """The kept items as the server's lines, in catalogue order. warn(id, why) for each one left out."""
    kept, seen = {}, set()
    for iid, tier, kind, need in items:
        if iid in seen:
            warn(iid, 'named twice in the catalogue: the first line is kept')
            continue
        seen.add(iid)
        if kind not in SALE:
            warn(iid, f'kind {kind} is not for sale')
            continue
        kept[iid] = (tier, kind, need)
    dropped = True
    while dropped:  # A need that was left out leaves its item out too, down the chain.
        dropped = False
        for iid, (tier, kind, need) in list(kept.items()):
            gone = [n for n in need if n not in kept]
            if gone:
                warn(iid, f'needs {gone[0]}, which is not on sale')
                del kept[iid]
                dropped = True
    return [f'{iid} {kind} {tier} {",".join(need) or "-"}' for iid, (tier, kind, need) in kept.items()]


def write(path, text):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix='.sp-items-')
    try:
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            f.write(text)
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise


def main(argv=None):
    ap = argparse.ArgumentParser(description='SBO_SP_ITEMS from SP\'s sbo-catalogue.txt')
    ap.add_argument('catalogue', type=Path)
    ap.add_argument('--out', type=Path, default=OUT)
    a = ap.parse_args(argv)
    try:
        text = a.catalogue.read_text(encoding='utf-8')
    except (OSError, UnicodeDecodeError) as e:
        fail(f'{a.catalogue}: not read ({e.__class__.__name__})')
    out = lines_of(parse(text), lambda iid, why: print(f'sp items: {iid} left out: {why}', file=sys.stderr))
    head = ['# SBO_SP_ITEMS: Survival Protocol rewards on sale in Online, made by tools/sp/items.py from',
            f'# {a.catalogue.name}. <id> <kind> <tier> <needs or ->']
    write(a.out, '\n'.join(head + out) + '\n')
    print(f'sp items: {len(out)} rewards written to {a.out}')


if __name__ == '__main__':
    main()
