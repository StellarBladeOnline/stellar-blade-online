# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# import_cook.py - imports the FBX files rebind.py wrote and the maps skinbake.py baked into an Unreal 4.26 project and
# cooks them for LinuxNoEditor.
#
#   python3 import_cook.py --engine ~/UE_4.26 --project <folder>/SB --manifest <rebind out>/manifest.json
#     [--manifest <another manifest> ...] [--masters <folder of master json>] [--work <folder for the logs>]
#
# Run with plain Python, it is the driver: it makes a small content-only project named SB when the folder has none,
# then runs the editor headless twice, one process at a time, under nice and taskset: first itself inside the editor
# (-run=pythonscript, -nullrhi), then the cook commandlet on the dest folders (-COOKDIR; -DisableUnsolicitedPackages
# would skip cook directories, so the never-cook list below keeps the stand-ins out). The editor hangs at exit, so the
# driver kills the exact PID once the step's last line is written. It stops when less than 6 GB of memory is available
# or another Unreal editor runs. The old Saved/Cooked/LinuxNoEditor folder is deleted before the cook. The cook passes
# only when its log says "Success - 0 error(s)" and every cooked package is one of the manifests' assets. Then
# unreal/refpatch.py writes the manifest's bone transforms into the cooked meshes. Several manifests go into one editor
# run and one cook: the meshes of all of them share one stand-in per skeleton.
#
# Inside the editor it makes stand-ins for what the meshes reference but the game already has: one material instance
# per material path and each skeleton a part names (the manifest's, EVE's /Game/Art/Character/PC/CH_P_EVE_01/
# CH_P_EVE_01_Skeleton, unless the part names its own): the first FBX on that skeleton, imported without a skeleton
# into the skeleton's folder under the skeleton's name less "_Skeleton". DefaultGame.ini, written on every run, never
# cooks /Game/Art/Character/PC, /Game/Art/Character/NPC or a stand-in's folder, so only the paths of the stand-ins
# reach the cooked packages. Each mesh is imported on its skeleton into the manifest's dest folder with its own ref pose,
# morph targets and vertex colours. Its material slots are set from the manifest. A part with post_process_anim (a suit
# AnimBP of the game, by package path) gets a stand-in AnimBP there on its skeleton, named as the mesh's
# PostProcessAnimBlueprint: the cooked mesh imports the game's class by that path.
#
# A skin manifest (skinbake.py's, with "mics" and "textures") needs --masters: the eve-extract json of each master
# material its EVE skin MIs chain to, read from the game's paks. Each baked PNG becomes a Texture2D with the settings of
# the EVE texture it replaces (size, pixel format, sRGB, compression, LOD group, LOD bias) and full mips. Each MIC is made at its
# path with the EVE MI's game path as parent and only parameter values: the manifest's scalars, vectors and textures as
# global parameters (index -1), the profile with bOverrideSubsurfaceProfile. A cloth MIC of skinbake.py's cloth mode has
# its cloth MI as parent. It sets the base colour by the cloth MI's exact ParameterInfo (Raven's is a layer parameter:
# --masters then needs the cloth MI's json too) and the profile only where its cloth MI overrides one. No MIC sets a
# static parameter or a base property override, so it has no permutation of its own and draws with its parent's
# shaders. Stand-ins, never cooked: each master (a Material with a texture sample of each texture the master
# references, in the master's order, an empty one at its null if it has one, so a MIC carries the game's
# CachedReferencedTextures; its shading model and usage flags), each EVE or cloth MI (a plain MIC under its master's
# stand-in; one there already must have that parent or none), each game texture a MIC or a master names (one of the
# engine's, under /Engine, is the engine's own) and the profile. Before the editor runs the driver checks the plan:
# every name a MIC sets is in its master's runtime parameter list (a layer parameter in its cloth MI's cached layer
# parameters), every parameter of a skin MIC is global, every map's PNG has the manifest's hash and size, a DXT5 map
# has alpha below 255 (Unreal picks DXT1 otherwise), each format is one SB uses for that kind of map, each texture a MIC
# names under SBO's folder is a baked map. It writes the plan as skin_plan.json into the work folder.
import os, sys, json, time, signal, shutil, subprocess, struct, hashlib, math

try:
    import unreal
except ImportError:
    unreal = None

DONE = 'IMPORT_COOK_STEP_DONE'
SBO = '/Game/Art/Character/SBO/'
NEVER = ['/Game/Art/Character/PC', '/Game/Art/Character/NPC']
# the pixel formats SB's skin maps use, with the compression setting that gives each in Unreal 4.26
FORMATS = {'PF_DXT1': 'TC_Default', 'PF_DXT5': 'TC_Default', 'PF_BC5': 'TC_Normalmap'}
# CachedExpressionData.Parameters keys of each runtime parameter type in eve-extract's json (EMaterialParameterType order)
RUNTIME = {'scalars': 'RuntimeEntries', 'vectors': 'RuntimeEntries[1]', 'textures': 'RuntimeEntries[2]'}

def avail_gb():
    return int([l for l in open('/proc/meminfo') if l.startswith('MemAvailable')][0].split()[1]) / 1048576

def mesh_parts(mans):
    """(manifest, key, part) of every mesh part, in manifest and part order."""
    return [(m, k, p) for m in mans for k, p in m.get('parts', {}).items()]

def skeletons(parts):
    """{skeleton path: the first part on it}, in part order."""
    out = {}
    for man, _, part in parts: out.setdefault(part.get('skeleton', man['skeleton']), part)
    return out

def package(path):
    """A game object path ('/Game/A/B.0', '/Game/A/B.B') as its package path ('/Game/A/B')."""
    folder, name = path.rsplit('/', 1)
    return folder + '/' + name.split('.', 1)[0]

def png_info(path):
    """(width, height, bit depth, colour type) from the PNG's IHDR."""
    with open(path, 'rb') as f: b = f.read(26)
    if b[:8] != b'\x89PNG\r\n\x1a\n' or b[12:16] != b'IHDR': raise ValueError('not a PNG: ' + path)
    return struct.unpack('>IIBB', b[16:26])

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 22), b''): h.update(block)
    return h.hexdigest()

def has_alpha(path):
    """True when a texel of the PNG has alpha under 255: Unreal 4.26 then cooks TC_Default as DXT5, else as DXT1."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    with Image.open(path) as im:
        return 'A' in im.getbands() and im.getchannel('A').getextrema()[0] < 255

def load_masters(folder):
    """{package path: Material or MaterialInstanceConstant export} of the eve-extract json files in folder. A cloth MI's
    json names its cached layer parameters."""
    out = {}
    for f in sorted(os.listdir(folder)):
        if not f.endswith('.json'): continue
        for o in json.load(open(os.path.join(folder, f))):
            if o.get('Type') in ('Material', 'MaterialInstanceConstant'): out[o['Package']] = o
    return out

def master_info(mat):
    """A master's referenced texture packages in order, its runtime parameter names per kind, shading model and usage flags."""
    P = mat['Properties']; ce = P['CachedExpressionData']
    names = {k: {p['Name'] for p in ce['Parameters'].get(key, {}).get('ParameterInfos', [])} for k, key in RUNTIME.items()}
    refs = [package(t['ObjectPath']) if t else None for t in ce['ReferencedTextures']]
    # a null is a texture sample without texture (MA_CH_P_EVE_10's 10th): the list adds it once (AddUnique), so one at most
    if refs.count(None) > 1: raise ValueError(mat['Package'] + ' references more than one null texture')
    usage = {k: bool(v) for k, v in P.items() if k.startswith('bUsedWith')}
    return {'refs': refs, 'names': names, 'shading_model': P.get('ShadingModel', 'EMaterialShadingModel::MSM_DefaultLit').split('::')[-1],
            'blend_mode': P.get('BlendMode', 'EBlendMode::BLEND_Opaque').split('::')[-1], 'two_sided': bool(P.get('TwoSided', False)),
            'usage': usage}

def skin_plan(mans, masters, files=True):
    """The editor's work for the skin manifests: maps to import, stand-ins (game textures, profiles, masters, EVE MIs)
    and MICs. Raises ValueError on any rule the cook relies on. files=False skips the PNG hash and alpha reads."""
    tex, mics, parents, ext, profiles, used = {}, {}, {}, set(), set(), {}
    for man in mans:
        for path, t in man['textures'].items():
            if not path.startswith(SBO): raise ValueError('a map outside %s: %s' % (SBO, path))
            if path in tex: raise ValueError('a map twice: ' + path)
            fmt = t['format']
            if FORMATS.get(fmt) != t['compression']: raise ValueError('%s: %s with %s is not a format of SB\'s skin maps' % (path, fmt, t['compression']))
            if fmt == 'PF_BC5' and t['srgb']: raise ValueError(path + ': a BC5 normal map is linear')
            w, h, bits, colour = png_info(t['file'])
            if [w, h] != list(t['size']): raise ValueError('%s: the PNG is %dx%d, the manifest says %s' % (path, w, h, t['size']))
            if t['mips'] != int(math.log2(max(w, h))) + 1: raise ValueError('%s: %d mips is not the full chain of %d' % (path, t['mips'], max(w, h)))
            if fmt == 'PF_DXT5' and colour not in (4, 6): raise ValueError(path + ': DXT5 needs a PNG with alpha')
            if files and sha256_file(t['file']) != t['sha256']: raise ValueError(path + ': the PNG does not hash as the manifest says')
            if files and fmt == 'PF_DXT5' and not has_alpha(t['file']): raise ValueError(path + ': every alpha is 255, Unreal would cook DXT1')
            # every map cooks with LOD bias 0, whatever lod_bias the manifest names: the bake has the size SB cooks the EVE
            # texture to, after EVE's own bias (CH_P_EVE_19_BB_A: 4096 with bias 1 cooks to 2048). A second bias halves it
            tex[path] = {'path': path, 'file': t['file'], 'format': fmt, 'size': [w, h],
                         'srgb': bool(t['srgb']), 'compression': t['compression'], 'lod_group': t['lod_group'], 'lod_bias': 0,
                         'no_alpha': fmt == 'PF_DXT1'}
    info = {}
    for man in mans:
        for eve, groups in man['mics'].items():
            for group, e in groups.items():
                where = '%s (%s)' % (e['mic'], group)
                if not e['mic'].startswith(SBO): raise ValueError('a MIC outside %s: %s' % (SBO, where))
                if e['mic'] in mics: raise ValueError('a MIC twice: ' + where)
                # per texture its ParameterInfo: a cloth MIC (skinbake.py's cloth mode) sets its cloth MI's own, a layer
                # parameter too (Raven's base colour); a skin MIC sets global parameters only
                tp = ({p['name']: [p['association'], p['index']] for p in e['params']} if 'params' in e
                      else {n: [e['association'], e['index']] for n in e['textures']})
                if e.get('kind') != 'cloth' and {(e['association'], e['index'])} | {tuple(x) for x in tp.values()} != {('GlobalParameter', -1)}:
                    raise ValueError(where + ': only global parameters (index -1)')
                if set(tp) != set(e['textures']) or len(tp) != len(e.get('params', tp)): raise ValueError(where + ': one ParameterInfo per texture')
                for n, (a, i) in tp.items():
                    if a not in ('GlobalParameter', 'LayerParameter', 'BlendParameter') or (a == 'GlobalParameter') != (i == -1):
                        raise ValueError('%s: %s %s index %d' % (where, n, a, i))
                # her profile on every skin MIC; on a cloth MIC (skinbake.py's cloth mode) only where the cloth MI overrides one
                if not e['override_profile'] and e.get('kind') != 'cloth': raise ValueError(where + ': a skin MIC without the profile override')
                if bool(e['override_profile']) != bool(e['profile']): raise ValueError(where + ': a profile needs its override and an override its profile')
                if e['parent'] != eve: raise ValueError('%s: parent %s, manifest key %s' % (where, e['parent'], eve))
                m = e['parent_master']
                if masters.get(m, {}).get('Type') != 'Material': raise ValueError('%s: no json for its master %s' % (where, m))
                info.setdefault(m, master_info(masters[m]))
                if parents.setdefault(e['parent'], m) != m: raise ValueError('%s: %s has two masters' % (where, e['parent']))
                for kind in RUNTIME:
                    miss = sorted(n for n in e[kind] if n not in info[m]['names'][kind] and (kind != 'textures' or tp[n][0] == 'GlobalParameter'))
                    if miss: raise ValueError('%s: %s not in the runtime list of %s' % (where, miss, m))
                layer = sorted((n, a, i) for n, (a, i) in tp.items() if a != 'GlobalParameter')
                if layer:   # the master's list lacks them: the cloth MI's json lists its cached layer parameters
                    cl = masters.get(e['parent'], {}).get('Properties', {}).get('CachedLayerParameters')
                    if cl is None: raise ValueError('%s: no json with the cached layer parameters of its parent %s' % (where, e['parent']))
                    have = {(p['Name'], p['Association'].split('::')[-1], p['Index']) for p in cl.get(RUNTIME['textures'], {}).get('ParameterInfos', [])}
                    miss = [x for x in layer if x not in have]
                    if miss: raise ValueError('%s: %s not among the layer parameters of %s' % (where, miss, e['parent']))
                if any(len(v) != 4 for v in e['vectors'].values()): raise ValueError(where + ': a vector is not RGBA')
                for name, t in e['textures'].items():
                    if t.startswith(SBO):
                        if t not in tex: raise ValueError('%s: %s %s is not a baked map' % (where, name, t))
                        used[t] = True
                    else: ext.add(t)
                if e['override_profile']: profiles.add(e['profile'])
                mics[e['mic']] = {'path': e['mic'], 'parent': e['parent'], 'scalars': e['scalars'], 'vectors': e['vectors'],
                                  'textures': e['textures'], 'params': tp, 'profile': e['profile'], 'override_profile': bool(e['override_profile'])}
    unused = sorted(set(tex) - set(used))
    if unused: raise ValueError('maps no MIC uses: %s' % unused[:5])
    for m in info: ext.update(r for r in info[m]['refs'] if r)
    eng = sorted(x for x in ext if x.startswith('/Engine/'))   # in every 4.26 install: loaded, no stand-in
    return {'textures': [tex[k] for k in sorted(tex)], 'game_textures': sorted(ext - set(eng)), 'engine_textures': eng, 'profiles': sorted(profiles),
            'masters': [dict(path=k, **{x: v for x, v in info[k].items() if x != 'names'}) for k in sorted(info)],
            'parents': [{'path': k, 'master': parents[k]} for k in sorted(parents)], 'mics': [mics[k] for k in sorted(mics)]}

def dests(mans):
    """Every folder the manifests' assets go into."""
    out = {m['dest'] for m in mans if m.get('parts')}
    for m in mans:
        out |= {p.rsplit('/', 1)[0] for p in m.get('textures', {})}
        out |= {e['mic'].rsplit('/', 1)[0] for g in m.get('mics', {}).values() for e in g.values()}
    return sorted(out)

def cook_roots(mans):
    """The dest folders not inside another dest folder: one -COOKDIR each."""
    ds = dests(mans)
    return [d for d in ds if not any(d != o and (d + '/').startswith(o + '/') for o in ds)]

def never_cook(parts, plan):
    """The folders the cook must leave out: PC, NPC and the folder of every stand-in. Raises ValueError when one holds a
    dest folder or lies inside one."""
    stand = {p.rsplit('/', 1)[0] for p in skeletons(parts)}
    stand |= {m.rsplit('/', 1)[0] for _, _, part in parts for _, m in part['slots']}
    stand |= {part['post_process_anim'].rsplit('/', 1)[0] for _, _, part in parts if part.get('post_process_anim')}
    if plan:
        stand |= {p.rsplit('/', 1)[0] for p in plan['game_textures'] + plan['engine_textures'] + plan['profiles']}
        stand |= {x['path'].rsplit('/', 1)[0] for x in plan['masters'] + plan['parents']}
    never = list(NEVER)
    for f in sorted(stand):
        if not any((f + '/').startswith(n + '/') for n in never): never.append(f)
    return never

def check_never(never, roots):
    for n in never:
        for r in roots:
            if (r + '/').startswith(n + '/') or (n + '/').startswith(r + '/'):
                raise ValueError('the never-cook folder %s and the cook folder %s overlap' % (n, r))

def expected_cooked(mans):
    """{package path: is a mesh} of every asset the manifests make: the cook must write these and nothing else."""
    out = {m['dest'] + '/' + p['asset']: True for m, _, p in mesh_parts(mans)}
    for m in mans:
        out.update({p: False for p in m.get('textures', {})})
        out.update({e['mic']: False for g in m.get('mics', {}).values() for e in g.values()})
    return out

def in_editor():
    mans = [json.load(open(p)) for p in json.loads(os.environ['SBO_CHAR_MANIFESTS'])]
    plan = json.load(open(os.environ['SBO_CHAR_SKINPLAN'])) if os.environ.get('SBO_CHAR_SKINPLAN') else None
    logf = open(os.environ['SBO_CHAR_LOG'], 'w')
    def log(*a):
        s = ' '.join(str(x) for x in a); unreal.log(s); logf.write(s + '\n'); logf.flush()
    try:
        parts = mesh_parts(mans)
        if parts: import_meshes(parts, log)
        if plan: import_skins(plan, log)
        log(DONE)
    except Exception:
        import traceback; log('ERROR', traceback.format_exc())
    logf.close()

def import_meshes(parts, log):
    at = unreal.AssetToolsHelpers.get_asset_tools(); eal = unreal.EditorAssetLibrary
    for _, _, part in parts:
        for _, path in part['slots']:
            if eal.does_asset_exist(path): continue
            folder, name = path.rsplit('/', 1)
            mi = at.create_asset(name, folder, unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
            eal.save_loaded_asset(mi); log('stand-in material', path)

    def task(fbx, folder, name, skeleton):
        t = unreal.AssetImportTask()
        t.set_editor_property('filename', fbx); t.set_editor_property('destination_path', folder)
        t.set_editor_property('destination_name', name); t.set_editor_property('automated', True)
        t.set_editor_property('replace_existing', True); t.set_editor_property('save', True)
        o = unreal.FbxImportUI()
        o.set_editor_property('import_mesh', True); o.set_editor_property('import_as_skeletal', True)
        o.set_editor_property('mesh_type_to_import', unreal.FBXImportType.FBXIT_SKELETAL_MESH)
        o.set_editor_property('skeleton', skeleton); o.set_editor_property('create_physics_asset', False)
        o.set_editor_property('import_materials', False); o.set_editor_property('import_textures', False)
        o.set_editor_property('import_animations', False)
        d = o.get_editor_property('skeletal_mesh_import_data')
        for k, v in (('update_skeleton_reference_pose', False), ('use_t0_as_ref_pose', False), ('import_morph_targets', True),
                     ('preserve_smoothing_groups', True), ('import_meshes_in_bone_hierarchy', True),
                     ('normal_import_method', unreal.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS_AND_TANGENTS),
                     ('vertex_color_import_option', unreal.VertexColorImportOption.REPLACE), ('convert_scene', True),
                     ('force_front_x_axis', False), ('convert_scene_unit', False), ('import_uniform_scale', 1.0),
                     ('reorder_material_to_fbx_order', True),
                     # SB faces hold morphs of 0.00015 cm (Enya's 16 neck and eye_dilate ones); at the default 0.015 cm the
                     # import drops them (LODUtilities.cpp:2630, EngineTypes.h:2759). Float noise of the FBX stays near 0.00001 cm.
                     ('morph_threshold_position', 0.0001)):
            d.set_editor_property(k, v)
        t.set_editor_property('options', o)
        at.import_asset_tasks([t])
        return list(t.get_editor_property('imported_object_paths'))

    # a reimport over an old mesh would add its slots again; each stand-in is made again from this run's armature
    for old in [man['dest'] + '/' + p['asset'] for man, _, p in parts]:
        if eal.does_asset_exist(old): eal.delete_asset(old); log('deleted old', old)
    skel = {}
    for path, first in skeletons(parts).items():
        folder, name = path.rsplit('/', 1)
        if not name.endswith('_Skeleton'): raise Exception('a skeleton name must end in _Skeleton: ' + path)
        for old in (folder + '/' + name[:-9], path):
            if eal.does_asset_exist(old): eal.delete_asset(old); log('deleted old', old)
        log('stand-in skeleton from', first['fbx'], task(first['fbx'], folder, name[:-9], None))
        skel[path] = unreal.load_asset(path)
        if skel[path] is None: raise Exception('the stand-in skeleton was not made at ' + path)
        eal.save_directory(folder, only_if_is_dirty=False, recursive=True)
    for man, key, part in parts:
        dest = man['dest'] + '/' + part['asset']; sp = part.get('skeleton', man['skeleton'])
        log('import', key, part['fbx'], task(part['fbx'], man['dest'], part['asset'], skel[sp]))
        mesh = unreal.load_asset(dest)
        if mesh is None: raise Exception('import failed: ' + dest)
        if mesh.get_editor_property('skeleton') != skel[sp]: raise Exception(dest + ' is not on ' + sp)
        mats = list(mesh.get_editor_property('materials'))
        got = [str(m.get_editor_property('material_slot_name')) for m in mats]
        want = [s for s, _ in part['slots']]
        if got != want: raise Exception('%s slots %s, expected %s' % (dest, got, want))
        mesh.set_editor_property('materials', [unreal.SkeletalMaterial(material_interface=unreal.load_asset(p),
                                 material_slot_name=s) for s, p in part['slots']])
        mesh.set_editor_property('physics_asset', None)
        if part.get('post_process_anim'):   # the game's suit AnimBP by path: a stand-in on the same skeleton, never cooked
            pp = part['post_process_anim']
            if not eal.does_asset_exist(pp):
                f = unreal.AnimBlueprintFactory(); f.set_editor_property('target_skeleton', skel[sp])
                f.set_editor_property('parent_class', unreal.AnimInstance)
                bp = at.create_asset(pp.rsplit('/', 1)[1], pp.rsplit('/', 1)[0], unreal.AnimBlueprint, f)
                eal.save_loaded_asset(bp); log('stand-in AnimBP', pp)
            cls = eal.load_blueprint_class(pp)
            if cls is None: raise Exception('no class for the stand-in AnimBP ' + pp)
            mesh.set_editor_property('post_process_anim_blueprint', cls)
            log('post-process AnimBP', dest, cls.get_path_name())
        eal.save_loaded_asset(mesh, only_if_is_dirty=False)
        morphs = mesh.get_editor_property('morph_targets')
        log('mesh', dest, 'slots', want, 'morph targets', len(morphs))
    for d in sorted({man['dest'] for man, _, _ in parts}): eal.save_directory(d, only_if_is_dirty=False, recursive=True)
    for path in skel:
        if not eal.does_asset_exist(path): raise Exception('the stand-in skeleton is not on disk: ' + path)

def import_skins(plan, log):
    at = unreal.AssetToolsHelpers.get_asset_tools(); eal = unreal.EditorAssetLibrary; mel = unreal.MaterialEditingLibrary
    def guard():
        if avail_gb() < 4: raise Exception('MemAvailable %.1f GB < 4 GB: stop' % avail_gb())
    def unload(objs):   # a saved package stays in memory (RF_Standalone) until it is unloaded
        pk = list({o.get_outermost().get_path_name(): o.get_outermost() for o in objs if o is not None}.values())
        if pk: unreal.EditorLoadingAndSavingUtils.unload_packages(pk)
    def enum(cls, name):   # Python spells TEXTUREGROUP_WorldNormalMap TEXTUREGROUP_WORLD_NORMAL_MAP: match without case and underscores
        hits = [getattr(cls, n) for n in dir(cls) if not n.startswith('_') and n.replace('_', '').upper() == name.replace('_', '').upper()]
        if len(hits) != 1: raise Exception('%s has %d members named %s' % (cls.__name__, len(hits), name))
        return hits[0]
    def create(path, cls, factory):
        folder, name = path.rsplit('/', 1)
        a = at.create_asset(name, folder, cls, factory)
        if a is None: raise Exception('not made: ' + path)
        return a
    # 1 our old MICs and maps first: a map an old MIC still holds would not be deleted cleanly
    for p in [m['path'] for m in plan['mics']] + [t['path'] for t in plan['textures']]:
        if eal.does_asset_exist(p): eal.delete_asset(p)
    # 2 stand-ins at game paths, never cooked
    for p in plan['engine_textures']:   # does_asset_exist says no for them and a stand-in there is not made
        if not isinstance(unreal.load_asset(p), unreal.Texture2D): raise Exception(p + ' is not a Texture2D of the engine')
    for p in plan['game_textures']:
        if eal.does_asset_exist(p):
            if not isinstance(unreal.load_asset(p), unreal.Texture2D): raise Exception(p + ' is there and is not a Texture2D')
            continue
        eal.save_loaded_asset(create(p, unreal.Texture2D, unreal.Texture2DFactoryNew())); log('stand-in texture', p)
    for p in plan['profiles']:
        if eal.does_asset_exist(p):
            if not isinstance(unreal.load_asset(p), unreal.SubsurfaceProfile): raise Exception(p + ' is there and is not a SubsurfaceProfile')
            continue
        eal.save_loaded_asset(create(p, unreal.SubsurfaceProfile, unreal.SubsurfaceProfileFactory())); log('stand-in profile', p)
    for m in plan['masters']:
        mat = unreal.load_asset(m['path']) if eal.does_asset_exist(m['path']) else create(m['path'], unreal.Material, unreal.MaterialFactoryNew())
        if not isinstance(mat, unreal.Material): raise Exception(m['path'] + ' is there and is not a Material')
        mel.delete_all_material_expressions(mat)   # made again on every run: its texture samples set the MICs' referenced textures
        mat.set_editor_property('shading_model', enum(unreal.MaterialShadingModel, m['shading_model']))
        mat.set_editor_property('blend_mode', enum(unreal.BlendMode, m['blend_mode']))
        mat.set_editor_property('two_sided', m['two_sided'])
        for k, v in m['usage'].items():   # bUsedWithSkeletalMesh -> used_with_skeletal_mesh
            mat.set_editor_property(''.join('_' + c.lower() if c.isupper() else c for c in k[1:]).lstrip('_'), v)
        for i, p in enumerate(m['refs']):
            e = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -600, 240 * i)
            if p: e.set_editor_property('texture', unreal.load_asset(p))   # none: the master's null, an empty sample in its place
        mel.recompile_material(mat); eal.save_loaded_asset(mat, only_if_is_dirty=False)
        log('stand-in master', m['path'], len(m['refs']), 'texture samples')
    for p in plan['parents']:
        master = unreal.load_asset(p['master'])
        if eal.does_asset_exist(p['path']):
            mi = unreal.load_asset(p['path'])
            if not isinstance(mi, unreal.MaterialInstanceConstant): raise Exception(p['path'] + ' is there and is not a MIC')
            have = mi.get_editor_property('parent')
            if have is not None and have.get_path_name() != master.get_path_name():
                raise Exception('%s is there with the parent %s, not %s' % (p['path'], have.get_path_name(), p['master']))
        else: mi = create(p['path'], unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        mel.set_material_instance_parent(mi, master); mel.update_material_instance(mi)
        eal.save_loaded_asset(mi, only_if_is_dirty=False); log('stand-in MI', p['path'], 'under', p['master'])
    # 3 the maps, with the settings of the EVE texture each replaces; compression waits for the save (DeferCompression)
    t0 = time.time()
    for i, t in enumerate(plan['textures']):
        guard()
        folder, name = t['path'].rsplit('/', 1)
        f = unreal.TextureFactory()
        f.set_editor_property('defer_compression', True); f.set_editor_property('no_alpha', t['no_alpha'])
        f.set_editor_property('lod_group', enum(unreal.TextureGroup, t['lod_group']))
        task = unreal.AssetImportTask()
        for k, v in (('filename', t['file']), ('destination_path', folder), ('destination_name', name), ('automated', True),
                     ('replace_existing', True), ('save', False), ('factory', f)):
            task.set_editor_property(k, v)
        at.import_asset_tasks([task])
        tex = unreal.load_asset(t['path'])
        if not isinstance(tex, unreal.Texture2D): raise Exception('import failed: ' + t['path'])
        # set after the import: the factory keeps its loader's compression and may take a map for a normal map
        want = {'srgb': t['srgb'], 'compression_settings': enum(unreal.TextureCompressionSettings, t['compression']),
                'lod_group': enum(unreal.TextureGroup, t['lod_group']), 'lod_bias': t['lod_bias'], 'compression_no_alpha': t['no_alpha'],
                'mip_gen_settings': unreal.TextureMipGenSettings.TMGS_FROM_TEXTURE_GROUP}
        for k, v in want.items():
            if tex.get_editor_property(k) != v: tex.set_editor_property(k, v)
        bad = [k for k, v in want.items() if tex.get_editor_property(k) != v]
        size = [tex.blueprint_get_size_x(), tex.blueprint_get_size_y()]
        if bad or size != t['size']:
            raise Exception('%s: settings %s, size %s (expected %s)' % (t['path'], bad, size, t['size']))
        eal.save_loaded_asset(tex, only_if_is_dirty=False)
        log('map', t['path'], t['format'], 'x'.join(map(str, size)), 'sRGB' if t['srgb'] else 'linear', t['compression'], t['lod_group'], 'LOD bias %d' % t['lod_bias'],
            '%d s' % (time.time() - t0), 'MemAvailable %.1f GB' % avail_gb())
        unload([tex])
    # 4 the MICs: parent and values only
    done = []
    for i, m in enumerate(plan['mics']):
        guard()
        mic = create(m['path'], unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        parent = unreal.load_asset(m['parent'])
        mel.set_material_instance_parent(mic, parent)
        for k, v in m['scalars'].items(): mel.set_material_instance_scalar_parameter_value(mic, k, v)
        for k, v in m['vectors'].items(): mel.set_material_instance_vector_parameter_value(mic, k, unreal.LinearColor(*v))
        maps = {k: unreal.load_asset(v) for k, v in m['textures'].items()}
        for k, v in maps.items():
            if v is None: raise Exception('%s: %s %s is not in the project' % (m['path'], k, m['textures'][k]))
            a, idx = m['params'][k]
            if a == 'GlobalParameter': mel.set_material_instance_texture_parameter_value(mic, k, v)
            else:   # the library sets global parameters only: a layer one (Raven's base colour) goes in by its ParameterInfo
                info = unreal.MaterialParameterInfo(k, enum(unreal.MaterialParameterAssociation, a), idx)
                mic.set_editor_property('texture_parameter_values', list(mic.get_editor_property('texture_parameter_values'))
                                        + [unreal.TextureParameterValue(parameter_info=info, parameter_value=v)])
        if m['override_profile']:   # else the parent's (a cloth MI without a profile of its own)
            mic.set_editor_property('override_subsurface_profile', True)
            mic.set_editor_property('subsurface_profile', unreal.load_asset(m['profile']))
        mel.update_material_instance(mic)
        got_parent = mic.get_editor_property('parent')
        bad = [] if got_parent is not None and got_parent.get_path_name() == parent.get_path_name() else ['parent']
        bad += [k for k, v in m['scalars'].items() if abs(mel.get_material_instance_scalar_parameter_value(mic, k) - v) > 1e-6]
        tv = mic.get_editor_property('texture_parameter_values')
        def held(k):   # the values the MIC holds under the texture's exact ParameterInfo
            a, idx = m['params'][k]; want = enum(unreal.MaterialParameterAssociation, a)
            return [x.parameter_value for x in tv if str(x.parameter_info.name) == k and x.parameter_info.association == want and x.parameter_info.index == idx]
        bad += [k for k in m['textures'] if held(k) != [maps[k]]]
        counts = [len(mic.get_editor_property(x)) for x in ('scalar_parameter_values', 'vector_parameter_values', 'texture_parameter_values')]
        if counts != [len(m['scalars']), len(m['vectors']), len(m['textures'])]: bad.append('parameter counts %s' % counts)
        if bad: raise Exception('%s: %s' % (m['path'], bad))
        eal.save_loaded_asset(mic, only_if_is_dirty=False)
        log('MIC', m['path'], 'parent', m['parent'], 'values', counts, 'MemAvailable %.1f GB' % avail_gb())
        done += [mic] + list(maps.values())
        if len(done) > 64: unload([o for o in done if o.get_path_name().startswith(SBO)]); done = []

def driver():
    a = sys.argv[1:]
    def arg(k):
        if k not in a: sys.exit('missing ' + k)
        return os.path.abspath(os.path.expanduser(a[a.index(k) + 1]))
    engine, project = arg('--engine'), arg('--project')
    manifests = [os.path.abspath(os.path.expanduser(a[i + 1])) for i, k in enumerate(a) if k == '--manifest']
    if not manifests: sys.exit('missing --manifest')
    mans = [json.load(open(m)) for m in manifests]
    work = arg('--work') if '--work' in a else os.path.dirname(manifests[0])
    os.makedirs(work, exist_ok=True)
    parts = mesh_parts(mans); skins = [m for m in mans if m.get('mics')]
    plan, planf = None, ''
    try:
        if skins:
            if '--masters' not in a: sys.exit('a skin manifest needs --masters')
            plan = skin_plan(skins, load_masters(arg('--masters')))
            planf = os.path.join(work, 'skin_plan.json'); json.dump(plan, open(planf, 'w'), indent=1)
            print('skin plan:', len(plan['textures']), 'maps,', len(plan['mics']), 'MICs,', len(plan['parents']), 'EVE MIs,',
                  len(plan['masters']), 'masters,', len(plan['game_textures']), 'game textures,', len(plan['engine_textures']), 'engine textures,', planf)
        never, roots = never_cook(parts, plan), cook_roots(mans)
        check_never(never, roots)
    except ValueError as e:
        sys.exit('plan: %s' % e)
    ed = os.path.join(engine, 'Engine/Binaries/Linux/UE4Editor-Cmd'); up = os.path.join(project, 'SB.uproject')
    if os.path.basename(project) != 'SB': sys.exit('the project folder must be named SB: the cooked tree is SB/Content = /Game')
    if not os.path.exists(up):
        os.makedirs(os.path.join(project, 'Config'), exist_ok=True); os.makedirs(os.path.join(project, 'Content'), exist_ok=True)
        json.dump({'FileVersion': 3, 'EngineAssociation': '', 'Category': '', 'Description': '',
                   'Plugins': [{'Name': 'PythonScriptPlugin', 'Enabled': True}, {'Name': 'EditorScriptingUtilities', 'Enabled': True}]},
                  open(up, 'w'), indent=1)
        open(os.path.join(project, 'Config/DefaultEngine.ini'), 'w').write(
            '[/Script/HardwareTargeting.HardwareTargetingSettings]\nTargetedHardwareClass=Desktop\nAppliedTargetedHardwareClass=Desktop\n'
            'DefaultGraphicsPerformance=Maximum\nAppliedDefaultGraphicsPerformance=Maximum\n\n'
            '[/Script/LinuxTargetPlatform.LinuxTargetSettings]\n!TargetedRHIs=ClearArray\n')
        print('made project', up)
    open(os.path.join(project, 'Config/DefaultGame.ini'), 'w').write(
        '[/Script/UnrealEd.ProjectPackagingSettings]\n' + ''.join('+DirectoriesToNeverCook=(Path="%s")\n' % n for n in never))
    print('never cooked:', never)
    print('cooked:', roots)

    def guard():
        if subprocess.run(['pgrep', '-x', 'UE4Editor'], capture_output=True).stdout or \
           subprocess.run(['pgrep', '-f', 'UE4Editor-Cmd'], capture_output=True).stdout:
            sys.exit('another Unreal editor runs: stop')
        if avail_gb() < 6: sys.exit('MemAvailable %.1f GB < 6 GB: stop' % avail_gb())

    def run(cmd, logpath, done, env=None, limit=3600):
        guard()
        out = open(logpath, 'w')
        p = subprocess.Popen(['nice', '-n', '10', 'taskset', '-c', '3-7,11-15'] + cmd, stdout=out, stderr=subprocess.STDOUT,
                             env=dict(os.environ, **(env or {})), start_new_session=True)
        t0 = time.time(); ok = False
        while time.time() - t0 < limit:
            time.sleep(5)
            if done(): ok = True; time.sleep(5); break
            if p.poll() is not None: ok = done(); break
        if p.poll() is None: os.kill(p.pid, signal.SIGKILL); p.wait()
        out.close(); return ok

    # the maps take most of the time: about 10 s each to import and compress, 20 s each in the cook
    ntex = len(plan['textures']) if plan else 0
    ilog = os.path.join(work, 'ue_import.log')
    if os.path.exists(ilog): os.remove(ilog)
    def import_done():
        return os.path.exists(ilog) and ('\n' + DONE in open(ilog).read() or 'ERROR' in open(ilog).read())
    imported = run([ed, up, '-run=pythonscript', '-script=' + os.path.abspath(__file__), '-unattended', '-nullrhi', '-NoLogTimes', '-stdout'],
        os.path.join(work, 'ue_import_stdout.log'), import_done,
        env={'SBO_CHAR_MANIFESTS': json.dumps(manifests), 'SBO_CHAR_SKINPLAN': planf, 'SBO_CHAR_LOG': ilog}, limit=3600 + 30 * ntex)
    text = open(ilog).read() if os.path.exists(ilog) else ''
    print(text[-20000:])
    if not imported or DONE not in text: sys.exit('import failed, see ' + ilog)

    clog = os.path.join(work, 'ue_cook.log')
    def cook_done():
        s = open(clog, errors='replace').read() if os.path.exists(clog) else ''
        return 'Success - 0 error(s)' in s or 'Failure - ' in s or 'COMMANDLET' in s and 'exited' in s
    out_root = os.path.join(project, 'Saved', 'Cooked', 'LinuxNoEditor')
    if os.path.isdir(out_root): shutil.rmtree(out_root)
    cooked_ok = run([ed, up, '-run=cook', '-targetplatform=LinuxNoEditor'] +
                    ['-COOKDIR=' + os.path.join(project, r.replace('/Game/', 'Content/', 1)) for r in roots] +
                    ['-NoDefaultMaps', '-NoGameAlwaysCook', '-unattended', '-NoLogTimes', '-stdout'], clog, cook_done, limit=5400 + 30 * ntex)
    tail = [l for l in open(clog, errors='replace').read().splitlines() if 'error' in l.lower() or 'Success' in l or 'Failure' in l]
    print('\n'.join(tail[-20:]))
    if not cooked_ok or 'Success - 0 error(s)' not in open(clog, errors='replace').read():
        sys.exit('cook failed, see ' + clog)
    content = os.path.join(out_root, 'SB', 'Content')
    on_disk = lambda p: os.path.join(content, p.replace('/Game/', '', 1))
    want = expected_cooked(mans)
    for p, is_mesh in sorted(want.items()):
        f = on_disk(p) + '.uasset'
        if not (os.path.exists(f) and os.path.exists(f[:-6] + 'uexp')): sys.exit('not cooked: ' + f)
        if is_mesh: print('cooked', f, os.path.getsize(f), os.path.getsize(f[:-6] + 'uexp'))
    got = {'/Game/' + os.path.relpath(os.path.join(r, f), content).rsplit('.', 1)[0] for r, _, fs in os.walk(content) for f in fs}
    extra = sorted(got - set(want))
    if extra: sys.exit('cooked packages no manifest makes (stand-ins or old assets): %s' % extra[:20])
    print('cooked packages:', len(got), '(meshes %d, maps and MICs %d)' % (sum(want.values()), len(want) - sum(want.values())))
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import refpatch
    for man, _, part in parts: refpatch.patch(on_disk(man['dest'] + '/' + part['asset']) + '.uasset', part.get('bones', man['bones']))
    print('COOK OK', ' '.join(on_disk(r) for r in roots))

if unreal is not None and os.environ.get('SBO_CHAR_MANIFESTS'): in_editor()
elif __name__ == '__main__': driver()
