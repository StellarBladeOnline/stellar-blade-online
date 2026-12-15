# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# neckband.py - cuts a neck band out of a character body for SB's suits worn over that hidden body on the menu stage
# (characters/stage.lua fit mode). EVE's suits start their skin on the lowest ring of EVE's face CH_P_EVE_Face_Jali3:
# her face draws her neck. A character whose face ring sits higher (Lily's ends 2.5 to 4.1 cm above it) shows no neck there.
# The band fills it: the body's skin between her face's lowest ring and EVE's face ring as it lands on her body.
#
#   blender -b --factory-startup --python-exit-code 1 -P neckband.py -- --body <body glb> --face <face glb>
#     --target <CH_P_EVE_Face_Jali3 glb> --map <bonemaps/<id>.json> --sbfbx <folder holding io_scene_fbx of sbfbx_5>
#     --out <folder>
#   python3 -I neckband.py --check --body <body glb> --face <face glb> --target <target face glb> [--band <band glb>]
#
# Every ring is measured where it lands on the body: the face and the target are master-posed on it (neckfit.py's land).
# The band's top is the body's neck opening, the ring the face sits on. Its bottom is the ring of body vertices that
# lies nearest the target ring: the body's skin slot is walked ring by ring from the opening (edge steps, welded at
# 0.001 cm) and the walk whose lower loop has the smallest largest distance to the target ring wins. neckfit.py's ring
# move puts that loop onto the target ring (same count: vertex on vertex) and fades the move over FADE_CM. UVs, colours
# and the skin slot stay the body's. The normals turn with the surface. Weights: the top ring keeps the body's (they
# equal the face ring's). The bottom ring takes the target ring's (every SB suit tried weights that ring as EVE's face
# does). The vertices between blend the two by their place between the rings. With the body's own weights the bottom
# seam opens by 0.78 cm in posetest.py's head turn on Lily (Artemis), since her body weights that ring to Bip001-Neck,
# Bip001-Spine2 and the trapezius. The suits weight it to Bip001-Neck alone.
# The head turn is posetest.py's "head turn 60" on the body's ref pose: Bip001-Neck, then Bip001-Head, each turned 30
# degrees about the up axis (Bip001-Pelvis to Bip001-Head) at its own joint. Both seams are measured in it as at rest.
# The build writes <asset>.fbx (sbfbx_5, the body's tangents: band_tangents()), <asset>.bind.npy (the body's vertices
# with the band's moved, UE cm, glb order, for verify.py), <asset>.log and its part in manifest.json for
# unreal/import_cook.py, added to the parts already there. It exits 1 when a seam gap is over GAP_CM at rest or
# POSE_CM in the head turn (posetest.py's seam limit), or when its self-check fails; the manifest is then not touched.
# The check mode prints the face ring over the target ring (the band is needed when it sits higher), then the band's
# plan, or with --band the seams of a band glb (a re-extracted one too). It exits 1 when a seam fails.
import sys, os, json, collections, importlib.util
import numpy as np
try:
    import bpy
except ImportError:
    bpy = None

_spec = importlib.util.spec_from_file_location('sbo_neckfit', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'neckfit.py'))
NF = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(NF)
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
def arg(k):
    if k not in A: sys.exit('missing ' + k)
    return A[A.index(k) + 1]
GAP_CM, POSE_CM, FADE_CM, TURN_DEG, MAXINF = 0.01, 0.05, 1.5, 30.0, 8
EVE_SKELETON = '/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Skeleton'

def mesh(path):
    """neckfit.py's mesh plus the glb material index of each vertex."""
    m = NF.mesh(path); j = m['g'][0]
    m['slot'] = np.concatenate([np.full(j['accessors'][p['attributes']['POSITION']]['count'], p.get('material', -1))
                                for p in j['meshes'][0]['primitives']])
    return m

def band_tangents(tg, rot):
    """The body's glb tangents (vertex rows, w in column 4) in Blender axes, each turned with its vertex's normal where
the band moves it (rot: vertex -> 3x3, Blender axes) and kept as stored elsewhere. Unreal draws an imported tangent as
it is, square to the normal or not (seam.py), so the band's frames stay the body's."""
    t = np.stack([tg[:, 0], -tg[:, 2], tg[:, 1]], 1)
    for v, R in rot.items(): t[v] = R @ t[v]
    return t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12)

def ring_of(m, Wb):
    """The lowest open loop of m as it lands on the bones Wb: positions in order, welded ids, the landing."""
    L, _ = NF.land(m['W'], Wb, m['names'], m['w'], m['P']); fl, wid, Q = NF.lowest_loop(m, L)
    return Q[fl], fl, wid, L

def head_turn(body):
    """posetest.py's 'head turn 60' on the body's ref pose: world 4x4 per bone."""
    W, loc = body['W'], body['loc']
    up = W['Bip001-Head'][:3, 3] - W['Bip001-Pelvis'][:3, 3]; up /= np.linalg.norm(up)
    K = np.array([[0, -up[2], up[1]], [up[2], 0, -up[0]], [-up[1], up[0], 0]]); t = np.radians(TURN_DEG)
    R = np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K
    def turn(p): M = np.eye(4); M[:3, :3] = R; M[:3, 3] = p - R @ p; return M
    def under(n, a):
        while n:
            if n == a: return True
            n = loc[n][0]
        return False
    Rn = turn(W['Bip001-Neck'][:3, 3]); Rh = turn((Rn @ W['Bip001-Head'])[:3, 3]) @ Rn
    return {n: (Rh if under(n, 'Bip001-Head') else Rn if under(n, 'Bip001-Neck') else np.eye(4)) @ W[n] for n in W}

def band_rings(band, P):
    """The band's two open loops (welded ids, top then bottom by mean height) and the welded ids."""
    lp, wid, Q = NF.loops(P, band['T']); Q = np.zeros((wid.max() + 1, 3)); Q[wid] = P
    if len(lp) != 2: return None, None, wid
    top, bot = sorted(lp, key=lambda l: -Q[l][:, 2].mean())
    return top, bot, wid

def seams(band, P, body, face, target, Wb):
    """Gaps (cm) of both seams with everything landed on the bones Wb: face ring to the band's top, the band's top to the
    face ring, the band's bottom to the target ring, the target ring to the band's bottom."""
    L, _ = NF.land(band['W'], Wb, band['names'], band['w'], P); top, bot, wid = band_rings(band, P)
    Q = np.zeros((wid.max() + 1, 3)); Q[wid] = L; fr, tr = ring_of(face, Wb)[0], ring_of(target, Wb)[0]
    return (NF.seg_dist(fr, Q[top]).max(), NF.seg_dist(Q[top], fr).max(), NF.seg_dist(Q[bot], tr).max(), NF.seg_dist(tr, Q[bot]).max()), L

def over(face, target, body):
    """Height (cm, along the target ring's plane normal) of the face ring over the target ring at each target ring
    vertex's angle; the largest gap from the target ring to the face ring. Both as they land on the body."""
    fr, tr = ring_of(face, body['W'])[0], ring_of(target, body['W'])[0]; F = NF.frame(tr)
    up = np.array([(NF.at_angle(F, fr, NF.angle(F, p)) - p) @ F[1] for p in tr])
    return up, NF.seg_dist(tr, fr).max(), len(fr), len(tr)

def stretch(T, P0, P1):
    """Edge length change in % (p99, max) between two placements of a triangle list."""
    e = np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0)
    l0, l1 = (np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1) for P in (P0, P1)); s = np.abs(l1[l0 > 1e-3] / l0[l0 > 1e-3] - 1) * 100
    return np.percentile(s, 99), s.max()

def plan(body, face, target):
    """The band: which skin, which ring walk, the moved positions, the blended weights, both seams at rest and in the
    head turn. Returns a dict; its 'fails' list is empty when the band passes."""
    out = {'fails': []}; fails = out['fails']
    up, gap, nf_, nt = over(face, target, body); out.update(up=up, gap=gap, face_n=nf_, target_n=nt)
    out['needs'] = bool(gap > GAP_CM and up.mean() > 0)
    if not out['needs']: return out
    fr = ring_of(face, body['W'])[0]; tr, tl, twid, TL = ring_of(target, body['W'])
    lp, wid, Q = NF.loops(body['P'], body['T']); op = min(lp, key=lambda l: np.linalg.norm(Q[l].mean(0) - fr.mean(0)))
    first = {w: v for v, w in reversed(list(enumerate(wid)))}
    sl = collections.Counter(int(body['slot'][first[w]]) for w in op)
    if len(sl) != 1: fails.append(f'the neck opening spans slots {dict(sl)}'); return out
    skin = out['skin'] = next(iter(sl))
    T = body['T'][body['slot'][body['T'][:, 0]] == skin]; t = wid[T]
    nb = collections.defaultdict(set)
    for a, b in np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]):
        if a != b: nb[a].add(b); nb[b].add(a)
    D = np.full(wid.max() + 1, 1 << 30); D[op] = 0; front = list(op); walks = []; seen = 0
    for d in range(1, 40):   # one ring of edges per step, until the lower loop is 2 cm under the target ring
        front = sorted({b for a in front for b in nb[a] if D[b] > d}); D[front] = d
        sel = T[(D[t] <= d).all(1)]
        if len(sel) == seen: break   # the skin slot ends here
        seen = len(sel); bl, bw, bq = NF.loops(body['P'], sel)
        if len(bl) != 2: break
        low = min(bl, key=lambda l: bq[l][:, 2].mean())
        walks.append((max(NF.seg_dist(bq[low], tr).max(), NF.seg_dist(tr, bq[low]).max()), d, sel))
        if bq[low][:, 2].mean() < tr[:, 2].min() - 2.0: break
    if not walks: fails.append('no closed ring walk below the neck opening'); return out
    out['score'], out['steps'], sel = min(walks, key=lambda x: x[0])
    vs = np.unique(sel); idx = np.full(len(body['P']), -1); idx[vs] = np.arange(len(vs))
    band = out['band'] = dict(P=body['P'][vs], T=idx[sel], W=body['W'], loc=body['loc'], names=body['names'][vs], w=body['w'][vs])
    out['vs'] = vs
    new, moved, dist, onring, st = NF.refit(band, target, body, FADE_CM); out.update(new=new, moved=moved, refit=st)
    top, bot, bwid = band_rings(band, new)
    if top is None: fails.append('the band has not two open loops'); return out
    ontop = np.isin(bwid, top); out['top_moved'] = float(np.abs(new[ontop] - band['P'][ontop]).max())
    if out['top_moved'] != 0.0: fails.append('the top ring moved')
    # weights: the top ring vertex and the target ring vertex nearest in angle, blended by the place between the rings
    Qn = np.zeros((bwid.max() + 1, 3)); Qn[bwid] = new; dt, db = NF.seg_dist(new, Qn[top]), NF.seg_dist(new, Qn[bot])
    s = np.where(dt + db > 0, dt / np.maximum(dt + db, 1e-12), 0.0)
    def nearest(F, cands):
        a = np.array([NF.angle(F, p) for p in new]); c = np.array([NF.angle(F, p) for p in cands])
        return np.abs((a[:, None] - c[None] + np.pi) % (2 * np.pi) - np.pi).argmin(1)
    tv = np.array([np.nonzero(bwid == w)[0][0] for w in top]); kt = tv[nearest(NF.frame(Qn[top]), new[tv])]
    tgv = np.array([np.nonzero(twid == w)[0][0] for w in tl]); kg = tgv[nearest(NF.frame(tr), TL[tgv])]
    bones = sorted(set(band['names'][band['w'] > 0]) | set(target['names'][tgv][target['w'][tgv] > 0]))
    if set(bones) - set(body['W']): fails.append(f'weight bones the body lacks: {sorted(set(bones) - set(body["W"]))}')
    bi = {n: i for i, n in enumerate(bones)}; M = np.zeros((len(new), len(bones)))
    for names, w, rows, f in ((band['names'], band['w'], kt, 1 - s), (target['names'], target['w'], kg, s)):
        for k in range(names.shape[1]):
            ok = w[rows, k] > 0; np.add.at(M, (np.nonzero(ok)[0], [bi[n] for n in names[rows, k][ok]]), (w[rows, k] * f)[ok])
    o = np.argsort(-M, 1, kind='stable')[:, :MAXINF]; ww = np.take_along_axis(M, o, 1); ww /= ww.sum(1, keepdims=True)
    out['names'], out['w'] = np.array(bones)[o], ww
    nb_ = dict(band, names=out['names'], w=ww)
    out['rest'], _ = seams(nb_, new, body, face, target, body['W'])
    Wp = head_turn(body); out['turn'], BL = seams(nb_, new, body, face, target, Wp)
    out['turn_kept'], BK = seams(band, new, body, face, target, Wp)
    out['stretch'], out['stretch_kept'] = stretch(band['T'], new, BL), stretch(band['T'], new, BK)
    if max(out['rest']) > GAP_CM: fails.append('a seam gap at rest over %.2f cm' % GAP_CM)
    if max(out['turn']) > POSE_CM: fails.append('a seam gap in the head turn over %.2f cm' % POSE_CM)
    return out

def report(name, pl):
    up = pl['up']; r = [f'{name}: face ring {pl["face_n"]} vertices over the target ring ({pl["target_n"]}, as they land): height '
                        f'{up.min():.3f} to {up.max():.3f} cm (mean {up.mean():.3f}), gap target to face max {pl["gap"]:.4f} cm: '
                        + ('band needed' if pl['needs'] else 'no band needed')]
    if 'rest' in pl:
        st = pl['refit']; f = lambda g: f'face to band {g[0]:.4f}, band to face {g[1]:.4f}; band to target {g[2]:.4f}, target to band {g[3]:.4f} cm'
        r += [f'{name}: band from slot {pl["skin"]}, {pl["steps"]} ring steps, {len(pl["vs"])} vertices, {len(pl["band"]["T"])} triangles; '
              f'its lower loop was {pl["score"]:.4f} cm off the target ring at most',
              f'{name}: ring move: {st["ring"]} vertices onto the target ring\'s {st["target"]}, ' + (f'each on the target vertex nearest '
              f'in angle (at most {st["snap"]:.2f} degrees apart)' if st['snap'] is not None else 'each at its own angle') +
              f', by {st["move_min"]:.4f} to {st["move_max"]:.4f} cm; '
              f'{st["band"]} vertices in the {FADE_CM} cm fade; top ring moved {pl["top_moved"]:.6f} cm',
              f'{name}: seams at rest: {f(pl["rest"])}',
              f'{name}: seams in the head turn: {f(pl["turn"])}',
              f'{name}: head turn with the body\'s own weights kept: {f(pl["turn_kept"])}',
              f'{name}: band edge stretch in the head turn p99 {pl["stretch"][0]:.2f} % max {pl["stretch"][1]:.2f} %; '
              f'with the body\'s own weights p99 {pl["stretch_kept"][0]:.2f} % max {pl["stretch_kept"][1]:.2f} %']
    return r + [f'{name}: FAIL {x}' for x in pl['fails']]

def check_mode():
    body, face, target = mesh(arg('--body')), mesh(arg('--face')), mesh(arg('--target'))
    name = os.path.basename(arg('--body'))[:-4]
    if '--band' in A:
        b = mesh(arg('--band'))
        rest, _ = seams(b, b['P'], body, face, target, body['W']); turn, _ = seams(b, b['P'], body, face, target, head_turn(body))
        f = lambda g: f'face to band {g[0]:.4f}, band to face {g[1]:.4f}; band to target {g[2]:.4f}, target to band {g[3]:.4f} cm'
        print(f'{os.path.basename(arg("--band"))[:-4]} on {name}: seams at rest: {f(rest)}\n'
              f'{os.path.basename(arg("--band"))[:-4]} on {name}: seams in the head turn: {f(turn)}')
        sys.exit(1 if max(rest) > GAP_CM or max(turn) > POSE_CM else 0)
    pl = plan(body, face, target); print('\n'.join(report(name, pl))); sys.exit(1 if pl['fails'] else 0)

# ---- build (Blender 5.x) ----
def build():
    from mathutils import Matrix, Vector
    from bpy_extras.io_utils import axis_conversion
    MAP = json.load(open(arg('--map'))); SPEC = MAP['body']; OUT = arg('--out'); os.makedirs(OUT, exist_ok=True)
    asset = SPEC['asset'].rsplit('_Body', 1)[0] + '_Neck'
    LOG = open(os.path.join(OUT, asset + '.log'), 'w')
    def log(*a):
        s = ' '.join(str(x) for x in a); print(s); LOG.write(s + '\n'); LOG.flush()
    body, face, target = mesh(arg('--body')), mesh(arg('--face')), mesh(arg('--target'))
    pl = plan(body, face, target)
    for line in report(asset, pl): log(line)
    FAIL = list(pl['fails'])
    if not pl['needs'] or 'rest' not in pl:
        log('SELF-CHECK FAILED: no band built'); LOG.close(); sys.exit(1)
    g = body['g']; vs, band, new = pl['vs'], pl['band'], pl['new']; T = band['T']; nv = len(vs)
    gmat = g[0]['materials'][pl['skin']].get('name', '')
    slots = [s for s in SPEC['slots'] if s[1].rsplit('/', 1)[1].lower() == gmat.lower()]   # FNames compare without case
    if len(slots) != 1: FAIL.append(f'glb material {gmat}: {len(slots)} slots of the map end in its name'); slots = [[gmat, gmat]]
    C3 = np.diag([1.0, -1.0, 1.0])
    me = bpy.data.meshes.new(asset); me.from_pydata((new @ C3 / 100.0).tolist(), [], T.tolist()); me.update()
    me.shade_smooth()
    lv = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', lv)
    if len(me.polygons) != len(T) or len(me.vertices) != nv: FAIL.append(f'{len(me.vertices)} vertices, {len(me.polygons)} faces')
    for k in range(SPEC['uv_sets']):
        uv = NF.raw(g, f'TEXCOORD_{k}').astype(float)[vs][lv]; uv[:, 1] = 1.0 - uv[:, 1]
        me.uv_layers.new(name='UVMap' if k == 0 else f'UVMap.{k:03d}').data.foreach_set('uv', uv.ravel())
    cols = NF.raw(g, 'COLOR_0').astype(float)[vs]   # UE stores uint8(255 * value): value = (byte + 0.5) / 255
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', ((cols + 0.5) / 255.0).ravel())
    # normals: the glb's, turned in the ring and its fade by the turn of the surface there (as neckfit.py does)
    nrm = NF.raw(g, 'NORMAL').astype(float)[vs]; nrm = np.stack([nrm[:, 0], -nrm[:, 2], nrm[:, 1]], 1)   # glb -> Blender axes
    def vnormals(P):
        wid = NF.weld(band['P']); fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); acc = np.zeros((wid.max() + 1, 3))
        for k in range(3): np.add.at(acc, wid[T[:, k]], fn)
        n = acc[wid]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    n0, n1 = vnormals(band['P']), vnormals(new); want = nrm.copy(); rot = {}
    for v in np.nonzero(pl['moved'])[0]:
        a, b = n0[v] @ C3, n1[v] @ C3; x = np.cross(a, b); sn = np.linalg.norm(x)
        if sn < 1e-9: continue
        K = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]) / sn; th = np.arctan2(sn, a @ b)
        rot[v] = np.eye(3) + np.sin(th) * K + (1 - np.cos(th)) * K @ K; want[v] = rot[v] @ nrm[v]
    want /= np.linalg.norm(want, axis=1, keepdims=True)
    me.normals_split_custom_set(want[lv].tolist()); me.update()
    cn = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get('vector', cn); cn = cn.reshape(-1, 3)
    e_n = float(np.abs(cn - want[lv]).max()); log(f'normals: {int(pl["moved"].sum())} vertices turned with the surface; corner error {e_n:.5f}')
    if e_n > 1e-2: FAIL.append('custom normals were not kept')
    me.materials.append(bpy.data.materials.new(slots[0][0]))
    ob = bpy.data.objects.new(asset, me); bpy.context.scene.collection.objects.link(ob)
    # armature: the bones the weights use and their parents, at the body's ref pose
    loc, W = body['loc'], body['W']; used = set(pl['names'][pl['w'] > 0]); need = set()
    for n in used:
        while n and n not in need: need.add(n); n = loc[n][0]
    order = []
    def bl_matrix(Wn):
        R = C3 @ Wn[:3, :3] @ C3; R = R / np.linalg.norm(R, axis=0)
        if np.linalg.det(R) < 0: R = -R
        M = Matrix.Identity(4)
        for r in range(3):
            for c in range(3): M[r][c] = R[r, c]
        M.translation = Vector(C3 @ Wn[:3, 3] / 100.0); return M
    arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); eb = {}
    def visit(n):
        if n in eb: return
        pn = loc[n][0]
        if pn: visit(pn)
        b = arm.data.edit_bones.new(n); b.length = 0.02
        if pn: b.parent = eb[pn]
        b.matrix = bl_matrix(W[n]); eb[n] = b; order.append(n)
    for n in loc:
        if n in need: visit(n)
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.parent = arm; mo = ob.modifiers.new('Armature', 'ARMATURE'); mo.object = arm
    vg = {n: ob.vertex_groups.new(name=n) for n in order}
    for v in range(nv):
        for n, x in zip(pl['names'][v], pl['w'][v]):
            if x > 0: vg[n].add([v], float(x), 'ADD')
    # self-check
    for v in me.vertices:
        s = sum(gr.weight for gr in v.groups)
        if abs(s - 1) > 1e-4 or len(v.groups) > MAXINF: FAIL.append(f'vertex {v.index} sum {s:.5f} with {len(v.groups)} influences'); break
    if [m.name for m in me.materials] != [slots[0][0]]: FAIL.append(f'material slots {[m.name for m in me.materials]}')
    if len(me.uv_layers) != SPEC['uv_sets']: FAIL.append(f'{len(me.uv_layers)} UV sets')
    stats = {'verts': nv, 'tris': len(me.polygons), 'tris_per_slot': [len(me.polygons)], 'colors_unique': int(len(np.unique(cols, axis=0))),
             'shape_keys': []}
    # FBX export: sbfbx_5 with the settings and the tangent fix of neckfit.py
    sbd = os.path.join(arg('--sbfbx'), 'io_scene_fbx')
    spec = importlib.util.spec_from_file_location('sbfbx5', os.path.join(sbd, '__init__.py'), submodule_search_locations=[sbd])
    mod = importlib.util.module_from_spec(spec); sys.modules['sbfbx5'] = mod; spec.loader.exec_module(mod)
    from sbfbx5 import export_fbx_bin
    class Op:
        def report(self, t, m): log('REPORT', t, m)
    class Ctx:
        def __init__(self, sel): self.selected_objects = sel
        def __getattr__(self, k): return getattr(bpy.context, k)
    bpy.context.scene.unit_settings.scale_length = 0.01
    arm.scale = (100, 100, 100); bpy.context.view_layer.update()
    with bpy.context.temp_override(selected_objects=[arm, ob], selected_editable_objects=[arm, ob], active_object=arm, object=arm):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    top = max((ob.matrix_world @ v.co).z for v in me.vertices); neck = arm.data.bones['Bip001-Neck'].head_local.z
    log(f'top {top:.2f} cm, Bip001-Neck {neck:.2f} cm after the x100')
    if not (50 < top < 300 and 50 < neck < 300): FAIL.append(f'wrong scale after x100 (top {top}, neck {neck})')
    # neckfit.py's tangent writer, with the body's tangents as band_tangents() gives them
    cn = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get('vector', cn); cn = cn.reshape(-1, 3)
    tg = NF.raw(g, 'TANGENT').astype(float)[vs]; tw = np.where(tg[:, 3] < 0, -1.0, 1.0); tl = band_tangents(tg, rot)[lv]
    swap = {b'Tangents': tl.ravel(), b'Binormals': (tw[lv, None] * np.cross(cn, tl)).ravel()}
    plain = export_fbx_bin.elem_data_single_float64_array; used_t = collections.Counter()
    def tangent_layers(elem, name, value):
        if name in swap:
            v = np.asarray(value)
            if v.size != swap[name].size: FAIL.append(f'{name} layer of {v.size} values, {swap[name].size} expected')
            else: value = swap[name].astype(v.dtype).reshape(v.shape); used_t[name] += 1
        return plain(elem, name, value)
    export_fbx_bin.elem_data_single_float64_array = tangent_layers
    path = os.path.join(OUT, asset + '.fbx')
    export_fbx_bin.save(Op(), Ctx([arm, ob]), filepath=path, use_selection=True, global_matrix=axis_conversion(to_forward='-Z', to_up='Y').to_4x4(),
        apply_unit_scale=True, global_scale=1.0, apply_scale_options='FBX_SCALE_NONE', axis_up='Y', axis_forward='-Z',
        object_types={'ARMATURE', 'MESH'}, use_mesh_modifiers=False, add_leaf_bones=False, primary_bone_axis='Y',
        secondary_bone_axis='X', use_armature_deform_only=False, armature_nodetype='NULL', path_mode='AUTO',
        embed_textures=False, bake_anim=False, mesh_smooth_type='FACE', use_tspace=True, use_custom_props=False,
        colors_type='LINEAR', prioritize_active_color=False,
        stellar_blade_fix=True, stellar_blade_skeleton='EVE', stellar_blade_show_log=False)
    export_fbx_bin.elem_data_single_float64_array = plain
    if used_t[b'Tangents'] != SPEC['uv_sets'] or used_t[b'Binormals'] != SPEC['uv_sets']: FAIL.append(f'tangent layers written: {dict(used_t)}')
    log('fbx', path, os.path.getsize(path))
    bind = os.path.join(OUT, asset + '.bind.npy'); full = body['P'].copy(); full[vs] = new; np.save(bind, full)
    bones = [{'name': n, 'parent': loc[n][0], 't': [float(x) for x in loc[n][1][0]], 'q': [float(x) for x in loc[n][1][1]],
              's': [float(x) for x in loc[n][1][2]], 'source': 'body', 'rule': 'body ref pose', 'world': [float(x) for x in W[n][:3, 3]],
              'kaya': None, 'kaya_len': None} for n in order]
    log('stats', {k: v for k, v in stats.items() if k != 'shape_keys'}, 'bones', order)
    if FAIL:
        for f in FAIL[:40]: log('FAIL', f)
        log('SELF-CHECK FAILED', len(FAIL)); LOG.close(); sys.exit(1)
    mp = os.path.join(OUT, 'manifest.json')
    man = json.load(open(mp)) if os.path.exists(mp) else {'character': 'neck bands', 'dest': MAP['dest'], 'skeleton': EVE_SKELETON,
                                                          'rest': 'body', 'bones': bones, 'parts': {}}
    if man['dest'] != MAP['dest']: log('SELF-CHECK FAILED: manifest.json holds', man['dest']); LOG.close(); sys.exit(1)
    man['parts'][MAP['character']] = dict(stats, asset=asset, fbx=path, slots=slots, uv_sets=SPEC['uv_sets'], bones=bones,
                                          source=os.path.abspath(arg('--body')), bind_positions=bind)
    json.dump(man, open(mp, 'w'), indent=1)
    log('SELF-CHECK OK'); LOG.close()

if __name__ == '__main__':
    if bpy is not None: build()
    elif '--check' in A: check_mode()
    else: sys.exit('run under Blender to build, or with --check to measure')
