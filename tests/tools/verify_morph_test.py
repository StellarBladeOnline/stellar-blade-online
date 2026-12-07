#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/verify.py read_sbav and morph_check on a made-up mouth seam written as an SBAVMESH v2 file: two
render vertices at one spot, one with the lip's UV0, one with the mouth interior's UV0, both with a 2 cm jaw_open delta
as in SB's render data. A copy with the delta on both passes. A copy that drops it on the lip vertex fails (the fault of
a face built from eve-extract's glb), as does a copy that moves it to the wrong vertex. A check by position alone could
not see either fault.
Run: python3 -I tests/tools/verify_morph_test.py"""
import importlib.util
import struct
import sys
import tempfile
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('verify', ROOT / 'tools/characters/verify.py')
v = importlib.util.module_from_spec(spec); spec.loader.exec_module(v)
TMP = tempfile.TemporaryDirectory(); WORK = Path(TMP.name)

def name(s): return struct.pack('<H', len(s)) + s.encode()
def sbav(path, P, uv, jaw):
    """an SBAVMESH v2 file: one bone, the vertices, one triangle per vertex pair, one slot, one morph"""
    b = b'SBAVMESH' + struct.pack('<II', 2, 1) + name('Root') + struct.pack('<i', -1) + struct.pack('<10f', 0, 0, 0, 1, 0, 0, 0, 1, 1, 1)
    b += struct.pack('<I', len(P))
    for p, t in zip(P, uv): b += struct.pack('<3f3f2f4H4f', *p, 0, 0, 1, *t, 0, 0, 0, 0, 1, 0, 0, 0)
    I = [0, 1, 2]; b += struct.pack('<I', len(I)) + struct.pack('<%dI' % len(I), *I)
    b += struct.pack('<I', 1) + name('MTL_Head') + struct.pack('<II', 0, 1)
    nz = [(i, d) for i, d in enumerate(jaw) if any(d)]
    b += struct.pack('<I', 1) + name('jaw_open') + struct.pack('<I', len(nz))
    for i, d in nz: b += struct.pack('<I3f3f', i, *d, 0, 0, 0)
    open(path, 'wb').write(b); return v.read_sbav(path)

P = [[8.0, 1.5, 154.0], [8.0, 1.5, 154.0], [9.0, 1.5, 154.0]]   # UE cm: the two at one spot, then a lone vertex
uv = [[0.06, 0.036], [0.56, 0.62], [0.07, 0.04]]
jaw = [[0, -2, 0], [0, -2, 0], [0, -0.5, 0]]
game = sbav(WORK / 'game.sbav', P, uv, jaw)
assert game['P'].shape == (3, 3) and list(game['slot']) == ['MTL_Head'] * 3 and (game['D']['jaw_open'] == jaw).all()
spot = np.array(P, float)

(worst, _), over, tied, lost = v.morph_check(game, sbav(WORK / 'pak.sbav', P, uv, jaw), spot)
assert worst < 1e-6 and over == 0 and lost == 0, (worst, over, lost)
dropped = [[0, 0, 0], jaw[1], jaw[2]]
(worst, where), over, tied, lost = v.morph_check(game, sbav(WORK / 'pak.sbav', P, uv, dropped), spot)
assert abs(worst - 2.0) < 1e-4 and over == 1 and where == ('jaw_open', 0), (worst, over, where)
moved = [[0, 0, 0], [0, -2, 0], [0, -2, 0]]
(worst, where), over, tied, lost = v.morph_check(game, sbav(WORK / 'pak.sbav', P, uv, moved), spot)
assert over == 2, (worst, over, where)
# by position alone the dropped delta hides: the lip vertex finds the interior vertex at its spot with the delta
D = np.array(dropped, float)
assert min(np.linalg.norm(np.array(jaw[k]) - D[1]) for k in (0, 1)) == 0.0
print('verify_morph_test OK')
