#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/skincheck.py's rules on made-up data. EVE tone: a patch of EVE's texels inside her skin is flagged. A
slot that is all EVE's skin (the control) is flagged whole: a rule that takes the tone from the slot itself misses it.
On a plain EVE skin MI the control is whole with her darker knuckles and toes. The plan's plain MIs reach the slots that
wear them. On a painted MI EVE's paint is not her
skin. With skinbake's paint map a painted MI's control is whole too, its darker knuckles included. EVE's texel at her own tone is no EVE tone. The seen skin area of a slot counts what is skin. Cracks: two
vertices on one spot of EVE that part on her joints are a crack. A gap her pose opens between two parts is none.
Streaks: a block of streaks the bake has is flagged. A single crease line of her skin, a smooth tone change, a weave
EVE's texture has too and plain pores are not. Without the density rule the crease would be flagged. Streaks within 12
texels of a UV island's border do not count. Blocks that touch at a corner are one patch. Seams: a colour step and a 7
degree tilt of the normal at a material border go over SB's limit, a 5 degree tilt does not. A UV seam step EVE's
texture lacks is over, one EVE has is not. A tone step at a border between the bake's sources is flagged along it, one EVE
has too, a ramp or EVE's paint are not. A suit with such a step shows it on its sheet, in its slot's JSON and in its fail lines. Painted skin left EVE's, alpha flips, streak patches, the Lua map lookup and
the object paths are checked too. A suit draws and keeps cached the normal map its MIC sets under its master's name. A patch of 1 cm2 fails a suit and main then exits 1, one of 0.99 cm2 exits 0. Bad
input exits 2, a plan, manifest or suit that lacks a key too, a plan or manifest that is no JSON object too, a source map of another size than its slot's maps too.
With --necks each suit wears the band its mesh's suit_bands entry names, its frames in int8; a band the manifest lacks is an input error.
With --cuts a suit is its group's cut as suitfit.py baked it: positions and int8 frames as stored, glb vertices matched to the game suit's
render vertices in order; a missing cut and a glb vertex the suit lacks are input errors.
Run: python3 -I tests/tools/skincheck_test.py"""
import importlib.util
import os
import sys
import tempfile
from pathlib import Path
import numpy as np
try: import PIL  # noqa: F401
except ImportError:
    print('skincheck_test: not tested: no Pillow here'); sys.exit(0)

ROOT = Path(__file__).resolve().parents[2]
sys.argv = [sys.argv[0]]
spec = importlib.util.spec_from_file_location('skincheck', ROOT / 'tools/characters/skincheck.py')
sc = importlib.util.module_from_spec(spec); spec.loader.exec_module(sc)
K, S = sc.K, sc.S
rng = np.random.default_rng(7)
# a MIC on MA_HumanSkin_Ver01 names its normal map BakedNormal (skinbake.py's roles); the others BaseNormal
assert sc.normal_key({'roles': {'BaseNormal': 'BakedNormal'}}) == 'BakedNormal' and sc.normal_key({'textures': {}}) == 'BaseNormal'
# a cloth MIC names its base colour as its cloth master does (Basecolor on most of them); a skin MIC BaseColor
assert sc.color_key({'roles': {'BaseColor': 'Basecolor'}}) == 'Basecolor' and sc.color_key({'roles': {'BaseNormal': 'BakedNormal'}}) == 'BaseColor'
# EVE's texel of a cloth slot: the cloth texture its cloth MIC replaces, else the material's base colour before the PM_
# preview keys (MI_CH_P_EVE_25_Upper's PM_Diffuse is a fabric tile): the painted skin check compares the right map
import json
cj = os.path.join(tempfile.mkdtemp(), 'MI_C.json'); json.dump({'Textures': {'PM_Diffuse': {'ObjectPath': '/Game/G/Fabric_A.0'}, 'Basecolor': {'ObjectPath': '/Game/C/Cloth_A.0'}}}, open(cj, 'w'))
cc = sc.Check.__new__(sc.Check); cc.pak = type('P', (), {'png': staticmethod(lambda p: p + '.png')})(); cc.man = {'units': {'Cloth_D': {'kind': 'cloth', 'base': '/Game/C/Cloth_D'}}}
mr = tempfile.mkdtemp(); os.makedirs(os.path.join(mr, 'C', 'Materials', 'Remake')); os.makedirs(os.path.join(mr, 'D', 'Materials'))
for f in ('C/Materials/Remake/MI_UV01.json', 'D/Materials/MI_D.json'): open(os.path.join(mr, f), 'w').write('{}')
assert sorted(sc.material_jsons([mr])) == ['mi_d', 'mi_uv01'], 'a material json in a sub-folder of Materials is not found'
assert cc.cloth_file(cj) == '/Game/C/Cloth_A.png' and cc.cloth_file(cj, {'kind': 'cloth', 'unit': 'Cloth_D'}) == '/Game/C/Cloth_D.png' and cc.cloth_file(None) is None

# 1. EVE tone: her tone, EVE's skin 6 to 7 dE2000 away, a stocking EVE paints
her_lin = np.array([0.55, 0.36, 0.27]); eve_lin = np.array([0.62, 0.45, 0.38]); her = K.lab(her_lin)
n = 400; el = K.lab(eve_lin * (1 + 0.01 * rng.standard_normal((n, 3))))
paint = np.arange(n) >= 360; el[paint] = K.lab(np.array([0.05, 0.05, 0.06]))   # EVE's black stocking texels
bl = K.lab(her_lin * (1 + 0.01 * rng.standard_normal((n, 3)))); patch = (np.arange(n) >= 100) & (np.arange(n) < 140); bl[patch] = el[patch]
bl[paint] = el[paint]   # the bake keeps EVE's paint
assert K.de2000(K.lab(eve_lin), her) > 2, 'the test needs EVE\'s tone off hers'
fl = sc.evetone(bl, el, her)
assert (fl == patch).all(), f'EVE tone flags {np.nonzero(fl != patch)[0][:10]} off the patch'
ctl = sc.evetone(el, el, her)   # the control: the slot shows EVE's own skin
assert ctl[~paint].all() and not ctl[paint].any(), 'the control is not flagged whole'
# a plain EVE skin (the plan's plain MIs, baked whole): her darker knuckles and toes, over 6 from the median, are skin too
knuckle = (np.arange(n) >= 300) & (np.arange(n) < 340); el2 = el.copy(); el2[knuckle] = K.lab(eve_lin * [0.55, 0.42, 0.40])
assert (K.de2000(el2[knuckle], np.median(el2, 0)[None]) > sc.EVE_TONE['skin']).all(), 'the test needs knuckles off the median'
assert sc.evetone(el2, el2, her, plain=True).all(), 'the control of a plain EVE skin is not flagged whole'
assert not sc.evetone(el2, el2, her)[knuckle].any(), 'a painted MI keeps rule 2: only texels near its median are skin'
# EVE's texel at her own tone is no EVE tone, even shown as it is
near = (np.arange(n) >= 340) & (np.arange(n) < 360); el3 = el.copy(); el3[near] = K.lab(her_lin * (1 + 0.003 * rng.standard_normal((20, 3))))
assert (K.de2000(el3[near], her[None]) < sc.EVE_TONE['her']).all(), 'the test needs EVE texels at her tone'
ctl3 = sc.evetone(el3, el3, her, plain=True); assert ctl3[~near].all() and not ctl3[near].any(), f'{int(ctl3[near].sum())} texels at her tone flagged'
# skin_slot on a made-up slot, one triangle of 0.5 cm2 per texel of an 8 x 8 texture (all three corners on the texel)
k8 = np.arange(64); cen = np.stack([(k8 % 8 + 0.5) / 8, (k8 // 8 + 0.5) / 8], 1)
Ps = np.concatenate([[[3 * k, 0, 0], [3 * k + 1, 0, 0], [3 * k, 1, 0]] for k in k8]).astype(float); Fs = np.arange(192).reshape(64, 3)
ev = np.tile(eve_lin.astype(np.float32), (64, 1)); ev[48:56] = eve_lin * [0.55, 0.42, 0.40]; ev[56:] = [0.05, 0.05, 0.06]   # knuckles, paint
bk = np.tile(her_lin.astype(np.float32), (64, 1)); bk[40:64] = ev[40:64]   # the bake left EVE's skin on 40..55, kept her paint 56..63
slot = dict(P=Ps, F=Fs, uv=np.repeat(cen, 3, 0), eve=ev.reshape(8, 8, 3), base=bk.reshape(8, 8, 3), eve_tint=np.ones(3), tint=np.ones(3))
seen = k8 % 16 != 15   # 4 triangles no view shows: 15, 31, 47, 63
fl, cm2 = sc.skin_slot(dict(slot, plain=True), seen, her)
assert (fl == ((k8 >= 40) & seen)).all() and cm2 == 0.5 * seen.sum(), (np.nonzero(fl)[0], cm2)   # a plain MI has no paint: all of it is skin
fl, cm2 = sc.skin_slot(dict(slot, plain=False), seen, her)
assert (fl == ((k8 >= 40) & (k8 < 48) & seen)).all() and cm2 == 0.5 * seen[:48].sum(), (np.nonzero(fl)[0], cm2)
# a painted MI with skinbake's paint map: its skin is where the map's share is under 0.5, knuckles included (the
# control is whole on painted MIs too); the paint (56..63) is not skin
pm = np.zeros((8, 8, 4), np.float32); pm[7] = 1.0; pm[6, :4] = 0.4
fl, cm2 = sc.skin_slot(dict(slot, plain=False, paint=pm), seen, her)
assert (fl == ((k8 >= 40) & (k8 < 56) & seen)).all() and cm2 == 0.5 * seen[:56].sum(), (np.nonzero(fl)[0], cm2)
sh_ = np.where(paint, 1.0, np.where(knuckle, 0.2, 0.0)); assert (sc.evetone(el2, el2, her, share=sh_) == ~paint).all(), 'the control by the paint share'
assert not sc.evetone(el2, el2, her, share=np.where(knuckle, 0.6, sh_))[knuckle].any(), 'a texel the paint map marks as paint is skin'

# 2. cracks: a vertex split on EVE parts on her; two parts her pose moves apart do not count
P0 = np.array([[0, 0, 0], [0, 0, 0.004], [1, 0, 0], [1, 0, 0], [10, 0, 0], [14, 0, 0]], float)
P1 = P0 + np.array([[0, 0, 0], [0.2, 0, 0], [0, 0, 0], [0.05, 0, 0], [0, 0, 0], [3, 0, 0]])
pr, sep = sc.cracks(P0, P1)
assert [tuple(x) for x in pr] == [(0, 1), (2, 3)] and (sep > sc.CRACK[1]).tolist() == [True, False], (pr, sep)
assert len(sc.cracks(np.zeros((0, 3)), np.zeros((0, 3)))[0]) == 0

# 3. streaks on a 256 texture: pores everywhere, the bake's streak block, a crease, a smooth dome, a weave EVE has too
def pores(seed):
    r = np.random.default_rng(seed).standard_normal((256, 256, 1)).astype(np.float32); b = K.blur(r, 1.0)[..., 0]; return 60 + b / b.std()   # pores of 1 L* unit
Le, Lb = pores(1), pores(2)
cols = np.random.default_rng(3).standard_normal(256).astype(np.float32) * 3
Lb[20:120, 20:120] += cols[None, 20:120]   # streaks: constant down each column
Lb[180:183, 20:236] -= 6   # one crease line of her skin
yy, xx = np.mgrid[0:110, 0:110] * np.pi / 109; Lb[140:250, 140:250] = 60 + 8 * np.sin(xx) * np.sin(yy)   # a smooth tone dome, no pores
for L in (Lb, Le): L[140:240, 20:120] += cols[None, 20:120]   # a weave in both textures
st = sc.stripes(Lb, Le)
assert st[40:100, 40:100].mean() > 0.9, f'streak block flagged at {st[40:100, 40:100].mean():.2f}'
out = np.ones_like(st); out[:140, :140] = False
assert not st[out].any(), f'{int(st[out].sum())} texels flagged off the streak block'
old = dict(sc.STRIPE); sc.STRIPE['rho'] = 0
assert sc.stripes(Lb, Le)[178:185, 30:226].any(), 'without the density rule the crease is not flagged: the test cannot fail'
sc.STRIPE.update(old)
cm = np.zeros((64, 64), np.float32); cm[2:6, 2:6] = 0.25; cm[40:44, 40:42] = 0.5
assert sc.block_patches(cm, 8) == [4.0, 4.0] and sc.block_patches(cm, 64) == [8.0], (sc.block_patches(cm, 8), sc.block_patches(cm, 64))
dg = np.zeros((32, 32), np.float32); dg[7, 7] = dg[8, 8] = 1   # two blocks that touch at a corner are one patch
assert sc.block_patches(dg, 8) == [2.0], sc.block_patches(dg, 8)
# the island inset: streak texels within 12 texels of a UV island's border do not count (its edge reads as a line)
uvq = np.array([[0.25, 0.25], [0.75, 0.25], [0.75, 0.75], [0.25, 0.75]]); Pq = np.c_[uvq * 32, np.zeros(4)]   # 16 x 16 cm, 0.25 cm2 per texel
_, pt, _ = sc.stripe_flags(np.ones((64, 64), bool), Pq, np.array([[0, 1, 2], [0, 2, 3]]), uvq, np.ones(2, bool))
assert len(pt) == 1 and 15 < pt[0] < 17, f'{pt}: the 8 x 8 texels 12 inside the 32 x 32 island are about 16 cm2'
assert sc.boxcount(np.ones((5, 5), bool), 1)[0, 0] == 4 and sc.boxcount(np.ones((5, 5), bool), 1)[2, 2] == 9

# 4. seams at a material border: two tubes meeting on a ring
def tube(z0, z1, rows=5, n=24, v0=0.0):
    a = 2 * np.pi * np.arange(n) / n; zs = np.linspace(z0, z1, rows)
    P = np.array([[5 * np.cos(t), 5 * np.sin(t), z] for z in zs for t in a]); N = S.unit(P * [1, 1, 0])
    T = S.unit(np.stack([-P[:, 1], P[:, 0], np.zeros(len(P))], 1))
    F = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n] for i in range(rows - 1) for k in range(n)]
    F += [[i * n + k, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(rows - 1) for k in range(n)]
    uv = np.array([[0.05 + 0.9 * k / n, v0 + 0.4 * i / rows] for i in range(rows) for k in range(n)])
    return P, np.array(F), uv, N, T
def flat(rgb): im = np.zeros((4, 4, 3), np.float32); im[:] = rgb; return im
def nmap(x): im = np.zeros((4, 4, 4), np.float32); im[..., 0] = (x + 1) / 2; im[..., 1] = 0.5; im[..., 3] = 1; return im
def part(name, z0, z1, base, normal=None, v0=0.0):
    P, F, uv, N, T = tube(z0, z1, v0=v0); return dict(name=name, P=P, F=F, uv=uv, N=N, T=T, w=np.ones(len(P)), base=base, normal=normal, tint=np.ones(3))
skin = flat(K.lin(np.array([0.8, 0.6, 0.5])))
a, b = part('a', 0, 10, skin), part('b', 10, 20, skin, v0=0.5)
res, bad = sc.border_seams([a, b], [0, 1]); r = res['a | b']
assert r['n'] == 24 and r['over'] == 0 and r['dE_max'] < 1e-6 and len(bad) == 0, r
res, _ = sc.border_seams([a, part('b', 10, 20, flat(K.lin(np.array([0.85, 0.6, 0.5]))))], [0, 1]); assert res['a | b']['over'] == 24, res
res, _ = sc.border_seams([a, part('b', 10, 20, skin, nmap(np.sin(np.radians(7))))], [0, 1]); assert res['a | b']['over'] == 24, res
res, _ = sc.border_seams([a, part('b', 10, 20, skin, nmap(np.sin(np.radians(5))))], [0, 1]); assert res['a | b']['over'] == 0, res
res, _ = sc.border_seams([dict(a, name='band'), dict(b, name='face')], [0, 1], skip=[('face', 'band')]); assert res == {}, res
# UV seams inside a baked slot: one tube cut along u = 0, its ring seam a step the bake has and EVE's texture lacks
P, F, uv, N, T = tube(0, 10); dup = np.arange(0, len(P), 24); P2 = np.concatenate([P, P[dup]]); uv2 = np.concatenate([uv, uv[dup] + [0.9, 0]])
F2 = F.copy(); last = (F % 24 == 0) & (np.roll(F, 1, 1) % 24 == 23) | (F % 24 == 0) & (np.roll(F, -1, 1) % 24 == 23)
F2[last] = len(P) + F[last] // 24
img = np.zeros((64, 64, 3), np.float32); img[:] = K.lin(np.array([0.8, 0.6, 0.5])); img[:, 60:] = K.lin(np.array([0.9, 0.6, 0.5]))
p = dict(P=P2, F=F2, uv=uv2, base=img, eve=np.repeat(np.repeat(flat(K.lin(np.array([0.8, 0.6, 0.5]))), 16, 0), 16, 1))
info, pts = sc.uv_seams(p); assert info['n'] == 5 and info['over'] == 5 and len(pts) == 5, info
info, _ = sc.uv_seams(dict(p, eve=img)); assert info['over'] == 0, info

# 5. painted skin left EVE's, alpha flips
uvs = np.array([[0.125, 0.125], [0.875, 0.875]]); eve = np.zeros((4, 4, 3), np.float32); eve[:2] = 0.3; eve[2:] = 0.6
assert sc.left_eve(eve, eve, uvs).all() and not sc.left_eve(eve * 0.8, eve, uvs).any()
mixed = eve.copy(); mixed[2:] = 0.5; assert list(sc.left_eve(mixed, eve, uvs)) == [True, False]
assert sc.alpha_flips(np.array([1, 1, 0, 0, 0.]), np.array([1, 0, 0, 0, 1.])) == (2, 3)

# 5b. tone steps at the borders between a bake's sources (skinbake's source map): a 16 x 16 cm slot on a 1024 texture,
# her surface on the left half, the mirror twin on the right (CH_P_EVE_63's right forearm). A step of 3 L* at the
# border is flagged along all of it (16 cm). The same step in EVE's texture, a ramp of 0.2 L* per texel across the
# border, EVE's paint (share 1) or a slot no view shows are not.
uvs5 = np.array([[0, 0], [1, 0], [1, 1], [0, 1.0]]); P5 = np.c_[uvs5 * 16, np.zeros(4)]; F5 = np.array([[0, 1, 2], [0, 2, 3]])
X5 = np.arange(1024)[None, :].repeat(1024, 0); src5 = np.where(X5 < 512, 1, 2); L5 = lambda Ls: K.unlab(np.stack([Ls, np.full_like(Ls, 15.0), np.full_like(Ls, 18.0)], -1).reshape(-1, 3)).reshape(1024, 1024, 3)
flat5 = L5(np.full((1024, 1024), 60.0)); step5 = L5(np.where(X5 < 512, 60.0, 63.0)); ramp5 = L5(60 + 0.2 * np.clip(X5 - 512, -15, 15))
ft, pt5, si = sc.step_flags(step5, flat5, src5, uvs5, F5, P5, np.ones(2, bool))
assert ft.all() and len(pt5) == 1 and abs(pt5[0] - 16) < 0.5 and si['step_over'] >= 1000 and si['step_dE_max'] > 2, (ft, pt5, si)
for what, args in (('EVE has it too', (step5, step5, src5, uvs5, F5, P5, np.ones(2, bool))), ('a ramp', (ramp5, flat5, src5, uvs5, F5, P5, np.ones(2, bool))),
                   ('EVE\'s paint', (step5, flat5, src5, uvs5, F5, P5, np.ones(2, bool), (X5 >= 512).astype(np.float32))),
                   ('unseen', (step5, flat5, src5, uvs5, F5, P5, np.zeros(2, bool)))):
    ft, pt5, si = sc.step_flags(*args); assert not ft.any() and pt5 == [] and si['step_over'] == 0, (what, si)
assert sc.step_flags(step5, flat5, np.ones((1024, 1024), int), uvs5, F5, P5, np.ones(2, bool))[2]['step_border_texels'] == 0, 'one source has no border'
# 5c. Check.run() takes the steps into a suit: a suit whose one baked slot holds 5b's step gets flag 4 (yellow on the
# sheet) on both its triangles, the step's numbers in the slot's JSON and the fail line of a step line of 1 cm or more.
# The suit's slots, its landing, its one view, the streak mask and the sheet are stood in for. Her tone is EVE's there.
c5 = sc.Check.__new__(sc.Check); c5.g = 'lily'; c5.control = False; c5.rows = [dict(name='Artemis', fixed=[], views=[('front', None)])]
c5.her = K.lab(flat5[0, 0][None].astype(np.float64))[0]; got5 = {}
slot5 = dict(name='skin', kind='skin_baked', P=P5, F=F5, uv=uvs5, base=step5, eve=flat5, tint=np.ones(3), eve_tint=np.ones(3), source=src5, plain=True,
             mic='/G/MI_5', base_file='b5', eve_file='e5', dxt5=False)
c5.suit = lambda glb: [slot5]; c5.landed = lambda slots, row, glb=None: slots; c5.stripe_mask = lambda fb, fe: np.zeros((1024, 1024), bool)
c5.overlay = lambda img, pid, fid, zb, v, parts, flag, *a: got5.setdefault('flag', flag); c5.sheet = lambda *a: None
real5 = sc.render; sc.render = lambda parts, v, size: (None, np.zeros(2, int), np.arange(2), None)   # the view shows both triangles
try: R5 = c5.run('x/CH_5.glb', 8, None)
finally: sc.render = real5
si5 = R5['parts']['skin']
assert (got5['flag'][0] == 4).all() and si5['step_over'] >= 1000 and abs(si5['step_largest_cm'] - 16) < 0.5 and R5['fails'] == [f"tone step {si5['step_largest_cm']:.2f} cm"], (got5, si5, R5['fails'])
# a source map of another size than the slot's base colour and EVE's texture is an input error: the rule cannot run, the
# suit must not pass for that
slot5['source'] = src5[::2, ::2]; sc.render = lambda parts, v, size: (None, np.zeros(2, int), np.arange(2), None)
try: c5.run('x/CH_5.glb', 8, None); raise AssertionError('a source map of 512 px on a 1024 px slot passed')
except sc.InputError as e: assert 'source map' in str(e), e
finally: sc.render = real5

# 6. the Lua map: mesh and material key first, then the material; a value with no MIC is an input error
mics = {'/G/M1.M1': 'm1', '/G/M2.M2': 'm2'}; lua = {'/G/S.S|/G/A.A': '/G/M1.M1', '/G/A.A': '/G/M2.M2', '/G/B.B': '/G/X.X'}
assert sc.mic_for(lua, mics, '/G/S.S', '/G/A.A') == 'm1' and sc.mic_for(lua, mics, '/G/T.T', '/G/A.A') == 'm2'
assert sc.mic_for(lua, mics, '/G/S.S', '/G/C.C') is None
try: sc.mic_for(lua, mics, '/G/S.S', '/G/B.B'); raise AssertionError('a Lua value without its MIC passed')
except sc.InputError: pass
assert sc.game_path('/x/export/SB/Content/Art/Character/PC/CH_P_EVE_63/CH_P_EVE_63.glb') == '/Game/Art/Character/PC/CH_P_EVE_63/CH_P_EVE_63.CH_P_EVE_63'
assert sc.game_path('/x/y/z.glb') is None
# a mesh with a normal map of its own wears a MIC skinbake.py keys '<group>|<mesh>' under the EVE MI: its group's map holds it
man6 = dict(mics={'/G/A': {'lily': dict(object='/G/M1.M1'), 'lily|CH_S': dict(object='/G/M3.M3'), 'lily_yorha': dict(object='/G/M2.M2'),
                           'lily_yorha|CH_S': dict(object='/G/M4.M4')}})
assert sorted(sc.group_mics(man6, 'lily')) == ['/G/M1.M1', '/G/M3.M3'] and sorted(sc.group_mics(man6, 'lily_yorha')) == ['/G/M2.M2', '/G/M4.M4']
# 6b. a MIC on MA_HumanSkin_Ver01 sets its normal map as BakedNormal: the suit draws that map and the cache keeps it
with tempfile.TemporaryDirectory() as d:
    fA, fN, fE, fP, fS = (os.path.join(d, n + '.png') for n in ('a', 'n', 'e', 'p', 's'))
    for f, v in ((fA, 0.6), (fN, 0.3), (fE, 0.7), (fP, 1.0), (fS, 2 / 255)): K.save_png(f, np.full((4, 4, 3), v, np.float32))
    glb = os.path.join(d, 'SB', 'Content', 'C', 'CH_47.glb'); os.makedirs(os.path.dirname(glb)); open(glb, 'w').close()
    P, F, uv, N, T = tube(0, 10); np.savez(os.path.join(d, 'CH_47.npz'), cls=np.full(len(F), 'a'))
    e = dict(mic='/Game/S/MI_47', object='/Game/S/MI_47.MI_47', textures={'BaseColor': '/Game/S/T_A', 'BakedNormal': '/Game/S/T_N'},
             roles={'BaseNormal': 'BakedNormal'})
    c = sc.Check.__new__(sc.Check); c.plan = dict(mis=[dict(path='/Game/E/MI_47', meshes=[[glb, 'Skin47']])]); c.plains = set(); c.control = False
    c.lua = {'/Game/E/MI_47.MI_47': e['object']}; c.mics = {e['object']: e}; c.tri = d; c.cache = {}
    c.man = dict(textures={'/Game/S/T_A': dict(file=fA, unit='U47'), '/Game/S/T_N': dict(file=fN)}, units={'U47': dict(paint_map=fP, source_map=fS)})
    c.eve_skin = lambda mi: (fE, np.ones(3))
    assert c.texset(glb) == {fA, fN, fE, fP, fS}, c.texset(glb)   # skinbake's paint and source maps of the base colour's unit are kept too
    real = sc.NF.read_glb, sc.K.glb_slots
    sc.NF.read_glb = lambda p: ({'materials': [{'name': 'Skin47'}], 'meshes': [{'primitives': [{'material': 0, 'indices': 0}]}], 'accessors': [{'count': 3 * len(F)}]},)
    sc.K.glb_slots = lambda p, sl: dict(P=P, N=N, uv=uv, F=F) if sl == {'skin47'} else None
    try: parts = c.suit(glb)
    finally: sc.NF.read_glb, sc.K.glb_slots = real
    assert len(parts) == 1 and parts[0]['kind'] == 'skin_baked' and parts[0]['normal'] is not None and np.allclose(parts[0]['normal'][..., :3], 0.3, atol=0.01), parts
    assert parts[0]['paint'] is not None and np.allclose(parts[0]['paint'], 1.0), 'the slot does not read its unit\'s paint map'
    assert (parts[0]['source'] == 2).all(), 'the slot does not read its unit\'s source map'
    # 6c. the plan's plain MIs reach the slots: Check() reads them from the plan, suit() marks a slot that wears one (its
    # control is then whole). The pak, her row's body, band and views are stood in for.
    class PakStub:
        def __init__(s, json_, export): pass
        @staticmethod
        def values(o): return {'BaseColor': ('T', '/G/T_F'), 'BaseNormal': ('T', '/G/T_FN')}
        def get(s, path, typ=None): return {}
        def png(s, path): return path
    W1 = {'Bip001-Neck': np.eye(4)}
    stubs = dict(Pak=PakStub, glb_slots=lambda p, sl: dict(P=P, N=N, uv=uv, F=F, W=W1) if sl in ({'body'}, {'skin47'}) else None,
                 image=lambda f, cache=True: np.full((4, 4, 4), 0.5, np.float32))
    real = {k: getattr(sc.K, k) for k in stubs}; real_fbx, real_views, real_read = sc.S.fbx_mesh, sc.views_of, sc.NF.read_glb
    for k, v in stubs.items(): setattr(sc.K, k, v)
    sc.S.fbx_mesh = lambda p, sl: dict(P=P, tris=F, uv=uv, N=N, T=T, w=np.ones(len(P))); sc.views_of = lambda W, neck_only=False: []
    sc.NF.read_glb = lambda p: ({'materials': [{'name': 'Skin47'}], 'meshes': [{'primitives': [{'material': 0, 'indices': 0}]}], 'accessors': [{'count': 3 * len(F)}]},)
    try:
        for plains, want in (([], False), (['/Game/E/MI_47'], True)):
            plan6 = dict(json=[d], export=d, groups=dict(lily=dict(mi='/G/MI_F', slot='Body', rows=[dict(name='Artemis', body='b.glb', band='b.fbx')])),
                         mis=[dict(path='/Game/E/MI_47', meshes=[[glb, 'Skin47']], **({'plain': True} if plains else {}))])
            c6 = sc.Check(plan6, dict(lua={'lily': c.lua}, mics={'/Game/E/MI_47': {'lily': e}}, textures=c.man['textures']), d, 'lily')
            assert c6.plains == set(plains), c6.plains
            c6.eve_skin = lambda mi: (fE, np.ones(3)); parts = c6.suit(glb)
            assert parts[0]['plain'] is want, (plains, parts[0]['plain'])
        # 6d. --necks: a row wears the necks manifest's band named as its own band file; a suit mesh its suit_bands map
        # names wears '<row band>_<suffix>', as the mod's Lua picks it. An FBX band's frames are read as Unreal keeps them
        # (int8). A band the manifest lacks is an input error. Without --necks the row's band file is read as written.
        sc.S.fbx_mesh = lambda p, sl: dict(P=P, tris=F, uv=uv, N=S.unit(N + {'/n/b_07.fbx': 0.3}.get(p, 0.0) * np.array([0, 0, 1.0])), T=T, w=np.ones(len(P)))
        man6c = dict(lua={'lily': c.lua}, mics={'/Game/E/MI_47': {'lily': e}}, textures=c.man['textures'])
        parts7 = {'lily': dict(asset='b', fbx='/n/b.fbx'), 'lily|07': dict(asset='b_07', fbx='/n/b_07.fbx')}
        c7 = sc.Check(plan6, man6c, d, 'lily', necks=dict(parts=parts7, suit_bands={sc.game_path(glb): '07'}))
        b47, b48 = c7.landed([], c7.rows[0], glb)[0], c7.landed([], c7.rows[0], os.path.join(d, 'SB', 'Content', 'C', 'CH_48.glb'))[0]
        assert np.array_equal(b47['N'], S.q8(S.unit(N + [0, 0, 0.3]))) and np.array_equal(b48['N'], S.q8(S.unit(N))) and np.array_equal(b48['T'], S.q8(T)), 'wrong band or frames'
        assert set(c7.rows[0]['band_faces']) == {'', '07'} and sc.Check.suit_bands == {}, c7.rows[0]['band_faces']
        try: sc.Check(plan6, man6c, d, 'lily', necks=dict(parts={'lily': parts7['lily']}, suit_bands={sc.game_path(glb): '07'})); raise AssertionError('a missing band passed')
        except sc.InputError as x: assert 'b_07' in str(x), x
        c8 = sc.Check(plan6, man6c, d, 'lily'); assert np.array_equal(c8.landed([], c8.rows[0], glb)[0]['N'], S.unit(N)), 'without --necks the band file is not read as written'
        # 6e. --cuts: a suit is its group's cut read as suitfit.py baked it, no landing: positions and int8 frames as
        # stored, each glb vertex the next render vertex of the game suit at its place (the glb leaves one out, slots come
        # in any order). A missing cut and a glb vertex the suit lacks are input errors.
        root, legacy = os.path.join(d, 'cuts'), os.path.join(d, 'legacy')
        cutf, suitf = os.path.join(root, 'SB/Content/Art/Character/SBO/LilyCuts/lily/CH_47.uasset'), os.path.join(legacy, 'SB/Content/C/CH_47.uasset')
        for f in (cutf, suitf): os.makedirs(os.path.dirname(f), exist_ok=True); open(f, 'w').close()
        game = np.insert(P, 2, [50.0, 50.0, 50.0], axis=0)   # the game suit: its render vertex 2 is not in the glb
        tz8 = np.round(S.unit(np.insert(N, 2, [0, 0, 1.0], axis=0) + [0.2, 0, 0]) * 127) / 127; tx8 = np.round(S.unit(np.insert(T, 2, [1, 0, 0.0], axis=0)) * 127) / 127
        real_sf = sc.SF.Package, sc.SF.layout, sc.SF.vertices
        sc.SF.Package = lambda f: f; sc.SF.layout = lambda pkg: {'lods': [None]}
        sc.SF.vertices = lambda pkg, lod: (game, None, None, None, None) if pkg == suitf else (game + 3.0, tx8, tz8, None, None)
        try:
            h = len(P) // 2
            slots9 = [dict(name='b', m=dict(P=P[h:], k=np.arange(h, len(P)), F=F[:1], uv=uv[h:])), dict(name='a', m=dict(P=P[:h], k=np.arange(h), F=F[:1], uv=uv[:h]))]
            c9 = sc.Check(plan6, man6c, d, 'lily', cuts=(root, legacy)); got = c9.landed(slots9, c9.rows[0], glb); want = np.delete(np.arange(len(game)), 2)
            assert np.array_equal(got[1]['P'], game[want][h:] + 3.0) and np.array_equal(got[2]['P'], game[want][:h] + 3.0), 'the positions are not the cut as baked'
            assert np.array_equal(got[2]['N'], tz8[want][:h]) and np.array_equal(got[1]['T'], tx8[want][h:]), 'the frames are not the int8 frames as stored'
            assert np.array_equal(got[1]['P_eve'], P[h:]) and c9.baked(slots9, glb)['path'] == cutf, 'P_eve or the cut path'
            try: sc.Check(plan6, man6c, d, 'lily', cuts=(os.path.join(d, 'none'), legacy)).landed(slots9, c9.rows[0], glb); raise AssertionError('a missing cut passed')
            except sc.InputError as x: assert 'no cut of CH_47' in str(x), x
            sc.SF.vertices = lambda pkg, lod: (game + 0.01, None, None, None, None) if pkg == suitf else (game + 3.0, tx8, tz8, None, None)
            try: sc.Check(plan6, man6c, d, 'lily', cuts=(root, legacy)).landed(slots9, c9.rows[0], glb); raise AssertionError('a glb vertex off the suit passed')
            except sc.InputError as x: assert 'is not in' in str(x), x
        finally: sc.SF.Package, sc.SF.layout, sc.SF.vertices = real_sf
    finally:
        for k, v in real.items(): setattr(sc.K, k, v)
        sc.S.fbx_mesh, sc.views_of, sc.NF.read_glb = real_fbx, real_views, real_read

# 7. the fail limit: a patch of 1 cm2 fails the suit, one of 0.99 does not; main exits 1 on a fail, 0 when clean
assert sc.patch_fails(dict(evetone=1.0, painted=0.99, streaks=0.0)) == ['EVE tone patch 1.00 cm2'], sc.patch_fails(dict(evetone=1.0, painted=0.99, streaks=0.0))
assert sc.patch_fails(dict(evetone=0.0, painted=0.99, streaks=0.99)) == []
class Stub:   # a Check whose suit has one EVE-tone patch of Stub.cm2
    cm2 = 0.0
    def __init__(s, plan, man, tri, group, control=False, necks=None, cuts=None): s.control, s.rows, s.cuts = control, [], cuts
    def texset(s, glb): return set()
    def keep(s, files): pass
    def run(s, glb, size, png):
        return dict(fails=sc.patch_fails(dict(evetone=Stub.cm2, painted=0.0, streaks=0.0)), flagged_cm2=Stub.cm2, largest_patch_cm2=Stub.cm2,
                    seams_over=0, parts={'skin': dict(evetone_cm2=Stub.cm2)}, cracks=dict(over=0), seconds={})
with tempfile.TemporaryDirectory() as d:
    for f in ('plan.json', 'manifest.json'): open(os.path.join(d, f), 'w').write('{}')
    args = ['--plan', os.path.join(d, 'plan.json'), '--bake', d, '--tri', d, '--out', os.path.join(d, 'out'), '--group', 'lily', '--suits', 'a.glb']
    real, sc.Check = sc.Check, Stub
    try:
        Stub.cm2 = 1.0; assert sc.main(args) == 1, 'a patch of 1 cm2 does not exit 1'
        tsv = open(os.path.join(d, 'out', 'check__lily.tsv')).read().splitlines(); assert tsv[1].split('\t')[:3] == ['a', 'flagged', '1.0'], tsv
        Stub.cm2 = 0.99; assert sc.main(args) == 0, 'a patch of 0.99 cm2 does not exit 0'
        os.makedirs(os.path.join(d, 'c')); assert sc.main(args + ['--cuts', os.path.join(d, 'c'), '--legacy', d]) == 0, '--cuts with --legacy is no input error'
        assert sc.main(args + ['--cuts', os.path.join(d, 'c')]) == 2 and sc.main(args + ['--cuts', os.path.join(d, 'none'), '--legacy', d]) == 2, '--cuts needs --legacy and folders'
    finally: sc.Check = real

# 8. input errors exit 2
with tempfile.TemporaryDirectory() as d:
    assert sc.main(['--plan', os.path.join(d, 'none.json'), '--bake', d, '--tri', d, '--out', d, '--group', 'lily', '--suits', 'a.glb']) == 2
    assert sc.main(['--plan', os.path.join(d, 'none.json'), '--bake', d, '--tri', d, '--out', d, '--group', 'lily']) == 2
    # a plan or manifest that lacks a key (here the plan's 'json') is an input error, not a flag over its limit
    import json
    json.dump(dict(groups=dict(lily=dict(rows=[]))), open(os.path.join(d, 'plan.json'), 'w')); json.dump(dict(lua=dict(lily={})), open(os.path.join(d, 'manifest.json'), 'w'))
    args = ['--plan', os.path.join(d, 'plan.json'), '--bake', d, '--tri', d, '--out', os.path.join(d, 'out'), '--group', 'lily', '--suits', 'a.glb']
    assert sc.main(args) == 2, 'a plan without its json key does not exit 2'
    # a plan or manifest that holds a JSON list, not an object, is an input error too
    for f in ('plan.json', 'manifest.json'):
        keep_ = open(os.path.join(d, f)).read(); json.dump([], open(os.path.join(d, f), 'w'))
        assert sc.main(args) == 2, f'a {f} that holds a list does not exit 2'
        open(os.path.join(d, f), 'w').write(keep_)
    class Lacks(Stub):   # a suit whose MIC entry lacks a key: the sort by texture set and the check of the suit meet it
        def texset(s, glb): return {}['textures']
    real, sc.Check = sc.Check, Lacks
    try:
        assert sc.main(args) == 2, 'a suit with a missing key does not exit 2'
        tsv = open(os.path.join(d, 'out', 'check__lily.tsv')).read().splitlines(); assert tsv[1].split('\t')[:2] == ['a', "input error: no key 'textures'"], tsv
    finally: sc.Check = real
print('skincheck_test ok')
