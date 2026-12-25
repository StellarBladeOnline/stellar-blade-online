#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Writes Survival Protocol's rows batches from the diff of SP v0.1.8's RoguelikeMode_P against build 26123051
(rows_raw/<Table>.json: UAssetGUI JSON of each table's added and changed rows): native/src/online/modes/sp/sp_rows.h,
the batches the row engine (native/src/rows/rows.h) adds at the title, and mod/StellarBladeOnline/Scripts/online/modes/
sp/rows/list.lua, the same rows for core/enemy.lua's read-back.

  python3 -I tools/sp/rows/gen.py ROWS_RAW            write both files
  python3 -I tools/sp/rows/gen.py ROWS_RAW --check    exit 1 when either file differs from what ROWS_RAW gives

ROWS_RAW is read as data only. The struct offsets, kinds and enum values come from tools/sp/rows/layout.json.
Every added row goes in but DEAD's, then the rows of NEW_BOSSES and MOBS; the changed rows are patched in place whole; the ItemStringTable and
StringTable_UI rows are not rows of a DataTable and stay out (UStringTable keys, added another way).
"""
import argparse
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
LAYOUT = Path(__file__).resolve().parent / 'layout.json'
HEADER = ROOT / 'native/src/online/modes/sp/sp_rows.h'
LUA = ROOT / 'mod/StellarBladeOnline/Scripts/online/modes/sp/rows/list.lua'
LICENSE = ('Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
           'SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
           'SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); '
           'NOTICE adds a permission.')
# The order the tables go in: SP's report's add order (each table after the ones its rows name), the three that name
# each other (EventSpawnTable, ZoneEventTable, ZonePhaseEventTable) together, CharacterTable last as rows/rows.h asks
# (SB finds a character's ID only once every other row of its batch is in). SB resolves these names when it uses a row,
# not when the row goes in, so the order is only rows.h's rule and the report's.
ORDER = ['EffectTable', 'EventActorEffectTable', 'ItemTable', 'BossChallengeTable', 'ConditionTable',
         'EventItemActionTable', 'ConditionGroupTable', 'TurntableSoundTable', 'EventSpawnTable', 'ZoneEventTable',
         'ZonePhaseEventTable', 'CharacterTable']
TABLE = {'EffectTable': 'effect', 'EventActorEffectTable': 'aeffect', 'ItemTable': 'item', 'BossChallengeTable': 'boss',
         'ConditionTable': 'condition', 'EventItemActionTable': 'iaction', 'ConditionGroupTable': 'cgroup',
         'TurntableSoundTable': 'turntable', 'EventSpawnTable': 'spawn', 'ZoneEventTable': 'zevent',
         'ZonePhaseEventTable': 'phase', 'CharacterTable': 'character'}
# The added rows nothing reaches (SP's report, section 5): test, fallback and leftover rows. RL_AE_RavenPhase2,
# RL_AE_ScarletPhase2 and the effect behind the second, RL_E_ScarletPhase2, stay: SP fires them to free a boss stuck at
# its phase change.
DEAD = {
    'CharacterTable': {'SP_Mob_RL_M_Behemoth_001', 'SP_Mob_RL_M_GorillaB_001'},
    'EffectTable': {'RL_E_MaxHPDmg20'},
    'EventActorEffectTable': {'RL_AE_Dmg20', 'RL_AE_ElderPhase2', 'RL_AE_ScarletImmDispel', 'RL_AE_ScarletPhase2Stance',
                              'RL_HZ_M_Hurt10', 'RL_HZ_M_Slow', 'RL_MX_M_068', 'RL_MX_M_070', 'RL_MX_M_083',
                              'RL_MX_P_001', 'RL_MX_P_035', 'RL_MX_P_050', 'RL_MX_P_058'},
    'EventSpawnTable': {f'{p}_W{w}_E_CharS_001' for p in ('RL', 'RL2', 'RL3', 'RL4', 'RL5', 'RL6') for w in ('09', '19')}
    | {'RL2_W01_E_CharS_004', 'RL2_W02_E_CharS_004', 'RL2_W04_E_CharS_004', 'RL2_W06_E_CharS_004',
       'RL2_W10_E_CharS_004', 'RL2_W11_E_CharS_004', 'RL2_W15_E_CharS_004', 'RL2_W18_E_CharS_005',
       'RL_W01_E_CharS_004', 'RL_W02_E_CharS_004', 'RL_W04_E_CharS_004', 'RL_W06_E_CharS_004', 'RL_W11_E_CharS_004',
       'RL_W13_E_CharS_004', 'RL_W18_E_CharS_004', 'RL_W18_E_CharS_005'},
    'ZoneEventTable': {'RL_AE_Dmg20', 'RL_HZ_M_Hurt10', 'RL_HZ_M_Slow', 'RL_MX_M_068', 'RL_MX_M_070', 'RL_MX_M_083',
                       'RL_MX_P_001', 'RL_MX_P_035', 'RL_MX_P_050', 'RL_MX_P_058'},
}
# SP numbered these after the older build's last ID; build 26123051 gave 1058, 1059 and 8480, 8481 to
# Nest_10_E_ActorEff_025 and _026. SB fills each table's ID maps at load (0x14417f1b0) and rows.h refuses a taken ID,
# so they take the next free ones (the base tables end at 1059 and 8481; SP's other rows start at 1068 and 8482).
RENUMBER = {('EventActorEffectTable', 'RL_AE_Recover'): (1058, 1060),
            ('EventActorEffectTable', 'RL_AE_KillMobs'): (1059, 1061),
            ('ZoneEventTable', 'RL_ZE_StartWaves'): (8480, 8594),
            ('ZoneEventTable', 'RL_ZE_Refill_001'): (8481, 8595)}
# The bosses SBO adds to SP's pools: (prefix, slot, key, character, EventSpawnTable ID, ZonePhaseEventTable ID), only the
# arenas and slots whose pool draws them (RL_BOSS_POOLS in online/modes/sp/legacy/main.lua). Each copies the rows of
# the same prefix's and slot's Raven. Neither SB's tables nor SP's rows use the IDs: SB has no EventSpawnTable ID from 1
# to 199 past an arena's first (1692030000, 1593030000, 1291030000, 1892030000, 3191030000), SP's end at 128 there and at 533 in
# ZonePhaseEventTable.
NEW_BOSSES = [('RL3', 1, 'Belial', 'RL_B_WeaponMaster_001', 1291030129, 534),
              ('RL5', 2, 'Mann', 'CHAL_XION_M_Mann_01', 1892030134, 535),
              ('RL5', 2, 'Providence', 'RL_B_ExoSuit_001', 1892030135, 536),
              ('RL6', 2, 'Mann', 'CHAL_XION_M_Mann_01', 3191030134, 537),
              ('RL6', 2, 'Providence', 'RL_B_ExoSuit_001', 3191030135, 538),
              ('RL', 2, 'CorrupterWL', 'WLA_M_GrubShooterEliteB_01', 1692030129, 539),
              ('RL2', 1, 'CorrupterWL', 'WLA_M_GrubShooterEliteB_01', 1593030129, 540)]
# SP's Providence row has the override of SB's own: it is an NPC, so EVE's ally, while Zone_Nest_10's Nest_10_EnvS_029 is
# Off (Nest_10_Condition_031) in the world Nest (Nest_10_Condition_033). Difficulty 5's arena is in Nest and that env
# starts at Off, so it could never be fought there. SB skips an override of None (0x141a57fd0, 0x141a80790).
HOSTILE = 'RL_B_ExoSuit_001'
# The enemies SBO adds to SP's waves: SB's character -> (CharacterTable ID, its DefaultEffectArray). The row is
# SP_Mob_<character>: a copy of SB's own, made in the game, plus the two effects SP's own SP_Mob_ rows have. SP counts an
# enemy by them, so a wave never names SB's row itself. SP's IDs end at 1779000033 and SB has none there. The lists are
# SB's (EffectAliasWhenZeroHPArray is empty in all of them). NST_M_VipGuard_01's third, DisableMonsterWarp, stays out:
# it turns SB's own rescue of a stuck enemy off.
MOBS = {'DED_M_StatueC_01': (1779000034, ()),
        'DED_M_AntlionC_01': (1779000035, ()),
        'WLA_M_MiteD_01': (1779000036, ('M_Check_WLMonster',)),
        'WLB_M_StatueD_01': (1779000037, ()),
        'WLA_M_HedgeBoarA_01': (1779000038, ('M_Check_WLMonster',)),
        'WLA_M_LumpB_01': (1779000039, ('M_Check_WLMonster',)),
        'WLA_M_DroidOld_01': (1779000040, ('M_Check_WLMonster',)),
        'UME_M_MiteA_01': (1779000041, ('Rank_Animal',)),
        'UME_M_MiteB_01': (1779000042, ('Rank_Animal',)),
        'SE_M_AntlionWhite_01': (1779000043, ('Rank_Animal',)),
        'SE_M_LumpWhite_01': (1779000044, ()),
        'DEDA_M_StatueC_01': (1779000045, ()),
        'DEDN_M_AntlionC_01': (1779000046, ()),
        'NST_M_VipGuard_01': (1779000047, ('Check_VipGuard', 'Check_TagWeakPointX')),
        'WLA_M_GrubDashB_01': (1779000048, ('M_Check_WLMonster',))}
# The wave rows that change to an enemy of MOBS, RL_W02_003 for RL_W02_E_CharS_003. Nothing else of the row changes.
SWAPS = {
    'DED_M_StatueC_01': 'RL_W02_003 RL_W07_002 RL_W15_003 RL_W18_003',
    'DED_M_AntlionC_01': 'RL_W05_001 RL_W10_002 RL_W13_002 RL_W16_002',
    'WLA_M_MiteD_01': 'RL2_W01_003 RL2_W12_002 RL2_W13_003',
    'WLB_M_StatueD_01': 'RL2_W04_003 RL2_W13_002 RL2_W17_005',
    'WLA_M_HedgeBoarA_01': 'RL2_W06_002 RL2_W08_002 RL2_W14_003',
    'WLA_M_LumpB_01': 'RL2_W07_004 RL2_W16_003 RL2_W18_002',
    'WLA_M_DroidOld_01': 'RL2_W11_002 RL2_W15_002 RL4_W05_002 RL4_W07_001 RL4_W11_002 RL4_W13_003',
    'UME_M_MiteA_01': 'RL3_W01_003 RL3_W02_004 RL3_W13_005 RL3_W16_005',
    'UME_M_MiteB_01': 'RL3_W04_004 RL3_W05_004 RL3_W06_004',
    'SE_M_AntlionWhite_01':
        'RL4_W01_002 RL4_W03_003 RL4_W07_005 RL4_W08_004 RL4_W10_004 RL4_W10_005 RL4_W13_004 '
        'RL4_W16_004 RL4_W16_005',
    'SE_M_LumpWhite_01': 'RL4_W14_001 RL4_W17_005 RL6_W11_006 RL6_W14_002 RL6_W17_001',
    'DEDA_M_StatueC_01': 'RL5_W03_004 RL5_W07_005 RL5_W13_006 RL5_W15_006 RL6_W03_004 RL6_W13_004 RL6_W13_007',
    'DEDN_M_AntlionC_01': 'RL5_W06_004 RL5_W11_005 RL5_W16_005',
    'NST_M_VipGuard_01':
        'RL5_W08_003 RL5_W08_004 RL5_W12_005 RL5_W14_003 RL5_W14_005 RL5_W17_005 RL5_W18_005 '
        'RL6_W08_004 RL6_W08_005 RL6_W12_006 RL6_W14_005 RL6_W17_007',
    'WLA_M_GrubDashB_01': 'RL6_W02_006 RL6_W06_006 RL6_W10_007 RL6_W14_006 RL6_W18_006',
}
ROWS_PER_BATCH = 240  # rows.h counts a batch's rows in a byte.
MAX_PATCHES = 0xffff  # A row's first patch is a uint16.
POOL = 0x1000  # rows.h's kPoolBytes: a row's strings and lists.
NAME_MAX = 127  # rows.h's FName text buffer.


class Bad(Exception):
    """Data the batch cannot carry."""


def number(v):
    """A float of UAssetGUI's JSON ('+0' and '-0' are text there)."""
    return float(v) if isinstance(v, str) else float(v)


def f32(v):
    """v as the float32 SB holds."""
    return struct.unpack('<f', struct.pack('<f', number(v)))[0]


RAW = 'UASSETAPI_INVALID_ENUM_IDX_'  # UAssetGUI's text for a byte enum value it holds as a number only.


def enum_value(layout, enum, text):
    values = layout['enums'][enum]
    key = text.split('::')[-1] if text else 'None'
    if key.startswith(RAW) and key[len(RAW):].isdigit() and int(key[len(RAW):]) in values.values():
        return int(key[len(RAW):])  # ItemTable's ScanDisplayType 106: ESBScanDisplayType_ItemValuables.
    if key not in values: raise Bad(f'{enum} has no {text}')
    v = values[key]
    if not 0 <= v <= 255: raise Bad(f'{enum}.{key} = {v} is no byte')
    return v


def items(prop):
    return [p['Value'] for p in prop['Value']]


def value(layout, field, prop):
    """One property's value as patches see it: (kind, value). Kinds: f32, i32, u8, name, string, names, strings, bytes
    and vector (a tuple of three floats)."""
    kind = field['kind']
    v = prop.get('Value')
    if kind == 'float': return 'f32', f32(v)
    if kind in ('int', 'u32'):
        if not isinstance(v, int) or not -(1 << 24) < v < (1 << 24): raise Bad(f'{prop["Name"]} = {v}')
        return 'i32', v
    if kind == 'bool': return 'u8', int(bool(v))
    if kind == 'u8': return 'u8', int(v)
    if kind == 'enum': return 'u8', enum_value(layout, field['enum'], v)
    if kind == 'name': return 'name', v if v else 'None'
    if kind == 'str': return 'string', v or ''
    if kind == 'struct':
        names = [n for n, _ in layout['structs'][field['struct']]['floats']]
        inner = v[0]['Value'] if v else {}
        return 'vector', tuple(f32(inner.get(n, 0)) for n in names)
    if kind == 'array':
        of, vals = field['of'], items(prop)
        if of['kind'] == 'name': return 'names', tuple(x if x else 'None' for x in vals)
        if of['kind'] == 'str': return 'strings', tuple(x or '' for x in vals)
        if of['kind'] == 'enum': return 'bytes', tuple(enum_value(layout, of['enum'], x) for x in vals)
        if of['kind'] in ('bool', 'u8'): return 'bytes', tuple(int(x) for x in vals)
        if vals: raise Bad(f'{prop["Name"]}: a list of {of["kind"]} with items')
        return 'names', ()
    raise Bad(f'{prop["Name"]}: kind {kind}')


def row_values(layout, table, row):
    """{field: (kind, value)} of a UAssetGUI row, and its ID. Every non-Transient field of the struct, no other."""
    fields = layout['tables'][table]['fields']
    by_lower = {name.lower(): name for name in fields}
    out, ident = {}, None
    for prop in row['Value']:
        name = by_lower.get(prop['Name'].lower())
        if name is None: raise Bad(f'{table} has no field {prop["Name"]}')
        if name == 'Id':
            ident = prop['Value']
            continue
        out[name] = value(layout, fields[name], prop)
    if missing := sorted(set(fields) - set(out) - {'Id'}): raise Bad(f'{table}: no {", ".join(missing)}')
    if not isinstance(ident, int) or not 0 < ident < (1 << 32): raise Bad(f'{table}: ID {ident}')
    return out, ident


def patches_of(layout, table, values):
    """The patches that write these values: (at, kind, value) in field order."""
    fields = layout['tables'][table]['fields']
    out = []
    for name, (kind, v) in values.items():
        at = fields[name]['at']
        if at < 0x14: raise Bad(f'{table}.{name} at 0x{at:x}: inside the header')
        if kind == 'vector':
            for (_, off), x in zip(layout['structs'][fields[name]['struct']]['floats'], v):
                out.append((at + off, 'f32', x, name))
        else:
            out.append((at, kind, v, name))
    return sorted(out, key=lambda p: p[0])


def pool_bytes(patches):
    """The pool bytes rows.h's patch() takes for these patches, its 8-byte alignment included."""
    pool = 0

    def take(n):
        nonlocal pool
        pool = (pool + 7) & ~7
        pool += n

    for _, kind, v, _ in patches:
        if kind == 'string' and v: take(2 * (len(v) + 1))
        elif kind == 'names' and v: take(8 * len(v))
        elif kind == 'bytes' and v: take(len(v))
        elif kind == 'strings' and v:
            take(16 * len(v))
            for s in v:
                if s: take(2 * (len(s) + 1))
    return pool


def check_text(table, name, patches):
    for _, kind, v, field in patches:
        texts = [v] if kind in ('name', 'string') else list(v) if kind in ('names', 'strings') else []
        for t in texts:
            if not t.isascii() or not t.isprintable(): raise Bad(f'{table}.{name}.{field}: text {t!r}')
            if kind in ('names', 'strings') and '|' in t: raise Bad(f'{table}.{name}.{field}: "|" in {t!r}')
            if kind in ('name', 'names') and len(t) > NAME_MAX: raise Bad(f'{table}.{name}.{field}: {t!r} too long')


def load(rows_raw, layout):
    """[(table, name, id, values, shipped)] in ORDER: each table's changed rows (shipped, patched in place), then its
    added rows but DEAD's, in the file's order, the four IDs of RENUMBER moved. new_mobs puts the name of SB's row to
    copy in shipped's place."""
    out = []
    for table in ORDER:
        data = json.loads((rows_raw / f'{table}.json').read_text(encoding='utf-8'))
        for name, change in data.get('changed', {}).items():
            values, ident = row_values(layout, table, change['sp'])
            if row_values(layout, table, change['base'])[1] != ident: raise Bad(f'{table}.{name}: its ID changed')
            out.append((table, name, ident, values, True))
        for name, row in data['added'].items():
            if name in DEAD.get(table, ()): continue
            values, ident = row_values(layout, table, row)
            if (table, name) in RENUMBER:
                old, new = RENUMBER[table, name]
                if ident != old: raise Bad(f'{table}.{name}: ID {ident}, not {old}')
                ident = new
            out.append((table, name, ident, values, False))
    for table, dead in DEAD.items():
        known = {n for t, n, *_ in out if t == table}
        if known & dead or not dead <= set(json.loads((rows_raw / f'{table}.json').read_text())['added']):
            raise Bad(f'{table}: DEAD lists a row it has not')
    check(out)
    return out


def new_bosses(rows):
    """rows with NEW_BOSSES' spawn and phase rows, each table's after its last one. The stage row of a boss's arena
    preloads its characters (ResourceCacheCharacterAliases), so it gets the boss's when it has it not.
    HOSTILE's row loses its tribe override. Last, preloads() goes over the stage rows' lists."""
    at = {(t, n): v for t, n, _, v, _ in rows}
    if ('CharacterTable', HOSTILE) not in at: raise Bad(f'CharacterTable: no {HOSTILE}')
    at['CharacterTable', HOSTILE] = {**at['CharacterTable', HOSTILE], 'OverrideTribe': ('name', 'None'),
                                     'ConditionList_OverrideTribe': ('names', ())}
    new = {'EventSpawnTable': [], 'ZonePhaseEventTable': []}

    def copy(table, name, ident, source, field, old, value):
        if (table, source) not in at: raise Bad(f'{table}: no {source} to copy for {name}')
        if at[table, source][field] != ('names', (old,)): raise Bad(f'{table}.{source}.{field} is not {old} alone')
        new[table].append((table, name, ident, {**at[table, source], field: ('names', (value,))}, False))

    for prefix, slot, key, character, spawn_id, phase_id in NEW_BOSSES:
        raven, spawn = (f'{prefix}_B{slot}_{k}_E_CharS_001' for k in ('Raven', key))
        copy('EventSpawnTable', spawn, spawn_id, raven, 'CharacterAlias', 'RL_B_Raven_001', character)
        copy('ZonePhaseEventTable', f'{prefix}_PB{slot}_{key}', phase_id, f'{prefix}_PB{slot}_Raven', 'ActiveEvent',
             raven, spawn)
        stage = ('BossChallengeTable', f'BC_RL_D{prefix[2:] or 1}')
        if stage not in at: raise Bad(f'no {stage[1]}')
        kind, cached = at[stage]['ResourceCacheCharacterAliases']
        if character not in cached:
            at[stage] = {**at[stage], 'ResourceCacheCharacterAliases': (kind, (*cached, character))}
    preloads(at)
    out = []
    for table in ORDER:
        out += [(t, n, i, at[t, n], s) for t, n, i, _, s in rows if t == table] + new.get(table, [])
    check(out)
    return out


def preloads(at):
    """The stage rows' preload lists with names SB has a resource cache file for, and no other. The loader 0x1423ea920
    (from 0x1423f1e10) gives up the whole stage at the first name without one: "Failed to parse world character". SP's
    own RL_ characters have none, they load at their spawn. DED_M_ClriketADash_01 has none either, its DEDA_ row has one
    with the same appearance (M_ClriketA)."""
    for table, name in at:
        if table != 'BossChallengeTable' or not name.startswith('BC_RL_D'): continue
        kind, cached = at[table, name]['ResourceCacheCharacterAliases']
        kept = tuple('DEDA_M_ClriketADash_01' if c == 'DED_M_ClriketADash_01' else c for c in cached if not c.startswith('RL_'))
        at[table, name] = {**at[table, name], 'ResourceCacheCharacterAliases': (kind, kept)}


def new_mobs(rows):
    """rows with SWAPS' wave rows on their new enemy, that enemy in its arena's preload list and MOBS' rows last."""
    at = {(t, n): v for t, n, _, v, _ in rows}
    for mob, short in SWAPS.items():
        for wave, number in (s.rsplit('_', 1) for s in short.split()):
            row, stage = (('EventSpawnTable', f'{wave}_E_CharS_{number}'),
                          ('BossChallengeTable', f"BC_RL_D{wave.split('_')[0][2:] or 1}"))
            if row not in at: raise Bad(f'{row[1]}: no such wave row for {mob}, or a dead one')
            if stage not in at: raise Bad(f'no {stage[1]}')
            at[row] = {**at[row], 'CharacterAlias': ('names', (f'SP_Mob_{mob}',))}
            kind, cached = at[stage]['ResourceCacheCharacterAliases']
            if mob not in cached: at[stage] = {**at[stage], 'ResourceCacheCharacterAliases': (kind, (*cached, mob))}
    out = [(t, n, i, at[t, n], s) for t, n, i, _, s in rows]
    out += [('CharacterTable', f'SP_Mob_{mob}', ident,
             {'EffectAliasWhenZeroHPArray': ('names', ('SP_MobDead',)),
              'DefaultEffectArray': ('names', (*effects, 'SP_MobAlive'))}, mob) for mob, (ident, effects) in MOBS.items()]
    check(out)
    return out


def check(rows):
    """Names and IDs unique in each table; no kept row names a dead one."""
    seen, ids, dead = set(), set(), set().union(*DEAD.values())
    for table, name, ident, values, _ in rows:
        if (table, name) in seen or (table, ident) in ids: raise Bad(f'{table}.{name}: name or ID {ident} twice')
        seen.add((table, name))
        ids.add((table, ident))
        for kind, v in values.values():
            for t in ([v] if kind in ('name', 'string') else v if kind in ('names', 'strings') else []):
                if t in dead: raise Bad(f'{table}.{name} names the left-out row {t}')


def build(layout, rows):
    """The batches: [{word, rows: [(table, name, donor, id, patches)]}]. Rows go in ORDER, ROWS_PER_BATCH a batch. A
    table's first added row in a batch has no template and writes every field; each later one copies the row of its
    table already in the batch that differs from it in the fewest fields, and writes those. A shipped row is its own
    template and writes every field. A row of new_mobs has SB's row as its template, writes its two fields and is no
    template itself, since SB's other values are not here."""
    batches = []
    for start in range(0, len(rows), ROWS_PER_BATCH):
        chunk, made, done = rows[start:start + ROWS_PER_BATCH], [], {}
        for table, name, ident, values, shipped in chunk:
            donor, write = (name if shipped is True else shipped or None), values
            if not shipped:
                for other, other_values in reversed(done.get(table, [])):
                    diff = {k: v for k, v in values.items() if other_values[k] != v}
                    if donor is None or len(diff) < len(write): donor, write = other, diff
                done.setdefault(table, []).append((name, values))
            patches = patches_of(layout, table, write)
            check_text(table, name, patches)
            if (n := pool_bytes(patches)) > POOL: raise Bad(f'{table}.{name}: {n} pool bytes')
            made.append((table, name, donor, ident, patches))
        if sum(len(r[4]) for r in made) > MAX_PATCHES: raise Bad(f'batch {len(batches) + 1}: too many patches')
        batches.append({'word': f'sp{len(batches) + 1}', 'rows': made})
    return batches


def c_float(x):
    s = format(x, '.9g')
    if not any(c in s for c in '.en'): s += '.0'
    return s + 'f'


def c_patch(at, kind, v, field):
    if kind in ('f32', 'i32', 'u8'):
        return f'{{0x{at:x}, Kind::{kind}, {c_float(v) if kind == "f32" else v}, nullptr}}, // {field}'
    text = v if kind in ('name', 'string') else '|'.join(str(x) for x in v)
    text = text.replace('\\', '\\\\').replace('"', '\\"')
    return f'{{0x{at:x}, Kind::{kind}, 0, "{text}"}}, // {field}'


def header(batches):
    total = sum(len(b['rows']) for b in batches)
    words = ', '.join(b['word'] for b in batches)
    lines = [*('// ' + x for x in LICENSE),
             '// Generated by tools/sp/rows/gen.py from SP v0.1.8\'s rows diff and tools/sp/rows/layout.json: do not edit',
             '// by hand.',
             f'// Survival Protocol\'s rows, {total} of them in {len(batches)} batches ({words}), added at the title by the',
             '// row engine (rows/rows.h) so SP no longer needs the 14 full tables of its RoguelikeMode_P pak. The batches',
             '// go in in order (online/modes/sp/rows/rows.lua): EffectTable, EventActorEffectTable, ItemTable,',
             '// BossChallengeTable, ConditionTable, EventItemActionTable, ConditionGroupTable, TurntableSoundTable, then',
             '// EventSpawnTable, ZoneEventTable and ZonePhaseEventTable (rows that name each other: SB resolves the names',
             '// when it uses a row), CharacterTable last. The EventSpawnTable rows must be in before a save loads:',
             '// FSBGameWorld::Init (0x141c98ef0) files every EventSpawn row under its zone once, through its ID, in',
             '// LevelDataContainer\'s init (0x141d1a310).',
             '// Templates: gen.py cannot read SB\'s own rows, they are in the game\'s paks. So a table\'s first row in',
             '// a batch has none (donor nullptr) and writes every field over its struct\'s defaults. Each later row copies',
             '// the row of its table already added in the batch that differs from it in the fewest fields, and writes',
             '// those. The 7 shipped rows SP changes (BC_Xion_Boss_Mann and 6 boss EventSpawn rows) are patched in place',
             '// whole, SP\'s values in every field. The enemies SBO adds copy SB\'s own row of their name in the game',
             '// and write two effect lists. RL_AE_Recover, RL_AE_KillMobs (EventActorEffectTable 1058, 1059) and',
             '// RL_ZE_StartWaves, RL_ZE_Refill_001 (ZoneEventTable 8480, 8481) take 1060, 1061, 8594 and 8595: build',
             '// 26123051 gave the old IDs to Nest_10_E_ActorEff_025 and _026. Offsets and enum values come from each row',
             '// struct\'s FStructParams in Ghidra on build 26123051 (tools/sp/rows/layout.json).',
             f'// {2 * len(NEW_BOSSES) + len(MOBS)} rows are SBO\'s own: the spawn and phase rows of the bosses it adds to SP\'s pools',
             f'// (gen.py\'s NEW_BOSSES) and {len(MOBS)} enemies (MOBS), which {sum(len(s.split()) for s in SWAPS.values())} wave rows name now (SWAPS).',
             '// The stage rows BC_RL_D5 and BC_RL_D6 also preload Mann for them,',
             '// BC_RL_D1 and BC_RL_D2 the Wasteland Corrupter.',
             '// The six stage rows preload only names SB has a resource cache file for (gen.py\'s preloads), those enemies too.',
             f'// {HOSTILE} has no tribe override, SP\'s has one (gen.py\'s HOSTILE).',
             '#pragma once', '', '#include "rows/rows.h"', '', 'namespace sbo::lion {', '']
    for i, b in enumerate(batches, 1):
        lines.append(f'constexpr Patch kSp{i}Patches[] = {{')
        recipe, first = [], 0
        for table, name, donor, ident, patches in b['rows']:
            how = 'shipped, patched in place' if donor == name else f'from {donor}' if donor else 'no template'
            lines.append(f'    // {name} ({table}, {how})')
            lines += ['    ' + c_patch(*p) for p in patches]
            d = f'"{donor}"' if donor else 'nullptr'
            recipe.append(f'    {{Table::{TABLE[table]}, "{name}", {d}, {ident}u, {first}, {len(patches)}}},')
            first += len(patches)
        if not first: lines.append('    {0, Kind::u8, 0, nullptr}, // None: an array needs one item.')
        lines += ['};', f'constexpr Row kSp{i}Recipe[] = {{', *recipe, '};',
                  f'constexpr size_t kSp{i}Rows = sizeof kSp{i}Recipe / sizeof kSp{i}Recipe[0];',
                  f'constexpr Batch kSp{i}{{"{b["word"]}", kSp{i}Recipe, kSp{i}Rows, kSp{i}Patches}};', '']
    lines.append(f'constexpr const Batch *kSpBatches[] = {{{", ".join(f"&kSp{i}" for i in range(1, len(batches) + 1))}}};')
    lines += ['', '} // namespace sbo::lion', '']
    return '\n'.join(lines)


def lua(batches):
    lines = [*('-- ' + x for x in LICENSE),
             '-- Generated by tools/sp/rows/gen.py: do not edit by hand. Survival Protocol\'s rows batches, as',
             '-- native/src/online/modes/sp/sp_rows.h adds them: each batch\'s word and its rows {table, name, ID}, which',
             '-- core/enemy.lua reads back by name and ID once the batch is in.',
             'return {']
    for b in batches:
        lines.append(f"{{word='{b['word']}',rows={{")
        lines += [f"    {{'{t}','{n}',{i},{{}}}}," for t, n, _, i, _ in b['rows']]
        lines.append('}},')
    lines += ['}', '']
    return '\n'.join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('rows_raw', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args(argv)
    layout = json.loads(LAYOUT.read_text(encoding='utf-8'))
    try:
        batches = build(layout, new_mobs(new_bosses(load(args.rows_raw, layout))))
    except Bad as bad:
        sys.exit(f'{args.rows_raw}: {bad}')
    out = {HEADER: header(batches), LUA: lua(batches)}
    if args.check:
        if stale := [str(p) for p, text in out.items() if not p.is_file() or p.read_text(encoding='utf-8') != text]:
            sys.exit('Differs from what the rows give: ' + ', '.join(stale))
        return print('sp rows: as the rows give')
    for path, text in out.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding='utf-8')
        print(f'Wrote {path}')
    print(f'{sum(len(b["rows"]) for b in batches)} rows in {len(batches)} batches, '
          f'{sum(len(r[4]) for b in batches for r in b["rows"])} patches')


if __name__ == '__main__':
    main()
