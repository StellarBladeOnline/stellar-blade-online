#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Split a cooked base body's one skin section into one section per body region (closet/slots.lua's Slots.REGIONS).

Schizo 8 Dec 2026: parts from other meshes clip through a base body's skin, because the closet can only hide a whole
section and a CNS base body has one skin section over all of her. This patches the cooked mesh in its IoStore (Zen)
package: the skin section's triangles are grouped by region (each triangle's region is its vertices' main bone's, by
majority). The one section becomes one per region, each with its own material slot pointing at the same skin
material. Vertices, weights, the skeleton, morph targets and cloth are not touched, so the bind pose stays the game's
(the right breast's mirrored Dm-R-Breast-Point bind breaks on a UE re-import; it never goes through one here).

The layout read is UE 4.26's USkeletalMesh native data (StripFlags, Bounds, Materials, RefSkeleton, then the inlined
LOD render data), checked on Haley_Bunny's HaileyprojectBUNNY. One inlined LOD only: a mesh with more is refused.

Usage:
  skinsplit.py info  <package.uasset chunk> --skin N [--materials M]
  skinsplit.py split <package chunk> <out chunk> --skin N [--materials M]
The chunk is retoc unpack-raw's file for the mesh package (raw/chunks/<id>00000002). Prints the new slot -> region map
for the closet sidecar's Skin.
"""
import argparse
import collections
import json
import re
import struct
import sys

SPLIT_AT = 9000  # closet/fits.lua's Fits.SPLIT_AT
REGIONS = ['HeadNeck', 'TorsoUpper', 'TorsoLower', 'Pelvis', 'ArmUpper', 'Forearm', 'Hand', 'Thigh', 'Calf', 'Foot']

# Bone name -> region, first match wins (EVE's skeleton: Bip001-*, Ab-*, Dm-*, Tw-* names; case ignored).
BONE_RULES = [
    (r'finger|hand|thumb|index|middle|ring|pinky|palm', 'Hand'),
    (r'toe|foot|ankle', 'Foot'),
    (r'calf|knee|shin', 'Calf'),
    (r'thigh|leg', 'Thigh'),
    (r'forearm|elbow|wrist', 'Forearm'),
    (r'upperarm|shoulder|clavicle|deltoid|brochi|brachi|arm', 'ArmUpper'),
    (r'head|neck|jaw|face|eye|ear', 'HeadNeck'),
    (r'breast|nipple|spine2|spine3|chest', 'TorsoUpper'),
    (r'pelvis|hip|butt|glute|crotch|vagina|anus|genital', 'Pelvis'),
    (r'spine|belly|waist|stomach|navel|venter', 'TorsoLower'),
    (r'root|bip001$', 'Pelvis'),
]


def region_of(bone):
    b = bone.lower()
    for pat, region in BONE_RULES:
        if re.search(pat, b):
            return region
    return None


class Reader:
    def __init__(self, b, o=0):
        self.b, self.o = b, o

    def rd(self, f):
        v = struct.unpack_from('<' + f, self.b, self.o)
        self.o += struct.calcsize('<' + f)
        return v if len(v) > 1 else v[0]

    def skip(self, each):
        """A count, then that many items of each bytes skipped."""
        n = self.rd('i')
        self.o += each * n


def package(b):
    """The Zen package's names, export map entries and where its export data starts."""
    (_, _, _, _, _flags, _hdr, noff, _nsz, _hoff, hsz, _imp, exp, bun, goff, gsz) = struct.unpack_from('<' + 'I' * 15, b, 0)
    names, o = [], noff
    for _ in range(hsz // 8 - 1):
        b0, b1 = b[o], b[o + 1]
        n = ((b0 & 0x7F) << 8) | b1
        o += 2
        if b0 & 0x80:
            names.append(b[o:o + 2 * n].decode('utf-16le'))
            o += 2 * n
        else:
            names.append(b[o:o + n].decode('latin1'))
            o += n
    exports = []
    for i in range((bun - exp) // 72):
        off, size = struct.unpack_from('<QQ', b, exp + i * 72)
        exports.append({'at': exp + i * 72, 'offset': off, 'size': size})
    return names, exports, goff + gsz


def fname(r, names):
    i, n = r.rd('ii')
    assert 0 <= i < len(names), 'name index %d out of range' % i
    return names[i] + ('' if n == 0 else '_%d' % (n - 1)), (i, n)


def find_materials(b, start, end, names, want=None):
    """Offset of the Materials count in the mesh's native data: a count, then that many 40-byte FSkeletalMaterial
    (object index, slot FName, bSerializeImportedName 0, UV channel data), then the RefSkeleton's bone count."""
    hits = []
    for o in range(start, end - 4):
        n = struct.unpack_from('<i', b, o)[0]
        if not (0 < n <= 64) or (want is not None and n != want):
            continue
        good = True
        for k in range(n):
            p = o + 4 + 40 * k
            if p + 40 > end:
                good = False
                break
            _obj, ni, nn, ser, _a, _b = struct.unpack_from('<iiiiii', b, p)
            if not (0 <= ni < len(names)) or nn < 0 or nn > 20000 or ser != 0:
                good = False
                break
        if good:
            nb = struct.unpack_from('<i', b, o + 4 + 40 * n)[0]
            if 0 < nb < 2000:
                hits.append(o)
    return hits


def parse(b, mats_at, names):
    """The mesh's native data from its Materials count on: materials, bones, the LOD's sections, buffers."""
    r = Reader(b, mats_at)
    m = {'mats_at': mats_at, 'materials': []}
    for _ in range(r.rd('i')):
        at = r.o
        obj = r.rd('i')
        slot, raw = fname(r, names)
        r.rd('i')
        r.o += 24
        m['materials'].append({'at': at, 'obj': obj, 'slot': slot, 'name': raw})
    bones = []
    for _ in range(r.rd('i')):
        bones.append(fname(r, names)[0])
        r.rd('i')
    m['bones'] = bones
    r.skip(40)  # ref bone pose (FTransform)
    r.skip(12)  # name -> index map
    cooked, nlod = r.rd('i'), r.rd('i')
    assert cooked == 1, 'not a cooked mesh'
    if nlod != 1:
        raise SystemExit('%d LODs: only a one-LOD mesh is split (the next LODs are not read)' % nlod)
    r.rd('BB')
    cooked_out, inlined = r.rd('i'), r.rd('i')
    assert cooked_out == 0 and inlined == 1, 'the LOD is not inlined'
    r.skip(2)  # required bones
    m['nsec_at'] = r.o
    secs = []
    for _ in range(r.rd('i')):
        st = r.o
        r.rd('BB')
        mat = r.rd('H')
        base_at = r.o
        base, ntri = r.rd('I'), r.rd('I')
        r.rd('i'); r.rd('B'); r.rd('i')
        bvi = r.rd('I')
        ncm = r.rd('i')
        if ncm:
            raise SystemExit('a section with cloth mapping: not split')
        bonemap = [r.rd('H') for _ in range(r.rd('i'))]
        nv, maxinf = r.rd('i'), r.rd('i')
        r.rd('h'); r.rd('4I'); r.rd('i')
        r.skip(4)
        r.skip(8)
        r.rd('i')
        secs.append({'at': st, 'end': r.o, 'mat': mat, 'mat_at': st + 2, 'base_at': base_at, 'base': base,
                     'ntri': ntri, 'bvi': bvi, 'nv': nv, 'bonemap': bonemap, 'maxinf': maxinf})
    m['sections'] = secs
    r.skip(2)  # active bones
    r.rd('I')
    r.rd('BB')
    r.rd('B')
    es, cnt = r.rd('i'), r.rd('i')
    assert es in (2, 4), 'index size %d' % es
    m['index'] = {'at': r.o, 'size': es, 'count': cnt}
    assert cnt == 3 * sum(s['ntri'] for s in secs), 'index count is not the sections\' triangles'
    r.o += es * cnt
    r.rd('ii')
    es, n = r.rd('i'), r.rd('i')
    r.o += es * n
    m['nverts'] = n
    r.rd('BB'); r.rd('II'); r.rd('ii')
    for _ in range(2):
        es, n = r.rd('i'), r.rd('i')
        r.o += es * n
    r.rd('BB')
    _var, _maxinf, _nb, nv, use16 = r.rd('iiIIi')
    es, n = r.rd('i'), r.rd('i')
    total = es * n
    assert nv == m['nverts'] and total % nv == 0, 'skin weights do not match the vertices'
    m['weights'] = {'at': r.o, 'stride': total // nv, 'wide': use16 != 0}
    return m


def regions_of_triangles(b, m, sec):
    """Each of the section's triangles' region, by its vertices' main bones (majority; a tie takes the first
    vertex's)."""
    w = m['weights']
    stride, wide = w['stride'], w['wide']
    nb = stride // 3 if wide else stride // 2
    bone_bytes = 2 if wide else 1
    vregion = {}
    unknown = collections.Counter()
    for v in range(sec['bvi'], sec['bvi'] + sec['nv']):
        p = w['at'] + v * stride
        weights = b[p + nb * bone_bytes:p + nb * bone_bytes + nb]
        k = max(range(nb), key=lambda i: weights[i])
        local = struct.unpack_from('<H', b, p + 2 * k)[0] if wide else b[p + k]
        bone = m['bones'][sec['bonemap'][local]]
        reg = region_of(bone)
        if reg is None:
            unknown[bone] += 1
            reg = 'TorsoLower'
        vregion[v] = reg
    ix = m['index']
    fmt = '<%d%s' % (3 * sec['ntri'], 'H' if ix['size'] == 2 else 'I')
    idx = struct.unpack_from(fmt, b, ix['at'] + ix['size'] * sec['base'])
    tris = []
    for t in range(sec['ntri']):
        tri = idx[3 * t:3 * t + 3]
        c = collections.Counter(vregion[i] for i in tri)
        top = c.most_common(1)[0]
        tris.append((tri, top[0] if top[1] > 1 else vregion[tri[0]]))
    return tris, unknown


def split(b, skin, want_mats=None):
    names, exports, data = package(b)
    assert len(exports) == 1, 'one export expected, found %d' % len(exports)
    ex = exports[0]
    end = data + ex['size']
    hits = find_materials(b, data, min(end, len(b)), names, want_mats)
    if len(hits) != 1:
        raise SystemExit('materials found at %d places: give --materials' % len(hits))
    m = parse(b, hits[0], names)
    secs = [s for s in m['sections'] if s['mat'] == skin]
    if len(secs) != 1:
        raise SystemExit('material %d is drawn by %d sections, not one' % (skin, len(secs)))
    sec = secs[0]
    tris, unknown = regions_of_triangles(b, m, sec)
    by = collections.OrderedDict()
    for reg in REGIONS:
        part = [t for t, r in tris if r == reg]
        if part:
            by[reg] = part
    regions = list(by)
    # The skin's own slot keeps the largest region; each other region gets a new slot after the last one.
    keep = max(regions, key=lambda r: len(by[r]))
    order = [keep] + [r for r in regions if r != keep]
    nmat = len(m['materials'])
    slot_of = {keep: skin}
    for k, reg in enumerate(order[1:]):
        slot_of[reg] = nmat + k
    # Index buffer: the section's range rewritten, region by region.
    ix = m['index']
    out_idx = bytearray()
    base = sec['base']
    new_secs = []
    for reg in order:
        new_secs.append((reg, slot_of[reg], base + len(out_idx) // ix['size'], len(by[reg])))
        for tri in by[reg]:
            out_idx += struct.pack('<3%s' % ('H' if ix['size'] == 2 else 'I'), *tri)
    assert len(out_idx) == 3 * sec['ntri'] * ix['size']
    nb = bytearray(b)
    s0 = ix['at'] + ix['size'] * sec['base']
    nb[s0:s0 + len(out_idx)] = out_idx
    # Sections: the skin's section bytes copied once a region, each with its material, base index and triangles.
    raw = bytes(nb[sec['at']:sec['end']])
    sec_bytes = bytearray()
    for _reg, slot, base_i, ntri in new_secs:
        c = bytearray(raw)
        struct.pack_into('<H', c, 2, slot)
        struct.pack_into('<II', c, sec['base_at'] - sec['at'], base_i, ntri)
        sec_bytes += c
    # Materials: a copy of the skin's slot once a new region, named <skin slot>_<SPLIT_AT + the region's place in
    # REGIONS> (an FName's number n reads as _<n - 1>): closet/fits.lua's Fits.split reads the region off it.
    skin_mat = m['materials'][skin]
    mat_bytes = bytearray()
    ni, nn = skin_mat['name']
    if nn != 0:
        raise SystemExit('the skin slot name has a number (%s): not split' % skin_mat['slot'])
    for reg in order[1:]:
        c = bytearray(nb[skin_mat['at']:skin_mat['at'] + 40])
        struct.pack_into('<ii', c, 4, ni, SPLIT_AT + REGIONS.index(reg) + 1)
        mat_bytes += c
    mats_end = m['mats_at'] + 4 + 40 * nmat
    # Splice back to front so the earlier offsets stay right.
    nb[sec['at']:sec['end']] = sec_bytes
    struct.pack_into('<i', nb, m['nsec_at'], len(m['sections']) - 1 + len(new_secs))
    nb[mats_end:mats_end] = mat_bytes
    struct.pack_into('<i', nb, m['mats_at'], nmat + len(order) - 1)
    delta = len(nb) - len(b)
    struct.pack_into('<Q', nb, ex['at'] + 8, ex['size'] + delta)
    report = {'skin': skin, 'materials': nmat + len(order) - 1, 'sections': len(m['sections']) - 1 + len(new_secs),
              'regions': {str(slot_of[r]): r for r in order}, 'triangles': {r: len(by[r]) for r in order},
              'unknown_bones': dict(unknown), 'delta': delta}
    verify(b, bytes(nb), skin, report, names, m['mats_at'])
    return bytes(nb), report


def verify(old, new, skin, report, names, old_mats_at):
    """The patched package parses, has the new counts, and draws the same triangles (as a multiset) as before."""
    _, ex_new, data = package(new)
    m = parse(new, old_mats_at, names)  # The materials count stays where it was: only what follows it moved.
    assert len(m['materials']) == report['materials']
    assert len(m['sections']) == report['sections']
    _, ex_old, _ = package(old)
    m_old = parse(old, old_mats_at, names)
    assert m['index']['count'] == m_old['index']['count']

    def tris(mm, b, mats):
        ix = mm['index']
        out = collections.Counter()
        for s in mm['sections']:
            if s['mat'] not in mats:
                continue
            f = '<%d%s' % (3 * s['ntri'], 'H' if ix['size'] == 2 else 'I')
            idx = struct.unpack_from(f, b, ix['at'] + ix['size'] * s['base'])
            for t in range(s['ntri']):
                out[idx[3 * t:3 * t + 3]] += 1
        return out
    new_mats = {int(k) for k in report['regions']}
    assert tris(m, new, new_mats) == tris(m_old, old, {skin}), 'the skin triangles changed'
    for so, sn in zip([s for s in m_old['sections'] if s['mat'] != skin], [s for s in m['sections'] if s['mat'] not in new_mats]):
        assert (so['mat'], so['ntri']) == (sn['mat'], sn['ntri'])
    assert ex_new[0]['size'] == ex_old[0]['size'] + report['delta']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=['info', 'split'])
    ap.add_argument('src')
    ap.add_argument('out', nargs='?')
    ap.add_argument('--skin', type=int, required=True)
    ap.add_argument('--materials', type=int)
    a = ap.parse_args()
    b = open(a.src, 'rb').read()
    new, report = split(b, a.skin, a.materials)
    if a.cmd == 'split':
        if not a.out:
            raise SystemExit('give the out chunk')
        open(a.out, 'wb').write(new)
    json.dump(report, sys.stdout, indent=1)
    print()


if __name__ == '__main__':
    main()
