# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The weather regions in native/src/game/worldclock.h (kRegionTable) and
mod/StellarBladeOnline/Scripts/core/regions.lua (NAMES, the dry rows) name the same regions in the same order; dry is
set exactly where a storm brings no rain (the rain weight 0, the storm weight not). The regions by place (kPlaces and
Regions.PLACES) hold the same maps under the same numbers, each with its own region and the same rows in the same
order."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def native(text):
    table = text[text.index('kRegionTable[kRegions] = {'):]
    table = table[:table.index('};')]
    rows = re.findall(r'\{"(\w+)", \{([\d, ]+)\}, (true|false), (true|false)\}', table)
    return [(name, [int(w) for w in weights.split(',')]) for name, weights, _, _ in rows]


def lua(text):
    names = re.search(r'Regions\.NAMES=\{\[0\]=([^}]*)\}', text).group(1)
    names = re.findall(r"'(\w+)'", names)
    dry = set(re.findall(r"region\('(\w+)',\{[^}]*\},\{[^}]*dry=true", text))
    return names, dry


ROW = r'\{(\d+), (-?\d+), (-?\d+), (-?\d+), (-?\d+)\}'


def native_places(text):
    table = text[text.index('kPlaces[kPlaceMaps] = {'):]
    table = re.sub(r'//[^\n]*', '', table[:table.index('};')])
    maps = re.findall(r'\{(\d+), (\d+), \{((?:' + ROW + r'(?:, )?)*)\}\}', table)
    out = []
    for own, n, rows, *_ in maps:
        rows = [tuple(int(v) for v in r) for r in re.findall(ROW, rows)]
        assert len(rows) == int(n), (n, rows)
        out.append((int(own), rows))
    return out


def lua_places(text, names):
    table = text[text.index('Regions.PLACES={'):]
    table = re.sub(r'--[^\n]*', '', table[:table.index('\n}')])
    out = {}
    for path, place, rows in re.findall(r"\['([^']+)'\]=\{place=(\d+),rows=\{(.*?\})\}\}", table, re.S):
        own = re.search(r"region\('(\w+)',\{[^}]*'" + re.escape(path) + "'", text).group(1)
        rows = [(names.index(r[0]), *(int(v) for v in r[1:])) for r in
                re.findall(r"\{name='(\w+)',x0=(-?\d+),x1=(-?\d+),y0=(-?\d+),y1=(-?\d+)(?:,\s*band=\d+)?\}", rows)]
        out[int(place)] = (names.index(own), rows)
    return out


def check(native_text, lua_text):
    rows = native(native_text)
    names, dry = lua(lua_text)
    assert [n for n, _ in rows] == names, ([n for n, _ in rows], names)
    want = {n for n, w in rows if w[1] == 0 and w[2] != 0}
    assert dry == want, (dry, want)
    places, by_place = native_places(native_text), lua_places(lua_text, names)
    assert sorted(by_place) == list(range(1, len(places) + 1)), (sorted(by_place), len(places))
    for n, (own, rows) in enumerate(places, 1):
        assert by_place[n] == (own, rows), (n, by_place[n], (own, rows))


def main():
    native_text = (ROOT / 'native/src/game/worldclock.h').read_text()
    lua_text = (ROOT / 'mod/StellarBladeOnline/Scripts/core/regions.lua').read_text()
    check(native_text, lua_text)
    # The check fails on a reorder and on a dry row moved.
    for bad in (lua_text.replace("'desert','eidos7'", "'eidos7','desert'"),
                lua_text.replace('dry=true', 'dry=false'),
                lua_text.replace("{name='desert',x0=290000", "{name='desert',x0=290001"),
                lua_text.replace("{name='desert',x0=290000", "{name='eidos7',x0=290000"),
                lua_text.replace("['/game/sbo_world/outlands_p']={place=1", "['/game/sbo_world/outlands_p']={place=2")):
        try:
            check(native_text, bad)
        except AssertionError:
            continue
        sys.exit('regions_test: a planted fault passed')
    print('regions_test ok')


if __name__ == '__main__':
    main()
