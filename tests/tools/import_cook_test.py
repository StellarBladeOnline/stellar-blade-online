#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/unreal/import_cook.py, the driver's plan without Unreal: a mesh manifest and a skin manifest (two
EVE skin MIs, one in a DLC folder, two groups each, three baked maps) with a made-up master. The plan must list the
maps with their settings (LOD bias 0, the manifest's bias 1 too), the stand-ins (game textures of the MICs and of the master in its order, the profile, the
master, each EVE MI under it), the never-cook folders (every stand-in's, none holding a cook folder) and one cook folder
for the Lily folder and its Skin sub-folder. A master's one null texture keeps its place in the stand-in's list. A
texture of the engine is listed apart: it gets no stand-in and its folder is never cooked. Two
cloth MICs (skinbake.py's cloth mode) set her profile only where their cloth MI overrides one. A third sets Raven's base
colour as the layer parameter its cloth MI's json lists. Each broken copy must stop the plan: a master with two null
textures, a parameter of a skin MIC that is not global, a skin MIC without her profile, a cloth MIC whose profile and
override disagree, a layer parameter its cloth MI's json lacks or without that json, a global cloth parameter with an
index, a cloth texture without exactly one ParameterInfo, a name
outside the master's runtime list, a master without json, a DXT5 map whose alpha is all 255 (Unreal would cook DXT1),
a PNG that does not hash as the manifest says, a size the PNG does not have, a format SB's skin maps do not use, a
texture under SBO's folder that is no baked map, a map no MIC uses, a parent other than the EVE MI. A never-cook folder
that holds a cook folder fails, as does a cooked package no manifest makes.
Run: python3 -I tests/tools/import_cook_test.py"""
import copy
import hashlib
import importlib.util
import json
import sys
import tempfile
from pathlib import Path
try: from PIL import Image
except ImportError:
    print('import_cook_test: not tested: no Pillow here'); sys.exit(0)

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('import_cook', ROOT / 'tools/characters/unreal/import_cook.py')
ic = importlib.util.module_from_spec(spec); spec.loader.exec_module(ic)
TMP = tempfile.TemporaryDirectory(); WORK = Path(TMP.name)

SKIN = '/Game/Art/Character/SBO/Lily/Skin/'
MASTER = '/Game/Art/Character/Generic/GlobalMasterMaterials/Skin/MA_Skin_EVE'
REFS = ['/Game/Art/Character/PC/CH_P_EVE_Head/Textures/Tex_P_EVE_Head_N', '/Game/Art/FX/Tex/Pattern/Noise/T_A_NoiseDust_02',
        '/Game/Art/Character/Generic/GlobalTexture/T_Black_Linear']
PROFILE = '/Game/Art/Character/NPC/CH_NPC_01/Textures/CH_G_Lilly_Profile'
EVE = ['/Game/Art/Character/PC/CH_P_EVE_09/Materials/MI_P_EVE_09_Skin', '/Game/DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials/MI_Nier_04_Skin']

def png(name, mode, colour):
    p = WORK / name; Image.new(mode, (8, 8), colour).save(p); return str(p)
def tex(name, kind, fmt, srgb, comp, mode, colour):
    f = png(name + '.png', mode, colour)
    return {'file': f, 'kind': kind, 'format': fmt, 'srgb': srgb, 'compression': comp, 'lod_group': 'TEXTUREGROUP_Project06',
            'size': [8, 8], 'mips': 4, 'sha256': hashlib.sha256(open(f, 'rb').read()).hexdigest()}
def mic(eve, group, maps):
    n = eve.rsplit('/', 1)[1]
    return {'mic': SKIN + 'MI_SBO_%s_%s' % (group, n), 'parent': eve, 'parent_master': MASTER, 'association': 'GlobalParameter',
            'index': -1, 'override_profile': True, 'profile': PROFILE, 'scalars': {'BaseSSS': 0.5, 'Detail Tiling': 30.0},
            'vectors': {'BaseTint': [1.1, 0.967586, 0.803507, 0.0]}, 'textures': maps}

A, N, O = SKIN + 'T_SBO_lily_X_A', SKIN + 'T_SBO_lily_X_N', SKIN + 'T_SBO_lily_X_ORSS'
skin = {'textures': {A: tex('a', 'A', 'PF_DXT1', True, 'TC_Default', 'RGB', (200, 150, 120)),
                     N: dict(tex('n', 'N', 'PF_BC5', False, 'TC_Normalmap', 'RGB', (128, 128, 255)), lod_bias=1),
                     O: tex('o', 'ORSS', 'PF_DXT5', False, 'TC_Default', 'RGBA', (255, 124, 158, 164))},
        'mics': {eve: {g: mic(eve, g, {'BaseColor': A, 'BaseNormal': N, 'ORSS Mask': O, 'MicroNormal': '/Game/Art/Materials/HEad/skin_n'})
                       for g in ('lily', 'lily_stargazer')} for eve in EVE}}
mesh = {'dest': '/Game/Art/Character/SBO/Lily', 'skeleton': '/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Skeleton', 'bones': [],
        'parts': {'lily': {'asset': 'SBO_Lily_Artemis_Neck', 'fbx': 'neck.fbx',
                           'slots': [['MI_NPC_Lilly_Body_01', '/Game/Art/Character/NPC/CH_NPC_01/Materials/MI_NPC_Lilly_Body_01']]}}}
ma = {'Type': 'Material', 'Name': 'MA_Skin_EVE', 'Package': MASTER, 'Properties': {
    'ShadingModel': 'EMaterialShadingModel::MSM_SubsurfaceProfile', 'bUsedWithSkeletalMesh': True, 'bUsedWithMorphTargets': True,
    'CachedExpressionData': {'ReferencedTextures': [{'ObjectPath': r + '.0'} for r in REFS], 'Parameters': {
        'RuntimeEntries': {'ParameterInfos': [{'Name': n} for n in ('BaseSSS', 'Detail Tiling', 'EmissivePower')]},
        'RuntimeEntries[1]': {'ParameterInfos': [{'Name': 'BaseTint'}]},
        'RuntimeEntries[2]': {'ParameterInfos': [{'Name': n} for n in ('BaseColor', 'BaseNormal', 'ORSS Mask', 'MicroNormal')]}}}}}
(WORK / 'masters').mkdir(); json.dump([ma], open(WORK / 'masters' / 'MA_Skin_EVE.json', 'w'))
masters = ic.load_masters(str(WORK / 'masters'))
assert list(masters) == [MASTER], masters

plan = ic.skin_plan([skin], masters)
t = {x['path']: x for x in plan['textures']}
assert t[A]['no_alpha'] and not t[O]['no_alpha'] and not t[N]['no_alpha'], t
# every map cooks with LOD bias 0 at the PNG's size, the manifest's bias 1 too: the bake has the size SB cooks the EVE
# texture to, its bias already applied (CH_P_EVE_19_BB_A: 4096 with bias 1 cooks to 2048, the bake is 2048)
assert (t[N]['lod_bias'], t[A]['lod_bias'], t[N]['size'], t[A]['size']) == (0, 0, [8, 8], [8, 8]), t
assert (t[N]['compression'], t[N]['srgb'], t[O]['srgb'], t[A]['srgb']) == ('TC_Normalmap', False, False, True), t
assert plan['game_textures'] == sorted(REFS + ['/Game/Art/Materials/HEad/skin_n']), plan['game_textures']
assert plan['profiles'] == [PROFILE]
assert [(m['path'], m['refs'], m['shading_model']) for m in plan['masters']] == [(MASTER, REFS, 'MSM_SubsurfaceProfile')], plan['masters']
assert plan['masters'][0]['usage'] == {'bUsedWithSkeletalMesh': True, 'bUsedWithMorphTargets': True}, plan['masters'][0]['usage']
assert plan['masters'][0]['blend_mode'] == 'BLEND_Opaque' and not plan['masters'][0]['two_sided']
assert plan['parents'] == [{'path': e, 'master': MASTER} for e in sorted(EVE)], plan['parents']
assert len(plan['mics']) == 4 and all(m['textures']['BaseColor'] == A and m['profile'] == PROFILE for m in plan['mics'])

parts = ic.mesh_parts([mesh, skin])
never, roots = ic.never_cook(parts, plan), ic.cook_roots([mesh, skin])
assert roots == ['/Game/Art/Character/SBO/Lily'], roots
for f in ('/Game/Art/Character/PC', '/Game/Art/Character/NPC', '/Game/Art/Character/Generic/GlobalMasterMaterials/Skin',
          '/Game/Art/Character/Generic/GlobalTexture', '/Game/Art/FX/Tex/Pattern/Noise', '/Game/Art/Materials/HEad',
          '/Game/DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials'):
    assert f in never, (f, never)
assert not any(n.startswith('/Game/Art/Character/PC/') for n in never), never   # inside PC already
ic.check_never(never, roots)
for bad in (['/Game/Art/Character'], ['/Game/Art/Character/SBO/Lily/Skin']):
    try: ic.check_never(bad, roots); raise AssertionError('a never-cook folder overlapping %s passed' % bad)
    except ValueError: pass
def nulled(n):   # n null entries in the master's referenced textures (MA_CH_P_EVE_10 has one, its 10th)
    m = copy.deepcopy(masters); m[MASTER]['Properties']['CachedExpressionData']['ReferencedTextures'][1:1] = [None] * n
    return m
p = ic.skin_plan([skin], nulled(1))
assert p['masters'][0]['refs'] == REFS[:1] + [None] + REFS[1:], p['masters'][0]['refs']   # the stand-in's empty sample in its place
assert p['game_textures'] == plan['game_textures'], p['game_textures']
ic.check_never(ic.never_cook(parts, p), roots)
try: ic.skin_plan([skin], nulled(2)); raise AssertionError('a master with two null textures passed')
except ValueError as e: assert 'more than one null texture' in str(e), str(e)
# a texture of the engine (MA_CH_P_EVE_10 references /Engine/EngineMaterials/FlatNormal): no stand-in, never cooked
em = copy.deepcopy(masters); em[MASTER]['Properties']['CachedExpressionData']['ReferencedTextures'].append({'ObjectPath': '/Engine/EngineMaterials/FlatNormal.0'})
p = ic.skin_plan([skin], em)
assert p['engine_textures'] == ['/Engine/EngineMaterials/FlatNormal'] and p['game_textures'] == plan['game_textures'], p
assert plan['engine_textures'] == [] and p['masters'][0]['refs'][-1] == '/Engine/EngineMaterials/FlatNormal', p['masters']
assert '/Engine/EngineMaterials' in ic.never_cook(parts, p), ic.never_cook(parts, p)
want = ic.expected_cooked([mesh, skin])
assert want['/Game/Art/Character/SBO/Lily/SBO_Lily_Artemis_Neck'] is True and want[A] is False and len(want) == 1 + 3 + 4, want

# skinbake.py's cloth MICs: parent a cloth MI, its base colour by the MI's own ParameterInfo, her profile only where the
# cloth MI overrides one (MI_CH_P_EVE_06_Stocking does, MI_CH_P_EVE_06 does not)
CLOTH = ['/Game/Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06', '/Game/Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Stocking']
C = SKIN + 'T_SBO_lily_CH_P_EVE_06_D_A'
def cloth_mic(mi, ssp):
    return {'mic': SKIN + 'MI_SBO_lily_' + mi.rsplit('/', 1)[1], 'parent': mi, 'parent_master': MASTER, 'kind': 'cloth',
            'association': 'GlobalParameter', 'index': -1, 'params': [{'name': 'BaseColor', 'association': 'GlobalParameter', 'index': -1}],
            'override_profile': ssp, 'profile': PROFILE if ssp else '', 'scalars': {}, 'vectors': {}, 'textures': {'BaseColor': C}}
cloth = {'textures': {C: tex('c', 'A', 'PF_DXT1', True, 'TC_Default', 'RGB', (180, 140, 120))},
         'mics': {mi: {'lily': cloth_mic(mi, ssp)} for mi, ssp in zip(CLOTH, (False, True))}}
cp = ic.skin_plan([cloth], masters)
got = {m['parent']: (m['override_profile'], m['profile']) for m in cp['mics']}
assert got == {CLOTH[0]: (False, ''), CLOTH[1]: (True, PROFILE)}, got
assert cp['profiles'] == [PROFILE], cp['profiles']   # no empty profile stand-in
assert all(m['override_profile'] for m in plan['mics']), plan['mics']
assert {m['parent']: m['params'] for m in cp['mics']} == {mi: {'BaseColor': ['GlobalParameter', -1]} for mi in CLOTH}, cp['mics']
assert all(m['params'] == {k: ['GlobalParameter', -1] for k in m['textures']} for m in plan['mics']), plan['mics']
# Raven's cloth MI reads its base colour as a layer parameter (Basecolor, layer 0). The master's runtime list lacks it:
# the cloth MI's own json lists it among its cached layer parameters.
RAVEN = '/Game/Art/Character/PC/CH_P_EVE_11/Materials/MI_CH_NPC_Raven_01_Suit01'
(WORK / 'masters2').mkdir(); json.dump([ma], open(WORK / 'masters2' / 'MA_Skin_EVE.json', 'w'))
json.dump([{'Type': 'MaterialInstanceConstant', 'Name': 'MI_CH_NPC_Raven_01_Suit01', 'Package': RAVEN, 'Properties': {
    'CachedLayerParameters': {'RuntimeEntries[2]': {'ParameterInfos': [
        {'Name': 'Basecolor', 'Association': 'EMaterialParameterAssociation::LayerParameter', 'Index': 0}]}}}}],
    open(WORK / 'masters2' / 'MI_CH_NPC_Raven_01_Suit01.json', 'w'))
masters2 = ic.load_masters(str(WORK / 'masters2'))
assert sorted(masters2) == sorted([MASTER, RAVEN]), list(masters2)
raven = copy.deepcopy(cloth); raven['mics'][RAVEN] = {'lily': dict(cloth_mic(RAVEN, False), textures={'Basecolor': C},
    association='LayerParameter', index=0, params=[{'name': 'Basecolor', 'association': 'LayerParameter', 'index': 0}])}
rp = ic.skin_plan([raven], masters2)
assert {m['parent']: m['params'] for m in rp['mics']}[RAVEN] == {'Basecolor': ['LayerParameter', 0]}, rp['mics']
assert [x['path'] for x in rp['parents']] == sorted(CLOTH + [RAVEN]) and [x['path'] for x in rp['masters']] == [MASTER], rp

def broken(what, change, text, base=skin, ms=masters):
    s, m = copy.deepcopy(base), copy.deepcopy(ms)
    change(s, m)
    try: ic.skin_plan([s], m)
    except ValueError as e:
        assert text in str(e), (what, str(e)); return
    raise AssertionError(what + ' passed')
first = lambda s: s['mics'][EVE[0]]['lily']
broken('a layer parameter', lambda s, m: first(s).update(association='LayerParameter'), 'only global parameters')
broken('an index', lambda s, m: first(s).update(index=0), 'only global parameters')
broken('a skin MIC without her profile', lambda s, m: first(s).update(override_profile=False, profile=''), 'without the profile override')
cfirst = lambda s: s['mics'][CLOTH[0]]['lily']
broken('a cloth profile without its override', lambda s, m: cfirst(s).update(profile=PROFILE), 'a profile needs its override', cloth)
broken('a cloth override without a profile', lambda s, m: s['mics'][CLOTH[1]]['lily'].update(profile=''), 'a profile needs its override', cloth)
rfirst = lambda s: s['mics'][RAVEN]['lily']
broken('a layer parameter its cloth MI lacks', lambda s, m: rfirst(s)['params'][0].update(index=1), 'not among the layer parameters', raven, masters2)
broken('a layer parameter without the cloth MI json', lambda s, m: m.pop(RAVEN), 'no json with the cached layer parameters', raven, masters2)
broken('a cloth MI json as master', lambda s, m: rfirst(s).update(parent_master=RAVEN), 'no json for its master', raven, masters2)
broken('a global cloth parameter with an index', lambda s, m: cfirst(s)['params'][0].update(index=0), 'BaseColor GlobalParameter index 0', cloth)
broken('a cloth texture without its ParameterInfo', lambda s, m: cfirst(s)['params'][0].update(name='Basecolor'), 'one ParameterInfo per texture', cloth)
broken('a cloth texture with two ParameterInfos', lambda s, m: cfirst(s)['params'].append(dict(cfirst(s)['params'][0], association='LayerParameter', index=0)),
       'one ParameterInfo per texture', cloth)
broken('a layer parameter on a skin MIC', lambda s, m: first(s).update(params=[{'name': 'BaseColor', 'association': 'LayerParameter', 'index': 0}]),
       'only global parameters', skin)
broken('a name outside the runtime list', lambda s, m: first(s)['scalars'].update(EdgeCutting=0.0), 'not in the runtime list')
broken('a master without json', lambda s, m: m.clear(), 'no json for its master')
broken('a parent other than the EVE MI', lambda s, m: first(s).update(parent=EVE[1]), 'manifest key')
def opaque(s, m):
    f = png('o255.png', 'RGBA', (255, 124, 158, 255)); s['textures'][O].update(file=f, sha256=hashlib.sha256(open(f, 'rb').read()).hexdigest())
broken('a DXT5 map with every alpha 255', opaque, 'Unreal would cook DXT1')
def rgb5(s, m):
    f = png('o3.png', 'RGB', (255, 124, 158)); s['textures'][O].update(file=f, sha256=hashlib.sha256(open(f, 'rb').read()).hexdigest())
broken('a DXT5 map without alpha', rgb5, 'DXT5 needs a PNG with alpha')
broken('a hash', lambda s, m: s['textures'][A].update(sha256='0' * 64), 'does not hash')
broken('a size', lambda s, m: s['textures'][A].update(size=[16, 16], mips=5), 'the PNG is 8x8')
broken('a short mip chain', lambda s, m: s['textures'][A].update(mips=3), 'not the full chain')
broken('a format', lambda s, m: s['textures'][A].update(format='PF_BC7'), 'not a format')
broken('an sRGB normal map', lambda s, m: s['textures'][N].update(srgb=True), 'linear')
broken('a texture under SBO that is no baked map', lambda s, m: first(s)['textures'].update(BaseColor=SKIN + 'T_none'), 'not a baked map')
def unused(s, m):
    for g in s['mics'].values():
        for e in g.values(): e['textures'].pop('ORSS Mask')
broken('a map no MIC uses', unused, 'maps no MIC uses')
print('import_cook_test OK')
