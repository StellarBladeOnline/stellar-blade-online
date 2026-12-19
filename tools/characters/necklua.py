#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# necklua.py - checks the mod's band per suit against a neckband.py --turn manifest before a pak is built.
#
#   python3 -I tools/characters/necklua.py --skins <mod Scripts>/characters/skins.lua --necks <work>/necks/manifest.json
#
# characters/skins.lua's Skins.necks gives each suit mesh whose neck ring is its own the suffix of its band. The stage
# of characters/stage.lua then wears the row's band SBO_Lily_<outfit>_Neck_<suffix> under that suit (characters/
# roster.lua), the row's own band under any other suit. neckband.py --turn writes the same map as suit_bands, a part
# '<row>' per row and a part '<row>|<suffix>' per row and suffix. The pak and the Lua install together: the pak of one
# with the Lua of the other puts a band on a suit it was not turned for. Exit 1 when the two maps differ, a row of
# Skins.rows has no part, a row lacks the part of a suffix the Lua names, such a part's asset is not its row's band
# name with the suffix or a suffix part has no suit in the Lua. Exit 2 when skins.lua or the manifest cannot be read.
import argparse, json, re, sys

ROW = re.compile(r"(\w+)='(\w+)',")
NECK = re.compile(r"\['(/Game/[^']+)'\]='(\w+)',")

def table(text, name, line):
    """The entries of skins.lua's table name as {key: value}. Raises ValueError when it or one of its lines is unread."""
    m = re.search(r'^Skins\.%s=\{\n(.*?)^\}$' % name, text, re.S | re.M)
    if not m: raise ValueError('no Skins.%s table' % name)
    out = {}
    for x in m.group(1).splitlines():
        e = line.fullmatch(x.strip())
        if not e or e.group(1) in out: raise ValueError('Skins.%s: not one entry: %r' % (name, x))
        out[e.group(1)] = e.group(2)
    return out

def problems(rows, necks, man):
    """Each way the Lua's rows and necks and the manifest disagree, one line each."""
    bands, parts = man.get('suit_bands', {}), man.get('parts', {})
    out = ['%s: band %s in the Lua, %s in the manifest' % (k, necks.get(k), bands.get(k))
           for k in sorted(set(necks) | set(bands)) if necks.get(k) != bands.get(k)]
    out += ['%s: no band in the manifest' % r for r in sorted(rows) if r not in parts]
    suffixes = set(necks.values())
    for r in sorted(k for k in parts if '|' not in k):
        for x in sorted(suffixes):
            p, want = parts.get(r + '|' + x), parts[r]['asset'] + '_' + x
            if not p: out.append('%s: no band %s in the manifest' % (r, x))
            elif p['asset'] != want: out.append('%s|%s: asset %s, the Lua loads %s' % (r, x, p['asset'], want))
    out += ['%s: no suit wears it in the Lua' % k for k in sorted(parts) if '|' in k and k.split('|', 1)[1] not in suffixes]
    return out

def main():
    ap = argparse.ArgumentParser(description="Check the mod's band per suit against a neckband.py manifest.")
    ap.add_argument('--skins', required=True, help='mod/StellarBladeOnline/Scripts/characters/skins.lua')
    ap.add_argument('--necks', required=True, help="neckband.py's manifest.json")
    a = ap.parse_args()
    try:
        text = open(a.skins, encoding='utf-8').read()
        rows, necks = table(text, 'rows', ROW), table(text, 'necks', NECK)
        man = json.load(open(a.necks, encoding='utf-8'))
        if not isinstance(man, dict): raise ValueError('the manifest is no JSON object')
    except (OSError, ValueError) as e:
        print('input error: %s' % e, file=sys.stderr); sys.exit(2)
    bad = problems(rows, necks, man)
    for x in bad: print(x)
    print('NECKLUA %s: %d suit meshes, %d rows, %d suffixes' % ('FAIL' if bad else 'OK', len(necks), len(rows),
                                                                 len(set(necks.values()))))
    sys.exit(1 if bad else 0)

if __name__ == '__main__':
    main()
