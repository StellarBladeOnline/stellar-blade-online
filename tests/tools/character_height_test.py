#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/height.py on two tiny fake glb files, no game data. The body has a foot vertex 1 cm under the
origin, a hair slot (material MI_Fake_Hair) and a vertex on a hair bone, both higher than the head and both left out.
The face's own bind has the head bone 10 cm lower than the body's: master-posed on the body, its top vertex lands
at 165 cm, so the height is 166 cm (156 cm if the face kept its own bind). The bones stand upright: the head is 5 cm
in front of the feet and the knees are straight.
Run: python3 tests/tools/character_height_test.py"""
import json
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/characters'))
import height  # noqa: E402


def glb(path, bones, prims):
    # bones: [(name, parent index or None, translation)]; prims: [(material, positions, joint per vertex)].
    blob, views, accs = bytearray(), [], []

    def add(arr, ctype, kind, count):
        views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': arr.nbytes})
        blob.extend(arr.tobytes())
        accs.append({'bufferView': len(views) - 1, 'componentType': ctype, 'type': kind, 'count': count})
        return len(accs) - 1

    nodes = [{'name': 'Armature', 'children': [1]}]
    world = []
    for i, (name, parent, t) in enumerate(bones):
        nodes.append({'name': name, 'translation': list(t)})
        if parent is not None: nodes[parent + 1].setdefault('children', []).append(i + 1)
        world.append(np.array(t, dtype=float) + (world[parent] if parent is not None else 0))
    ibm = np.stack([np.linalg.inv(np.block([[np.eye(3), w[:, None]], [np.zeros((1, 3)), np.ones((1, 1))]])).T
                    for w in world]).astype('<f4')
    skin = {'joints': list(range(1, len(bones) + 1)), 'inverseBindMatrices': add(ibm, 5126, 'MAT4', len(bones))}
    mats, primitives = [], []
    for mat, pos, joint in prims:
        mats.append({'name': mat})
        pos = np.array(pos, dtype='<f4'); n = len(pos)
        j = np.zeros((n, 4), dtype='u1'); j[:, 0] = joint
        w = np.zeros((n, 4), dtype='<f4'); w[:, 0] = 1
        primitives.append({'material': len(mats) - 1, 'attributes': {
            'POSITION': add(pos, 5126, 'VEC3', n), 'JOINTS_0': add(j, 5121, 'VEC4', n),
            'WEIGHTS_0': add(w, 5126, 'VEC4', n)}})
    j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': nodes, 'skins': [skin],
         'meshes': [{'primitives': primitives}], 'materials': mats, 'accessors': accs, 'bufferViews': views,
         'buffers': [{'byteLength': len(blob)}]}
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4); blob += b'\0' * (-len(blob) % 4)
    path.write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A)
                     + js + struct.pack('<II', len(blob), 0x004E4942) + blob)


with tempfile.TemporaryDirectory() as d:
    body, face = Path(d) / 'body.glb', Path(d) / 'face.glb'
    # Bones: 0 Root, 1 Head, 2 Ab-Hair-01, 3 L-Thigh, 4 L-Calf, 5 L-Foot, 6 R-Thigh, 7 R-Calf, 8 R-Foot.
    legs = [('Bip001-L-Thigh', 0, (0.1, 0.9, 0)), ('Bip001-L-Calf', 3, (0, -0.45, 0)), ('Bip001-L-Foot', 4, (0, -0.4, 0)),
            ('Bip001-R-Thigh', 0, (-0.1, 0.9, 0)), ('Bip001-R-Calf', 6, (0, -0.45, 0)), ('Bip001-R-Foot', 7, (0, -0.4, 0))]
    glb(body, [('Root', None, (0, 0, 0)), ('Bip001-Head', 0, (0, 1.5, 0.05)), ('Ab-Hair-01', 1, (0, 0.2, 0))] + legs,
        [('MI_Fake_Skin', [(0, -0.01, 0), (0, 1.0, 0), (0, 1.5, 0)], 0),
         ('MI_Fake_Hair', [(0, 2.0, 0), (0, 2.1, 0)], 1),
         ('MI_Fake_Skin2', [(0, 1.9, 0)], 2)])
    # The face's own head bone is at 1.4 m; its top vertex 15 cm above it.
    glb(face, [('Root', None, (0, 0, 0)), ('Bip001-Head', 0, (0, 1.4, 0.05))],
        [('MI_Fake_Head', [(0, 1.55, 0.05), (0, 1.45, 0.1)], 1)])
    r = height.measure(str(body), str(face))
    assert r['height_cm'] == 166 and abs(r['top_cm'] - 165) < 1e-3 and abs(r['bottom_cm'] + 1) < 1e-3, r
    assert r['hair_by_material'] == 2 and r['hair_by_bone'] == 1 and r['vertices'] == 5, r
    assert r['upright'] == {'head_off_cm': 5.0, 'knee_L_deg': 0.0, 'knee_R_deg': 0.0}, r['upright']
    assert height.measure(str(body))['height_cm'] == 151, 'the body alone: its head vertex at 1.5 m'
print('character_height_test ok')
