#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/skinsplit.py over a small made-up cooked mesh package laid out as Haley_Bunny's: the skin section's triangles
are grouped by their bones' regions into a section each, a skin slot copy each region (named <slot>_<9000 + region>),
the other section and every other byte after the index buffer unchanged, the export's size grown by what was added; a
mesh with two LODs is refused.
Run: python3 tests/tools/skinsplit_test.py"""
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import skinsplit  # noqa: E402

NAMES = ['None', 'Skin', 'Heels', 'Root', 'Bip001-Pelvis', 'Bip001-L-Thigh', 'Bip001-L-Foot', 'HaleyMesh']


def name_map():
    out = b''
    for n in NAMES:
        out += struct.pack('>H', len(n)) + n.encode('latin1')
    return out


def package(nlod=1):
    """A one-export Zen package: header, names, export map, then the mesh's native data."""
    # Vertices 0-3 on Pelvis, 4-7 on the thigh, 8-11 on the foot; section 1 (the heels) has vertices 12-14.
    bones = [3, 4, 5, 6]
    verts = [1] * 4 + [2] * 4 + [3] * 4 + [3] * 3  # bonemap-local main bone of each vertex
    skin_tris = [(0, 1, 2), (4, 5, 6), (8, 9, 10), (1, 2, 3), (5, 6, 7)]
    heel_tris = [(12, 13, 14)]
    d = b'\x11' * 13  # unversioned properties stand-in
    d += b'\0\0' + struct.pack('<7f', *[0.0] * 7)
    d += struct.pack('<i', 2)
    for name in (1, 2):
        d += struct.pack('<iiii', -1, name, 0, 0) + struct.pack('<ii4f', 0, 0, 1, 1, 1, 1)
    d += struct.pack('<i', len(bones))
    for i, b in enumerate(bones):
        d += struct.pack('<iii', b, 0, i - 1)
    d += struct.pack('<i', len(bones)) + b'\0' * 40 * len(bones)
    d += struct.pack('<i', len(bones)) + b'\0' * 12 * len(bones)
    d += struct.pack('<ii', 1, nlod) + b'\0\0' + struct.pack('<ii', 0, 1)
    d += struct.pack('<i', 0)  # required bones

    def section(mat, base, ntri, bvi, nv):
        s = b'\0\0' + struct.pack('<HII', mat, base, ntri) + struct.pack('<iBiI', 0, 0, 1, bvi)
        s += struct.pack('<i', 0) + struct.pack('<i', 4) + struct.pack('<4H', 0, 1, 2, 3)
        s += struct.pack('<iih4Ii', nv, 8, -1, 0, 0, 0, 0, -1)
        s += struct.pack('<i', 2) + b'\x07' * 8 + struct.pack('<i', 1) + b'\x09' * 8 + struct.pack('<i', 0)
        return s
    d += struct.pack('<i', 2) + section(0, 0, len(skin_tris), 0, 12) + section(1, 3 * len(skin_tris), 1, 12, 3)
    d += struct.pack('<i', 0) + struct.pack('<I', 0) + b'\0\0' + b'\0'
    idx = [i for t in skin_tris + heel_tris for i in t]
    d += struct.pack('<ii', 2, len(idx)) + struct.pack('<%dH' % len(idx), *idx)
    nv = len(verts)
    d += struct.pack('<ii', 12, nv) + struct.pack('<ii', 12, nv) + b'\5' * 12 * nv
    d += b'\0\0' + struct.pack('<II', 1, nv) + struct.pack('<ii', 0, 0)
    d += struct.pack('<ii', 8, nv) + b'\6' * 8 * nv + struct.pack('<ii', 4, nv) + b'\6' * 4 * nv
    d += b'\0\0' + struct.pack('<iiIIi', 0, 8, len(bones), nv, 0)
    w = b''
    for v in verts:
        w += bytes([v] + [0] * 7) + bytes([255] + [0] * 7)
    d += struct.pack('<ii', 1, len(w)) + w
    d += b'TAILDATA' * 4
    names = name_map()
    noff = 64
    hoff = noff + len(names)
    hashes = b'\0' * 8 * (len(NAMES) + 1)
    exp = hoff + len(hashes)
    bun = exp + 72
    goff, gsz = bun, 8
    head = struct.pack('<' + 'I' * 15, 7, 0, 7, 0, 0, 0, noff, len(names), hoff, len(hashes), exp, exp, bun, goff, gsz)
    head += b'\0' * 4
    emap = struct.pack('<QQ', 999, len(d)) + b'\0' * 56
    return head + names + hashes + emap + b'\0' * gsz + d


b = package()
new, report = skinsplit.split(b, 0, 2)
assert report['regions'] == {'0': 'Pelvis', '2': 'Thigh', '3': 'Foot'}, report['regions']
assert report['triangles'] == {'Pelvis': 2, 'Thigh': 2, 'Foot': 1}, report['triangles']
assert report['materials'] == 4 and report['sections'] == 4, report
names, exports, data = skinsplit.package(new)
assert exports[0]['size'] == len(new) - data, 'the export size is the new data length'
m = skinsplit.parse(new, skinsplit.find_materials(new, data, len(new), names, 4)[0], names)
assert [x['slot'] for x in m['materials']] == ['Skin', 'Heels', 'Skin_9007', 'Skin_9009'], m['materials']
assert [(s['mat'], s['ntri']) for s in m['sections']] == [(0, 2), (2, 2), (3, 1), (1, 1)], m['sections']
assert new.endswith(b'TAILDATA' * 4), 'what follows the buffers is kept'
assert len(new) - len(b) == report['delta']
try:
    skinsplit.split(package(nlod=2), 0, 2)
    raise AssertionError('two LODs split')
except SystemExit as e:
    assert 'LOD' in str(e), e
print('skinsplit ok')
