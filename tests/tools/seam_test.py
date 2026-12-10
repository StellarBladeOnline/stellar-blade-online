#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/seam.py on made-up tubes. The face tube (skin slot, 140 to 150 cm) starts on the top ring of the
body's skin tube (130 to 140 cm), which wears a collar tube (another slot). The face's normal map tilts every texel by
5.7 degrees along the tangent, the body's is flat, so the two shading normals break by 5.7 degrees on the ring. The fix
must close it to under 0.01 degree. Then each ring normal takes the int8 direction near it that keeps the frames Unreal
stores within 0.3 degree (rounding alone leaves over 0.3). Each side turns about half way. The turn fades over 1.5 cm,
the collar and the skin past 1.5 cm stay. Without the fix the seam fails. A ring spot with no body vertex fails. The
binormal sign w flips the green channel. The tangent counts as stored, square to the normal or not. An FBX is read in
UE axes with its binormal sign and slot names. The patch mode writes an FBX's normals and tangents into a glb of the
same mesh.
Run: python3 -I tests/tools/seam_test.py"""
import importlib.util
import json
import struct
import sys
import tempfile
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.argv = [sys.argv[0]]
spec = importlib.util.spec_from_file_location('seam', ROOT / 'tools/characters/seam.py')
se = importlib.util.module_from_spec(spec); spec.loader.exec_module(se)

def tube(r, z0, z1, rows, n=44, v0=0.0):
    """Vertices, triangles, UV0 and outward normals of an open tube, n vertices per ring."""
    a = 2 * np.pi * np.arange(n) / n; zs = np.linspace(z0, z1, rows)
    P = np.array([[r * np.cos(t), r * np.sin(t), z] for z in zs for t in a])
    T = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n] for i in range(rows - 1) for k in range(n)]
    T += [[i * n + k, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(rows - 1) for k in range(n)]
    uv = np.array([[k / n * 0.9 + 0.05, v0 + 0.4 * i / rows] for i in range(rows) for k in range(n)])
    return P, np.array(T), uv, se.unit(P * [1, 1, 0])
def part(tubes, skin_of):
    P = np.concatenate([t[0] for t in tubes]); off = np.cumsum([0] + [len(t[0]) for t in tubes])
    return dict(P=P, tris=np.concatenate([t[1] + o for t, o in zip(tubes, off)]), uv=np.concatenate([t[2] for t in tubes]),
                N=np.concatenate([t[3] for t in tubes]), lv=np.arange(len(P)),
                skin=np.concatenate([np.full(len(t[0]), s) for t, s in zip(tubes, skin_of)]))
def frame_for(parts, w=1.0):
    """The tangent along the ring, square to the normal (what MikkT gives a tube with u around it)."""
    def frame(name, N):
        P = parts[name]['P']; T = se.unit(np.stack([-P[:, 1], P[:, 0], np.zeros(len(P))], 1))
        return N, se.unit(T - (T * N).sum(1, keepdims=True) * N), np.full(len(N), w)
    return frame
def texture(x, y):
    im = np.zeros((8, 8, 4), np.float32); im[..., 0] = (x + 1) / 2; im[..., 1] = (y + 1) / 2; im[..., 3] = 1; return im
def scene():
    face = part([tube(5.0, 140.0, 150.0, 21)], [True])
    body = part([tube(5.0, 130.0, 140.0, 21, v0=0.5), tube(6.0, 135.0, 139.0, 9, n=36)], [True, False])
    fr = frame_for({'face': face, 'body': body})
    for name, m in (('face', face), ('body', body)): m['N'], m['T'], m['w'] = fr(name, m['N'])
    return face, body
TILT = texture(0.1, 0.0); FLAT = texture(0.0, 0.0)

# the measure: 5.7 degrees on every spot; the fix closes it
face, body = scene(); parts = {'face': face, 'body': body}
before = se.measure(face, body, TILT, FLAT)
assert len(before['spots']) == 44 and before['lonely'] == 0 and before['nf'] == 44 and before['nb'] == 44, before['nf']
assert np.allclose(before['angles'], np.degrees(np.arcsin(0.1)), atol=0.05), se.pct(before['angles'])
N0 = {'face': face['N'].copy(), 'body': body['N'].copy()}
plain = se.fix(*scene(), TILT, FLAT, frame_for(dict(zip(('face', 'body'), scene()))), int8=False)
assert plain['after']['angles'].max() < 0.01 and plain['after']['stored'].max() > 0.3, se.pct(plain['after']['stored'])
st = se.fix(face, body, TILT, FLAT, frame_for(parts))
# int8: Unreal rounds the frames; the snap picks int8 normals whose stored frames meet better than the rounded solution
assert not se.failed(st) and st['passes'] >= 1 and st["after"]["stored"].max() < 0.3 < plain['after']['stored'].max(), \
    (se.pct(st['after']['stored']), se.pct(plain['after']['stored']))
assert all(np.abs(se.unit(parts[p]['N'][ring]) * 127 - np.round(se.unit(parts[p]['N'][ring]) * 127)).max() < 0.4
           for p, ring in (('face', np.isclose(face['P'][:, 2], 140.0)), ('body', np.isclose(body['P'][:, 2], 140.0) & body['skin'])))
turned = {p: se.angle(N0[p], parts[p]['N']) for p in parts}
ring_f = np.isclose(face['P'][:, 2], 140.0); ring_b = np.isclose(body['P'][:, 2], 140.0) & body['skin']
half = np.degrees(np.arcsin(0.1)) / 2
assert np.allclose(turned['face'][ring_f], half, atol=1.0) and np.allclose(turned['body'][ring_b], half, atol=1.0), \
    (se.pct(turned['face'][ring_f]), se.pct(turned['body'][ring_b]))
# the fade: 0.5 cm away the turn is 1 - smoothstep(1/3) of the ring's; at 1.5 cm and past it nothing turns
fade = 1 - (1 / 3) ** 2 * (3 - 2 / 3)
assert np.allclose(turned['face'][np.isclose(face['P'][:, 2], 140.5)], fade * half, atol=0.05)
assert np.allclose(turned['body'][np.isclose(body['P'][:, 2], 139.5) & body['skin']], fade * half, atol=0.05)
assert turned['face'][face['P'][:, 2] > 141.49].max() < 1e-9 and turned['body'][(body['P'][:, 2] < 138.51) & body['skin']].max() < 1e-9
assert turned['body'][~body['skin']].max() < 1e-9, 'the collar turned'
assert st['fade'] == {'face': 88, 'body': 88} and st['face_outside'] == 0.0 and st['body_outside'] == 0.0, st['fade']
assert any('after' in line for line in se.report('tube', st))

# without the fix (no pass) the seam fails
face, body = scene(); parts = {'face': face, 'body': body}
assert se.failed(se.fix(face, body, TILT, FLAT, frame_for(parts), passes=0))

# a ring spot without a body vertex fails and turns nothing
face, body = scene(); parts = {'face': face, 'body': body}; body['P'][np.nonzero(np.isclose(body['P'][:, 2], 140.0))[0][0], 2] -= 0.5
n0 = face['N'].copy(); st = se.fix(face, body, TILT, FLAT, frame_for(parts))
assert st['lonely'] == 1 and se.failed(st) and np.array_equal(n0, face['N'])
st = se.fix(face, body, FLAT, FLAT, frame_for(parts))   # flat maps: every angle 0, only the lonely spot fails
assert st['lonely'] == 1 and st['after']['angles'].max() < 0.01 and se.failed(st), se.pct(st['after']['angles'])
# a normal turned outside the ring and its fade zone fails
face, body = scene(); parts = {'face': face, 'body': body}; st = se.fix(face, body, TILT, FLAT, frame_for(parts))
assert not se.failed(st) and se.failed(dict(st, body_outside=0.02)) and se.failed(dict(st, face_outside=0.02))

# w flips the green channel: y along w * cross(normal, tangent)
N, T = np.array([[0.0, 0.0, 1.0]]), np.array([[1.0, 0.0, 0.0]]); uv = np.array([[0.5, 0.5]]); im = texture(0.0, 0.2)
assert se.shading(N, T, np.array([1.0]), uv, im)[0, 1] > 0.19 and se.shading(N, T, np.array([-1.0]), uv, im)[0, 1] < -0.19

# the tangent is used as stored, not made square to the normal (Unreal's frame)
T45 = se.unit(np.array([[1.0, 0.0, 1.0]])); im = texture(0.2, 0.0)
assert np.allclose(se.shading(N, T45, np.array([1.0]), uv, im), se.unit(0.2 * T45 + np.sqrt(1 - 0.04) * N), atol=1e-4)

# a binary FBX as sbfbx_5 writes it: Blender axes (UE with Y negated), UV v up, binormal per corner, slots by connection
def props_bytes(props):
    out = b''
    for p in props:
        if isinstance(p, bytes): out += b'S' + struct.pack('<I', len(p)) + p
        elif isinstance(p, int): out += b'L' + struct.pack('<q', p)
        else:
            a = np.asarray(p); t, dt = (b'd', '<f8') if a.dtype.kind == 'f' else (b'i', '<i4'); raw = a.astype(dt).tobytes()
            out += t + struct.pack('<III', a.size, 0, len(raw)) + raw
    return out
def emit(nd, at):
    """One node record at file offset at (FBX 7400: 32-bit offsets), its children after its properties."""
    name, props, kids = nd; body = props_bytes(props); start = at + 13 + len(name) + len(body); inner = b''
    for k in kids: inner += emit(k, start + len(inner))
    if kids: inner += b'\0' * 13
    return struct.pack('<IIIB', start + len(inner), len(props), len(body), len(name)) + name.encode() + body + inner
def write_fbx(path, tree):
    out = bytearray(b'Kaydara FBX Binary  \x00\x1a\x00' + struct.pack('<I', 7400))
    for nd in tree: out += emit(nd, len(out))
    open(path, 'wb').write(bytes(out + b'\0' * 13))
V = np.array([[1.0, 2.0, 3.0], [4.0, 2.0, 3.0], [1.0, 2.0, 7.0], [4.0, 2.0, 7.0]])   # Blender axes, cm
nrm = np.array([[0.0, -1.0, 0.0]] * 6); tan = np.array([[1.0, 0.0, 0.0]] * 6)
bin_ = np.cross(nrm, tan) * np.array([[1], [1], [1], [-1], [-1], [-1]])
tree = [('Objects', [], [
    ('Geometry', [1, b'Geo\x00\x01Geometry', b'Mesh'], [
        ('Vertices', [V.ravel()], []), ('PolygonVertexIndex', [np.array([0, 1, -3, 1, 3, -3])], []),
        ('LayerElementNormal', [0], [('Normals', [nrm.ravel()], [])]),
        ('LayerElementTangent', [0], [('Tangents', [tan.ravel()], [])]),
        ('LayerElementBinormal', [0], [('Binormals', [bin_.ravel()], [])]),
        ('LayerElementUV', [0], [('UV', [np.array([0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.5, 0.5, 0.6, 0.5, 0.5, 0.6])], []),
                                 ('UVIndex', [np.array([0, 1, 2, 3, 4, 5])], [])]),
        ('LayerElementMaterial', [0], [('Materials', [np.array([0, 1])], [])])]),
    ('Model', [10, b'Body\x00\x01Model', b'Mesh'], []),
    ('Material', [20, b'MI_NPC_Lilly_Body_01\x00\x01Material', b''], []),
    ('Material', [21, b'MI_Cloth\x00\x01Material', b''], [])]),
    ('Connections', [], [('C', [b'OO', 20, 10], []), ('C', [b'OO', 21, 10], [])])]
tmp = Path(tempfile.mkdtemp()); write_fbx(tmp / 'm.fbx', tree)
m = se.fbx_mesh(str(tmp / 'm.fbx'), 'mi_npc_lilly_body_01')
assert m['mats'] == ['MI_NPC_Lilly_Body_01', 'MI_Cloth'] and len(m['P']) == 6 and len(m['tris']) == 2, (m['mats'], len(m['P']))
k0 = [i for i in range(6) if np.allclose(m['P'][i], [1.0, -2.0, 3.0])]
assert len(k0) == 1 and m['skin'][k0[0]] and np.allclose(m['uv'][k0[0]], [0.0, 1.0]) and np.allclose(m['N'][k0[0]], [0.0, 1.0, 0.0])
assert sorted(m['w']) == [-1, -1, -1, 1, 1, 1] and m['skin'].sum() == 3

# one slot for every triangle (MappingInformationType AllSame, as neckband.py's bands): one material value
tree[0][2][0][2][-1] = ('LayerElementMaterial', [0], [('Materials', [np.array([0])], [])]); write_fbx(tmp / 'one.fbx', tree)
assert se.fbx_mesh(str(tmp / 'one.fbx'), 'MI_NPC_Lilly_Body_01')['skin'].all()
tree[0][2][0][2][-1] = ('LayerElementMaterial', [0], [('Materials', [np.array([0, 1])], [])])

# patch mode: a glb of the same triangles gets the FBX's normals, tangents and w, in glb axes
P_ue = np.array([[1.0, -2.0, 3.0], [4.0, -2.0, 3.0], [1.0, -2.0, 7.0]])
glb_P = (P_ue[:, [0, 2, 1]] / 100.0).astype('<f4'); n_old = np.array([[0.0, 0.0, 1.0]] * 3, '<f4'); t_old = np.array([[0.0, 1.0, 0.0, 1.0]] * 3, '<f4')
uv0 = np.array([[0.0, 1.0], [1.0, 1.0], [0.0, 0.0]], '<f4'); idx = np.array([0, 1, 2], '<u4')
blobs = [glb_P, n_old, t_old, uv0, idx]; views, acc, bin_data = [], [], b''
for i, a in enumerate(blobs):
    views.append({'buffer': 0, 'byteOffset': len(bin_data), 'byteLength': a.nbytes}); bin_data += a.tobytes()
    acc.append({'bufferView': i, 'componentType': 5125 if a.dtype == np.uint32 else 5126, 'count': len(a),
                'type': {1: 'SCALAR', 2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[a.shape[1] if a.ndim > 1 else 1]})
js = json.dumps({'asset': {'version': '2.0'}, 'buffers': [{'byteLength': len(bin_data)}], 'bufferViews': views, 'accessors': acc,
                 'materials': [{'name': 'MI_NPC_Lilly_Body_01'}],
                 'meshes': [{'primitives': [{'attributes': {'POSITION': 0, 'NORMAL': 1, 'TANGENT': 2, 'TEXCOORD_0': 3}, 'indices': 4, 'material': 0}]}]}).encode()
js += b' ' * (-len(js) % 4)
(tmp / 'm.glb').write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bin_data)) + struct.pack('<I4s', len(js), b'JSON') + js
                            + struct.pack('<I4s', len(bin_data), b'BIN\x00') + bin_data)
se.patch_mode(['--patch', '--glb', str(tmp / 'm.glb'), '--fbx', str(tmp / 'm.fbx'), '--out', str(tmp / 'p.glb')])
g = se.glb_mesh(str(tmp / 'p.glb'), 'MI_NPC_Lilly_Body_01')
assert np.allclose(g['N'], [0.0, 1.0, 0.0]) and np.allclose(g['T'], [1.0, 0.0, 0.0]) and np.array_equal(g['w'], [1.0, 1.0, 1.0])
assert np.allclose(g['P'], P_ue, atol=1e-4) and np.allclose(g['uv'], uv0)
print('seam_test ok')
