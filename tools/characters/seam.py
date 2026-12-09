# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# seam.py - the shading seam where a face meets its body: the lowest open ring of the face's skin slot. The measure is
# shared by rebind.py's seam step (map 'seam') and by the check mode on glb or FBX files.
#
#   python3 -I seam.py --check --face <face glb|fbx> --body <body glb|fbx> --face-normal <png> --body-normal <png>
#     [--face-slot <name>] [--body-slot <name>]
#   python3 -I seam.py --patch --glb <cooked mesh glb> --fbx <rebuilt mesh fbx> --out <glb>
#
# Shading normal of a vertex: its normal map texel at UV0 (bilinear, z from x and y) in its vertex frame, as Unreal 4.26
# draws it: x * tangent + y * w * cross(normal, tangent) + z * normal, normalized, in UE axes. The tangent is used as
# stored, square to the normal or not: Unreal keeps an imported tangent (MeshUtilities.cpp skips the faces that have
# one) and AssembleTangentToWorld (MaterialTemplate.ush) builds the frame from it as it is. MikkT gives a square one on
# a mesh's UV0. Lily Stargazer's body gets sbfbx_5's tangents of its UV1, 8 to 163 degrees from the normal on the ring.
# w is the glb TANGENT w, or for an FBX the sign of its binormal against cross(normal, tangent): Unreal's import takes
# the binormal negated (FbxSkeletalMeshImport.cpp 3443), its axis change flips the cross product, so the two signs agree
# (neckfit.py writes w that way; GetBasisDeterminantSign stores it, GpuSkinVertexFactory.ush rebuilds the binormal).
# eve-extract's glb writes w = 1 on every vertex: a glb check is exact only where Unreal's sign is 1.
# The ring: the lowest open loop of the face's skin triangles (vertices welded at 0.001 cm). A spot is one welded ring
# vertex: the face's skin vertices there and the body's skin vertices within TOL_CM of it.
# The fix (fix()): per spot the target is the mean of the face's and the body's shading normals. Each spot vertex turns
# its normal by the smallest rotation from its shading normal to the target. Skin vertices within FADE_CM of the ring
# (distance to its polyline) turn by the rotation of their side at the nearest ring point (linear between two spots)
# times 1 - smoothstep(distance / FADE_CM). The caller gives the tangents for new normals (rebind.py: Blender's MikkT
# on the last UV layer, the one sbfbx_5 writes), so the fix runs again on them until the largest face/body angle at a
# spot is under 0.01 degree or PASSES ran. Unreal keeps a skeletal mesh's normal and tangent as int8 (q8()): rounded
# alone, the frames of a spot then part by up to 0.64 degree on Lily. So each ring vertex last takes the int8 direction
# near its normal that makes the stored frames of its spot meet best (snap()). It fails over LIMIT_DEG as written
# or as stored, or when a normal outside the ring and its fade zone turned by more than OUTSIDE_DEG.
# The check mode prints the angles for a face and a body (re-extracted glbs, or the FBX files of a build: their normals,
# tangents and binormals are what Unreal imports). It exits 1 over LIMIT_DEG or when a ring spot has no body vertex.
# The patch mode writes a copy of a cooked glb with the normals and tangents of a rebuilt FBX of the same mesh (vertices
# matched by position, UV0 and slot): neckband.py then cuts a band from a body that is built but not cooked yet.
import sys, os, struct, zlib, importlib.util
import numpy as np

_spec = importlib.util.spec_from_file_location('sbo_neckfit_seam', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'neckfit.py'))
NF = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(NF)
LIMIT_DEG, FADE_CM, TOL_CM, PASSES, OUTSIDE_DEG = 0.5, 1.5, 0.05, 6, 0.01
C3 = np.array([1.0, -1.0, 1.0])   # FBX (Blender axes) <-> UE

def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def angle(a, b): return np.degrees(np.arccos(np.clip((unit(a) * unit(b)).sum(-1), -1, 1)))
def pct(x):
    x = np.asarray(x); return f'p50 {np.median(x):.2f} p90 {np.percentile(x, 90):.2f} max {x.max():.2f}' if len(x) else 'none'
_img = {}
def image(path):
    """RGBA 0..1, row 0 at the top. Blender's Python has no PIL: there the image is read by Blender, as stored."""
    if path not in _img:
        try:
            from PIL import Image
        except ImportError:
            import bpy
            im = bpy.data.images.load(path); im.colorspace_settings.name = 'Non-Color'; w, h = im.size
            px = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(px); bpy.data.images.remove(im)
            _img[path] = px.reshape(h, w, 4)[::-1].copy(); return _img[path]
        Image.MAX_IMAGE_PIXELS = None
        _img[path] = np.asarray(Image.open(path).convert('RGBA'), np.float32) / 255.0
    return _img[path]
def sample(im, uv):
    """Bilinear RGBA at UV0 (UE and glb: origin top left), wrapped."""
    h, w = im.shape[:2]; x = (uv[:, 0] % 1.0) * w - 0.5; y = (uv[:, 1] % 1.0) * h - 0.5
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); fx = (x - x0)[:, None]; fy = (y - y0)[:, None]
    g = lambda yy, xx: im[yy % h, xx % w]
    return (g(y0, x0) * (1 - fx) * (1 - fy) + g(y0, x0 + 1) * fx * (1 - fy) + g(y0 + 1, x0) * (1 - fx) * fy
            + g(y0 + 1, x0 + 1) * fx * fy)
def shading(N, T, w, uv, im):
    s = sample(im, uv); x = s[:, 0] * 2 - 1; y = s[:, 1] * 2 - 1; z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1))
    N, T = unit(N), unit(T)   # the tangent as stored: Unreal makes no frame square (see the header)
    return unit(x[:, None] * T + (y * w)[:, None] * np.cross(N, T) + z[:, None] * N)

def rotate(v, r):
    """Each vector of v turned by its rotation vector r (axis times angle in radians)."""
    th = np.linalg.norm(r, axis=1, keepdims=True); k = r / np.maximum(th, 1e-15); c, s = np.cos(th), np.sin(th)
    return v * c + np.cross(k, v) * s + k * (k * v).sum(1, keepdims=True) * (1 - c)
def turn(a, b):
    """Smallest rotation vectors taking the unit vectors a onto b."""
    ax = np.cross(a, b); n = np.linalg.norm(ax, axis=1, keepdims=True)
    return ax / np.maximum(n, 1e-15) * np.arctan2(n, (a * b).sum(1, keepdims=True))

def ring_spots(face, body, tol=TOL_CM):
    """The ring polyline (UE cm, in loop order) and per spot (face vertex ids, body vertex ids)."""
    fs = np.nonzero(face['skin'])[0]; sub = np.full(len(face['P']), -1); sub[fs] = np.arange(len(fs))
    tr = face['tris'][face['skin'][face['tris']].all(1)]
    lp, wid, Q = NF.loops(face['P'][fs], sub[tr])
    if not lp: raise ValueError('the face skin slot has no open loop')
    low = min(lp, key=lambda l: Q[l][:, 2].mean())
    bs = np.nonzero(body['skin'])[0]; spots = []
    for k in low:
        d = np.linalg.norm(body['P'][bs] - Q[k], axis=1)
        spots.append((fs[wid == k], bs[d <= tol]))
    return Q[low], spots
def q8(v):
    """The direction Unreal 4.26 keeps of a skeletal mesh's normal or tangent: int8 per axis, round(x * 127)
(FPackedNormal, PackedNormal.h 96-103), since its build settings keep bUseHighPrecisionTangentBasis false (EngineTypes.h)."""
    return np.clip(np.round(unit(v) * 127), -127, 127) / 127.0
def vertex_shading(m, im, stored=False):
    """Per vertex the mean of its loops' shading normals plus the largest angle of one of its loops from that mean.
stored: with the int8 frames Unreal keeps."""
    s = shading(q8(m['N']) if stored else m['N'], q8(m['T']) if stored else m['T'], m['w'], m['uv'], im); acc = np.zeros((len(m['P']), 3)); np.add.at(acc, m['lv'], s)
    sv = unit(acc); sp = np.zeros(len(m['P'])); np.maximum.at(sp, m['lv'], angle(s, sv[m['lv']])); return sv, sp
def pairs(spots, sf, sb):
    """Angle of every face and body vertex pair at a spot (degrees)."""
    return np.concatenate([angle(sf[f][:, None], sb[b][None]).ravel() for f, b in spots if len(b)]) if spots else np.zeros(0)
def nearest_on_ring(X, ring):
    """Distance of each point to the closed polyline, its segment and the place t along it."""
    a, b = ring, np.roll(ring, -1, 0); ab = b - a
    t = np.clip(np.einsum('pkj,kj->pk', X[:, None] - a[None], ab) / (ab * ab).sum(1), 0, 1)
    d = np.linalg.norm(X[:, None] - (a[None] + t[..., None] * ab[None]), axis=2); i = d.argmin(1); r = np.arange(len(X))
    return d[r, i], i, t[r, i]

def measure(face, body, fim, bim, tol=TOL_CM):
    ring, spots = ring_spots(face, body, tol)
    sf, ff = vertex_shading(face, fim); sb, fb = vertex_shading(body, bim)
    sf8, _ = vertex_shading(face, fim, True); sb8, _ = vertex_shading(body, bim, True)
    fi, bi = np.concatenate([f for f, _ in spots]), np.concatenate([b for _, b in spots])
    return dict(ring=ring, spots=spots, angles=pairs(spots, sf, sb), stored=pairs(spots, sf8, sb8), lonely=sum(1 for _, b in spots if not len(b)),
                nf=len(fi), nb=len(bi), loop_spread=float(max(ff[fi].max(initial=0.0), fb[bi].max(initial=0.0))))
def snap(face, body, spots, fim, bim):
    """Per ring vertex the normal among the int8 directions near its own (int8 points up to 2 steps away whose own
direction rounds back to them with 0.1 step to spare) that makes the stored frames of each spot meet best. Each
candidate's shading normal is tried as the spot's target, then the vertices take turns, 4 rounds. The worst angle
counts in 0.2 degree steps: within one, the directions nearest the vertices' own normals win."""
    r = np.arange(-2, 3); offs = np.array(np.meshgrid(r, r, r)).reshape(3, -1).T; new = {}
    for f, b in spots:
        vs = []
        for part, m, im, ids in (('face', face, fim, f), ('body', body, bim, b)):
            for v in ids:
                l = np.nonzero(m['lv'] == v)[0][0]   # its loops share one frame
                K = np.round(unit(m['N'][l]) * 127) + offs; K = K[(np.abs(K) <= 127).all(1)]; K = K[np.abs(unit(K) * 127 - K).max(1) < 0.4]
                d = unit(K); n = len(d)   # the tangent stays: a turn this small moves MikkT's by about as much
                vs.append([part, v, d, shading(d, np.repeat(q8(m['T'][l])[None], n, 0), np.full(n, m['w'][l]), np.repeat(m['uv'][l][None], n, 0), im),
                           0, angle(d, m['N'][l][None])])
        worst = lambda: max(float(angle(x[3][x[4]], y[3][y[4]])) for x in vs if x[0] == 'face' for y in vs if y[0] == 'body')
        start = None   # first each candidate shading normal as the spot's target, each vertex on its candidate nearest it
        for tgt in np.concatenate([x[3] for x in vs]):
            for x in vs: x[4] = int(np.argmin(angle(x[3], tgt[None])))
            key = (np.ceil(worst() / 0.2), sum(float(x[5][x[4]]) for x in vs)); start = min(start or (key, []), (key, [x[4] for x in vs]))
        for x, c in zip(vs, start[1]): x[4] = c
        for _ in range(4):   # within a 0.2 degree step of the worst angle the direction nearest the vertex's own normal wins
            for x in vs:
                best = (np.ceil(worst() / 0.2), float(x[5][x[4]]), x[4])
                for c in range(len(x[2])):
                    x[4] = c; best = min(best, (np.ceil(worst() / 0.2), float(x[5][c]), c))
                x[4] = best[2]
        for x in vs: new[(x[0], x[1])] = x[2][x[4]]
    return new
def fix(face, body, fim, bim, frame, fade=FADE_CM, tol=TOL_CM, passes=PASSES, int8=True):
    """Turns the loop normals N of face and body (UE axes) so both shading normals meet at each ring spot.
frame(part, N) stores the new loop normals of 'face' or 'body' and returns (N as stored, T, w) for them.
int8: end with snap() for the frames Unreal keeps."""
    for part, m in (('face', face), ('body', body)): m['N'], m['T'], m['w'] = frame(part, m['N'])
    before = measure(face, body, fim, bim, tol); ring, spots = before['ring'], before['spots']
    out = dict(before=before, spots=len(spots), lonely=before['lonely'], passes=0, fade={})
    if before['lonely']: out['after'] = before; return out
    at = {'face': np.concatenate([f for f, _ in spots]), 'body': np.concatenate([b for _, b in spots])}
    zone = {}
    for part, m in (('face', face), ('body', body)):
        cand = np.setdiff1d(np.nonzero(m['skin'])[0], at[part]); d, i, t = nearest_on_ring(m['P'][cand], ring)
        k = d < fade; x = np.clip(d[k] / fade, 0, 1)
        zone[part] = (cand[k], i[k], t[k], 1 - x * x * (3 - 2 * x)); out['fade'][part] = int(k.sum())
    N0 = {'face': face['N'].copy(), 'body': body['N'].copy()}
    for p in range(passes):
        sf, _ = vertex_shading(face, fim); sb, _ = vertex_shading(body, bim)
        if pairs(spots, sf, sb).max() < 0.01: break
        out['passes'] = p + 1
        for part, m, s in (('face', face, sf), ('body', body, sb)):
            rv = np.zeros((len(m['P']), 3)); side = np.zeros((len(spots), 3))
            for k, (f, b) in enumerate(spots):
                tgt = unit(unit(sf[f].sum(0)) + unit(sb[b].sum(0)))
                ids = f if part == 'face' else b; r = turn(s[ids], np.broadcast_to(tgt, (len(ids), 3)))
                rv[ids] = r; side[k] = r.mean(0)
            v, i, t, wt = zone[part]
            rv[v] = wt[:, None] * ((1 - t)[:, None] * side[i] + t[:, None] * side[(i + 1) % len(spots)])
            m['N'], m['T'], m['w'] = frame(part, rotate(m['N'], rv[m['lv']]))
    new = snap(face, body, spots, fim, bim) if int8 else {}
    for part, m in (('face', face), ('body', body)):
        N = m['N'].copy(); ids = [v for p, v in new if p == part]
        for v in ids: N[m['lv'] == v] = new[(part, v)]
        m['N'], m['T'], m['w'] = frame(part, N)
    out['after'] = measure(face, body, fim, bim, tol)
    for part, m in (('face', face), ('body', body)):
        a = angle(N0[part], m['N']); inside = np.isin(m['lv'], np.r_[at[part], zone[part][0]])
        out[part + '_turned'] = (int((a > 1e-3).sum()), float(a.max())); out[part + '_outside'] = float(a[~inside].max(initial=0.0))
    return out
def report(tag, st):
    b, a = st['before'], st.get('after', st['before'])
    return [f'{tag}: {st["spots"]} ring spots ({b["nf"]} face, {b["nb"]} body vertices), {st["lonely"]} without a body vertex '
            f'within {TOL_CM} cm',
            f'  shading normal face/body before: {pct(b["angles"])} deg; after {st["passes"]} passes and the int8 snap: {pct(a["angles"])} deg '
            f'(limit {LIMIT_DEG}); largest loop spread at a ring vertex {a["loop_spread"]:.3f} deg',
            f'  with the int8 frames Unreal keeps: before {pct(b["stored"])}, after {pct(a["stored"])} deg (limit {LIMIT_DEG})',
            f'  turned: face {st.get("face_turned", (0, 0.0))[0]} loops (max {st.get("face_turned", (0, 0.0))[1]:.2f} deg), '
            f'body {st.get("body_turned", (0, 0.0))[0]} loops (max {st.get("body_turned", (0, 0.0))[1]:.2f} deg); '
            f'fade zone {st["fade"].get("face", 0)} face and {st["fade"].get("body", 0)} body vertices within {FADE_CM} cm; '
            f'largest turn outside it: face {st.get("face_outside", 0.0):.4f}, body {st.get("body_outside", 0.0):.4f} deg']
def failed(st):
    a = st.get('after', st['before'])
    return (st['lonely'] > 0 or not len(a['angles']) or a['angles'].max() > LIMIT_DEG or a['stored'].max() > LIMIT_DEG
            or max(st.get('face_outside', 0.0), st.get('body_outside', 0.0)) > OUTSIDE_DEG)

# ---- files: a glb (eve-extract) or a binary FBX (sbfbx_5), as one vertex per Unreal render vertex in UE axes ----
def glb_mesh(path, slot):
    g = NF.read_glb(path); j = g[0]; mats = [m.get('name', '') for m in j.get('materials', [])]
    names = np.concatenate([[mats[p['material']] if 'material' in p else ''] * j['accessors'][p['attributes']['POSITION']]['count']
                            for p in j['meshes'][0]['primitives']])
    swap = lambda v: np.stack([v[:, 0], v[:, 2], v[:, 1]], 1)   # glb axes <-> UE
    tg = NF.raw(g, 'TANGENT').astype(float); n = len(names)
    names = np.char.lower(names.astype(str))
    return dict(P=NF.positions(g), tris=NF.triangles(g), skin=names == slot.lower(), slot=names, lv=np.arange(n),
                N=swap(NF.raw(g, 'NORMAL').astype(float)), T=swap(tg[:, :3]), w=np.where(tg[:, 3] < 0, -1.0, 1.0),
                uv=NF.raw(g, 'TEXCOORD_0').astype(float), g=g)
def read_fbx(path):
    """Binary FBX nodes: {path: [property lists]}, arrays decompressed. A geometry's path ends in its type (Mesh, Shape)."""
    b = open(path, 'rb').read(); hdr = '<QQQB' if struct.unpack_from('<I', b, 23)[0] >= 7500 else '<IIIB'; hl = struct.calcsize(hdr)
    out = {}
    def prop(o):
        t = chr(b[o]); o += 1
        if t in 'YCIFDL':
            f = {'Y': '<h', 'C': '<?', 'I': '<i', 'F': '<f', 'D': '<d', 'L': '<q'}[t]; return struct.unpack_from(f, b, o)[0], o + struct.calcsize(f)
        if t in 'fdlib':
            _, enc, cl = struct.unpack_from('<III', b, o); o += 12; d = b[o:o + cl]
            return np.frombuffer(zlib.decompress(d) if enc else d, {'f': '<f4', 'd': '<f8', 'l': '<i8', 'i': '<i4', 'b': 'u1'}[t]), o + cl
        n = struct.unpack_from('<I', b, o)[0]; o += 4; return b[o:o + n], o + n
    def walk(o, path):
        while o < len(b) - hl:
            end, np_, _, nl = struct.unpack_from(hdr, b, o)
            if end == 0: return
            q = o + hl + nl; props = []
            for _ in range(np_): v, q = prop(q); props.append(v)
            name = path + '/' + b[o + hl:o + hl + nl].decode('latin-1')
            if name == '/Objects/Geometry': name += ':' + props[2].decode()   # the mesh apart from its shape keys
            out.setdefault(name, []).append(props)
            if q < end: walk(q, name)
            o = end
    walk(27, ''); return out
def fbx_mesh(path, slot):
    F = read_fbx(path); G = '/Objects/Geometry:Mesh/'
    if len(F.get(G[:-1], [])) != 1: raise ValueError(f'{path}: one mesh expected')
    pvi = F[G + 'PolygonVertexIndex'][0][0].astype(np.int64); cp = np.where(pvi < 0, -pvi - 1, pvi)
    ends = np.nonzero(pvi < 0)[0]
    if not np.array_equal(np.diff(np.r_[-1, ends]), np.full(len(ends), 3)): raise ValueError(f'{path}: not all triangles')
    nrm = F[G + 'LayerElementNormal/Normals'][0][0].reshape(-1, 3); ni = F.get(G + 'LayerElementNormal/NormalsIndex')
    nrm = nrm[ni[0][0]] if ni else nrm
    tan = F[G + 'LayerElementTangent/Tangents'][0][0].reshape(-1, 3); bnm = F[G + 'LayerElementBinormal/Binormals'][0][0].reshape(-1, 3)
    uv = F[G + 'LayerElementUV/UV'][0][0].reshape(-1, 2)[F[G + 'LayerElementUV/UVIndex'][0][0]]
    mat = F[G + 'LayerElementMaterial/Materials'][0][0]; mat = np.repeat(mat if len(mat) == len(ends) else np.full(len(ends), mat[0]), 3)   # AllSame: one value
    model = [p[0] for p in F['/Objects/Model'] if p[2] == b'Mesh'][0]
    mname = {p[0]: p[1].split(b'\x00')[0].decode() for p in F['/Objects/Material']}
    mats = [mname[c[1]] for c in F['/Connections/C'] if c[0] == b'OO' and c[1] in mname and c[2] == model]
    w = np.where((np.cross(nrm, tan) * bnm).sum(1) < 0, -1.0, 1.0)
    P = F[G + 'Vertices'][0][0].reshape(-1, 3)[cp] * C3; N = nrm * C3; T = tan * C3; uv = np.stack([uv[:, 0], 1 - uv[:, 1]], 1)
    key = np.concatenate([cp[:, None], np.round(N * 1e5), np.round(T * 1e4), w[:, None], np.round(uv * 1e6), mat[:, None]], 1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    names = np.array([mats[m].lower() for m in mat[first]])
    return dict(P=P[first], tris=inv.reshape(-1, 3), skin=names == slot.lower(), slot=names,
                lv=np.arange(len(first)), N=N[first], T=T[first], w=w[first], uv=uv[first], mats=mats)
def load(path, slot): return fbx_mesh(path, slot) if path.lower().endswith('.fbx') else glb_mesh(path, slot)

def match(P, uv, N, slot, m, tol=1e-3, uv_tol=1e-3):
    """For each vertex (P UE cm, uv, N, slot), the vertex of m in that slot at that place (tol cm) with that UV0 (uv_tol:
Unreal keeps UVs as 16-bit floats), the nearest UV0 then the nearest normal among them; -1 when there is none."""
    grid = {}
    for i, k in enumerate(map(tuple, np.round(m['P'], 2))): grid.setdefault(k, []).append(i)
    out = np.full(len(P), -1)
    for v in range(len(P)):
        c = {i for dx in (-0.01, 0.0, 0.01) for dy in (-0.01, 0.0, 0.01) for dz in (-0.01, 0.0, 0.01)
             for i in grid.get(tuple(np.round(P[v] + (dx, dy, dz), 2)), [])}
        c = [i for i in c if np.abs(m['P'][i] - P[v]).max() <= tol and np.abs(m['uv'][i] - uv[v]).max() <= uv_tol
             and m['slot'][i] == slot[v]]
        if c: out[v] = min(c, key=lambda i: (round(float(np.abs(m['uv'][i] - uv[v]).max()), 5), -float(unit(m['N'][i]) @ unit(N[v]))))
    return out
def patch_mode(A):
    arg = lambda k: A[A.index(k) + 1]
    src = glb_mesh(arg('--glb'), ''); new = fbx_mesh(arg('--fbx'), '')
    k = match(src['P'], src['uv'], src['N'], src['slot'], new)
    if (k < 0).any(): sys.exit(f'FAIL {int((k < 0).sum())} of {len(k)} glb vertices have no FBX vertex at their place and UV0')
    turned = angle(src['N'], new['N'][k]); tt = angle(src['T'], new['T'][k])
    g = src['g']; j, b, base = g; buf = bytearray(b); swap = lambda v: np.stack([v[:, 0], v[:, 2], v[:, 1]], 1)
    for attr, val in (('NORMAL', swap(unit(new['N'][k]))), ('TANGENT', np.c_[swap(unit(new['T'][k])), new['w'][k]])):
        off = 0
        for p in j['meshes'][0]['primitives']:
            a = j['accessors'][p['attributes'][attr]]; bv = j['bufferViews'][a['bufferView']]
            if a['componentType'] != 5126: sys.exit(f'FAIL {attr} is not float')
            c = val.shape[1]; st = bv.get('byteStride') or c * 4
            v = np.ndarray((a['count'], c), '<f4', buf, base + bv.get('byteOffset', 0) + a.get('byteOffset', 0), (st, 4))
            v[:] = val[off:off + a['count']]; off += a['count']
    open(arg('--out'), 'wb').write(bytes(buf))
    print(f'patched {len(k)} vertices: normals turned over 0.01 deg {int((turned > 0.01).sum())} (max {turned.max():.3f}), '
          f'tangents over 0.01 deg {int((tt > 0.01).sum())} (max {tt.max():.3f}), w changed {int((src["w"] != new["w"][k]).sum())}')

def check_mode(A):
    arg = lambda k, d=None: A[A.index(k) + 1] if k in A else d
    face, body = load(arg('--face'), arg('--face-slot', 'MI_NPC_Lilly_Head')), load(arg('--body'), arg('--body-slot', 'MI_NPC_Lilly_Body_01'))
    if not face['skin'].any() or not body['skin'].any(): sys.exit('FAIL a skin slot is not in the file')
    m = measure(face, body, image(arg('--face-normal')), image(arg('--body-normal')))
    st = dict(before=m, spots=len(m['spots']), lonely=m['lonely'], passes=0, fade={})
    print(report(os.path.basename(arg('--face')) + ' on ' + os.path.basename(arg('--body')), st)[0])
    print(f'  shading normal face/body: {pct(m["angles"])} deg (limit {LIMIT_DEG}); loop spread {m["loop_spread"]:.3f} deg')
    if arg('--face').lower().endswith('.fbx') and arg('--body').lower().endswith('.fbx'):
        print(f'  with the int8 frames Unreal keeps: {pct(m["stored"])} deg (limit {LIMIT_DEG})')
    else: m['stored'] = m['angles']   # a glb holds the stored frames already (eve-extract reads int8 k as (k + 0.5) / 127.5)
    if failed(st): print('FAIL'); sys.exit(1)
    print('OK')

if __name__ == '__main__':
    A = sys.argv[1:]
    if '--check' in A: check_mode(A)
    elif '--patch' in A: patch_mode(A)
    else: sys.exit('usage: seam.py --check ... or --patch ... (see the header)')
