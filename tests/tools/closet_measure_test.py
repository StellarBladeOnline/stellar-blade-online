#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/measure.py helpers on synthetic data: the glb reader (interleaved buffers), the frame, the cuts and the
bounded key fit. Needs numpy (run with a Python that has it)."""
import json
import math
import os
import struct
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from measure import (box_lsq, canonical, hull, measure, perimeter, read_glb, segment_lengths,  # noqa: E402
                     solve_mix)

# hull and perimeter: a unit square with points inside
sq = np.array([[0, 0], [1, 0], [1, 1], [0, 1], [0.5, 0.5], [0.2, 0.7]], float)
assert len(hull(sq)) == 4
assert abs(perimeter(hull(sq)) - 4.0) < 1e-9

# box_lsq keeps every value in its range
a = np.eye(2)
x = box_lsq(a, np.array([2.0, -1.0]), np.zeros(2), np.ones(2))
assert np.allclose(x, [1.0, 0.0]), x

# solve_mix: two landmarks, two keys; a landmark without a target does not count
base = [1.0, 1.0, 5.0]
per_key = [[1.5, 1.0, 9.0], [1.0, 2.0, 9.0]]  # key 0 adds 0.5 to landmark 0, key 1 adds 1 to landmark 1
x = solve_mix(base, per_key, [1.25, 1.5, None], [0, 0], [1, 1])
assert np.allclose(x, [0.5, 0.5]), x
x = solve_mix(base, per_key, [1.25, 1.5, 5.0], [0, 0], [1, 1])  # landmark 2 pulls both keys down
assert x[0] < 0.5 and x[1] < 0.5, x


# a stick body: one ring of vertices round each bone segment, every vertex on its segment's bone
def body(radius, leg):
    names = ["Root", "Bip001", "Bip001-Pelvis", "Bip001-Spine", "Bip001-Spine1", "Bip001-Spine2", "Bip001-Neck",
             "Bip001-Head", "Bip001-L-Thigh", "Bip001-L-Calf", "Bip001-L-Foot", "Bip001-L-Toe0",
             "Bip001-R-Thigh", "Bip001-R-Calf", "Bip001-R-Foot", "Bip001-R-Toe0",
             "Bip001-L-UpperArm", "Bip001-L-Forearm", "Bip001-R-UpperArm", "Bip001-R-Forearm"]
    parent = [-1, 0, 1, 2, 3, 4, 5, 6, 3, 8, 9, 10, 3, 12, 13, 14, 6, 16, 6, 18]
    h = 0.1 + 2 * leg
    heads = np.array([[0, 0, 0], [0, 0, h], [0, 0, h], [0, 0, h + 0.1], [0, 0, h + 0.2], [0, 0, h + 0.3],
                      [0, 0, h + 0.45], [0, 0, h + 0.55],
                      [0, 0.09, h], [0, 0.1, h - leg], [0, 0.1, 0.1], [0.1, 0.1, 0.02],
                      [0, -0.09, h], [0, -0.1, h - leg], [0, -0.1, 0.1], [0.1, -0.1, 0.02],
                      [0, 0.15, h + 0.42], [0, 0.4, h + 0.42], [0, -0.15, h + 0.42], [0, -0.4, h + 0.42]], float)
    pos, dom, tris = [], [], []
    n = 32
    for b, top, r in ((3, h + 0.35, radius), (9, h - 0.02, 0.08), (13, h - 0.02, 0.08)):  # torso tube, two thigh tubes
        c = heads[b] if b != 3 else np.array([0, 0, h - 0.05])
        bottom = c[2] if b == 3 else heads[b][2]
        for z in np.linspace(bottom, top, 12):
            start = len(pos)
            for k in range(n):
                t = 2 * math.pi * k / n
                pos.append([c[0] + r * math.cos(t), c[1] + r * math.sin(t), z])
                dom.append(b if b != 3 else 3)
            if z != bottom:
                for k in range(n):
                    p0, p1 = start - n + k, start - n + (k + 1) % n
                    q0, q1 = start + k, start + (k + 1) % n
                    tris += [[p0, p1, q1], [p0, q1, q0]]
    return names, parent, heads, np.array(pos, float), np.array(dom), np.array(tris)


names, parent, heads, pos, dom, tris = body(0.12, 0.4)
waist, cov = measure(pos, tris, names, parent, dom, heads, "waist")
assert abs(waist - 2 * math.pi * 0.12) < 0.003 and cov == 1.0, (waist, cov)
thigh, cov = measure(pos, tris, names, parent, dom, heads, "thigh")
assert abs(thigh - 2 * math.pi * 0.08) < 0.003 and cov == 1.0, (thigh, cov)
# half a tube (a suit opening) covers half the sectors: it does not count as skin all the way round
half = tris[(pos[tris][:, :, 0] >= -1e-9).all(1)]
_, cov = measure(pos, half, names, parent, dom, heads, "waist")
assert cov < 1.0, cov
lengths = segment_lengths(names, parent, heads)
assert abs(lengths["Bip001-L-Calf"] - math.dist(heads[9], heads[8])) < 1e-12 and "Root" not in lengths

# canonical: a body facing -Y (the glb exports) turns to face +X with its left at +Y
turn = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]], float)  # +X to -Y
cp, ch = canonical(pos @ turn.T, heads @ turn.T, names)
assert np.allclose(ch, heads, atol=1e-9)
assert np.allclose(cp, pos, atol=1e-9)


# read_glb: one interleaved vertex buffer (byteStride), joints as u8 and normalized u8 weights
def write_glb(path):
    co = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0]], np.float32)
    vb = b"".join(c.tobytes() + bytes([1, 0, 0, 0]) + bytes([0, 255, 0, 0]) for c in co)  # stride 20
    ib = np.array([0, 1, 2], np.uint16).tobytes() + b"\0\0"
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
         "nodes": [{"name": "Root", "children": [1]}, {"name": "Bip001", "translation": [0, 1, 0]}],
         "skins": [{"joints": [0, 1]}],
         "materials": [{"name": "Skin"}],
         "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "JOINTS_0": 1, "WEIGHTS_0": 2}, "indices": 3,
                                     "material": 0}]}],
         "buffers": [{"byteLength": len(vb) + len(ib)}],
         "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(vb), "byteStride": 20},
                         {"buffer": 0, "byteOffset": len(vb), "byteLength": len(ib)}],
         "accessors": [{"bufferView": 0, "byteOffset": 0, "componentType": 5126, "count": 3, "type": "VEC3"},
                       {"bufferView": 0, "byteOffset": 12, "componentType": 5121, "count": 3, "type": "VEC4"},
                       {"bufferView": 0, "byteOffset": 16, "componentType": 5121, "count": 3, "type": "VEC4",
                        "normalized": True},
                       {"bufferView": 1, "byteOffset": 0, "componentType": 5123, "count": 3, "type": "SCALAR"}]}
    js = json.dumps(j).encode()
    js += b" " * (-len(js) % 4)
    blob = vb + ib
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


with tempfile.TemporaryDirectory() as d:
    write_glb(os.path.join(d, "t.glb"))
    g = read_glb(os.path.join(d, "t.glb"))
assert g["names"] == ["Root", "Bip001"] and g["parent"] == [-1, 0]
assert np.allclose(g["heads"][1], [0, 0, 1])  # glTF +Y up is Blender +Z
assert np.allclose(g["pos"], [[0, 0, 0], [1, 0, 0], [0, 0, 1]])
assert list(g["dom"]) == [0, 0, 0]  # the weight 255 sits on the second joint slot, which names bone 0
assert g["tris"]["Skin"].tolist() == [[0, 1, 2]]
print("closet_measure_test ok")
