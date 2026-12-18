#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# evenormals.py - points the skin MICs of a skinbake.py manifest at EVE's own normal maps.
#
#   python3 -I tools/characters/evenormals.py --manifest <bake>/manifest.json --out <new manifest> [--keep <map path>]...
#
# Each MIC parameter BaseNormal or BakedNormal that names a baked normal map (kind N) gets the map's `source`: the EVE
# texture the bake started from, a game path the cooked MIC imports and the game resolves from its own containers. A
# map given to --keep stays in its MICs. The normal maps no MIC names any more leave the manifest, so import_cook.py
# neither imports nor cooks them. MIC paths, the Lua map, the units and every other map stay as they are.
# Exit 2 when a --keep path is not a baked normal map or a moved map's source lies under SBO's folder.
import argparse, json, sys

SBO = '/Game/Art/Character/SBO/'
PARAMS = ('BaseNormal', 'BakedNormal')

def eve_normals(man, keep=()):
    """Moves the MICs' baked normal maps to their EVE sources in man, drops the normal maps left unnamed.
    Returns ({parameter: count moved}, [dropped map paths]). Raises ValueError on a bad --keep or source."""
    tex = man['textures']
    bad = sorted(p for p in keep if tex.get(p, {}).get('kind') != 'N')
    if bad: raise ValueError('not a baked normal map: %s' % bad)
    moved = {}
    for groups in man['mics'].values():
        for e in groups.values():
            for n in PARAMS:
                t = e['textures'].get(n)
                if t not in tex or tex[t]['kind'] != 'N' or t in keep: continue
                src = tex[t]['source']
                if src.startswith(SBO): raise ValueError('%s: source under %s: %s' % (t, SBO, src))
                e['textures'][n] = src; moved[n] = moved.get(n, 0) + 1
    used = {t for groups in man['mics'].values() for e in groups.values() for t in e['textures'].values()}
    dropped = sorted(p for p, t in tex.items() if t['kind'] == 'N' and p not in used)
    man['textures'] = {p: t for p, t in tex.items() if p not in dropped}
    return moved, dropped

def main():
    ap = argparse.ArgumentParser(description='Point the skin MICs of a skinbake.py manifest at EVE\'s own normal maps.')
    ap.add_argument('--manifest', required=True); ap.add_argument('--out', required=True)
    ap.add_argument('--keep', action='append', default=[], help='a baked normal map that stays (repeat)')
    a = ap.parse_args()
    man = json.load(open(a.manifest))
    try: moved, dropped = eve_normals(man, set(a.keep))
    except ValueError as e: print('evenormals:', e, file=sys.stderr); sys.exit(2)
    json.dump(man, open(a.out, 'w'), indent=1)
    print('moved %s | normal maps dropped %d, kept %d | maps left %d' % (moved, len(dropped), len(a.keep), len(man['textures'])))

if __name__ == '__main__':
    main()
