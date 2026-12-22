# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# skinbake.py - bakes a character's own skin into the UV layouts of EVE's skin textures, for SB's suits worn on her body
# on the menu stage (characters/stage.lua fit mode). Lily's rows have no full body: her suits keep EVE's skin slot. The
# bake gives that slot her skin through a MaterialInstanceConstant per EVE skin MI and per group of her rows. Its parent
# is the EVE MI itself, so the suit's stockings, skin cut, masks and glow stay. The cook makes the MICs from manifest.json.
#
#   python3 -I skinbake.py --plan <plan.json> --out <folder> [--fill eve|spread] [--ss <n>] [--only <texture name>...]
#   python3 -I skinbake.py --sheet --plan <plan.json> --out <folder> --png <contact sheet> --group <name> --suits <glb>...
#
# The plan names her row bodies (glb, UE cm), her full skin textures, her groups (rows whose neck bands meet a suit alike,
# each with its family MI and its bands as FBX), the eve-extract json folders (MIs, masters, textures), the export roots
# of the textures, the EVE skin MIs with the meshes and slots that wear them. Each MI names the plain EVE skin of its layout.
# Correspondence: the EVE skin is landed on her joints as the stage master-poses a suit (a bone her body lacks follows its
# parent with its own ref local). Then the closest point of the union of her rows' skin slots: normals within 72
# degrees, same side when abs(y) > 2 cm, within 4 cm. A closest point on an open edge of her skin is no match. An edge
# with another row's skin within 0.5 cm past it is no open edge (her rows overlap with their own triangles). Open loops
# under 16 cm on one UV island whose vertex normals agree (mean over 0.5: her nipples) are first closed by a fan. The
# open end of a tube stays open (her right wrist, where one row's skin ends). A point with no match takes the match of
# its twin across the mid plane. A landmark warp (navel, nipples, collarbones, knees, her left elbow, wrists; a
# Gaussian of sigma 5 cm, zero past 12 cm, exact at the landmarks) first moves EVE's skin in 3D from EVE's
# landmarks to hers (a breast that stands out farther than hers then does not fold onto her nipple), then moves
# each match on her surface from the match of EVE's landmark to hers, put back on her surface. Per texel: the UV
# its triangle's corners give (linear) when they agree and lie close in her UV; corners that agree on the status
# but cross one of her UV seams give the blend of their points put back on her surface; mixed corners give the
# texel its own match. --ss n x n samples per texel.
# Points with no match at all (feet, ankles, buttocks, groin): --fill eve (her decision) re-tones EVE's own texel to her
# skin, per hole (1 cm cells joined) a Lab transfer of mean and spread fitted on the 3 cm around it, feathered over those
# 3 cm. --fill spread gives each hole vertex the baked skin of the nearest matched vertex, linear over the triangle.
# Extra sources (plan lily.extra: glb and slot of meshes on her UV layout, geometry only, none of their textures is
# read): landed on her joints, then pinned on her rows. A vertex whose UV falls on her rows takes her point at that UV.
# The others move by the Gaussian mean (1.5 cm) of those offsets, faded out over 6 cm. Their pelvis and buttock skin off
# her rows' UV joins her surface (before the mirror), not where her base colour is paint under L* 30 (her crotch). No
# fan closes a gap it leaves. A match on it, or on her rows within 4 cm of it, follows the vertex normals: the point
# whose normal line passes through EVE's (closest points pile up on the folds of its coarse triangles and where it meets
# her rows: her texels stretch into streaks). The one with feet is posed per layout onto EVE's feet as landed (the mesh
# with the most foot skin): foot flex, toe flex, length, width and yaw, blended by its Foot and Toe0 weights, fitted on
# the two-way gap capped at 4 cm. Then each of its toe
# islands moves so its tip meets EVE's (tips: vertices farther from the ankle than all within 4 rings, 5 per foot).
# EVE's foot skin with no match on her surface is matched on it by the near rule. A foot fails its check (each EVE toe
# tip on the toe island of its rank within 0.5 cm, EVE toe area over island area 0.6 to 1.7, turned triangles under 4 %
# of the foot and 12 % of the toes, match p95 under 2 cm): it keeps --fill eve. Where two sources of her texels meet
# inside one EVE island her texels jump: her surface and the mirror twin (her mirrored left forearm against her right
# wrist), either one and the posed foot, two UV islands of the posed foot (the toe bases). Her maps there cross fade
# with their mirror image across the border over 32 texels at 4096, zero on the UV seams of the texture's meshes and
# rising over 4 texels.
# Base colour: her full skin CH_NPC_01_DX_Skin_A. ORSS (linear): R is EVE's occlusion, G and B hers through the sRGB
# curve, A hers as stored. NC_E: the family's own mask (none: black) with A from EVE's mask on an MI that glows.
# Normal: EVE's map. Paint: texels of the EVE base colour that differ from the plain EVE skin of the layout (in the plain
# tone most of its texels match, moved there in 3D, or at the same UV where the layouts agree; a 64 px tone field of the
# skin-like texels taken out) by dE2000 over 5 keep EVE's base colour, ORSS and NC_E (a 4 to 6 ramp). Gaps of skin up
# to 2 texels at 4096 inside paint (a stocking's weave) are paint. A skin painted on its own layout in a tone no plain
# skin has (under 1 % of its texels within dE2000 4 of a plain tone, the same UV as the plain reference at under 5 % of
# the shared spots: the inner suit's hands) has no plain skin to compare: it is baked whole.
# Seam field, per group: within 3 cm of the neck band's lower ring each match moves by the band ring's offset (the band
# ring vertex's own spot on her body minus the ring's match) at its angle times w = 1 - smoothstep(d / 3 cm). Base
# colour, ORSS and NC_E blend to the family's own maps by w. The normal turns by w times the rotation that takes the
# suits' shading normal onto the band's (mean of the group's rows) at the ring. Paint fades out by w. The suits' ring
# vertices (within 0.05 cm of the ring) are pinned to the band's values (where her UV seam splits a spot, the mean of
# her two band vertices there). A ring vertex on its island's border (texels no triangle owns) is pinned too.
# A suit that SB itself draws past 6.09 degrees at the ring (EVE's face on it) whose ring texels the agreeing suits
# cannot share within 6.09 - 0.25 degrees gets a normal map of its own (her decision 4: CH_P_EVE_07, 11, 26, 40): the
# shared one with its own ring turn and pins in the zone. The other suits are held within 6.09 - 0.25 on the shared map.
# Output per EVE texture and group, at the EVE texture's size: T_SBO_<group>_<base colour>_<A|N|NCE>.png (normal
# 16-bit, a suit's own normal map with its mesh name added; a base colour keeps EVE's alpha where EVE's texture is
# DXT5). The ORSS is one map per EVE texture and ORSS source for every group, T_SBO_<base colour>_ORSS.png (her decision
# of 2026-12-14: the groups' maps differ only at the neck ring, by 10/255 at most). It is the mean of the groups' maps.
# Its ring is pinned to the mean of their band values. An NC_E map that holds only the family's mask (no glow on the
# MI, no texel of EVE's paint) is written at 1024, or at the unit's size when smaller. EVE's glow or paint keeps EVE's
# size. Islands dilated by 16 texels at the size written, the rest filled by pull-push; and manifest.json: per EVE skin
# MI and group the MIC (parent = that MI, the family's values, the baked textures, the family's subsurface profile), per
# baked texture its game path, the groups that use it and the settings of the EVE texture it replaces, the MIs left
# out and why, per group the Lua map, per painted unit its paint share per texel (<out>/paint/<unit>.png, 8 bits: the
# skin skincheck.py's EVE-tone control checks), per unit the source of each texel (<out>/source/<unit>.png: 0 fill, 1
# her surface, 2 the mirror twin, 3 plus the rank of its island on the posed foot, 255 off any; skincheck.py's tone steps). Maps with the same bytes and the same import settings (format, sRGB,
# compression, LOD group, LOD bias) are written once
# EVE MI -> MIC. A mesh with a normal map of its own gets its own MIC per EVE MI it wears (the same but that map, under
# the key '<group>|<mesh>' of the EVE MI) and the Lua key '<mesh object path>|<EVE MI object path>'. TypeB copies whose
# own maps came out equal share one. A runtime parameter the EVE chain sets outside the family values and the suit's
# own features is set to the family's value. An MI whose master lacks one of the names set is left out, unless MASTERS
# names that master's parameters: MA_HumanSkin_Ver01 (BakedNormal, DMSE, the stocking mask kept), MA_Skin_NPC (Specular
# and SSS_Intensity as her ratio to EVE's plain skin, ORSS alpha at the suit's level) and MA_Skin_Masking (no ORSS or
# NC_E).
# Self-check, exit 1 on a failure: every covered texel has a rule; landmarks land within 0.01 cm; navel and nipples
# found again in the baked colour within 0.3 cm of EVE's; per region the baked mean within dE2000 0.5 of her source;
# on every suit with the neck ring, at each ring vertex and for each row of the group: colour (dE2000 p50 0.42, max
# 1.55), NC_E (0.01) within SB's own face to suit seam, the shading normal within 6.09 degrees (SB's own seam on that
# suit is logged only); paint kept. A group whose rows' bands differ at the ring cannot pass: split it in the plan. The
# shared ORSS against each group's band at the ring is reported per group (max). A unit over 0.01 goes on the
# manifest's doubtful list for her game test. It fails nothing.
# Cloth (plan 'cloth'; phase C, her decisions 5 to 9): skin painted inside a cloth base colour texture takes her skin
# too, after the plain units (their bake is its colour). Per cloth texture its slots are landed on her joints and each
# texel gets its plain EVE skin match (CH_P_EVE_63's V02 skin within 3 cm, in the plain tone the texture matches best).
# The skin mask, per MI: its own mask (plan: texture parameter, channel, above or below 0.5) when it holds 95 % of the
# grown colour mask on its slots, else the grown colour mask. Seeds: no paint by the paint test above, raw dE2000 under
# 10. Growth at 1024 through neighbours under dE2000 2 whose hue stays within 20 degrees and chroma over half of the
# seeds'. Texels with a match only, gaps of 2 texels at 4096 closed, hidden skin included. Colour: the group's plain bake
# at the match times T = blur(cloth) / blur(EVE plain) (8 texels at 4096, clamped 0.25 to 4; a second pass reads only
# the texels the first weighs as skin), blended in by the 4 to 6 ramp of dE2000(cloth, plain x T). Base colour only.
# Written at the cloth texture's size and settings with the cloth's bytes outside the change (its DXT5 alpha too); one
# map for every group when theirs come out equal. One MIC per cloth MI with changed skin and group: parent the cloth MI,
# its base colour parameters by exact ParameterInfo (a layer parameter too), her profile where the MI overrides one. Its
# Lua key is the cloth MI's object path. A mask review sheet per texture in <out>/masks. Self-check: the cloth bytes
# outside the change, per region the map over T within dE2000 0.5 of her plain bake.
import sys, os, json, glob, time, collections, importlib.util, hashlib
import numpy as np

_spec = importlib.util.spec_from_file_location('sbo_seam_skinbake', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'seam.py'))
S = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(S)
NF = S.NF
MAXD, COSN, SIDE_Y, CELL = 4.0, np.cos(np.radians(72)), 2.0, 2.0
HOLE_CM, SIGMA, CUT, ZONE, BAND, DIL, TONE_PX, COVER_CM = 16.0, 5.0, 12.0, 3.0, 3.0, 16, 64, 0.5
NCE_SIZE = 1024   # px: an NC_E map that holds only her family's mask (hers is 512 px, only B non-zero)
RING_CM = 0.05   # a suit vertex this near the band's lower ring meets it (skincheck.py pairs a seam's vertices within 0.05 cm)
HOLE_NORMAL = 0.5   # mean vertex normal length of a loop that is a hole (her nipples 0.86; her right wrist's open end 0.02)
PAINT, PLAIN_CM, CLOSE_PX = (4.0, 6.0), 2.0, 2
OWN_SKIN = (0.01, 0.05)   # a skin of its own: share of texels within dE2000 4 of a plain tone, share of the same UV at the plain reference's spots
LIM = dict(de_p50=0.42, de_max=1.55, deg=6.09, mask=0.01, landmark=0.01, refind=0.3, region=0.5)
INHERIT = ('ML_STK_', 'MASK_Stocking', 'SkinCutMask', 'CutMaskHarden', 'Emissive', 'Blood', 'isPcChar', 'CustomBloodOffset',
           'UseCustomBloodOffset', 'TintMask', 'Cosmetic')   # the suit's own features: kept from the EVE MI (TintMask follows its texture layout)
TEXPARAMS = ('BaseColor', 'BaseNormal', 'MicroNormal', 'NC_E Mask', 'ORSS Mask')   # the roles, named as MA_Skin_EVE names them
# Skin masters of EVE MIs whose names differ from MA_Skin_EVE's (runtime lists from pak data, read twice): the parameter
# that takes a role (None: the master has no such map), the suit's own parameters kept, values set, values carried as
# her value over EVE's plain skin's times the suit's (ratio: a name her material has on MA_Skin_EVE only) and an ORSS
# alpha the master reads at the suit's own level (orss_a). A name the EVE MI sets outside all of these fails the run.
MASTERS = {
    'MA_HumanSkin_Ver01': dict(roles={'BaseNormal': 'BakedNormal', 'NC_E Mask': 'DMSE'}, inherit=('MaskTexture', 'ColorEmissive'),
                               values={'FlattenNormal': 0.0}),   # 0: the drawn normal is the map the seam check reads
    'MA_Skin_NPC': dict(inherit=('DirtMask', 'DirtOffset', 'BloodOffset', 'TileX (S)', 'TileY (S)', 'CavityMapPower'),
                        ratio={'Specular': 'BaseSpecularValue', 'SSS_Intensity': 'BaseSSS'}, orss_a=True),
    'MA_Skin_Masking': dict(roles={'ORSS Mask': None, 'NC_E Mask': None}, inherit=(   # roughness and specular from its own maps
        'BaseRoughness', 'Specular', 'Mask', 'AO_SSS', 'SSAO Coefficient', 'PoreHeight', 'PoreTilling', 'HeightMask', 'MaskDirection',
        'RoughEdge', 'RoughnessContrast'))}
LOG = []
def log(*a):
    s = ' '.join(str(x) for x in a); print(s, flush=True); LOG.append(s)

# ---- colour ----
def lin(c): return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4).astype(np.float32)
def srgb(l): l = np.clip(l, 0, 1); return np.where(l <= 0.0031308, l * 12.92, 1.055 * l ** (1 / 2.4) - 0.055).astype(np.float32)
_M = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
_WP = _M @ np.ones(3)
def lab(l):
    """CIE Lab of linear sRGB (D65)."""
    xyz = (l @ _M.T) / _WP; f = np.where(xyz > (6 / 29) ** 3, np.cbrt(np.maximum(xyz, 0)), xyz / (3 * (6 / 29) ** 2) + 4 / 29)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)
def unlab(L):
    fy = (L[..., 0] + 16) / 116; f = np.stack([fy + L[..., 1] / 500, fy, fy - L[..., 2] / 200], -1)
    xyz = np.where(f > 6 / 29, f ** 3, 3 * (6 / 29) ** 2 * (f - 4 / 29)) * _WP
    return xyz @ np.linalg.inv(_M).T
def de2000(A, B):
    """CIEDE2000 of two (..., 3) Lab arrays (Sharma, Wu, Dalal 2005)."""
    L1, a1, b1 = np.moveaxis(A, -1, 0); L2, a2, b2 = np.moveaxis(B, -1, 0)
    C1, C2 = np.hypot(a1, b1), np.hypot(a2, b2); Cb = (C1 + C2) / 2
    G = 0.5 * (1 - np.sqrt(Cb ** 7 / (Cb ** 7 + 25.0 ** 7))); a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = np.hypot(a1p, b1), np.hypot(a2p, b2)
    h1p = np.degrees(np.arctan2(b1, a1p)) % 360; h2p = np.degrees(np.arctan2(b2, a2p)) % 360
    dLp = L2 - L1; dCp = C2p - C1p; dh = h2p - h1p; dh = np.where(dh > 180, dh - 360, np.where(dh < -180, dh + 360, dh))
    dh = np.where(C1p * C2p == 0, 0, dh); dHp = 2 * np.sqrt(C1p * C2p) * np.sin(np.radians(dh / 2))
    Lbp = (L1 + L2) / 2; Cbp = (C1p + C2p) / 2; hs = h1p + h2p
    hbp = np.where(C1p * C2p == 0, hs, np.where(np.abs(h1p - h2p) > 180, np.where(hs < 360, (hs + 360) / 2, (hs - 360) / 2), hs / 2))
    T = (1 - 0.17 * np.cos(np.radians(hbp - 30)) + 0.24 * np.cos(np.radians(2 * hbp)) + 0.32 * np.cos(np.radians(3 * hbp + 6))
         - 0.20 * np.cos(np.radians(4 * hbp - 63)))
    dth = 30 * np.exp(-((hbp - 275) / 25) ** 2); RC = 2 * np.sqrt(Cbp ** 7 / (Cbp ** 7 + 25.0 ** 7))
    SL = 1 + 0.015 * (Lbp - 50) ** 2 / np.sqrt(20 + (Lbp - 50) ** 2); SC = 1 + 0.045 * Cbp; SH = 1 + 0.015 * Cbp * T
    return np.sqrt((dLp / SL) ** 2 + (dCp / SC) ** 2 + (dHp / SH) ** 2 - np.sin(np.radians(2 * dth)) * RC * (dCp / SC) * (dHp / SH))
def smooth(x): x = np.clip(x, 0.0, 1.0); return x * x * (3 - 2 * x)

# ---- images (row 0 at the top, UV origin top left as in UE and glb) ----
_IM = {}
def image(path, cache=True):
    """RGBA float32 0..1 as stored."""
    if not cache and path not in _IM: a = image(path); _IM.pop(path, None); return a
    if path not in _IM:
        from PIL import Image
        Image.MAX_IMAGE_PIXELS = None
        a16 = png16_read(path)
        if a16 is not None: _IM[path] = a16; return a16
        im = Image.open(path); a = np.asarray(im)
        if a.dtype == np.uint16 or im.mode.startswith('I;16'): a = a.astype(np.float32) / 65535.0
        else: a = np.asarray(im.convert('RGBA'), np.float32) / 255.0
        if a.ndim == 2: a = np.repeat(a[..., None], 4, 2)
        if a.shape[2] == 3: a = np.concatenate([a, np.ones(a.shape[:2] + (1,), np.float32)], 2)
        _IM[path] = a
    return _IM[path]
def bilinear(im, uv):
    """Bilinear (n, C) at UV, wrapped (texel centres at (i + 0.5) / size)."""
    h, w = im.shape[:2]; x = (uv[:, 0] % 1.0) * w - 0.5; y = (uv[:, 1] % 1.0) * h - 0.5
    x0 = np.floor(x).astype(np.int64); y0 = np.floor(y).astype(np.int64); fx = (x - x0)[:, None].astype(np.float32); fy = (y - y0)[:, None].astype(np.float32)
    x0 %= w; y0 %= h; x1 = (x0 + 1) % w; y1 = (y0 + 1) % h
    return (im[y0, x0] * (1 - fx) * (1 - fy) + im[y0, x1] * fx * (1 - fy) + im[y1, x0] * (1 - fx) * fy + im[y1, x1] * fx * fy)
def png16_write(path, a):
    """16-bit RGB PNG (PIL writes 16 bits for one channel only): rows with filter 0, zlib level 1."""
    import zlib, struct
    q = np.round(np.clip(a[..., :3], 0, 1) * 65535).astype('>u2'); h, w = q.shape[:2]
    raw = np.concatenate([np.zeros((h, 1), np.uint8), q.reshape(h, -1).view(np.uint8)], 1).tobytes()
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 16, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 1)) + chunk(b'IEND', b''))
def png16_read(path):
    """A 16-bit RGB PNG of png16_write (filter 0 rows) as RGBA float32, or None for any other PNG."""
    import zlib, struct
    b = open(path, 'rb').read(); w, h, bd, ct = struct.unpack('>IIBB', b[16:26])
    if bd != 16 or ct != 2: return None
    o, dat = 8, b''
    while o < len(b):
        n = struct.unpack('>I', b[o:o + 4])[0]; t = b[o + 4:o + 8]
        if t == b'IDAT': dat += b[o + 8:o + 8 + n]
        o += 12 + n
    raw = np.frombuffer(zlib.decompress(dat), np.uint8).reshape(h, 1 + w * 6)
    if raw[:, 0].any(): return None
    a = raw[:, 1:].copy().view('>u2').reshape(h, w, 3).astype(np.float32) / 65535.0
    return np.concatenate([a, np.ones((h, w, 1), np.float32)], 2)
def save_png(path, a, bits=8):
    from PIL import Image
    if bits == 16: png16_write(path, a)
    else:
        q = np.round(np.clip(a, 0, 1) * 255).astype(np.uint8)
        Image.fromarray(q, 'RGBA' if q.shape[2] == 4 else 'RGB').save(path, compress_level=1)
    _IM.pop(path, None)

def box_resize(a, mask, size):
    """a (S, S, C) to size x size: box average of the covered texels when smaller, bilinear when larger."""
    s = a.shape[0]
    if size == s: return a, mask
    if size < s:
        k = s // size; m = mask.astype(np.float32).reshape(size, k, size, k).sum((1, 3))
        v = (a * mask[..., None]).reshape(size, k, size, k, -1).sum((1, 3)) / np.maximum(m, 1e-9)[..., None]
        return v.astype(np.float32), m > 0
    yy, xx = np.meshgrid((np.arange(size) + 0.5) / size, (np.arange(size) + 0.5) / size, indexing='ij')
    v = bilinear(a, np.stack([xx.ravel(), yy.ravel()], 1)).reshape(size, size, -1)
    mm = bilinear(mask.astype(np.float32)[..., None], np.stack([xx.ravel(), yy.ravel()], 1)).reshape(size, size) > 0.5
    return v.astype(np.float32), mm
def dilate(a, mask, px=DIL):
    """Copies covered texels into the uncovered ones within px texels (8-neighbour rings, mean of the covered
neighbours), then fills the rest by pull-push. Returns the image and the mask of the px border."""
    a = a.copy(); m = mask.copy(); h, w = m.shape
    sh = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
    for _ in range(px):
        acc = np.zeros_like(a); cnt = np.zeros((h, w), np.float32)
        for dy, dx in sh:
            mm = np.roll(m, (dy, dx), (0, 1)); acc += np.roll(a, (dy, dx), (0, 1)) * mm[..., None]; cnt += mm
        new = ~m & (cnt > 0); a[new] = acc[new] / cnt[new][:, None]; m |= new
    border = m & ~mask
    return pullpush(a, m), border
def dil_index(mask, px=DIL):
    """For each uncovered texel within px texels (8-neighbour rings) the flat index of a covered texel to copy, and
    that border's mask: one map per coverage, used for every image of it."""
    h, w = mask.shape; idx = np.where(mask, np.arange(h * w).reshape(h, w), -1); m = mask.copy()
    sh = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
    for _ in range(px):
        new = np.full((h, w), -1)
        for dy, dx in sh:
            c = np.roll(idx, (dy, dx), (0, 1)); new = np.where((new < 0) & (c >= 0) & ~m, c, new)
        k = new >= 0; idx[k] = new[k]; m |= k
    return idx, m & ~mask
def dilate_with(a, mask, di):
    """dilate() through a dil_index map: the border copies its covered texel, the rest is pulled in."""
    idx, border = di; out = a.copy(); f = out.reshape(-1, out.shape[2]); f[border.ravel()] = f[idx[border]]
    return pullpush(out, mask | border)
def pullpush(a, m):
    """Fills the texels outside m from coarser averages of the texels inside."""
    if m.all() or not m.any(): return a
    levels = [(a * m[..., None], m.astype(np.float32))]
    while levels[-1][1].shape[0] > 1:
        v, w = levels[-1]; h = v.shape[0] // 2
        levels.append((v.reshape(h, 2, h, 2, -1).sum((1, 3)), w.reshape(h, 2, h, 2).sum((1, 3))))
    fill = levels[-1][0] / np.maximum(levels[-1][1], 1e-9)[..., None]
    for v, w in reversed(levels[:-1]):
        fill = np.repeat(np.repeat(fill, 2, 0), 2, 1); own = w > 0
        fill = np.where(own[..., None], v / np.maximum(w, 1e-9)[..., None], fill)
    return np.where(m[..., None], a, fill).astype(np.float32)
def blur(a, sigma, mask=None):
    """Gaussian blur (three box passes per axis, wrapped) of (h, w, C); with mask, of the masked texels only."""
    r = max(1, int(round(np.sqrt(12 * sigma * sigma / 3 + 1) / 2)))
    def box(x, ax):
        c = np.cumsum(np.concatenate([x.take(range(-r - 1, 0), ax), x, x.take(range(r), ax)], ax), ax, dtype=np.float32)
        n = x.shape[ax]; return ((c.take(range(2 * r + 1, 2 * r + 1 + n), ax) - c.take(range(0, n), ax)) / (2 * r + 1)).astype(np.float32)
    def g(x):
        for ax in (0, 1):
            for _ in range(3): x = box(x, ax)
        return x
    if mask is None: return g(a)
    w = g(mask.astype(np.float32)[..., None]); return g(a * mask[..., None]) / np.maximum(w, 1e-6)

# ---- meshes ----
SWAP = lambda v: np.stack([v[:, 0], v[:, 2], v[:, 1]], 1)
def glb_slots(path, slots):
    """The named slots (lower case) of a glb: P (UE cm), N, T (glb tangent xyz), uv, triangles, bone names and weights,
    the glb joints (local, world), the slot of each vertex."""
    g = NF.read_glb(path); j = g[0]; mats = [m.get('name', '') for m in j.get('materials', [])]
    names, wts = NF.weights(g); loc, W, _ = NF.glb_joints(g)
    out = collections.defaultdict(list); off, offall = 0, 0
    for p in j['meshes'][0]['primitives']:
        n = j['accessors'][p['attributes']['POSITION']]['count']; m = mats[p['material']] if 'material' in p else ''
        if m.lower() in slots:
            out['P'].append(SWAP(NF.accessor(g, p['attributes']['POSITION']).astype(float)) * 100)
            out['N'].append(SWAP(NF.accessor(g, p['attributes']['NORMAL']).astype(float)))
            out['T'].append(SWAP(NF.accessor(g, p['attributes']['TANGENT']).astype(float)[:, :3]))
            out['uv'].append(NF.accessor(g, p['attributes']['TEXCOORD_0']).astype(float))
            out['F'].append(NF.accessor(g, p['indices']).astype(np.int64).reshape(-1, 3) + off)
            out['k'].append(np.arange(offall, offall + n)); out['slot'].append(np.full(n, m.lower())); off += n
        offall += n
    if not out['P']: return None
    m = {k: np.concatenate(v) for k, v in out.items()}
    m.update(names=names[m['k']], w=wts[m['k']], W=W, loc=loc, path=path)
    return m
def land(m, WL):
    """m's vertices landed on the joints WL as the stage master-poses a suit on her body: P, N, T and the matrices."""
    loc, WE = m['loc'], m['W']; Wn = {}
    def wn(n):
        if n not in Wn:
            if n in WL: Wn[n] = WL[n]
            else: pn, l = loc[n]; Wn[n] = (wn(pn) if pn else np.eye(4)) @ NF.trs(*l)
        return Wn[n]
    D = {n: wn(n) @ np.linalg.inv(WE[n]) for n in WE}
    M = np.zeros((len(m['P']), 4, 4))
    for k in range(m['names'].shape[1]): M += m['w'][:, k, None, None] * np.stack([D[n] for n in m['names'][:, k]])
    P = np.einsum('vij,vj->vi', M[:, :3, :3], m['P']) + M[:, :3, 3]
    return P, S.unit(np.einsum('vij,vj->vi', M[:, :3, :3], m['N'])), S.unit(np.einsum('vij,vj->vi', M[:, :3, :3], m['T'])), {n: wn(n) for n in WE}
def winding_w(P, N, uv, F):
    """Per vertex the bitangent sign of its UV layout (+1 where the UVs keep the triangle's turn about its normal as on
    an unmirrored island, -1 where they flip it): eve-extract's glb writes w = 1 everywhere."""
    e1, e2 = P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]; u1, u2 = uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]
    s = np.sign((np.cross(e1, e2) * N[F].sum(1)).sum(1)) * np.sign(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0])
    acc = np.zeros(len(P)); np.add.at(acc, F.ravel(), np.repeat(s, 3)); return np.where(acc < 0, -1.0, 1.0), s
def regions(P, names, w, W):
    """Body region per vertex by its dominant bone (front and back of chest and belly by the spine joint's x)."""
    G = [('head', ('Bip001-Head',)), ('neck', ('Bip001-Neck',)), ('hand', ('Hand', 'Finger')), ('forearm', ('Forearm',)),
         ('upperarm', ('UpperArm',)), ('foot', ('Foot', 'Toe')), ('calf', ('Calf',)), ('thigh', ('Thigh',)),
         ('chest', ('Spine2', 'Spine1', 'Clavicle', 'Breast', 'Trape')), ('belly', ('Bip001-Spine', 'Pelvis', 'Hip', 'Bip001'))]
    sx = W['Bip001-Spine2'][0, 3] if 'Bip001-Spine2' in W else 0.0; dom = names[np.arange(len(names)), w.argmax(1)]; out = []
    for b, x in zip(dom, P[:, 0]):
        r = 'other'
        for g_, keys in G:
            if any(k in b for k in keys): r = g_ + ((' front' if x >= sx else ' back') if g_ in ('chest', 'belly') else ''); break
        out.append(r)
    return np.array(out)

# ---- a skin surface: closest points, boundary, UV islands ----
def tri_closest(p, a, b, c):
    """Closest point of triangles a, b, c to p (broadcast) and its barycentric (Ericson)."""
    ab, ac, ap = b - a, c - a, p - a
    d1, d2 = (ab * ap).sum(-1), (ac * ap).sum(-1); bp = p - b; d3, d4 = (ab * bp).sum(-1), (ac * bp).sum(-1)
    cp = p - c; d5, d6 = (ab * cp).sum(-1), (ac * cp).sum(-1)
    va = d3 * d6 - d5 * d4; vb = d5 * d2 - d1 * d6; vc = d1 * d4 - d3 * d2
    den = va + vb + vc; den = np.where(np.abs(den) < 1e-18, 1e-18, den); v = vb / den; w = vc / den; u = 1 - v - w
    bary = np.stack([u, v, w], -1); out = (u < 0) | (v < 0) | (w < 0)
    if out.any():
        best = np.full(u.shape, np.inf); bb = np.zeros(bary.shape)
        for i, j, x, y in ((0, 1, a, b), (1, 2, b, c), (2, 0, c, a)):
            t = np.clip(((p - x) * (y - x)).sum(-1) / np.maximum(((y - x) ** 2).sum(-1), 1e-18), 0, 1)
            dd = ((p - (x + t[..., None] * (y - x))) ** 2).sum(-1); k = dd < best; best = np.where(k, dd, best)
            e = np.zeros(bary.shape); e[..., i] = 1 - t; e[..., j] = t; bb = np.where(k[..., None], e, bb)
        bary = np.where(out[..., None], bb, bary)
    return bary[..., 0:1] * a + bary[..., 1:2] * b + bary[..., 2:3] * c, bary
def weld(P, eps=0.001): return np.unique(np.round(P / eps).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
def components(n, pairs):
    """Connected component id of n items joined by the pairs."""
    par = np.arange(n)
    def find(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for a, b in pairs:
        ra, rb = find(a), find(b)
        if ra != rb: par[max(ra, rb)] = min(ra, rb)
    return np.array([find(i) for i in range(n)])
class Surface:
    """A skin surface (UE cm): closest points, its open boundary, UV islands. Rows cut from one body overlap with their
    own triangles: an open edge counts as boundary only where no other triangle lies just past it (COVER_CM). With
    holes, boundary loops shorter than that many cm whose edges lie on one UV island get a fan around their centre when
    their vertex normals agree (a hole in a sheet). A tube's open end keeps its open edge."""
    def __init__(s, P, N, uv, F, cell=CELL, holes=0.0, rows=None):
        s.P, s.N, s.uv, s.F = np.asarray(P, float), S.unit(np.asarray(N, float)), np.asarray(uv, float), np.asarray(F, np.int64)
        s.frow = np.zeros(len(s.F), int) if rows is None else np.asarray(rows)
        s.cell = cell; s.reach = int(np.ceil(MAXD / cell)); s.nF0 = len(s.F); s.patched = 0; s.hole_centres = np.zeros((0, 3))
        s._build()
        if holes:
            add = s._loops(holes)
            if add:
                c0 = len(s.P); s.P = np.r_[s.P, np.array([a[0] for a in add])]; s.N = np.r_[s.N, np.array([a[1] for a in add])]
                s.uv = np.r_[s.uv, np.array([a[2] for a in add])]
                fans = [np.c_[np.array(a[3]), np.full(len(a[3]), c0 + k)] for k, a in enumerate(add)]
                s.F = np.r_[s.F, np.concatenate(fans)]; s.frow = np.r_[s.frow, np.concatenate([np.full(len(x), -1) for x in fans])]
                s.patched = len(add); s.hole_centres = np.array([a[0] for a in add]); s._build()
        uid = np.unique(np.c_[np.round(s.P / 0.001), np.round(s.uv / 1e-5)].astype(np.int64), axis=0, return_inverse=True)[1].ravel()
        s.island = components(len(s.F), _face_pairs(uid[s.F]))
        l3 = np.linalg.norm(s.P[s.F[:, [1, 2, 0]]] - s.P[s.F], axis=2); lu = np.linalg.norm(s.uv[s.F[:, [1, 2, 0]]] - s.uv[s.F], axis=2)
        k = l3 > 0.05; s.uvd = 1.5 * float(np.percentile(lu[k] / l3[k], 99)) if k.any() else 1.0   # UV per cm, with margin
    def _build(s):
        P, F = s.P, s.F
        fn = S.unit(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]))
        sg = np.sign((fn * s.N[F].sum(1)).sum(1)); s.FN = fn * np.where(sg == 0, 1, sg)[:, None]
        s.lo = P.min(0) - 2 * s.cell; s.cells = collections.defaultdict(list); s._cand = {}
        mn = np.floor((P[F].min(1) - s.lo) / s.cell).astype(int); mx = np.floor((P[F].max(1) - s.lo) / s.cell).astype(int)
        for f in range(len(F)):
            for x in range(mn[f, 0], mx[f, 0] + 1):
                for y in range(mn[f, 1], mx[f, 1] + 1):
                    for z in range(mn[f, 2], mx[f, 2] + 1): s.cells[(x, y, z)].append(f)
        s.pid = weld(P); E = np.sort(np.stack([s.pid[F[:, [0, 1]]], s.pid[F[:, [1, 2]]], s.pid[F[:, [2, 0]]]], 1), -1)
        u, inv, c = np.unique(E.reshape(-1, 2), axis=0, return_inverse=True, return_counts=True)
        s.BE = (c[inv.ravel()] == 1).reshape(-1, 3)
        f, k = np.nonzero(s.BE)
        if len(f) and len(np.unique(s.frow)) > 1:   # an open edge with another row's skin just past it is no boundary
            a, b = P[F[f, k]], P[F[f, (k + 1) % 3]]; o = P[F[f, (k + 2) % 3]]; out = S.unit(np.cross(b - a, s.FN[f]))
            out *= np.where(((o - a) * out).sum(1) > 0, -1.0, 1.0)[:, None]; covered = np.ones(len(f), bool)
            for t in (0.2, 0.5, 0.8):
                covered &= s._other_row(a + t * (b - a) + 0.05 * out, s.FN[f], s.frow[f]) < COVER_CM
            s.BE[f[covered], k[covered]] = False
        s.BV = np.zeros(s.pid.max() + 1, bool); f, k = np.nonzero(s.BE)
        s.BV[s.pid[F[f, k]]] = True; s.BV[s.pid[F[f, (k + 1) % 3]]] = True
    def _other_row(s, X, NX, row):
        """Distance from each point to the nearest triangle of another row facing its way (inf past MAXD)."""
        out = np.full(len(X), np.inf); key = np.floor((X - s.lo) / s.cell).astype(np.int64)
        for i in range(len(X)):
            c = s.candidates(tuple(key[i]), 1); c = c[(s.frow[c] != row[i]) & (s.frow[c] >= 0) & ((s.FN[c] * NX[i]).sum(1) > COSN)]
            if len(c):
                q, _ = tri_closest(X[i][None], s.P[s.F[c, 0]], s.P[s.F[c, 1]], s.P[s.F[c, 2]]); out[i] = np.linalg.norm(q - X[i], axis=1).min()
        return out
    def _loops(s, maxlen):
        """Fans (centre, normal, UV, triangles) closing the boundary loops under maxlen cm that lie on one UV island and
        whose vertex normals agree (mean length HOLE_NORMAL or more)."""
        P, F = s.P, s.F; f, k = np.nonzero(s.BE); a, b = F[f, k], F[f, (k + 1) % 3]
        uid = np.unique(np.c_[np.round(P / 0.001), np.round(s.uv / 1e-5)].astype(np.int64), axis=0, return_inverse=True)[1].ravel()
        isl = components(len(F), _face_pairs(uid[F]))
        nb = collections.defaultdict(list)
        for i, (x, y) in enumerate(zip(s.pid[a], s.pid[b])): nb[x].append((y, i)); nb[y].append((x, i))
        seen, add = set(), []
        for st in list(nb):
            if st in seen or len(nb[st]) != 2: continue
            loop, edges, prev, cur, ok = [st], [], None, st, True
            while True:
                nx = [(y, i) for y, i in nb[cur] if y != prev]
                if len(nb[cur]) != 2 or not nx: ok = False; break
                (y, i) = nx[0]; edges.append(i); prev, cur = cur, y
                if cur == st: break
                if cur in seen: ok = False; break
                loop.append(cur); seen.add(cur)
            seen.add(st)
            if not ok or len(loop) < 3: continue
            q = np.array([P[s.pid == v][0] for v in loop]); per = np.linalg.norm(np.roll(q, -1, 0) - q, axis=1).sum()
            if per >= maxlen or len({isl[f[i]] for i in edges}) != 1: continue
            vs = sorted({a[i] for i in edges} | {b[i] for i in edges})
            if np.linalg.norm(s.N[vs].mean(0)) < HOLE_NORMAL: continue   # normals all round: a tube's open end (her wrist), no hole
            add.append((q.mean(0), S.unit(s.N[vs].sum(0)), s.uv[vs].mean(0), [[b[i], a[i]] for i in edges]))
        return add
    def candidates(s, key, r=None):
        r = s.reach if r is None else r
        if (key, r) not in s._cand:
            c = [s.cells.get((key[0] + dx, key[1] + dy, key[2] + dz), ())
                 for dx in range(-r, r + 1) for dy in range(-r, r + 1) for dz in range(-r, r + 1)]
            c = [x for x in c if x]; s._cand[(key, r)] = np.unique(np.concatenate(c)) if c else np.zeros(0, np.int64)
        return s._cand[(key, r)]
    def closest(s, X, NX=None, side=True, maxd=MAXD, chunk=192, reach=None):
        """Per point the distance, triangle and barycentric of the closest point of the surface within maxd: among
        triangles facing within 72 degrees of NX (when given) and on the point's side when abs(y) > 2 cm (side)."""
        X = np.asarray(X, float); n = len(X); dist = np.full(n, np.inf); tri = np.full(n, -1); bary = np.zeros((n, 3))
        if not n: return dist, tri, bary
        key = np.floor((X - s.lo) / s.cell).astype(np.int64); uk, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
        order = np.argsort(inv, kind='stable'); starts = np.searchsorted(inv[order], np.arange(len(uk) + 1))
        P, F = s.P, s.F
        for g in range(len(uk)):
            cand = s.candidates(tuple(uk[g]), reach)
            if not len(cand): continue
            a, b, c = P[F[cand, 0]][None], P[F[cand, 1]][None], P[F[cand, 2]][None]; fn = s.FN[cand][None]
            tside = np.sign(np.round(((a + b + c) / 3)[..., 1] / SIDE_Y).clip(-1, 1))
            idx_all = order[starts[g]:starts[g + 1]]
            for k0 in range(0, len(idx_all), chunk):
                idx = idx_all[k0:k0 + chunk]; p = X[idx][:, None]
                q, bb = tri_closest(p, a, b, c); d = np.sqrt(((p - q) ** 2).sum(-1))
                ok = d < maxd
                if NX is not None: ok &= (fn * np.asarray(NX)[idx][:, None]).sum(-1) > COSN
                if side:
                    ps = np.sign(np.round(p[..., 1] / SIDE_Y).clip(-1, 1)); ok &= (ps == 0) | (tside == 0) | (ps == tside)
                d = np.where(ok, d, np.inf); j = d.argmin(1); r = np.arange(len(idx)); dj = d[r, j]; hit = np.isfinite(dj)
                dist[idx[hit]] = dj[hit]; tri[idx[hit]] = cand[j[hit]]; bary[idx[hit]] = bb[r, j][hit]
        return dist, tri, bary
    def on_boundary(s, t, b):
        """The closest point lies on an open boundary edge or vertex: the true match is likely past it."""
        t0 = np.maximum(t, 0); z = b < 1e-6; out = np.zeros(len(t), bool)
        for k, (i, j) in enumerate(((0, 1), (1, 2), (2, 0))): out |= z[:, 3 - i - j] & s.BE[t0, k]
        for k in range(3): out |= (b[:, k] > 1 - 1e-6) & s.BV[s.pid[s.F[t0, k]]]
        return out & (t >= 0)
    def at(s, t, b, attr): return (b[:, :, None] * attr[s.F[np.maximum(t, 0)]]).sum(1)
def _face_pairs(fu):
    """Pairs of faces that share a welded vertex id (fu: (f, 3) ids)."""
    first = {}; pairs = []
    for f, row in enumerate(fu):
        for v in row:
            if v in first: pairs.append((first[v], f))
            else: first[v] = f
    return pairs

# ---- landmarks and the warp ----
def wrist(P, W, side):
    """The skin point on top (largest z) of the ring at the hand joint, square to the forearm."""
    if f'Bip001-{side}-Hand' not in W: return None
    h, fo = W[f'Bip001-{side}-Hand'][:3, 3], W[f'Bip001-{side}-Forearm'][:3, 3]; a = S.unit(h - fo)
    d = P - h; along = d @ a; rad = np.linalg.norm(d - np.outer(along, a), axis=1); s = (np.abs(along) < 0.5) & (rad < 6)
    return P[np.nonzero(s)[0][P[s, 2].argmax()]] if s.sum() > 8 else None
def texel_feature(P, uv, F, sel, img, pick):
    """The surface point of the texel (of the triangles whose corners are all in sel) whose Lab value pick() chooses:
    img is the base colour (linear RGB) blurred at the feature's scale."""
    f = F[sel[F].all(1)]
    if not len(f): return None
    ry, rx, rf, rb = raster(uv, f, img.shape[0])
    if not len(ry): return None
    return (rb[:, :, None] * P[f[rf]]).sum(1)[pick(lab(img[ry, rx, :3]))]
FEATURE_PX = 12   # blur of the base colour for navel and nipples, texels at 4096 (about 0.4 cm)
def landmarks(P, R, W, labv, holes=None, eve=True, tex=None):
    """navel (darkest point of the belly front within 2 cm of the mid plane between pelvis and Spine1), collarbones,
    knees, elbows, wrists (geometry), nipples (EVE: the reddest point within 4 cm of the breast apex; hers: the centres
    of her two chest holes). labv: Lab of each vertex; tex (uv, triangles, linear base colour): navel and nipples are
    found per texel of the base colour blurred by FEATURE_PX instead, hers by EVE's rule (the reddest point)."""
    L = {}; img = blur(tex[2][..., :3], FEATURE_PX * tex[2].shape[0] / 4096) if tex is not None else None
    s = (R == 'belly front') & (np.abs(P[:, 1]) < 2) & (P[:, 2] > W['Bip001-Pelvis'][2, 3]) & (P[:, 2] < W['Bip001-Spine1'][2, 3])
    if s.any():
        L['navel'] = texel_feature(P, tex[0], tex[1], s, img, lambda c: c[:, 0].argmin()) if tex is not None else P[np.nonzero(s)[0][labv[s, 0].argmin()]]
    for side, sg in (('L', -1), ('R', 1)):
        cl, ua = W[f'Bip001-{side}-Clavicle'][:3, 3], W[f'Bip001-{side}-UpperArm'][:3, 3]; mid = (cl + ua) / 2
        s = (np.abs(P[:, 1] - mid[1]) < 0.5) & (P[:, 0] > cl[0] + 1) & (np.abs(P[:, 2] - mid[2]) < 6)
        if s.any(): L['collarbone ' + side] = P[np.nonzero(s)[0][P[s, 2].argmax()]]
        kn = W[f'Bip001-{side}-Calf'][:3, 3]; s = (np.abs(P[:, 2] - kn[2]) < 1) & (np.sign(P[:, 1]) == sg)
        if s.any(): L['knee ' + side] = P[np.nonzero(s)[0][P[s, 0].argmax()]]
        el = W[f'Bip001-{side}-Forearm'][:3, 3]; s = (np.abs(P[:, 2] - el[2]) < 1) & (np.abs(P[:, 1] - el[1]) < 4)
        if s.any(): L['elbow ' + side] = P[np.nonzero(s)[0][P[s, 0].argmin()]]
        wr = wrist(P, W, side)
        if wr is not None: L['wrist ' + side] = wr
        if eve or tex is not None:   # hers by the same rule when her texture is given (her redness peak lies up to 0.9 cm off her hole centre)
            s = (R == 'chest front') & (np.sign(P[:, 1]) == sg)
            if s.any():
                idx = np.nonzero(s)[0]; apex = P[idx[P[idx, 0].argmax()]]; near = idx[np.linalg.norm(P[idx] - apex, axis=1) < 4]
                if tex is not None:
                    q = np.zeros(len(P), bool); q[near] = True; L['nipple ' + side] = texel_feature(P, tex[0], tex[1], q, img, lambda c: c[:, 1].argmax())
                else: L['nipple ' + side] = P[near[np.argsort(-labv[near, 1])[:15]]].mean(0)
    if not eve and holes is not None and tex is None:
        for c in holes:
            if c[0] > 5 and abs(c[1]) < 14 and W['Bip001-Spine1'][2, 3] < c[2] < W['Bip001-Neck'][2, 3]:
                L['nipple ' + ('L' if c[1] < 0 else 'R')] = c
    return L
class Warp:
    """Smooth move on her surface, exact at the landmarks: a Gaussian (sigma 5 cm) cut to zero at 12 cm, weights solved
    so that each landmark's match moves onto her landmark."""
    def __init__(s, Q, Lk):
        s.Q = np.asarray(Q, float); s.C = np.linalg.solve(s.k(s.Q), np.asarray(Lk, float) - s.Q) if len(s.Q) else np.zeros((0, 3))
    def k(s, X):
        r2 = ((np.asarray(X)[:, None] - s.Q[None]) ** 2).sum(-1); e = np.exp(-CUT * CUT / (2 * SIGMA * SIGMA))
        return np.clip((np.exp(-r2 / (2 * SIGMA * SIGMA)) - e) / (1 - e), 0, None)
    def __call__(s, X): return s.k(X) @ s.C if len(s.Q) else np.zeros((len(X), 3))

# ---- correspondence ----
MIRROR = np.array([1.0, -1.0, 1.0])
NORMAL_STEPS, NORMAL_TOL = 40, 0.05   # steps and the residual (cm) of the match along an extra source's normals
EXTRA_NEAR = 4.0   # cm: her rows' skin this close to an extra source's follows the normals too
def follows_normals(L):
    """Per triangle of her surface: an extra source's skin, or her rows' skin within EXTRA_NEAR cm of it (where the two
    meet they fold, so the closest points pile up on her rows' last edge). Kept on L."""
    if getattr(L, '_follow', None) is None:
        ex = L.frow >= 10; xv = L.P[np.unique(L.F[ex])]; dv = np.full(len(L.P), np.inf)
        for c0 in range(0, len(L.P) if len(xv) else 0, 4000): dv[c0:c0 + 4000] = np.linalg.norm(L.P[c0:c0 + 4000, None] - xv[None], axis=2).min(1)
        L._follow = ex | ((dv[L.F] < EXTRA_NEAR).any(1) & (L.frow >= 0))
    return L._follow
def along_normals(L, X, t, b):
    """For points X whose closest point (t, b) lies on an extra source's skin or near it: the point of her surface whose
    interpolated vertex normal line passes through X. Each step moves the point by the part of X minus it that lies
    across its normal, then puts it back on her surface; a step that does not shrink that part is halved. Kaya's skin is
    coarse: neighbouring triangles fold by 10 degrees at the median, 28 at p90 (V02_F1's landed Kaya). Skin 3 to 4 cm
    off it has its closest points piled on the folds, so her texels stretch into streaks (CH_P_EVE_63's lower back).
    Along the normals the points spread evenly. A point that does not settle within NORMAL_TOL cm keeps its closest
    point."""
    def across(X, t1, b1): q = L.at(t1, b1, L.P); n = S.unit(L.at(t1, b1, L.N)); r = X - q; return q, r - (r * n).sum(1)[:, None] * n
    t1, b1 = t.copy(), b.copy(); q, r = across(X, t1, b1); res = np.linalg.norm(r, axis=1); a = np.ones(len(X))
    for _ in range(NORMAL_STEPS):   # a step that does not lower the residual is halved (normals that turn fast)
        go = np.nonzero(res > NORMAL_TOL / 10)[0]
        if not len(go): break
        d, t2, b2 = L.closest(q[go] + a[go, None] * r[go], L.FN[t1[go]], side=False, maxd=2.0, reach=1)
        q2, r2 = across(X[go], np.maximum(t2, 0), b2); res2 = np.where(np.isfinite(d), np.linalg.norm(r2, axis=1), np.inf); ok = res2 < res[go]
        k = go[ok]; t1[k], b1[k], q[k], r[k], res[k] = t2[ok], b2[ok], q2[ok], r2[ok], res2[ok]; a[go[~ok]] *= 0.5
    bad = res > NORMAL_TOL; t1[bad], b1[bad] = t[bad], b[bad]
    return t1, b1
def correspond(L, X, NX, warp=None, zone=None):
    """Per point: status (1 matched on her surface, 2 by its mirror twin, 0 none), her triangle and barycentric after the
    warp (and the seam zone's move when given). A warp with a pre warp first moves the points in 3D. A match on an extra
    source's skin or near it (follows_normals) follows the vertex normals (along_normals)."""
    X0 = X   # the seam zone is measured on EVE's skin as landed
    if warp is not None and getattr(warp, 'pre', None) is not None: X = X + warp.pre(X)
    d, t, b = L.closest(X, NX); ok = (d < MAXD) & ~L.on_boundary(t, b); st = np.where(ok, 1, 0)
    miss = np.nonzero(~ok)[0]
    if len(miss):
        d2, t2, b2 = L.closest(X[miss] * MIRROR, NX[miss] * MIRROR); ok2 = (d2 < MAXD) & ~L.on_boundary(t2, b2)
        m = miss[ok2]; st[m] = 2; t[m] = t2[ok2]; b[m] = b2[ok2]
    t = np.where(st > 0, t, -1); ex = np.nonzero((st > 0) & follows_normals(L)[np.maximum(t, 0)])[0]
    if len(ex): t[ex], b[ex] = along_normals(L, np.where((st[ex] == 2)[:, None], X[ex] * MIRROR, X[ex]), t[ex], b[ex])
    for f in (warp, zone):   # the warp's move, put back on her surface; then the seam zone's move from there
        if f is None: continue
        has = np.nonzero(st > 0)[0]; Q = L.at(t[has], b[has], L.P); move = f(Q) if f is warp else f.move(X0[has], Q)
        mv = np.nonzero(np.linalg.norm(move, axis=1) > 1e-9)[0]
        if len(mv):
            d3, t3, b3 = L.closest((Q + move)[mv], L.FN[t[has][mv]], side=False)
            k = d3 < MAXD; sel = has[mv][k]; t[sel] = t3[k]; b[sel] = b3[k]
    return st, t, b
def near(L, X, NX):
    """The near rule on one surface, without the mirror: status (1 or 0), triangle (-1 for none) and barycentric."""
    d, t, b = L.closest(X, NX); ok = (d < MAXD) & ~L.on_boundary(t, b); return ok.astype(np.int8), np.where(ok, t, -1), b

# ---- extra sources on her UV layout (geometry only): the anchor on her rows, a foot posed onto EVE's ----
EXTRA_REGIONS = ('belly front', 'belly back', 'thigh')   # the skin an extra source adds to her surface: pelvis and buttocks
EXTRA_DARK = 30.0   # L*: a triangle of an extra source over her paint darker than this (her crotch) does not join her surface
ANCHOR = (1024, 1.5, 6.0)   # her rows' UV raster (texels), sigma and fade-out reach (cm) of the move of the vertices off her rows
FOOT = dict(tip=0.5, ratio=(0.6, 1.7), turned_foot=0.04, turned_toe=0.12, p95=2.0)   # the per-foot check (cm, shares)
def anchor(P, uv, HP, Huv, HF, size=ANCHOR[0], sigma=ANCHOR[1], reach=ANCHOR[2]):
    """A landed source with her UV layout pinned on her rows (HP, Huv, HF): a vertex whose UV falls on her rows' UV takes
    her point at that UV. The others move by the Gaussian mean of those offsets, faded out over reach cm. The moved
    points, the pinned mask and a function that tells which UVs fall on her rows."""
    ty, tx, tf, _ = raster(Huv, HF, size); tri = np.full((size, size), -1, np.int64); tri[ty, tx] = tf
    cell = lambda q: tri[np.clip((q[:, 1] % 1 * size).astype(int), 0, size - 1), np.clip((q[:, 0] % 1 * size).astype(int), 0, size - 1)]
    ti = cell(uv); pin = np.nonzero(ti >= 0)[0]; free = np.nonzero(ti < 0)[0]; mv = np.zeros_like(P)
    if len(pin):
        a, b, c = (Huv[HF[ti[pin], i]] for i in range(3)); q = uv[pin] % 1
        dd = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1]); dd = np.where(np.abs(dd) < 1e-14, 1e-14, dd)
        l1 = ((b[:, 1] - c[:, 1]) * (q[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (q[:, 1] - c[:, 1])) / dd
        l2 = ((c[:, 1] - a[:, 1]) * (q[:, 0] - c[:, 0]) + (a[:, 0] - c[:, 0]) * (q[:, 1] - c[:, 1])) / dd
        f = HF[ti[pin]]; mv[pin] = l1[:, None] * HP[f[:, 0]] + l2[:, None] * HP[f[:, 1]] + (1 - l1 - l2)[:, None] * HP[f[:, 2]] - P[pin]
        for c0 in range(0, len(free), 500):
            fi = free[c0:c0 + 500]; d2 = ((P[fi][:, None] - P[pin][None]) ** 2).sum(-1); w = np.exp(-d2 / (2 * sigma * sigma))
            fade = smooth(1 - np.sqrt(d2.min(1)) / reach); mv[fi] = fade[:, None] * (w @ mv[pin]) / np.maximum(w.sum(1, keepdims=True), 1e-12)
    return P + mv, ti >= 0, lambda q: cell(q) >= 0
def rot(axis, deg):
    """Rotation about a unit axis (degrees)."""
    a = np.radians(deg); K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
def foot_axes(cF, cT):
    """Along the foot (ankle to toe joint), across it (level) and along it level."""
    return S.unit(cT - cF), S.unit(np.cross(cT - cF, [0, 0, 1.0])), S.unit((cT - cF) * [1, 1, 0])
def foot_pose(P, wF, wT, cF, cT, p):
    """P posed by p = (foot flex, toe flex, length, width, yaw): the foot turned about the axis across it at the ankle cF
    and scaled from there along and across, the toes turned about that axis at the toe joint cT, all turned about the
    vertical at the ankle (degrees). Blended by the Foot and Toe0 weights wF and wT: the rest stays."""
    tf, tt, sl, sw, yw = p; ax, lat, _ = foot_axes(cF, cT)
    M = rot(np.array([0, 0, 1.0]), yw) @ rot(lat, tf) @ (np.eye(3) + (sl - 1) * np.outer(ax, ax) + (sw - 1) * np.outer(lat, lat))
    PF = (P - cF) @ M.T + cF; PT = ((P - cT) @ rot(lat, tt).T + cT - cF) @ M.T + cF
    return P * (1 - wF - wT)[:, None] + wF[:, None] * PF + wT[:, None] * PT
def fit_foot(P, wF, wT, cF, cT, X, n=700, seed=7):
    """The pose (foot_pose) that takes P (a source foot's points) onto X (EVE's foot points), by the two-way mean gap
    capped at 4 cm: a grid on foot flex, toe flex and length over n points of each, then on all points a walk on those
    three, a grid on width and yaw and a walk on all five (the gap of n points leaves the yaw 8 degrees loose). Each walk
    takes the best neighbour until none is better, at two step sizes. The pose and the gap as landed and as posed."""
    def cost(p, P=P, wF=wF, wT=wT, X=X):
        V = foot_pose(P, wF, wT, cF, cT, (tuple(p) + (1.0, 0.0))[:5]); D = np.sqrt(np.maximum((V * V).sum(1)[:, None] + (X * X).sum(1)[None] - 2 * V @ X.T, 0))
        return 0.5 * (np.minimum(D.min(1), 4).mean() + np.minimum(D.min(0), 4).mean())
    def best(cands, f=cost): return cands[int(np.argmin([f(c) for c in cands]))]
    rng = np.random.default_rng(seed); ks = rng.permutation(len(P))[:n]; es = rng.permutation(len(X))[:n]
    b = best([(a, t, l) for a in range(-45, 46, 5) for t in range(-80, 81, 5) for l in np.arange(0.75, 1.201, 0.05)],
             lambda p: cost(p, P[ks], wF[ks], wT[ks], X[es]))
    def walk(b, st, k):   # the best of the (2k + 1)^n points around b, again until b stays the best
        for _ in range(50):
            nb = best([b] + [tuple(x + (o - k) * s_ for x, o, s_ in zip(b, off, st)) for off in np.ndindex(*(2 * k + 1,) * len(b))])
            if nb == b: break
            b = nb
        return b
    for st in ((2.0, 2.0, 0.02), (0.5, 0.5, 0.005)): b = walk(b, st, 3)
    b = best([b + (sw, yw) for sw in np.arange(0.8, 1.251, 0.05) for yw in np.arange(-20, 20.1, 2.5)])
    for st in ((1.0, 1.0, 0.01, 0.02, 1.0), (0.5, 0.5, 0.005, 0.01, 0.5)): b = walk(b, st, 1)
    return tuple(float(x) for x in b), cost((0, 0, 1.0)), cost(b)
def vnormals(P, F, ref):
    """Vertex normals of the triangles F, turned the way the normals ref point on most of their vertices."""
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); N = np.zeros_like(P); np.add.at(N, F.ravel(), np.repeat(fn, 3, 0))
    N = S.unit(N); v = np.unique(F); return N if (N[v] * ref[v]).sum() >= 0 else -N
def toe_tips(P, F, cand, cF, lat, rings=4):
    """Toe tips: of the triangles with all corners in cand (corners welded), the vertices farther from the ankle cF than
    every vertex within rings rings of them, ordered across the foot (lat). EVE's and Kaya's feet give 5 each."""
    pid = weld(P); Fk = F[cand[F].all(1)]; nb = collections.defaultdict(set); rep = {}
    for a, b, c in pid[Fk]: nb[a] |= {b, c}; nb[b] |= {a, c}; nb[c] |= {a, b}
    for v in np.unique(Fk): rep.setdefault(pid[v], v)
    far = {w: np.linalg.norm(P[rep[w]] - cF) for w in nb}; out = []
    for w in nb:
        ring, fr = {w}, {w}
        for _ in range(rings): fr = set().union(*(nb[x] for x in fr)) - ring; ring |= fr
        if all(far[w] > far[x] for x in ring if x != w): out.append(rep[w])
    return sorted(out, key=lambda i: P[i] @ lat)
def move_toes(P, isl, kt, et, cT):
    """Each toe island of the posed foot P (isl: island per vertex) moved so its tip kt meets EVE's tip et (points),
    ramped by smoothstep from the island's point nearest the toe joint cT to its tip. A vertex on the spot of a moved one
    (the foot island's side of a toe seam) moves with it, so the seam does not tear."""
    pid = weld(P); mv = np.zeros((pid.max() + 1, 3))
    for k, e in zip(kt, et):
        iv = np.nonzero(isl == isl[k])[0]; dv = np.linalg.norm(P[iv] - cT, axis=1); d0 = dv.min()
        mv[pid[iv]] = smooth((dv - d0) / max(np.linalg.norm(P[k] - cT) - d0, 1e-6))[:, None] * (e - P[k])
    return P + mv[pid]
def wpct(x, q, w):
    """The q-th percentile of x weighted by w."""
    if not len(x): return float('nan')
    o = np.argsort(x); c = np.cumsum(np.asarray(w, float)[o]); return float(np.asarray(x)[o][min(np.searchsorted(c, q / 100 * c[-1]), len(x) - 1)])
def foot_check(K, kt, X, NX, Fe, foot, toe, va, et):
    """The per-foot check (FOOT) of EVE's foot skin (triangles Fe; per vertex: foot and toe flags, area, toe tips et)
    matched on a posed source foot K by the near rule (its toe tips kt): each EVE toe tip on the toe island of the source
    tip of its rank, within FOOT['tip'] cm of it, on 5 islands; per toe island EVE's toe skin on it over its area within
    FOOT['ratio']; turned triangles (corners on one island, their UV turn against the source triangle's) under
    FOOT['turned_foot'] of the foot and FOOT['turned_toe'] of the toes; match p95 under FOOT['p95'] cm. The measures, ok
    and why not."""
    ev = np.unique(Fe); st, t, b = near(K, X[ev], NX[ev]); ok = st > 0; m = ev[ok]
    kis = np.full(len(K.P), -1); kis[K.F.ravel()] = np.repeat(K.island, 3)
    isl = np.full(len(X), -1); isl[m] = K.island[t[ok]]; tv = np.full(len(X), -1); tv[m] = t[ok]; duv = np.zeros((len(X), 2)); duv[m] = K.at(t[ok], b[ok], K.uv)
    d = np.linalg.norm(K.at(t[ok], b[ok], K.P) - X[m], axis=1); why = []
    area = lambda P, F: 0.5 * np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    tips = [dict(own_island=bool(isl[e] == kis[k]), cm=float(np.linalg.norm(X[e] - K.P[k]))) for k, e in zip(kt, et)]
    if len(kt) != 5 or len(et) != 5 or len({kis[k] for k in kt}) != 5: why.append(f'toe tips: EVE {len(et)}, source {len(kt)} on {len({kis[k] for k in kt})} islands')
    elif not all(x['own_island'] and x['cm'] <= FOOT['tip'] for x in tips): why.append('a toe tip off its own island')
    ratio = [float(va[toe & (isl == kis[k])].sum() / max(area(K.P, K.F[K.island == kis[k]]).sum(), 1e-9)) for k in kt]
    if not all(FOOT['ratio'][0] <= r <= FOOT['ratio'][1] for r in ratio): why.append('toe island area ratio')
    Fo = Fe[(isl[Fe] >= 0).all(1) & (isl[Fe] == isl[Fe][:, :1]).all(1)]; ns = NX[Fo].sum(1)
    turn2 = lambda e1, e2, u1, u2: np.sign(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]) * np.sign((np.cross(e1, e2) * ns).sum(1))
    fs = K.F[tv[Fo[:, 0]]]; ar = area(X, Fo)
    sE = turn2(X[Fo[:, 1]] - X[Fo[:, 0]], X[Fo[:, 2]] - X[Fo[:, 0]], duv[Fo[:, 1]] - duv[Fo[:, 0]], duv[Fo[:, 2]] - duv[Fo[:, 0]])
    sK = turn2(K.P[fs[:, 1]] - K.P[fs[:, 0]], K.P[fs[:, 2]] - K.P[fs[:, 0]], K.uv[fs[:, 1]] - K.uv[fs[:, 0]], K.uv[fs[:, 2]] - K.uv[fs[:, 0]])
    turned = {}
    for name, sel in (('foot', foot[Fo].all(1)), ('toe', toe[Fo].all(1))):
        g = sel & (ar > 1e-6); turned[name] = float(ar[g & (sE != sK)].sum() / max(ar[g].sum(), 1e-9))
        if turned[name] >= FOOT[f'turned_{name}']: why.append(f'turned triangles on the {name}')
    p95 = wpct(d, 95, va[m])
    if not p95 < FOOT['p95']: why.append('match p95')
    return dict(tips=tips, ratio=ratio, turned_foot=turned['foot'], turned_toe=turned['toe'], p95=p95,
                matched=float(va[m].sum() / max(va[ev].sum(), 1e-9)), ok=not why, why=why)

# ---- UV rasterization ----
def raster(uv, F, size, chunk=20000, depth=None, wrap=True):
    """Texel centres inside each triangle (UV wrapped per triangle into the square): flat arrays row, col, face,
    barycentric; a texel inside several triangles keeps the first, or with depth (per vertex) the nearest."""
    A = uv[F] * size
    if wrap: A = A - np.floor(A.mean(1, keepdims=True) / size) * size
    x0 = np.ceil(A[..., 0].min(1) - 0.5).astype(np.int64); x1 = np.floor(A[..., 0].max(1) - 0.5).astype(np.int64)
    y0 = np.ceil(A[..., 1].min(1) - 0.5).astype(np.int64); y1 = np.floor(A[..., 1].max(1) - 0.5).astype(np.int64)
    bw, bh = x1 - x0 + 1, y1 - y0 + 1; out = []
    for lo_, hi_ in ((0, 4), (4, 8), (8, 16), (16, 32), (32, 64), (64, 128), (128, 1 << 20)):
        sel = np.nonzero((np.maximum(bw, bh) > lo_) & (np.maximum(bw, bh) <= hi_))[0] if lo_ else np.nonzero((np.maximum(bw, bh) <= hi_) & (bw > 0) & (bh > 0))[0]
        for c0 in range(0, len(sel), max(1, chunk // max(1, hi_ * hi_ // 16))):
            f = sel[c0:c0 + max(1, chunk // max(1, hi_ * hi_ // 16))]
            if not len(f): continue
            side = int(min(max(bw[f].max(), bh[f].max()), hi_ if hi_ < (1 << 20) else max(bw[f].max(), bh[f].max())))
            oy, ox = np.meshgrid(np.arange(side), np.arange(side), indexing='ij'); oy, ox = oy.ravel(), ox.ravel()
            X = (x0[f][:, None] + ox[None]).astype(np.float64) + 0.5; Y = (y0[f][:, None] + oy[None]).astype(np.float64) + 0.5
            a, b, c = A[f, 0][:, None], A[f, 1][:, None], A[f, 2][:, None]
            d = (b[..., 1] - c[..., 1]) * (a[..., 0] - c[..., 0]) + (c[..., 0] - b[..., 0]) * (a[..., 1] - c[..., 1])
            d = np.where(np.abs(d) < 1e-12, np.nan, d)
            l1 = ((b[..., 1] - c[..., 1]) * (X - c[..., 0]) + (c[..., 0] - b[..., 0]) * (Y - c[..., 1])) / d
            l2 = ((c[..., 1] - a[..., 1]) * (X - c[..., 0]) + (a[..., 0] - c[..., 0]) * (Y - c[..., 1])) / d; l3 = 1 - l1 - l2
            ins = (l1 >= -1e-9) & (l2 >= -1e-9) & (l3 >= -1e-9) & (ox[None] < bw[f][:, None]) & (oy[None] < bh[f][:, None])
            if not wrap: ins &= (X >= 0) & (X < size) & (Y >= 0) & (Y < size)
            fi, k = np.nonzero(ins)
            out.append((np.floor(Y[fi, k]).astype(np.int64) % size, np.floor(X[fi, k]).astype(np.int64) % size, f[fi],
                        np.stack([l1[fi, k], l2[fi, k], l3[fi, k]], 1).astype(np.float32)))
    if not out: return np.zeros(0, int), np.zeros(0, int), np.zeros(0, int), np.zeros((0, 3), np.float32)
    ry, rx, rf, rb = (np.concatenate([o[i] for o in out]) for i in range(4))
    if not len(ry): return ry, rx, rf, rb
    key2 = rf if depth is None else (rb * depth[F[rf]]).sum(1)
    o = np.lexsort((key2, ry * size + rx)); ry, rx, rf, rb = ry[o], rx[o], rf[o], rb[o]
    keep = np.r_[True, (ry[1:] * size + rx[1:]) != (ry[:-1] * size + rx[:-1])]
    return ry[keep], rx[keep], rf[keep], rb[keep]

TSTAT = {}
def texel_map(L, V, F, tf, tb, vst, vt, vb, ss, size, fallback):
    """Her UV per texel and the Jacobian of her UV per texel step (zero where the texel took its own match):
    status per texel. V: unit vertices (PL, NL); vst/vt/vb: the vertex results; tf, tb: texel face and barycentric."""
    luv_v = L.at(vt, vb, L.uv); q_v = L.at(vt, vb, L.P)
    c = F[tf]; st_c = vst[c]
    e = np.linalg.norm(V['PL'][F[:, [1, 2, 0]]] - V['PL'][F], axis=2).max(1)
    qd = np.linalg.norm(q_v[F[:, [1, 2, 0]]] - q_v[F], axis=2).max(1)
    ud = np.linalg.norm(luv_v[F[:, [1, 2, 0]]] - luv_v[F], axis=2).max(1)   # a jump across one of her UV seams is far larger
    good_f = (vst[F] > 0).all(1) & (vst[F] == vst[F][:, :1]).all(1) & (qd <= 2 * e + 0.2) & (ud <= L.uvd * qd + 1e-3)
    none_f = (vst[F] == 0).all(1)
    # Jacobian per face: her UV against the unit's UV (per texel step)
    du = V['uv'][F[:, 1:]] - V['uv'][F[:, :1]]; dl = luv_v[F[:, 1:]] - luv_v[F[:, :1]]
    det = du[:, 0, 0] * du[:, 1, 1] - du[:, 0, 1] * du[:, 1, 0]; ok = np.abs(det) > 1e-14; good_f &= ok
    inv = np.zeros((len(F), 2, 2)); dd = np.where(ok, det, 1.0)   # inverse of du (rows: edges, columns: u, v)
    inv[:, 0, 0], inv[:, 0, 1], inv[:, 1, 0], inv[:, 1, 1] = du[:, 1, 1] / dd, -du[:, 0, 1] / dd, -du[:, 1, 0] / dd, du[:, 0, 0] / dd
    J = np.einsum('fjk,fki->fij', inv, dl) / size   # her UV per texel step (dl_k = J du_k, k the two edges)
    gt = good_f[tf]; n = len(tf)
    luv = np.zeros((n, 2)); st = np.zeros(n, np.int8); Jt = np.zeros((n, 2, 2), np.float32)
    luv[gt] = (tb[gt][:, :, None] * luv_v[c[gt]]).sum(1); st[gt] = st_c[gt, 0]; Jt[gt] = J[tf[gt]]
    # corners that agree on the status but jump across one of her UV seams (or fold): the blend of their points on her
    # surface, put back on it near them, gives the texel its side of the seam
    agree_f = (vst[F] > 0).all(1) & (vst[F] == vst[F][:, :1]).all(1) & ~good_f
    pj = np.nonzero(agree_f[tf])[0]
    if len(pj):
        Xq = (tb[pj][:, :, None] * q_v[c[pj]]).sum(1); d, t2, b2 = L.closest(Xq, L.FN[vt[c[pj, 0]]], side=False, maxd=1.0, reach=1)
        h = d < 1.0; st[pj[h]] = st_c[pj[h], 0]; luv[pj[h]] = L.at(t2[h], b2[h], L.uv); agree_t = np.zeros(n, bool); agree_t[pj[h]] = True
    else: agree_t = np.zeros(n, bool)
    rest = np.nonzero(~gt & ~none_f[tf] & ~agree_t)[0]   # mixed corners: the texel's own match; no match anywhere: none
    TSTAT.update(linear=int(gt.sum()), seam=int(agree_t.sum()), own=int(len(rest)), none=int(none_f[tf].sum()))
    if len(rest):
        X = (tb[rest][:, :, None] * V['PL'][c[rest]]).sum(1); NX = S.unit((tb[rest][:, :, None] * V['NL'][c[rest]]).sum(1))
        s2, t2, b2 = fallback(X, NX); st[rest] = s2; h = s2 > 0; luv[rest[h]] = L.at(t2[h], b2[h], L.uv)
    # a texel whose own match falls on her open edge while its corners all have one takes its nearest corner's
    lost = np.nonzero((st == 0) & (vst[c] > 0).all(1))[0]
    if len(lost):
        k = c[lost, tb[lost].argmax(1)]; st[lost] = vst[k]; luv[lost] = luv_v[k]
    TSTAT['nearest_corner'] = int(len(lost))
    return luv, st, Jt, good_f
def sample_ss(im, luv, J, ss, chunk=500000):
    """Mean of ss x ss bilinear samples spread over the texel through J."""
    o = (np.arange(ss) + 0.5) / ss - 0.5; oy, ox = np.meshgrid(o, o, indexing='ij'); off = np.stack([ox.ravel(), oy.ravel()], 1)
    out = np.zeros((len(luv), im.shape[2]), np.float32)
    for c0 in range(0, len(luv), chunk):
        l = luv[c0:c0 + chunk]; j = J[c0:c0 + chunk]; acc = np.zeros((len(l), im.shape[2]), np.float32)
        for d in off: acc += bilinear(im, l + np.einsum('nij,j->ni', j, d))
        out[c0:c0 + chunk] = acc / len(off)
    return out

ISLAND_FADE = 32   # texels at 4096: half width of the cross fade across the posed foot's UV island borders (1.2 cm on EVE's feet)
EDGE_KEEP = 4   # texels: the cross fade fades in from the EVE island's edge (its UV seam keeps the colours both sides read)
def uv_islands(uv, F):
    """The UV island of each triangle (triangles joined where they share a UV corner)."""
    uid = np.unique(np.round(uv / 1e-5).astype(np.int64), axis=0, return_inverse=True)[1].ravel(); return components(len(F), _face_pairs(uid[F]))
ISLAND_REACH = 16   # texels at 2048: a UV off the foot's raster takes the nearest rastered island this near (V02_F1: all within 14.3)
def island_at(K, q, size=2048, reach=ISLAND_REACH):
    """The UV island of surface K at each UV q, by a raster of its UV. A q off its triangles (a texel's UV blended across
    a concave border, a thin triangle no texel centre falls in) takes the island of the nearest rastered texel within
    reach texels; past that -1."""
    ry, rx, rf, _ = raster(K.uv, K.F, size); m = np.full((size, size), -1); m[ry, rx] = K.island[rf]
    q = np.clip((np.asarray(q) % 1 * size).astype(int), 0, size - 1); out = m[q[:, 1], q[:, 0]]; miss = np.nonzero(out < 0)[0]
    d = np.arange(-reach, reach + 1); oy, ox = (a.ravel() for a in np.meshgrid(d, d, indexing='ij')); r2 = oy * oy + ox * ox
    o = np.argsort(r2, kind='stable'); o = o[r2[o] <= reach * reach]; oy, ox = oy[o], ox[o]   # nearest offsets first
    for c0 in range(0, len(miss), 4096):
        k = miss[c0:c0 + 4096]; lab_ = m[(q[k, 1, None] + oy) % size, (q[k, 0, None] + ox) % size]; hit = lab_ >= 0
        out[k] = np.where(hit.any(1), lab_[np.arange(len(k)), hit.argmax(1)], -1)
    return out
def nearest_of(mask, w, inside):
    """For each texel of inside the row and column of the nearest texel of mask (-1 none) and the squared distance (inf
    none), propagated over w rings through inside only: each ring keeps, of its 8 neighbours' nearest, the one nearest
    to it."""
    h, wd = mask.shape; Y, X = np.mgrid[0:h, 0:wd]; NY = np.where(mask, Y, -1); NX = np.where(mask, X, -1)
    D = np.where(mask, 0.0, np.inf).astype(np.float32)
    for _ in range(w):
        for dy, dx in ((-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)):
            t = (slice(max(dy, 0), h + min(dy, 0)), slice(max(dx, 0), wd + min(dx, 0))); f = (slice(max(-dy, 0), h + min(-dy, 0)), slice(max(-dx, 0), wd + min(-dx, 0)))
            cy, cx = NY[f], NX[f]; d = np.where((cy >= 0) & inside[t], (Y[t] - cy) ** 2 + (X[t] - cx) ** 2, np.inf).astype(np.float32); k = d < D[t]
            NY[t] = np.where(k, cy, NY[t]); NX[t] = np.where(k, cx, NX[t]); D[t] = np.where(k, d, D[t])
    return NY, NX, D
def seam_texels(V, F, SZ):
    """Texels (SZ x SZ mask) on the UV seams of a unit's meshes (V: bind places Pb, uv and mesh per vertex; F their
    triangles): the UV edges whose two ends each share their mesh's bind spot with a vertex of another UV."""
    spot = np.unique(np.c_[V['mesh'], np.round(V['Pb'] / 0.001)].astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    pair = np.unique(np.c_[spot, np.round(V['uv'] / 1e-5).astype(np.int64)], axis=0); seam_v = np.bincount(pair[:, 0], minlength=spot.max() + 1)[spot] > 1
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); E = E[seam_v[E].all(1)]; out = np.zeros((SZ, SZ), bool)
    if not len(E): return out
    a, d = V['uv'][E[:, 0]] * SZ, (V['uv'][E[:, 1]] - V['uv'][E[:, 0]]) * SZ; n = np.ceil(np.abs(d).max(1)).astype(int) + 1
    i = np.repeat(np.arange(len(E)), n); t = (np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)) / np.maximum(n[i] - 1, 1)
    q = np.floor(a[i] + t[:, None] * d[i]).astype(np.int64) % SZ; out[q[:, 1], q[:, 0]] = True
    return out
def _blend_region(ty, tx, lab_, seam, w):
    """blend_islands() on the texels of one EVE island or a part of one: per texel the texel it fades with (an index into
    these texels, -1 none) and its weight."""
    n = len(ty); src = np.full(n, -1); a = np.zeros(n, np.float32)
    y0, x0 = ty.min() - w - 1, tx.min() - w - 1; h, wd = ty.max() + w + 2 - y0, tx.max() + w + 2 - x0
    yy, xx = ty - y0, tx - x0; gi = np.full((h, wd), -1); gi[yy, xx] = np.arange(n); gl = np.full((h, wd), -2); gl[yy, xx] = lab_
    sg = np.zeros((h, wd), bool)
    if seam is not None: sg[yy, xx] = seam
    edge = smooth((np.sqrt(nearest_of((gl == -2) | sg, EDGE_KEEP + 1, np.ones((h, wd), bool))[2]) - 1) / EDGE_KEEP)   # 0 on a UV seam
    for i in np.unique(lab_):
        o = np.nonzero(lab_ == i)[0]; foreign = (gl != i) & (gl > -2)
        if not foreign.any(): continue
        NY, NX, D = nearest_of(foreign, w, gl > -2); jy, jx, r = NY[yy[o], xx[o]], NX[yy[o], xx[o]], np.sqrt(D[yy[o], xx[o]])
        ry, rx = 2 * jy - yy[o], 2 * jx - xx[o]   # the mirror image across that texel, else that texel (a ragged border)
        near_ = (jy >= 0) & (r < w); ok = near_ & (ry >= 0) & (ry < h) & (rx >= 0) & (rx < wd); ry, rx = np.where(ok, ry, 0), np.where(ok, rx, 0)
        k = gi[ry, rx]; ok &= (k >= 0) & (gl[ry, rx] != i); k = np.where(ok, k, gi[np.where(near_, jy, 0), np.where(near_, jx, 0)]); ok = near_ & (k >= 0)
        src[o[ok]] = k[ok]; a[o[ok]] = 0.5 * (1 - smooth(r[ok] / w)) * edge[yy[o[ok]], xx[o[ok]]]
    return src, a
def uv_places(V, F):
    """One triangle per place in the UV square (the meshes repeat the same skin): the triangle kept per place and the
    place of each triangle. The first mesh wins a place. In one mesh a mirrored layout gives a left and a right triangle
    one place (CH_P_EVE_47's legs, feet and lower back): the one whose UV keeps EVE's turn (w = 1, the side the texture
    is drawn for) wins, then the lower y. Her skin of that side then shows on both as SB draws them, with no switch
    from one of her legs to the other."""
    r = np.round(V['uv'][F] * 1e6).astype(np.int64); key = np.sort(r[..., 0] * 1000000000 + r[..., 1], 1)
    o = np.lexsort((np.arange(len(F)), V['PL'][F][:, :, 1].mean(1), V['w'][F].sum(1) <= 0, V['mesh'][F[:, 0]]))
    _, fo, io = np.unique(key[o], axis=0, return_index=True, return_inverse=True); inv = np.empty(len(F), np.int64); inv[o] = io.ravel()
    return o[fo], inv
def blend_islands(ty, tx, lab_, eisl, maps, w, seam=None, tile=256):
    """Texels (ty, tx) on one or more EVE UV islands (eisl) that read the islands lab_ of a source: where two source
    islands meet her texels jump (the toe bases of the posed foot), so each map (rows per texel) is cross faded with its
    mirror image across the nearest texel of another source island of the same EVE island, sought through its texels
    (not across a gap between two toes). Where the mirror image is not on another island (a ragged border), with that
    nearest texel. Half and half at the border, faded out over w texels and in from the EVE island's edge and from
    the texels on a mesh's UV seam (seam, per texel) over EDGE_KEEP texels: both sides of a UV seam keep what they read.
    The maps blended. It works by tiles of tile texels with the texels within 2 w + EDGE_KEEP + 2 around them (the
    farthest a texel's fade reads); a tile that sees one source island only is skipped (most of the body)."""
    src = np.full(len(ty), -1); a = np.zeros(len(ty), np.float32); M = 2 * w + EDGE_KEEP + 2
    for e in np.unique(eisl):
        ke = np.nonzero(eisl == e)[0]
        if len(np.unique(lab_[ke])) < 2: continue
        y0, x0 = ty[ke].min(), tx[ke].min(); gi = np.full((ty[ke].max() + 1 - y0, tx[ke].max() + 1 - x0), -1, np.int32); gi[ty[ke] - y0, tx[ke] - x0] = ke
        gl = np.full(gi.shape, -2, np.int32); gl[ty[ke] - y0, tx[ke] - x0] = lab_[ke]   # int32: 64 MB each for the body's 4038 x 3972 island
        for t0 in range(0, gi.shape[0], tile):
            for t1 in range(0, gi.shape[1], tile):
                win = (slice(max(0, t0 - M), t0 + tile + M), slice(max(0, t1 - M), t1 + tile + M)); reg = gl[win]
                if not (gi[t0:t0 + tile, t1:t1 + tile] >= 0).any() or len(np.unique(reg[reg > -2])) < 2: continue
                kr = gi[win]; kr = kr[kr >= 0]; s_, a_ = _blend_region(ty[kr], tx[kr], lab_[kr], None if seam is None else seam[kr], w)
                yk, xk = ty[kr] - y0, tx[kr] - x0; core = (yk >= t0) & (yk < t0 + tile) & (xk >= t1) & (xk < t1 + tile) & (s_ >= 0)
                src[kr[core]] = kr[s_[core]]; a[kr[core]] = a_[core]
    m = np.nonzero(src >= 0)[0]; out = []
    for M_ in maps: M2 = M_.copy(); M2[m] = (1 - a[m, None]) * M_[m] + a[m, None] * M_[src[m]]; out.append(M2)
    return out

# ---- the band ring and the seam zone of a group ----
class Zone:
    """Within ZONE cm of the band's lower ring: the move of a match (offset at the point's angle times w) and the turn
    of the shading normal (rotation vector at the angle times w)."""
    def __init__(s, ring, off, rot):
        s.ring = ring; s.F = NF.frame(ring); th = np.array([NF.angle(s.F, p) for p in ring]); o = np.argsort(th)
        s.th = np.r_[th[o][-1] - 2 * np.pi, th[o], th[o][0] + 2 * np.pi]; s.off = np.r_[off[o][-1:], off[o], off[o][:1]]
        s.rot = np.r_[rot[o][-1:], rot[o], rot[o][:1]]; s.c = ring.mean(0); s.r = np.linalg.norm(ring - s.c, axis=1).max() + ZONE + 1
    def w(s, X):
        out = np.zeros(len(X)); near = np.nonzero(np.linalg.norm(X - s.c, axis=1) < s.r)[0]
        for c0 in range(0, len(near), 20000):
            k = near[c0:c0 + 20000]; out[k] = 1 - smooth(NF.seg_dist(X[k], s.ring) / ZONE)
        return out
    def at(s, X, vals):
        c, n, e1, e2 = s.F; d = X - c; th = np.arctan2(d @ e2, d @ e1)
        return np.stack([np.interp(th, s.th, vals[:, i]) for i in range(vals.shape[1])], 1)
    def move(s, X, Q): return s.w(X)[:, None] * s.at(X, s.off)
    def turn(s, X): return s.w(X)[:, None] * s.at(X, s.rot)

def band_ring(fbx, slot):
    """The lower ring of a band FBX (UE axes): spot positions in loop order and per spot the band vertices."""
    m = S.fbx_mesh(fbx, slot); lp, wid, Q = NF.loops(m['P'], m['tris']); bot = min(lp, key=lambda l: Q[l][:, 2].mean())
    return m, Q[bot], [np.nonzero(wid == w)[0] for w in bot]
def body_spot(body, uv, near):
    """Her body vertex (glb, skin slot) with this UV nearest the band vertex it was cut from: its position."""
    k = np.nonzero(np.abs(body['uv'] - uv).max(1) < 1e-5)[0]
    if not len(k): raise ValueError(f'no body vertex with UV {uv}')
    return body['P'][k[np.linalg.norm(body['P'][k] - near, axis=1).argmin()]]

# ---- json of eve-extract (MIs, masters, textures) ----
class Pak:
    def __init__(s, dirs, export):
        s.obj = {}; s.export = export
        for d in dirs:
            for f in sorted(glob.glob(os.path.join(d, '**', '*.json'), recursive=True)):
                try: js = json.load(open(f, encoding='utf-8'))
                except (ValueError, UnicodeDecodeError): continue
                for o in js if isinstance(js, list) else []:
                    if isinstance(o, dict) and o.get('Package') and o.get('Type'):
                        s.obj.setdefault(o['Package'].lower(), {}).setdefault(o['Type'], o)
    def get(s, path, typ=None):
        d = s.obj.get(path.split('.')[0].lower(), {})
        if typ: return d.get(typ)
        for t in ('MaterialInstanceConstant', 'Material', 'Texture2D'):
            if t in d: return d[t]
        return None
    def png(s, path):
        """The exported PNG of a game texture path: the first export root that holds it."""
        p = path.split('.')[0]; rel = ('SB/Content/' + p[6:]) if p.startswith('/Game/') else ('Engine/Content/' + p[8:])
        roots = [s.export] if isinstance(s.export, str) else s.export
        for r in roots:
            if os.path.exists(os.path.join(r, rel + '.png')): return os.path.join(r, rel + '.png')
        raise ValueError(f'no exported PNG of {path}')
    def chain(s, path):
        """The MI and its parents, child first, then the master."""
        out = []; p = path
        while p:
            o = s.get(p)
            if o is None: raise ValueError(f'no json for {p}')
            out.append(o); par = (o.get('Properties') or {}).get('Parent')
            p = par['ObjectPath'].rsplit('.', 1)[0] if par and o['Type'] != 'Material' else None
        if out[-1]['Type'] != 'Material': raise ValueError(f'{path}: the chain ends at {out[-1]["Package"]}, not a material')
        return out
    @staticmethod
    def values(o):
        P = o.get('Properties') or {}; v = {}
        for k, kind in (('ScalarParameterValues', 'S'), ('VectorParameterValues', 'V'), ('TextureParameterValues', 'T')):
            for x in P.get(k) or []:
                info = x['ParameterInfo']; val = x['ParameterValue']
                if kind == 'V': val = [val['R'], val['G'], val['B'], val['A']]
                elif kind == 'T': val = val['ObjectPath'].rsplit('.', 1)[0] if val else None
                v[info['Name']] = (kind, val, info['Association'].split('::')[-1], info.get('Index', -1))
        return v
    @staticmethod
    def master_params(o):
        p = o['Properties']['CachedExpressionData']['Parameters']; out = {}
        for key, kind, vk in (('RuntimeEntries', 'S', 'ScalarValues'), ('RuntimeEntries[1]', 'V', 'VectorValues'), ('RuntimeEntries[2]', 'T', 'TextureValues')):
            for info, val in zip(p.get(key, {}).get('ParameterInfos', []), p.get(vk) or []):   # a layered master (MA_CH_M_NA_53_Costume) lists textures only
                if isinstance(val, dict) and 'ObjectPath' in val: val = val['ObjectPath'].rsplit('.', 1)[0]
                elif isinstance(val, dict) and 'R' in val: val = [val['R'], val['G'], val['B'], val['A']]
                out[info['Name']] = (kind, val)
        return out
    def resolved(s, path):
        """Parameter values the MI chain sets (child first wins) and the master's runtime list."""
        ch = s.chain(path); v = {}
        for o in ch[:-1]:
            for k, x in s.values(o).items(): v.setdefault(k, x)
        return v, s.master_params(ch[-1]), ch
    def texinfo(s, path):
        o = s.get(path, 'Texture2D')
        if o is None: raise ValueError(f'no texture json for {path}')
        p = o.get('Properties') or {}
        return dict(size=[o.get('SizeX'), o.get('SizeY')], format=o.get('PixelFormat'), mips=len(o.get('Mips', [])),
                    srgb=bool(p.get('SRGB', True)), compression=str(p.get('CompressionSettings', 'TextureCompressionSettings::TC_Default')).split('::')[-1],
                    lod_group=str(p.get('LODGroup', 'TextureGroup::TEXTUREGROUP_World')).split('::')[-1], lod_bias=int(p.get('LODBias', 0)))

def shading(N, T, w, uv, im):
    return S.shading(N, T, w, uv, im)
def frame_inv(N, T, w):
    """Inverse of the tangent frame [T, w N x T, N] (columns), as Unreal builds it from the interpolated vectors."""
    M = np.stack([T, w[:, None] * np.cross(N, T), N], 2); return np.linalg.inv(M), M
def encode_n(t): return np.clip(np.c_[t[:, :2] * 0.5 + 0.5, t[:, 2:3] * 0.5 + 0.5], 0, 1)

def pin(img, uv, target, space='linear', passes=32):
    """Moves the 2 x 2 texels around each UV by the least amount that makes their bilinear sample (as the GPU reads
    it: decoded from sRGB first for space 'srgb') equal the target, in its first target.shape[1] channels. Several
    targets within 0.75 texel (the suits' copies of one ring vertex) take their mean. One UV after the other (texels two UVs share), passes
    times; a texel clipped at 0 or 1 leaves the rest to the next pass."""
    if not len(uv): return img, 0.0
    h, w = img.shape[:2]; px = np.asarray(uv) * [w, h]   # UVs within 0.75 texel (the suits' copies of one ring vertex) are one: their mean target
    inv = components(len(px), [(i, j) for i in range(len(px)) for j in np.nonzero(np.abs(px[i + 1:] - px[i]).max(1) < 0.75)[0] + i + 1])
    _, first, inv = np.unique(inv, return_index=True, return_inverse=True); inv = inv.ravel(); cnt = np.bincount(inv)
    target = np.stack([np.bincount(inv, target[:, c]) / cnt for c in range(target.shape[1])], 1); uv = np.asarray(uv)[first]
    C = target.shape[1]; x = (uv[:, 0] % 1.0) * w - 0.5; y = (uv[:, 1] % 1.0) * h - 0.5
    x0 = np.floor(x).astype(np.int64); y0 = np.floor(y).astype(np.int64); fx = x - x0; fy = y - y0
    ys = np.stack([y0, y0, y0 + 1, y0 + 1], 1) % h; xs = np.stack([x0, x0 + 1, x0, x0 + 1], 1) % w
    a = np.stack([(1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy], 1)
    dec = (lambda v: lin(v)) if space == 'srgb' else (lambda v: v); enc = (lambda v: srgb(v)) if space == 'srgb' else (lambda v: np.clip(v, 0, 1))
    for _ in range(passes):
        for i in range(len(uv)):
            cur = dec(img[ys[i], xs[i], :C]); r = target[i] - (a[i][:, None] * cur).sum(0)
            img[ys[i], xs[i], :C] = enc(cur + a[i][:, None] * r[None] / (a[i] * a[i]).sum())
    left = np.abs((a[..., None] * dec(img[ys, xs, :C])).sum(1) - target).max()
    return img, float(left)
def pin_owned(owner, SZ, F, PL, uv, X, reach=2.0):
    """Per UV (of a point X): the 2 x 2 texels a pin there moves belong to triangles within reach cm of X (owner: the
    triangle of each texel, -1 for none) or to none (a ring vertex on its island's border: its texels are the
    dilation). Two meshes laid out differently on one texture fail it."""
    x0 = np.floor((uv % 1.0) * SZ - 0.5).astype(np.int64); near = np.ones(len(uv), bool)
    for dy in (0, 1):
        for dx in (0, 1):
            fo = owner[((x0[:, 1] + dy) % SZ) * SZ + (x0[:, 0] + dx) % SZ]
            near &= (fo < 0) | (np.linalg.norm(PL[F[np.maximum(fo, 0)]].mean(1) - X, axis=1) < reach)
    return near
def close(m, r):
    """Binary closing of the (SZ, SZ) mask m by a square of 2r + 1 texels, wrapped: gaps narrower than that inside it fill."""
    def grow(x, op):
        for ax in (0, 1):
            y = x.copy()
            for k in range(1, r + 1): y = op(op(y, np.roll(x, k, ax)), np.roll(x, -k, ax))
            x = y
        return x
    return grow(grow(m, np.logical_or), np.logical_and)
def layout_counts(a, b):
    """b's vertices at a's spots (bind place within 0.01 cm) and how many of them carry a's UV0 (within 0.001), as the
    census tells UV layouts apart."""
    ka = {}
    for i, k in enumerate(map(tuple, np.round(a['P'] / 0.01).astype(np.int64))): ka.setdefault(k, []).append(i)
    hit = same = 0
    for j, k in enumerate(map(tuple, np.round(b['P'] / 0.01).astype(np.int64))):
        if k in ka: hit += 1; same += bool((np.abs(a['uv'][ka[k]] - b['uv'][j]).max(1) < 1e-3).any())
    return hit, same
def same_layout(a, b, share=0.9):
    """True when b's vertices at a's spots carry a's UV0 on share of them or more: EVE's plain skin tones of one layout
    (V02_F1, V02_F2) share it."""
    hit, same = layout_counts(a, b); return hit > 0 and same >= share * hit
def best_plain(el, cands, k=200000):
    """Index of the plain skin among cands (Lab per texel, as el) that the most texels of el match within dE2000 4, on a
    sample of k texels, and the share of each: a suit painted over EVE's other tone (V02_F2) is compared with that tone."""
    i = np.random.default_rng(0).permutation(len(el))[:k]; share = [float((de2000(el[i], c[i]) < 4).mean()) for c in cands]
    return int(np.argmax(share)), share
def paint_alpha(el, pl, ok, ty, tx, SZ, plu=None, stats=None):
    """Share of suit paint per texel (Lab of the suit's texel and of the plain skin there): their difference less its
    smooth part (a Gaussian of TONE_PX texels at 4096 over the texels without paint and within the ramp's top, dE2000 6,
    of the plain skin, three passes), as a dE2000 ramp of 4 to 6, snapped to 0 and 1 within 0.02. So paint of any width
    (white legwear, a sheer stocking) stays out of the smooth part. Gaps of
    skin up to CLOSE_PX texels at 4096 inside paint (a stocking's weave) are paint. plu: the plain texel at each texel's
    own UV. A texel with no plain skin in 3D (ok false) takes it where it agrees with the 3D one (dE2000 under 3) on 80 %
    of the texels around (a Gaussian of 4 TONE_PX): the layouts are the same there. Texels left without plain skin stay skin."""
    n = len(el); alpha = np.zeros(n, np.float32); img = np.zeros((SZ, SZ, 3), np.float32); msk = np.zeros((SZ, SZ), bool)
    sig = TONE_PX * SZ / 4096; raw = np.zeros(n, np.float32)
    if plu is not None and (~ok).any():
        agree = np.zeros(n, np.float32)
        for c0 in range(0, n, 1000000): agree[c0:c0 + 1000000] = de2000(plu[c0:c0 + 1000000], pl[c0:c0 + 1000000]) < 3
        img[ty[ok], tx[ok], 0] = agree[ok]; msk[ty[ok], tx[ok]] = True
        use = ~ok & (blur(img[..., :1], 4 * sig, msk)[ty, tx, 0] >= 0.8); pl = np.where(use[:, None], plu, pl); ok = ok | use
        if stats is not None: stats['same_uv'] = int(use.sum())
    if stats is not None: stats['no_plain'] = int((~ok).sum())
    for c0 in range(0, n, 1000000): raw[c0:c0 + 1000000] = de2000(el[c0:c0 + 1000000], pl[c0:c0 + 1000000])
    keep = ok & (raw < PAINT[1])   # paint of any width (a black suit area, white legwear wider than the blur) stays out of the tone field
    r = max(1, int(round(CLOSE_PX * SZ / 4096))); grid = np.zeros((SZ, SZ), bool)
    for _ in range(3):
        img[:] = 0; msk[:] = False; img[ty[keep], tx[keep]] = (el - pl)[keep]; msk[ty[keep], tx[keep]] = True
        tone = blur(img, sig, msk)[ty, tx]; dE = np.zeros(n, np.float32)
        for c0 in range(0, n, 1000000): dE[c0:c0 + 1000000] = de2000(el[c0:c0 + 1000000], pl[c0:c0 + 1000000] + tone[c0:c0 + 1000000])
        alpha = np.where(ok, smooth((dE - PAINT[0]) / (PAINT[1] - PAINT[0])), 0.0).astype(np.float32)
        grid[:] = False; grid[ty, tx] = alpha >= 0.5; alpha = np.where(close(grid, r)[ty, tx], 1.0, alpha).astype(np.float32)
        keep = ok & (alpha < 0.5) & (raw < PAINT[1])   # never a texel that reads as skin only once the field is taken out: it would grow into the paint
    return np.where(alpha > 0.98, 1.0, np.where(alpha < 0.02, 0.0, alpha)).astype(np.float32)   # no skin left in dark paint

# ---- painted skin in cloth textures (lane c2 of phase C, her decisions 5 to 9) ----
# near: cm to CH_P_EVE_63's V02 skin (the census's reach); raw: the seeds' dE2000 bound as stored; grid: texels of the
# growth; step: dE2000 between two neighbours the growth crosses; hue (degrees) and chroma (share of the seeds' median):
# its gate; hold: share of the grown skin an MI's own mask must hold to be used; tone_px: Gaussian of the tone field,
# texels at 4096; clamp: its bounds
CLOTH = dict(near=3.0, raw=10.0, grid=1024, step=2.0, hue=20.0, chroma=0.5, hold=0.95, tone_px=8, clamp=(0.25, 4.0))
def grow_skin(L, seed, on, step=CLOTH['step'], hue=CLOTH['hue'], chroma=CLOTH['chroma']):
    """Cloth skin painted in a tone drifted away from EVE's plain skin (a stocking's darker base, redder skin for a cloth
    shader): from the seed texels through 4-neighbours whose colours differ by dE2000 under step, on texels of on whose
    hue lies within hue degrees of the seeds' median and whose chroma is at least chroma times theirs (grey, black and
    white cloth stay out). L: Lab per texel (G, G, 3). The grown mask and the number of steps it took."""
    sd = seed & on
    if not sd.any(): return sd, 0
    C = np.hypot(L[..., 1], L[..., 2]); H = np.degrees(np.arctan2(L[..., 2], L[..., 1]))
    gate = on & (np.abs((H - np.median(H[sd]) + 180) % 360 - 180) < hue) & (C >= chroma * np.median(C[sd]))
    er = np.zeros(gate.shape, bool); ed = np.zeros(gate.shape, bool)   # the edge from (y, x) to its right and its lower neighbour
    er[:, :-1] = (de2000(L[:, :-1].reshape(-1, 3), L[:, 1:].reshape(-1, 3)).reshape(er[:, :-1].shape) < step) & gate[:, :-1] & gate[:, 1:]
    ed[:-1] = (de2000(L[:-1].reshape(-1, 3), L[1:].reshape(-1, 3)).reshape(ed[:-1].shape) < step) & gate[:-1] & gate[1:]
    g = sd & gate; it = 0
    while True:
        n = g.copy(); n[:, 1:] |= g[:, :-1] & er[:, :-1]; n[:, :-1] |= g[:, 1:] & er[:, :-1]; n[1:] |= g[:-1] & ed[:-1]; n[:-1] |= g[1:] & ed[:-1]; it += 1
        if (n == g).all(): return g, it
        g = n
def pick_mask(grown, own, cm2, hold=CLOTH['hold']):
    """An MI's own skin mask (its SSP, shading model or layer mask) serves when it holds hold or more of the grown colour
    mask on its slots (by area): it draws the edges as the costume's shader does and reaches skin no colour seed found
    (Raven's arms). The share it holds."""
    g = cm2[grown].sum(); share = float(cm2[grown & own].sum() / g) if g > 0 else 0.0
    return share >= hold, share
def tone_field(cloth, plain, ty, tx, SZ, px=CLOTH['tone_px'], clamp=CLOTH['clamp']):
    """Her decision 6: cloth skin keeps the tone offset it has on EVE. T = blur(cloth) / blur(EVE plain at the match),
    linear RGB per channel, a Gaussian of px texels at 4096 over the masked texels (ty, tx), clamped. The weight of the
    change: 1 - smoothstep((dE2000(cloth, plain x T) - 4) / 2), phase B's paint ramp on the tone-corrected difference, so
    print edges and the anti-aliased fringe keep the cloth. Two passes: the second field reads only the texels the first
    weighs as skin (a dark print inside the mask would pull the skin beside it off its tone and leave it EVE's). T and
    the weight per texel."""
    sig = px * SZ / 4096; img = np.zeros((SZ, SZ, 3), np.float32)
    def field(keep):
        mk = np.zeros((SZ, SZ), bool); mk[ty[keep], tx[keep]] = True; img[:] = 0; img[ty[keep], tx[keep]] = cloth[keep]; bc = blur(img, sig, mk)[ty, tx]
        img[:] = 0; img[ty[keep], tx[keep]] = plain[keep]; bp = blur(img, sig, mk)[ty, tx]; reach = blur(mk.astype(np.float32)[..., None], sig)[ty, tx, 0]
        T = np.clip(bc / np.maximum(bp, 1e-6), *clamp).astype(np.float32); dE = np.zeros(len(ty), np.float32)
        for c0 in range(0, len(ty), 1000000): dE[c0:c0 + 1000000] = de2000(lab(cloth[c0:c0 + 1000000]), lab(plain[c0:c0 + 1000000] * T[c0:c0 + 1000000]))
        return T, (1 - smooth((dE - PAINT[0]) / (PAINT[1] - PAINT[0]))).astype(np.float32), reach > 1e-3
    T1, w1, _ = field(np.ones(len(ty), bool)); T2, w2, got = field(w1 >= 0.5)
    return np.where(got[:, None], T2, T1), np.where(got, w2, w1)
def cloth_params(pak, path, texture):
    """The parameters through which a cloth MI reads a base colour texture, by exact ParameterInfo (name, association,
    index): those its chain sets to it (child first), else the master's global texture parameters whose default it is
    (MI_CH_EVE_01_UV01 sets none). Also whether the chain overrides the subsurface profile (01_Body_Layered,
    06_Stocking)."""
    ch = pak.chain(path); seen, out = set(), []
    for o in ch[:-1]:
        for x in (o.get('Properties') or {}).get('TextureParameterValues') or []:
            i = x['ParameterInfo']; k = (i['Name'], i['Association'].split('::')[-1], i.get('Index', -1)); v = x.get('ParameterValue')
            if k in seen: continue
            seen.add(k)
            if v and v['ObjectPath'].rsplit('.', 1)[0] == texture: out.append(k)
    if not out:
        p = ch[-1]['Properties']['CachedExpressionData']['Parameters']
        for info, val in zip(p.get('RuntimeEntries[2]', {}).get('ParameterInfos', []), p.get('TextureValues') or []):
            k = (info['Name'], str(info.get('Association', 'GlobalParameter')).split('::')[-1], info.get('Index', -1))
            if k[1] == 'GlobalParameter' and k not in seen and isinstance(val, dict) and val.get('ObjectPath', '').rsplit('.', 1)[0] == texture: out.append(k)
    return out, any((o.get('Properties') or {}).get('bOverrideSubsurfaceProfile') for o in ch[:-1])

# ---- the bake ----
def decode(im, srgb_flag):
    """What the material reads: RGB through the sRGB curve when the texture is sRGB, A as stored."""
    out = im.copy()
    if srgb_flag: out[..., :3] = lin(im[..., :3])
    return out
def mi_name(path): return path.rsplit('/', 1)[1]
def objpath(path): return path + '.' + mi_name(path)
def game_path(f):
    """Object path (/Game/...Pkg.Obj) of a file exported under SB/Content, None elsewhere: a suit mesh's Lua key."""
    f = f.replace(os.sep, '/'); i = f.find('/SB/Content/')
    if i < 0: return None
    p = '/Game/' + f[i + 12:].rsplit('.', 1)[0]; return p + '.' + p.rsplit('/', 1)[1]
class Bake:
    def __init__(s, plan, out, fill='eve', ss=4):
        s.plan, s.out, s.fill, s.ss = plan, out, fill, ss; os.makedirs(out, exist_ok=True)
        s.pak = Pak(plan['json'], plan['export']); s.fails = []; s.cache = {}; s.man = dict(mics={}, textures={}, skipped=[], lua={}, groups={}, units={}, doubtful=[])
        t0 = time.time(); s._lily(); s._landmarks(); s._extra(); s._groups(); s._wsign(); s._eveface(); _IM.clear(); log(f'setup {time.time() - t0:.0f} s')
    def fail(s, msg): log('FAIL', msg); s.fails.append(msg)

    def _lily(s):
        lp = s.plan['lily']; slots = {x.lower() for x in lp['slots']}
        s.bodies = [glb_slots(p, slots) for p in lp['bodies']]; s.WL = s.bodies[0]['W']
        for b in s.bodies[1:]:
            d = max(np.abs(b['W'][n][:3, 3] - s.WL[n][:3, 3]).max() for n in b['W'] if n in s.WL)
            if d > 0.001: s.fail(f'{b["path"]}: joints {d:.4f} cm off the first body\'s')
        P, N, uv, F, R, seen, off, rw = [], [], [], [], [], set(), 0, []
        for b in s.bodies:
            kp = np.round(b['P'] / 0.001).astype(np.int64); keep = []
            for i, f in enumerate(b['F']):
                k = tuple(sorted(map(tuple, kp[f])))
                if k not in seen: seen.add(k); keep.append(i)
            P.append(b['P']); N.append(b['N']); uv.append(b['uv']); F.append(b['F'][keep] + off); off += len(b['P']); rw.append(np.full(len(keep), len(rw)))
            R.append(regions(b['P'], b['names'], b['w'], b['W']))
        s.L = Surface(np.concatenate(P), np.concatenate(N), np.concatenate(uv), np.concatenate(F), holes=HOLE_CM, rows=np.concatenate(rw))
        R = np.concatenate(R); n0 = len(R)
        if len(s.L.P) > n0: R = np.r_[R, R[[np.linalg.norm(s.L.P[:n0] - p, axis=1).argmin() for p in s.L.P[n0:]]]]
        s.LR = R
        log(f'her skin: {len(s.bodies)} rows, {s.L.nF0} triangles, {s.L.patched} holes closed ({len(s.L.F) - s.L.nF0} triangles), '
            f'{int(s.L.BE.sum())} open edges, {len(np.unique(s.L.island))} UV islands')
        s.dx_base = lin(image(lp['base'])[..., :3]); s.dx_orss = decode(image(lp['orss']), lp['orss_srgb'])

    def _landmarks(s):
        L = s.L; labl = lab(bilinear(blur(s.dx_base, 2.0), L.uv))
        LL = landmarks(L.P, s.LR, s.WL, labl, holes=L.hole_centres, eve=False, tex=(L.uv, L.F, s.dx_base))
        for k in ('nipple L', 'nipple R'):
            if LL.get(k) is not None and len(L.hole_centres):
                log(f'her {k}: the reddest point lies {np.linalg.norm(L.hole_centres - LL[k], axis=1).min():.2f} cm from her nearest closed hole\'s centre')
        er = s.plan['eve_ref']; m = glb_slots(er['glb'], {er['slot'].lower()}); PL, NL, TL, Wl = land(m, s.WL)
        R = regions(PL, m['names'], m['w'], Wl); eb = lin(image(er['base'])[..., :3]); labe = lab(bilinear(blur(eb, 2.0), m['uv']))
        EL = landmarks(PL, R, Wl, labe, eve=True, tex=(m['uv'], m['F'], eb)); keys = sorted(k for k in set(LL) & set(EL) if LL[k] is not None and EL[k] is not None)
        log('landmarks hers:', ', '.join(f'{k} {np.round(LL[k], 2).tolist()}' for k in sorted(LL) if LL[k] is not None))
        log('landmarks EVE (landed):', ', '.join(f'{k} {np.round(EL[k], 2).tolist()}' for k in sorted(EL) if EL[k] is not None))
        X = np.array([EL[k] for k in keys]); NX = np.array([NL[np.linalg.norm(PL - EL[k], axis=1).argmin()] for k in keys])
        pre = Warp(X, np.array([LL[k] for k in keys]))   # EVE's skin moved by the landmarks in 3D first: a breast that stands
        st, t, b = correspond(L, X + pre(X), NX); use = st == 1   # out farther than hers then does not fold onto her nipple
        for k, u in zip(keys, use):
            if not u: log(f'landmark {k}: EVE\'s has no direct match on her skin, left out')
        keys = [k for k, u in zip(keys, use) if u]; X, NX = X[use], NX[use]; pre = Warp(X, np.array([LL[k] for k in keys]))
        st, t, b = correspond(L, X + pre(X), NX); Q = L.at(t, b, L.P)
        s.warp = Warp(Q, np.array([LL[k] for k in keys])); s.warp.pre = pre; s.lm = dict(keys=keys, X=X, NX=NX, her=np.array([LL[k] for k in keys]))
        st2, t2, b2 = correspond(L, X, NX, s.warp); res = np.linalg.norm(L.at(t2, b2, L.P) - s.lm['her'], axis=1)
        for k, x0, q0, r in zip(keys, X, Q, res):
            log(f'landmark {k}: EVE\'s {np.linalg.norm(x0 - LL[k]):.2f} cm from hers, its match after the 3D move {np.linalg.norm(q0 - LL[k]):.4f} cm, '
                f'after the warp on her skin {r:.4f} cm')
        if (res > LIM['landmark']).any(): s.fail(f'landmarks off after the warp: {res.max():.4f} cm')
        s.eref = dict(m=m, PL=PL, NL=NL, R=R, EL=EL, labe=labe)

    def _extra(s):
        """The plan's extra sources (lily.extra: glb and slot of meshes on her UV layout, geometry only, none of their
        textures is read), after the landmarks: each landed on her joints and anchored on her rows. Its triangles off her
        rows' UV in EXTRA_REGIONS (pelvis and buttocks) join her surface, except those over her dark crotch paint (any
        texel of her base colour under L* EXTRA_DARK). Her rows' hole fans stay; a gap the extra skin leaves gets none
        (a fan over the left-out crotch would read its paint). One with feet keeps them for feet()."""
        s.foot = None; ex = s.plan['lily'].get('extra') or []
        if not ex: return
        L0 = s.L; HP, Huv, HF = L0.P, L0.uv, L0.F[:L0.nF0]; fans = L0.F[L0.nF0:]
        P, N, uv, F, R = [L0.P], [L0.N], [L0.uv], [HF], [L0.frow[:L0.nF0]]; off = len(L0.P)
        for i, e in enumerate(ex):
            m = glb_slots(e['glb'], {e['slot'].lower()})
            if m is None: s.fail(f'{e["glb"]}: no slot {e["slot"]}'); continue
            PL, NL, _, Wl = land(m, s.WL); PA, pin, on_rows = anchor(PL, m['uv'], HP, Huv, HF)
            f = m['F'][~on_rows(m['uv'][m['F']].mean(1)) & np.isin(regions(PA, m['names'], m['w'], Wl)[m['F']], EXTRA_REGIONS).all(1)]
            ty, tx, tf, _ = raster(m['uv'], f, s.dx_base.shape[0]); dark = np.zeros(len(f), bool); dark[tf[lab(s.dx_base[ty, tx])[:, 0] < EXTRA_DARK]] = True
            f = f[~dark]
            v, inv = np.unique(f, return_inverse=True); P.append(PA[v]); N.append(NL[v]); uv.append(m['uv'][v])
            F.append(inv.reshape(-1, 3) + off); R.append(np.full(len(f), 10 + i)); off += len(v)
            ar = 0.5 * np.linalg.norm(np.cross(PA[f[:, 1]] - PA[f[:, 0]], PA[f[:, 2]] - PA[f[:, 0]]), axis=1).sum()
            log(f'extra source {mi_name(e["glb"])[:-4]} {e["slot"]}: {int(pin.sum())} of {len(PL)} vertices pinned on her rows '
                f'(offset p50 {np.median(np.linalg.norm(PA - PL, axis=1)[pin]):.2f} cm), {len(f)} triangles off her rows join her surface '
                f'({ar:.0f} cm2; {int(dark.sum())} more lie on her paint under L* {EXTRA_DARK:.0f}, left out)' + ('; its feet serve the foot pose' if e.get('feet') else ''))
            if e.get('feet'): s.foot = dict(P=PA, N=NL, uv=m['uv'], F=m['F'], names=m['names'], w=m['w'])
        s.L = Surface(*map(np.concatenate, (P, N, uv, F + [fans])), rows=np.concatenate(R + [np.full(len(fans), -1)]))
        s.L.nF0 -= len(fans); s.L.patched, s.L.hole_centres = L0.patched, L0.hole_centres   # the fans last, as Surface puts them
        log(f'her skin with the extra sources: {s.L.nF0} triangles, {s.L.patched} holes closed, {int(s.L.BE.sum())} open edges, '
            f'{len(np.unique(s.L.island))} UV islands')

    def _groups(s):
        s.G = {}; L = s.L; fams = {}
        for gname, G in s.plan['groups'].items():
            mi = s.pak.get(G['mi'], 'MaterialInstanceConstant')
            if mi is None: s.fail(f'{gname}: no json for {G["mi"]}'); continue
            vals = Pak.values(mi); P = mi.get('Properties') or {}; tex = {k: vals[k][1] for k in TEXPARAMS if k in vals}
            ti = {k: s.pak.texinfo(v) for k, v in tex.items()}
            if G['mi'] not in fams:   # the groups of one family share its maps (the normal map only serves the targets)
                fams[G['mi']] = dict(base=lin(image(s.pak.png(tex['BaseColor']))[..., :3]), orss=decode(image(s.pak.png(tex['ORSS Mask'])), ti['ORSS Mask']['srgb']),
                                     nce=decode(image(s.pak.png(tex['NC_E Mask'])), ti['NC_E Mask']['srgb']) if 'NC_E Mask' in tex else None)
            fam = dict(fams[G['mi']], normal=image(s.pak.png(tex['BaseNormal'])))
            slot = G['slot']; rows = []
            for r in G['rows']:
                m, ring, spots = band_ring(r['band'], slot); body = glb_slots(r['body'], {slot.lower()})
                if body is None: s.fail(f'{gname} {r["name"]}: no slot {slot} in {r["body"]}'); continue
                rows.append(dict(name=r['name'], m=m, ring=ring, spots=spots, body=body))
            ring = rows[0]['ring']; per = collections.defaultdict(list)
            for r in rows:
                j = np.linalg.norm(r['ring'][:, None] - ring[None], axis=2).argmin(1)
                if np.linalg.norm(r['ring'] - ring[j], axis=1).max() > 0.001 or len(set(j)) != len(ring): s.fail(f'{gname} {r["name"]}: its band ring is not the first row\'s')
                spots = [None] * len(ring)
                for k, i in enumerate(j): spots[i] = r['spots'][k]
                m = r['m']; sh = shading(S.q8(m['N']), S.q8(m['T']), m['w'], m['uv'], fam['normal'])
                tg = dict(col=[], orss=[], nce=[], sh=[], p=[]); r['tgv'] = []
                for ids in spots:
                    uv = m['uv'][ids]; c, o_ = bilinear(fam['base'], uv), bilinear(fam['orss'], uv)
                    nc = bilinear(fam['nce'], uv) if fam['nce'] is not None else np.zeros((len(ids), 4))
                    r['tgv'].append(dict(col=c, orss=o_, nce=nc, sh=sh[ids]))   # each band vertex of the spot (her UV seams split 3)
                    tg['col'].append(c.mean(0)); tg['orss'].append(o_.mean(0)); tg['nce'].append(nc.mean(0))
                    tg['sh'].append(S.unit(sh[ids].sum(0))); tg['p'].append(np.mean([body_spot(r['body'], m['uv'][v], m['P'][v]) for v in ids], 0))
                for k, v in tg.items(): per[k].append(np.array(v))
                r['tg'] = {k: np.array(v) for k, v in tg.items()}; r['spots'] = spots
            tgt = {k: np.mean(v, 0) for k, v in per.items()}; tgt['sh'] = S.unit(tgt['sh'])
            rn = S.unit(np.array([rows[0]['m']['N'][ids].sum(0) for ids in rows[0]['spots']]))
            st, t, b = correspond(L, ring, rn, s.warp)
            if (st != 1).any(): s.fail(f'{gname}: {int((st != 1).sum())} band ring spots have no direct match on her skin')
            Q = L.at(t, b, L.P); off = tgt['p'] - Q
            for r in rows[1:]:
                a = S.angle(r['tg']['sh'], rows[0]['tg']['sh']); dE = de2000(lab(r['tg']['col']), lab(rows[0]['tg']['col']))
                log(f'{gname}: band {r["name"]} against {rows[0]["name"]} at the ring: shading p50 {np.median(a):.2f} max {a.max():.2f} deg, colour dE2000 max {dE.max():.2f}')
            log(f'{gname}: {len(rows)} rows, ring {len(ring)} spots at z {ring[:, 2].mean():.2f}; ring offset on her skin {np.linalg.norm(off, axis=1).min():.2f} to {np.linalg.norm(off, axis=1).max():.2f} cm')
            fam.pop('normal')
            s.G[gname] = dict(G=G, mi=mi, vals=vals, tex=tex, ti=ti, fam=fam, rows=rows, ring=ring, tgt=tgt, off=off, rn=rn,
                             profile=(P.get('SubsurfaceProfile') or {}).get('ObjectPath', '').rsplit('.', 1)[0], master=s.pak.chain(G['mi'])[-1]['Package'])

    def _eveface(s):
        """EVE's face on the band ring, for SB's own seam on each suit: its shading normal and colour per spot."""
        ef = s.plan.get('eve_face'); s.face = None
        if not ef: return
        m = glb_slots(ef['glb'], {ef['slot'].lower()}); PL, NL, TL, _ = land(m, s.WL); ring = next(iter(s.G.values()))['ring']
        near = np.nonzero(np.linalg.norm(PL - ring.mean(0), axis=1) < 20)[0]; d = np.linalg.norm(PL[near][:, None] - ring[None], axis=2)
        k = d.min(1) < 0.01; v = near[k]; sp = d.argmin(1)[k]
        sh = shading(NL[v], TL[v], np.ones(len(v)), m['uv'][v], image(ef['normal'])); col = lin(bilinear(image(ef['base']), m['uv'][v])[:, :3])
        s.face = dict(sh={i: S.unit(sh[sp == i].sum(0)) for i in set(sp.tolist())}, col={i: col[sp == i].mean(0) for i in set(sp.tolist())})
        log(f'EVE\'s face {mi_name(ef["glb"])[:-4]}: {len(v)} vertices on {len(s.face["sh"])} of the {len(ring)} ring spots')
    def _wsign(s):
        """The binormal sign of EVE's layouts: glb tangents with w = 1 draw EVE's own face to suit seam right on the V02
        layout (design: the flipped reading breaks it by 52 degrees), so the UV turn found on that ring is w = 1."""
        m = s.eref['m']; ring = next(iter(s.G.values()))['ring']; _, fs = winding_w(m['P'], m['N'], m['uv'], m['F'])
        near = NF.seg_dist(s.eref['PL'][m['F']].mean(1), ring) < ZONE; v = fs[near]
        s.WSIGN = 1.0 if v.sum() >= 0 else -1.0
        log(f'binormal sign: {int((v == np.sign(v.sum())).sum())} of {len(v)} faces of {mi_name(m["path"])[:-4]} within {ZONE} cm of the ring turn one way; that way is w = 1')
        if (v != np.sign(v.sum())).any(): s.fail('the reference ring mixes UV turns')

    # ---- the EVE skin MIs ----
    def units(s):
        """The plan's EVE skin MIs that can take the group values, grouped by base colour texture."""
        famp = {}
        for g, Gd in s.G.items():
            mp = Pak.master_params(s.pak.get(Gd['master'], 'Material'))
            names = {n for n, x in Gd['vals'].items() if x[0] in 'SV' and n in mp}
            drop = sorted(n for n, x in Gd['vals'].items() if x[0] in 'SV' and n not in mp)
            if drop: log(f'{g}: values left out, not in {mi_name(Gd["master"])}\'s runtime list: {drop}')
            famp[g] = names | set(TEXPARAMS)
        setnames = set().union(*famp.values()); units = collections.OrderedDict()
        cnt = collections.Counter(mi_name(e['path']) for e in s.plan['mis']); s._dup = {k for k, v in cnt.items() if v > 1}
        er = s.plan.get('eve_ref'); ref = next((x['path'] for x in s.plan['mis'] if er and [er['glb'], er['slot']] in [list(q) for q in x['meshes']]), None)
        s.refv = s.pak.resolved(ref)[:2] if ref else None   # EVE's plain skin (the reference body's MI): the base of a ratio
        for e in s.plan['mis']:
            path = e['path']
            try: v, mp, ch = s.pak.resolved(path)
            except ValueError as x: s.skip(path, str(x)); continue
            spec = MASTERS.get(mi_name(ch[-1]['Package'])); roles = dict({k: k for k in TEXPARAMS}, **(spec or {}).get('roles', {}))
            ratio = {}
            if spec is None:
                miss = sorted(n for n in setnames if n not in mp)
                if miss: s.skip(path, f'its master {mi_name(ch[-1]["Package"])} has no {miss}'); continue
                # a runtime parameter the EVE chain sets that the group values leave alone, outside the features that stay
                # the suit's own (stockings, skin cut, glow, blood): the MIC sets it to what her material reads there
                reset = {n: v[n][0] for n in v if n in mp and n not in setnames and not n.startswith(INHERIT)}
                if reset: log(f'{mi_name(path)}: also set to her material\'s values: {sorted(reset)}')
            else:
                mine = {n for n in setnames - set(TEXPARAMS) if n in mp} | {n for n in roles.values() if n} | set(spec.get('values', {})) | set(spec.get('ratio', {}))
                free = sorted(n for n in v if n in mp and n not in mine and not n.startswith(INHERIT) and n not in spec.get('inherit', ()))
                if free: s.fail(f'{path}: {mi_name(ch[-1]["Package"])} has no rule for {free}'); s.skip(path, f'no rule for {free}'); continue
                lost = sorted(n for n in setnames - set(TEXPARAMS) if n not in mp)
                if lost: log(f'{mi_name(path)}: her values with no place in {mi_name(ch[-1]["Package"])}: {lost}')
                for t, src in spec.get('ratio', {}).items():
                    if s.refv is None or src not in s.refv[0] and src not in s.refv[1]: s.fail(f'{path}: no value {src} of EVE\'s plain skin for {t}'); continue
                    ratio[t] = (src, (v[t] if t in v else mp[t])[1], (s.refv[0][src] if src in s.refv[0] else s.refv[1][src])[1])
                reset = {}
            tex = {k: (v[n][1] if n in v else mp[n][1]) for k in TEXPARAMS for n in [roles[k]] if n}
            glow = v.get('EmissivePower', ('S', 0.0))[1] > 0
            u = units.setdefault(tex['BaseColor'], dict(base=tex['BaseColor'], mis=[], meshes=[], plain=e['plain'], plain_ref=e.get('plain_ref')))
            if u['plain'] != e['plain']: s.fail(f'{path}: plain flag differs from the other MIs on {mi_name(tex["BaseColor"])}')
            if ch[0]['Package'] != path: log(f'{path}: its package is {ch[0]["Package"]}; the MIC parent and the Lua key take the package')
            u['mis'].append(dict(path=ch[0]['Package'], tex=tex, glow=glow, master=ch[-1]['Package'], chain=[o['Package'] for o in ch], meshes=e['meshes'],
                                 reset=reset, mp=mp, roles=roles, ratio=ratio, values=dict((spec or {}).get('values', {})), orss_a=bool((spec or {}).get('orss_a'))))
            for gl in e['meshes']:
                if tuple(gl) not in map(tuple, u['meshes']): u['meshes'].append(list(gl))
        s.plains = {b: u['meshes'][0] for b, u in units.items() if u['plain']}   # EVE's plain skin tones: a suit's paint is found against the one it matches
        cnt = collections.Counter(mi_name(b) for b in units)   # two base colour textures of one name (CH_P_EVE_BB_A): add the folder
        for b, u in units.items(): u['name'] = mi_name(b) + (f'_{b.split("/")[-3]}' if cnt[mi_name(b)] > 1 else '')
        return units
    def skip(s, path, why): log(f'left out {path}: {why}'); s.man['skipped'].append(dict(mi=path, reason=why))

    # ---- one base colour texture ----
    def bake_unit(s, u):
        t0 = time.time(); L, pak = s.L, s.pak; name = u['name']; dest = s.plan['dest']
        V = collections.defaultdict(list); F = []; off = 0; ms = []; er = s.plan['eve_ref']
        # the reference body first (its full skin wins a UV place two meshes put apart), then the largest files
        order = sorted(u['meshes'], key=lambda gs: (not (gs[0] == er['glb'] and gs[1].lower() == er['slot'].lower()), -os.path.getsize(gs[0])))
        for glb, slot in order:
            m = glb_slots(glb, {slot.lower()})
            if m is None: s.fail(f'{name}: no slot {slot} in {glb}'); continue
            PL, NL, TL, Wl = land(m, s.WL); w, _ = winding_w(m['P'], m['N'], m['uv'], m['F'])
            for k, x in (('PL', PL), ('NL', NL), ('TL', TL), ('w', w * s.WSIGN), ('uv', m['uv']), ('Pb', m['P']), ('Nb', m['N']),
                         ('mesh', np.full(len(PL), len(ms))), ('R', regions(PL, m['names'], m['w'], Wl)),
                         ('toe', np.char.find(m['names'][np.arange(len(PL)), m['w'].argmax(1)].astype(str), 'Toe') >= 0)): V[k].append(x)
            F.append(m['F'] + off); ms.append(dict(glb=glb, slot=slot, off=off, n=len(PL))); off += len(PL)
        V = {k: np.concatenate(x) for k, x in V.items()}; F = np.concatenate(F); nf = len(F)
        first, inv = uv_places(V, F); cen = V['PL'][F].mean(1); clash = int((np.linalg.norm(cen - cen[first][inv], axis=1) > 0.5).sum())
        k0 = first[inv]; tw = (k0 != np.arange(nf)) & (V['mesh'][F[:, 0]] == V['mesh'][F[k0, 0]]) & (np.linalg.norm(cen - cen[k0], axis=1) >= 1.0)
        Fall = F; F = F[np.sort(first)]
        log(f'== {name}: {len(u["mis"])} MIs, {len(ms)} meshes, {len(V["PL"])} vertices, {nf} triangles, {len(F)} places in UV '
            f'({clash} triangles of a later mesh sit 0.5 cm or more from the first at the same UV); w = -1 on {int((V["w"] < 0).sum())} vertices')
        if tw.any(): log(f'   {int(tw.sum())} triangles share a UV place with a triangle of their own mesh 1 cm or more away (a mirrored layout); '
                         f'the one kept lies on the side y < 0 for {int((cen[k0[tw], 1] < 0).sum())}, y >= 0 for {int((cen[k0[tw], 1] >= 0).sum())}; '
                         f'its UV keeps EVE\'s turn (w = 1) for {int((V["w"][Fall[k0[tw]]].sum(1) > 0).sum())}')
        # vertex correspondence, cached by landed place and normal
        key = np.c_[np.round(V['PL'], 3), np.round(V['NL'], 2)]; uk, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
        first = np.zeros(len(uk), np.int64); first[inv[::-1]] = np.arange(len(inv))[::-1]
        todo = [i for i in range(len(uk)) if uk[i].tobytes() not in s.cache]
        if todo:
            st, t, b = correspond(L, V['PL'][first[todo]], V['NL'][first[todo]], s.warp)
            for j, i in enumerate(todo): s.cache[uk[i].tobytes()] = (st[j], t[j], b[j])
        res = [s.cache[k.tobytes()] for k in uk]
        vst = np.array([r[0] for r in res])[inv]; vt = np.array([r[1] for r in res])[inv]; vb = np.array([r[2] for r in res])[inv]
        log(f'   vertices: {len(todo)} new matches; matched {int((vst == 1).sum())}, by the mirror {int((vst == 2).sum())}, none {int((vst == 0).sum())}; {time.time() - t0:.0f} s')
        A = image(pak.png(u['base'])); SZ = A.shape[0]; eve_col = None
        ty, tx, tf, tb = raster(V['uv'], F, SZ); n = len(ty); ty, tx, tf = ty.astype(np.int32), tx.astype(np.int32), tf.astype(np.int32)
        fb = lambda X, NX: correspond(L, X, NX, s.warp)
        luv, tst, J, good = texel_map(L, V, F, tf, tb, vst, vt, vb, s.ss, SZ, fb); ts = dict(TSTAT)
        patched_v = vt >= L.nF0; tpat = np.where(good[tf], patched_v[F[tf]].any(1), False)
        vsm, vuv, frep, nlost, fisl = s.feet_texels(V, F, Fall, tf, tb, vst, vt, vb, tst, luv, J, SZ)
        cov = dict(texels=n, matched=int((tst == 1).sum()), mirror=int((tst == 2).sum()), feet=int((tst == 3).sum()), none=int((tst == 0).sum()),
                   patched=int(tpat.sum()), by_corners=ts['linear'], across_her_uv_seams=ts['seam'], own_match=ts['own'],
                   nearest_corner=ts['nearest_corner'] + nlost)
        ex = np.nonzero((vsm == 3) | ((vst > 0) & (L.frow[np.maximum(vt, 0)] >= 10)))[0]   # matched on an extra source
        cov.update(extra_vertices=int(len(ex)), extra_dark=int((lab(bilinear(s.dx_base, vuv[ex]))[:, 0] < 30).sum()) if len(ex) else 0)
        log(f'   texels at {SZ}: {n} covered: matched {cov["matched"]}, mirror {cov["mirror"]}, feet {cov["feet"]}, none {cov["none"]} (fill {s.fill}), '
            f'on her closed holes {cov["patched"]}; from the corners {ts["linear"]}, across her UV seams {ts["seam"]}, own match '
            f'{ts["own"]} ({cov["nearest_corner"]} of them off her open edge: the nearest corner\'s); vertices matched on an extra source '
            f'{cov["extra_vertices"]}, {cov["extra_dark"]} of them on her paint under L* 30; {time.time() - t0:.0f} s')
        lily_only, orss_l = s.faded_maps(V, F, Fall, ty, tx, tf, tst, luv, J, fisl, SZ)
        log(f'   sampled her maps ({s.ss} x {s.ss} per texel); {time.time() - t0:.0f} s')
        eve_col = lin(A[ty, tx, :3]); tuv = np.stack([(tx + 0.5) / SZ, (ty + 0.5) / SZ], 1).astype(np.float32); luv = luv.astype(np.float32)
        # holes: EVE's texel re-toned (fill eve) or her baked skin spread (fill spread)
        wl, fill, hd = s.holes(V, F, vsm, vuv, tf, tb, tst, eve_col, A, n)
        # paint
        alpha = s.paint(u, V, F, tf, tb, ty, tx, SZ, eve_col)
        out = dict(name=name, SZ=SZ, ty=ty, tx=tx, tf=tf, tb=tb, V=V, F=F, Fall=Fall, ms=ms, vst=vst, vt=vt, vb=vb, luv=luv, J=J, tst=tst,
                   wl=wl, fill=fill, hd=hd, alpha=alpha, eve_col=eve_col, tuv=tuv, cov=cov, lily=lily_only, orss_l=orss_l)
        s.man['units'][name] = dict(base=u['base'], meshes=u['meshes'], coverage=cov, mis=[m['path'] for m in u['mis']], uv_clash=clash,
                                    paint_texels=int((alpha > 0.5).sum()), fill=s.fill, feet=frep)
        if not u['plain']: s.paint_map(name, alpha, ty, tx, SZ)
        s.source_map(name, tst, fisl, ty, tx, SZ)
        # no skin of this texture within the seam zone: the groups of one family bake the same maps, bake them once
        ring0 = next(iter(s.G.values()))['ring']; out['zone'] = bool((Zone(ring0, np.zeros_like(ring0), np.zeros_like(ring0)).w(V['PL']) > 0).any())
        done = {}
        for g in s.G:
            fk = s.G[g]['G']['mi']
            if not out['zone'] and fk in done:
                g0, tex_out = done[fk]; s.mics(u, out, g, s.G[g], tex_out)
                for gp in set(v for v in tex_out.values() if v in s.man['textures'] and g not in s.man['textures'][v]['groups']): s.man['textures'][gp]['groups'].append(g)
                s.man['units'][name]['groups'][g] = dict(s.man['units'][name]['groups'][g0], group=g, same_as=g0)
                log(f'   {g}: no seam zone on this texture, the maps of {g0}'); continue
            done[fk] = (g, s.bake_group(u, out, g)); _IM.pop(s.pak.png(u['base']), None)
        s.orss_doubtful(name); log(f'   {name} done in {time.time() - t0:.0f} s'); _IM.clear()

    def unit_map(s, kind, name, v8, ty, tx, SZ):
        """An 8-bit map of the unit's texels (zero off them) in <out>/<kind>/<unit>.png, named in the manifest's unit
        as <kind>_map."""
        from PIL import Image
        m = np.zeros((SZ, SZ), np.uint8); m[ty, tx] = v8
        os.makedirs(os.path.join(s.out, kind), exist_ok=True); path = os.path.join(s.out, kind, name + '.png')
        Image.fromarray(m, 'L').save(path, compress_level=1); s.man['units'][name][kind + '_map'] = path
    def paint_map(s, name, alpha, ty, tx, SZ):
        """The unit's paint share per texel: skincheck.py takes a painted MI's skin from it."""
        s.unit_map('paint', name, np.round(np.clip(alpha, 0, 1) * 255).astype(np.uint8), ty, tx, SZ)
    def source_map(s, name, tst, fisl, ty, tx, SZ):
        """Where each texel takes her skin from: 0 no match (the fill), 1 her surface, 2 the mirror twin, 3 plus the rank
        of its UV island on the posed foot (255 off any island). skincheck.py checks the tone across the borders between
        them."""
        k = fisl >= 0; rank = np.zeros(len(fisl), int); rank[k] = np.unique(fisl[k], return_inverse=True)[1].ravel()
        src = np.where(tst == 3, np.where(k, 3 + np.minimum(rank, 251), 255), tst)
        s.unit_map('source', name, src.astype(np.uint8), ty, tx, SZ)
    def orss_doubtful(s, name):
        """Her decision of 2026-12-14: the shared ORSS map at the neck ring against each group's band, the max per group.
        A unit over the mask limit (0.01) goes on the doubtful list for her game test. It fails nothing."""
        e = {g: float(r.get('orss_ring_max', 0.0)) for g, r in s.man['units'][name].get('groups', {}).items()}
        if not e or max(e.values()) <= LIM['mask']: return
        s.man.setdefault('doubtful', []).append(dict(unit=name, check='shared ORSS against each group\'s band at the neck ring', limit=LIM['mask'], groups=e))
        log(f'   doubtful: {name}: the shared ORSS at the ring against each group\'s band, max ' + ', '.join(f'{g} {v:.4f}' for g, v in e.items()))

    def feet_texels(s, V, F, Fall, tf, tb, vst, vt, vb, tst, luv, J, SZ):
        """Status 3: EVE's foot skin with no match on her surface takes the extra source's foot posed onto this layout's
        (feet(), on every mesh's own triangles Fall), per vertex and per texel by the near rule. Then a texel left without
        a match whose corners all have one (on her surface or on the foot) takes its nearest corner's. tst, luv and J
        change in place. Per vertex the status and her UV, the feet report, the count of those texels and per texel the
        foot's UV island (-1 off the foot)."""
        L = s.L; vsm = vst.copy(); vuv = np.zeros((len(vst), 2)); h = vst > 0; vuv[h] = L.at(vt[h], vb[h], L.uv); K, frep = s.feet(V, Fall, vst)
        if K is not None:
            fs = np.zeros(len(vst), np.int8); ft = np.full(len(vst), -1); fbc = np.zeros((len(vst), 3)); nv = np.nonzero(vst == 0)[0]
            fs[nv], ft[nv], fbc[nv] = near(K, V['PL'][nv], V['NL'][nv]); h = fs > 0; vsm[h] = 3; vuv[h] = K.at(ft[h], fbc[h], K.uv)
            sel = np.nonzero((tst == 0) & (fs[F[tf]] > 0).any(1))[0]
            l2, s2, J2, _ = texel_map(K, V, F, tf[sel], tb[sel], fs, ft, fbc, s.ss, SZ, lambda X, NX: near(K, X, NX))
            k = sel[s2 > 0]; tst[k] = 3; luv[k] = l2[s2 > 0]; J[k] = J2[s2 > 0]
        lost = np.nonzero((tst == 0) & (vsm[F[tf]] > 0).all(1))[0]   # corners matched on two surfaces: the nearest corner's
        if len(lost): c_ = F[tf[lost]][np.arange(len(lost)), tb[lost].argmax(1)]; tst[lost] = vsm[c_]; luv[lost] = vuv[c_]; J[lost] = 0
        fisl = np.full(len(tst), -1); k3 = np.nonzero(tst == 3)[0]
        if len(k3): fisl[k3] = island_at(K, luv[k3])
        return vsm, vuv, frep, len(lost), fisl
    def faded_maps(s, V, F, Fall, ty, tx, tf, tst, luv, J, fisl, SZ):
        """her_maps() on the unit's texels (ty, tx on triangles tf of F) with their EVE UV islands and the texels on the
        UV seams of the unit's meshes (all their triangles Fall), where her maps come from more than one source."""
        src = np.where(tst == 3, 4 + fisl, tst)[tst > 0]
        seam = seam_texels(V, Fall, SZ)[ty, tx] if len(np.unique(src)) > 1 else None
        return s.her_maps(ty, tx, tst, luv, J, fisl, uv_islands(V['uv'], F)[tf], SZ, seam)
    def her_maps(s, ty, tx, tst, luv, J, fisl, eisl, SZ, seam=None):
        """Her base colour and ORSS sampled per texel with a match. Where two sources of her texels meet inside one EVE
        UV island her texels jump: her surface and the mirror twin (her mirrored left forearm against her own right
        wrist, 1.7 L*), either one and the posed foot, two UV islands of the posed foot (the toe bases; fisl per texel).
        Both maps are cross faded across those borders over ISLAND_FADE texels at 4096 (blend_islands; eisl: EVE's own UV
        island; seam: the texel lies on a UV seam of one of the unit's meshes)."""
        n = len(tst); has = tst > 0; lily = np.zeros((n, 3), np.float32); orss = np.zeros((n, 4), np.float32)
        lily[has] = sample_ss(s.dx_base, luv[has], J[has], s.ss); orss[has] = sample_ss(s.dx_orss, luv[has], J[has], s.ss)
        k = np.nonzero(has)[0]; src = np.where(tst == 3, 4 + fisl, tst)   # 1 her surface, 2 the mirror, 3 off the foot's islands, 4 + its island
        if len(np.unique(src[k])) > 1:
            lily[k], orss[k] = blend_islands(ty[k], tx[k], src[k], eisl[k], [lily[k], orss[k]], max(2, round(ISLAND_FADE * SZ / 4096)), None if seam is None else seam[k])
        return lily, orss
    def feet(s, V, F, vst):
        """The extra source's foot posed onto each foot of this layout where EVE's skin has no match on her surface:
        fit_foot on its Foot and Toe0 weights against EVE's foot and ankle skin (as landed) of the unit's mesh with the
        most skin on that foot (F: every mesh's own triangles), its toe islands moved tip to tip, then foot_check. The
        feet that pass as one surface (None: none) and the report per foot. A foot that fails keeps --fill eve (her
        decision)."""
        k = getattr(s, 'foot', None); fits = s.__dict__.setdefault('_fits', {}); rep = {}; parts = []
        if k is None: return None, rep
        P = V['PL']
        for side in ('L', 'R'):
            cF, cT = s.WL[f'Bip001-{side}-Foot'][:3, 3], s.WL[f'Bip001-{side}-Toe0'][:3, 3]; _, lat, axh = foot_axes(cF, cT)
            ev = (np.sign(P[:, 1]) == np.sign(cF[1])) & ((V['R'] == 'foot') | (P[:, 2] < cF[2] + 6))
            if not (ev & (vst == 0)).any() or not (ev & (V['R'] == 'foot')).any(): continue
            F1 = F[V['mesh'][F[:, 0]] == np.bincount(V['mesh'][ev & (V['R'] == 'foot')]).argmax()]   # one mesh, the most foot: the suits land feet apart
            used = np.zeros(len(P), bool); used[F1.ravel()] = True; ev &= used; va = np.zeros(len(P))
            np.add.at(va, F1.ravel(), np.repeat(0.5 * np.linalg.norm(np.cross(P[F1[:, 1]] - P[F1[:, 0]], P[F1[:, 2]] - P[F1[:, 0]]), axis=1) / 3, 3))
            wF, wT = ((k['w'] * (k['names'] == f'Bip001-{side}-{b}')).sum(1) for b in ('Foot', 'Toe0')); Q = k['P'][k['F']]
            Ff = k['F'][((wF + wT)[k['F']] > 0.01).any(1) | ((Q[:, :, 2].max(1) < cF[2] + 6) & (np.sign(Q[:, :, 1].mean(1)) == np.sign(cF[1])))]
            kv = np.unique(Ff); ei = np.nonzero(ev)[0]; key = (side, hashlib.sha1(np.round(P[ei], 2).tobytes()).hexdigest())
            if key not in fits:   # the suits of one bind body land one foot: fitted once
                ks = kv[(wF + wT)[kv] > 0.2]; fits[key] = fit_foot(k['P'][ks], wF[ks], wT[ks], cF, cT, P[ei])
            p, gap0, gap = fits[key]; Vr = foot_pose(k['P'], wF, wT, cF, cT, p); K0 = Surface(Vr, vnormals(Vr, Ff, k['N']), k['uv'], Ff)
            isl = np.full(len(Vr), -1); isl[K0.F.ravel()] = np.repeat(K0.island, 3); Fe = F1[ev[F1].all(1)]
            et = toe_tips(P, Fe, ev & V['toe'] & ((P - cT) @ axh > 0), cF, lat); kt = toe_tips(Vr, Ff, (wT > 0.5) & ((Vr - cT) @ axh > 0), cF, lat)
            Vt = move_toes(Vr, isl, kt, P[et], cT) if len(kt) == len(et) == 5 else Vr; K = Surface(Vt, vnormals(Vt, Ff, k['N']), k['uv'], Ff)
            c = foot_check(K, kt, P, V['NL'], Fe, (V['R'] == 'foot') & ~V['toe'], V['toe'], va, et)
            rep[side] = dict(pose=dict(zip(('foot_flex', 'toe_flex', 'length', 'width', 'yaw'), p)), gap_landed=gap0, gap_posed=gap,
                             toe_moves=[float(np.linalg.norm(P[e] - Vr[t])) for t, e in zip(kt, et)] if Vt is not Vr else [], **c)
            log(f'   foot {side}: foot flex {p[0]:+.1f}, toe flex {p[1]:+.1f} deg, length x{p[2]:.3f}, width x{p[3]:.3f}, yaw {p[4]:+.1f} deg; '
                f'gap {gap0:.2f} -> {gap:.2f} cm; toes moved {", ".join(f"{x:.2f}" for x in rep[side]["toe_moves"]) or "no"} cm; tips on their own '
                f'island {sum(x["own_island"] for x in c["tips"])} of {len(et)}, area ratios {", ".join(f"{x:.2f}" for x in c["ratio"])}; turned foot '
                f'{100 * c["turned_foot"]:.1f} %, toes {100 * c["turned_toe"]:.1f} %; match p95 {c["p95"]:.2f} cm, {100 * c["matched"]:.1f} % matched: '
                + ('kept' if c['ok'] else f'fails ({", ".join(c["why"])}): --fill eve'))
            if c['ok']: parts.append((Vt, K.N, Ff))
        if not parts: return None, rep
        n = len(k['P']); return Surface(np.concatenate([x[0] for x in parts]), np.concatenate([x[1] for x in parts]), np.concatenate([k['uv']] * len(parts)),
                                        np.concatenate([x[2] + i * n for i, x in enumerate(parts)])), rep
    def holes(s, V, F, vst, vuv, tf, tb, tst, eve_col, A, n):
        """Blend weight of her skin per texel (0 in a hole, smoothstep over the 3 cm around it) and the colour of the
        holes: EVE's texel re-toned per hole (fill eve) or her nearest baked skin in 3D (fill spread). Also the data the
        ORSS fill needs (the vertices around each hole and the hole of each texel). vst: status per vertex (0 a hole),
        vuv: her UV per matched vertex."""
        none = vst == 0; wl = np.where(tst > 0, 1.0, 0.0).astype(np.float32)
        if not none.any(): return wl, None, None
        pid = weld(V['PL'], 0.01); Pu = np.zeros((pid.max() + 1, 3)); Pu[pid] = V['PL']; nu = np.zeros(pid.max() + 1, bool); nu[pid[none]] = True
        ni = np.nonzero(nu)[0]
        # holes in space: 1 cm cells holding a vertex with no match, joined with their 26 neighbours (the meshes of a
        # texture repeat the same skin a little apart)
        cell = np.floor(Pu[ni] / 1.0).astype(np.int64); uc, ci = np.unique(cell, axis=0, return_inverse=True); ci = ci.ravel()
        idx = {tuple(c): i for i, c in enumerate(uc)}; nbr = [(dx, dy, dz) for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) if dx or dy or dz]
        pairs = [(i, idx[(c[0] + d[0], c[1] + d[1], c[2] + d[2])]) for i, c in enumerate(uc) for d in nbr if (c[0] + d[0], c[1] + d[1], c[2] + d[2]) in idx]
        comp = np.full(len(Pu), -1); comp[ni] = components(len(uc), pairs)[ci]
        du = np.full(len(Pu), 1e6); cu = np.full(len(Pu), -1); Pn = Pu[ni]
        for c0 in range(0, len(Pu), 1000):
            d = np.linalg.norm(Pu[c0:c0 + 1000, None] - Pn[None], axis=2); j = d.argmin(1); du[c0:c0 + 1000] = d[np.arange(len(j)), j]; cu[c0:c0 + 1000] = comp[ni[j]]
        dv, cv = du[pid], cu[pid]
        c = F[tf]; dt = (tb * dv[c]).sum(1); wl = np.where(tst > 0, smooth(dt / BAND), 0.0).astype(np.float32)
        ct = cv[c[np.arange(len(c)), dv[c].argmin(1)]]
        band = (vst > 0) & (dv <= BAND); luv_v = vuv[band]
        hd = dict(band=band, luv=luv_v, cv=cv, ct=ct, holes=np.unique(cv[none]))
        need = np.nonzero(wl < 1)[0]; fill = np.zeros((n, 3), np.float32)
        if s.fill == 'spread':   # her baked skin of the nearest matched vertex in 3D, linear over the triangle
            src = np.nonzero(vst > 0)[0]; vc = np.zeros((len(V['PL']), 3), np.float32)
            vc[src] = bilinear(s.dx_base, vuv[src]); nn = np.nonzero(none)[0]
            for c0 in range(0, len(nn), 1000):
                d = np.linalg.norm(V['PL'][nn[c0:c0 + 1000], None] - V['PL'][src][None], axis=2); vc[nn[c0:c0 + 1000]] = vc[src[d.argmin(1)]]
            fill[need] = (tb[need][:, :, None] * vc[c[need]]).sum(1); return wl, fill, hd
        ll = lab(bilinear(s.dx_base, luv_v)); el = lab(lin(bilinear(A, V['uv'][band])[:, :3]))
        fits = {}; allfit = (el.mean(0), el.std(0), ll.mean(0), ll.std(0))
        for k in hd['holes']:
            sel = cv[band] == k
            fits[k] = (el[sel].mean(0), el[sel].std(0), ll[sel].mean(0), ll[sel].std(0)) if sel.sum() >= 20 else allfit
            if (cv[none] == k).sum() >= 50:
                log(f'   hole {k}: {int((cv[none] == k).sum())} vertices, fit on {int(sel.sum())} around it: EVE L*a*b* {np.round(fits[k][0], 1).tolist()} '
                    f'sd {np.round(fits[k][1], 1).tolist()}, hers {np.round(fits[k][2], 1).tolist()} sd {np.round(fits[k][3], 1).tolist()}')
        log(f'   holes: {len(hd["holes"])}, {int(sum((cv[none] == k).sum() < 50 for k in hd["holes"]))} of them under 50 vertices; '
            f'{int(sum(fits[k] is allfit for k in fits))} take the fit of all holes (under 20 vertices around them)')
        e = lab(eve_col[need]); ck = ct[need]; out = (e - allfit[0]) / np.maximum(allfit[1], 1e-3) * allfit[3] + allfit[2]
        for k, (me, se, ml, sl) in fits.items():
            sel = ck == k; out[sel] = (e[sel] - me) / np.maximum(se, 1e-3) * sl + ml
        fill[need] = np.clip(unlab(out), 0, 1); return wl, fill, hd
    def paint(s, u, V, F, tf, tb, ty, tx, SZ, eve_col):
        """Per texel the share of EVE's suit paint: the base colour against the plain EVE skin of its layout in the tone
        it matches best (best_plain()), moved there in 3D (landed), or at the same UV where there is none in 3D and the
        layouts agree around (paint_alpha())."""
        n = len(tf)
        if u['plain'] or not u.get('plain_ref'): return np.zeros(n, np.float32)
        pr = u['plain_ref']; k = (pr['glb'], pr['slot'])
        if k not in s.__dict__.setdefault('_refs', {}):   # landed as the suits are: their bind poses differ
            m = glb_slots(pr['glb'], {pr['slot'].lower()}); PL, NL, _, _ = land(m, s.WL); s._refs[k] = Surface(PL, NL, m['uv'], m['F'])
        R = s._refs[k]
        def fb(X, NX):   # 2 cm: some suits' skin stands off CH_P_EVE_63's (the tone field takes the colour change out)
            d, t, b = R.closest(X, NX); return np.where(d < PLAIN_CM, 1, 0), t, b
        st, t, b = fb(V['PL'], V['NL'])
        Vb = dict(PL=V['PL'], NL=V['NL'], uv=V['uv'])
        puv, pst, _, _ = texel_map(R, Vb, F, tf, tb, st, t, b, 1, SZ, fb)
        ok = pst > 0; el = lab(eve_col); ki = np.nonzero(ok)[0]; ki = ki[np.random.default_rng(0).permutation(len(ki))[:200000]]
        # the plain tone the suit is painted over: each plain texture of the plan on the reference's layout, at the 3D match
        lay = s.__dict__.setdefault('_lay', {}); ref = glb_slots(pr['glb'], {pr['slot'].lower()}); pngs = [pr['png']]
        for b, (glb, slot) in sorted(getattr(s, 'plains', {}).items()):
            p = s.pak.png(b)
            if p == pr['png']: continue
            if (k, p) not in lay: lay[(k, p)] = same_layout(ref, glb_slots(glb, {slot.lower()}))
            if lay[(k, p)]: pngs.append(p)
        best, share = best_plain(el[ki], [lab(lin(bilinear(image(p, cache=False), puv[ki])[:, :3])) for p in pngs])
        if max(share) < OWN_SKIN[0]:   # a skin painted on its own layout in a tone no plain skin has (the inner suit's hands)
            hit, same = layout_counts(ref, dict(P=V['Pb'], uv=V['uv']))
            if hit and same < OWN_SKIN[1] * hit:
                log(f'   paint: none, baked whole: {100 * max(share):.1f} % of the texels within dE2000 4 of a plain tone, the same UV as '
                    f'{mi_name(pr["png"])[:-4]} at {same} of {hit} shared spots (its own skin, no plain EVE skin of its layout)')
                return np.zeros(n, np.float32)
        png = pngs[best]; plain = lin(bilinear(image(png), puv)[:, :3])
        same = lin(bilinear(image(png), np.stack([(tx + 0.5) / SZ, (ty + 0.5) / SZ], 1))[:, :3]); st_ = {}
        alpha = paint_alpha(el, lab(plain), ok, ty, tx, SZ, lab(same), st_); _IM.pop(png, None)
        log(f'   plain tone: {", ".join(f"{mi_name(p)[:-4]} {100 * x:.1f} %" for p, x in zip(pngs, share))} of the texels within dE2000 4')
        log(f'   paint: {int((alpha > 0.5).sum())} texels ({100 * (alpha > 0.5).mean():.1f} %) against {mi_name(png)[:-4]}; '
            f'{int((~ok).sum())} texels with no plain EVE skin within {PLAIN_CM} cm, {st_.get("same_uv", 0)} of them compared at their own UV, '
            f'{st_["no_plain"]} kept as skin')
        return alpha

    # ---- one base colour texture for one group ----
    def zone(s, u, o, g):
        """The group's seam zone on the unit, worked out once per group (the shared ORSS reads every group's): the
        matches moved toward the band ring's own spots on her body, the zone texels with their matches and weights, the
        ring vertices that get pinned and the band's values at each of them."""
        Z = o.setdefault('zones', {}).get(g)
        if Z is not None: return Z
        Gd = s.G[g]; V, F, SZ, L = o['V'], o['F'], o['SZ'], s.L; ring = Gd['ring']; tf, tb = o['tf'], o['tb']
        # the seam zone: matches moved toward the band ring's own spots on her body. The offset at a spot is taken from
        # this texture's own ring vertices (their warped matches), so each lands on the band's spot exactly
        rv0, sp0 = s.ring_vertices(o, ring); off = Gd['off'].copy(); ok0 = o['vst'][rv0] > 0
        Qr = L.at(o['vt'][rv0][ok0], o['vb'][rv0][ok0], L.P)
        for i in set(sp0[ok0].tolist()): off[i] = Gd['tgt']['p'][i] - Qr[sp0[ok0] == i].mean(0)
        zone0 = Zone(ring, off, np.zeros_like(ring)); zwv = zone0.w(V['PL']); zv = np.nonzero(zwv > 0)[0]
        vst, vt, vb = o['vst'].copy(), o['vt'].copy(), o['vb'].copy()
        if len(zv): vst[zv], vt[zv], vb[zv] = correspond(L, V['PL'][zv], V['NL'][zv], s.warp, zone0)
        zf = (zwv[F] > 0).any(1); zt = np.nonzero(zf[tf])[0]
        luv_z, st_z, J_z, _ = texel_map(L, V, F, tf[zt], tb[zt], vst, vt, vb, s.ss, SZ, lambda X, NX: correspond(L, X, NX, s.warp, zone0))
        XT = (tb[zt][:, :, None] * V['PL'][F[tf[zt]]]).sum(1); wz = zone0.w(XT).astype(np.float32)[:, None]; hz = st_z > 0
        def zs(im): r = np.zeros((len(zt), im.shape[2]), np.float32); r[hz] = sample_ss(im, luv_z[hz], J_z[hz], s.ss); return r
        res = dict(zone_texels=int(len(zt)), zone_vertices=int(len(zv))); rv = rv0
        # the ring vertices of the suits: each pinned to the family's maps at its own spot of her body (the band's)
        ok = vst[rv] > 0; res['ring_vertices'] = int(len(rv)); res['ring_unmatched'] = int((~ok).sum())
        if (~ok).any(): s.fail(f'{o["name"]} {g}: {int((~ok).sum())} ring vertices without a match on her skin')
        # a ring vertex whose texel another mesh owns at another place (two layouts on one texture) is not pinned: the
        # pin would write over that mesh's skin. Its seam then shows in the check.
        if 'owner' not in o:
            own = np.full(SZ * SZ, -1, np.int32); own[o['ty'].astype(np.int64) * SZ + o['tx']] = o['tf']; o['owner'] = own
        near = pin_owned(o['owner'], SZ, F, V['PL'], V['uv'][rv], V['PL'][rv])
        res['ring_not_pinned'] = int((ok & ~near).sum())
        if (ok & ~near).any(): log(f'   {g}: {int((ok & ~near).sum())} ring vertices sit on texels another mesh owns elsewhere: not pinned '
                                   f'({sorted({o["ms"][i]["glb"].rsplit("/", 1)[1] for i in V["mesh"][rv][ok & ~near]})})')
        ok &= near; rv_ok = rv[ok]
        ms = o['ms']   # not o itself: Z lives in o, a reference back would keep the unit's arrays after its bake
        mesh_of = lambda srcs: np.isin(V['mesh'][rv_ok], [i for i, x in enumerate(ms) for m in u['mis'] if m['tex'].get(srcs[0]) == srcs[1]
                                                          and [x['glb'], x['slot']] in [list(q) for q in m['meshes']]])
        # the band's own values at each ring vertex's spot, mean over the group's rows: every suit at a spot gets the same.
        # Where her UV seam splits a spot (two band vertices at one place, her texture differing across the seam) the mean
        # of both: the suit meets each within half her own step
        spr = sp0[ok]
        band_at = lambda key: (np.array([np.mean([rw['tgv'][i][key].mean(0) for rw in Gd['rows']], 0) for i in spr]) if len(spr)
                               else np.zeros((0, {'col': 3, 'orss': 4, 'nce': 4}[key])))
        Z = o['zones'][g] = dict(off=off, zf=zf, zt=zt, wz=wz, hz=hz, zs=zs, rings=(rv0, sp0), ok=ok, rv_ok=rv_ok, mesh_of=mesh_of, band_at=band_at, res=res)
        return Z

    def bake_group(s, u, o, g):
        Gd = s.G[g]; fam = Gd['fam']; V, F, SZ, L = o['V'], o['F'], o['SZ'], s.L; t0 = time.time()
        ty, tx, tf, tb, n = o['ty'], o['tx'], o['tf'], o['tb'], len(o['ty'])
        Z = s.zone(u, o, g); zf, zt, wz, hz, zs, off, rings, ok, rv_ok = (Z[k] for k in ('zf', 'zt', 'wz', 'hz', 'zs', 'off', 'rings', 'ok', 'rv_ok'))
        mesh_of, band_at = Z['mesh_of'], Z['band_at']
        wl = o['wl']; a = o['alpha'].copy(); a[zt] *= 1 - wz[:, 0]
        # base colour
        lily = o['lily'].copy(); lily[zt[hz]] = ((1 - wz) * zs(s.dx_base) + wz * zs(fam['base']))[hz]
        pre = wl[:, None] * lily + ((1 - wl[:, None]) * o['fill'] if o['fill'] is not None else 0)
        col = (1 - a[:, None]) * pre + a[:, None] * o['eve_col']
        res = dict(group=g, unit=o['name'], maps={}, **Z['res'])
        tex_out = {}; nown = {}
        tex_out['A'] = s.write(o, g, 'A', u['base'], srgb(col), 8, srgb_tex=True, pins=(V['uv'][rv_ok], band_at('col'), 'srgb'))
        # ORSS, NC_E and normal: per EVE source texture among the unit's MIs
        for kind, key in (('ORSS', 'ORSS Mask'), ('NCE', 'NC_E Mask'), ('N', 'BaseNormal')):
            srcs = sorted({(m['tex'][key], m['glow'] if kind == 'NCE' else False) for m in u['mis'] if key in m['tex']}, key=str)   # a master without the map: none
            for src, glow in srcs:
                tag = (kind, src, glow); multi = len(srcs) > 1
                if kind == 'ORSS': tex_out[tag] = s.orss(u, o, src, multi)   # one map for every group
                elif kind == 'NCE':
                    e_t = bilinear(decode(image(s.pak.png(src), cache=False), s.pak.texinfo(src)['srgb']), o['tuv']) if src else np.zeros((n, 4), np.float32)
                    if fam['nce'] is None and not (a > 0).any() and not glow: tex_out[tag] = None; continue
                    ln = np.zeros((n, 4), np.float32)
                    if fam['nce'] is not None:
                        h = o['tst'] > 0; ln[h] = sample_ss(fam['nce'], o['luv'][h], o['J'][h], s.ss); ln[zt[hz]] = zs(fam['nce'])[hz]
                    val = wl[:, None] * ln; val = (1 - a[:, None]) * val + a[:, None] * e_t
                    if glow: val[:, 3] = e_t[:, 3]
                    k = mesh_of(('NC_E Mask', src)); tn = band_at('nce')[k]
                    # only her family's mask in it (no glow, no texel of EVE's paint): 1024, as the design sizes it (her own
                    # is 512); EVE's glow or paint keeps EVE's size
                    tex_out[tag] = s.write(o, g, 'NCE', src, val, 8, multi=multi, pins=(V['uv'][rv_ok][k], tn[:, :3] if glow else tn, 'linear'),
                                           size=None if glow or (a > 0).any() else min(NCE_SIZE, SZ))
                else:
                    k = mesh_of(('BaseNormal', src)); tex_out[tag], om = s.normal(o, g, src, Gd, zf, (rv_ok[k], rings[1][ok][k]), multi, off)
                    nown.update({(src, i): x for i, x in om.items()})
        res['maps'] = {('_'.join(str(x) for x in k) if isinstance(k, tuple) else k): v for k, v in tex_out.items()}
        res['maps'].update({f'N_{src}_{os.path.basename(o["ms"][i]["glb"])[:-4]}': x for (src, i), x in nown.items()})
        s.checks(u, o, g, Gd, tex_out, rings, a, pre, wz, zt, res, nown)
        s.mics(u, o, g, Gd, tex_out, nown)
        for gp in list(tex_out.values()) + list(nown.values()):   # the written maps the checks read back
            if gp in s.man['textures']: _IM.pop(s.man['textures'][gp]['file'], None)
        for k in [k for k in _IM if k != s.pak.png(u['base'])]: _IM.pop(k)   # the EVE maps of this group
        s.man['units'][o['name']].setdefault('groups', {})[g] = res
        log(f'   {g}: {time.time() - t0:.0f} s'); return tex_out

    def orss(s, u, o, src, multi):
        """The unit's ORSS map of one source, one for every group (her decision of 2026-12-14): the groups' maps differ
        only in the seam zone (by 10/255 at most), so the map is their mean and its ring is pinned to the mean of their
        band values (pin() takes the mean of the targets at one UV). checks() reports each group's ring error on it."""
        done = o.setdefault('orss_maps', {})
        if src in done: return done[src]
        eo = decode(image(s.pak.png(src), cache=False), s.pak.texinfo(src)['srgb']); e_t = bilinear(eo, o['tuv'])
        fill = s.orss_fill(o, eo, e_t) if o['fill'] is not None else None; eo = None
        oa = o.setdefault('orss_a', {})
        if src not in oa: oa[src] = s.orss_scale(u, src, e_t)
        ka = oa[src]; sa = np.array([1, 1, 1, ka], np.float32); val = 0; pu, pt = [], []
        for g in s.G:
            Z = s.zone(u, o, g); zt, hz, wz, zs = Z['zt'], Z['hz'], Z['wz'], Z['zs']; dz = zs(s.dx_orss); fz = zs(s.G[g]['fam']['orss'])
            lo = np.c_[e_t[:, :1], o['orss_l'][:, 1:]]
            lo[zt[hz], :1] = ((1 - wz) * e_t[zt, :1] + wz * fz[:, :1])[hz]; lo[zt[hz], 1:] = ((1 - wz) * dz[:, 1:] + wz * fz[:, 1:])[hz]
            if fill is not None: lo = o['wl'][:, None] * lo + (1 - o['wl'][:, None]) * fill
            if ka != 1.0: lo = lo * sa   # her alpha at the suit's level (the band's at the ring too)
            a = o['alpha'].copy(); a[zt] *= 1 - wz[:, 0]; val = val + (1 - a[:, None]) * lo + a[:, None] * e_t
            k = Z['mesh_of'](('ORSS Mask', src)); pu.append(o['V']['uv'][Z['rv_ok']][k]); pt.append(Z['band_at']('orss')[k] * (sa if ka != 1.0 else 1))
        done[src] = s.write(o, None, 'ORSS', src, val / len(s.G), 8, multi=multi, pins=(np.concatenate(pu), np.concatenate(pt), 'linear'))
        return done[src]

    def orss_scale(s, u, src, e_t):
        """The factor on her ORSS alpha for an ORSS source of the unit: 1, or on a master that reads the alpha at its own
        level (MA_Skin_NPC: EVE's suits about 0.23 where her plain skin on MA_Skin_EVE has 0.44) the suit's median over
        the covered texels against the plain skin's median at the reference body's vertices."""
        on = {m['orss_a'] for m in u['mis'] if m['tex'].get('ORSS Mask') == src}
        if on != {True}:
            if True in on: s.fail(f'{u["name"]}: {mi_name(src)} serves MIs whose masters read its alpha differently')
            return 1.0
        if 'orss_ref' not in s.__dict__:
            rt = (s.refv[0].get('ORSS Mask') or s.refv[1]['ORSS Mask'])[1]; im = decode(image(s.pak.png(rt), cache=False), s.pak.texinfo(rt)['srgb'])
            s.orss_ref = float(np.median(bilinear(im, s.eref['m']['uv'])[:, 3]))
        k = float(np.median(e_t[:, 3])) / s.orss_ref
        log(f'   ORSS {mi_name(src)}: alpha median {np.median(e_t[:, 3]):.4f} against EVE\'s plain skin {s.orss_ref:.4f}: her alpha times {k:.4f}')
        return k

    def orss_fill(s, o, eo, e_t):
        """ORSS of the holes: EVE's R, its G, B and A moved to her mean and spread around each hole (as the colour)."""
        hd = o['hd']; V = o['V']; band = hd['band']; lo = bilinear(s.dx_orss, hd['luv']); le = bilinear(eo, V['uv'][band])
        out = e_t.copy(); cvb = hd['cv'][band]
        for k in list(hd['holes']) + [None]:
            sel = (cvb == k) if k is not None else np.ones(len(cvb), bool)
            if k is not None and sel.sum() < 20: continue
            me, se, ml, sl = le[sel].mean(0), le[sel].std(0), lo[sel].mean(0), lo[sel].std(0)
            t = (hd['ct'] == k) if k is not None else ~np.isin(hd['ct'], [kk for kk in hd['holes'] if (cvb == kk).sum() >= 20])
            out[t, 1:] = ((e_t[t] - me) / np.maximum(se, 1e-3) * sl + ml)[:, 1:]
        return np.clip(out, 0, 1)

    def ring_vertices(s, o, ring):
        """The unit's skin vertices on the band ring (within RING_CM as landed) and the spot of each."""
        V = o['V']; near = np.nonzero(np.linalg.norm(V['PL'] - ring.mean(0), axis=1) < 20)[0]
        if not len(near): return np.zeros(0, int), np.zeros(0, int)
        d = np.linalg.norm(V['PL'][near][:, None] - ring[None], axis=2); k = d.min(1) < RING_CM
        return near[k], d.argmin(1)[k]

    def normal(s, o, g, src, Gd, zf, rings, multi, off):
        """EVE's normal map with the seam field: in the zone each texel's shading normal turns by w times the rotation
        that takes the suits' shading normal onto the band's at the ring (mean over the unit's suits, by angle). Her
        decision 4: a suit that SB itself draws past 6.09 degrees at the ring (EVE's face on it) and whose ring texels
        the agreeing suits cannot share within 6.09 - 0.25 gets a map of its own, the shared map with its own ring turn
        and pins in the zone (CH_P_EVE_07, 11, 26, 40). Every other suit is held within 6.09 - 0.25 on the shared map.
        Returns the shared map and the own map of each such mesh (by its index in o['ms'])."""
        En = image(s.pak.png(src), cache=False); SN = En.shape[0]; V, F = o['V'], o['F']; ring = Gd['ring']; rv, sp = rings
        if not len(rv): return src, {}   # no suit of this texture meets the band: EVE's own map
        mesh = V['mesh'][rv]; lim = LIM['deg'] - 0.25
        se = shading(V['NL'][rv], V['TL'][rv], V['w'][rv], V['uv'][rv], En); r = S.turn(se, Gd['tgt']['sh'][sp])
        Mi, _ = frame_inv(V['NL'][rv], V['TL'][rv], V['w'][rv]); want = lambda sh: S.unit(np.einsum('nij,nj->ni', Mi, sh))
        tm = want(Gd['tgt']['sh'][sp]); tr = [want(rw['tg']['sh'][sp]) for rw in Gd['rows']]   # the texel each ring vertex wants (group, rows)
        px = V['uv'][rv] * SN; cl = components(len(rv), [(i, j) for i in range(len(rv)) for j in np.nonzero(np.abs(px[i + 1:] - px[i]).max(1) < 0.75)[0] + i + 1])
        def agree(sel):   # trimmed mean: a suit whose ring turns 4 degrees off the others' is left to its own
            rot = np.zeros((len(ring), 3)); conf = np.zeros(len(rv), bool)
            for i in range(len(ring)):
                k = np.nonzero((sp == i) & sel)[0]
                if not len(k): continue
                keep = np.ones(len(k), bool)
                for _ in range(3):
                    m_ = r[k][keep].mean(0); keep = np.degrees(np.linalg.norm(r[k] - m_, axis=1)) < 4.0
                    if not keep.any(): keep = np.ones(len(k), bool); break
                rot[i] = r[k][keep].mean(0); conf[k[keep]] = True
            return rot, conf
        def target(k, kc):   # the pin of the ring vertices k (one UV): kc's mean wanted texel, moved the least toward any vertex and row of k past the limit
            t = S.unit(tm[kc].sum(0)); cand = np.concatenate([x[k] for x in tr]); a_ = np.radians(lim)
            for _ in range(40):
                a = np.arccos(np.clip(cand @ t, -1, 1)) - a_
                if a.max() <= 0: break
                j = a.argmax(); d = t - cand[j]; t = S.unit(cand[j] + d * a_ / max(np.arccos(np.clip(cand[j] @ t, -1, 1)), 1e-9))
            return t
        def pins(sel, conf):   # per UV (the suits' copies within 0.75 texel) the target of the vertices in sel
            pu, pt = [], []
            for c0 in np.unique(cl[sel]):
                k = np.nonzero((cl == c0) & sel)[0]; kc = k[conf[k]] if conf[k].any() else k; pu.append(V['uv'][rv][k[0]]); pt.append(target(k, kc))
            return np.array(pu).reshape(-1, 2), encode_n(np.array(pt).reshape(-1, 3))[:, :2], 'linear'
        if SN == o['SZ']: cy, cx = o['ty'], o['tx']
        else: cy, cx, _, _ = raster(V['uv'], F, SN)
        cov = np.zeros((SN, SN), bool); cov[cy, cx] = True
        def turn(img, tris, rot):   # the texels of tris in the zone turned from EVE's (and copied into the 16 texel gutter off the unit's islands)
            zone = Zone(ring, off, rot); ry, rx, rf, rb = raster(V['uv'], tris, SN); c = tris[rf]
            X = (rb[:, :, None] * V['PL'][c]).sum(1); k = zone.w(X) > 0; ry, rx, c, rb, X = ry[k], rx[k], c[k], rb[k], X[k]
            if not len(ry): return 0, 0.0
            Nn = (rb[:, :, None] * V['NL'][c]).sum(1); Tn = (rb[:, :, None] * V['TL'][c]).sum(1); ww = np.where((rb * V['w'][c]).sum(1) < 0, -1.0, 1.0)
            te = En[ry, rx]; x = te[:, 0] * 2 - 1; y = te[:, 1] * 2 - 1; t_e = np.stack([x, y, np.sqrt(np.clip(1 - x * x - y * y, 0, 1))], 1)
            Minv, M = frame_inv(Nn, Tn, ww); s_e = S.unit(np.einsum('nij,nj->ni', M, t_e))
            tp = S.unit(np.einsum('nij,nj->ni', Minv, S.rotate(s_e, zone.turn(X)))); tp[:, 2] = np.maximum(tp[:, 2], 0); tp = S.unit(tp)
            img[ry, rx] = encode_n(tp); zm = np.zeros((SN, SN), bool); zm[ry, rx] = True
            for _ in range(DIL): zm |= np.roll(zm, 1, 0) | np.roll(zm, -1, 0) | np.roll(zm, 1, 1) | np.roll(zm, -1, 1)
            gut = zm & ~cov
            if gut.any():   # within the dilation's 16 texels: each copies its covered texel, as write()'s dilation does
                if ('raster', SN) not in o.setdefault('dil', {}): o['dil'][('raster', SN)] = dil_index(cov)
                f = img.reshape(-1, 3); f[np.flatnonzero(gut)] = f[o['dil'][('raster', SN)][0][gut]]
            return len(ry), float(S.angle(t_e, tp).max())
        # her decision 4: which suits get a map of their own
        _, conf = agree(np.ones(len(rv), bool)); far = np.zeros(len(rv), bool)
        for c0 in np.unique(cl):
            k = np.nonzero(cl == c0)[0]; t = S.unit(tm[k[conf[k]] if conf[k].any() else k].sum(0))
            far[k] = np.max([np.arccos(np.clip(x[k] @ t, -1, 1)) for x in tr], 0) > np.radians(lim)
        own = []
        if s.face is not None:
            sbo = np.array([S.angle(se[j][None], s.face['sh'][sp[j]][None])[0] if sp[j] in s.face['sh'] else 0.0 for j in range(len(rv))])
            own = sorted((i for i in set(mesh[far].tolist()) if sbo[mesh == i].max() > LIM['deg']), key=lambda i: os.path.basename(o['ms'][i]['glb']))   # the plain mesh before its TypeB copies: an equal map takes its name
        sel = ~np.isin(mesh, own); rot, conf = agree(sel)
        out_meshes = sorted({o['ms'][i]['glb'].rsplit('/', 1)[1] for i in mesh[sel & ~conf]})
        if out_meshes:   # a suit left out: the ring turn moves toward its own just enough (alternating projections)
            rr = np.concatenate([S.turn(se, rw['tg']['sh'][sp]) for rw in Gd['rows']]); ss = np.tile(np.where(sel, sp, -1), len(Gd['rows']))
            for i in range(len(ring)):   # every row of the group counts
                k = np.nonzero(ss == i)[0]
                for _ in range(40 if len(k) else 0):
                    err = np.degrees(np.linalg.norm(rr[k] - rot[i], axis=1)) - lim
                    if err.max() <= 0: break
                    j = k[err.argmax()]; d = rot[i] - rr[j]; rot[i] = rr[j] + d * np.radians(lim) / np.linalg.norm(d)
            log(f'   {g} normal {mi_name(src)}: ring turned for the suits that agree; held within {lim:.2f} deg: {out_meshes}')
        img = En[..., :3].copy(); nz, tmax = turn(img, F[np.nonzero(zf)[0]], rot); base = img.copy()
        log(f'   {g} normal {mi_name(src)}: {nz} texels in the zone, turned up to {tmax:.2f} deg; ring rotation up to {np.degrees(np.linalg.norm(rot, axis=1)).max():.2f} deg')
        gp = s.write(o, g, 'N', src, img, 16, multi=multi, full=True, pins=pins(sel, conf)); img = None
        Fall = o.get('Fall', F); fm = V['mesh'][Fall[:, 0]]; wv = Zone(ring, off, rot).w(V['PL']) if own else None; maps = {}
        for i in own:   # the shared map with this mesh's own ring turn and pins in the zone
            ri, ci = agree(mesh == i); roti = np.where(np.isin(np.arange(len(ring)), sp[mesh == i])[:, None], ri, rot)
            tris = Fall[fm == i]; tris = tris[(wv[tris] > 0).any(1)]; im = base.copy(); nz, tmax = turn(im, tris, roti)
            nm = os.path.basename(o['ms'][i]['glb'])[:-4]
            maps[i] = s.write(o, g, 'N', src, im, 16, multi=multi, full=True, pins=pins(mesh == i, ci), own=nm); im = None
            log(f'   {g} normal {mi_name(src)} of {nm} alone: {nz} texels in the zone, turned up to {tmax:.2f} deg: {maps[i].rsplit("/", 1)[1]}')
        return gp, maps

    def write(s, o, g, kind, src, val, bits, srgb_tex=False, multi=False, full=False, pins=None, own='', size=None):
        """Writes one baked map at the size of the EVE texture it replaces, or at size (islands dilated by 16 texels at
        the size written, the rest pulled in) and records it in the manifest. g: its group; None for a map every group
        shares (its name has no group). val: per covered texel at the unit's size, or (full) the whole image at its own
        size. pins: (UVs, targets, space) of the ring vertices, pinned last (pin()). own: the mesh a normal map of its own
        serves (its name ends the asset's)."""
        info = s.pak.texinfo(src) if src else None; size = size or (info['size'][0] if info else o['SZ']); SZ = o['SZ']; gs_ = [g] if g else list(s.G)
        if size < 1024: size = min(1024, SZ)   # the EVE MI reads a small global texture there (T_Black_Linear): the design's 1024
        if full: img = val
        else:
            img = np.zeros((SZ, SZ, val.shape[1]), np.float32); cov = np.zeros((SZ, SZ), bool); img[o['ty'], o['tx']] = val; cov[o['ty'], o['tx']] = True
            img, cov = box_resize(img, cov, size)
            if ('box', size) not in o.setdefault('dil', {}): o['dil'][('box', size)] = dil_index(cov)
            img = dilate_with(img, cov, o['dil'][('box', size)])
        if pins is not None and len(pins[0]):
            img, left = pin(img, *pins)
            if left > 2e-3: s.fail(f'{o["name"]} {g or "shared"} {kind}: a ring vertex stays {left:.4f} off its target after the pin')
        if img.shape[0] != size: s.fail(f'{o["name"]} {kind}: written at {img.shape[0]}, the EVE texture is {size}')
        if kind == 'A' and info and info['format'] == 'PF_DXT5':   # a masked suit cuts its skin with this alpha (CH_P_EVE_55, 61)
            ea = image(s.pak.png(src), cache=False)[..., 3:]
            if ea.shape[:2] != img.shape[:2]: s.fail(f'{o["name"]} A: EVE\'s alpha is {ea.shape[0]}, the map {img.shape[0]}')
            else: img = np.concatenate([img[..., :3], ea], 2)
        asset = f'T_SBO_{g + "_" if g else ""}{o["name"]}_{kind}' + (f'_{mi_name(src)}' if multi and src else '') + (f'_{own}' if own else '')
        path = os.path.join(s.out, asset + '.png'); save_png(path, img, bits)
        base = info or s.pak.texinfo(s.man['units'][o['name']]['base'])
        # no LOD bias: the map is written at the size SB cooks the EVE texture to, its bias already applied (import_cook.py cooks 0)
        st = dict(format='PF_DXT5' if img.shape[2] == 4 and kind == 'A' else {'A': 'PF_DXT1', 'N': 'PF_BC5', 'ORSS': 'PF_DXT5', 'NCE': 'PF_DXT5'}[kind], srgb=kind == 'A',
                  compression='TC_Normalmap' if kind == 'N' else 'TC_Default', lod_group=base['lod_group'])
        sha = hashlib.sha256(open(path, 'rb').read()).hexdigest(); key = (sha, *st.values()); same = s.__dict__.setdefault('_sha', {}).get(key)
        # another group (no seam zone on this texture) or mesh (a TypeB copy) baked the same map with the same import
        # settings: one texture for both. Two sources with other settings (V02_F1's NC_E: Project10 and World) keep two
        if same:
            os.remove(path); gs = s.man['textures'][same]['groups']; gs += [x for x in gs_ if x not in gs]; return same
        rec = dict(file=path, kind=kind, group=g, groups=gs_, unit=o['name'], source=src, size=[int(img.shape[1]), int(img.shape[0])], sha256=sha)
        rec.update(st, mips=int(np.log2(img.shape[0])) + 1, source_settings=info)
        gp = s.plan['dest'] + '/' + asset; s.man['textures'][gp] = rec; s._sha[key] = gp
        return gp

    def mics(s, u, o, g, Gd, tex_out, own=None):
        """Manifest entries: one MIC per EVE skin MI of the unit for this group. A mesh with a normal map of its own
        (own: (normal source, mesh index) -> map) gets its own MIC per EVE MI it wears with that source: the same but its
        BaseNormal, keyed '<group>|<mesh>' under the EVE MI and '<mesh object path>|<EVE MI object path>' in the Lua map.
        Meshes whose own maps came out equal (a TypeB copy) share one."""
        mp = Pak.master_params(s.pak.get(Gd['master'], 'Material'))
        for m in u['mis']:
            nm = mi_name(m['path']); suffix = ('_' + m['path'].split('/')[-3]) if nm in s._dup else ''
            mic = f'{s.plan["dest"]}/MI_SBO_{g}_{nm}{suffix}'
            tex = {'BaseColor': tex_out['A']}   # by role, then named as the suit's master names them
            if 'BaseNormal' in m['tex']: tex['BaseNormal'] = tex_out[('N', m['tex']['BaseNormal'], False)]
            if 'ORSS Mask' in m['tex']: tex['ORSS Mask'] = tex_out[('ORSS', m['tex']['ORSS Mask'], False)]
            tex['MicroNormal'] = Gd['tex']['MicroNormal']
            if 'NC_E Mask' in m['tex']:
                nce = tex_out[('NCE', m['tex']['NC_E Mask'], m['glow'])]
                # no map baked: what her material reads (her chain's NC_E, else MA_Skin_EVE's default T_Black_Linear). Not the
                # suit master's own default: MA_Skin_NPC's is CH_P_EVE_Head_NCSE, a mask of EVE's head
                tex['NC_E Mask'] = nce if nce else Gd['tex'].get('NC_E Mask') or mp['NC_E Mask'][1]
            sc = {k: v[1] for k, v in Gd['vals'].items() if v[0] == 'S' and k in mp and k in m['mp']}; sc.update(m['values'])
            for t, (src, suit, ref) in m['ratio'].items(): sc[t] = suit * (Gd['vals'][src][1] if src in Gd['vals'] else mp[src][1]) / ref
            e = dict(mic=mic, object=objpath(mic), parent=m['path'], parent_object=objpath(m['path']), parent_master=m['master'],
                     chain=m['chain'], family_mi=Gd['G']['mi'], rows=[r['name'] for r in Gd['rows']], glow=m['glow'], scalars=dict(sorted(sc.items())),
                     vectors={k: v[1] for k, v in sorted(Gd['vals'].items()) if v[0] == 'V' and k in mp and k in m['mp']},
                     textures={m['roles'][k]: x for k, x in tex.items()}, association='GlobalParameter', index=-1, profile=Gd['profile'], override_profile=True, reset={})
            if any(k != x for k, x in m['roles'].items()): e['roles'] = {k: x for k, x in m['roles'].items() if x}   # role to parameter name
            for k, kind in sorted(m['reset'].items()):   # her chain's value, else the master default (hers, then the suit's)
                val = Gd['vals'][k][1] if k in Gd['vals'] else (mp[k][1] if k in mp else m['mp'][k][1])
                e[{'S': 'scalars', 'V': 'vectors', 'T': 'textures'}[kind]][k] = val; e['reset'][k] = val
            s.man['mics'].setdefault(m['path'], {})[g] = e
            s.man['lua'].setdefault(g, {})[objpath(m['path'])] = objpath(mic)
            mine = [(i, x) for (n, i), x in sorted((own or {}).items()) if n == m['tex'].get('BaseNormal')
                    and [o['ms'][i]['glb'], o['ms'][i]['slot']] in [list(q) for q in m['meshes']]]
            for x in sorted({x for _, x in mine}):
                ids = sorted((i for i, y in mine if y == x), key=lambda i: os.path.basename(o['ms'][i]['glb'])); meshes = [game_path(o['ms'][i]['glb']) for i in ids]
                if None in meshes: s.fail(f'{nm} {g}: a mesh with its own normal map has no game path: {[o["ms"][i]["glb"] for i in ids]}'); continue
                own_mic = f'{mic}_{os.path.basename(o["ms"][ids[0]]["glb"])[:-4]}'
                s.man['mics'][m['path']][f'{g}|{os.path.basename(o["ms"][ids[0]]["glb"])[:-4]}'] = dict(
                    e, mic=own_mic, object=objpath(own_mic), meshes=meshes, textures=dict(e['textures'], **{m['roles']['BaseNormal']: x}))
                for p in meshes: s.man['lua'][g][f'{p}|{objpath(m["path"])}'] = objpath(own_mic)

    # ---- self-checks of one unit and group, on the files as written ----
    def checks(s, u, o, g, Gd, tex_out, rings, a, pre, wz, zt, res, own=None):
        V = o['V']; rv, sp = rings; fails = []; omaps = own or {}
        def img(gp, dec=None):
            f = s.man['textures'][gp]['file'] if gp in s.man['textures'] else s.pak.png(gp); im = image(f, cache=False)
            return np.c_[lin(im[..., :3].reshape(-1, 3)), im[..., 3:].reshape(-1, 1)].reshape(im.shape) if dec == 'srgb' else im
        A = img(tex_out['A'], 'srgb')
        # the seam with each row's band, per suit with the ring: each suit ring vertex against the band vertices of its
        # spot (her UV seams split 3 spots: the nearest one counts), on the suit's own normal map when it has one. SB's own
        # seam (EVE's face on that suit) is logged only: every suit must stay within 6.09 degrees (her decision 4)
        res['seam'] = {}; rv_all = rv; Ae = image(s.pak.png(u['base']), cache=False)
        if not len(rv_all): log(f'   seam {g}: no suit of {o["name"]} meets the band ring, no seam')
        for m in u['mis']:
            mids = [i for i, x in enumerate(o['ms']) if [x['glb'], x['slot']] in [list(q) for q in m['meshes']]]
            if not len(rv_all): continue
            # a map the suit's master lacks (MA_Skin_Masking: ORSS, NC_E) has no seam to keep; an alpha at the suit's level
            # is compared at that level
            Ni = img(tex_out[('N', m['tex']['BaseNormal'], False)]); Oi = img(tex_out[('ORSS', m['tex']['ORSS Mask'], False)]) if 'ORSS Mask' in m['tex'] else None
            ng = tex_out[('NCE', m['tex']['NC_E Mask'], m['glow'])] if 'NC_E Mask' in m['tex'] else None; Ei = img(ng) if ng else None
            En = image(s.pak.png(m['tex']['BaseNormal']), cache=False); sa = np.array([1, 1, 1, o.get('orss_a', {}).get(m['tex'].get('ORSS Mask'), 1.0)])
            for i in mids:
                k = V['mesh'][rv_all] == i; vv, ss_ = rv_all[k], sp[k]
                if not len(vv): continue
                uv = V['uv'][vv]; c = lab(bilinear(A, uv)[:, :3]); nce = bilinear(Ei, uv) if Ei is not None else np.zeros((len(vv), 4))
                orss = bilinear(Oi, uv) if Oi is not None else None
                on = omaps.get((m['tex']['BaseNormal'], i)); sh = shading(V['NL'][vv], V['TL'][vv], V['w'][vv], uv, img(on) if on else Ni); nn = 3 if m['glow'] else 4
                line = dict(spots=int(len(set(ss_.tolist()))), vertices=int(len(vv)))
                if s.face is not None:   # SB's own: EVE's face on this suit with EVE's maps
                    fk = np.array([j in s.face['col'] for j in ss_])
                    if fk.any():
                        es = shading(V['NL'][vv][fk], V['TL'][vv][fk], V['w'][vv][fk], uv[fk], En)
                        own = S.angle(es, np.array([s.face['sh'][j] for j in ss_[fk]]))
                        ode = de2000(lab(lin(bilinear(Ae, uv[fk])[:, :3])), lab(np.array([s.face['col'][j] for j in ss_[fk]])))
                        line.update(own_deg_p50=float(np.median(own)), own_deg_max=float(own.max()), own_dE_p50=float(np.median(ode)), own_dE_max=float(ode.max()))
                lim_deg = LIM['deg']
                for r in Gd['rows']:
                    dE = np.array([de2000(c[j][None], lab(r['tgv'][q]['col'])).min() for j, q in enumerate(ss_)])
                    dO = np.array([np.abs(orss[j][None] - r['tgv'][q]['orss'] * sa).max(1).min() if orss is not None else 0.0 for j, q in enumerate(ss_)])
                    dN = np.array([np.abs(nce[j][None, :nn] - r['tgv'][q]['nce'][:, :nn]).max(1).min() if 'NC_E Mask' in m['tex'] else 0.0 for j, q in enumerate(ss_)])
                    an = np.array([S.angle(sh[j][None], r['tgv'][q]['sh']).min() for j, q in enumerate(ss_)])
                    ln = dict(line, dE_p50=float(np.median(dE)), dE_max=float(dE.max()), orss_max=float(dO.max()), nce_max=float(dN.max()),
                              deg_p50=float(np.median(an)), deg_max=float(an.max()), deg_limit=lim_deg)
                    res['seam'][f'{o["ms"][i]["glb"].rsplit("/", 1)[1][:-4]} {mi_name(m["path"])} {r["name"]}'] = ln
                    # the ORSS is one map for every group: its ring error is reported (orss_doubtful()), it fails nothing
                    res['orss_ring_max'] = max(res.get('orss_ring_max', 0.0), ln['orss_max'])
                    bad = (ln['dE_p50'] > LIM['de_p50'] or ln['dE_max'] > LIM['de_max'] or ln['nce_max'] > LIM['mask'] or ln['deg_max'] > lim_deg)
                    log(f'   seam {g} {o["ms"][i]["glb"].rsplit("/", 1)[1][:-4]} ({mi_name(m["path"])}) / {r["name"]}: {ln["spots"]} spots: colour dE2000 '
                        f'p50 {ln["dE_p50"]:.2f} max {ln["dE_max"]:.2f}; ORSS {ln["orss_max"]:.4f}; NC_E {ln["nce_max"]:.4f}; shading p50 {ln["deg_p50"]:.2f} '
                        f'max {ln["deg_max"]:.2f} deg' + (f' (SB\'s own seam here: {line["own_deg_p50"]:.2f} / {line["own_deg_max"]:.2f} deg, colour '
                        f'{line["own_dE_p50"]:.2f} / {line["own_dE_max"]:.2f})' if 'own_deg_max' in line else '') + (' FAIL' if bad else '')
                        + (' (shared ORSS: doubtful)' if ln['orss_max'] > LIM['mask'] else ''))
                    if bad: fails.append(f'seam {o["ms"][i]["glb"].rsplit("/", 1)[1][:-4]} / {r["name"]}')
        Ni = Oi = Ei = En = Ae = None
        ty, tx = o['ty'], o['tx']; sub = np.random.default_rng(0).permutation(len(ty))[:500000]; out = A[ty[sub], tx[sub], :3]
        # paint kept: painted texels are EVE's, the others the skin. The paint is found again on the output
        nz = np.ones(len(a), bool); nz[zt[wz[:, 0] > 0]] = False; a, pre, nz = a[sub], pre[sub], nz[sub]   # half a million texels at most
        ev = lab(o['eve_col'][sub]); ol = lab(out); pl = lab(np.clip(pre, 0, 1))
        p1 = (a >= 0.99) & nz; p0 = (a <= 0.01) & nz
        k1 = float((de2000(ol[p1], ev[p1]) < 1).mean()) if p1.any() else 1.0; k0 = float((de2000(ol[p0], pl[p0]) < 1).mean()) if p0.any() else 1.0
        dist = nz & (de2000(ev, pl) > 6) & ((a >= 0.99) | (a <= 0.01)); after = de2000(ol, pl) > 5; before = a > 0.5   # the ramp's soft edge left out
        iou = float((after & before & dist).sum() / max(1, ((after | before) & dist).sum())) if (before & dist).any() else 1.0
        res['paint'] = dict(painted=int(p1.sum()), kept=k1, skin=int(p0.sum()), skin_kept=k0, iou=iou)
        log(f'   paint {g}: {int(p1.sum())} painted texels, {100 * k1:.2f} % equal EVE\'s; {int(p0.sum())} skin texels, {100 * k0:.2f} % equal the bake; '
            f'paint mask after against before IoU {iou:.4f}')
        if k1 < 0.999 or k0 < 0.999 or iou < 0.98: fails.append('paint not kept')
        # per region: the baked mean against her texture's at the same matches (centre samples)
        if g == next(iter(s.G)):
            h = np.nonzero((o['tst'][sub] > 0) & (o['wl'][sub] >= 1) & (a <= 0.01) & nz)[0][:300000]
            if len(h):
                hs = sub[h]; R = V['R'][o['F'][o['tf'][hs]][np.arange(len(hs)), o['tb'][hs].argmax(1)]]
                ctr = bilinear(s.dx_base, o['luv'][hs]); worst = 0.0
                for rg in np.unique(R):
                    q = R == rg
                    if q.sum() < 50: continue
                    d = float(de2000(lab(out[h][q].mean(0)), lab(ctr[q].mean(0)))); worst = max(worst, d)
                res['region_worst_dE'] = worst; log(f'   regions: baked mean against her texture at the same matches, worst dE2000 {worst:.3f}')
                if worst > LIM['region']: fails.append(f'region mean off by {worst:.2f}')
            # navel and nipples found again in the baked colour
            er = s.plan['eve_ref']
            if [er['glb'], er['slot']] in u['meshes'] or (er['glb'], er['slot']) in map(tuple, u['meshes']):
                m = s.eref['m']; W = land(m, s.WL)[3]
                EB = landmarks(s.eref['PL'], s.eref['R'], W, None, eve=True, tex=(m['uv'], m['F'], A[..., :3])); res['refind'] = {}
                for k in ('navel', 'nipple L', 'nipple R'):
                    if EB.get(k) is not None and s.eref['EL'].get(k) is not None:
                        d = float(np.linalg.norm(EB[k] - s.eref['EL'][k])); res['refind'][k] = d
                        log(f'   {k} found again in the bake {d:.3f} cm from EVE\'s'); 
                        if d > LIM['refind']: fails.append(f'{k} found {d:.2f} cm away')
        # coverage: every covered texel has a rule
        if o['fill'] is None and (o['tst'] == 0).any(): fails.append(f'{int((o["tst"] == 0).sum())} texels have no match and no fill')
        for f in fails: s.fail(f'{o["name"]} {g}: {f}')
        res['fails'] = fails

    # ---- painted skin in cloth textures (lane c2 of phase C, her decisions 5 to 9) ----
    def cloth_units(s):
        """The plan's cloth base colour textures (plan 'cloth': texture, its MIs with the meshes and slots that wear them
        and the MI's own skin mask if it has one: texture parameter, channel, above or below 0.5). Per MI its chain, the
        base colour parameters (cloth_params) and the mask texture."""
        out = []
        for e in s.plan.get('cloth') or []:
            mis = []
            for m in e['mis']:
                try: ch = s.pak.chain(m['path']); params, ssp = cloth_params(s.pak, m['path'], e['texture'])
                except (ValueError, KeyError) as x: s.fail(f'{mi_name(e["texture"])}: {m["path"]}: {x}'); continue
                if not params: s.fail(f'{m["path"]}: no parameter of its chain or master reads {mi_name(e["texture"])}'); continue
                mask = None
                if m.get('mask'):
                    v, mp, _ = s.pak.resolved(m['path']); p = m['mask']['param']; t = (v.get(p) or mp.get(p) or (None, None))[1]
                    if not t: s.fail(f'{m["path"]}: no mask texture {p}'); continue
                    mask = dict(m['mask'], texture=t)
                mis.append(dict(path=ch[0]['Package'], master=ch[-1]['Package'], chain=[o['Package'] for o in ch], meshes=m['meshes'], params=params, ssp=ssp, mask=mask))
            if mis: out.append(dict(base=e['texture'], name=mi_name(e['texture']), mis=mis))
        return out

    def route_b(s, png, g):
        """Her skin on EVE's plain layout as this run baked it for group g (the plain unit whose base colour is png):
        the written file, None when the run did not bake that unit."""
        for u in s.man['units'].values():
            if u.get('kind') != 'cloth' and s.pak.png(u['base']) == png:
                gp = u.get('groups', {}).get(g, {}).get('maps', {}).get('A')
                return s.man['textures'][gp]['file'] if gp in s.man['textures'] else None
        return None

    def bake_cloth(s, cu):
        """One cloth base colour texture. Its slots are rastered and landed on her joints. Each covered texel gets its
        plain EVE skin match (CH_P_EVE_63's V02 skin within 3 cm, in the plain tone the texture matches best); a texel
        without one stays the cloth's. The skin mask: per MI its own mask when it holds 95 % of the grown colour mask on
        the MI's slots, else the grown colour mask (seeds: skinbake's paint test inverted, raw dE2000 under 10; grown at
        1024 through neighbours under dE2000 2 with the hue and chroma gate); only texels with a match, 2 px gaps at 4096
        closed; skin hidden under other cloth included (her decision 9). Her colour by route B: the group's bake of the
        plain layout read at the match, times the tone field T (her decisions 5 and 6), blended in by the ramp on the
        tone-corrected difference. Only the base colour changes: the cloth's ORM, masks and normal stay. Outside the
        changed texels the map is the cloth texture byte for byte, its DXT5 alpha too. The groups share one map when
        their maps come out equal (no skin of the texture in a seam zone)."""
        t0 = time.time(); name = cu['name']; pak = s.pak; C = CLOTH; er = s.plan['eve_ref']
        V = collections.defaultdict(list); F = []; fmi = []; off = 0
        for i, m in enumerate(cu['mis']):
            for glb, slot in m['meshes']:
                mm = glb_slots(glb, {slot.lower()})
                if mm is None: s.fail(f'{name}: no slot {slot} in {glb}'); continue
                PL, NL, _, Wl = land(mm, s.WL)
                for k, x in (('PL', PL), ('NL', NL), ('uv', mm['uv']), ('Pb', mm['P']), ('R', regions(PL, mm['names'], mm['w'], Wl))): V[k].append(x)
                F.append(mm['F'] + off); fmi.append(np.full(len(mm['F']), i)); off += len(PL)
        if not F: return
        V = {k: np.concatenate(x) for k, x in V.items()}; F = np.concatenate(F); fmi = np.concatenate(fmi)
        r = np.round(V['uv'][F] * 1e6).astype(np.int64); key = np.sort(r[..., 0] * 1000000000 + r[..., 1], 1)
        Fk = F[np.sort(np.unique(key, axis=0, return_index=True)[1])]   # one triangle per place in the UV square
        A = image(pak.png(cu['base']), cache=False); SZ = A.shape[0]
        ty, tx, tf, tb = raster(V['uv'], Fk, SZ); n = len(ty); ty, tx, tf = ty.astype(np.int32), tx.astype(np.int32), tf.astype(np.int32)
        a3 = 0.5 * np.linalg.norm(np.cross(V['Pb'][Fk[:, 1]] - V['Pb'][Fk[:, 0]], V['Pb'][Fk[:, 2]] - V['Pb'][Fk[:, 0]]), axis=1)
        du = V['uv'][Fk[:, 1:]] - V['uv'][Fk[:, :1]]; cm2 = (a3 / np.maximum(0.5 * np.abs(du[:, 0, 0] * du[:, 1, 1] - du[:, 0, 1] * du[:, 1, 0]) * SZ * SZ, 1e-9))[tf]
        cov = []   # the texels each MI's slots cover (MIs on one texture can share UV places)
        for i in range(len(cu['mis'])):
            gr = np.zeros((SZ, SZ), bool); y_, x_, _, _ = raster(V['uv'], F[fmi == i], SZ); gr[y_, x_] = True; cov.append(gr[ty, tx]); gr = None
        log(f'== {name} (cloth): {len(cu["mis"])} MIs, {len(V["PL"])} vertices, {len(F)} triangles, {len(Fk)} places in UV; {n} texels at {SZ}')
        # the plain EVE skin match within 3 cm and the plain tone the texture paints over
        if 'cloth_ref' not in s.__dict__:
            m = glb_slots(er['glb'], {er['slot'].lower()}); PL, NL, _, _ = land(m, s.WL); s.cloth_ref = (Surface(PL, NL, m['uv'], m['F']), [er['base']])
            for b_, (glb, slot) in sorted(getattr(s, 'plains', {}).items()):
                p = pak.png(b_)
                if p != er['base'] and same_layout(m, glb_slots(glb, {slot.lower()})): s.cloth_ref[1].append(p)
        R, pngs = s.cloth_ref
        def fb(X, NX): d, t, b = R.closest(X, NX, maxd=C['near']); return np.where(d < C['near'], 1, 0), t, b
        st, t, b = fb(V['PL'], V['NL']); puv, pst, _, _ = texel_map(R, dict(PL=V['PL'], NL=V['NL'], uv=V['uv']), Fk, tf, tb, st, t, b, 1, SZ, fb)
        ok = pst > 0; pst = None; el = lab(lin(A[ty, tx, :3])); ki = np.nonzero(ok)[0]; ki = ki[np.random.default_rng(0).permutation(len(ki))[:200000]]
        best, share = best_plain(el[ki], [lab(lin(bilinear(image(p, cache=False), puv[ki])[:, :3])) for p in pngs]); png = pngs[best]
        plain = lin(bilinear(image(png, cache=False), puv)[:, :3]); pl = lab(plain)
        # seeds: skinbake's paint test inverted (reads as the plain skin once its smooth tone change is out), raw dE2000 under 10
        pa = paint_alpha(el, pl, ok, ty, tx, SZ); raw = np.full(n, np.inf, np.float32)
        for c0 in range(0, n, 1000000): raw[c0:c0 + 1000000] = de2000(el[c0:c0 + 1000000], pl[c0:c0 + 1000000])
        seeds = ok & (pa < 0.5) & (raw < C['raw']); pa = raw = el = pl = None
        Gs = min(C['grid'], SZ); k = SZ // Gs; sg = np.zeros((Gs, Gs), bool); og = np.zeros((Gs, Gs), bool)
        sg[ty[seeds] // k, tx[seeds] // k] = True; og[ty[ok] // k, tx[ok] // k] = True
        grown_g, steps = grow_skin(lab(lin(A[..., :3].reshape(Gs, k, Gs, k, 3).mean((1, 3)))), sg, og); grown = grown_g[ty // k, tx // k] & ok
        # per MI: its own mask when it holds 95 % of the grown skin on its slots, else the grown skin
        uvt = np.stack([(tx + 0.5) / SZ, (ty + 0.5) / SZ], 1).astype(np.float32); skin = np.zeros(n, bool); rep = {}
        for i, m in enumerate(cu['mis']):
            c = cov[i]; use = grown & c; rp = dict(source='grown colour mask', grown_cm2=round(float(cm2[use].sum()), 1))
            if m['mask']:
                own = np.zeros(n, bool); v = bilinear(image(pak.png(m['mask']['texture']), cache=False), uvt[c])[:, 'RGBA'.index(m['mask']['channel'])]
                own[c] = (v > 0.5) if m['mask'].get('above', True) else (v < 0.5); own &= ok; take, held = pick_mask(use, own, cm2)
                rp.update(mask=f'{m["mask"]["param"]} {mi_name(m["mask"]["texture"])} {m["mask"]["channel"]} {">" if m["mask"].get("above", True) else "<"} 0.5',
                          holds=round(held, 4), own_cm2=round(float(cm2[own].sum()), 1))
                if take: use = own; rp['source'] = 'its own mask'
            skin |= use; rep[m['path']] = rp
        gr = np.zeros((SZ, SZ), bool); gr[ty[skin], tx[skin]] = True
        skin = close(gr, max(1, int(round(CLOSE_PX * SZ / 4096))))[ty, tx] & ok; gr = None
        log(f'   plain tone {mi_name(png)[:-4]} ({", ".join(f"{mi_name(p)[:-4]} {100 * x:.1f} %" for p, x in zip(pngs, share))} within dE2000 4); '
            f'{int(ok.sum())} texels within {C["near"]} cm of EVE skin, {int(seeds.sum())} seeds, grown {int(grown.sum())} in {steps} steps, skin {int(skin.sum())} '
            f'({cm2[skin].sum():.0f} cm2); ' + '; '.join(f'{mi_name(p)}: {x["source"]}' + (f' ({x["mask"]} holds {100 * x["holds"]:.1f} %)' if 'mask' in x else '') for p, x in rep.items()))
        # her colour: route B times the tone field, per group
        ks = np.nonzero(skin)[0]; cl = lin(A[ty[ks], tx[ks], :3]); pk = plain[ks]; T, w = tone_field(cl, pk, ty[ks], tx[ks], SZ); ch = w > 0
        if not ch.any(): log(f'   {name}: no painted skin to change, left out'); s.man['skipped'].append(dict(mi=cu['base'], reason='no painted skin found')); return
        outs, lbs = {}, {}
        for g in s.G:
            f = s.route_b(png, g)
            if f is None: s.fail(f'{name}: route B needs {mi_name(png)[:-4]} baked for {g} in this run'); return
            lbs[g] = lin(bilinear(image(f, cache=False), puv[ks])[:, :3])
            outs[g] = np.round(srgb((1 - w[:, None]) * cl + w[:, None] * lbs[g] * T) * 255).astype(np.uint8)
        g0 = next(iter(s.G)); shared = all(np.array_equal(outs[g][ch], outs[g0][ch]) for g in s.G)
        o = dict(name=name, SZ=SZ); s.man['units'][name] = dict(kind='cloth', base=cu['base'], mis=[m['path'] for m in cu['mis']],
            meshes=[gs for m in cu['mis'] for gs in m['meshes']], plain=png, masks=rep, shared=shared, groups={},
            coverage=dict(texels=n, near=int(ok.sum()), seeds=int(seeds.sum()), grown=int(grown.sum()), growth_steps=steps, skin=int(skin.sum()),
                          skin_cm2=round(float(cm2[skin].sum()), 1), changed=int(ch.sum())),
            tone=dict(p50=np.median(T, 0).round(3).tolist() if len(T) else [], low=int((T <= C['clamp'][0]).any(1).sum()), high=int((T >= C['clamp'][1]).any(1).sum())))
        maps = {}
        for g in ([None] if shared else list(s.G)):
            img = A[..., :3].copy(); img[ty[ks[ch]], tx[ks[ch]]] = outs[g or g0][ch] / 255.0
            gp = s.write(o, g, 'A', cu['base'], img, 8, srgb_tex=True, full=True)
            if g is None: maps = {x: gp for x in s.G}
            else: maps[g] = gp
            if g in (None, g0): s.cloth_sheet(cu, A, img, ty, tx, SZ, ok, grown, skin, rep, g0)
            img = None
        s.cloth_checks(o, A, ty, tx, ks, w, T, lbs, maps, V['R'][Fk[tf[ks], tb[ks].argmax(1)]])
        on = [bool((cov[i][ks[ch]]).any()) for i in range(len(cu['mis']))]
        s.cloth_mics(cu, maps, on)
        log(f'   {name}: {int(ch.sum())} texels changed, tone field p50 {s.man["units"][name]["tone"]["p50"]}, '
            + ('one map for every group' if shared else 'a map per group (skin in a seam zone)') + f'; {time.time() - t0:.0f} s')
        _IM.clear()

    def cloth_checks(s, o, A, ty, tx, ks, w, T, lbs, maps, reg):
        """Self-check on the files as written: outside the changed texels the cloth texture byte for byte (RGB and the
        DXT5 alpha); where the change has its full weight, per body region the mean of the map over T within dE2000 0.5
        of her plain bake (route B) there."""
        SZ = o['SZ']; res = {}; k = np.nonzero(w > 0)[0]; k1 = np.nonzero(w >= 0.999)[0]
        orig = np.round(A * 255).astype(np.uint8); chg = np.zeros((SZ, SZ), bool); chg[ty[ks[k]], tx[ks[k]]] = True
        for g, gp in maps.items():
            if gp in res: continue
            got = np.round(image(s.man['textures'][gp]['file'], cache=False) * 255).astype(np.uint8); fails = []
            if got.shape != orig.shape: fails.append(f'written {got.shape[:2]}, the cloth texture is {orig.shape[:2]}')
            else:
                if not np.array_equal(got[..., :3][~chg], orig[..., :3][~chg]): fails.append(f'{int((got[..., :3] != orig[..., :3]).any(2)[~chg].sum())} texels outside the skin changed')
                if s.man['textures'][gp]['format'] == 'PF_DXT5' and not np.array_equal(got[..., 3], orig[..., 3]): fails.append('the DXT5 alpha changed')
            worst = 0.0
            if len(k1) and got.shape == orig.shape:
                q_ = lin(got[ty[ks[k1]], tx[ks[k1]], :3] / 255.0) / T[k1]
                for rg in np.unique(reg[k1]):
                    q = reg[k1] == rg
                    if q.sum() >= 50: worst = max(worst, float(de2000(lab(q_[q].mean(0)), lab(lbs[g][k1][q].mean(0)))))
            if worst > LIM['region']: fails.append(f'region mean off by {worst:.2f}')
            res[gp] = dict(worst_region_dE=round(worst, 3), fails=fails)
            log(f'   check {mi_name(gp)}: ' + ('; '.join(fails) if fails else 'outside the skin the cloth texture byte for byte')
                + f'; per region the map over T against her plain bake: worst dE2000 {worst:.3f}')
            for x in fails: s.fail(f'{o["name"]} {mi_name(gp)}: {x}')
        s.man['units'][o['name']]['checks'] = res

    def cloth_mics(s, cu, maps, on):
        """One MIC per cloth MI with skin changed on its slots and per group, parent the cloth MI: its base colour
        parameters by exact ParameterInfo set to the baked map, the group's subsurface profile where the MI overrides one
        (01_Body_Layered, 06_Stocking, 06_Stocking_Temp01). Nothing else: her skin values are MA_Skin_EVE names the cloth
        masters lack. The Lua key is the cloth MI's object path. A MIC that sets a layer parameter (Raven's) goes on the
        doubtful list for her game test."""
        for m, has in zip(cu['mis'], on):
            nm = mi_name(m['path'])
            if not has: log(f'   {nm}: no skin changed on its slots, no MIC'); continue
            for g, Gd in s.G.items():
                mic = f'{s.plan["dest"]}/MI_SBO_{g}_{nm}'
                e = dict(mic=mic, object=objpath(mic), parent=m['path'], parent_object=objpath(m['path']), parent_master=m['master'], chain=m['chain'],
                         kind='cloth', unit=cu['name'], family_mi=Gd['G']['mi'], rows=[r['name'] for r in Gd['rows']], glow=False, scalars={}, vectors={},
                         textures={p[0]: maps[g] for p in m['params']}, params=[dict(name=p[0], association=p[1], index=p[2]) for p in m['params']],
                         association=m['params'][0][1], index=m['params'][0][2], profile=Gd['profile'] if m['ssp'] else '', override_profile=bool(m['ssp']),
                         reset={}, roles={'BaseColor': m['params'][0][0]})
                s.man['mics'].setdefault(m['path'], {})[g] = e; s.man['lua'].setdefault(g, {})[objpath(m['path'])] = objpath(mic)
            log(f'   {nm}: MICs on {mi_name(m["master"])}, base colour ' + ', '.join(f'{p[0]} ({p[1]} {p[2]})' for p in m['params'])
                + (', her subsurface profile' if m['ssp'] else ''))
            if any(p[1] != 'GlobalParameter' for p in m['params']):   # no MIC of SBO sets one yet: her game test shows it
                s.man.setdefault('doubtful', []).append(dict(unit=cu['name'], mi=m['path'], check='a cloth MIC sets its base colour as a layer parameter (not seen in game)'))

    def cloth_sheet(s, cu, A, img, ty, tx, SZ, ok, grown, skin, rep, g):
        """The mask review sheet of a cloth texture: the texture, its skin mask (magenta: replaced; cyan: grown colour
        mask an MI's own mask left out; dark blue: no slot or no EVE skin within 3 cm) and the result for group g."""
        from PIL import Image, ImageDraw
        P = min(1024, SZ); k = SZ // P; pool = lambda a: a.reshape(P, k, P, k, -1).mean((1, 3))
        def grid(sel): gr = np.zeros((SZ, SZ), bool); gr[ty[sel], tx[sel]] = True; return gr.reshape(P, k, P, k).any((1, 3))
        tex = pool(A[..., :3]); on, gw, sk = grid(ok), grid(grown), grid(skin)
        mid = np.where(on[..., None], tex * 0.6, tex * 0.3 + [0, 0, 0.3]); mid[gw & ~sk] = [0, 1, 1]; mid[sk] = [1, 0, 1]
        lines = [f'{cu["name"]}: texture | skin mask (magenta replaced, cyan grown colour mask left out, dark blue no slot or no EVE skin within 3 cm) | result ({g})']
        lines += [f'{mi_name(p)}: {x["source"]}' + (f' ({x["mask"]}, holds {100 * x["holds"]:.1f} % of the grown skin)' if 'mask' in x else '') for p, x in rep.items()]
        im = Image.new('RGB', (3 * P, P + 14 * len(lines) + 8), (20, 20, 24)); d = ImageDraw.Draw(im)
        for j, a in enumerate((tex, mid, pool(img))): im.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), (j * P, 14 * len(lines) + 8))
        for j, t in enumerate(lines): d.text((6, 4 + 14 * j), t, fill=(230, 230, 230))
        os.makedirs(os.path.join(s.out, 'masks'), exist_ok=True); im.save(os.path.join(s.out, 'masks', f'{cu["name"]}-mask.png'))

# ---- contact sheet: suits worn on her body with the baked maps, her band and her face ----
def render(parts, view, size, light):
    """Orthographic render, nearest first. parts: dicts of P (UE cm), F, uv, N, T, w, base (linear RGB image),
    normal (image or None). view: (right, up, toward the camera) unit vectors and the centre and the width in cm."""
    rt, up, fw, c, wcm = view; img = np.full((size, size, 3), 0.18, np.float32); zb = np.full((size, size), -np.inf)
    for p in parts:
        d = p['P'] - c; sx = (d @ rt) / wcm + 0.5; sy = 0.5 - (d @ up) / wcm; dep = -(d @ fw)
        ry, rx, rf, rb = raster(np.stack([sx, sy], 1), p['F'], size, depth=dep, wrap=False)
        if not len(ry): continue
        z = -(rb * dep[p['F'][rf]]).sum(1); k = z > zb[ry, rx]; ry, rx, rf, rb, z = ry[k], rx[k], rf[k], rb[k], z[k]
        c3 = p['F'][rf]; at = lambda a: (rb[:, :, None] * a[c3]).sum(1); uv = at(p['uv']); N = at(p['N']); T = at(p['T'])
        w = np.where((rb * p['w'][c3]).sum(1) < 0, -1.0, 1.0)
        n = shading(N, T, w, uv, p['normal']) if p.get('normal') is not None else S.unit(N)
        col = bilinear(p['base'], uv)[:, :3] * p.get('tint', 1.0)
        img[ry, rx] = srgb(col * (0.3 + 0.8 * np.clip(n @ light, 0, 1))[:, None]); zb[ry, rx] = z
    return img
def sheet(plan, out, png, g, suits):
    """One contact sheet for group g: per suit a front view, a back view and a close view of the neck, worn on her
    first row's body joints with the maps of out/manifest.json; her band and her face as built."""
    from PIL import Image, ImageDraw
    mf = os.path.join(out, 'manifest.json'); mf = mf if os.path.exists(mf) else os.path.join(out, 'manifest-only.json')
    man = json.load(open(mf)); pak = Pak(plan['json'], plan['export'])
    G = plan['groups'][g]; row = G['rows'][0]; slot = G['slot']
    body = glb_slots(row['body'], {slot.lower()}); WL = body['W']
    fam = Pak.values(pak.get(G['mi'], 'MaterialInstanceConstant')); tint = np.array(fam['BaseTint'][1][:3]) if 'BaseTint' in fam else 1.0
    bm = S.fbx_mesh(row['band'], slot); band = dict(P=bm['P'], F=bm['tris'], uv=bm['uv'], N=bm['N'], T=bm['T'], w=bm['w'],
                                                  base=lin(image(pak.png(fam['BaseColor'][1]))[..., :3]), normal=image(pak.png(fam['BaseNormal'][1])), tint=tint)
    parts0 = [band]
    if row.get('face'):   # her face skin as built: its glb, slot, maps and tint named in the plan's row
        fm = glb_slots(row['face'], {row['face_slot'].lower()})
        if fm is not None:
            parts0.append(dict(P=fm['P'], F=fm['F'], uv=fm['uv'], N=fm['N'], T=fm['T'], w=np.ones(len(fm['P'])), base=lin(image(row['face_base'])[..., :3]),
                               normal=image(row['face_normal']), tint=np.array(row['face_tint'])))
    neck = WL['Bip001-Neck'][:3, 3]; mid = WL['Bip001-Spine1'][:3, 3] * [1, 1, 0] + [0, 0, 85]; X, Y, Z = np.eye(3)
    views = [(-Y, Z, X, mid, 175.0), (Y, Z, -X, mid, 175.0), (S.unit(-Y + 0.6 * X), Z, S.unit(X + 0.6 * Y), neck - [0, 0, 2], 18.0)]
    tiles = []
    for glb in suits:
        mi_slots = {}
        for mi, per in man['mics'].items():
            if g in per:
                for e in plan['mis']:
                    if e['path'].lower() == mi.lower():
                        for gl, sl in e['meshes']:
                            if gl == glb: mi_slots[sl.lower()] = per[g]
        g0 = NF.read_glb(glb); mats = [m.get('name', '').lower() for m in g0[0].get('materials', [])]; parts = list(parts0)
        for sl in mats:
            m = glb_slots(glb, {sl})
            if m is None: continue
            PL, NL, TL, _ = land(m, WL); w, _ = winding_w(m['P'], m['N'], m['uv'], m['F'])
            if sl in mi_slots:
                e = mi_slots[sl]; tx = man['textures']
                f = lambda gp: tx[gp]['file'] if gp in tx else pak.png(gp)
                parts.append(dict(P=PL, F=m['F'], uv=m['uv'], N=NL, T=TL, w=w, base=lin(image(f(e['textures']['BaseColor']))[..., :3]),
                                  normal=image(f(e['textures']['BaseNormal'])), tint=np.array(e['vectors']['BaseTint'][:3])))
            else:
                parts.append(dict(P=PL, F=m['F'], uv=m['uv'], N=NL, T=TL, w=w, base=np.full((2, 2, 3), 0.08, np.float32)))
        row_imgs = [render(parts, v, 420, S.unit(v[2] * 0.8 + v[0] * 0.3 + Z * 0.5)) for v in views]   # lit from the camera's side
        tiles.append((os.path.basename(glb)[:-4], row_imgs)); _IM.clear()
    W_ = 420; im = Image.new('RGB', (3 * W_, len(tiles) * W_ + 24), (20, 20, 24)); d = ImageDraw.Draw(im)
    d.text((6, 4), f'{g}: rows {", ".join(r["name"] for r in G["rows"])}; front, back, neck (baked skin x BaseTint, normal map, light from the camera side)', fill=(230, 230, 230))
    for i, (name, ims) in enumerate(tiles):
        for j, a in enumerate(ims): im.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), (j * W_, 24 + i * W_))
        d.text((6, 28 + i * W_), name, fill=(255, 255, 255))
    im.save(png); print('sheet', png)

def main(A):
    arg = lambda k, d=None: A[A.index(k) + 1] if k in A else d
    if '--plan' not in A or '--out' not in A: sys.exit('usage: skinbake.py --plan <plan.json> --out <folder> [--fill eve|spread] [--ss n] [--only <texture>...]')
    plan = json.load(open(arg('--plan'))); out = arg('--out'); fill = arg('--fill', 'eve'); ss = int(arg('--ss', 4))
    if fill not in ('eve', 'spread'): sys.exit('--fill eve or spread')
    only = []
    if '--only' in A:
        for x in A[A.index('--only') + 1:]:
            if x.startswith('--'): break
            only.append(x)
    if '--sheet' in A: return sheet(plan, out, arg('--png'), arg('--group'), A[A.index('--suits') + 1:] if '--suits' in A else [])
    t0 = time.time(); b = Bake(plan, out, fill, ss); units = b.units()
    for u in units.values():
        if only and mi_name(u['base']) not in only and u['name'] not in only: continue
        b.bake_unit(u)
    for cu in b.cloth_units():   # after the plain units: their bake is the cloth's route B
        if only and cu['name'] not in only: continue
        b.bake_cloth(cu)
    b.man.update(fill=fill, ss=ss, plan=os.path.abspath(arg('--plan')), limits=LIM, fails=b.fails, only=only,
                 landmarks=dict(keys=b.lm['keys'], her=b.lm['her'].tolist()),
                 groups={g: dict(family_mi=Gd['G']['mi'], rows=[r['name'] for r in Gd['rows']], profile=Gd['profile']) for g, Gd in b.G.items()})
    json.dump(b.man, open(os.path.join(out, 'manifest.json' if not only else 'manifest-only.json'), 'w'), indent=1, default=float)
    log(f'{len(b.man["mics"])} EVE skin MIs, {sum(len(v) for v in b.man["mics"].values())} MICs, {len(b.man["textures"])} textures, '
        f'{len(b.man["skipped"])} MIs left out, {len(b.man["doubtful"])} doubtful for her game test; {time.time() - t0:.0f} s')
    log('SELF-CHECK FAILED %d' % len(b.fails) if b.fails else 'SELF-CHECK OK')
    open(os.path.join(out, 'skinbake.log'), 'w').write('\n'.join(LOG) + '\n')
    sys.exit(1 if b.fails else 0)

if __name__ == '__main__':
    main(sys.argv[1:])
