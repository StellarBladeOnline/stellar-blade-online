#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/neckfit.py on made-up tubes: a face tube of radius 4.7 cm whose open bottom ring sits 0.1 cm above
a body tube of radius 4.88 cm. A target tube sits on the body's ring. The face's neck bone is 0.06 cm off the body's,
as Scarlet's is, so the face lands 0.06 cm lower than its bind. After the refit the face ring lands on the body ring
(gap under 0.01 cm both ways), no vertex past the band moves, the band fades out and a vertex in the band moves less
than the ring. render_source pairs each glb vertex with the render vertex at its spot and UV0.
Run: python3 -I tests/tools/neckfit_test.py"""
import importlib.util
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('neckfit', ROOT / 'tools/characters/neckfit.py')
nf = importlib.util.module_from_spec(spec); sys.argv = [sys.argv[0]]; spec.loader.exec_module(nf)

def tube(r, z0, z1, rows, n=44, turn=0.0):
    """A tube of n vertices per ring, rows rings from z0 to z1, open at both ends; vertex 0 of each ring at angle turn."""
    a = turn + 2 * np.pi * np.arange(n) / n; zs = np.linspace(z0, z1, rows)
    P = np.array([[r * np.cos(t), r * np.sin(t), z] for z in zs for t in a])
    T = []
    for i in range(rows - 1):
        for k in range(n):
            p, q = i * n + k, i * n + (k + 1) % n
            T += [[p, q, q + n], [p, q + n, p + n]]
    return P, np.array(T)
def part(P, T, neck):
    W = {'Root': np.eye(4), 'Bip001-Neck': neck}
    loc = {'Root': (None, None), 'Bip001-Neck': ('Root', None)}
    names = np.array([['Bip001-Neck']] * len(P)); w = np.ones((len(P), 1))
    return dict(P=P, T=T, W=W, loc=loc, names=names, w=w)

shift = np.eye(4); shift[2, 3] = 0.06   # the face's neck sits 0.06 cm higher in its bind than the body's
body = part(*tube(4.88, 130.0, 150.0, 6), np.eye(4))
target = part(*tube(4.88, 150.0, 160.0, 6, turn=0.003), np.eye(4))
FP, FT = tube(4.7, 150.16, 165.16, 31, turn=0.01)   # its bottom ring lands at 150.10
face = part(FP, FT, shift)

before = nf.gaps(face, face['P'], body)
assert before['face_to_body'].min() > 0.15, before['face_to_body'].min()
new, moved, dist, onring, st = nf.refit(face, target, body, 2.0)
after = nf.gaps(face, new, body)
assert after['face_to_body'].max() < 0.01 and after['body_to_face'].max() < 0.01, (after['face_to_body'].max(), after['body_to_face'].max())
assert st['ring'] == 44 and st['snap'] is not None and st['snap'] < 1.0, st
assert onring.sum() == 44 and moved.sum() > onring.sum(), (onring.sum(), moved.sum())
assert np.abs(new[~moved] - face['P'][~moved]).max() == 0.0, 'a vertex past the band moved'
assert (dist[moved & ~onring] < 2.0).all(), 'a moved vertex lies past the band'
ring_move = np.linalg.norm(new[onring] - face['P'][onring], axis=1).min()
band_move = np.linalg.norm(new[moved & ~onring] - face['P'][moved & ~onring], axis=1)
assert band_move.max() < ring_move, (band_move.max(), ring_move)
# without the landing the ring would sit 0.06 cm off: the bind of a ring vertex is the target taken back through it
assert abs(new[onring][:, 2].mean() - 150.06) < 1e-6, new[onring][:, 2].mean()
# render_source: each glb vertex finds the render vertex at its spot with its UV0, then the nearest normal
R = dict(P=np.array([[0, 0, 0], [0, 0, 0], [1, 0, 0]], float), UV=np.array([[0.5, 0.5], [0.1, 0.1], [0.1, 0.1]]),
         N=np.array([[0, 0, 1], [0, 0, 1], [0, 0, 1]], float))
src = nf.render_source(np.array([[0, 0, 0], [0, 0, 0], [1, 0, 0.5]], float), np.array([[0.1, 0.1], [0.5, 0.5], [0.1, 0.1]]),
                       np.array([[0, 0, 1]] * 3, float), R)
assert list(src) == [1, 0, -1], src
print('neckfit_test ok')
