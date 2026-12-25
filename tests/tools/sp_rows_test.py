# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/sp/rows/layout.py and tools/sp/rows/gen.py on made-up data (the real inputs stay outside the repository):
layout.py reads a native bool's byte from its SetBitFunc (disp8 and disp32 forms, anything else refused), the
FEnumParams behind a UEnum function's LEA RDX and an FStructParams' properties from an image laid out like the exe's;
gen.py turns UAssetGUI values into patches (floats as float32, '+0' text, a None FName, an empty FString, enum names
with or without their prefix and UAssetGUI's raw byte form, byte lists, a vector as three floats), refuses an int past
2^24 and a field the struct has not, leaves DEAD's rows out and moves the four renumbered IDs, starts each table's first
row of a batch with no template and every other row from its closest earlier row, patches a shipped row whole, splits
the rows into batches of ROWS_PER_BATCH, counts the pool bytes as rows.h's patch() takes them, escapes C++ text and copies
Raven's rows for the bosses SBO adds, takes Providence's tribe override out and puts SBO's enemies into SP's waves.
layout.json is the real one: every table rows.h lists with its size.
Run: python3 tests/tools/sp_rows_test.py"""
import importlib.util
import json
import struct
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def module(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / f'tools/sp/rows/{name}.py')
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


layout, gen = module('layout'), module('gen')


class Fake(layout.Image):
    """An image of bytes put at addresses."""

    def __init__(self):
        self.reads, self.mem = [], {}

    def put(self, address, data):
        for k, b in enumerate(data): self.mem[address + k] = b

    def read(self, address, n):
        self.reads.append((address, n))
        return bytes(self.mem[address + k] for k in range(n))


def text(img, at, s):
    img.put(at, s.encode() + b'\0')


def test_layout_decoders():
    img = Fake()
    img.put(0x1000, bytes.fromhex('c6415801c3cccccc'))
    img.put(0x1010, bytes.fromhex('c681f000000001c3'))
    img.put(0x1020, bytes.fromhex('c6015801c3cccccc'))
    assert layout.set_bit_byte(img, 0x1000) == 0x58 and layout.set_bit_byte(img, 0x1010) == 0xf0
    try:
        layout.set_bit_byte(img, 0x1020)
        assert False, 'a store through RCX with no displacement is refused'
    except ValueError: pass
    # A UEnum function: LEA RDX,[RIP+x] at +4 names the FEnumParams at 0x3000.
    code = bytes.fromhex('4883ec28') + b'\x48\x8d\x15' + struct.pack('<i', 0x3000 - (0x2000 + 4 + 7))
    img.put(0x2000, code + b'\xcc' * 64)
    img.put(0x3010, struct.pack('<Q', 0x4000)), text(img, 0x4000, 'ESBTest')
    img.put(0x3020, struct.pack('<Q', 0x5000)), img.put(0x3028, struct.pack('<I', 2))
    img.put(0x5000, struct.pack('<Qq', 0x6000, 0) + struct.pack('<Qq', 0x6010, 7))
    text(img, 0x6000, 'ESBTest::None'), text(img, 0x6010, 'ESBTest::Seven')
    assert layout.enum_values(img, 0x2000) == ('ESBTest', {'None': 0, 'Seven': 7})
    # An FStructParams with two properties: an FName at +0x14 and a native bool whose setter stores at +0x58.
    img.put(0x7000 + 0x18, struct.pack('<QQQQI', 0x7100, 0x60, 8, 0x7200, 2))
    text(img, 0x7100, 'SBTestProperty')
    img.put(0x7200, struct.pack('<QQ', 0x7300, 0x7400))
    img.put(0x7300, struct.pack('<QQQIIIi', 0x7500, 0, 1, 0x14, 0, 1, 0x14))
    img.put(0x7400, struct.pack('<QQQIIIIQQ', 0x7510, 0, 1, 0x2c, 0, 1, 1, 0x60, 0x1000))
    text(img, 0x7500, 'Alias'), text(img, 0x7510, 'bOn')
    name, size, params = layout.struct_params(img, 0x7000)
    assert (name, size) == ('SBTestProperty', 0x60) and len(params) == 2
    assert layout.prop(img, params[0])[:2] == ('Alias', 'name') and layout.prop(img, params[0])[3] == 0x14
    assert layout.prop(img, params[1])[:2] == ('bOn', 'bool') and layout.prop(img, params[1])[3] == 0x58


def test_layout_json():
    data = json.loads(layout.LAYOUT.read_text())
    sizes = {'EffectTable': 0x588, 'EventActorEffectTable': 0x50, 'ItemTable': 0x1c0, 'BossChallengeTable': 0x100,
             'ConditionTable': 0x78, 'EventItemActionTable': 0x48, 'ConditionGroupTable': 0x50,
             'TurntableSoundTable': 0x80, 'EventSpawnTable': 0x290, 'ZoneEventTable': 0x70,
             'ZonePhaseEventTable': 0xd8, 'CharacterTable': 0x548}
    assert {t: v['size'] for t, v in data['tables'].items()} == sizes
    assert set(gen.ORDER) == set(sizes) and gen.ORDER[-1] == 'CharacterTable'
    for t, v in data['tables'].items():
        assert v['fields']['Id'] == {'at': 0x10, 'kind': 'u32'}
        assert all(f['at'] >= 0x10 for f in v['fields'].values())
    assert data['tables']['EffectTable']['transient'] == ['EndConditionArray']
    assert data['tables']['CharacterTable']['transient'] == ['AttackerEffectWhenDeadArray']
    assert data['tables']['TurntableSoundTable']['fields']['NotifyAchievement'] == {'at': 0x1c, 'kind': 'name'}
    assert data['structs']['Vector']['floats'] == [['X', 0], ['Y', 4], ['Z', 8]]


# A made-up layout: one table with every kind gen.py handles.
LAYOUT = {
    'tables': {'T': {'size': 0x80, 'transient': [], 'fields': {
        'Id': {'at': 0x10, 'kind': 'u32'}, 'F': {'at': 0x14, 'kind': 'float'}, 'I': {'at': 0x18, 'kind': 'int'},
        'B': {'at': 0x1c, 'kind': 'bool'}, 'E': {'at': 0x1d, 'kind': 'enum', 'enum': 'ESBE'},
        'N': {'at': 0x20, 'kind': 'name'}, 'S': {'at': 0x28, 'kind': 'str'},
        'L': {'at': 0x38, 'kind': 'array', 'of': {'kind': 'name'}},
        'K': {'at': 0x48, 'kind': 'array', 'of': {'kind': 'enum', 'enum': 'ESBE'}},
        'V': {'at': 0x58, 'kind': 'struct', 'struct': 'Vector'},
        'X': {'at': 0x68, 'kind': 'array', 'of': {'kind': 'struct', 'struct': 'Other'}}}}},
    'enums': {'ESBE': {'ESBE_None': 0, 'ESBE_Two': 2, 'ESBE_Big': 106}},
    'structs': {'Vector': {'size': 12, 'floats': [['X', 0], ['Y', 4], ['Z', 8]]}},
}


def prop(name, v):
    return {'Name': name, 'Value': v}


def row(ident, f=1.5, n='Alpha', lst=('A', 'B'), e='ESBE_Two', **extra):
    vals = {'ID': ident, 'F': f, 'I': 3, 'B': True, 'E': e, 'N': n, 'S': None,
            'L': [prop('0', x) for x in lst], 'K': [prop('0', 'ESBE::ESBE_Two'), prop('1', 'ESBE_None')],
            'V': [prop('V', {'X': 1.0, 'Y': '+0', 'Z': -2.5})], 'X': []}
    vals.update(extra)
    return {'Value': [prop(k, v) for k, v in vals.items()]}


def test_values():
    values, ident = gen.row_values(LAYOUT, 'T', row(7, f=0.1))
    assert ident == 7 and values['F'] == ('f32', struct.unpack('<f', struct.pack('<f', 0.1))[0])
    assert values['B'] == ('u8', 1) and values['E'] == ('u8', 2) and values['K'] == ('bytes', (2, 0))
    assert values['S'] == ('string', '') and values['L'] == ('names', ('A', 'B')) and values['X'] == ('names', ())
    assert values['V'] == ('vector', (1.0, 0.0, -2.5))
    assert gen.row_values(LAYOUT, 'T', row(7, n=None))[0]['N'] == ('name', 'None')
    assert gen.row_values(LAYOUT, 'T', row(7, e='UASSETAPI_INVALID_ENUM_IDX_106'))[0]['E'] == ('u8', 106)
    for bad in (row(7, e='UASSETAPI_INVALID_ENUM_IDX_5'), row(7, e='ESBE_Three'), row(7, I=1 << 24),
                row(7, Q=1), row(7, X=[prop('0', 'x')])):
        try:
            gen.row_values(LAYOUT, 'T', bad)
            assert False, bad
        except gen.Bad: pass
    patches = gen.patches_of(LAYOUT, 'T', values)
    assert [p[0] for p in patches] == sorted(p[0] for p in patches) and (0x5c, 'f32', 0.0, 'V') in patches
    # rows.h's pool: 8-aligned takes; an FString 2 bytes a character and its NUL; an FName 8 bytes; a byte 1 byte.
    assert gen.pool_bytes([(0, 'string', 'abc', ''), (0, 'bytes', (1, 2, 3), ''), (0, 'names', ('a',), '')]) == 24
    assert gen.pool_bytes([(0, 'strings', ('ab', ''), '')]) == 32 + 6
    assert gen.c_patch(0x20, 'string', '[{"A":1}]', 'S') == '{0x20, Kind::string, 0, "[{\\"A\\":1}]"}, // S'
    assert gen.c_patch(0x14, 'f32', 100000.0, 'F') == '{0x14, Kind::f32, 100000.0f, nullptr}, // F'
    assert gen.c_patch(0x48, 'bytes', (2, 0), 'K') == '{0x48, Kind::bytes, 0, "2|0"}, // K'


def test_build():
    rows = [('T', 'R1', 1, gen.row_values(LAYOUT, 'T', row(1))[0], False),
            ('T', 'R2', 2, gen.row_values(LAYOUT, 'T', row(2, n='Beta'))[0], False),
            ('T', 'R3', 3, gen.row_values(LAYOUT, 'T', row(3, lst=()))[0], False),
            ('T', 'S1', 9, gen.row_values(LAYOUT, 'T', row(9))[0], True)]
    saved = gen.ROWS_PER_BATCH
    try:
        gen.ROWS_PER_BATCH = 3
        batches = gen.build(LAYOUT, rows)
    finally:
        gen.ROWS_PER_BATCH = saved
    assert [b['word'] for b in batches] == ['sp1', 'sp2'] and len(batches[0]['rows']) == 3
    (_, _, d1, _, p1), (_, _, d2, _, p2), (_, _, d3, _, p3) = batches[0]['rows']
    assert d1 is None and len(p1) == 12  # Every field but the ID, the vector as three floats.
    assert d2 == 'R1' and [p[3] for p in p2] == ['N']
    assert d3 == 'R1' and [p[3] for p in p3] == ['L'] and p3[0][2] == ()
    (_, name, donor, ident, ps), = batches[1]['rows']
    assert name == donor == 'S1' and ident == 9 and len(ps) == 12  # A shipped row, whole.


def test_load():
    lay = {**LAYOUT, 'tables': {t: LAYOUT['tables']['T'] for t in gen.ORDER}}

    def write(raw, extra):
        for t in gen.ORDER:
            added = {name: row(k + 1) for k, name in enumerate(sorted(gen.DEAD.get(t, ())))}
            added.update(extra.get(t, {}))
            (raw / f'{t}.json').write_text(json.dumps({'added': added, 'changed': {}}))

    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp)
        write(raw, {'EventActorEffectTable': {'RL_AE_Recover': row(1058), 'RL_AE_RavenPhase2': row(1100)},
                    'EffectTable': {'Keep': row(500, n='RL_AE_Dmg20')}})
        try:
            gen.load(raw, lay)
            assert False, 'a kept row naming a dead one is refused'
        except gen.Bad as bad:
            assert 'RL_AE_Dmg20' in str(bad)
        write(raw, {'EventActorEffectTable': {'RL_AE_Recover': row(1058), 'RL_AE_RavenPhase2': row(1100)}})
        kept = gen.load(raw, lay)
        assert [(t, n, i) for t, n, i, _, _ in kept] == [('EventActorEffectTable', 'RL_AE_Recover', 1060),
                                                         ('EventActorEffectTable', 'RL_AE_RavenPhase2', 1100)]
        write(raw, {'EventActorEffectTable': {'RL_AE_Recover': row(1057)}})
        try:
            gen.load(raw, lay)
            assert False, 'a renumbered row with another ID than expected is refused'
        except gen.Bad: pass


def test_new_bosses():
    names = lambda *v: ('names', v)
    cached = {'ResourceCacheCharacterAliases': ('strings', ('RL_B_ExoSuit_001', 'DED_M_ClriketADash_01', 'N_TachyNPC'))}
    rows = [('BossChallengeTable', f'BC_RL_D{d}', d, cached, False) for d in (1, 2, 3, 5, 6)]
    ally = {'OverrideTribe': ('name', 'NPC'), 'ConditionList_OverrideTribe': names('Nest_10_Condition_031'), 'Z': ('i32', 7)}
    rows.append(('CharacterTable', 'RL_B_ExoSuit_001', 30, ally, False))
    for n, (p, s) in enumerate((('RL3', 1), ('RL5', 2), ('RL6', 2), ('RL', 2), ('RL2', 1))):
        spawn = f'{p}_B{s}_Raven_E_CharS_001'
        rows += [('EventSpawnTable', spawn, 10 + n, {'CharacterAlias': names('RL_B_Raven_001'), 'Z': ('i32', n)}, False),
                 ('ZonePhaseEventTable', f'{p}_PB{s}_Raven', 20 + n, {'ActiveEvent': names(spawn), 'Z': ('i32', n)}, False)]
    out = gen.new_bosses(rows)
    got = {(t, n): (i, v) for t, n, i, v, shipped in out if not shipped}
    assert len(out) == len(got) == len(rows) + 14
    assert [gen.ORDER.index(r[0]) for r in out] == sorted(gen.ORDER.index(r[0]) for r in out), 'tables out of order'
    assert got['EventSpawnTable', 'RL3_B1_Belial_E_CharS_001'] == (
        1291030129, {'CharacterAlias': names('RL_B_WeaponMaster_001'), 'Z': ('i32', 0)})
    assert got['ZonePhaseEventTable', 'RL6_PB2_Mann'] == (
        537, {'ActiveEvent': names('RL6_B2_Mann_E_CharS_001'), 'Z': ('i32', 2)})
    assert got['EventSpawnTable', 'RL_B2_CorrupterWL_E_CharS_001'] == (
        1692030129, {'CharacterAlias': names('WLA_M_GrubShooterEliteB_01'), 'Z': ('i32', 3)})
    # The stage preloads what its pool can draw, each character once. A name without a cache file ends SB's whole
    # preload: no RL_ name, and DEDA's row for DED_M_ClriketADash_01.
    SHARED = ('DEDA_M_ClriketADash_01', 'N_TachyNPC')
    stage = lambda d: got['BossChallengeTable', f'BC_RL_D{d}'][1]['ResourceCacheCharacterAliases'][1]
    assert stage(3) == SHARED and stage(5) == stage(6) == (*SHARED, 'CHAL_XION_M_Mann_01')
    assert stage(1) == stage(2) == (*SHARED, 'WLA_M_GrubShooterEliteB_01')
    # Providence never joins EVE's side: its row has no tribe override, here and in the generated header.
    assert got['CharacterTable', 'RL_B_ExoSuit_001'] == (
        30, {'OverrideTribe': ('name', 'None'), 'ConditionList_OverrideTribe': names(), 'Z': ('i32', 7)})
    written = gen.HEADER.read_text(encoding='utf-8')
    # A row with its template's list does not write it again.
    lists = [line.split('"')[1].split('|') for block in written.split('    // BC_RL_D')[1:]
             for line in block.split('\n    // ')[0].splitlines() if line.endswith('// ResourceCacheCharacterAliases')]
    assert lists
    for cached in lists:
        assert 'DEDA_M_ClriketADash_01' in cached and 'DED_M_ClriketADash_01' not in cached
        assert not [n for n in cached if n.startswith('RL_')]
    assert '// RL_B_ExoSuit_001 (CharacterTable, from RL_B_Raven_001)' in written
    assert '"NPC"}, // OverrideTribe' not in written and 'Nest_10_Condition_03' not in written
    for gone in ('RL5_B2_Raven_E_CharS_001', 'RL5_PB2_Raven', 'RL_B_ExoSuit_001'):
        try: gen.new_bosses([r for r in rows if r[1] != gone])
        except gen.Bad as bad: assert gone in str(bad)
        else: assert False, f'{gone} is missing and nothing stops'


def test_new_mobs():
    names = lambda *v: ('names', v)
    assert sum(len(s.split()) for s in gen.SWAPS.values()) == 74 and set(gen.SWAPS) == set(gen.MOBS) and len(gen.MOBS) == 15
    waves = {}
    for mob, short in gen.SWAPS.items():
        for s in short.split(): waves[s[:-4] + '_E_CharS' + s[-4:]] = mob
    assert len(waves) == 74, 'a wave row twice'
    assert not set(waves) & gen.DEAD['EventSpawnTable']
    rows = [('BossChallengeTable', f'BC_RL_D{d}', d, {'ResourceCacheCharacterAliases': ('strings', ('Old',))}, False)
            for d in range(1, 7)]
    rows += [('EventSpawnTable', w, 100 + n, {'CharacterAlias': names('SP_Mob_Old'), 'Z': ('i32', n)}, False)
             for n, w in enumerate((*waves, 'RL_W01_E_CharS_001'))]
    out = gen.new_mobs(rows)
    assert len(out) == len(rows) + 15 and [r[:3] for r in out[:len(rows)]] == [r[:3] for r in rows]
    got = {(t, n): v for t, n, _, v, _ in out}
    # A swap changes the enemy alone. A wave never names SB's own row: SP would not count its death.
    for n, (w, mob) in enumerate(waves.items()):
        assert got['EventSpawnTable', w] == {'CharacterAlias': names(f'SP_Mob_{mob}'), 'Z': ('i32', n)}, w
        arena = got['BossChallengeTable', f"BC_RL_D{w.split('_')[0][2:] or 1}"]['ResourceCacheCharacterAliases'][1]
        assert arena[0] == 'Old' and arena.count(mob) == 1, w
    assert got['EventSpawnTable', 'RL_W01_E_CharS_001']['CharacterAlias'] == names('SP_Mob_Old')
    assert got['BossChallengeTable', 'BC_RL_D1']['ResourceCacheCharacterAliases'][1] == (
        'Old', 'DED_M_StatueC_01', 'DED_M_AntlionC_01')
    # Each enemy copies SB's row and writes its two effect lists. None is a template of a later row.
    layout_json = json.loads(layout.LAYOUT.read_text())
    mobs = [r for r in out if r[0] == 'CharacterTable']
    later = ('CharacterTable', 'Later', 5, mobs[0][3], False)
    made = {n: (d, ps) for _, n, d, _, ps in gen.build(layout_json, [*mobs, later])[0]['rows']}
    assert made.pop('Later')[0] is None
    for name, (donor, ps) in made.items():
        assert name == f'SP_Mob_{donor}' and donor in gen.MOBS and len(ps) == 2, name
        lists = {p[3]: p[2] for p in ps}
        assert lists['EffectAliasWhenZeroHPArray'] == ('SP_MobDead',) and lists['DefaultEffectArray'][-1] == 'SP_MobAlive'
        assert 'DisableMonsterWarp' not in lists['DefaultEffectArray'], 'SB would not rescue it when it is stuck'
    # A row SP has not, a dead one or an arena without its stage row stops the generator.
    for gone in ('RL5_W08_E_CharS_003', 'BC_RL_D4'):
        try: gen.new_mobs([r for r in rows if r[1] != gone])
        except gen.Bad as bad: assert gone in str(bad)
        else: assert False, f'{gone} is missing and nothing stops'
    saved = gen.SWAPS
    try:
        gen.SWAPS = {'NST_M_VipGuard_01': 'RL_W09_001'}
        gen.new_mobs(rows)
        assert False, 'a dead wave row is taken'
    except gen.Bad as bad: assert 'RL_W09_E_CharS_001' in str(bad)
    finally: gen.SWAPS = saved


if __name__ == '__main__':
    for test in (test_layout_decoders, test_layout_json, test_values, test_build, test_load, test_new_bosses, test_new_mobs):
        test()
    print('sp_rows_test: ok')
    sys.exit(0)
