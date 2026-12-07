#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/verify.py morph_twins on a made-up mouth seam: two vertices at one spot, one with the lip's UV0 and
no delta, one with the mouth interior's UV0 and a 2 cm jaw_open delta. A copy that keeps them passes. A copy that swaps
the deltas between the twins fails, as on Scarlet's first cook. A check by position alone could not see that swap.
Run: python3 -I tests/tools/verify_morph_test.py"""
import importlib.util
import struct
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('verify', ROOT / 'tools/characters/verify.py')
v = importlib.util.module_from_spec(spec); spec.loader.exec_module(v)

def glb(P, uv0, N, T, jaw):
    """A one-primitive glb tuple (json, bytes, base) with dense attributes and one morph target."""
    arrays = {'POSITION': P, 'TEXCOORD_0': uv0, 'NORMAL': N, 'TANGENT': T, 'jaw_open': jaw}
    j = {'accessors': [], 'bufferViews': [], 'materials': [{'name': 'MI_Head'}],
         'meshes': [{'extras': {'targetNames': ['jaw_open']}, 'primitives': [{'attributes': {}, 'targets': [{}], 'material': 0}]}]}
    b = b''
    for name, a in arrays.items():
        a = np.asarray(a, '<f4'); j['bufferViews'].append({'byteOffset': len(b)}); b += a.tobytes()
        j['accessors'].append({'bufferView': len(j['bufferViews']) - 1, 'componentType': 5126, 'count': len(a),
                               'type': {2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[a.shape[1]]})
        pr = j['meshes'][0]['primitives'][0]
        if name == 'jaw_open': pr['targets'][0]['POSITION'] = len(j['accessors']) - 1
        else: pr['attributes'][name] = len(j['accessors']) - 1
    return j, b, 0

P = [[0.08, 0.015, 1.54], [0.08, 0.015, 1.54], [0.09, 0.015, 1.54]]   # glb metres: the twins, then a lone vertex
uv0 = [[0.06, 0.036], [0.56, 0.62], [0.07, 0.04]]
N = [[0, 0, 1]] * 3
T = [[1, 0, 0, 1]] * 3
jaw = [[0, 0, 0], [0, -0.02, 0], [0, -0.005, 0]]
game = glb(P, uv0, N, T, jaw)
sp = np.array(P, float)

(worst, _), over, tied, lost = v.morph_twins(game, glb(P, uv0, N, T, jaw), sp)
assert worst < 1e-6 and over == 0 and lost == 0, (worst, over, lost)
(worst, where), over, tied, lost = v.morph_twins(game, glb(P, uv0, N, T, [jaw[1], jaw[0], jaw[2]]), sp)
assert abs(worst - 2.0) < 1e-4 and over == 2 and where[0] == 'jaw_open', (worst, over, where)
# the same swap seen by position alone: each vertex finds a twin with its delta, so nothing looks wrong
Pd = np.array(jaw, float); swapped = Pd[[1, 0, 2]]
best = max(min(np.linalg.norm(Pd[k] - swapped[i]) for k in range(3) if np.allclose(sp[k], sp[i])) for i in range(3))
assert best == 0.0
print('verify_morph_test OK')
