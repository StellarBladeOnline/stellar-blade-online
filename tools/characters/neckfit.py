# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# neckfit.py - moves the neck ring of a game face that is already on EVE's skeleton onto the neck opening of the body
# it is worn on. It writes the refit face as an FBX plus manifest.json for unreal/import_cook.py. Nothing else of the
# face changes: bones and ref pose, weights, UVs, vertex colours, material slots and morph targets stay the game's.
#
#   blender -b --factory-startup --python-exit-code 1 -P neckfit.py -- --face <face glb> --target <target face glb>
#     --body <body glb> --map <bonemaps/<id>_face.json> --sbav <face .sbav> --sbfbx <folder holding io_scene_fbx of sbfbx_5>
#     --out <folder>
#   python3 -I neckfit.py --check --face <face glb> --body <body glb> [--target <target face glb>] [--orig <face glb>]
#     [--band <cm>]
#
# The face is master-posed on the body (Mesh_Face): each of its vertices lands at the blend of body ref x inverse face
# ref of its bones (UpdateRefToLocalMatricesInner, SkeletalRender.cpp 203-270). The rings are measured where they land.
# Face ring: the lowest open boundary loop of the face (vertices at one spot welded, 0.001 cm). Target ring: the same
# loop of the target face, the face the body was made for (CH_P_EVE_Face_Jali3 for EVE's bodies). The ring plane is the
# best fit plane of the target ring. When both rings have as many vertices, each face ring vertex goes to the target
# vertex nearest in angle around the ring's centre in that plane, so the two polylines are one. Else it goes to the
# point of the target ring at its own angle. Its bind position is that point taken back through its own landing. Face vertices within
# the map's band_cm of the face ring (distance to the ring's polyline, as it lands) move by the ring move at their angle
# (linear between ring vertices) times 1 - smoothstep(distance / band_cm). No other vertex moves. Each moved vertex
# moves its shape keys by the same amount, so the morph deltas stay. Custom normals in the band turn with the surface.
# Before that, the shape keys take their deltas from the game mesh's render data (--sbav, eve-extract's avatar file):
# the glb drops the delta of all but one of the vertices at one spot.
# The check mode prints the gap from each face ring vertex to the body's neck opening (the body's open boundary loop
# nearest to the face ring) and from each opening vertex to the face ring, both as they land. With --orig it also
# prints the largest move of a vertex outside the band against that face (nearest vertex: Unreal reorders them).
# The FBX tangent layers carry the game face's tangents (README, Tangents in the FBX).
# The build ends with that check and a self-check. It exits 1 when one fails: the gap must stay at 0.01 cm or less.
import sys, os, json, struct, collections
import numpy as np
try:
    import bpy
except ImportError:
    bpy = None

A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
def arg(k, default=None):
    if k in A: return A[A.index(k) + 1]
    if default is None: sys.exit('missing ' + k)
    return default
GAP_CM = 0.01

# ---- glb (copy of rebind.py's helpers; UE: cm, Z up; glb: m, Y up) ----
def read_glb(path):
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]
    return json.loads(b[20:20 + n]), b, 20 + n + 8
def accessor(g, i):
    j, b, base = g; a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    comps = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    dt = np.dtype({5126: '<f4', 5121: 'u1', 5123: '<u2', 5125: '<u4'}[a['componentType']])
    stride = bv.get('byteStride') or comps * dt.itemsize
    return np.ndarray((a['count'], comps), dt, b, base + bv.get('byteOffset', 0) + a.get('byteOffset', 0), (stride, dt.itemsize))
def qmat(x, y, z, w):
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
def trs(t, q, s):
    M = np.eye(4); M[:3, :3] = qmat(*q) @ np.diag(s); M[:3, 3] = t; return M
def glb_joints(g):
    """Mesh ref pose: {name: (parent, (t, q, s) in UE)}, {name: world 4x4 in UE}, joint names in skin order."""
    j = g[0]; nodes = j['nodes']; joints = j['skins'][0]['joints']; js = set(joints)
    par = {c: i for i, nd in enumerate(nodes) for c in nd.get('children', [])}
    loc = {}
    for k in joints:
        nd = nodes[k]; q = nd.get('rotation', [0, 0, 0, 1]); t = nd.get('translation', [0, 0, 0]); s = nd.get('scale', [1, 1, 1])
        loc[nd['name']] = (nodes[par[k]]['name'] if par.get(k) in js else None,
                           (np.array([t[0], t[2], t[1]]) * 100.0, (q[0], q[2], q[1], -q[3]), np.array([s[0], s[2], s[1]])))
    W = {}
    def world(n):
        if n not in W: pn, l = loc[n]; W[n] = (world(pn) if pn else np.eye(4)) @ trs(*l)
        return W[n]
    for n in loc: world(n)
    return loc, W, [nodes[k]['name'] for k in joints]
def raw(g, attr):
    return np.concatenate([accessor(g, p['attributes'][attr]) for p in g[0]['meshes'][0]['primitives']])
def positions(g):
    p = raw(g, 'POSITION').astype(float); return np.stack([p[:, 0], p[:, 2], p[:, 1]], 1) * 100.0
def triangles(g):
    out, off = [], 0
    for p in g[0]['meshes'][0]['primitives']:
        out.append(accessor(g, p['indices']).astype(int).reshape(-1, 3) + off)
        off += g[0]['accessors'][p['attributes']['POSITION']]['count']
    return np.concatenate(out)
def weights(g):
    """(n, k) joint names and (n, k) weights summing to 1, from every JOINTS_n / WEIGHTS_n set."""
    j = g[0]; joint_names = glb_joints(g)[2]
    a0 = j['meshes'][0]['primitives'][0]['attributes']
    sets = sorted(k[7:] for k in a0 if k.startswith('JOINTS_'))
    J = np.concatenate([raw(g, 'JOINTS_' + s).astype(int) for s in sets], 1)
    Wt = np.concatenate([raw(g, 'WEIGHTS_' + s).astype(float) for s in sets], 1)
    wa = j['accessors'][a0['WEIGHTS_' + sets[0]]]
    if wa['componentType'] != 5126: Wt /= 255.0 if wa['componentType'] == 5121 else 65535.0
    Wt /= Wt.sum(1, keepdims=True)
    return np.array(joint_names)[J], Wt

# ---- rings ----
def weld(P):
    """Welded vertex id per vertex: vertices at one spot (UV and normal splits) are one."""
    return np.unique(np.round(P, 3), axis=0, return_inverse=True)[1].ravel()
def loops(P, T):
    """Open boundary loops by welded position: the list of arrays of welded ids in order plus the welded positions."""
    wid = weld(P); n = wid.max() + 1; Q = np.zeros((n, 3)); Q[wid] = P
    t = wid[T]; E = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    E = E[E[:, 0] != E[:, 1]]
    u, c = np.unique(E, axis=0, return_counts=True); be = u[c == 1]
    nb = collections.defaultdict(list)
    for a, b in be: nb[a].append(b); nb[b].append(a)
    seen, out = set(), []
    for s in nb:
        if s in seen or len(nb[s]) != 2: continue
        lp, prev, cur = [s], None, s; seen.add(s)
        while True:
            nx = [x for x in nb[cur] if x != prev]
            if not nx or len(nb[cur]) != 2: lp = None; break
            prev, cur = cur, nx[0]
            if cur == s: break
            if cur in seen: lp = None; break
            lp.append(cur); seen.add(cur)
        if lp and len(lp) >= 8: out.append(np.array(lp))
    return out, wid, Q
def land(Wf, Wb, names, wts, P):
    """Where each face vertex lands when the face is master-posed on the body (linear blend, UE cm)."""
    D = {n: Wb[n] @ np.linalg.inv(Wf[n]) if n in Wb else np.eye(4) for n in Wf}
    M = np.zeros((len(P), 4, 4))
    for k in range(names.shape[1]):
        M += wts[:, k, None, None] * np.stack([D[n] for n in names[:, k]])
    return np.einsum('vij,vj->vi', M[:, :3, :3], P) + M[:, :3, 3], M
def frame(ring):
    c = ring.mean(0); n = np.linalg.svd(ring - c)[2][2]
    if n[2] < 0: n = -n
    e1 = np.cross([0.0, 1.0, 0.0], n); e1 /= np.linalg.norm(e1); e2 = np.cross(n, e1)
    return c, n, e1, e2
def angle(F, p):
    c, n, e1, e2 = F; d = p - c; return np.arctan2(d @ e2, d @ e1)
def at_angle(F, ring, th):
    """Point of the closed polyline ring at angle th around the frame's centre (in the frame's plane)."""
    c, n, e1, e2 = F; u = np.cos(th) * e1 + np.sin(th) * e2; m = np.cross(n, u)
    a, b = ring, np.roll(ring, -1, 0); sa, sb = (a - c) @ m, (b - c) @ m
    for i in np.nonzero((sa <= 0) != (sb <= 0))[0]:
        t = sa[i] / (sa[i] - sb[i]); x = a[i] + t * (b[i] - a[i])
        if (x - c) @ u > 0: return x
    raise ValueError('no ring point at angle %.4f' % th)
def seg_dist(X, ring):
    """Distance of each point to the closed polyline ring."""
    a, b = ring, np.roll(ring, -1, 0); ab = b - a
    t = np.clip(np.einsum('pkj,kj->pk', X[:, None] - a[None], ab) / (ab * ab).sum(1), 0, 1)
    return np.linalg.norm(X[:, None] - (a[None] + t[..., None] * ab[None]), axis=2).min(1)
def radius(F, ring):
    c, n, e1, e2 = F; d = ring - c; return np.linalg.norm(d - np.outer(d @ n, n), axis=1).mean()
def smoothstep(x): x = np.clip(x, 0.0, 1.0); return x * x * (3 - 2 * x)

def mesh(path):
    g = read_glb(path); loc, W, _ = glb_joints(g); P = positions(g); T = triangles(g); nm, wt = weights(g)
    return dict(g=g, loc=loc, W=W, P=P, T=T, names=nm, w=wt)
def lowest_loop(m, P):
    lp, wid, _ = loops(m['P'], m['T']); Q = np.zeros((wid.max() + 1, 3)); Q[wid] = P
    best = min(lp, key=lambda l: Q[l][:, 2].mean())
    return best, wid, Q
def opening(body, near):
    lp, wid, Q = loops(body['P'], body['T'])
    return Q[min(lp, key=lambda l: np.linalg.norm(Q[l].mean(0) - near))]

def gaps(face, P, body):
    """Gaps (cm) between the face ring as it lands and the body's neck opening, both ways, with their frame."""
    L, _ = land(face['W'], body['W'], face['names'], face['w'], P)
    fl, wid, Q = lowest_loop(face, L); ring = Q[fl]; op = opening(body, ring.mean(0)); F = frame(op)
    return dict(face_to_body=seg_dist(ring, op), body_to_face=seg_dist(op, ring), ring=ring, opening=op, frame=F,
                r_face=radius(F, ring), r_body=radius(F, op))
def report(tag, gp):
    out = (f'{tag}: face ring {len(gp["ring"])} vertices, radius {gp["r_face"]:.3f} cm; body opening {len(gp["opening"])} '
           f'vertices, radius {gp["r_body"]:.3f} cm; gap face to body max {gp["face_to_body"].max():.4f} cm '
           f'(min {gp["face_to_body"].min():.4f}), body to face max {gp["body_to_face"].max():.4f} cm')
    return out

def refit(face, target, body, band):
    """New bind positions of the face (UE cm, glb order), the moved mask, the in-band distance and the ring vertex mask."""
    P = face['P']; L, M = land(face['W'], body['W'], face['names'], face['w'], P)
    TL, _ = land(target['W'], body['W'], target['names'], target['w'], target['P'])
    tl, _, TQ = lowest_loop(target, TL); tring = TQ[tl]; F = frame(tring)
    fl, wid, Q = lowest_loop(face, L); fring = Q[fl]
    onring = np.isin(wid, fl)
    # ring: each welded ring vertex to the target ring at its angle, back through its own landing
    th = np.array([angle(F, p) for p in fring]); goal = np.array([at_angle(F, tring, t) for t in th]); snap = None
    if len(tl) == len(fl):   # same count: vertex to vertex, so the two polylines are one (no chord between them)
        tt = np.array([angle(F, p) for p in tring]); fo, to = np.argsort(th), np.argsort(tt)
        wrap = lambda x: (x + np.pi) % (2 * np.pi) - np.pi
        s = min(range(len(fl)), key=lambda s: np.abs(wrap(th[fo] - tt[np.roll(to, -s)])).sum())
        pair = dict(zip(fo, np.roll(to, -s))); snap = float(np.degrees(np.abs(wrap(th[fo] - tt[np.roll(to, -s)])).max()))
        goal = np.array([tring[pair[k]] for k in range(len(fl))])
    new = P.copy(); dl = np.zeros((len(fl), 3))
    for k, w in enumerate(fl):
        for v in np.nonzero(wid == w)[0]:
            new[v] = np.linalg.solve(M[v, :3, :3], goal[k] - M[v, :3, 3])
        dl[k] = goal[k] - fring[k]
    # band: the ring move at the vertex's angle, faded out over band cm from the ring polyline
    dist = np.full(len(P), np.inf); near = np.nonzero(~onring & (np.linalg.norm(L - fring.mean(0), axis=1) < band + 10))[0]
    dist[near] = seg_dist(L[near], fring)
    inb = np.nonzero(~onring & (dist < band))[0]
    o = np.argsort(th); ths, ds = th[o], dl[o]
    ths = np.concatenate([ths[-1:] - 2 * np.pi, ths, ths[:1] + 2 * np.pi]); ds = np.concatenate([ds[-1:], ds, ds[:1]])
    for v in inb:
        a = angle(F, L[v]); d = np.array([np.interp(a, ths, ds[:, i]) for i in range(3)]) * (1 - smoothstep(dist[v] / band))
        new[v] = P[v] + np.linalg.solve(M[v, :3, :3], d)
    moved = onring.copy(); moved[inb] = True
    return new, moved, dist, onring, dict(ring=len(fl), band=len(inb), target=len(tl), snap=snap, move_max=float(np.linalg.norm(dl, axis=1).max()),
                                          move_min=float(np.linalg.norm(dl, axis=1).min()))

def check_mode():
    face, body = mesh(arg('--face')), mesh(arg('--body'))
    print(report('as it lands', gaps(face, face['P'], body)))
    if '--target' in A:
        t = mesh(arg('--target')); print(report('target as it lands', gaps(t, t['P'], body)))
    if '--orig' in A:
        o = mesh(arg('--orig')); band = float(arg('--band', '2'))
        gp = gaps(o, o['P'], body); L, _ = land(face['W'], body['W'], face['names'], face['w'], face['P'])
        far = np.nonzero(seg_dist(L, gp['ring']) > band + 0.05)[0]   # outside the band, as the original ring lands
        d = np.full(len(far), np.inf)
        for s in range(0, len(far), 256):
            x = face['P'][far[s:s + 256]]; d[s:s + 256] = np.sqrt(((x[:, None] - o['P'][None]) ** 2).sum(-1).min(1))
        print(f'outside the band ({len(far)} of {len(face["P"])} vertices): largest distance to an original vertex {d.max():.6f} cm')

def plan(log):
    """Measures, refits and measures again. Returns the new positions, the moved mask and the failures."""
    fails = []; band = float(json.load(open(arg('--map')))['neck_refit']['band_cm'])
    face, target, body = mesh(arg('--face')), mesh(arg('--target')), mesh(arg('--body'))
    log(report('before', gaps(face, face['P'], body)))
    new, moved, dist, onring, st = refit(face, target, body, band)
    log(f'refit: {st["ring"]} ring vertices (welded) moved {st["move_min"]:.4f} to {st["move_max"]:.4f} cm onto the target ring '
        f'({st["target"]} vertices, ' + ('each on the target vertex nearest in angle, at most %.2f degrees away' % st['snap'] if st['snap'] is not None
        else 'each at its own angle') + f'); {st["band"]} band vertices within {band} cm; {int(moved.sum())} of {len(new)} vertices move')
    after = gaps(face, new, body); log(report('after', after))
    if after['face_to_body'].max() > GAP_CM or after['body_to_face'].max() > GAP_CM: fails.append('gap after the refit over %.2f cm' % GAP_CM)
    out_move = float(np.abs(new[~moved] - face['P'][~moved]).max())
    log(f'largest move outside the ring and band: {out_move} cm')
    if out_move != 0.0: fails.append('a vertex outside the band moved')
    slot_of = np.concatenate([np.full(face['g'][0]['accessors'][p['attributes']['POSITION']]['count'], p.get('material', -1))
                              for p in face['g'][0]['meshes'][0]['primitives']])
    log('moved vertices per glb material:', dict(collections.Counter(int(x) for x in slot_of[moved])))
    return face, new, moved, fails

# ---- build (Blender 5.x) ----
def render_source(P, uv, N, R):
    """For each glb vertex (P UE cm, uv UV0, N normal in UE axes), the render vertex of R (verify.read_sbav) at its spot
    (0.001 cm) with its UV0 (1e-4), then the nearest normal; -1 where none is."""
    src = np.full(len(P), -1)
    for s0 in range(0, len(P), 512):
        d = np.sqrt(((P[s0:s0 + 512, None] - R['P'][None]) ** 2).sum(-1))
        ok = (d < 0.001) & (np.abs(uv[s0:s0 + 512, None] - R['UV'][None]).max(-1) < 1e-4)
        cost = np.where(ok, np.abs(N[s0:s0 + 512, None] - R['N'][None]).max(-1), np.inf)
        j = cost.argmin(1); src[s0:s0 + 512] = np.where(np.isfinite(cost[np.arange(len(j)), j]), j, -1)
    return src
def game_deltas(me, face, log, FAIL):
    """eve-extract's glb keeps the morph delta of vertices at one spot on one of them and gives the others none (on
    CH_M_NA_961_Facial 640 vertices are off by up to 2.46 cm against SB's render data). Each shape key takes its deltas
    from the game mesh's render data instead: --sbav, eve-extract's avatar file of the same mesh."""
    import importlib.util
    spec = importlib.util.spec_from_file_location('sbo_verify', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'verify.py'))
    V = importlib.util.module_from_spec(spec); spec.loader.exec_module(V)
    R = V.read_sbav(arg('--sbav')); g = face['g']
    src = render_source(face['P'], raw(g, 'TEXCOORD_0').astype(float), raw(g, 'NORMAL').astype(float)[:, [0, 2, 1]], R)
    if (src < 0).any(): FAIL.append(f'{int((src < 0).sum())} glb vertices have no render vertex in --sbav'); return
    C3 = np.diag([1.0, -1.0, 1.0]); kb = me.shape_keys.key_blocks; nv = len(src)
    b0 = np.zeros(nv * 3); kb[0].data.foreach_get('co', b0); b0 = b0.reshape(-1, 3)
    _, inv, cnt = np.unique(raw(g, 'POSITION'), axis=0, return_inverse=True, return_counts=True)
    lone = cnt[inv.ravel()] == 1                                   # the glb's deltas are sound where no other vertex shares the spot
    kept, changed = 0.0, 0
    for k in kb[1:]:
        if k.name not in R['D']: FAIL.append(f'morph {k.name} is not in --sbav'); continue
        kc = np.zeros(nv * 3); k.data.foreach_get('co', kc); D = kc.reshape(-1, 3) - b0
        Dn = R['D'][k.name][src] @ C3 / 100.0                     # UE cm -> Blender m
        has = lone & (np.abs(D).max(1) > 0)
        if has.any(): kept = max(kept, float(np.abs(D[has] - Dn[has]).max()) * 100)
        changed += int((np.abs(D - Dn).max(1) * 100 > 1e-4).sum()); k.data.foreach_set('co', (b0 + Dn).ravel())
    log(f'morph deltas from the render data: {changed} vertex deltas changed; on the vertices alone at their spot the glb\'s '
        f'deltas differ from them by at most {kept:.5f} cm')
    if kept > 1e-3: FAIL.append(f'the glb deltas of lone vertices differ from the render data by {kept} cm')

def build():
    from mathutils import Matrix, Vector
    import importlib.util
    from bpy_extras.io_utils import axis_conversion
    OUT = arg('--out'); os.makedirs(OUT, exist_ok=True)
    LOG = open(os.path.join(OUT, 'neckfit.log'), 'w')
    def log(*a):
        s = ' '.join(str(x) for x in a); print(s); LOG.write(s + '\n'); LOG.flush()
    MAP = json.load(open(arg('--map'))); SPEC = MAP['face']
    face, NEW, MOVED, FAIL = plan(log)

    C3 = np.diag([1.0, -1.0, 1.0])
    def bl(ue): return (ue @ C3 / 100.0)   # UE cm -> Blender m
    def bl_matrix(W):
        R = C3 @ W[:3, :3] @ C3; R = R / np.linalg.norm(R, axis=0)
        if np.linalg.det(R) < 0: R = -R
        M = Matrix.Identity(4)
        for r in range(3):
            for c in range(3): M[r][c] = R[r, c]
        M.translation = Vector(C3 @ W[:3, 3] / 100.0); return M

    before_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=arg('--face'), bone_heuristic='TEMPERANCE', guess_original_bind_pose=False)
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    ob = [o for o in new_objs if o.type == 'MESH'][0]; me = ob.data; nv = len(me.vertices)
    if nv != len(NEW): sys.exit(f'glb has {len(NEW)} vertices, Blender {nv}')
    # positions: the glb bytes (Blender's importer bakes scaled joints into vertices), then the refit; shape keys move alike
    co = np.zeros(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    if me.shape_keys: game_deltas(me, face, log, FAIL)
    d = bl(NEW) - co
    cn0 = None
    if me.has_custom_normals:
        cn0 = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get('vector', cn0); cn0 = cn0.reshape(-1, 3)
    me.vertices.foreach_set('co', bl(NEW).ravel())
    def key_deltas():
        kb = me.shape_keys.key_blocks; b0 = np.zeros(nv * 3); kb[0].data.foreach_get('co', b0); out = []
        for k in kb[1:]:
            kc = np.zeros(nv * 3); k.data.foreach_get('co', kc); out.append((kc - b0).astype(np.float32))
        return out
    deltas0 = key_deltas() if me.shape_keys else []
    if me.shape_keys:
        for kb in me.shape_keys.key_blocks:
            kc = np.zeros(nv * 3); kb.data.foreach_get('co', kc); kb.data.foreach_set('co', (kc.reshape(-1, 3) + d).ravel())
    me.update()
    if me.shape_keys:   # every morph keeps its delta from the basis (Blender stores keys as float32 positions)
        dk = max(float(np.abs(a - b).max()) for a, b in zip(deltas0, key_deltas())) * 100.0
        log(f'shape keys: {len(deltas0)}, largest delta change {dk:.6f} cm')
        if dk > 1e-4: FAIL.append(f'a shape key delta changed by {dk} cm')
        del deltas0
    # custom normals of the band and ring: turned by the turn of the surface normal there (area weighted, welded)
    def vnormals(P):
        T = face['T']; fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); wid = weld(face['P'])
        acc = np.zeros((wid.max() + 1, 3))
        for k in range(3): np.add.at(acc, wid[T[:, k]], fn)
        n = acc[wid]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    if cn0 is not None:
        n0, n1 = vnormals(face['P']), vnormals(NEW)
        lv = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', lv)
        cn1 = cn0.copy(); turned = 0
        for li in np.nonzero(MOVED[lv])[0]:
            a, b = n0[lv[li]] @ C3, n1[lv[li]] @ C3; v = np.cross(a, b); s = np.linalg.norm(v)
            if s < 1e-9: continue
            K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]) / s; t = np.arctan2(s, a @ b)
            cn1[li] = (np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K) @ cn0[li]; turned += 1
        me.normals_split_custom_set(cn1.tolist()); me.update()
        cn2 = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get('vector', cn2); cn2 = cn2.reshape(-1, 3)
        far = ~MOVED[lv]; e_out = float(np.abs(cn2[far] - cn0[far]).max()); e_in = float(np.abs(cn2 - cn1).max())
        tilt = float(np.degrees(np.arccos(np.clip((n0[MOVED] * n1[MOVED]).sum(1), -1, 1))).max())
        log(f'normals: {turned} band and ring corners turned (largest surface turn {tilt:.2f} degrees); error {e_in:.5f}, '
            f'outside the band {e_out:.5f}')
        if e_in > 1e-2 or e_out > 1e-2: FAIL.append('custom normals were not kept')

    # armature: the face's own bones and ref pose
    loc, W = face['loc'], face['W']
    for o in new_objs:
        if o.type == 'ARMATURE': bpy.data.objects.remove(o)
    for mo in list(ob.modifiers): ob.modifiers.remove(mo)
    arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); eb = {}
    order = []
    def visit(n):
        if n in eb: return
        pn = loc[n][0]
        if pn: visit(pn)
        b = arm.data.edit_bones.new(n); b.length = 0.02
        if pn: b.parent = eb[pn]
        b.matrix = bl_matrix(W[n]); eb[n] = b; order.append(n)
    for n in loc: visit(n)
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.parent = arm; ob.matrix_world = Matrix.Identity(4)
    mo = ob.modifiers.new('Armature', 'ARMATURE'); mo.object = arm
    ob.vertex_groups.clear(); vg = {n: ob.vertex_groups.new(name=n) for n in order}
    for v in range(nv):
        for n, x in zip(face['names'][v], face['w'][v]):
            if x > 0: vg[n].add([v], float(x), 'ADD')
    # vertex colours straight from the glb bytes: UE stores uint8(255 * value), so value = (byte + 0.5) / 255
    cols = raw(face['g'], 'COLOR_0').astype(float)
    for c in list(me.color_attributes): me.color_attributes.remove(c)
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', ((cols + 0.5) / 255.0).ravel())
    while len(me.uv_layers) > SPEC['uv_sets']: me.uv_layers.remove(me.uv_layers[-1])
    # material slots in the game's order, each glb material to the slot whose path ends in its name
    gm_names = [m.get('name', '') for m in face['g'][0]['materials']]
    want = [s for s, _ in SPEC['slots']]
    slot_of_glb = {}
    for k, nmat in enumerate(gm_names):
        hit = [i for i, (_, p) in enumerate(SPEC['slots']) if p.rsplit('/', 1)[1] == nmat]
        if len(hit) != 1: FAIL.append(f'glb material {nmat}: {len(hit)} slots of the map end in its name')
        else: slot_of_glb[k] = hit[0]
    bl_to_slot = {}
    for i, m in enumerate(me.materials):
        base = m.name.split('.')[0] if m else ''
        if base in gm_names and gm_names.index(base) in slot_of_glb: bl_to_slot[i] = slot_of_glb[gm_names.index(base)]
        else: FAIL.append(f'Blender material {m.name if m else None} has no slot')
    mi = np.zeros(len(me.polygons), int); me.polygons.foreach_get('material_index', mi)
    mi = np.array([bl_to_slot.get(i, 0) for i in mi]); me.polygons.foreach_set('material_index', mi)
    for m in list(me.materials):
        if m: m.name = '_glb_' + m.name
    while len(me.materials) < len(want): me.materials.append(None)
    for i, s in enumerate(want): me.materials[i] = bpy.data.materials.get(s) or bpy.data.materials.new(s)
    ob.name = me.name = SPEC['asset']

    # self-check
    for v in me.vertices:
        s = sum(g.weight for g in v.groups)
        if abs(s - 1) > 1e-4 or len(v.groups) > 8: FAIL.append(f'vertex {v.index} sum {s:.5f} with {len(v.groups)} influences'); break
    if [m.name for m in me.materials] != want: FAIL.append(f'material slots {[m.name for m in me.materials]}')
    if len(me.uv_layers) != SPEC['uv_sets']: FAIL.append(f'{len(me.uv_layers)} UV sets')
    keys = [k.name for k in me.shape_keys.key_blocks][1:] if me.shape_keys else []
    tn = face['g'][0]['meshes'][0].get('extras', {}).get('targetNames') or []
    ntg = len(face['g'][0]['meshes'][0]['primitives'][0].get('targets', []))
    if len(keys) != ntg or (tn and keys != tn): FAIL.append(f'{len(keys)} shape keys, glb has {ntg}')
    tri = collections.Counter(p.material_index for p in me.polygons)
    stats = {'verts': nv, 'tris': len(me.polygons), 'tris_per_slot': [tri.get(i, 0) for i in range(len(want))],
             'colors_unique': int(len(np.unique(cols, axis=0))), 'shape_keys': keys}

    # ---- FBX export (sbfbx_5, the settings rebind.py uses) ----
    sbd = os.path.join(arg('--sbfbx'), 'io_scene_fbx')
    spec = importlib.util.spec_from_file_location('sbfbx5', os.path.join(sbd, '__init__.py'), submodule_search_locations=[sbd])
    mod = importlib.util.module_from_spec(spec); sys.modules['sbfbx5'] = mod; spec.loader.exec_module(mod)
    from sbfbx5 import export_fbx_bin
    class Op:
        def report(self, t, m): log('REPORT', t, m)
    class Ctx:
        def __init__(self, sel): self.selected_objects = sel
        def __getattr__(self, k): return getattr(bpy.context, k)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'neckfit.blend'))
    bpy.context.scene.unit_settings.scale_length = 0.01
    arm.scale = (100, 100, 100); bpy.context.view_layer.update()
    with bpy.context.temp_override(selected_objects=[arm, ob], selected_editable_objects=[arm, ob], active_object=arm, object=arm):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    top = max((ob.matrix_world @ v.co).z for v in me.vertices); head = arm.data.bones['Bip001-Head'].head_local.z
    log(f'top {top:.2f} cm, Bip001-Head {head:.2f} cm after the x100')
    if not (50 < top < 300 and 50 < head < 300): FAIL.append(f'wrong scale after x100 (top {top}, head {head})')
    # Tangents: sbfbx_5 computes them for each UV layer in turn, then reads the last one for every tangent layer
    # (export_fbx_bin.py 1336-1356). SB faces keep data in UV1-3 that is constant over areas, so that last layer gives
    # noise: Unreal then splits vertices by tangent and the split copies lose their morph deltas (measured on this
    # face: tangents 75 degrees off the game's at the median, 1771 vertices off by up to 2.1 cm in a morph). Each
    # corner gets the game's tangent of its vertex instead (glb TANGENT), made square to the corner normal.
    lv = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', lv)
    cn = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get('vector', cn); cn = cn.reshape(-1, 3)
    tg = raw(face['g'], 'TANGENT').astype(float); tw = np.where(tg[:, 3] < 0, -1.0, 1.0)
    tl = np.stack([tg[:, 0], -tg[:, 2], tg[:, 1]], 1)[lv]   # glb -> Blender axes
    tl -= cn * (cn * tl).sum(1, keepdims=True); tl /= np.maximum(np.linalg.norm(tl, axis=1, keepdims=True), 1e-12)
    bl_ = tw[lv, None] * np.cross(cn, tl)
    swap = {b'Tangents': tl.ravel(), b'Binormals': bl_.ravel()}
    plain = export_fbx_bin.elem_data_single_float64_array
    used = collections.Counter()
    def tangent_layers(elem, name, value):
        if name in swap:
            v = np.asarray(value)
            if v.size != swap[name].size: FAIL.append(f'{name} layer of {v.size} values, {swap[name].size} expected')
            else: value = swap[name].astype(v.dtype).reshape(v.shape); used[name] += 1
        return plain(elem, name, value)
    export_fbx_bin.elem_data_single_float64_array = tangent_layers
    path = os.path.join(OUT, SPEC['asset'] + '.fbx')
    export_fbx_bin.save(Op(), Ctx([arm, ob]), filepath=path, use_selection=True, global_matrix=axis_conversion(to_forward='-Z', to_up='Y').to_4x4(),
        apply_unit_scale=True, global_scale=1.0, apply_scale_options='FBX_SCALE_NONE', axis_up='Y', axis_forward='-Z',
        object_types={'ARMATURE', 'MESH'}, use_mesh_modifiers=False, add_leaf_bones=False, primary_bone_axis='Y',
        secondary_bone_axis='X', use_armature_deform_only=False, armature_nodetype='NULL', path_mode='AUTO',
        embed_textures=False, bake_anim=False, mesh_smooth_type='FACE', use_tspace=True, use_custom_props=False,
        colors_type='LINEAR', prioritize_active_color=False,
        stellar_blade_fix=True, stellar_blade_skeleton='EVE', stellar_blade_show_log=False)
    export_fbx_bin.elem_data_single_float64_array = plain
    if used[b'Tangents'] != SPEC['uv_sets'] or used[b'Binormals'] != SPEC['uv_sets']: FAIL.append(f'tangent layers written: {dict(used)}')
    log('fbx', path, os.path.getsize(path), 'with the game tangents of', len(np.unique(lv)), 'vertices')
    bones = [{'name': n, 'parent': loc[n][0], 't': [float(x) for x in loc[n][1][0]], 'q': [float(x) for x in loc[n][1][1]],
              's': [float(x) for x in loc[n][1][2]], 'source': 'face', 'rule': 'face ref pose', 'world': [float(x) for x in W[n][:3, 3]],
              'kaya': None, 'kaya_len': None} for n in order]
    bind = os.path.join(OUT, 'face.bind.npy'); np.save(bind, NEW)
    manifest = {'character': MAP['character'], 'dest': MAP['dest'], 'skeleton': '/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Skeleton',
                'rest': 'face', 'bones': bones,
                'parts': {'face': dict(stats, asset=SPEC['asset'], fbx=path, slots=SPEC['slots'], uv_sets=SPEC['uv_sets'],
                                       source=os.path.abspath(arg('--face')), bind_positions=bind)}}
    json.dump(manifest, open(os.path.join(OUT, 'manifest.json'), 'w'), indent=1)
    log('stats', {k: v for k, v in stats.items() if k != 'shape_keys'}, 'shape keys', len(keys))
    if FAIL:
        for f in FAIL[:40]: log('FAIL', f)
        log('SELF-CHECK FAILED', len(FAIL)); LOG.close(); sys.exit(1)
    log('SELF-CHECK OK'); LOG.close()

if __name__ == '__main__':
    if bpy is not None: build()
    elif '--check' in A: check_mode()
    elif '--map' in A: sys.exit(1 if plan(print)[3] else 0)
    else: sys.exit('run under Blender to build, with --map to plan without writing, or with --check to measure')
