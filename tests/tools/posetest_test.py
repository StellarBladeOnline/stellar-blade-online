#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/posetest.py --cut on a figure made here: a skeleton json, EVE's worn body as a glb and a suit as a
cooked package as retoc to-legacy writes one (the layout suitfit_test.py builds), a tube of skin on each arm and leg
bone. The cut mode runs with plain Python: no Blender, no face. A cut equal to its suit passes every pose. A cut whose
left calf has a ring weighted to the right thigh fails the stretch. Vertices on a frill bone EVE's worn body lacks are left
out of every measure. A suit with that fault against a cut with the same
fault passes: the suit's own faults are SB's. A cut whose left forearm sits 0.5 cm off the skeleton's direction fails
the joint error. Run: python3 -I tests/tools/posetest_test.py"""
import json
import math
import os
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

POSETEST = Path(__file__).resolve().parents[2] / 'tools' / 'characters' / 'posetest.py'
TMP = tempfile.TemporaryDirectory(); WORK = Path(TMP.name)
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

# The figure: name, parent, translation (UE cm, Z up, +Y left). Every rotation is the identity.
BONES = [('Root', -1, (0, 0, 0)), ('Bip001', 0, (0, 0, 90)), ('Bip001-Pelvis', 1, (0, 0, 0)), ('Bip001-Spine', 2, (0, 0, 10)),
         ('Bip001-Spine1', 3, (0, 0, 10)), ('Bip001-Spine2', 4, (0, 0, 10)), ('Bip001-Neck', 5, (0, 0, 15)), ('Bip001-Head', 6, (0, 0, 10))]
for side, y in (('L', 1), ('R', -1)):
    at = {}
    for name, parent, t in (('Clavicle', 'Bip001-Neck', (0, 5 * y, -3)), ('UpperArm', 'Clavicle', (0, 10 * y, 0)),
                            ('Forearm', 'UpperArm', (0, 25 * y, 0)), ('Hand', 'Forearm', (0, 25 * y, 0)), ('Finger2', 'Hand', (0, 8 * y, 0)),
                            ('Thigh', 'Bip001-Pelvis', (0, 10 * y, -5)), ('Calf', 'Thigh', (0, 0, -40)), ('Foot', 'Calf', (0, 0, -40)),
                            ('Toe0', 'Foot', (10, 0, -5))):
        p = parent if parent.startswith('Bip001') else 'Bip001-%s-%s' % (side, parent)
        BONES.append(('Bip001-%s-%s' % (side, name), [b[0] for b in BONES].index(p), t))
BONES.append(('Ab-L-Frill', [b[0] for b in BONES].index('Bip001-L-UpperArm'), (0, 5, 4)))   # a suit-only bone: not on EVE's worn body
NAMES = [b[0] for b in BONES]

def world(bones):
    out = []
    for _, p, t in bones: out.append(np.array(t, float) + (out[p] if p >= 0 else 0))
    return out

def figure():
    """Tubes of radius 3 along each upper arm, forearm, thigh and calf: 5 rings of 8, each on the tube's bone."""
    W, pos, bone, tris = world(BONES), [], [], []
    for side in 'LR':
        for a, b in (('UpperArm', 'Forearm'), ('Forearm', 'Hand'), ('Thigh', 'Calf'), ('Calf', 'Foot')) + ((('Frill', 'Forearm'),) if side == 'L' else ()):
            i, j = (NAMES.index('Ab-L-Frill') if a == 'Frill' else NAMES.index('Bip001-%s-%s' % (side, a))), NAMES.index('Bip001-%s-%s' % (side, b))
            d = (W[j] - W[i]) / np.linalg.norm(W[j] - W[i]); u = np.cross(d, (1, 0, 0) if abs(d[0]) < .9 else (0, 1, 0))
            u /= np.linalg.norm(u); v = np.cross(d, u); first = len(pos)
            for t in (0.1, 0.3, 0.5, 0.7, 0.9):
                for k in range(8):
                    an = 2 * math.pi * k / 8; pos.append(W[i] + t * (W[j] - W[i]) + 3 * (math.cos(an) * u + math.sin(an) * v)); bone.append(i)
            for r in range(4):
                for k in range(8):
                    q = [first + 8 * r + k, first + 8 * r + (k + 1) % 8, first + 8 * (r + 1) + (k + 1) % 8, first + 8 * (r + 1) + k]
                    tris += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    return np.array(pos), np.array(bone), np.array(tris)

def fstr(s): return struct.pack('<i', len(s) + 1) + s.encode() + b'\0'

def package(path, bones, pos, bone, tris):
    """A cooked SkeletalMesh package with one LOD and one section, as retoc to-legacy writes it (suitfit_test.py's
    layout without morph, clothing or material imports)."""
    asset = os.path.basename(path)[:-7]; pkgname = '/Game/Test/' + asset
    names = ['/Script/CoreUObject', 'Package', 'Class', '/Script/Engine', 'SkeletalMesh', 'None', pkgname, asset] + [b[0] for b in bones]
    n = names.index; nv = len(pos)
    m = bytearray(b'\x05' * 8) + b'\x01\x00' + struct.pack('<7f', 0, 0, 90, 60, 60, 90, 120)
    m += struct.pack('<i', 1) + struct.pack('<iiii', 0, n('None'), 0, 0) + struct.pack('<ii4f', 1, 0, 1, 1, 1, 1)
    m += struct.pack('<i', len(bones)) + b''.join(struct.pack('<iii', n(b[0]), 0, b[1]) for b in bones)
    m += struct.pack('<i', len(bones)) + b''.join(struct.pack('<10f', 0, 0, 0, 1, *b[2], 1, 1, 1) for b in bones)
    m += struct.pack('<i', len(bones)) + b''.join(struct.pack('<iii', n(b[0]), 0, i) for i, b in enumerate(bones))
    m += struct.pack('<i', 1) + struct.pack('<i', 1)
    m += b'\x01\x00' + struct.pack('<ii', 0, 1) + struct.pack('<i', len(bones)) + struct.pack('<%dH' % len(bones), *range(len(bones)))
    m += struct.pack('<i', 1) + b'\x01\x01' + struct.pack('<HIIiBiI', 0, 0, len(tris), 0, 1, 1, 0) + struct.pack('<i', 0)
    m += struct.pack('<i', len(bones)) + struct.pack('<%dH' % len(bones), *range(len(bones)))
    m += struct.pack('<iih', nv, 4, -1) + b'\0' * 16 + struct.pack('<i', -1) + struct.pack('<i', 0)
    m += struct.pack('<i', len(bones)) + struct.pack('<%dH' % len(bones), *range(len(bones)))
    s = bytearray(b'\x01\x00' + b'\x02' + struct.pack('<ii', 2, tris.size) + tris.astype('<u2').tobytes())
    s += struct.pack('<IIii', 12, nv, 12, nv) + pos.astype('<f4').tobytes()
    t8 = np.zeros((nv, 2, 4), np.int8); t8[:, 0, 0] = 127; t8[:, 1, 2] = 127; t8[:, 1, 3] = 127
    s += b'\x01\x00' + struct.pack('<IIii', 1, nv, 0, 0) + struct.pack('<ii', 8, nv) + t8.tobytes()
    s += struct.pack('<ii', 4, nv) + b'\0' * 4 * nv
    w = np.zeros((nv, 8), np.uint8); w[:, 0] = bone; w[:, 4] = 255
    s += b'\x01\x00' + struct.pack('<iIIIi', 0, 4, 4 * nv, nv, 0) + struct.pack('<ii', 1, 8 * nv) + w.tobytes()
    s += b'\x01\x00' + struct.pack('<I', 0) + struct.pack('<ii', 4, 0)
    m += struct.pack('<I', len(s)) + s + b'\x01\x01' + b'\0' * 8
    uexp = bytes(m) + b'\xc1\x83\x2a\x9e'
    imps = [(n('/Script/CoreUObject'), n('Package'), 0, n('/Script/Engine')), (n('/Script/CoreUObject'), n('Class'), -1, n('SkeletalMesh'))]
    namebytes = b''.join(fstr(x) + b'\0' * 4 for x in names)
    head = bytearray(struct.pack('<Iiiiii', 0x9E2A83C1, -7, 0, 0, 0, 0)); total_at = len(head); head += struct.pack('<i', 0)
    head += fstr(pkgname) + struct.pack('<I', 0x80002000); names_at = len(head); head += struct.pack('<ii', 0, 0)
    fields = len(head); head += b'\0' * 4 * 11 + b'\0' * 16 + struct.pack('<iii', 1, 0, 0)
    head += (struct.pack('<HHHI', 0, 0, 0, 0) + struct.pack('<i', 0)) * 2 + struct.pack('<IiIi', 0, 0, 0, 0)
    tail_at = len(head); head += struct.pack('<iqiiii', 0, 0, 0, 0, 0, 0)
    noff = len(head); ioff = noff + len(namebytes); eoff = ioff + 28 * len(imps); doff = eoff + 104; aoff = doff + 4; total = aoff + 4
    struct.pack_into('<i', head, total_at, total); struct.pack_into('<ii', head, names_at, len(names), noff)
    struct.pack_into('<iiiiiii', head, fields, 0, 0, 1, eoff, len(imps), ioff, doff)
    struct.pack_into('<ii', head, fields + 4 * 11 + 16 + 4, 1, len(names))
    struct.pack_into('<iq', head, tail_at, aoff, total + len(uexp) - 4)
    struct.pack_into('<i', head, tail_at + 24, total)
    e = bytearray(104); struct.pack_into('<iiiiii', e, 0, -2, 0, 0, 0, n(asset), 0); struct.pack_into('<qq', e, 28, len(m), total)
    data = bytes(head) + namebytes + b''.join(struct.pack('<iiiiiii', a, 0, b, 0, c, d, 0) for a, b, c, d in imps) + bytes(e)
    data += b'\0' * 8
    assert len(data) == total
    open(path, 'wb').write(data); open(path[:-6] + 'uexp', 'wb').write(uexp)
    return path

def skeleton(path):
    info = [{'Name': b[0], 'ParentIndex': b[1]} for b in BONES]
    pose = [{'Rotation': {'X': 0, 'Y': 0, 'Z': 0, 'W': 1}, 'Translation': dict(zip('XYZ', b[2])), 'Scale3D': {'X': 1, 'Y': 1, 'Z': 1}} for b in BONES]
    tree = [{'TranslationRetargetingMode': 'EBoneTranslationRetargetingMode::Animation'} for _ in BONES]
    json.dump([{'Type': 'Skeleton', 'ReferenceSkeleton': {'FinalRefBoneInfo': info, 'FinalRefBonePose': pose}, 'Properties': {'BoneTree': tree}}],
              open(path, 'w'))
    return path

def glb(path):
    """EVE's worn body: the figure's joints (glTF axes: x, z, y in metres) and one triangle on the pelvis."""
    body = BONES[:-1]   # without the suit-only frill
    nodes = [{'name': b[0], 'translation': [b[2][0] / 100, b[2][2] / 100, b[2][1] / 100], 'rotation': [0, 0, 0, -1]} for b in body]
    for i, b in enumerate(body):
        if b[1] >= 0: nodes[b[1]].setdefault('children', []).append(i)
    pos = np.array([(0, 0.9, 0), (0.05, 0.9, 0), (0, 0.95, 0)], '<f4'); jo = np.full((3, 4), 2, 'u1'); wt = np.tile(np.array([1, 0, 0, 0], '<f4'), (3, 1))
    idx = np.array([0, 1, 2], '<u2'); blob = pos.tobytes() + jo.tobytes() + wt.tobytes() + idx.tobytes() + b'\0\0'
    views, off = [], 0
    for size in (36, 12, 48, 6):
        views.append({'buffer': 0, 'byteOffset': off, 'byteLength': size}); off += size
    j = {'asset': {'version': '2.0'}, 'nodes': nodes, 'skins': [{'joints': list(range(len(body)))}], 'buffers': [{'byteLength': len(blob)}],
         'bufferViews': views, 'accessors': [{'bufferView': 0, 'componentType': 5126, 'count': 3, 'type': 'VEC3'},
                                             {'bufferView': 1, 'componentType': 5121, 'count': 3, 'type': 'VEC4'},
                                             {'bufferView': 2, 'componentType': 5126, 'count': 3, 'type': 'VEC4'},
                                             {'bufferView': 3, 'componentType': 5123, 'count': 3, 'type': 'SCALAR'}],
         'meshes': [{'primitives': [{'attributes': {'POSITION': 0, 'JOINTS_0': 1, 'WEIGHTS_0': 2}, 'indices': 3}]}]}
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
    open(path, 'wb').write(b'glTF' + struct.pack('<II', 2, 28 + len(js) + len(blob)) + struct.pack('<I', len(js)) + b'JSON' + js
                           + struct.pack('<I', len(blob)) + b'BIN\0' + blob)
    return path

def run(cut, suit, what):
    out = WORK / (what + '.txt')
    r = subprocess.run([sys.executable, '-I', str(POSETEST), '--', '--cut', cut, '--suit', suit, '--eve-skeleton', SKEL, '--eve-body', GLB,
                        '--out', str(out)], capture_output=True, text=True)
    text = out.read_text() if out.exists() else r.stdout + r.stderr
    return r.returncode, text

SKEL, GLB = skeleton(str(WORK / 'skeleton.json')), glb(str(WORK / 'body.glb'))
pos, bone, tris = figure()
suit = package(str(WORK / 'CH_P_EVE_77.uasset'), BONES, pos, bone, tris)
same = package(str(WORK / 'Cut_Same.uasset'), BONES, pos, bone, tris)
rc, text = run(same, suit, 'same')
last = text.strip().splitlines()[-1] if text.strip() else text
check(rc == 0 and last == 'POSETEST OK', 'a cut equal to its suit passes every pose with plain Python: rc %d, %s' % (rc, last))
check('arms raised overhead' in text and 'running stride' in text and 'neck seam' not in text and 'suit p99' in text,
      'it takes the pose set with the suit in EVE\'s place and no neck seam')

calf = NAMES.index('Bip001-L-Calf'); ring = np.nonzero(bone == calf)[0][16:24]   # the calf's middle ring
wrong = bone.copy(); wrong[ring] = NAMES.index('Bip001-R-Thigh')
cut_bad = package(str(WORK / 'Cut_Bad.uasset'), BONES, pos, wrong, tris)
rc, text = run(cut_bad, suit, 'bad')
check(rc == 1 and 'stretch' in text.splitlines()[-1], 'a calf ring on the other thigh fails the stretch: %s' % text.splitlines()[-1][:160])
suit_bad = package(str(WORK / 'Suit_Bad.uasset'), BONES, pos, wrong, tris)
rc, text = run(cut_bad, suit_bad, 'suitbad')
check(rc == 0, 'the same fault on the suit and the cut passes: the suit\'s own faults are SB\'s (rc %d)' % rc)

moved = [b if b[0] != 'Bip001-L-Forearm' else (b[0], b[1], (0.5, 25, 0)) for b in BONES]
frill = bone.copy(); ring = np.nonzero(bone == NAMES.index('Ab-L-Frill'))[0]; frill[ring[(np.arange(len(ring)) // 8) % 2 == 1]] = NAMES.index('Bip001-R-Thigh')
rc, text = run(package(str(WORK / 'Cut_Frill.uasset'), BONES, pos, frill, tris), suit, 'frill')
check(rc == 0 and 'left out: 40 of %d vertices' % len(pos) in text, 'vertices on a bone EVE\'s worn body lacks are left out: rc %d, %s' % (rc, text.splitlines()[1]))
cut_joint = package(str(WORK / 'Cut_Joint.uasset'), moved, pos, bone, tris)
rc, text = run(cut_joint, suit, 'joint')
check(rc == 1 and 'joint error Bip001-L-Forearm' in text.splitlines()[-1],
      'a forearm 0.5 cm off the skeleton\'s direction fails the joint error: %s' % text.splitlines()[-1][:160])

print('FAILED %d' % len(FAILS) if FAILS else 'ALL OK')
sys.exit(1 if FAILS else 0)
