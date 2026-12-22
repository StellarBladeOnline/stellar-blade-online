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

# --turn: a band tube (8 rings, 136.3 to 140 cm) with a UV seam at angle 0 (one column twice, u 0 and 1), radial normals,
# tangents around the neck, a normal map that tilts the shading 11.5 degrees off the normal. Each lower ring spot gets a
# target 10 to 40 degrees off the band's shading normal there. The ring's shading normals as Unreal stores them (int8)
# meet the targets within 0.5 degree, closer than plain rounding of the turned frames (median). The upper ring's
# frames, the places, UVs and binormal signs stay as they were.
S_ = nb.S
n, rows = 44, 8; a = 2 * np.pi * np.arange(n + 1) / n; zs = np.linspace(136.3, 140.0, rows)
BP = np.array([[4.88 * np.cos(t), 4.88 * np.sin(t), z] for z in zs for t in a])
BF = np.array([f for i in range(rows - 1) for k in range(n) for f in ([i * (n + 1) + k, i * (n + 1) + k + 1, (i + 1) * (n + 1) + k + 1],
                                                                        [i * (n + 1) + k, (i + 1) * (n + 1) + k + 1, (i + 1) * (n + 1) + k])])
BN = np.array([[np.cos(t), np.sin(t), 0.0] for z in zs for t in a]); BT = np.array([[-np.sin(t), np.cos(t), 0.0] for z in zs for t in a])
Bw = np.ones(len(BP)); Buv = np.array([[k / n, i / (rows - 1)] for i in range(rows) for k in range(n + 1)])
img = np.zeros((4, 4, 4), np.float32); img[..., 0] = 0.6; img[..., 1] = 0.5; img[..., 3] = 1.0
wid, low, up = nb.rings(BP, BF)
assert low.sum() == n + 1 and up.sum() == n + 1 and len(np.unique(wid[low])) == n, (low.sum(), up.sum())
sh0 = S_.shading(BN, BT, Bw, Buv, img)
tgt = {}
for j in np.nonzero(low)[0]:
    th = np.radians(10 + 30 * (1 + np.cos(a[j % (n + 1)])) / 2); ax = BT[j]   # tilt about the tangent
    tgt[wid[j]] = S_.rotate(sh0[j][None], (ax * th)[None])[0]
keep = [x.copy() for x in (BP, BF, BN, BT, Bw, Buv)]
N2, T2, deg, info = nb.turn(BP, BF, BN, BT, Bw, Buv, img, tgt)
for x, y in zip(keep, (BP, BF, BN, BT, Bw, Buv)): assert np.array_equal(x, y), 'turn() changed its input'
L = np.nonzero(low)[0]; want = np.array([tgt[wid[j]] for j in L])
stored = S_.angle(S_.shading(S_.q8(N2[L]), S_.q8(T2[L]), Bw[L], Buv[L], img), want)
assert stored.max() < 0.5, ('ring targets missed as stored', stored.max())
assert abs(info['ring_stored_max'] - stored.max()) < 1e-9 and info['ring_rounded_max'] >= stored.max() and info['ring_rounded_p50'] > info['ring_stored_p50'], info
assert np.array_equal(N2[up], BN[up]) and np.array_equal(T2[up], BT[up]), 'the upper ring frames moved'
assert abs(deg[L].max() - 40) < 1 and abs(deg[L].min() - 10) < 1, (deg[L].min(), deg[L].max())
mid = np.isclose(BP[:, 2], zs[3]) & np.isclose(BP[:, 0], 4.88)   # angle 0: the ring turns 40 degrees there
assert 0 < deg[mid].max() < 40 - 1, deg[mid]
seam = L[np.isclose(BP[L, 0], 4.88) & np.isclose(BP[L, 1], 0)]
assert len(seam) == 2 and S_.angle(S_.shading(S_.q8(N2[seam]), S_.q8(T2[seam]), Bw[seam], Buv[seam], img), want[np.isin(L, seam)]).max() < 0.5
# the targets: per spot the mean of the members' shading normals over their pairs there; a suit outside them is left out
pairs = {'A': (np.array([0, 1]), np.array([[1.0, 0, 0], [0, 1.0, 0]])), 'B': (np.array([0]), np.array([[0, 0, 1.0]])), 'C': (np.array([1]), np.array([[0, 0, 1.0]]))}
t = nb.spot_targets(pairs, {'A', 'B'}, np.array([5, 7]))
assert set(t) == {5, 7} and np.allclose(t[5], S_.unit(np.array([1.0, 0, 1.0]))) and np.allclose(t[7], [0, 1.0, 0]), t
# the build writes the turn file's frames on its own vertices: matched by place and UV0, its normal before the turn
# equal to the band's (within 0.05 degree), every turn vertex on some band vertex; any other band fails
o = np.random.default_rng(3).permutation(len(BP))
fN, fT, fails = nb.turned_frames(BP[o], Buv[o], BN[o], dict(P=BP, uv=Buv, N0=BN, N=N2, T=T2))
assert not fails and np.array_equal(fN, N2[o]) and np.array_equal(fT, T2[o]), fails[:3]
bent = BN.copy(); bent[5] = S_.rotate(bent[5][None], np.array([[0, 0, np.radians(1.0)]]))[0]
assert nb.turned_frames(BP, Buv, bent, dict(P=BP, uv=Buv, N0=BN, N=N2, T=T2))[2], 'a band whose normal differs is not refused'
assert nb.turned_frames(BP[1:], Buv[1:], BN[1:], dict(P=BP, uv=Buv, N0=BN, N=N2, T=T2))[2], 'a turn vertex left over is not refused'
# a vertex the FBX holds twice (its corners' normals 1e-5 apart): both copies meet the one band vertex
two = dict(P=np.r_[BP, BP[:1]], uv=np.r_[Buv, Buv[:1]], N0=np.r_[BN, S_.unit(BN[:1] + 1e-5)], N=np.r_[N2, N2[:1]], T=np.r_[T2, T2[:1]])
assert not nb.turned_frames(BP, Buv, BN, two)[2], 'a vertex held twice is refused'
print('neckband_test ok')
