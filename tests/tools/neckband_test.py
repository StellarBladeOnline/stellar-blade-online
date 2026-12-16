#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/neckband.py on made-up tubes. The body's skin tube (slot 1, radius 4.88 cm, rings every 0.5 cm up to
140 cm) wears a collar tube (slot 0). The face tube starts on the body's top ring. The target tube (EVE's face) ends
at 136.3 cm, 3.7 cm lower, weighted to Bip001-Neck alone. The neck and head joints sit 2 cm behind the tubes' axis, so
a head turn draws the rings apart when their weights differ. The band must come from the skin only, end on the ring
nearest the target ring (136.5 cm, 7 ring steps) and keep its top ring in place. Both seams must land within 0.01 cm at
rest and in the head turn. Its weights blend from the body's top ring to the target ring's. With the body's own weights
kept the lower seam opens in the head turn. The band keeps the body's tangents as stored, turned with the normal where
it moves. A target ring at the face ring needs no band. A face whose ring is weighted to another bone fails the head turn.
Run: python3 -I tests/tools/neckband_test.py"""
import importlib.util
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.argv = [sys.argv[0]]
spec = importlib.util.spec_from_file_location('neckband', ROOT / 'tools/characters/neckband.py')
nb = importlib.util.module_from_spec(spec); spec.loader.exec_module(nb)

def tube(r, z0, z1, rows, n=44, turn=0.0):
    """A tube of n vertices per ring, rows rings from z0 to z1, open at both ends."""
    a = turn + 2 * np.pi * np.arange(n) / n; zs = np.linspace(z0, z1, rows)
    P = np.array([[r * np.cos(t), r * np.sin(t), z] for z in zs for t in a])
    T = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n] for i in range(rows - 1) for k in range(n)]
    T += [[i * n + k, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(rows - 1) for k in range(n)]
    return P, np.array(T)
JOINTS = [('Root', None, (0, 0, 0)), ('Bip001-Pelvis', 'Root', (0, 0, 95)), ('Bip001-Spine2', 'Bip001-Pelvis', (0, 0, 125)),
          ('Bip001-Neck', 'Bip001-Spine2', (0, -2, 138)), ('Bip001-Head', 'Bip001-Neck', (0, -2, 145))]
def part(P, T, wts, slot=None):
    """wts: one {bone: weight} per vertex."""
    W = {}; loc = {}
    for n, pn, at in JOINTS:
        W[n] = np.eye(4); W[n][:3, 3] = at
        loc[n] = (pn, (np.array(at, float) - (W[pn][:3, 3] if pn else 0), (0, 0, 0, 1), np.ones(3)))
    names = np.array([list(w) + ['Root'] * (3 - len(w)) for w in wts]); w = np.array([list(w.values()) + [0.0] * (3 - len(w)) for w in wts])
    return dict(P=P, T=T, W=W, loc=loc, names=names, w=w, slot=np.ones(len(P), int) if slot is None else slot)
def neck_share(z): return 0.3 + 0.5 * (z - 120.0) / 20.0   # 0.8 at the top ring

SP, ST = tube(4.88, 120.0, 140.0, 41)
CP, CT = tube(6.0, 130.0, 137.0, 8, n=36)
body = part(np.concatenate([SP, CP]), np.concatenate([ST, CT + len(SP)]),
            [{'Bip001-Neck': neck_share(p[2]), 'Bip001-Spine2': 1 - neck_share(p[2])} for p in SP] + [{'Bip001-Spine2': 1.0}] * len(CP),
            np.r_[np.ones(len(SP), int), np.zeros(len(CP), int)])
def face_of(ring_wts):
    P, T = tube(4.88, 140.0, 150.0, 21)
    return part(P, T, [ring_wts if p[2] < 140.0001 else {'Bip001-Head': 1.0} for p in P])
face = face_of({'Bip001-Neck': 0.8, 'Bip001-Spine2': 0.2})
TP, TT = tube(4.88, 136.3, 146.3, 11, turn=0.003)
target = part(TP, TT, [{'Bip001-Neck': 1.0}] * len(TP))

pl = nb.plan(body, face, target)
assert pl['needs'] and not pl['fails'], pl['fails']
assert abs(pl['up'].mean() - 3.7) < 0.01, pl['up'].mean()
assert pl['steps'] == 7 and abs(pl['score'] - 0.2) < 0.01, (pl['steps'], pl['score'])
assert (body['slot'][pl['vs']] == 1).all(), 'the band took a vertex of another slot'
assert pl['refit']['ring'] == 44 and pl['refit']['snap'] < 1.0, pl['refit']
assert pl['top_moved'] == 0.0
assert max(pl['rest']) < 0.01, pl['rest']
assert max(pl['turn']) < 0.01, pl['turn']
assert min(pl['turn_kept'][2:]) > 0.05, pl['turn_kept']   # the body's own weights open the lower seam
# weights: the target ring's at the bottom, the body's top ring's at the top, a blend between
new, names, w = pl['new'], pl['names'], pl['w']
share = lambda v: float(w[v][names[v] == 'Bip001-Neck'].sum())
z = new[:, 2]; bottom, top_, mid = np.isclose(z, 136.3), np.isclose(z, 140.0), np.isclose(z, 138.0)
assert bottom.sum() == 44 and top_.sum() == 44 and mid.sum() == 44, (bottom.sum(), top_.sum(), mid.sum())
assert all(abs(share(v) - 1.0) < 1e-9 for v in np.nonzero(bottom)[0])
assert all(abs(share(v) - 0.8) < 1e-9 for v in np.nonzero(top_)[0])
assert all(0.8 < share(v) < 1.0 for v in np.nonzero(mid)[0])
assert np.allclose(w.sum(1), 1.0)
assert any('band needed' in line for line in nb.report('tube', pl)) and not any('FAIL' in line for line in nb.report('tube', pl))

# tangents: the body's as stored (here 60 degrees from the normal), turned with the normal where the band moves
tg = np.array([[1.0, 0.0, 0.0, 1.0], [0.5, 0.0, np.sqrt(0.75), -1.0]])   # glb axes
R = np.array([[0.0, -1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]])        # 90 degrees about Blender's z
t = nb.band_tangents(tg, {0: R})
assert np.allclose(t[0], [0.0, 1.0, 0.0]) and np.allclose(t[1], [0.5, -np.sqrt(0.75), 0.0]), t   # glb (x, y, z) -> Blender (x, -z, y)

# a target ring at the face ring: no band
TP2, TT2 = tube(4.88, 140.0, 150.0, 21, turn=0.003)
pl2 = nb.plan(body, face, part(TP2, TT2, [{'Bip001-Neck': 1.0}] * len(TP2)))
assert not pl2['needs'] and not pl2['fails'] and 'vs' not in pl2, pl2['fails']

# a face ring weighted to the head alone: the top seam opens in the head turn
pl3 = nb.plan(body, face_of({'Bip001-Head': 1.0}), target)
assert max(pl3['rest']) < 0.01 and pl3['turn'][0] > 0.05, (pl3['rest'], pl3['turn'])
assert any('head turn' in f for f in pl3['fails']), pl3['fails']
print('neckband_test ok')
