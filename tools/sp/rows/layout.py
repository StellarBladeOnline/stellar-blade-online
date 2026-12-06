#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Writes tools/sp/rows/layout.json: the row structs of the 12 tables Survival Protocol's rows go into, read from
SB-Win64-Shipping.exe of build 26123051 (the file Ghidra's SB project was made from), for tools/sp/rows/gen.py.

  python3 -I tools/sp/rows/layout.py EXE            write layout.json
  python3 -I tools/sp/rows/layout.py EXE --check    exit 1 when layout.json differs from what EXE gives
  python3 -I tools/sp/rows/layout.py EXE --regions  print the address ranges it read, to compare in Ghidra
  python3 -I tools/sp/rows/layout.py --ghidra F...  the same check over Ghidra's own reads: each F a saved answer of the
                                                    Ghidra MCP read_memory ({"result": "{address, hex}"}) that covers
                                                    the ranges --regions prints

For each table it reads the struct's FStructParams (UE 4.26 UECodeGen_Private: name +0x18, SizeOf +0x20, the
property param pointers +0x30, their count +0x38) and each property param: name +0, PropertyFlags +0x10, gen flags
+0x18 (low 5 bits: the property kind), ArrayDim +0x20, Offset +0x24. A bool param has no Offset: its SetBitFunc (+0x30)
is a one-line store whose displacement is the bool's byte. A TArray's inner param and an enum property's underlying
param come right before it, named after it (or UnderlyingType). A byte enum (TEnumAsByte) has its UEnum function at
+0x28, whose first LEA RDX names its FEnumParams (name +0x10, enumerators +0x20, their count +0x28; each enumerator a
name and an int64 value). A struct property has its struct function at +0x28, whose first LEA RDX names its
FStructParams (FVector, FRotator: three floats). CPF_Transient (0x2000) properties are listed apart: SB fills them.
"""
import argparse
import json
import struct
import sys
from pathlib import Path

LAYOUT = Path(__file__).resolve().parent / 'layout.json'
# Each table's row struct, by the address of its FStructParams in Ghidra on build 26123051 (found through the xref of
# the struct's name string; SizeOf there equals rows/rows.h's kTables size).
STRUCTS = {
    'EffectTable': 0x146db3b10,            # SBEffectTableProperty
    'EventActorEffectTable': 0x146db3700,  # SBZoneEventActorEffectTableProperty
    'ItemTable': 0x146db2cb0,              # SBItemTableProperty
    'BossChallengeTable': 0x146db0fa0,     # SBBossChallengeTableProperty
    'ConditionTable': 0x146db2f80,         # SBConditionTableProperty
    'EventItemActionTable': 0x146db27b0,   # SBEventItemActionTableProperty
    'ConditionGroupTable': 0x146db2f30,    # SBConditionGroupTableProperty
    'TurntableSoundTable': 0x146db0be0,    # SBTurntableSoundTableProperty
    'EventSpawnTable': 0x146db3660,        # SBZoneEventSpawnTableProperty
    'ZoneEventTable': 0x146db3750,         # SBZoneEventTableProperty
    'ZonePhaseEventTable': 0x146db21c0,    # SBZonePhaseEventTableProperty
    'CharacterTable': 0x146db3ca0,         # SBCharacterTableProperty
}
# EPropertyGenFlags' kinds (UE 4.26), the ones these structs use.
KINDS = {0: 'byte', 3: 'int', 6: 'u32', 10: 'float', 12: 'bool', 20: 'name', 21: 'str', 22: 'array', 25: 'struct',
         30: 'enum'}
TRANSIENT = 0x2000  # CPF_Transient.
NATIVE_BOOL = 0x2c  # EPropertyGenFlags Bool | NativeBool: a whole byte.


class Image:
    """The exe's bytes by virtual address, through its PE section table. Every range read is kept in reads."""

    def __init__(self, data):
        self.data, self.reads = data, []
        pe = struct.unpack_from('<I', data, 0x3c)[0]
        count, optional = struct.unpack_from('<H', data, pe + 6)[0], struct.unpack_from('<H', data, pe + 20)[0]
        base = struct.unpack_from('<Q', data, pe + 24 + 24)[0]
        self.sections = []
        for i in range(count):
            at = pe + 24 + optional + 40 * i
            _, va, raw_size, raw = struct.unpack_from('<IIII', data, at + 8)
            self.sections.append((base + va, raw_size, raw))

    def read(self, address, n):
        for va, size, raw in self.sections:
            if va <= address and address + n <= va + size:
                self.reads.append((address, n))
                return self.data[raw + address - va:raw + address - va + n]
        raise ValueError(f'0x{address:x}+{n} is not in the file')

    def q(self, address): return struct.unpack('<Q', self.read(address, 8))[0]
    def d(self, address): return struct.unpack('<I', self.read(address, 4))[0]
    def i(self, address): return struct.unpack('<i', self.read(address, 4))[0]

    def text(self, address):
        out = b''
        while (c := self.read(address + len(out), 1)) != b'\0':
            out += c
        self.reads.append((address, len(out) + 1))
        return out.decode('latin-1')


class Reads(Image):
    """The same reads served from saved Ghidra read_memory answers instead of the exe."""

    def __init__(self, files):
        self.reads, self.blocks = [], []
        for f in files:
            answer = json.loads(json.loads(Path(f).read_text())['result'])
            self.blocks.append((int(answer['address'], 16), bytes.fromhex(answer['hex'])))

    def read(self, address, n):
        for start, data in self.blocks:
            if start <= address and address + n <= start + len(data):
                self.reads.append((address, n))
                return data[address - start:address - start + n]
        raise ValueError(f'0x{address:x}+{n} is in no Ghidra read given')


def lea_rdx(img, function):
    """The target of the first LEA RDX,[RIP+x] (48 8D 15) in a UE construct function's first 64 bytes."""
    code = img.read(function, 64)
    at = code.find(b'\x48\x8d\x15')
    if at < 0: raise ValueError(f'no LEA RDX in 0x{function:x}')
    return function + at + 7 + struct.unpack_from('<i', code, at + 3)[0]


def set_bit_byte(img, function):
    """A native bool's byte: its SetBitFunc is MOV byte [RCX+disp],1 then RET."""
    code = img.read(function, 8)
    if code[:2] == b'\xc6\x41' and code[3:5] == b'\x01\xc3': return code[2]
    if code[:2] == b'\xc6\x81' and code[6:8] == b'\x01\xc3': return struct.unpack_from('<i', code, 2)[0]
    raise ValueError(f'0x{function:x} is not a bool store: {code.hex()}')


def enum_values(img, function):
    """A UEnum's name and its enumerators {name: value}, each name without its 'Enum::' prefix."""
    params = lea_rdx(img, function)
    name, items, count = img.text(img.q(params + 0x10)), img.q(params + 0x20), img.d(params + 0x28)
    values = {}
    for k in range(count):
        values[img.text(img.q(items + 16 * k)).split('::')[-1]] = struct.unpack('<q', img.read(items + 16 * k + 8, 8))[0]
    return name, values


def struct_params(img, params):
    """An FStructParams: its name, SizeOf and its property params' addresses."""
    name, size = img.text(img.q(params + 0x18)), img.q(params + 0x20)
    array, count = img.q(params + 0x30), img.d(params + 0x38)
    return name, size, [img.q(array + 8 * k) for k in range(count)]


def prop(img, param):
    """One property param: (name, kind, gen flags, property flags, offset or the bool's byte, extra function)."""
    name, flags, gen = img.text(img.q(param)), img.q(param + 0x10), img.d(param + 0x18)
    kind = KINDS.get(gen & 0x1f)
    if kind is None: raise ValueError(f'{name}: property kind 0x{gen:x} not handled')
    if img.d(param + 0x20) != 1: raise ValueError(f'{name}: a static array')
    if kind == 'bool':
        if gen != NATIVE_BOOL or img.d(param + 0x24) != 1: raise ValueError(f'{name}: not a native bool byte')
        setter = img.q(param + 0x30)
        return name, kind, flags, set_bit_byte(img, setter) if setter else 0, None
    extra = img.q(param + 0x28) if kind in ('byte', 'enum', 'struct') else None
    return name, kind, flags, img.d(param + 0x24), extra


def element(img, p, enums, structs):
    """A field's description from its param: kind, and the enum or struct it names."""
    name, kind, _, _, extra = p
    if kind == 'byte' and extra:
        enum, values = enum_values(img, extra)
        enums[enum] = values
        return {'kind': 'enum', 'enum': enum}
    if kind == 'byte': return {'kind': 'u8'}
    if kind == 'struct':
        sname, size, params = struct_params(img, lea_rdx(img, extra))
        fields = [prop(img, q) for q in params]
        if any(f[1] != 'float' for f in fields): raise ValueError(f'{name}: struct {sname} is not floats only')
        structs[sname] = {'size': size, 'floats': [[f[0], f[3]] for f in fields]}
        return {'kind': 'struct', 'struct': sname}
    return {'kind': kind}


def layout(img):
    out = {'tables': {}, 'enums': {}, 'structs': {}}
    for table, params in STRUCTS.items():
        sname, size, plist = struct_params(img, params)
        props = [prop(img, p) for p in plist]
        fields, transient = {}, []
        for k, p in enumerate(props):
            name, kind, flags, at, extra = p
            if flags == 0: continue  # An inner or underlying param: read with the property after it.
            if flags & TRANSIENT:
                transient.append(name)
                continue
            if kind == 'array':
                inner = props[k - 1]
                if inner[0] != name or inner[2] != 0: raise ValueError(f'{table}.{name}: no inner param before it')
                f = {'kind': 'array', 'at': at, 'of': element(img, inner, out['enums'], out['structs'])}
            elif kind == 'enum':
                under = props[k - 1]
                if under[0] != 'UnderlyingType' or under[1] != 'byte': raise ValueError(f'{table}.{name}: not a byte enum')
                enum, values = enum_values(img, extra)
                out['enums'][enum] = values
                f = {'kind': 'enum', 'at': at, 'enum': enum}
            else:
                f = dict(element(img, p, out['enums'], out['structs']), at=at)
            fields[name] = f
        out['tables'][table] = {'struct': sname, 'params': f'0x{params:x}', 'size': size, 'fields': fields,
                                'transient': transient}
    return out


def regions(reads, gap=0x100):
    """The ranges read, merged when closer than gap."""
    merged = []
    for a, n in sorted(reads):
        if merged and a <= merged[-1][1] + gap: merged[-1][1] = max(merged[-1][1], a + n)
        else: merged.append([a, a + n])
    return merged


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('exe', type=Path, nargs='?')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--regions', action='store_true')
    parser.add_argument('--ghidra', nargs='+', metavar='F')
    args = parser.parse_args(argv)
    if args.ghidra:
        args.check, args.exe = True, Path('Ghidra')
        img = Reads(args.ghidra)
    elif args.exe: img = Image(args.exe.read_bytes())
    else: parser.error('give the exe or --ghidra')
    text = json.dumps(layout(img), indent=1, sort_keys=True) + '\n'
    if args.regions:
        for a, b in regions(img.reads): print(f'0x{a:x} {b - a}')
        return 0
    if args.check:
        if LAYOUT.read_text() != text: sys.exit(f'{LAYOUT} differs from what {args.exe} gives')
        return print(f'{LAYOUT.name}: as {args.exe.name} gives')
    LAYOUT.write_text(text)
    print(f'Wrote {LAYOUT}')


if __name__ == '__main__':
    main()
