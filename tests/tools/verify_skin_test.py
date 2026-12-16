#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/verify.py check_mic, check_texture and imports on made-up eve-extract json and a made-up cooked
package. A MIC as skinbake.py's manifest wants it passes. Each broken copy fails: a static permutation flag, static
parameters, inline shader maps, a base property override, a PhysMaterial, another parent, a profile without its
override, a value off by more than 1e-6, a name missing or added, a layer parameter, a name outside the master's runtime
list, a role of the master not set (BakedNormal and DMSE on MA_HumanSkin_Ver01), a feature the suit keeps set, a referenced texture missing, an export bundle of a permuted MI's size or none at all. A referenced texture list
in another order is only a note. A map passes with Unreal's defaults for absent keys and fails on each setting, its LOD bias too. A biased map's first mip
in the package is its LOD bias. A base colour of a DXT5 EVE texture
fails when it is not DXT5. A cloth MIC (skinbake.py's cloth mode) passes with Raven's layer parameter its cloth MI
lists, without a profile override where the manifest has none and with her profile where it has one. It fails on a
profile override its manifest entry lacks or the reverse, its layer parameter as a global one or at another index, a
layer parameter its cloth MI's json lacks or without that json, its base colour role not set. An
import of SBO's folder is found in our container and nowhere else.
Run: python3 -I tests/tools/verify_skin_test.py"""
import copy
import importlib.util
import struct
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('verify', ROOT / 'tools/characters/verify.py')
v = importlib.util.module_from_spec(spec); spec.loader.exec_module(v)
TMP = tempfile.TemporaryDirectory(); WORK = Path(TMP.name)

G = 'EMaterialParameterAssociation::GlobalParameter'
REFS = ['/Game/Art/Character/PC/CH_P_EVE_Head/Textures/Tex_P_EVE_Head_N', '/Game/Art/Character/Generic/GlobalTexture/T_Black_Linear']
master = {'Type': 'Material', 'Package': '/Game/M/MA_Skin_EVE', 'Properties': {'CachedExpressionData': {
    'ReferencedTextures': [{'ObjectPath': r + '.0'} for r in REFS], 'Parameters': {
        'RuntimeEntries': {'ParameterInfos': [{'Name': 'BaseSSS'}, {'Name': 'EmissivePower'}]},
        'RuntimeEntries[1]': {'ParameterInfos': [{'Name': 'BaseTint'}]},
        'RuntimeEntries[2]': {'ParameterInfos': [{'Name': 'BaseColor'}, {'Name': 'MicroNormal'}]}}}}}
entry = {'mic': '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_MI_X', 'parent': '/Game/Art/Character/PC/X/Materials/MI_X',
         'profile': '/Game/Art/Character/NPC/CH_NPC_01/Textures/CH_G_Lilly_Profile', 'scalars': {'BaseSSS': 0.5},
         'vectors': {'BaseTint': [1.1, 0.967586, 0.803507, 0.0]},
         'textures': {'BaseColor': '/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_X_A', 'MicroNormal': '/Game/Art/Materials/HEad/skin_n'}}
def ref(p): return {'ObjectName': "X'%s'" % p.rsplit('/', 1)[1], 'ObjectPath': p + '.0'}
def pv(name, value): return {'ParameterInfo': {'Name': name, 'Association': G, 'Index': -1}, 'ParameterValue': value, 'ExpressionGUID': '0-0-0-0'}
good = [{'Type': 'MaterialInstanceConstant', 'Name': 'MI_SBO_lily_MI_X', 'LoadedMaterialResources': [], 'Properties': {
    'Parent': ref(entry['parent']), 'bOverrideSubsurfaceProfile': True, 'SubsurfaceProfile': ref(entry['profile']),
    'ScalarParameterValues': [pv('BaseSSS', 0.5)],
    'VectorParameterValues': [pv('BaseTint', {'R': 1.1, 'G': 0.967586, 'B': 0.803507, 'A': 0.0, 'Hex': 'x'})],
    'TextureParameterValues': [pv('BaseColor', ref(entry['textures']['BaseColor'])), pv('MicroNormal', ref(entry['textures']['MicroNormal']))],
    'BasePropertyOverrides': {'ShadingModel': 'EMaterialShadingModel::MSM_SubsurfaceProfile', 'OpacityMaskClipValue': 0.3333},
    'CachedReferencedTextures': [ref(r) for r in REFS]}}]

fails, notes = v.check_mic(good, entry, master, 4200)
assert fails == [] and notes == [], (fails, notes)
def bad(what, change, entry_change=None, bundle=4200):
    js, e = copy.deepcopy(good), copy.deepcopy(entry); change(js[0]['Properties'], js[0])
    if entry_change: entry_change(e)
    f, _ = v.check_mic(js, e, master, bundle)
    assert f, what + ' passed'
P = lambda f: (lambda p, o: f(p))
bad('a static permutation flag', P(lambda p: p.update(bHasStaticPermutationResource=True)))
bad('static parameters', P(lambda p: p.update(StaticParameters={'StaticSwitchParameters': [{'Value': True}]})))
bad('inline shader maps', lambda p, o: o.update(LoadedMaterialResources=[{}]))
bad('a base property override', P(lambda p: p['BasePropertyOverrides'].update(bOverride_BlendMode=True)))
bad('a PhysMaterial', P(lambda p: p.update(PhysMaterial=ref('/Game/P/PM'))))
bad('another parent', P(lambda p: p.update(Parent=ref('/Game/Art/Character/PC/X/Materials/MI_Y'))))
bad('a profile without its override', P(lambda p: p.pop('bOverrideSubsurfaceProfile')))
bad('another profile', P(lambda p: p.update(SubsurfaceProfile=ref('/Game/Art/Character/PC/CH_P_EVE_Head/Materials/CH_G_EVE_Profile'))))
bad('a scalar off', P(lambda p: p['ScalarParameterValues'][0].update(ParameterValue=0.5001)))
bad('a vector off', P(lambda p: p['VectorParameterValues'][0]['ParameterValue'].update(G=0.9)))
bad('another texture', P(lambda p: p['TextureParameterValues'][0].update(ParameterValue=ref('/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_Y_A'))))
bad('a name missing', P(lambda p: p['ScalarParameterValues'].clear()))
bad('a name added', P(lambda p: p['ScalarParameterValues'].append(pv('EmissivePower', 1.0))))
bad('a layer parameter', P(lambda p: p['ScalarParameterValues'][0]['ParameterInfo'].update(Association='EMaterialParameterAssociation::LayerParameter')))
bad('a name outside the runtime list', P(lambda p: p['ScalarParameterValues'].append(pv('EdgeCutting', 0.0))),
    lambda e: e['scalars'].update(EdgeCutting=0.0))
# per master: each role the master has is set under its name, no feature the suit keeps is set (both as the manifest says)
bad('a role not set', P(lambda p: p['TextureParameterValues'].pop()), lambda e: e['textures'].pop('MicroNormal'))
bad('a feature of the suit set', P(lambda p: p['ScalarParameterValues'].append(pv('EmissivePower', 1.0))), lambda e: e['scalars'].update(EmissivePower=1.0))
hm = copy.deepcopy(master); hm['Package'] = '/Game/M/MA_HumanSkin_Ver01'
hm['Properties']['CachedExpressionData']['Parameters']['RuntimeEntries[2]']['ParameterInfos'] = [{'Name': n} for n in ('BaseColor', 'BakedNormal', 'DMSE', 'MaskTexture', 'MicroNormal')]
hj, he = copy.deepcopy(good), copy.deepcopy(entry)
for k in ('BakedNormal', 'DMSE'):
    he['textures'][k] = '/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_X_' + k; hj[0]['Properties']['TextureParameterValues'].append(pv(k, ref(he['textures'][k])))
assert v.check_mic(hj, he, hm, 4200) == ([], []), v.check_mic(hj, he, hm, 4200)
hj2, he2 = copy.deepcopy(hj), copy.deepcopy(he); hj2[0]['Properties']['TextureParameterValues'].pop(); he2['textures'].pop('DMSE')
assert any('DMSE' in f for f in v.check_mic(hj2, he2, hm, 4200)[0]), 'a MIC on MA_HumanSkin_Ver01 without DMSE passed'
hj2, he2 = copy.deepcopy(hj), copy.deepcopy(he); he2['textures']['MaskTexture'] = '/Game/T/STK'; hj2[0]['Properties']['TextureParameterValues'].append(pv('MaskTexture', ref('/Game/T/STK')))
assert any('MaskTexture' in f for f in v.check_mic(hj2, he2, hm, 4200)[0]), 'a MIC on MA_HumanSkin_Ver01 that sets the stocking mask passed'
bad('a referenced texture missing', P(lambda p: p['CachedReferencedTextures'].pop()))
bad('a permuted size', P(lambda p: None), bundle=74248)
bad('no bundle', P(lambda p: None), bundle=None)
bad('a bundle over 32 KB', P(lambda p: None), bundle=32768)
assert v.check_mic(good, entry, master, 10454) == ([], []), 'a tagged MIC of 10454 bytes failed'
js = copy.deepcopy(good); js[0]['Properties']['CachedReferencedTextures'].reverse()
fails, notes = v.check_mic(js, entry, master, 4200)
assert fails == [] and len(notes) == 1, (fails, notes)

# a cloth MIC (skinbake.py's cloth mode): parent the cloth MI, its base colour by the cloth MI's exact ParameterInfo (a
# layer parameter on Raven's, which the cloth MI's json lists among its cached layer parameters), no profile override
# where the cloth MI has none, the role the manifest names set
L = 'EMaterialParameterAssociation::LayerParameter'
cmaster = {'Type': 'Material', 'Package': '/Game/M/MA_CH_M_NA_53_Costume', 'Properties': {'CachedExpressionData': {
    'ReferencedTextures': [{'ObjectPath': r + '.0'} for r in REFS] + [None], 'Parameters': {
        'RuntimeEntries[2]': {'ParameterInfos': [{'Name': 'BakeNormal'}, {'Name': 'ShadingModelMask'}]}}}}}
cmi = {'Type': 'MaterialInstanceConstant', 'Package': '/Game/Art/Character/PC/CH_P_EVE_11/Materials/MI_CH_NPC_Raven_01_Suit01', 'Properties': {
    'CachedLayerParameters': {'RuntimeEntries[2]': {'ParameterInfos': [{'Name': 'Basecolor', 'Association': L, 'Index': 0}]}}}}
centry = {'mic': '/Game/Art/Character/SBO/Lily/Skin/MI_SBO_lily_MI_CH_NPC_Raven_01_Suit01', 'parent': cmi['Package'], 'kind': 'cloth',
          'profile': '', 'override_profile': False, 'scalars': {}, 'vectors': {},
          'textures': {'Basecolor': '/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_CH_NPC_Raven_01_Suit01_A_A'},
          'params': [{'name': 'Basecolor', 'association': 'LayerParameter', 'index': 0}], 'roles': {'BaseColor': 'Basecolor'}}
cgood = [{'Type': 'MaterialInstanceConstant', 'Name': 'MI_SBO_lily_MI_CH_NPC_Raven_01_Suit01', 'LoadedMaterialResources': [], 'Properties': {
    'Parent': ref(centry['parent']), 'TextureParameterValues': [{'ParameterInfo': {'Name': 'Basecolor', 'Association': L, 'Index': 0},
                                                                 'ParameterValue': ref(centry['textures']['Basecolor']), 'ExpressionGUID': '0-0-0-0'}],
    'CachedReferencedTextures': [ref(r) for r in REFS] + [None]}}]
assert v.check_mic(cgood, centry, cmaster, 10454, cmi) == ([], []), v.check_mic(cgood, centry, cmaster, 10454, cmi)
def cbad(what, change, entry_change=None, parent=cmi):
    js, e = copy.deepcopy(cgood), copy.deepcopy(centry); change(js[0]['Properties'])
    if entry_change: entry_change(e)
    assert v.check_mic(js, e, cmaster, 10454, parent)[0], what + ' passed'
cbad('a profile override on a cloth MIC whose cloth MI has none', lambda p: p.update(bOverrideSubsurfaceProfile=True, SubsurfaceProfile=ref(entry['profile'])))
cbad('the layer parameter as a global one', lambda p: p['TextureParameterValues'][0]['ParameterInfo'].update(Association=G, Index=-1))
cbad('another layer index', lambda p: p['TextureParameterValues'][0]['ParameterInfo'].update(Index=1))
cbad('a layer parameter its cloth MI lacks', lambda p: None, None, dict(cmi, Properties={'CachedLayerParameters': {}}))
cbad('a layer parameter without the cloth MI json', lambda p: None, None, None)
cbad('its base colour role not set', lambda p: p['TextureParameterValues'].clear(), lambda e: (e['textures'].clear(), e['params'].clear()))
# where the cloth MI overrides the profile (MI_CH_P_EVE_06_Stocking) the cloth MIC sets hers with the override
oj, oe = copy.deepcopy(cgood), dict(copy.deepcopy(centry), override_profile=True, profile=entry['profile'])
oj[0]['Properties'].update(bOverrideSubsurfaceProfile=True, SubsurfaceProfile=ref(entry['profile']))
assert v.check_mic(oj, oe, cmaster, 10454, cmi) == ([], []), v.check_mic(oj, oe, cmaster, 10454, cmi)
oj[0]['Properties'].pop('bOverrideSubsurfaceProfile')
assert v.check_mic(oj, oe, cmaster, 10454, cmi)[0], 'a cloth MIC without the profile override its manifest entry sets passed'

tex = {'size': [4096, 4096], 'format': 'PF_DXT5', 'mips': 13, 'srgb': False, 'compression': 'TC_Default', 'lod_group': 'TEXTUREGROUP_Project07'}
tj = [{'Type': 'Texture2D', 'SizeX': 4096, 'SizeY': 4096, 'PixelFormat': 'PF_DXT5', 'FirstMipToSerialize': 0, 'Mips': [{}] * 13,
       'Properties': {'SRGB': False, 'LODGroup': 'TextureGroup::TEXTUREGROUP_Project07'}}]
assert v.check_texture(tj, tex) == [], v.check_texture(tj, tex)
for what, change in (('DXT1', lambda o: o.update(PixelFormat='PF_DXT1')), ('size', lambda o: o.update(SizeX=2048)),
                     ('mips', lambda o: o.update(Mips=[{}] * 12)), ('first mip', lambda o: o.update(FirstMipToSerialize=1)),
                     ('sRGB by default', lambda o: o['Properties'].pop('SRGB')),
                     ('compression', lambda o: o['Properties'].update(CompressionSettings='TextureCompressionSettings::TC_Normalmap')),
                     ('LOD group by default', lambda o: o['Properties'].pop('LODGroup')), ('LOD bias', lambda o: o['Properties'].update(LODBias=1))):
    j = copy.deepcopy(tj); change(j[0])
    assert v.check_texture(j, tex), what + ' passed'
# SB's own textures with LOD bias n always have their first n mips stripped (FirstMipToSerialize n, the mip list whole:
# CH_P_EVE_25_Upper_A 2048, bias 1, first mip 1, 12 mips; 25_Upper_ORM bias 2, first mip 2): the cook does the same
j = copy.deepcopy(tj); j[0]['Properties']['LODBias'] = 1; j[0]['FirstMipToSerialize'] = 1
assert v.check_texture(j, dict(tex, lod_bias=1)) == [], ('the LOD bias of the manifest failed', v.check_texture(j, dict(tex, lod_bias=1)))
j[0]['FirstMipToSerialize'] = 0; assert v.check_texture(j, dict(tex, lod_bias=1)), 'a biased map with its top mip in the package passed'
assert v.check_texture(tj, dict(tex, lod_bias=1)), 'a map without the LOD bias of the manifest passed'
# a base colour cooked DXT1 for a DXT5 EVE texture (a masked suit's skin cut) fails, even when the manifest says DXT1
a1 = dict(tex, kind='A', srgb=True, format='PF_DXT1', source_settings={'format': 'PF_DXT5'})
j = copy.deepcopy(tj); j[0].update(PixelFormat='PF_DXT1'); j[0]['Properties']['SRGB'] = True
assert v.check_texture(j, a1), 'a DXT1 base colour of a DXT5 EVE texture passed'
assert v.check_texture(j, dict(a1, source_settings={'format': 'PF_DXT1'})) == [], 'a DXT1 base colour of a DXT1 EVE texture failed'

def fstr(s): b = s.encode('latin-1') + b'\0'; return struct.pack('<i', len(b)) + b
def package(path, imps):
    """a cooked package header as verify.imports reads it: tag, legacy version -7 and the UE3 one, versions, no custom
    versions, header size, folder, flags, the name and import tables"""
    names = sorted({x for c, _, n in imps for x in ('/Script/CoreUObject', c, n)})
    ni = {n: i for i, n in enumerate(names)}
    head = struct.pack('<iiiiii', -1641380927, -7, 864, 522, 0, 0) + struct.pack('<i', 0) + fstr('None') + struct.pack('<I', 0x80000000)
    size = len(head) + 8 + 8 + 8 + 8
    table = b''.join(fstr(n) + b'\0' * 4 for n in names)
    head += struct.pack('<ii', len(names), size) + b'\0' * 8 + struct.pack('<ii', 0, 0) + struct.pack('<ii', len(imps), size + len(table))
    rows = b''.join(struct.pack('<iiiiiii', ni['/Script/CoreUObject'], 0, ni[c], 0, o, ni[n], 0) for c, o, n in imps)
    open(path, 'wb').write(head + table + rows)
imps = [('Package', 0, '/Script/Engine'), ('Package', 0, '/Game/Art/Character/PC/X/Materials/MI_X'),
        ('Package', 0, '/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_X_A'), ('Package', 0, '/Game/Art/Nope/Z')]
package(WORK / 'p.uasset', imps)
script, files = {'/script/engine'}, {'sb/content/art/character/pc/x/materials/mi_x.uasset'}
flags, got, pk, miss = v.imports(str(WORK / 'p.uasset'), script, files, ['Art/Character/SBO/Lily/Skin/T_SBO_lily_X_A.uasset'])
assert flags == 0x80000000 and len(got) == 4 and miss == ['/Game/Art/Nope/Z'], (hex(flags), got, miss)
assert '/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_X_A' in pk and '/Script/Engine' not in pk, pk
_, _, _, miss = v.imports(str(WORK / 'p.uasset'), script, files, [])
assert miss == ['/Game/Art/Character/SBO/Lily/Skin/T_SBO_lily_X_A', '/Game/Art/Nope/Z'], miss
print('verify_skin_test OK')
