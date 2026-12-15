# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# verify.py - offline checks of a zSBO_Characters_P container against the manifest rebind.py wrote. No game run, no
# write in the game folder.
#
#   python3 -I verify.py --manifest <rebind out>/manifest.json --pak <folder with zSBO_Characters_P.*>
#     --paks <game SB/Content/Paks> --eve-extract <binary> --usmap <file> --oodle <file> --retoc <binary>
#     --cooked <project>/Saved/Cooked/LinuxNoEditor --pak-index <list of the game's pak files> --work <folder>
#
# It mounts a view of the game's base containers plus ours under ~mods (symbolic links in --work), reads each mesh
# back with eve-extract (json and glb) and checks: skeleton path, bone names and parents against the manifest and
# against the game's own skeleton (read from the game's paks in the same run), each bone's local transform against
# the manifest (rotation, mirror, breast bones, character positions; for a rest=eve build, each bone placed by her
# length or the length the map's 'lengths' block sets: that length, along the game skeleton's ref translation; each
# bone of the manifest's 'lengths' at its set length), the local transform of each bone the manifest
# took from the skeleton against the game's skeleton, morph names, each render vertex's morph deltas against the game
# mesh's render vertex it comes from (eve-extract's avatar mode, which keeps vertices at one spot apart), material
# slots, vertex, triangle and colour data, the container's package list (every path under SBO's folder, the pak holds
# every SBO character), package flags and imports. A part with its own skeleton and bones (the hair) is checked against
# those.
# A skin manifest (skinbake.py's, with "mics" and "textures") is read back from the pak the same way, with each master
# its MICs chain to read from the game's paks in the same run. Per MIC: no static permutation flag, no static
# parameter, no inline shader map, no base property override, no PhysMaterial, its parent, its profile with the
# override (a cloth MIC of skinbake.py's cloth mode only where its entry has one), exactly the manifest's values as
# global parameters (1e-6; a cloth MIC's base colour under the entry's ParameterInfo, a layer one among the cached layer
# parameters of its cloth MI read from the game's paks), only names of the master's runtime list, each
# role the master has set under its name (skinbake.py's table: BakedNormal and DMSE on MA_HumanSkin_Ver01), none of the
# suit's own features (stockings, skin cut, glow, blood, MaskTexture), the
# master's referenced textures as CachedReferencedTextures (another order is a note), an export bundle under 32 KB (a
# MIC with a permutation of its own is over 70 KB in SB, ours without one about 10 KB). Per map: size, pixel format, every mip from the first, sRGB,
# compression, LOD group and LOD bias. A base colour of a DXT5 EVE texture must be DXT5 (its alpha is a masked suit's skin cut). Each package's flags and imports, ours included (an import of SBO's folder must be in our
# container). The texels are not decoded here.
# Exit 1 on any failure.
import os, sys, json, struct, subprocess, tempfile, re, collections
import numpy as np
import importlib.util
_spec = importlib.util.spec_from_file_location('sbo_skinbake_verify', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'skinbake.py'))
SB = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(SB)   # its role table per master and the suit's features

FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

def read_glb(path):
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]
    return json.loads(b[20:20 + n]), b, 20 + n + 8
def raw(g, attr):
    j, b, base = g; out = []
    for p in j['meshes'][0]['primitives']:
        a = j['accessors'][p['attributes'][attr]]; bv = j['bufferViews'][a['bufferView']]
        comps = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        dt = np.dtype({5126: '<f4', 5121: 'u1', 5123: '<u2'}[a['componentType']])
        out.append(np.ndarray((a['count'], comps), dt, b, base + bv.get('byteOffset', 0) + a.get('byteOffset', 0),
                              (bv.get('byteStride') or comps * dt.itemsize, dt.itemsize)))
    return np.concatenate(out)
def read_sbav(path):
    """eve-extract's avatar file (SBAVMESH v2): LOD0 render vertices as the game draws them (UE cm), the slot of each
    vertex's triangles and each morph's deltas by render vertex. Unlike the glb export it keeps every vertex at one
    spot apart, each with its own delta."""
    b = open(path, 'rb').read(); at = [8]
    def u32():
        at[0] += 4; return struct.unpack_from('<I', b, at[0] - 4)[0]
    def name():
        n = struct.unpack_from('<H', b, at[0])[0]; at[0] += 2 + n; return b[at[0] - n:at[0]].decode()
    if b[:8] != b'SBAVMESH' or u32() != 2: raise ValueError('not SBAVMESH v2: ' + path)
    for _ in range(u32()): name(); at[0] += 4 + 40                   # bone: parent, rotation, translation, scale
    nv = u32(); V = np.frombuffer(b, np.dtype([('p', '<f4', 3), ('n', '<f4', 3), ('uv', '<f4', 2), ('bi', '<u2', 4), ('bw', '<f4', 4)]), nv, at[0])
    at[0] += V.nbytes; ni = u32(); I = np.frombuffer(b, '<u4', ni, at[0]); at[0] += 4 * ni
    slot = np.full(nv, '', object)
    for _ in range(u32()):
        nm = name(); first, faces = u32(), u32(); slot[I[first:first + 3 * faces]] = nm
    D = {}
    for _ in range(u32()):
        nm = name(); n = u32(); r = np.frombuffer(b, np.dtype([('i', '<u4'), ('d', '<f4', 3), ('nd', '<f4', 3)]), n, at[0]); at[0] += r.nbytes
        D[nm] = np.zeros((nv, 3)); D[nm][r['i']] = r['d']
    return dict(P=V['p'].astype(float), N=V['n'].astype(float), UV=V['uv'].astype(float), slot=slot, D=D)
def morph_check(game, pak, spot):
    """Each render vertex of the rebuilt mesh against the game mesh's render vertex it comes from: its spot (spot: where
    each game vertex sits in the rebuilt mesh, UE cm), slot, UV0, then the nearest normal. Every morph delta must stay
    within 0.01 cm. A check by position alone takes the best of the vertices at one spot and misses one without its
    delta. Returns (largest difference in cm, (morph, vertex)), the vertices off by more than 0.01 cm, the vertices whose
    game candidates tie and differ in delta (the best one counts) and the vertices with no game vertex."""
    names = [n for n in pak['D'] if n in game['D']]
    if not names: return (0.0, None), 0, 0, 0
    GD = np.stack([game['D'][n] for n in names]); PD = np.stack([pak['D'][n] for n in names])   # (morphs, vertices, 3)
    use_slot = set(pak['slot']) <= set(game['slot'])
    worst, where, over, tied, lost = 0.0, None, 0, 0, 0
    for s0 in range(0, len(pak['P']), 512):
        near = np.sqrt(((pak['P'][s0:s0 + 512, None] - spot[None]) ** 2).sum(-1)) < 0.005
        for r in range(near.shape[0]):
            i = s0 + r; c = np.nonzero(near[r])[0]
            if use_slot: c = c[game['slot'][c] == pak['slot'][i]]
            c = c[np.abs(game['UV'][c] - pak['UV'][i]).max(1) < 1e-4]
            if not len(c): lost += 1; continue
            score = np.abs(game['N'][c] - pak['N'][i]).max(1); c = c[score <= score.min() + 0.05]
            e = np.linalg.norm(GD[:, c] - PD[:, i:i + 1], axis=2).max(0)
            if len(c) > 1 and np.linalg.norm(GD[:, c] - GD[:, c[:1]], axis=2).max() > 0.01: tied += 1
            k = int(e.argmin()); over += e[k] > 0.01
            if e[k] > worst:
                worst = float(e[k]); where = (names[int(np.linalg.norm(GD[:, c[k]] - PD[:, i], axis=1).argmax())], i)
    return (worst, where), over, tied, lost
def qmat(x, y, z, w):
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
def trs(t, q, s):
    M = np.eye(4); M[:3, :3] = qmat(*q) @ np.diag(s); M[:3, 3] = t; return M
def glb_bones(g):
    j = g[0]; nodes = j['nodes']; joints = j['skins'][0]['joints']; js = set(joints)
    par = {c: i for i, nd in enumerate(nodes) for c in nd.get('children', [])}
    loc = {}
    for k in joints:
        nd = nodes[k]; q = nd.get('rotation', [0, 0, 0, 1]); t = nd.get('translation', [0, 0, 0]); s = nd.get('scale', [1, 1, 1])
        loc[nd['name']] = (nodes[par[k]]['name'] if par.get(k) in js else None,
                           trs(np.array([t[0], t[2], t[1]]) * 100, (q[0], q[2], q[1], -q[3]), np.array([s[0], s[2], s[1]])))
    W = {}
    def world(n):
        if n not in W: pn, L = loc[n]; W[n] = (world(pn) if pn else np.eye(4)) @ L
        return W[n]
    for n in loc: world(n)
    return loc, W

def listing(retoc, utoc):
    """retoc's listing of our container: exit code, the paths under SB/Content/ and each package's export bundle size."""
    r = subprocess.run([retoc, 'list', '--path', '--size', '--package', utoc], cwd=os.path.dirname(retoc), capture_output=True, text=True)
    rel = [p.split('SB/Content/', 1)[1] for p in re.findall(r'(\S*SB/Content/\S+)', r.stdout)]
    bundle = {m[2].split('SB/Content/', 1)[1]: int(m[1]) for m in re.finditer(r'ExportBundleData\s+(\d+)\s+(\S*SB/Content/\S+)', r.stdout)}
    return r.returncode, rel, bundle

def script_objects(retoc, paks):
    """The lower-case paths of the game's script objects (global.utoc)."""
    so = subprocess.run([retoc, 'print-script-objects', os.path.join(paks, 'global.utoc')], cwd=os.path.dirname(retoc),
                        capture_output=True, text=True).stdout
    entries, cur = {}, None
    for line in so.splitlines():
        if not line.startswith(' '): cur = [line.rstrip(':'), None]
        elif 'global_index' in line: entries[re.search(r'Some\((\d+)\)', line)[1]] = cur
        elif 'outer_index' in line:
            m = re.search(r'Some\((\d+)\)', line); cur[1] = m[1] if m else None
    def so_path(gid):
        nm, outer = entries[gid]; return nm if outer is None else so_path(outer) + '.' + nm
    return {so_path(x).lower() for x in entries}

def imports(uasset, script, files, ours):
    """A cooked package's flags, imports, imported packages and the imports found nowhere: a script object of the game,
    a package of the game (files: its pak index, lower case) or one of ours (ours: our container's paths under
    SB/Content/)."""
    b = open(uasset, 'rb').read(); at = [0]
    def i32():
        v = struct.unpack_from('<i', b, at[0])[0]; at[0] += 4; return v
    def fstr():
        n = i32()
        if n >= 0: s = b[at[0]:at[0] + n].rstrip(b'\0').decode('latin-1'); at[0] += n
        else: s = b[at[0]:at[0] - 2 * n].decode('utf-16-le').rstrip('\0'); at[0] += -2 * n
        return s
    assert i32() == -1641380927
    if i32() != -4: i32()
    i32(); i32(); nc = i32(); at[0] += nc * 20; i32(); fstr()
    flags = struct.unpack_from('<I', b, at[0])[0]; at[0] += 4
    ncount, noff = i32(), i32(); at[0] += 8; i32(); i32(); icount, ioff = i32(), i32()
    names = []; at[0] = noff
    for _ in range(ncount): names.append(fstr()); at[0] += 4
    imps = []
    for k in range(icount):
        _, _, cn, _, outer, on, onn = struct.unpack_from('<iiiiiii', b, ioff + 28 * k)
        imps.append((names[cn], outer, names[on] + (f'_{onn - 1}' if onn else '')))
    def ip(k):
        c, o, nm = imps[k]; return nm if o == 0 else ip(-o - 1) + '.' + nm
    mine = {('/game/' + x.lower()).rsplit('.', 1)[0] for x in ours}
    miss = []
    for k, (c, o, nm) in enumerate(imps):
        p = ip(k)
        if p.startswith('/Script/'):
            if p.lower() not in script: miss.append(p)
        elif o == 0:
            low = p.lower()
            stem = ('sb/content/' + low[6:]) if low.startswith('/game/') else ('engine/content/' + low[8:]) if low.startswith('/engine/') else low
            if stem + '.uasset' not in files and low not in mine: miss.append(p)
    pk = sorted({ip(k) for k, (c, o, nm) in enumerate(imps) if o == 0 and not ip(k).startswith('/Script/')})
    return flags, imps, pk, miss

def package(path):
    """An object path ('/Game/A/B.0', '/Game/A/B.B') as its package path."""
    folder, name = path.rsplit('/', 1)
    return folder + '/' + name.split('.', 1)[0]

def enum_value(v, default):
    return str(v if v is not None else default).split('::')[-1]

def master_facts(mat):
    """A master's referenced texture packages in order and its runtime parameter names per kind (eve-extract json)."""
    ce = mat['Properties']['CachedExpressionData']
    keys = {'scalars': 'RuntimeEntries', 'vectors': 'RuntimeEntries[1]', 'textures': 'RuntimeEntries[2]'}
    return ([package(t['ObjectPath']) if t else None for t in ce['ReferencedTextures']],
            {k: {p['Name'] for p in ce['Parameters'].get(x, {}).get('ParameterInfos', [])} for k, x in keys.items()})

# A permutation's inline shader maps make SB's smallest permuted MI 74248 bytes in the container. SB's MIs without one
# are 2.6 to 5.6 KB, cooked unversioned. Our tagged cook writes the same content in 10.2 to 10.5 KB (trial cook,
# 2026-12-10): each property carries its tag and name.
BUNDLE_MAX = 32768

def check_mic(js, e, master, bundle, cloth_mi=None):
    """(failures, notes) of a cooked MIC's eve-extract json against its manifest entry (skinbake.py's), its master's json
    and its export bundle size. The MIC must have no permutation of its own: no static permutation flag, no static
    parameter, no base property override. It must hold exactly the manifest's values as global parameters, its parent
    and its profile with the override, only names of the master's runtime list, each role of its master set under the
    master's name, none of the suit's own features and the master's referenced textures. A cloth MIC (skinbake.py's
    cloth mode) holds each texture under the manifest's ParameterInfo: a layer parameter must be among the cached layer
    parameters of cloth_mi, its cloth MI's json. It has the profile override only where its entry has one and sets the
    roles its entry names."""
    fails, notes = [], []
    o = [x for x in js if x.get('Type') == 'MaterialInstanceConstant']
    if len(o) != 1: return ['%d MaterialInstanceConstant exports' % len(o)], notes
    P = o[0]['Properties']
    if P.get('bHasStaticPermutationResource'): fails.append('bHasStaticPermutationResource set')
    if P.get('StaticParameters'): fails.append('StaticParameters present')
    if o[0].get('LoadedMaterialResources'): fails.append('inline shader maps')
    bpo = sorted(k for k, v in (P.get('BasePropertyOverrides') or {}).items() if k.startswith('bOverride') and v)
    if bpo: fails.append('base property overrides %s' % bpo)
    if P.get('PhysMaterial'): fails.append('PhysMaterial set')
    parent = package((P.get('Parent') or {}).get('ObjectPath', '/none.none'))
    if parent != e['parent']: fails.append('parent %s (expected %s)' % (parent, e['parent']))
    prof = package((P.get('SubsurfaceProfile') or {}).get('ObjectPath', '/none.none'))
    if e.get('override_profile', True) and (not P.get('bOverrideSubsurfaceProfile') or prof != e['profile']) or \
       not e.get('override_profile', True) and P.get('bOverrideSubsurfaceProfile'):
        fails.append('profile %s, override %s (expected %s, %s)' % (prof, P.get('bOverrideSubsurfaceProfile'), e['profile'], e.get('override_profile', True)))
    refs, names = master_facts(master)
    tp = {p['name']: (p['association'], p['index']) for p in e.get('params', [])}   # a cloth MIC's ParameterInfo per texture
    layer = {(p['Name'], enum_value(p.get('Association'), 'GlobalParameter'), p.get('Index', -1)) for p in
             ((cloth_mi or {}).get('Properties', {}).get('CachedLayerParameters') or {}).get('RuntimeEntries[2]', {}).get('ParameterInfos', [])}
    got = {}
    for kind, key in (('scalars', 'ScalarParameterValues'), ('vectors', 'VectorParameterValues'), ('textures', 'TextureParameterValues')):
        vals = {}
        for v in P.get(key) or []:
            pi = v['ParameterInfo']; a = (enum_value(pi.get('Association'), 'GlobalParameter'), pi.get('Index', -1))
            want = tp.get(pi['Name'], ('GlobalParameter', -1)) if kind == 'textures' else ('GlobalParameter', -1)
            if a != want: fails.append('%s %s is %s %d (expected %s %d)' % (kind, pi['Name'], a[0], a[1], want[0], want[1])); continue
            if a[0] != 'GlobalParameter' and (pi['Name'],) + a not in layer:
                fails.append('%s %s %s %d is not among the layer parameters of its cloth MI' % (kind, pi['Name'], a[0], a[1]))
            x = v['ParameterValue']
            vals[pi['Name']] = [x['R'], x['G'], x['B'], x['A']] if kind == 'vectors' else package(x['ObjectPath']) if kind == 'textures' and x else x
        got[kind] = vals
        if set(vals) != set(e[kind]): fails.append('%s names %s (expected %s)' % (kind, sorted(vals), sorted(e[kind])))
        outside = sorted(n for n in vals if n not in names[kind] and (kind != 'textures' or tp.get(n, ('GlobalParameter',))[0] == 'GlobalParameter'))
        if outside: fails.append('%s %s not in the master\'s runtime list' % (kind, outside))
    # per master (skinbake.py's MASTERS): each role the master has is set under its name; no feature the suit keeps is set
    spec = SB.MASTERS.get(master.get('Package', '').rsplit('/', 1)[-1], {}); roles = dict({k: k for k in SB.TEXPARAMS}, **spec.get('roles', {}))
    if e.get('kind') == 'cloth': unset = sorted(n for n in e['roles'].values() if n not in got['textures'])   # a layer one too
    else: unset = sorted(n for n in roles.values() if n and n in names['textures'] and n not in got['textures'])
    if unset: fails.append('roles %s of the master not set' % unset)
    kept = sorted(n for vals in got.values() for n in vals if n.startswith(SB.INHERIT) or n in spec.get('inherit', ()))
    if kept: fails.append('%s set: the suit\'s own features' % kept)
    for k, want in e['scalars'].items():
        if k in got['scalars'] and abs(got['scalars'][k] - want) > 1e-6: fails.append('scalar %s %r (expected %r)' % (k, got['scalars'][k], want))
    for k, want in e['vectors'].items():
        if k in got['vectors'] and max(abs(a - b) for a, b in zip(got['vectors'][k], want)) > 1e-6: fails.append('vector %s %r (expected %r)' % (k, got['vectors'][k], want))
    for k, want in e['textures'].items():
        if k in got['textures'] and got['textures'][k] != want: fails.append('texture %s %s (expected %s)' % (k, got['textures'][k], want))
    crt = [package(t['ObjectPath']) if t else None for t in P.get('CachedReferencedTextures') or []]
    if sorted(map(str, crt)) != sorted(map(str, refs)): fails.append('CachedReferencedTextures %s, the master\'s %s' % (crt, refs))
    elif crt != refs: notes.append('CachedReferencedTextures in another order than the master\'s (draws use the parent\'s list)')
    if bundle is None: fails.append('no export bundle in the container')
    elif bundle >= BUNDLE_MAX: fails.append('export bundle %d bytes: a permutation\'s size' % bundle)
    return fails, notes

def check_texture(js, t):
    """Failures of a cooked Texture2D's eve-extract json against its manifest entry: size, pixel format, every mip in
    the package from the first (the LOD bias), sRGB, compression, LOD group and LOD bias (absent keys are Unreal's
    defaults)."""
    o = [x for x in js if x.get('Type') == 'Texture2D']
    if len(o) != 1: return ['%d Texture2D exports' % len(o)]
    o = o[0]; P = o.get('Properties', {}); fails = []
    got = {'size': [o.get('SizeX'), o.get('SizeY')], 'format': o.get('PixelFormat'), 'mips': len(o.get('Mips', [])),
           'first mip': o.get('FirstMipToSerialize', 0), 'srgb': bool(P.get('SRGB', True)),
           'compression': enum_value(P.get('CompressionSettings'), 'TC_Default'), 'lod_group': enum_value(P.get('LODGroup'), 'TEXTUREGROUP_World'),
           'lod_bias': P.get('LODBias', 0)}
    # the first mip in the package is the LOD bias: SB's own textures always pair them (bias 1: first mip 1, the list whole)
    want = {'size': list(t['size']), 'format': t['format'], 'mips': t['mips'], 'first mip': t.get('lod_bias', 0), 'srgb': bool(t['srgb']),
            'compression': t['compression'], 'lod_group': t['lod_group'], 'lod_bias': t.get('lod_bias', 0)}
    fails = ['%s %s (expected %s)' % (k, got[k], want[k]) for k in want if got[k] != want[k]]
    if t.get('kind') == 'A' and (t.get('source_settings') or {}).get('format') == 'PF_DXT5' and got['format'] != 'PF_DXT5':
        fails.append('format %s for a DXT5 EVE base colour: its alpha (a masked suit\'s skin cut) is gone' % got['format'])
    return fails

def skins(man, base, check_dir, retoc, utoc, arg):
    """The MICs and maps of a skin manifest (skinbake.py's) read back from the pak."""
    mics = [e for g in man['mics'].values() for e in g.values()]; tex = man['textures']
    masters = sorted({e['parent_master'] for e in mics})
    layered = sorted({e['parent'] for e in mics if any(p['association'] != 'GlobalParameter' for p in e.get('params', []))})   # Raven's cloth MI
    pks = [e['mic'] for e in mics] + sorted(tex) + masters + layered
    for i in range(0, len(pks), 40):   # one eve-extract call per 40 packages: one call for all runs out of memory
        r = subprocess.run(base + ['json'] + [p.replace('/Game/', 'SB/Content/', 1) for p in pks[i:i + 40]], capture_output=True, text=True)
        check(r.returncode == 0, f'eve-extract json of packages {i + 1} to {min(i + 40, len(pks))}: exit {r.returncode}')
    read = lambda p: json.load(open(os.path.join(check_dir, 'json', p.rsplit('/', 1)[1] + '.json')))
    rc, rel, bundle = listing(retoc, utoc)
    mine = {p.replace('/Game/', '', 1) + '.uasset' for p in [e['mic'] for e in mics] + list(tex)}
    check(rc == 0 and rel and all(x.startswith('Art/Character/SBO/') for x in rel) and mine <= set(rel),
          f'9: retoc list, {len(rel)} paths, all under SB/Content/Art/Character/SBO/, this manifest\'s {len(mine)} among them')
    script, files = script_objects(retoc, arg('--paks')), {l.strip().lower() for l in open(arg('--pak-index'))}
    M = {m: [x for x in read(m) if x.get('Type') == 'Material'][0] for m in masters}
    for e in mics:
        par = [x for x in read(e['parent']) if x.get('Type') == 'MaterialInstanceConstant'][0] if e['parent'] in layered else None
        fails, notes = check_mic(read(e['mic']), e, M[e['parent_master']], bundle.get(e['mic'].replace('/Game/', '', 1) + '.uasset'), par)
        for n in notes: print('note', e['mic'], n)
        check(not fails, f'12: {e["mic"]} parent {e["parent"]}, values, profile, no permutation: ' + ('; '.join(fails) or 'ok'))
    for p, t in sorted(tex.items()):
        fails = check_texture(read(p), t)
        check(not fails, f'13: {p} {t["format"]} {t["size"][0]}x{t["size"][1]} sRGB {t["srgb"]} {t["compression"]} {t["lod_group"]}: ' + ('; '.join(fails) or 'ok'))
    for p in [e['mic'] for e in mics] + sorted(tex):
        flags, imps, pk, miss = imports(os.path.join(arg('--cooked'), p.replace('/Game/', 'SB/Content/', 1).lstrip('/') + '.uasset'), script, files, rel)
        check(flags & 0x80000000 and not flags & 0x2000 and not miss, f'10, 11: {p} flags 0x{flags:08x}, {len(imps)} imports, missing: {miss}')

def main(a):
    def arg(k):
        if k not in a: sys.exit('missing ' + k)
        return os.path.abspath(os.path.expanduser(a[a.index(k) + 1]))
    man = json.load(open(arg('--manifest'))); pakdir = arg('--pak'); work = arg('--work'); retoc = arg('--retoc')
    os.makedirs(work, exist_ok=True)
    name = 'zSBO_Characters_P'; utoc = os.path.join(pakdir, name + '.utoc')

    # paks view: links to the base containers, ours under ~mods
    view = os.path.join(work, 'vpaks'); os.makedirs(os.path.join(view, '~mods'), exist_ok=True)
    for d in (view, os.path.join(view, '~mods')):
        for f in os.listdir(d):
            if os.path.islink(os.path.join(d, f)): os.unlink(os.path.join(d, f))
    gp = arg('--paks')
    for f in os.listdir(gp):
        if f.endswith(('.utoc', '.ucas', '.pak', '.sig')) and os.path.isfile(os.path.join(gp, f)):
            os.symlink(os.path.join(gp, f), os.path.join(view, f))
    for ext in ('utoc', 'ucas', 'pak'):
        os.symlink(os.path.join(pakdir, name + '.' + ext), os.path.join(view, '~mods', name + '.' + ext))
    check_dir = tempfile.mkdtemp(prefix='check-', dir=work)
    base = [arg('--eve-extract'), '--paks', view, '--usmap', arg('--usmap'), '--oodle', arg('--oodle'), '--out', check_dir]
    if man.get('mics'): skins(man, base, check_dir, retoc, utoc, arg); finish()
    assets = [man['dest'].replace('/Game/', 'SB/Content/', 1) + '/' + p['asset'] for p in man['parts'].values()]
    skels = sorted({p.get('skeleton', man['skeleton']) for p in man['parts'].values()})
    # export and avatar take one call per mesh: one call for the 15 meshes of Lily's rows runs out of memory under an 8 GB
    # cap (eve-extract's OutOfMemoryException on her faces). avatar: the render vertices and morph deltas of each rebuilt
    # mesh with morphs and of its game source mesh
    calls = [('json', assets + [x.replace('/Game/', 'SB/Content/', 1) for x in skels])]
    for p, asset in zip(man['parts'].values(), assets):
        calls.append(('export', [asset]))
        if p.get('shape_keys') and '/export/' in p['source']: calls.append(('avatar', [asset, p['source'].split('/export/', 1)[1][:-4]]))
    for mode, items in calls:
        r = subprocess.run(base + [mode] + items, capture_output=True, text=True)
        print(r.stdout.strip()[-2000:]); check(r.returncode == 0, f'eve-extract {mode} {items[0].rsplit("/", 1)[1]} exit {r.returncode}')

    for key, part in man['parts'].items():
        sk = part.get('skeleton', man['skeleton']); bones = {b['name']: b for b in part.get('bones', man['bones'])}
        asset = part['asset']; print(f'--- {key}: {man["dest"]}/{asset}.{asset} on {sk}')
        jf = os.path.join(check_dir, 'json', asset + '.json')
        gf = os.path.join(check_dir, 'export', man['dest'].replace('/Game/', 'SB/Content/', 1).lstrip('/'), asset + '.glb')
        if not (os.path.exists(jf) and os.path.exists(gf)): check(False, f'{key}: re-extracted files missing ({jf}, {gf})'); continue
        js = json.load(open(jf)); mesh = [e for e in js if e.get('Type') == 'SkeletalMesh'][0]
        # 1 skeleton path
        sp = mesh['Properties']['Skeleton']['ObjectPath']
        check(sp.startswith(sk + '.'), f'{key} 1: skeleton {sp}')
        # 2-5 bones
        g = read_glb(gf); loc, W = glb_bones(g)
        check(set(loc) == set(bones), f'{key} 2: {len(loc)} bones, manifest {len(bones)}, missing {sorted(set(bones) - set(loc))[:5]} extra {sorted(set(loc) - set(bones))[:5]}')
        badp = [n for n, (pn, _) in loc.items() if n in bones and pn != bones[n]['parent']]
        check(not badp, f'{key} 2: parents equal the manifest parents (bad: {badp[:5]})')
        gsf = os.path.join(check_dir, 'json', sk.rsplit('/', 1)[1] + '.json')
        if not os.path.exists(gsf): check(False, f'{key} 2: the game skeleton {sk} was not read'); continue
        gs = [e for e in json.load(open(gsf)) if e.get('Type') == 'Skeleton'][0]['ReferenceSkeleton']
        GN = [b['Name'] for b in gs['FinalRefBoneInfo']]; GI = {n: i for i, n in enumerate(GN)}
        gpar = {n: GN[b['ParentIndex']] if b['ParentIndex'] >= 0 else None for n, b in zip(GN, gs['FinalRefBoneInfo'])}
        check(set(loc) <= set(GN), f'{key} 2: bone names in the game skeleton ({len(loc)} of {len(GN)}; not in it: {sorted(set(loc) - set(GN))[:5]})')
        badg = [n for n, (pn, _) in loc.items() if n in gpar and pn != gpar[n]]
        check(not badg, f'{key} 2: parents equal the game skeleton parents (bad: {badg[:5]})')
        worst_g = (0, '')
        for n, (pn, L) in loc.items():
            if n in GI and bones.get(n, {}).get('source') == 'skeleton':
                gp = gs['FinalRefBonePose'][GI[n]]; r, sc = gp['Rotation'], gp['Scale3D']
                G = qmat(r['X'], r['Y'], r['Z'], r['W']) @ np.diag([sc['X'], sc['Y'], sc['Z']])
                if np.abs(L[:3, :3] - G).max() > worst_g[0]: worst_g = (np.abs(L[:3, :3] - G).max(), n)
        nsk = sum(1 for n in loc if bones.get(n, {}).get('source') == 'skeleton')
        check(worst_g[0] < 1e-3, f'{key} 3: local rotation and scale of the {nsk} bones taken from the skeleton vs the game skeleton, worst {worst_g[0]:.5f} on {worst_g[1]}')
        worst_r, worst_t, worst_k, worst_s, worst_l, worst_d = (0, ''), (0, ''), (0, ''), (0, ''), (0, ''), (0, '')
        for n, (pn, L) in loc.items():
            if n not in bones: continue
            b = bones[n]; E = trs(np.array(b['t']), b['q'], np.array(b['s']))
            Ls, Es = np.linalg.norm(L[:3, :3], axis=0), np.linalg.norm(E[:3, :3], axis=0)
            Lr = L[:3, :3] / Ls; Er = E[:3, :3] / Es
            dr = np.abs(Lr - Er).max(); dt = np.linalg.norm(L[:3, 3] - E[:3, 3]); ds = np.abs(Ls - Es).max()
            if dr > worst_r[0]: worst_r = (dr, n)
            if ds > worst_s[0]: worst_s = (ds, n)
            if dt > worst_t[0]: worst_t = (dt, n)
            if b['kaya'] is not None:
                dk = np.linalg.norm(W[n][:3, 3] - np.array(b['kaya']))
                if dk > worst_k[0]: worst_k = (dk, n)
            if b.get('kaya_len') is not None and n in GI:   # variant B: her length along the game skeleton's direction
                gt = gs['FinalRefBonePose'][GI[n]]['Translation']; gd = np.array([gt['X'], gt['Y'], gt['Z']])
                dl = abs(np.linalg.norm(L[:3, 3]) - b['kaya_len'])
                dd = np.abs(L[:3, 3] / max(np.linalg.norm(L[:3, 3]), 1e-9) - gd / np.linalg.norm(gd)).max()
                if dl > worst_l[0]: worst_l = (dl, n)
                if dd > worst_d[0]: worst_d = (dd, n)
        check(worst_r[0] < 1e-3, f'{key} 3: local rotation vs manifest, worst {worst_r[0]:.5f} on {worst_r[1]}')
        check(worst_s[0] < 1e-3, f'{key} 3: local scale vs manifest, worst {worst_s[0]:.5f} on {worst_s[1]}')
        mir = ['Dm-R-Breast-Point', 'Dm-R-Breast', 'Ab-R-Breast-Link', 'Ab-R-Breast']
        dets = {n: round(float(np.linalg.det(W[n][:3, :3])), 3) for n in mir if n in W}
        if any(n in bones for n in mir): check(all(d < 0 for d in dets.values()) and len(dets) == 4, f'{key} 4: mirrored world frames {dets}')
        if 'Dm-R-Breast-Point' in loc:
            s = np.linalg.norm(loc['Dm-R-Breast-Point'][1][:3, :3], axis=0) * np.sign(np.linalg.det(loc['Dm-R-Breast-Point'][1][:3, :3]))
            check(np.linalg.det(loc['Dm-R-Breast-Point'][1][:3, :3]) < 0, f'{key} 4: Dm-R-Breast-Point local determinant negative (scale {np.round(s, 3)})')
        brs = [n for n in bones if bones[n]['rule'].startswith('mode Skeleton')]
        if brs:
            bt = max(np.linalg.norm(loc[n][1][:3, 3] - np.array(bones[n]['t'])) for n in brs)
            check(bt < 0.01, f'{key} 5: the {len(brs)} breast bones keep EVE translation, worst {bt:.4f} cm')
        check(worst_t[0] < 0.01, f'{key} 5: local translation vs manifest, worst {worst_t[0]:.4f} cm on {worst_t[1]}')
        if any(b['kaya'] is not None for b in bones.values()):
            check(worst_k[0] < 0.1, f'{key} 5: mapped bones at the character position, worst {worst_k[0]:.4f} cm on {worst_k[1]}')
        nl = sum(1 for b in bones.values() if b.get('kaya_len') is not None)
        if nl:
            check(worst_l[0] < 0.1, f'{key} 5: the {nl} bones placed by her length (or the map\'s lengths) keep it, worst {worst_l[0]:.4f} cm on {worst_l[1]}')
            check(worst_d[0] < 1e-3, f'{key} 5: and point along the game skeleton, worst {worst_d[0]:.5f} on {worst_d[1]}')
        if man.get('lengths') and 'bones' not in part:   # the map's lengths block: each bone at the length it sets
            ls = man['lengths']; gone = [n for n in ls if n not in loc]
            wl = max([(abs(np.linalg.norm(loc[n][1][:3, 3]) - v), n) for n, v in ls.items() if n in loc] or [(0.0, '')])
            check(not gone and wl[0] < 0.01, f'{key} 5: the {len(ls)} bones of the map\'s lengths block at their set length, '
                  f'worst {wl[0]:.4f} cm on {wl[1]}' + (f', missing {gone}' if gone else ''))
        # 6 morphs
        morphs = [e['Name'] for e in js if e.get('Type') == 'MorphTarget']
        check(morphs == part['shape_keys'] or sorted(morphs) == sorted(part['shape_keys']), f'{key} 6: {len(morphs)} morph targets, expected {len(part["shape_keys"])}')
        # 7 materials
        sm = [(m.get('MaterialSlotName'), (m.get('Material') or {}).get('ObjectPath', '').rsplit('.', 1)[0]) for m in mesh['SkeletalMaterials']]
        check(sm == [tuple(x) for x in part['slots']], f'{key} 7: material slots {sm == [tuple(x) for x in part["slots"]]}' + ('' if sm == [tuple(x) for x in part['slots']] else f' {sm}'))
        pp = (mesh['Properties'].get('PostProcessAnimBlueprint') or {}).get('ObjectPath', '').rsplit('.', 1)[0] or None
        check(pp == part.get('post_process_anim'), f'{key} 7: post-process AnimBP {pp} (expected {part.get("post_process_anim")})')
        # 8 geometry and colours
        lod = mesh['LODModels'][0]; secs = lod['Sections']
        tris = [s.get('NumTriangles') for s in secs]; mats = [s.get('MaterialIndex') for s in secs]
        per = collections.Counter(); [per.update({m: t}) for m, t in zip(mats, tris)]
        check(len(mesh['LODModels']) == 1, f'{key} 8: {len(mesh["LODModels"])} LOD')
        check(sum(tris) == part['tris'] and [per.get(i, 0) for i in range(len(part['slots']))] == part['tris_per_slot'],
              f'{key} 8: triangles {sum(tris)} (expected {part["tris"]}), per slot {[per.get(i, 0) for i in range(len(part["slots"]))]}')
        print(f'info {key} 8: vertices {lod["NumVertices"]} (Blender {part["verts"]}; Unreal welds and splits wedges by normal and UV)')
        check(lod.get('NumTexCoords') == part['uv_sets'], f'{key} 8: UV sets {lod.get("NumTexCoords")} (expected {part["uv_sets"]})')
        sg = read_glb(part['source'])
        try: col = raw(g, 'COLOR_0')
        except KeyError: col = None
        check(col is not None, f'{key} 8: COLOR_0 present')
        if col is not None:
            key_of = lambda p: [tuple(r) for r in np.round(p * 1000).astype(np.int64)]   # glb metres -> 0.1 mm grid
            sp, scol = raw(sg, 'POSITION').astype(float), raw(sg, 'COLOR_0')
            if 'bind_positions' in part:   # variant B: the source posed onto the new joints (UE cm, glb order) -> glb
                sp = (np.load(part['bind_positions']) / 100.0)[:, [0, 2, 1]]
            if 'source_to_mesh' in part:   # glb m (X, Z, Y) -> UE cm -> this mesh's space -> glb
                M = np.array(part['source_to_mesh']); ue = sp[:, [0, 2, 1]] * 100.0
                sp = ((ue @ M[:3, :3].T + M[:3, 3]) / 100.0)[:, [0, 2, 1]]
            src = collections.defaultdict(set)
            for k, c in zip(key_of(sp), map(tuple, scol)): src[k].add(c)
            far = 0.0; miss_col = 0; npos = raw(g, 'POSITION').astype(float)
            for i, (k, c) in enumerate(zip(key_of(npos), map(tuple, col))):
                if k in src and c in src[k]: continue
                # off its 0.1 mm grid cell, or rounded into a neighbour's cell: nearest source vertex by brute force
                d = np.linalg.norm(sp - npos[i], axis=1); j = int(d.argmin()); far = max(far, d[j] * 100)
                miss_col += tuple(scol[j]) != c
            check(far < 0.01, f'{key} 8: every vertex sits on a source vertex, farthest {far:.5f} cm')
            check(miss_col == 0, f'{key} 8: every vertex keeps its source colour bytes (changed: {miss_col})')
            if part['shape_keys']:
                # the game mesh's render vertices, each placed where its glb vertex (same spot and UV0) went
                gf, pf = (os.path.join(check_dir, 'avatar', n + '.sbav') for n in (os.path.basename(part['source'])[:-4], asset))
                if not (os.path.exists(gf) and os.path.exists(pf)): check(False, f'{key} 6: avatar files missing ({gf}, {pf})'); continue
                gs, ps = read_sbav(gf), read_sbav(pf)
                gp, guv = raw(sg, 'POSITION').astype(float)[:, [0, 2, 1]] * 100, raw(sg, 'TEXCOORD_0').astype(float)
                spot = np.full(gs['P'].shape, np.inf); ue = sp[:, [0, 2, 1]] * 100
                for s0 in range(0, len(gs['P']), 512):
                    d = np.sqrt(((gs['P'][s0:s0 + 512, None] - gp[None]) ** 2).sum(-1)) + 1e3 * (np.abs(gs['UV'][s0:s0 + 512, None] - guv[None]).max(-1) > 1e-4)
                    j = d.argmin(1); ok = d[np.arange(len(j)), j] < 0.005; spot[s0:s0 + 512][ok] = ue[j[ok]]
                (worst, where), over, tied, lost = morph_check(gs, ps, spot)
                check(worst <= 0.01 and lost == 0, f'{key} 6: each render vertex keeps the morph deltas of the game\'s render vertex it comes '
                      f'from (matched on spot, slot, UV0 and normal): {over} off by more than 0.01 cm, worst {worst:.4f} cm at {where}; '
                      f'no game vertex for {lost}')
                print(f'info {key} 6: {tied} vertices tie between game vertices that differ in morph deltas (the best one counts)')

    # 9 container listing, 10 flags, 11 imports
    rc, rel, _ = listing(retoc, utoc)
    want = man['dest'].replace('/Game/', 'SB/Content/', 1).lstrip('/') + '/'
    # the pak holds every SBO character: each path under SBO's folder, each part of this manifest among them
    mine = {want.split('SB/Content/', 1)[1] + q['asset'] + '.uasset' for q in man['parts'].values()}
    check(rc == 0 and rel and all(x.startswith('Art/Character/SBO/') for x in rel) and mine <= set(rel),
          f'9: retoc list, {len(rel)} paths, all under SB/Content/Art/Character/SBO/, this manifest\'s {len(mine)} among them')
    script, files = script_objects(retoc, arg('--paks')), {l.strip().lower() for l in open(arg('--pak-index'))}
    cooked = os.path.join(arg('--cooked'), want)
    for part in man['parts'].values():
        flags, imps, pk, miss = imports(os.path.join(cooked, part['asset'] + '.uasset'), script, files, rel)
        check(flags & 0x80000000 and not flags & 0x2000, f'10: {part["asset"]} package flags 0x{flags:08x} (cooked, tagged)')
        print('   package imports:', pk)
        if part.get('post_process_anim'):
            check(part['post_process_anim'] in pk, f'11: {part["asset"]} imports its post-process AnimBP {part["post_process_anim"]}')
        check(not miss, f'11: {part["asset"]} {len(imps)} imports, missing from the game: {miss}')
    finish()

def finish():
    print('VERIFY', 'OK' if not FAILS else 'FAILED (%d)' % len(FAILS))
    sys.exit(1 if FAILS else 0)

if __name__ == '__main__':
    main(sys.argv[1:])
