#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# Measures a character's standing height from the eve-extract glb exports of her body and face (export mode), in the
# bind pose of the body: the top of the head above the lowest foot vertex, in cm. The face is master-posed on the body
# as Mesh_Face is in game: each face vertex is skinned with the body's bone of the same name (else the face's own).
# Hair is left out: every primitive whose material name holds "hair" and every vertex with more than half its weight
# on a bone whose name holds "hair" or "ponytail". glTF is Y up in metres, so the height is the span of Y times 100.
# Prints one JSON line: height_cm, the top and bottom in cm, the vertices left out and the upright check (the head
# over the feet and each knee's bend, read from the body's bones).
#   python3 -I tools/characters/height.py --body <body.glb> [--face <face.glb>]
import sys, json, struct
import numpy as np

HAIR_BONES = ('hair', 'ponytail')

def read_glb(path):
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]
    return json.loads(b[20:20 + n]), b, 20 + n + 8

def accessor(g, i):
    j, b, base = g; a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    comps = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    dt = np.dtype({5126: '<f4', 5121: 'u1', 5123: '<u2'}[a['componentType']])
    arr = np.ndarray((a['count'], comps), dt, b, base + bv.get('byteOffset', 0) + a.get('byteOffset', 0),
                     (bv.get('byteStride') or comps * dt.itemsize, dt.itemsize))
    if a.get('normalized'): arr = arr / float(np.iinfo(dt).max)
    return arr.astype(np.float64)

def qmat(x, y, z, w):
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])

def node_worlds(j):
    # The world matrix (glTF space) of every node, from the scene roots down.
    W = {}
    def walk(k, parent):
        nd = j['nodes'][k]
        if 'matrix' in nd: L = np.array(nd['matrix'], dtype=float).reshape(4, 4).T
        else:
            L = np.eye(4); L[:3, :3] = qmat(*nd.get('rotation', [0, 0, 0, 1])) @ np.diag(nd.get('scale', [1, 1, 1]))
            L[:3, 3] = nd.get('translation', [0, 0, 0])
        W[k] = parent @ L
        for c in nd.get('children', []): walk(c, W[k])
    kids = {c for nd in j['nodes'] for c in nd.get('children', [])}
    for k in range(len(j['nodes'])):
        if k not in kids: walk(k, np.eye(4))
    return W

def bones(g):
    # {bone name: world matrix} of the skin's joints, and the joint names in skin order.
    j = g[0]; W = node_worlds(j); joints = j['skins'][0]['joints']
    return {j['nodes'][k]['name']: W[k] for k in joints}, [j['nodes'][k]['name'] for k in joints]

def kept_vertices(g, pose):
    # The mesh's vertices (glTF space) skinned with pose {bone name: world matrix}, hair left out. Returns the
    # positions and the counts left out by material and by hair bones.
    j = g[0]; skin = j['skins'][0]; own, names = bones(g)
    ibm = accessor(g, skin['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
    M = np.stack([pose.get(n, own[n]) @ ibm[i] for i, n in enumerate(names)])
    hairy = np.array([any(h in n.lower() for h in HAIR_BONES) for n in names])
    out, by_mat, by_bone = [], 0, 0
    for p in j['meshes'][0]['primitives']:
        P = accessor(g, p['attributes']['POSITION'])
        mat = j['materials'][p['material']].get('name', '') if 'material' in p else ''
        if 'hair' in mat.lower(): by_mat += len(P); continue
        J = [accessor(g, p['attributes'][k]).astype(int) for k in sorted(p['attributes']) if k.startswith('JOINTS_')]
        Wt = [accessor(g, p['attributes'][k]) for k in sorted(p['attributes']) if k.startswith('WEIGHTS_')]
        J, Wt = np.concatenate(J, 1), np.concatenate(Wt, 1)
        Wt = Wt / Wt.sum(1, keepdims=True)
        hair = (Wt * hairy[J]).sum(1) > 0.5
        by_bone += int(hair.sum()); P, J, Wt = P[~hair], J[~hair], Wt[~hair]
        H = np.c_[P, np.ones(len(P))]
        out.append(np.einsum('vk,vkij,vj->vi', Wt, M[J], H)[:, :3])
    return (np.concatenate(out) if out else np.zeros((0, 3))), by_mat, by_bone

def upright(pose):
    # The head bone's horizontal distance from the middle of the feet (cm) and each knee's bend (degrees, 0 straight).
    def at(n): return pose[n][:3, 3] if n in pose else None
    head, lf, rf = at('Bip001-Head'), at('Bip001-L-Foot'), at('Bip001-R-Foot')
    r = {}
    if head is not None and lf is not None and rf is not None:
        mid = (lf + rf) / 2; r['head_off_cm'] = round(float(np.hypot(head[0] - mid[0], head[2] - mid[2])) * 100, 2)
    for s in 'LR':
        t, c, f = at(f'Bip001-{s}-Thigh'), at(f'Bip001-{s}-Calf'), at(f'Bip001-{s}-Foot')
        if t is not None and c is not None and f is not None:
            a, b = c - t, f - c
            cos = np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b))
            r[f'knee_{s}_deg'] = round(float(np.degrees(np.arccos(np.clip(cos, -1, 1)))), 2)
    return r

def measure(body, face=None):
    gb = read_glb(body); pose, _ = bones(gb)
    pts, mat, bone = kept_vertices(gb, pose)
    if face:
        fp, fm, fb = kept_vertices(read_glb(face), pose)
        pts, mat, bone = np.r_[pts, fp], mat + fm, bone + fb
    top, bottom = float(pts[:, 1].max()) * 100, float(pts[:, 1].min()) * 100
    return {'height_cm': round(top - bottom), 'top_cm': round(top, 2), 'bottom_cm': round(bottom, 2),
            'vertices': len(pts), 'hair_by_material': mat, 'hair_by_bone': bone, 'upright': upright(pose)}

def main(a):
    def arg(k, need=True):
        if k in a: return a[a.index(k) + 1]
        if need: sys.exit('missing ' + k)
    print(json.dumps(measure(arg('--body'), arg('--face', False))))

if __name__ == '__main__':
    main(sys.argv[1:])
