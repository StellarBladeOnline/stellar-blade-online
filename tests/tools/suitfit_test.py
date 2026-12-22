#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/suitfit.py on a cooked suit made here as retoc to-legacy writes one: two capsules on two bones
(spine and neck), a skirt chain bone and a suit-only bone, one LOD, a morph target and a clothing asset. The row body
has other lengths and turns. The cut's rest pose must equal the follower picture (the suit under the row's pose, by
rigid transforms of each bone built here from axis and angle) within 0.01 cm; the chain bone and the suit-only bone keep
the suit's local offsets; the '<mesh>|<material>' key wins over the plain key; the object keeps the suit's name in the
group's LilyCuts folder; the morph delta turns with its vertex; a clothing vertex moves with the render vertex whose
mapping lands on it, else with its nearest; a suit with no skin key goes
to the folder 'all'; a suit without a PhysicsAsset reference is refused; a cut over the seam limit exits 1 and leaves no
file. --cloth draws each cloth vertex from the simulation mesh as UE 4.26 does: the cut keeps the suit's own gap, a
simulation vertex moved 1 cm off fails. Run: python3 -I tests/tools/suitfit_test.py"""
import math
import os
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools' / 'characters'))
import suitfit as sf  # noqa: E402

TMP = tempfile.TemporaryDirectory(); WORK = Path(TMP.name)
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

def fstr(s): return struct.pack('<i', len(s) + 1) + s.encode() + b'\0'
def quat(axis, deg):
    a = np.asarray(axis, float) / np.linalg.norm(axis); h = math.radians(deg) / 2
    return (*(a * math.sin(h)), math.cos(h))
def rot(axis, deg):
    """Rotation matrix from axis and angle (Rodrigues), apart from suitfit's quaternion matrix."""
    a = np.asarray(axis, float) / np.linalg.norm(axis); t = math.radians(deg)
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + math.sin(t) * k + (1 - math.cos(t)) * k @ k

SUIT = 'CH_P_EVE_77'
PKG = '/Game/Art/Character/PC/%s/%s' % (SUIT, SUIT)
SKIN_MI = '/Game/Art/Character/PC/%s/Materials/MI_Skin' % SUIT
CLOTH_MI = '/Game/Art/Character/PC/%s/Materials/MI_Cloth' % SUIT
# Bones: name, parent, axis, angle, translation. Spine at the root, neck 10 cm up, a skirt bone and a suit-only bone.
SUIT_BONES = [('Root', -1, (0, 0, 1), 0, (0, 0, 0)), ('Bip001-Spine', 0, (0, 0, 1), 0, (0, 0, 0)),
              ('Bip001-Neck', 1, (0, 0, 1), 0, (0, 0, 10)), ('Ab-L-SkirtD-01', 1, (1, 0, 0), 20, (5, 0, 5)),
              ('Ab-Acc-01', 2, (0, 1, 0), 30, (2, 0, 3))]
ROW_BONES = [('Root', -1, (0, 0, 1), 0, (0, 0, 0)), ('Bip001-Spine', 0, (0, 1, 0), 25, (0, 0, 1)),
             ('Bip001-Neck', 1, (1, 0, 0), -15, (0, 0, 8)), ('Ab-L-SkirtD-01', 1, (0, 0, 1), 70, (9, 9, 9))]

def capsules():
    """Two rings stacks of radius 2: z 0 to 10 on the spine, 10 to 20 on the neck."""
    pos, bone = [], []
    for z in np.linspace(0.5, 19.5, 20):
        for a in np.linspace(0, 2 * math.pi, 8, endpoint=False):
            pos.append((2 * math.cos(a), 2 * math.sin(a), z)); bone.append(1 if z < 10 else 2)
    pos.append((5, 0, 5)); bone.append(3)   # on the skirt bone
    pos.append((2, 0, 13)); bone.append(4)  # on the suit-only bone
    return np.array(pos), np.array(bone)

def mesh_uexp(names, bones, n_imp, with_morph, with_cloth, zero_normal=None, sim_scale=1.0):
    """The exports' data: [morph target], [clothing asset], skeletal mesh; then the package tag."""
    pos, bone = capsules(); nv = len(pos)
    nrm = np.zeros_like(pos); nrm[:, :2] = pos[:, :2]; nrm[-2:] = (1, 0, 0)
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True); tanx = np.cross(nrm, (0, 0, 1)); tanx[np.linalg.norm(tanx, axis=1) < .5] = (0, 1, 0)
    tanx /= np.linalg.norm(tanx, axis=1, keepdims=True)
    idx = lambda s: names.index(s)
    out, spans = bytearray(), []
    if with_morph:
        start = len(out); out += b'\x07' * 6  # its properties
        out += b'\x01\x00' + struct.pack('<ii', 1, 1) + struct.pack('<3f3fI', 0, 1, 0, 0, 1, 0, 150)
        out += struct.pack('<ii', nv, 1) + struct.pack('<i', 0) + struct.pack('<i', 0)
        spans.append((start, len(out) - start))
    if with_cloth:
        start = len(out); out += b'\x09' * 10
        sim = pos[[10, 50, 90]] + (0.01, 0, 0)
        out += struct.pack('<i', 3) + sim.astype('<f4').tobytes() + struct.pack('<i', 3) + (nrm[[10, 50, 90]] * sim_scale).astype('<f4').tobytes()
        out += b'\x09' * 12
        spans.append((start, len(out) - start))
    start = len(out); m = bytearray(b'\x05' * 8)  # unversioned properties stand-in
    m += b'\x01\x00' + struct.pack('<7f', 0, 0, 10, 3, 3, 10, 11)
    m += struct.pack('<i', 2)
    for imp in (-(n_imp['skin'] + 1), -(n_imp['cloth'] + 1)):
        m += struct.pack('<iiii', imp, idx('None'), 0, 0) + struct.pack('<ii4f', 1, 0, 1, 1, 1, 1)
    m += struct.pack('<i', len(bones))
    for n, p, *_ in bones: m += struct.pack('<iii', idx(n), 0, p)
    m += struct.pack('<i', len(bones))
    for n, p, ax, deg, t in bones: m += struct.pack('<10f', *quat(ax, deg), *t, 1, 1, 1)
    m += struct.pack('<i', len(bones)) + b''.join(struct.pack('<iii', idx(n), 0, i) for i, (n, *_) in enumerate(bones))
    m += struct.pack('<i', 1) + struct.pack('<i', 1)  # bCooked, one LOD
    m += b'\x01\x00' + struct.pack('<ii', 0, 1) + struct.pack('<i', len(bones)) + struct.pack('<%dH' % len(bones), *range(len(bones)))
    bonemap = list(range(len(bones)))
    tris = np.arange(nv - nv % 3).reshape(-1, 3)
    m += struct.pack('<i', 1) + b'\x01\x01' + struct.pack('<HIIiBiI', 0, 0, len(tris), 0, 1, 1, 0)
    # cloth mapping, one entry per vertex: vertex 90 (on the neck) lands on simulation vertex 0 (next to vertex 10, on
    # the spine); every other vertex is fixed (fourth index 0xFFFF, zero weights)
    mapping = np.zeros(nv if with_cloth else 0, np.dtype([('p', '<f4', 4), ('n', '<f4', 4), ('t', '<f4', 4), ('i', '<u2', 4),
                                                           ('w', '<f4'), ('pad', '<u4')]))
    if with_cloth: mapping['i'][:, :3] = (0, 1, 2); mapping['i'][:, 3] = 0xFFFF; mapping['p'][90] = (1, 0, 0, 0); mapping['i'][90] = (0, 1, 2, 0)
    m += struct.pack('<i', len(mapping)) + mapping.tobytes()
    m += struct.pack('<i', len(bonemap)) + struct.pack('<%dH' % len(bonemap), *bonemap)
    m += struct.pack('<iih', nv, 4, 0 if with_cloth else -1) + b'\0' * 16 + struct.pack('<i', 0 if with_cloth else -1) + struct.pack('<i', 0)
    m += struct.pack('<i', len(bones)) + struct.pack('<%dH' % len(bones), *range(len(bones)))
    s = bytearray(b'\x01\x00' + b'\x02' + struct.pack('<ii', 2, tris.size) + tris.astype('<u2').tobytes())
    s += struct.pack('<IIii', 12, nv, 12, nv) + pos.astype('<f4').tobytes()
    t8 = np.zeros((nv, 2, 4), np.int8); t8[:, 0, :3] = sf.pack8(tanx); t8[:, 1, :3] = sf.pack8(nrm); t8[:, 1, 3] = 127
    if zero_normal is not None: t8[zero_normal, 1, :3] = 0
    s += b'\x01\x00' + struct.pack('<IIii', 1, nv, 0, 0) + struct.pack('<ii', 8, nv) + t8.tobytes()
    s += struct.pack('<ii', 4, nv) + b'\0' * 4 * nv
    w = np.zeros((nv, 8), np.uint8); w[:, 0] = bone; w[:, 4] = 255
    s += b'\x01\x00' + struct.pack('<iIIIi', 0, 4, 4 * nv, nv, 0) + struct.pack('<ii', 1, 8 * nv) + w.tobytes()
    s += b'\x01\x00' + struct.pack('<I', 0) + struct.pack('<ii', 4, 0)
    m += struct.pack('<I', len(s)) + s + b'\x01\x01' + b'\0' * 8
    out += m; spans.append((start, len(m)))
    return bytes(out) + b'\xc1\x83\x2a\x9e', spans, pos, bone, nrm

def write_suit(folder, with_physics=True, with_morph=True, with_cloth=True, cloth_key=False, zero_normal=None, sim_scale=1.0):
    """A cooked legacy package as retoc to-legacy writes it."""
    names = ['/Script/CoreUObject', 'Package', 'Class', '/Script/Engine', 'SkeletalMesh', 'MorphTarget',
             'ClothingAssetCommon', 'MaterialInstanceConstant', 'PhysicsAsset', SKIN_MI, 'MI_Skin', CLOTH_MI, 'MI_Cloth',
             '/Game/Art/Character/PC/%s/%s_Physics' % (SUIT, SUIT), '%s_Physics' % SUIT, 'Jaw_open', 'Cloth_0', 'None',
             PKG, SUIT] + [b[0] for b in SUIT_BONES]
    n = names.index
    imps = [(n('/Script/CoreUObject'), n('Package'), 0, n('/Script/Engine'))]
    for c in ('SkeletalMesh', 'MorphTarget', 'ClothingAssetCommon'): imps.append((n('/Script/CoreUObject'), n('Class'), -1, n(c)))
    at = {}
    for key, p, o, c in (('skin', SKIN_MI, 'MI_Skin', 'MaterialInstanceConstant'), ('cloth', CLOTH_MI, 'MI_Cloth', 'MaterialInstanceConstant'),
                         ('phys', names[13], names[14], 'PhysicsAsset')):
        if key == 'phys' and not with_physics: continue
        imps.append((n('/Script/CoreUObject'), n('Package'), 0, n(p))); outer = -len(imps)
        imps.append((n('/Script/Engine'), n(c), outer, n(o))); at[key] = len(imps) - 1
    uexp, spans, pos, bone, nrm = mesh_uexp(names, SUIT_BONES, at, with_morph, with_cloth, zero_normal, sim_scale)
    exps = []
    if with_morph: exps.append((-3, n('Jaw_open'), spans.pop(0)))
    if with_cloth: exps.append((-4, n('Cloth_0'), spans.pop(0)))
    exps.append((-2, n(SUIT), spans.pop(0)))
    namebytes = b''.join(fstr(s) + b'\0' * 4 for s in names)
    head = bytearray(struct.pack('<Iiiiii', 0x9E2A83C1, -7, 0, 0, 0, 0)); total_at = len(head); head += struct.pack('<i', 0)
    head += fstr(PKG) + struct.pack('<I', 0x80002000); names_at = len(head); head += struct.pack('<ii', 0, 0)
    fields = len(head); head += b'\0' * 4 * 11 + b'\0' * 16 + struct.pack('<iii', 1, 0, 0)
    head += (struct.pack('<HHHI', 0, 0, 0, 0) + struct.pack('<i', 0)) * 2 + struct.pack('<IiIi', 0, 0, 0, 0)
    tail_at = len(head); head += struct.pack('<iqiiii', 0, 0, 0, 0, 0, 0)
    noff = len(head); ioff = noff + len(namebytes); eoff = ioff + 28 * len(imps); doff = eoff + 104 * len(exps)
    aoff = doff + 4 * len(exps); total = aoff + 4
    struct.pack_into('<i', head, total_at, total); struct.pack_into('<ii', head, names_at, len(names), noff)
    struct.pack_into('<iiiiiii', head, fields, 0, 0, len(exps), eoff, len(imps), ioff, doff)
    struct.pack_into('<ii', head, fields + 4 * 11 + 16 + 4, len(exps), len(names))
    struct.pack_into('<iq', head, tail_at, aoff, total + len(uexp) - 4)
    struct.pack_into('<i', head, tail_at + 24, total)
    exports = b''
    for cls, nm, (o, size) in exps:
        e = bytearray(104); struct.pack_into('<iiiiii', e, 0, cls, 0, 0, 0, nm, 0); struct.pack_into('<qq', e, 28, size, total + o)
        exports += e
    data = bytes(head) + namebytes + b''.join(struct.pack('<iiiiiii', a, 0, b, 0, c, d, 0) for a, b, c, d in imps) + exports
    data += b'\0' * 4 * len(exps) + b'\0' * 4
    assert len(data) == total
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, SUIT + '.uasset')
    open(path, 'wb').write(data); open(path[:-6] + 'uexp', 'wb').write(uexp)
    return path, pos, bone, nrm

def write_row(folder):
    """A row body: the same package layout with the row's bones, no suit-only bone (its mesh data is not read)."""
    global SUIT_BONES
    keep, SUIT_BONES = SUIT_BONES, ROW_BONES
    try: path = write_suit(folder)[0]
    finally: SUIT_BONES = keep
    return path

def world(bones):
    """Component-space rotation and translation of each bone, by axis and angle, parents first."""
    out = []
    for name, p, ax, deg, t in bones:
        r, tt = rot(ax, deg), np.array(t, float)
        out.append((r, tt) if p < 0 else (out[p][0] @ r, out[p][0] @ tt + out[p][1]))
    return out

groups = {'lily': {SKIN_MI + '.MI_Skin': '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_MI_Skin.MI_SBO_lily_MI_Skin',
                   PKG + '.' + SUIT + '|' + SKIN_MI + '.MI_Skin': '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_Own.MI_SBO_lily_Own'}}
suit, pos, bone, nrm = write_suit(str(WORK / 'suit'))
row = write_row(str(WORK / 'row'))
out = WORK / 'out'
entry = sf.cut(suit, row, groups, 'lily', str(out))
cut_path = out / 'SB/Content/Art/Character/SBO/LilyCuts/lily' / (SUIT + '.uasset')
check(cut_path.exists() and entry['cut'] == '/Game/Art/Character/SBO/LilyCuts/lily/%s.%s' % (SUIT, SUIT),
      'the cut goes to the group folder: %s' % entry['cut'])
cut_pkg = sf.Package(str(cut_path)); lay = sf.layout(cut_pkg)
check(cut_pkg.export_name(sf.mesh_export(cut_pkg)) == SUIT and cut_pkg.folder == '/Game/Art/Character/SBO/LilyCuts/lily/' + SUIT,
      'the object keeps the suit name %s' % cut_pkg.export_name(sf.mesh_export(cut_pkg)))
mats = {cut_pkg.ipath(-k - 1) for k in lay['materials']}
check('/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_Own.MI_SBO_lily_Own' in mats and CLOTH_MI + '.MI_Cloth' in mats,
      'the mesh key wins over the plain key, the cloth slot keeps its MI: %s' % sorted(mats))
check(sf.mic_of(groups['lily'], '/Game/X.X', SKIN_MI + '.MI_Skin').endswith('MI_SBO_lily_MI_Skin'), 'another mesh takes the plain key')

got, _, tz, _, _ = sf.vertices(cut_pkg, lay['lods'][0])
sw, rw = world(SUIT_BONES), world(ROW_BONES[:3] + [SUIT_BONES[3], ('Ab-Acc-01', 2, (0, 1, 0), 30, (2, 0, 3))])
want = np.array([rw[b][0] @ sw[b][0].T @ (p - sw[b][1]) + rw[b][1] for p, b in zip(pos, bone)])
body = bone <= 2
err = np.linalg.norm(got[body] - want[body], axis=1).max()
check(err < 0.01, 'the rest pose equals the follower picture on the two capsules: %.6f cm' % err)
check(sf.angle(tz[body], np.array([rw[b][0] @ sw[b][0].T @ n for n, b in zip(nrm[body], bone[body])])).max() < 1,
      'the stored normals turn with their bones')
byname = {b[0]: b for b in lay['bones']}
skirt_local = np.array(byname['Ab-L-SkirtD-01'][3]); acc_local = np.array(byname['Ab-Acc-01'][3])
check(np.allclose(skirt_local, SUIT_BONES[3][4], atol=1e-5) and np.allclose(acc_local, SUIT_BONES[4][4], atol=1e-5),
      'the chain bone and the suit-only bone keep their local offsets: %s %s' % (skirt_local, acc_local))
check(np.allclose(byname['Bip001-Neck'][3], ROW_BONES[2][4], atol=1e-5), 'the neck takes the row local offset')
# the skirt vertex follows its moved parent with the suit's offset
skirt_world = rw[1][0] @ (rot(*SUIT_BONES[3][2:4]) @ np.zeros(3) + np.array(SUIT_BONES[3][4])) + rw[1][1]
check(np.linalg.norm(got[-2] - skirt_world) < 0.01, 'the skirt vertex hangs from the moved spine: %s' % got[-2])

morph = sf.morphs(cut_pkg, 1)[0][1][0]
d = struct.unpack_from('<3f', cut_pkg.uexp, morph[0])
want_d = rw[2][0] @ sw[2][0].T @ np.array((0, 1, 0))
check(np.allclose(d, want_d, atol=1e-5), 'the morph delta turns with its vertex: %s' % (d,))
cl = sf.cloth_meshes(cut_pkg)[0][1][0]
sim = np.frombuffer(cut_pkg.uexp, '<f4', 9, cl[0]).reshape(3, 3)
want_sim = np.array([rw[b][0] @ sw[b][0].T @ (pos[i] + (0.01, 0, 0) - sw[b][1]) + rw[b][1] for i, b in ((10, 2), (50, 1), (90, 2))])
check(np.abs(sim[0] - want_sim[0]).max() < 1e-4, 'a clothing vertex moves with the render vertex whose mapping lands on it')
check(np.abs(sim[1:] - want_sim[1:]).max() < 1e-4, 'a clothing vertex no mapping lands on moves with its nearest render vertex')

# a suit with no skin key: one cut for every group, folder 'all'
cloth_only = sf.cut(suit, row, {'lily': {}}, 'lily', str(WORK / 'out2'))
check(cloth_only['folder'] == 'all' and cloth_only['cut'].startswith('/Game/Art/Character/SBO/LilyCuts/all/'),
      'a suit with no skin key goes to the folder all')

def refused(fn, what):
    try: fn()
    except SystemExit as e:
        check(True, '%s (%s)' % (what, e)); return
    check(False, what)
# SB's own suits store a zero normal on some vertices (CH_P_EVE_22, _28, _29 and their variants): rotating it gives zero,
# so the cut stores zero too and the check counts the pair as equal, not as 90 degrees apart
zsuit = write_suit(str(WORK / 'zero'), zero_normal=5)[0]
try:
    ze = sf.cut(zsuit, row, groups, 'lily', str(WORK / 'outz'))
    zp = sf.Package(str(WORK / 'outz/SB/Content/Art/Character/SBO/LilyCuts/lily' / (SUIT + '.uasset')))
    ztz = sf.vertices(zp, sf.layout(zp)['lods'][0])[2]
    check(not np.any(ztz[5]) and ze['frame_deg'] < 1, 'a zero stored normal stays zero and passes: %s, %.3f degrees' % (ztz[5], ze['frame_deg']))
except SystemExit as e:
    check(False, 'a zero stored normal stays zero and passes (%s)' % e)
# SB's simulation normals are unit within 0.61 % on CH_P_EVE_02 (LongHair_0) and CH_P_EVE_07 (lengths 0.9939 to 1.0060):
# the simulation mesh is found there too
osuit = write_suit(str(WORK / 'offunit'), sim_scale=1.006)[0]
try:
    found = sf.cloth_meshes(sf.Package(osuit))
    check(len(found) == 1 and [n for _, n in found[0][1]] == [3], 'simulation normals 0.6 percent off unit are read: %s' % found)
except SystemExit as e:
    check(False, 'simulation normals 0.6 percent off unit are read (%s)' % e)
nophys = write_suit(str(WORK / 'nophys'), with_physics=False)[0]
refused(lambda: sf.cut(nophys, row, groups, 'lily', str(WORK / 'out3')), 'a suit without a PhysicsAsset reference is refused')
sf.LIMIT_DEG = 1e-9
refused(lambda: sf.cut(suit, row, groups, 'lily', str(WORK / 'out4')), 'a cut over the seam limit exits 1')
check(not any((WORK / 'out4').rglob('*.uasset')), 'and leaves no cut behind')

# --cloth: where UE 4.26's ClothingPosition draws a cloth vertex (x, y, 1 - x - y over the triangle, each corner moved
# along its normal by the distance; the stored z is not read), fixed vertices none, two influences by weight
md = np.dtype([('p', '<f4', 4), ('n', '<f4', 4), ('t', '<f4', 4), ('i', '<u2', 4), ('w', '<f4'), ('pad', '<u4')])
tri, tn = np.array([(0, 0, 0), (1, 0, 0), (0, 1, 0)], float), np.tile((0, 0, 1.0), (3, 1))
m1 = np.zeros((2, 1), md); m1['i'][:, 0] = (0, 1, 2, 0); m1['p'][0, 0] = (0.2, 0.3, 9, 0.4); m1['i'][1, 0] = (0, 1, 2, 0xFFFF)
got1 = sf.cloth_positions(tri, tn, m1)
check(np.allclose(got1[0], (0.3, 0.5, 0.4)) and np.isnan(got1[1]).all(), 'a cloth vertex is drawn as ClothingPosition draws it: %s' % got1)
m2 = np.zeros((1, 2), md); m2['i'][0] = (0, 1, 2, 0); m2['p'][0, 0] = (1, 0, 0, 0); m2['p'][0, 1] = (0, 1, 0, 0); m2['w'][0] = (1, 3)
check(np.allclose(sf.cloth_positions(tri, tn, m2)[0], (0.75, 0, 0)), 'two influences are averaged by weight')
# the cut's simulation vertex 0 moved with neck vertex 90 that lands on it: its gap is the suit's own
rc = sf.cloth_check(suit, str(cut_path))
check(rc['over'] == 0 and rc['sections'][0]['simulated'] == 1 and rc['sections'][0]['over_suit_cm_p50_p99_max'][2] < 1e-3,
      'the cut keeps the suit\'s own cloth gap: %s' % rc['sections'])
bad = WORK / 'badcloth'; bad.mkdir()
for ext in ('uasset', 'uexp'): (bad / ('%s.%s' % (SUIT, ext))).write_bytes(cut_path.with_suffix('.' + ext).read_bytes())
bp = sf.Package(str(bad / (SUIT + '.uasset'))); at0 = sf.cloth_meshes(bp)[0][1][0][0]
s0 = np.array(struct.unpack_from('<3f', bp.uexp, at0)); away = s0 - got[90]   # 1 cm further from vertex 90
struct.pack_into('<3f', bp.uexp, at0, *(s0 + away / np.linalg.norm(away)))
(bad / (SUIT + '.uexp')).write_bytes(bytes(bp.uexp))
rb = sf.cloth_check(suit, str(bad / (SUIT + '.uasset')))
check(rb['over'] == 1 and abs(rb['sections'][0]['over_suit_cm_p50_p99_max'][2] - 1.0) < 0.2,
      'a simulation vertex 1 cm off its render vertex is over the limit: %s' % rb['sections'])
check(sf.main(['--cloth', str(bad / (SUIT + '.uasset')), '--suit', suit]) == 1 and sf.main(['--cloth', str(cut_path), '--suit', suit]) == 0,
      '--cloth exits 1 over the limit, 0 within it')

print('FAILED %d' % len(FAILS) if FAILS else 'ALL OK')
sys.exit(1 if FAILS else 0)
