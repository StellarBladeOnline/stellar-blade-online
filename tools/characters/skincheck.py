# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# skincheck.py - the shared visual check of a character's skin baked by skinbake.py on SB's suits worn on her body on
# the menu stage. Every check of the bake calls it: no other renderer or audit script. Plain Python (numpy, PIL): it
# loads skinbake.py for the landing on her joints, the rasteriser and the colour maths, so the check and the bake
# cannot drift apart.
#
#   python3 -I skincheck.py --plan <plan.json> --bake <folder with manifest.json> --tri <census tri folder> --out <folder>
#                           --group <g> (--suits <glb>... | --meshes <census meshes.txt>) [--size 384] [--control-eve]
#                           [--necks <neck band manifest.json>] [--cuts <cut root> --legacy <suit root>]
#
# Each suit is worn on the joints of the group's first row as the stage master-poses it, with the row's neck band and
# face. With --necks (neckband.py's manifest of turned bands) the band is that manifest's part named as the row's band,
# or for a suit mesh its suit_bands map names (object path -> suffix) the part '<row band>_<suffix>', as the mod's Lua
# picks it. An FBX band's frames are then read as Unreal keeps them (int8, seam.q8), a re-extracted glb's as stored.
# With --cuts (suitfit.py's cooked output root) each suit is its Lily cut of the group (else of the folder 'all') read as
# baked, with no landing: LOD 0 positions and the int8 frames as stored (x / 127). The glb leaves out some render
# vertices of the game mesh, so each glb vertex is taken as the next render vertex of the game suit (--legacy, retoc
# to-legacy root) at its place within 0.001 cm. A missing cut or suit, or a glb vertex the suit lacks, is an input error. The map each slot shows comes from the manifest's Lua map of the group (the form the mod's skins map uses): the
# key '<mesh object path>|<material object path>' first, then the material object path alone. A slot without a key
# shows EVE's own material. --control-eve shows EVE's own skin in place of every baked one: the EVE-tone rule must
# then fire on all of it. 20 views at --size px: front, back, both sides, 3/4 front L, 3/4 back R, top, low front, neck
# front and back, both wrists, both hands' fingers, both ankles, both feet from above, pelvis front low and back low.
# A second row of the group (Rainy with Shower, OffDuty with DayOff) gets the two neck views and its band seams.
# Flags, counted on triangles some view shows:
#   EVE tone   a skin slot triangle whose shown colour is EVE's texel (dE2000 under 1) where EVE's texel is skin and
#              is not her tone (over 2 from the median of her rows' own skin). Skin: every texel of a plain EVE skin (the
#              plan's plain MIs, which skinbake bakes whole), on a painted MI the texels whose share in skinbake's
#              paint map of the unit is under 0.5 (with no paint map, those under 6 from the slot's EVE median). A
#              census skin slot (class a) with no Lua key: all of it. Each slot's JSON names the rule (skin_rule).
#   painted    a cloth triangle the census classes as painted skin (b, sb) whose shown colour is still EVE's texel.
#   streaks    texels of a baked base colour whose detail runs one way (structure tensor coherence of L* minus its
#              blur over 0.8) where EVE's texture has no such grain (under 0.6), dense over 60 % of the 65 texel square
#              around them (a single crease line of her skin is not), 12 texels inside the slot's own UV islands.
#   steps      a baked slot's tone across the borders between its sources (skinbake's source map: the fill, her
#              surface, the mirror twin, each island of the posed foot), away from EVE's paint: the means of each
#              source's texels of the UV island within 16 texels at 4096 differ by over dE2000 1.55 and by over EVE's
#              own difference there plus 1 (the faint line above her right wrist where her mirrored left forearm meets
#              her right wrist).
#   seams      skin to skin at material borders (vertices of two parts within 0.05 cm): dE2000 of base x tint and the
#              shading normal angle against SB's own face to suit seam (max 1.55, 6.09 degrees). UV seams inside a
#              baked slot against EVE's own texture on the same seam plus 1. The band to face seam does not change
#              with the suit: it is one line per row of the group.
#   cracks     vertices that share a spot on EVE (0.01 cm) and part by over 0.1 cm on her joints. A gap between two
#              parts that her pose opens (her arm and hip) is no crack.
#   alpha      a DXT5 base colour's texels cut (alpha under 0.5) where EVE's are not, or the other way.
# A suit fails on an EVE tone, painted or streak patch of 1 cm2 or more, a tone step line of 1 cm or more, a seam over
# its limit, a crack, alpha flips over 0.01 % of the cut texels. Per suit and group: <suit>__<group>.json and a sheet <suit>__<group>.png (magenta EVE
# tone, orange painted skin left EVE's, green streaks, yellow tone steps, red seam spots over the limit, cyan cracks). Per group
# check__<group>.tsv, the suits sorted by flagged area. Exit 0 clean, 1 a flag over its limit, 2 an input error (a
# missing glb, census triangles, MIC texture or key of the plan, manifest or glb, a plan or manifest that is no JSON
# object, a Lua value that names no MIC of the manifest, a source map whose size is not its slot's base colour's and EVE's). With --meshes a census mesh that has no glb in the plan's export roots is listed as "no game file".
import sys, os, json, time, glob, collections, importlib.util
import numpy as np

_spec = importlib.util.spec_from_file_location('sbo_skinbake_check', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'skinbake.py'))
K = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(K)
_spec = importlib.util.spec_from_file_location('sbo_suitfit_check', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'suitfit.py'))
SF = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(SF)
S, NF, LIM = K.S, K.NF, K.LIM
X, Y, Z = np.eye(3)
EVE_TONE = dict(same=1.0, skin=6.0, her=2.0)   # dE2000
STRIPE = dict(hp=8.0, sig=6.0, coh=0.8, eve=0.6, rho=32, dense=0.6, floor=1e-3)   # texels of the texture, coherence 0..1, L* squared
PATCH_CM2 = 1.0
CRACK = (0.01, 0.1)   # cm: together on EVE, apart on her
ALPHA_SHARE = 1e-4
BLOCK = 16   # texels per block of the streak patches
STEP = dict(r=16, n=12, eve=1.0, cm=1.0)   # texels at 4096 around a source border, samples per side, dE2000 over EVE's own, line length
USAGE = ('usage: skincheck.py --plan <plan.json> --bake <folder> --tri <census tri folder> --out <folder> --group <g> '
         '(--suits <glb>... | --meshes <census meshes.txt>) [--size 384] [--control-eve] [--necks <neck band manifest.json>] '
         '[--cuts <cut root> --legacy <suit root>]')
class InputError(Exception): pass

# ---- rules ----
def skin_like(el, plain=False, share=None):
    """EVE's texels (Lab) that are her skin: all of a plain EVE skin (skinbake keeps no paint there, so the bake must
    replace every texel); on a painted MI those whose paint share in skinbake's paint map (share, per texel) is under
    0.5, her darker knuckles and toes too. Without a paint map those under 6 from the slot's median, which keeps EVE's
    paint out and her darker skin out too."""
    if plain: return np.ones(len(el), bool)
    return np.asarray(share) < 0.5 if share is not None else K.de2000(el, np.median(el, 0)[None]) < EVE_TONE['skin']
def evetone(bl, el, her, plain=False, share=None):
    """Triangles (Lab of the shown colour bl and of EVE's texel el) that show EVE's skin where it is not her tone."""
    return (K.de2000(bl, el) < EVE_TONE['same']) & skin_like(el, plain, share) & (K.de2000(el, np.asarray(her)[None]) > EVE_TONE['her'])
def skin_slot(p, sn, her):
    """A baked skin slot's EVE-tone triangles among the seen ones (sn) and its seen skin area in cm2."""
    cuv = p['uv'][p['F']].mean(1); el = lab_at(p['eve'], cuv, p['eve_tint'])
    share = K.bilinear(p['paint'], cuv)[:, 0] if p.get('paint') is not None else None
    fl = evetone(lab_at(p['base'], cuv, p['tint']), el, her, p['plain'], share) & sn
    return fl, round(sum(tri_patches(p['P'], p['F'], sn & skin_like(el, p['plain'], share))), 2)
def close_pairs(P, tol):
    """Index pairs (i < j) of points within tol, by a hash grid of cell tol."""
    q = np.floor(P / tol).astype(np.int64); h = lambda a: (a[:, 0] * 73856093) ^ (a[:, 1] * 19349663) ^ (a[:, 2] * 83492791)
    hk = h(q); o = np.argsort(hk, kind='stable'); hs = hk[o]; out = []
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                k2 = h(q + [dx, dy, dz]); lo = np.searchsorted(hs, k2, 'left'); hi = np.searchsorted(hs, k2, 'right'); n = hi - lo
                if not n.sum(): continue
                i = np.repeat(np.arange(len(P)), n); j = o[np.concatenate([np.arange(a, b) for a, b in zip(lo[n > 0], hi[n > 0])])]
                out.append(np.stack([i, j], 1))
    if not out: return np.zeros((0, 2), np.int64)
    pr = np.unique(np.concatenate(out), axis=0); pr = pr[pr[:, 0] < pr[:, 1]]
    return pr[np.linalg.norm(P[pr[:, 0]] - P[pr[:, 1]], axis=1) < tol]
def cracks(P0, P1):
    """Pairs of vertices together on EVE (P0) and their distance on her joints (P1)."""
    pr = close_pairs(P0, CRACK[0]); return pr, np.linalg.norm(P1[pr[:, 0]] - P1[pr[:, 1]], axis=1)
def lstar(rgb_lin): y = rgb_lin[..., :3] @ K._M[1].astype(np.float32); return np.where(y > (6 / 29) ** 3, 116 * np.cbrt(y) - 16, y * (29 / 3) ** 3).astype(np.float32)
def coherence(L):
    """Structure tensor coherence of L's detail (L minus its blur): near 1 where the detail runs one way (streaks, a
    crease), low for pores. A smooth tone ramp has no detail: under 0.03 L* per texel counts as none."""
    d = L - K.blur(L[..., None], STRIPE['hp'])[..., 0]
    gx = np.zeros_like(d); gy = np.zeros_like(d); gx[:, 1:-1] = (d[:, 2:] - d[:, :-2]) / 2; gy[1:-1] = (d[2:] - d[:-2]) / 2
    J = K.blur(np.stack([gx * gx, gx * gy, gy * gy], 2), STRIPE['sig'])
    return np.sqrt((J[..., 0] - J[..., 2]) ** 2 + 4 * J[..., 1] ** 2) / np.maximum(J[..., 0] + J[..., 2], STRIPE['floor'])
def boxcount(m, r):
    """Count of m in the (2r + 1) square around each texel (zero outside)."""
    c = np.cumsum(np.cumsum(np.pad(m.astype(np.int32), ((r + 1, r), (r + 1, r))), 0), 1)
    return c[2 * r + 1:, 2 * r + 1:] - c[:-2 * r - 1, 2 * r + 1:] - c[2 * r + 1:, :-2 * r - 1] + c[:-2 * r - 1, :-2 * r - 1]
def stripes(Lb, Le):
    """Streak texels of a bake (L* Lb) that EVE's texture (Le) has not: coherent, dense around."""
    raw = (coherence(Lb) > STRIPE['coh']) & (coherence(Le) < STRIPE['eve']); r = STRIPE['rho']
    return raw & (boxcount(raw, r) > STRIPE['dense'] * (2 * r + 1) ** 2) if r else raw
def block_patches(cm, bl=BLOCK):
    """Areas of the 8-connected patches of blocks (bl texels) holding flagged area (cm2 per texel), largest first."""
    h, w = cm.shape; blk = np.pad(cm, ((0, -h % bl), (0, -w % bl))).reshape((h + bl - 1) // bl, bl, (w + bl - 1) // bl, bl).sum((1, 3))
    on = blk > 0; seen = np.zeros_like(on); out = []
    for y, x in zip(*np.nonzero(on)):
        if seen[y, x]: continue
        st = [(y, x)]; seen[y, x] = True; tot = 0.0
        while st:
            a, b = st.pop(); tot += float(blk[a, b])
            for p in range(max(0, a - 1), min(on.shape[0], a + 2)):
                for q in range(max(0, b - 1), min(on.shape[1], b + 2)):
                    if on[p, q] and not seen[p, q]: seen[p, q] = True; st.append((p, q))
        out.append(tot)
    return sorted(out, reverse=True)
def stripe_flags(st, P, F, uv, seen):
    """Streak texels (st, a texture's mask) of a baked slot inside its own UV islands (12 texels in) on the seen
    triangles: per triangle its streak share, the patches' areas (cm2) and the slot's raster (rows, columns)."""
    ry, rx, rf, _ = K.raster(uv, F, st.shape[0]); cov = np.zeros(st.shape, bool); cov[ry, rx] = True
    r = int(np.ceil(2 * STRIPE['sig'])); inner = boxcount(cov, r) == (2 * r + 1) ** 2
    f = st[ry, rx] & inner[ry, rx] & seen[rf]; nt = np.bincount(rf, minlength=len(F))
    A = 0.5 * np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    cm = np.zeros(st.shape, np.float32); cm[ry[f], rx[f]] = (A[rf] / nt[rf])[f]
    share = np.bincount(rf[f], minlength=len(F)) / np.maximum(nt, 1)
    return share, block_patches(cm), (ry, rx)
def source_steps(col, eve, src, isl, r):
    """The tone across the borders between the sources of a bake (skinbake's source map src: the fill, her surface, the
    mirror twin, each island of the posed foot): at each texel next to one of another source in the same UV island
    (isl, -1 off the slot), the mean of each source's texels of that island within r texels, on the bake (col) and on
    EVE's texture (eve). Rows y, x, the two sources; per row the dE2000 between the two means on each texture and the
    count of texels each side."""
    out = []
    for dy, dx in ((0, 1), (1, 0)):
        a_ = (slice(0, isl.shape[0] - dy), slice(0, isl.shape[1] - dx)); b_ = (slice(dy, None), slice(dx, None))
        m = (isl[a_] >= 0) & (isl[a_] == isl[b_]) & (src[a_] != src[b_]); y, x = np.nonzero(m); out.append(np.c_[y, x, src[a_][m], src[b_][m]])
    B = np.concatenate(out).astype(np.int64); res = np.zeros((len(B), 2), np.float32); ns = np.zeros((len(B), 2), np.int64)
    d = np.arange(-r, r + 1, max(1, r // 8)); oy, ox = (q.ravel() for q in np.meshgrid(d, d, indexing='ij')); k = oy * oy + ox * ox <= r * r; oy, ox = oy[k], ox[k]
    h, w = isl.shape
    for c0 in range(0, len(B), 2048):
        b = B[c0:c0 + 2048]; Y = np.clip(b[:, :1] + oy, 0, h - 1); X = np.clip(b[:, 1:2] + ox, 0, w - 1)
        same = isl[Y, X] == isl[b[:, 0], b[:, 1]][:, None]; S = src[Y, X]; m1 = same & (S == b[:, 2:3]); m2 = same & (S == b[:, 3:4])
        n1, n2 = m1.sum(1), m2.sum(1); ns[c0:c0 + len(b)] = np.c_[n1, n2]
        for j, im in enumerate((col, eve)):
            C = im[Y, X][..., :3].astype(np.float64); c1 = (C * m1[..., None]).sum(1) / np.maximum(n1, 1)[:, None]; c2 = (C * m2[..., None]).sum(1) / np.maximum(n2, 1)[:, None]
            res[c0:c0 + len(b), j] = K.de2000(K.lab(c1), K.lab(c2))
    return B, res, ns
def step_flags(col, eve, src, uv, F, P, seen, paint=None):
    """Tone steps of a baked slot (its texture col against EVE's eve, skinbake's source map src and paint map, the slot's
    UV, triangles, places and seen triangles): a border texel whose two sides differ by over SB's seam limit (dE2000
    1.55) and by over EVE's own difference there plus 1, on a seen triangle, away from EVE's paint. Per triangle whether
    it holds one, the lengths (cm) of the patches of such texels and a summary."""
    SZ = col.shape[0]; r = max(2, round(STEP['r'] * SZ / 4096)); ry, rx, rf, _ = K.raster(uv, F, SZ)
    isl = np.full((SZ, SZ), -1, np.int32); isl[ry, rx] = K.uv_islands(uv, F)[rf]; tri = np.full((SZ, SZ), -1, np.int32); tri[ry, rx] = rf
    if paint is not None: isl[paint >= 0.5] = -1
    B, res, ns = source_steps(col, eve, src, isl, r); t = tri[B[:, 0], B[:, 1]]
    over = (ns.min(1) >= STEP['n']) & (res[:, 0] > np.maximum(LIM['de_max'], res[:, 1] + STEP['eve'])) & seen[t]
    A = 0.5 * np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1); nt = np.bincount(rf, minlength=len(F))
    cm = np.zeros((SZ, SZ), np.float32); cm[B[over, 0], B[over, 1]] = np.sqrt(A / np.maximum(nt, 1))[t[over]]
    pt = block_patches(cm)
    return np.bincount(t[over], minlength=len(F)) > 0, pt, dict(step_border_texels=len(B), step_over=int(over.sum()), step_cm=round(sum(pt), 2),
                                                                step_largest_cm=round(pt[0], 2) if pt else 0.0, step_dE_max=round(float(res[over, 0].max()), 2) if over.any() else 0.0)
def patch_fails(largest):
    """The fail lines of the largest EVE tone, painted and streak patches (cm2) of a suit: 1 cm2 or more fails."""
    return [f'{what} patch {largest[kind]:.2f} cm2' for kind, what in (('evetone', 'EVE tone'), ('painted', "painted skin left EVE's"), ('streaks', 'bake streaks'))
            if largest[kind] >= PATCH_CM2]
def left_eve(base, eve, uv):
    """Points (UV) whose shown colour is still EVE's texel (dE2000 under 1)."""
    return K.de2000(lab_at(base, uv), lab_at(eve, uv)) < EVE_TONE['same']
def alpha_flips(src_a, base_a):
    """The count of texels cut (alpha under 0.5) on one side only, then the count of EVE's cut texels."""
    sa, ba = src_a >= 0.5, base_a >= 0.5; return int((sa != ba).sum()), int((~sa).sum())
def tri_patches(P, F, sel):
    """Areas (cm2) of the connected patches (welded vertices) of the selected triangles, largest first."""
    t = np.nonzero(sel)[0]
    if not len(t): return []
    A = 0.5 * np.linalg.norm(np.cross(P[F[t, 1]] - P[F[t, 0]], P[F[t, 2]] - P[F[t, 0]]), axis=1); f = K.weld(P, 0.001)[F[t]]
    first = {}; pr = []
    for k in range(len(t)):
        for v in f[k]:
            if v in first: pr.append((k, first[v]))
            else: first[v] = k
    comp = K.components(len(t), pr); out = collections.defaultdict(float)
    for c, a in zip(comp, A): out[c] += float(a)
    return sorted(out.values(), reverse=True)
def boundary_vertices(F):
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); u, c = np.unique(e, axis=0, return_counts=True)
    return np.unique(u[c == 1])
def lab_at(img_lin, uv, tint=1.0): return K.lab(K.bilinear(img_lin, uv)[:, :3].astype(np.float64) * tint)
def vnormal(p, v): return S.shading(p['N'][v], p['T'][v], p['w'][v], p['uv'][v], p['normal']) if p.get('normal') is not None else S.unit(p['N'][v])
def border_seams(parts, idx, skip=()):
    """Skin to skin at material borders between the parts idx: per pair (names) the dE2000 of base x tint and the
    shading normal angle at boundary vertices within 0.05 cm, the spots over SB's own face to suit seam."""
    bv = [(i, boundary_vertices(parts[i]['F'])) for i in idx]; out, bad = {}, []
    if len(bv) < 2: return out, np.zeros((0, 3))
    Pall = np.concatenate([parts[i]['P'][v] for i, v in bv]); pidx = np.concatenate([np.full(len(v), i) for i, v in bv]); vidx = np.concatenate([v for _, v in bv])
    pr = close_pairs(Pall, 0.05); pr = pr[pidx[pr[:, 0]] != pidx[pr[:, 1]]]
    col = lambda i, v: lab_at(parts[i]['base'], parts[i]['uv'][v], parts[i].get('tint', 1.0))
    for a, b in sorted(set(map(tuple, np.sort(pidx[pr], 1)))):
        name = f"{parts[a]['name']} | {parts[b]['name']}"
        if {parts[a]['name'], parts[b]['name']} in [set(x) for x in skip]: continue
        k = pr[((pidx[pr[:, 0]] == a) & (pidx[pr[:, 1]] == b)) | ((pidx[pr[:, 0]] == b) & (pidx[pr[:, 1]] == a))]
        ia = np.where(pidx[k[:, 0]] == a, k[:, 0], k[:, 1]); ib = np.where(pidx[k[:, 0]] == a, k[:, 1], k[:, 0]); va, vb = vidx[ia], vidx[ib]
        de = K.de2000(col(a, va), col(b, vb)); dg = S.angle(vnormal(parts[a], va), vnormal(parts[b], vb)); over = (de > LIM['de_max']) | (dg > LIM['deg'])
        bad.append(Pall[ia[over]])
        out[name] = dict(n=len(k), dE_p50=round(float(np.median(de)), 2), dE_max=round(float(de.max()), 2), deg_p50=round(float(np.median(dg)), 2),
                         deg_max=round(float(dg.max()), 2), over=int(over.sum()))
    return out, np.concatenate(bad) if bad else np.zeros((0, 3))
def uv_seams(p):
    """UV seams inside a baked slot (vertices within 0.001 cm, other UV): the bake's dE2000 across, over EVE's own + 1."""
    pr = close_pairs(p['P'], 0.001); pr = pr[np.abs(p['uv'][pr[:, 0]] - p['uv'][pr[:, 1]]).max(1) > 1e-4]
    if not len(pr): return None, np.zeros((0, 3))
    u0, u1 = p['uv'][pr[:, 0]], p['uv'][pr[:, 1]]
    db = K.de2000(lab_at(p['base'], u0), lab_at(p['base'], u1)); dv = K.de2000(lab_at(p['eve'], u0), lab_at(p['eve'], u1)); over = db > np.maximum(LIM['de_max'], dv + 1.0)
    return dict(n=len(pr), dE_p50=round(float(np.median(db)), 2), dE_max=round(float(db.max()), 2), eve_dE_p50=round(float(np.median(dv)), 2),
                eve_dE_max=round(float(dv.max()), 2), over=int(over.sum())), p['P'][pr[over, 0]]

def material_jsons(roots):
    """The exported material jsons under the roots by lower-case name, those in a sub-folder of Materials too
    (CH_P_EVE_01/Materials/Remake/MI_CH_EVE_01_UV01)."""
    out = collections.defaultdict(list)
    for root in roots:
        for f in sorted(glob.glob(os.path.join(root, '**', 'Materials', '**', '*.json'), recursive=True)): out[os.path.basename(f)[:-5].lower()].append(f)
    return out

# ---- Lua map and paths ----
game_path = K.game_path   # a mesh's Lua key as skinbake.py writes it
def group_mics(man, group):
    """The manifest's MICs of a group by object path: the plain ones (key group) and the per-mesh ones ('group|mesh')."""
    return {e['object']: e for per in man['mics'].values() for g, e in per.items() if g.split('|')[0] == group}
def mic_for(lua, mics, mesh_obj, mat_obj):
    """The MIC entry the Lua map gives a slot ('mesh|material' first, then the material), None without a key."""
    v = lua.get(f'{mesh_obj}|{mat_obj}') or lua.get(mat_obj)
    if v is None: return None
    if v not in mics: raise InputError(f'Lua value {v} names no MIC of the manifest')
    return mics[v]
def normal_key(e):
    """The MIC's normal map parameter: its master's name for the role (BakedNormal on MA_HumanSkin_Ver01)."""
    return e.get('roles', {}).get('BaseNormal', 'BaseNormal')
def color_key(e):
    """The MIC's base colour parameter: its master's name for the role (Basecolor on most cloth masters)."""
    return e.get('roles', {}).get('BaseColor', 'BaseColor')

# ---- views ----
def view(fw, up, c, w):
    fw = S.unit(np.asarray(fw, float)); up = np.asarray(up, float); up = S.unit(up - (up @ fw) * fw); return (np.cross(fw, up), up, fw, np.asarray(c, float), float(w))
def views_of(W, neck_only=False):
    """(name, view) on the joints W: toward-the-camera direction, up, centre, width in cm."""
    L = np.sign(W['Bip001-L-Hand'][1, 3]) or 1.0; j = lambda n: W[n][:3, 3]; nk = j('Bip001-Neck') - [0, 0, 2]
    neck = [('neck', view(X + 0.6 * Y, Z, nk, 18)), ('neck back', view(-X - 0.6 * Y, Z, nk, 18))]
    if neck_only: return neck
    mid = j('Bip001-Spine1') * [1, 1, 0] + [0, 0, 85]; pv = j('Bip001-Pelvis'); foot = lambda s: (j(f'Bip001-{s}-Foot') + j(f'Bip001-{s}-Toe0')) / 2
    return [('front', view(X, Z, mid, 175)), ('back', view(-X, Z, mid, 175)), ('side L', view(L * Y, Z, mid, 175)), ('side R', view(-L * Y, Z, mid, 175)),
            ('3/4 front L', view(X + L * Y, Z, mid, 175)), ('3/4 back R', view(-X - L * Y, Z, mid, 175)), ('top', view(Z, X, mid, 90)),
            ('low front', view(X - 0.6 * Z, Z, mid, 175))] + neck + [
            ('wrist L', view(L * Y + 0.5 * X, Z, j('Bip001-L-Hand'), 16)), ('wrist R', view(-L * Y + 0.5 * X, Z, j('Bip001-R-Hand'), 16)),
            ('fingers L', view(L * Y + 0.5 * X, Z, j('Bip001-L-Finger21'), 10)), ('fingers R', view(-L * Y + 0.5 * X, Z, j('Bip001-R-Finger21'), 10)),
            ('ankle L', view(X + 0.7 * L * Y, Z, j('Bip001-L-Foot'), 20)), ('ankle R', view(X - 0.7 * L * Y, Z, j('Bip001-R-Foot'), 20)),
            ('foot top L', view(X + Z, X, foot('L'), 20)), ('foot top R', view(X + Z, X, foot('R'), 20)),
            ('pelvis front low', view(X - 0.35 * Z, Z, pv, 45)), ('pelvis back low', view(-X - 0.35 * Z, Z, pv, 45))]
def render(parts, v, size):
    """skinbake's orthographic render lit from the camera side, with the part and face id per pixel."""
    rt, up, fw, c, wcm = v; light = S.unit(fw * 0.8 + rt * 0.3 + Z * 0.5)
    img = np.full((size, size, 3), 0.18, np.float32); zb = np.full((size, size), -np.inf)
    pid = np.full((size, size), -1, np.int32); fid = np.full((size, size), -1, np.int64)
    for i, p in enumerate(parts):
        d = p['P'] - c; sx = (d @ rt) / wcm + 0.5; sy = 0.5 - (d @ up) / wcm; dep = -(d @ fw)
        ry, rx, rf, rb = K.raster(np.stack([sx, sy], 1), p['F'], size, depth=dep, wrap=False)
        if not len(ry): continue
        z = -(rb * dep[p['F'][rf]]).sum(1); k = z > zb[ry, rx]; ry, rx, rf, rb, z = ry[k], rx[k], rf[k], rb[k], z[k]
        c3 = p['F'][rf]; at = lambda a: (rb[:, :, None] * a[c3]).sum(1); uv = at(p['uv']); N = at(p['N']); T = at(p['T'])
        w = np.where((rb * p['w'][c3]).sum(1) < 0, -1.0, 1.0)
        n = S.shading(N, T, w, uv, p['normal']) if p.get('normal') is not None else S.unit(N)
        col = K.bilinear(p['base'], uv)[:, :3] * p.get('tint', 1.0)
        img[ry, rx] = K.srgb(col * (0.3 + 0.8 * np.clip(n @ light, 0, 1))[:, None]); zb[ry, rx] = z; pid[ry, rx] = i; fid[ry, rx] = rf
    return img, pid, fid, zb

class Check:
    suit_bands = {}   # suit mesh object path -> band suffix (--necks)
    cuts = None   # (cut root, game suit root) of --cuts
    def __init__(s, plan, man, tri, group, control=False, necks=None, cuts=None):
        if group not in plan.get('groups', {}): raise InputError(f'no group {group} in the plan')
        if group not in man.get('lua', {}): raise InputError(f'no Lua map of group {group} in the manifest')
        if not os.path.isdir(tri): raise InputError(f'no census tri folder {tri}')
        s.plan, s.man, s.tri, s.g, s.control, s.cuts = plan, man, tri, group, control, cuts
        s.pak = K.Pak(plan['json'], plan['export']); G = plan['groups'][group]; s.G = G; s.lua = man['lua'][group]
        s.mics = group_mics(man, group)
        fam = K.Pak.values(s.pak.get(G['mi'], 'MaterialInstanceConstant')); tint = np.array(fam['BaseTint'][1][:3]) if 'BaseTint' in fam else np.ones(3)
        fb = s.pak.png(fam['BaseColor'][1]); base = K.lin(K.image(fb)[..., :3]); her = []; s.rows = []
        s.suit_bands = (necks or {}).get('suit_bands', {}); parts = {p['asset']: p['fbx'] for p in (necks or {}).get('parts', {}).values()}
        def band(f):
            bm = S.load(f, G['slot']); q = S.q8 if necks is not None and f.lower().endswith('.fbx') else (lambda v: v)
            return dict(name='band', kind='band', P=bm['P'], F=bm['tris'], uv=bm['uv'], N=q(bm['N']), T=q(bm['T']), w=bm['w'], base=base,
                        normal=K.image(s.pak.png(fam['BaseNormal'][1])), tint=tint)
        for r in G['rows']:
            body = K.glb_slots(r['body'], {G['slot'].lower()})
            if body is None: raise InputError(f"no slot {G['slot']} in {r['body']}")
            her.append(lab_at(base, body['uv'][body['F']].mean(1), tint))
            stem = os.path.basename(r['band']).rsplit('.', 1)[0]; names = {x: stem + ('_' + x if x else '') for x in {''} | set(s.suit_bands.values())}
            if necks is not None and set(names.values()) - set(parts): raise InputError(f'no band {sorted(set(names.values()) - set(parts))} in the necks manifest')
            bands = {x: band(parts[n] if necks is not None else r['band']) for x, n in names.items()}
            fixed = [bands['']]
            if r.get('face'):
                fm = K.glb_slots(r['face'], {r['face_slot'].lower()})
                fixed.append(dict(name='face', kind='face', P=fm['P'], F=fm['F'], uv=fm['uv'], N=fm['N'], T=fm['T'], w=np.ones(len(fm['P'])),
                                  base=K.lin(K.image(r['face_base'])[..., :3]), normal=K.image(r['face_normal']), tint=np.array(r['face_tint'])))
            bfs = {x: border_seams([b] + fixed[1:], range(len(fixed)))[0].get('band | face') for x, b in bands.items()}
            s.rows.append(dict(name=r['name'], W=body['W'], fixed=fixed, bands=bands, views=views_of(body['W'], neck_only=bool(s.rows)), band_faces=bfs))
        s.her = np.median(np.concatenate(her), 0)   # her rows' own skin tone: what EVE's skin is compared with
        s.plains = {e['path'] for e in plan['mis'] if e.get('plain')}   # EVE's plain skin MIs: skinbake bakes them whole
        s.matjson = material_jsons(plan['export'] if isinstance(plan['export'], list) else [plan['export']])
        s.cache = {}

    # maps, cached while consecutive suits use them
    def tex_file(s, path):
        t = s.man['textures'].get(path)
        f = t['file'] if t else s.pak.png(path)
        if not os.path.exists(f): raise InputError(f'no file {f} for {path}')
        return f
    def lin(s, f):
        if ('lin', f) not in s.cache: s.cache['lin', f] = K.lin(K.image(f)[..., :3])
        return s.cache['lin', f]
    def stripe_mask(s, fb, fe):
        if ('st', fb, fe) not in s.cache: s.cache['st', fb, fe] = stripes(lstar(s.lin(fb)), lstar(s.lin(fe)))
        return s.cache['st', fb, fe]
    def keep(s, files):
        """Drops cached maps no file of files needs."""
        for k in list(K._IM):
            if k not in files: del K._IM[k]
        for k in list(s.cache):
            if not set(k[1:]) <= files: del s.cache[k]
    def source_file(s, e):
        """skinbake's source map of the unit whose base colour a skin MIC sets, None without one."""
        unit = s.man['textures'].get(e['textures'].get(color_key(e)), {}).get('unit')
        f = s.man.get('units', {}).get(unit, {}).get('source_map')
        if f and not os.path.exists(f): raise InputError(f'no source map {f} of {unit}')
        return f
    def paint_file(s, e):
        """skinbake's paint map (share per texel) of the unit whose base colour a skin MIC sets, None without one."""
        unit = s.man['textures'].get(e['textures'].get(color_key(e)), {}).get('unit')
        f = s.man.get('units', {}).get(unit, {}).get('paint_map')
        if f and not os.path.exists(f): raise InputError(f'no paint map {f} of {unit}')
        return f
    def mi_of(s, glb): return {sl.lower(): e['path'] for e in s.plan['mis'] for gl, sl in e['meshes'] if gl == glb}
    def eve_skin(s, mi):
        """EVE's own base colour file and tint of a skin MI, as its chain resolves them."""
        v, mp, _ = s.pak.resolved(mi); bc = v.get('BaseColor', (None, mp.get('BaseColor', ('T', None))[1]))[1]
        bt = v.get('BaseTint', (None, mp.get('BaseTint', ('V', [1, 1, 1, 1]))[1]))[1]
        if not bc: raise InputError(f'{mi}: no BaseColor')
        return s.pak.png(bc), np.array(bt[:3])
    def mat_json(s, name, glb):
        """The exported json of a material slot, the one under the suit's own folder first."""
        fs = s.matjson.get(name.lower(), []); here = [f for f in fs if f.startswith(os.path.dirname(glb) + os.sep)]
        return (here or fs or [None])[0]
    def cloth_file(s, js, e=None):
        """EVE's base colour file of a cloth slot: the cloth texture a cloth MIC (e) replaces, else its material json's
        base colour (the material's own parameter before the PM_ preview keys: PM_Diffuse is often a fabric tile)."""
        if e is not None and e.get('kind') == 'cloth': return s.pak.png(s.man['units'][e['unit']]['base'])
        if js:
            t = json.load(open(js, encoding='utf-8')).get('Textures') or {}
            for k in ('BaseColor', 'Basecolor', 'Base Color', 'PM_Diffuse', 'Diffuse', 'Albedo'):
                if t.get(k):
                    try: return s.pak.png(t[k]['ObjectPath'].rsplit('.', 1)[0])
                    except ValueError: pass
        return None
    def texset(s, glb):
        """The skin map files a suit shows (its Lua keys' MIC maps and EVE's own): what the cache keeps for it."""
        mesh = game_path(glb); out = set()
        for sl, mi in s.mi_of(glb).items():
            e = mic_for(s.lua, s.mics, mesh, K.objpath(mi))
            if e: out |= {s.tex_file(e['textures'][k]) for k in (color_key(e), normal_key(e)) if k in e['textures']} | {s.eve_skin(mi)[0]} | ({s.paint_file(e), s.source_file(e)} - {None})
        return out

    def suit(s, glb):
        """Per material slot of a suit: its mesh, census classes, kind, the map shown and EVE's own."""
        if not os.path.exists(glb): raise InputError(f'no glb {glb}')
        j = NF.read_glb(glb)[0]; mats = [m.get('name', '') for m in j.get('materials', [])]
        prim = [(mats[p.get('material', 0)], j['accessors'][p['indices']]['count'] // 3) for p in j['meshes'][0]['primitives']]
        tp = os.path.join(s.tri, os.path.basename(glb)[:-4] + '.npz')
        if not os.path.exists(tp): raise InputError(f'no census triangles {tp}')
        cen = np.load(tp)['cls']; off = np.cumsum([0] + [n for _, n in prim])
        if off[-1] != len(cen): raise InputError(f'{tp} has {len(cen)} triangles, {glb} {off[-1]}')
        mi_of = s.mi_of(glb); mesh = game_path(glb); out = []
        for name in dict.fromkeys(n for n, _ in prim):
            sl = name.lower(); m = K.glb_slots(glb, {sl})
            if m is None: continue
            cls = np.concatenate([cen[off[i]:off[i + 1]] for i, (n, _) in enumerate(prim) if n.lower() == sl])
            js = None if sl in mi_of else s.mat_json(name, glb); mat = K.objpath(mi_of[sl]) if sl in mi_of else game_path(js) if js else None
            e = mic_for(s.lua, s.mics, mesh, mat) if mat else None
            if sl in mi_of: fe, et = s.eve_skin(mi_of[sl])
            else: fe, et = s.cloth_file(js, e), np.ones(3)
            p = dict(name=sl, m=m, cls=cls, w=K.winding_w(m['P'], m['N'], m['uv'], m['F'])[0], eve_file=fe, eve_tint=et, plain=mi_of.get(sl) in s.plains,
                     eve=s.lin(fe) if fe else np.full((2, 2, 3), 0.08, np.float32), normal=None)
            if e is not None:
                fb = s.tex_file(e['textures'][color_key(e)]); fmt = s.man['textures'].get(e['textures'][color_key(e)], {}).get('format')
                p.update(kind='skin_baked' if sl in mi_of else 'cloth', mic=e['mic'], base_file=fb, base=s.lin(fb), dxt5=fmt == 'PF_DXT5',
                         tint=np.array(e.get('vectors', {}).get('BaseTint', [1, 1, 1])[:3]))
                if normal_key(e) in e['textures']: p['normal'] = K.image(s.tex_file(e['textures'][normal_key(e)]))
                if p['kind'] == 'skin_baked' and s.paint_file(e): p['paint'] = K.image(s.paint_file(e))
                if p['kind'] == 'skin_baked' and s.source_file(e): p['source'] = np.round(K.image(s.source_file(e))[..., 0] * 255).astype(np.int16)
                if s.control and p['kind'] == 'skin_baked': p.update(base=p['eve'], base_file=fe, tint=et, dxt5=False)
            else:   # EVE's own material: a census skin slot (in the plan or class a) is EVE's skin left whole
                p.update(kind='skin_eve' if sl in mi_of or (cls == 'a').mean() > 0.5 else 'cloth', base=p['eve'], tint=et)
            out.append(p)
        return out
    def landed(s, slots, row, glb=None):
        out = list(row['fixed']); x = s.suit_bands.get(game_path(glb)) if glb else None
        if x: out[0] = row['bands'][x]   # the band the mod's Lua gives this suit mesh
        b = s.baked(slots, glb) if s.cuts and glb else None
        for p in slots:
            if b is not None:   # --cuts: the cut as baked, no landing
                k = p['m']['k']; out.append(dict(p, P=b['P'][k], N=b['N'][k], T=b['T'][k], F=p['m']['F'], uv=p['m']['uv'], P_eve=p['m']['P'])); continue
            PL, NL, TL, _ = K.land(p['m'], row['W']); out.append(dict(p, P=PL, N=NL, T=TL, F=p['m']['F'], uv=p['m']['uv'], P_eve=p['m']['P']))
        return out
    def baked(s, slots, glb):
        """The group's cut of this suit as suitfit.py baked it, indexed by glb vertex: positions and int8 frames as stored."""
        if ('cut', glb) in s.cache: return s.cache['cut', glb]
        root, legacy = s.cuts; asset = os.path.basename(glb)[:-4]; obj = game_path(glb)
        cuts = [os.path.join(root, (SF.CUT_ROOT + f + '/' + asset).replace('/Game/', 'SB/Content/', 1) + '.uasset') for f in (s.g, SF.SHARED)]
        cut = next((c for c in cuts if os.path.exists(c)), None)
        suit = os.path.join(legacy, obj.rsplit('.', 1)[0].replace('/Game/', 'SB/Content/', 1) + '.uasset') if obj else None
        if cut is None: raise InputError(f'no cut of {asset} for {s.g} under {root}')
        if not suit or not os.path.exists(suit): raise InputError(f'no game suit {suit}')
        sp = SF.Package(suit); sv = SF.vertices(sp, SF.layout(sp)['lods'][0])[0]
        cp = SF.Package(cut); cv, tx, tz, _, _ = SF.vertices(cp, SF.layout(cp)['lods'][0])
        if len(cv) != len(sv): raise InputError(f'{cut} has {len(cv)} vertices, {suit} {len(sv)}')
        ks = np.concatenate([p['m']['k'] for p in slots]); Ps = np.concatenate([p['m']['P'] for p in slots]); o = np.argsort(ks, kind='stable')
        at, j = np.zeros(int(ks.max()) + 1 if len(ks) else 0, int), 0
        for k, p in zip(ks[o], Ps[o]):   # glb order is the suit's render order with some vertices left out
            while j < len(sv) and np.abs(sv[j] - p).max() > 1e-3: j += 1
            if j == len(sv): raise InputError(f'{glb}: vertex {k} is not in {suit}')
            at[k] = j; j += 1
        s.cache['cut', glb] = b = dict(path=cut, P=cv[at], N=tz[at], T=tx[at])
        return b

    def run(s, glb, size, png):
        T = {}; t0 = time.time(); slots = s.suit(glb); row0 = s.rows[0]; parts = s.landed(slots, row0, glb); T['load'] = time.time() - t0
        t0 = time.time(); shots = [(n, render(parts, v, size)) for n, v in row0['views']]; T['render'] = time.time() - t0
        t0 = time.time(); seen = [np.zeros(len(p['F']), bool) for p in parts]
        for _, (_, pid, fid, _) in shots:
            for i in range(len(parts)): seen[i][np.unique(fid[pid == i])] = True
        R = dict(suit=os.path.basename(glb)[:-4], group=s.g, rows=[r['name'] for r in s.rows], band=s.suit_bands.get(game_path(glb), ''), control=s.control,
                 parts={}, seams={}, fails=[], **({'cut': s.baked(slots, glb)['path']} if s.cuts else {}))
        flag = [np.zeros(len(p['F']), np.int8) for p in parts]   # 1 EVE tone, 2 painted skin left EVE's, 3 streaks, 4 tone steps
        steps = []
        area = dict(evetone=0.0, painted=0.0, streaks=0.0); largest = dict(evetone=0.0, painted=0.0, streaks=0.0)
        def count(kind, info, pt):
            info[kind + '_cm2'] = round(sum(pt), 2); info[kind + '_largest_cm2'] = round(pt[0], 2) if pt else 0.0; info[kind + '_patches'] = len(pt)
            area[kind] += sum(pt); largest[kind] = max(largest[kind], pt[0] if pt else 0.0)
        for i, p in enumerate(parts):
            k = p['kind']; sn = seen[i]
            if k in ('band', 'face'): continue
            info = dict(kind=k, tris=len(p['F']), seen_tris=int(sn.sum()), seen_cm2=round(sum(tri_patches(p['P'], p['F'], sn)), 2))
            if k == 'skin_baked':
                fl, skin_cm2 = skin_slot(p, sn, s.her); flag[i][fl] = 1
                info.update(mic=p['mic'], plain=p['plain'], skin_rule='plain' if p['plain'] else 'paint map' if p.get('paint') is not None else 'median')
                count('evetone', info, tri_patches(p['P'], p['F'], fl)); info['skin_seen_cm2'] = skin_cm2
                share, pt, (ry, rx) = stripe_flags(s.stripe_mask(p['base_file'], p['eve_file']), p['P'], p['F'], p['uv'], sn); flag[i][(share > 0) & (flag[i] == 0)] = 3; count('streaks', info, pt)
                if p.get('source') is not None:
                    if not p['source'].shape == p['base'].shape[:2] == p['eve'].shape[:2]:
                        raise InputError(f"{p['name']}: source map {p['source'].shape[0]} px, base colour {p['base'].shape[0]} px, EVE's {p['eve'].shape[0]} px")
                    ft, lp, si = step_flags(p['base'] * p['tint'], p['eve'] * p['eve_tint'], p['source'], p['uv'], p['F'], p['P'], sn,
                                            None if p.get('paint') is None else p['paint'][..., 0])
                    flag[i][ft & (flag[i] == 0)] = 4; info.update(si); steps += lp
                if p['dxt5']:   # the bake writes at EVE's texture size: the raster of one is the other's
                    fl_, cut = alpha_flips(K.image(p['eve_file'])[ry, rx, 3], K.image(p['base_file'])[ry, rx, 3]); info.update(alpha_flips=fl_, alpha_cut_texels=cut)
                    if fl_ > ALPHA_SHARE * max(cut, 1): R['fails'].append(f"{p['name']}: {fl_} alpha flips")
            elif k == 'skin_eve':
                flag[i][sn] = 1; count('evetone', info, tri_patches(p['P'], p['F'], sn))
            else:
                b = np.isin(p['cls'], ('b', 'sb')) & sn; fl = np.zeros(len(p['F']), bool)
                if b.any():
                    fl[np.nonzero(b)[0][left_eve(p['base'], p['eve'], p['uv'][p['F'][b]].mean(1))]] = True
                flag[i][fl] = 2; info['mic'] = p.get('mic'); info['painted_seen_cm2'] = round(sum(tri_patches(p['P'], p['F'], b)), 2)
                count('painted', info, tri_patches(p['P'], p['F'], fl))
            R['parts'][p['name']] = info
        R['fails'] += patch_fails(largest)
        if steps and max(steps) >= STEP['cm']: R['fails'].append(f'tone step {max(steps):.2f} cm')
        R['step_largest_cm'] = round(max(steps), 2) if steps else 0.0
        skin = [i for i, p in enumerate(parts) if p['kind'] in ('band', 'face', 'skin_baked', 'skin_eve')]
        R['seams'], bad = border_seams(parts, skin, skip=[('band', 'face')]); bad = [bad]
        for i in skin:
            if parts[i]['kind'] == 'skin_baked':
                info, b = uv_seams(parts[i])
                if info: R['seams'][f"{parts[i]['name']} UV seams"] = info; bad.append(b)
        bad = np.concatenate(bad); over = sum(v['over'] for v in R['seams'].values())
        suitp = [p for p in parts if 'P_eve' in p]
        pr, sep = cracks(np.concatenate([p['P_eve'] for p in suitp]), np.concatenate([p['P'] for p in suitp])) if suitp else (np.zeros((0, 2), int), np.zeros(0))
        Pc = np.concatenate([p['P'] for p in suitp]) if suitp else np.zeros((0, 3)); crk = Pc[pr[sep > CRACK[1], 0]]
        R['cracks'] = dict(pairs=len(pr), over=int((sep > CRACK[1]).sum()), max_cm=round(float(sep.max()), 3) if len(sep) else 0.0)
        T['measure'] = time.time() - t0
        t0 = time.time(); tiles = [(n, s.overlay(img, pid, fid, zb, v, parts, flag, bad, crk, size)) for (n, v), (_, (img, pid, fid, zb)) in zip(row0['views'], shots)]
        R['rows2'] = {}
        for row in s.rows[1:]:   # a second row: its band seams on the suit, its two neck views
            p2 = s.landed(slots, row, glb); sk = [i for i, p in enumerate(p2) if p['kind'] in ('band', 'face', 'skin_baked', 'skin_eve')]
            sm, b2 = border_seams(p2, sk, skip=[('band', 'face')]); sm = {k_: v for k_, v in sm.items() if 'band' in k_}; R['rows2'][row['name']] = sm; over += sum(v['over'] for v in sm.values())
            for n, v in row['views']:
                img, pid, fid, zb = render(p2, v, size); tiles.append((f"{row['name']} {n}", s.overlay(img, pid, fid, zb, v, p2, None, b2, np.zeros((0, 3)), size)))
        if over: R['fails'].append(f'{over} seam spots over the limit')
        if R['cracks']['over']: R['fails'].append(f"{R['cracks']['over']} cracks over {CRACK[1]} cm")
        R.update(flagged_cm2=round(sum(area.values()), 2), largest_patch_cm2=round(max(largest.values()), 2), seams_over=over)
        s.sheet(R, tiles, size, png); T['sheet'] = time.time() - t0
        R['seconds'] = {k: round(v, 2) for k, v in T.items()}
        return R
    def overlay(s, img, pid, fid, zb, v, parts, flag, pts, crk, size):
        o = img.copy()
        if flag is not None:
            for i in range(len(parts)):
                sel = pid == i
                if not sel.any(): continue
                fv = np.zeros(sel.shape, np.int8); fv[sel] = flag[i][fid[sel]]
                for code, rgb in ((1, (1, 0, 1)), (2, (1, 0.5, 0)), (3, (0.1, 1, 0.1)), (4, (1, 1, 0))): o[fv == code] = 0.45 * o[fv == code] + 0.55 * np.array(rgb)
        rt, up, fw, c, wcm = v
        for P, rgb in ((pts, (1, 0, 0)), (crk, (0, 1, 1))):
            if not len(P): continue
            d = P - c; sx = ((d @ rt) / wcm + 0.5) * size; sy = (0.5 - (d @ up) / wcm) * size
            ok = (sx >= 0) & (sx < size) & (sy >= 0) & (sy < size); xi, yi = sx[ok].astype(int), sy[ok].astype(int)
            vis = (d[ok] @ fw) >= zb[yi, xi] - 0.5   # a spot hidden behind the figure is not drawn
            for x_, y_ in zip(xi[vis], yi[vis]): o[max(0, y_ - 1):y_ + 2, max(0, x_ - 1):x_ + 2] = rgb
        return o
    def sheet(s, R, tiles, size, png):
        from PIL import Image, ImageDraw
        cols = 8; rows_ = (len(tiles) + cols - 1) // cols; im = Image.new('RGB', (cols * size, rows_ * size + 22), (20, 20, 24)); d = ImageDraw.Draw(im)
        d.text((6, 4), f"{R['suit']} / {s.g} ({', '.join(R['rows'])}){' control: EVE skin' if s.control else ''}: magenta EVE tone, orange painted skin "
                       f"left EVE's, green streaks, yellow tone steps, red seam over SB's limit, cyan crack", fill=(230, 230, 230))
        for k, (n, a) in enumerate(tiles):
            im.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), ((k % cols) * size, 22 + (k // cols) * size))
            d.text(((k % cols) * size + 4, 24 + (k // cols) * size), n, fill=(255, 255, 255))
        im.save(png)

def suit_list(A, plan):
    """(name, glb or None) from --suits or from a census meshes.txt (paths under an export root, no .glb)."""
    if '--suits' in A:
        k = A.index('--suits') + 1; out = []
        while k < len(A) and not A[k].startswith('--'): out.append((os.path.basename(A[k])[:-4], A[k])); k += 1
        return out
    roots = plan['export'] if isinstance(plan['export'], list) else [plan['export']]; out = []
    for line in open(A[A.index('--meshes') + 1]):
        rel = line.split('\t')[0].strip()
        if rel: out.append((os.path.basename(rel), next((os.path.join(r, rel + '.glb') for r in roots if os.path.exists(os.path.join(r, rel + '.glb'))), None)))
    return out

def why(e): return f'no key {e}' if isinstance(e, KeyError) else str(e)   # a plan, manifest, glb or row that lacks a key is an input error
def main(A):
    arg = lambda k, d=None: A[A.index(k) + 1] if k in A and A.index(k) + 1 < len(A) else d
    if any(arg(k) is None for k in ('--plan', '--bake', '--tri', '--out', '--group')) or ('--suits' in A) == ('--meshes' in A):
        print(USAGE, file=sys.stderr); return 2
    g = arg('--group'); out = arg('--out'); size = int(arg('--size', 384)); t0 = time.time()
    try:
        plan = json.load(open(arg('--plan'))); man = json.load(open(os.path.join(arg('--bake'), 'manifest.json')))
        necks = json.load(open(arg('--necks'))) if '--necks' in A else None
        if ('--cuts' in A) != ('--legacy' in A) or '--cuts' in A and not (os.path.isdir(arg('--cuts')) and os.path.isdir(arg('--legacy'))):
            raise InputError('--cuts and --legacy go together, each a folder')
        for what, o in (('plan', plan), ('manifest', man)) + ((('necks manifest', necks),) if '--necks' in A else ()):
            if not isinstance(o, dict): raise InputError(f'the {what} is no JSON object')
        suits = suit_list(A, plan); c = Check(plan, man, arg('--tri'), g, '--control-eve' in A, necks, cuts=(arg('--cuts'), arg('--legacy')) if '--cuts' in A else None)
    except (InputError, OSError, ValueError, KeyError) as e:
        print(f'input error: {why(e)}', file=sys.stderr); return 2
    os.makedirs(out, exist_ok=True); tinit = time.time() - t0; rows, code = [], 0
    for r in c.rows:
        for x, bf in sorted(r['band_faces'].items()):
            bf = bf or {}; bad = bf.get('over', 0)
            rows.append(dict(suit=f"{r['name']} band{'_' + x if x else ''} | face", status='flagged' if bad else 'clean', flagged_cm2=0.0, seams_over=bad,
                             fails=[f'{bad} seam spots over the limit'] if bad else []))
            code = max(code, 1 if bad else 0)
    def key(sg):
        try: return (0, sorted(c.texset(sg[1])), sg[0]) if sg[1] else (1, [], sg[0])
        except (InputError, ValueError, KeyError): return (0, [], sg[0])
    for name, glb in sorted(suits, key=key):
        stem = os.path.join(out, f"{name}__{g}{'__control' if c.control else ''}")
        if glb is None and '--meshes' in A: rows.append(dict(suit=name, status='no game file', flagged_cm2=0.0, fails=[])); continue
        try:
            c.keep(c.texset(glb)); R = c.run(glb, size, stem + '.png'); R['init_seconds'] = round(tinit, 2)
        except (InputError, OSError, ValueError, KeyError) as e:
            rows.append(dict(suit=name, status=f'input error: {why(e)}', flagged_cm2=0.0, fails=[why(e)])); code = 2; print(f'{name}: input error: {why(e)}', flush=True); continue
        json.dump(R, open(stem + '.json', 'w'), indent=1)
        rows.append(dict(suit=name, status='flagged' if R['fails'] else 'clean', **{k: R[k] for k in ('flagged_cm2', 'largest_patch_cm2', 'seams_over', 'fails')},
                         evetone_cm2=round(sum(p.get('evetone_cm2', 0) for p in R['parts'].values()), 2),
                         painted_cm2=round(sum(p.get('painted_cm2', 0) for p in R['parts'].values()), 2),
                         streaks_cm2=round(sum(p.get('streaks_cm2', 0) for p in R['parts'].values()), 2), steps_cm=R.get('step_largest_cm', 0.0), cracks=R['cracks']['over'],
                         alpha_flips=sum(p.get('alpha_flips', 0) for p in R['parts'].values())))
        if R['fails']: code = max(code, 1)
        print(json.dumps(dict(suit=name, group=g, fails=R['fails'], flagged_cm2=R['flagged_cm2'], seconds=R['seconds'])), flush=True)
    cols = ('suit', 'status', 'flagged_cm2', 'largest_patch_cm2', 'evetone_cm2', 'painted_cm2', 'streaks_cm2', 'steps_cm', 'seams_over', 'cracks', 'alpha_flips', 'fails')
    rows.sort(key=lambda r: (-r.get('flagged_cm2', 0), -r.get('seams_over', 0), r['suit']))
    with open(os.path.join(out, f"check__{g}{'__control' if c.control else ''}.tsv"), 'w') as f:
        f.write('\t'.join(cols) + '\n')
        for r in rows: f.write('\t'.join('; '.join(r.get(k, [])) if k == 'fails' else str(r.get(k, '')) for k in cols) + '\n')
    try:
        import resource
        peak = f'{resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1048576:.2f} GB'
    except ImportError: peak = 'not read'   # Windows has no resource module
    print(f'TOTAL {time.time() - t0:.1f} s, init {tinit:.1f} s, peak RSS {peak}, exit {code}', flush=True)
    return code

if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
