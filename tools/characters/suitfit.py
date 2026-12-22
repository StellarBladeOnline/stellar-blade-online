# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# suitfit.py - makes a Lily cut of one of EVE's suits: SB's own cooked suit mesh with its vertices posed from the suit's
# reference pose onto a Lily row's bind pose, the row's reference pose written in, and the skin material instances of
# one skin group in place of EVE's skin materials. The characters module swaps SB's suit name for the cut's when it
# dresses Lily (native/src/characters/cut.h), so SB dresses the cut itself: its materials, MIDs, physics, AnimBP.
#
#   python3 -I suitfit.py --suit <legacy suit .uasset> --row <row body .uasset or .zen> --skins <characters/skins.lua>
#                         --group <skin group> --out <cooked root> [--manifest <cuts.json>]
#   python3 -I suitfit.py --cloth <cut .uasset> --suit <legacy suit .uasset>
#
# Inputs are retoc to-legacy output (UE 4.26 cooked, unversioned, .uasset with its .uexp); the row body may also be its
# export bundle chunk (retoc get, .zen), whose reference pose is all the tool reads of it. The cut keeps everything
# of the game mesh but positions, frames, reference pose, bounds and the skin materials: weights, sections, LODs,
# morph targets (deltas turned with their vertex), sockets, the physics asset and post-process AnimBP references, the
# clothing asset (each simulation mesh vertex moved by the render vertices whose cloth mapping lands on it, by their
# barycentric weight, else by its nearest render vertex). An FBX import would drop the clothing of 25 census suits and
# rebuild LOD 1 and the tangents; the patch keeps the file's size and layout.
#
# - Pose: each bone the row body has takes the row's local transform, unless its name holds Hair, Skirt, Cape or Tail
#   (core/skeleton_size.lua leaves those out of AnimationScaled: they keep the worn mesh's reference pose in game).
#   Those and the suit's own bones keep the suit's local offsets under their moved parents. A vertex moves by
#   sum(w_i * K_i), K_i = (new component-space matrix of bone i) * (suit's)^-1: the follower picture of the menu stage
#   (the suit under the row's pose) for every vertex whose bones all take the row's pose. Matrices compose as UE 4.26's
#   USkeletalMesh::CalculateInvRefMatrices does (ToMatrixWithScale, child * parent). Normals and tangents turn with
#   the blended matrix and are normalised, as the GPU skin does, then stored as int8 again: the landed frames are
#   kept, never recomputed (MikkTSpace would part them at the neck band, NK critic C9).
# - Materials: an import of an EVE material instance whose path is a key of the group's map in skins.lua (the key
#   '<suit mesh>|<material>' first, as Roster.skin_on reads it) becomes that MIC. A suit with no key in any group is
#   cloth only: its one cut serves every group and goes in the folder 'all'.
# - Name: the package moves to /Game/Art/Character/SBO/LilyCuts/<group or all>/<suit asset>; the object keeps the
#   suit's name, which EVE's ApplyMeshInfo tests for its springs and crease (RD 3.1).
# - Physics: SetMeshInfo takes the mesh's PhysicsAsset reference, else a path beside the mesh where a cut has none
#   (world fit critic C6). Every census suit has one (P-3), so a suit without that import is refused.
# - Check: the cut is read back from the written files and compared with the follower picture: positions within
#   0.01 cm and stored frames within 6.09 degrees (SB's own seam at the neck band, phase C) on every vertex whose
#   bones all take the row's pose. Over either limit the cut is deleted and the tool exits 1.
# - --cloth measures the cloth move on a cut: for each cloth-mapped render vertex the gap between the vertex and where
#   the simulation mesh at rest draws it (UE 4.26 ClothingPosition: the triangle's vertices moved along their normals
#   by the stored distance, blended by x, y and 1 - x - y), on the cut and on the suit. SB's own suit has a gap of its
#   own, so the cut fails where its gap exceeds the suit's at that vertex by 0.05 cm (posetest.py's limit for a seam or
#   a split vertex to open). Prints a JSON line per section, exits 1 on a vertex over the limit.
#
# Layouts (UE 4.26 source): FPackageFileSummary as retoc writes it (no custom versions, unversioned), FObjectImport 28
# bytes, FObjectExport 104 bytes; USkeletalMesh::Serialize (ImportedBounds, Materials, RefSkeleton, bCooked, LOD render
# data), FSkeletalMeshLODRenderData::Serialize and SerializeStreamedData, FSkelMeshRenderSection, FPositionVertexBuffer,
# FStaticMeshVertexBuffer, FSkinWeightVertexBuffer, UMorphTarget, FPackedNormal (int8, x / 127).
import json, math, os, re, struct, sys
import numpy as np

CHAIN = ('Hair', 'Skirt', 'Cape', 'Tail')
CUT_ROOT = '/Game/Art/Character/SBO/LilyCuts/'
SHARED = 'all'
LIMIT_CM, LIMIT_DEG = 0.01, 6.09
CLOTH_CM = 0.05   # --cloth: posetest.py's limit for a seam or a split vertex to open

# ---------------------------------------------------------------------------------------------------------------- pose

def matrix(q, t, s):
    """FTransform::ToMatrixWithScale of a normalised quaternion (x, y, z, w), for column vectors."""
    x, y, z, w = np.asarray(q, float) / np.linalg.norm(q)
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
                  [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
                  [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4); m[:3, :3] = r * np.asarray(s, float); m[:3, 3] = t
    return m

def component(bones):
    """Component-space matrices of [(name, parent index, q, t, s)], parents first."""
    out = []
    for name, parent, q, t, s in bones:
        m = matrix(q, t, s)
        out.append(m if parent < 0 else out[parent] @ m)
    return out

def chain(name):
    return any(c in name for c in CHAIN)

def new_pose(suit, row):
    """The cut's local transforms: the row's for its bones (chain bones aside), the suit's for the rest."""
    byname = {b[0]: b for b in row}
    return [(n, p, byname[n][2], byname[n][3], byname[n][4]) if n in byname and not chain(n) else (n, p, q, t, s)
            for n, p, q, t, s in suit]

def follows(suit, row):
    """Bones whose component-space matrix is the row's: they and every parent above take the row's pose."""
    byname, out = {b[0] for b in row}, []
    for n, p, *_ in suit:
        out.append(n in byname and not chain(n) and (p < 0 or out[p]))
    return np.array(out)

def skin(suit_cs, new_cs):
    return np.stack([n @ np.linalg.inv(s) for s, n in zip(suit_cs, new_cs)])

def blend(k, bones, weights):
    """sum(w_i * K_i) per vertex: (V, 4, 4) from (V, I) bone indices and weights."""
    return np.einsum('vi,vijk->vjk', weights, k[bones])

def land(m, pos, frames):
    """Positions by the blended matrices; each frame vector by their 3x3 part, normalised."""
    p = np.einsum('vij,vj->vi', m[:, :3, :3], pos) + m[:, :3, 3]
    f = [np.einsum('vij,vj->vi', m[:, :3, :3], v) for v in frames]
    return p, [v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12) for v in f]

def angle(a, b):
    c = np.sum(a * b, axis=1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-12)
    return np.degrees(np.arccos(np.clip(c, -1, 1)))

def pack8(v):
    """FPackedNormal from a unit vector: round(x * 127) clamped to int8."""
    return np.clip(np.rint(v * 127), -128, 127).astype(np.int8)

# --------------------------------------------------------------------------------------------------------------- names

def split_number(s):
    """UE 4.26 FName: a trailing _N (digits, no leading zero unless N is 0) is stored as the base and N + 1."""
    m = re.match(r'^(.*)_(0|[1-9][0-9]{0,9})$', s)
    return (m.group(1), int(m.group(2)) + 1) if m and int(m.group(2)) < 2 ** 31 - 1 else (s, 0)

class Reader:
    def __init__(self, b, p=0): self.b, self.p = b, p
    def take(self, f):
        v = struct.unpack_from('<' + f, self.b, self.p); self.p += struct.calcsize('<' + f)
        return v if len(v) > 1 else v[0]
    def skip(self, each):
        n = self.take('i'); self.p += each * n; return n
    def fstr(self):
        n = self.take('i')
        if n >= 0: s = self.b[self.p:self.p + n].rstrip(b'\0').decode('latin-1'); self.p += n
        else: s = self.b[self.p:self.p - 2 * n].decode('utf-16-le').rstrip('\0'); self.p += -2 * n
        return s

def fstr_bytes(s):
    try: return struct.pack('<i', len(s) + 1) + s.encode('latin-1') + b'\0'
    except UnicodeEncodeError: return struct.pack('<i', -(len(s) + 1)) + s.encode('utf-16-le') + b'\0\0'

# ------------------------------------------------------------------------------------------------------------- package

class Package:
    """A cooked legacy package as retoc to-legacy writes it: summary, name map, imports, exports, the rest kept."""
    def __init__(self, uasset):
        self.path = uasset
        b = open(uasset, 'rb').read(); r = Reader(b)
        if r.take('I') != 0x9E2A83C1: sys.exit(uasset + ': not a package')
        if r.take('i') != -7 or r.take('i') != 0: sys.exit(uasset + ': not a UE 4.26 package as retoc writes it')
        if r.take('ii') != (0, 0) or r.take('i') != 0: sys.exit(uasset + ': versioned package, unversioned expected')
        self.head = r.p; self.total = r.take('i'); self.folder = r.fstr(); self.after_folder = r.p
        self.flags = r.take('I'); ncount, noff = r.take('ii')
        if not self.flags & 0x80000000: sys.exit(uasset + ': not cooked (PKG_FilterEditorOnly)')
        self.fields = r.p  # the int32 offsets of the summary follow, then the generations and the rest
        names, r2 = [], Reader(b, noff)
        for _ in range(ncount): names.append(r2.fstr()); r2.take('HH')
        self.names = names
        _, _, ecount, eoff, icount, ioff = r.take('iiiiii')
        self.imports = [list(struct.unpack_from('<iiiiiii', b, ioff + 28 * i)) for i in range(icount)]
        self.exports = [bytearray(b[eoff + 104 * i:eoff + 104 * (i + 1)]) for i in range(ecount)]
        self.summary, self.ioff, self.eoff, self.noff = bytearray(b[:noff]), ioff, eoff, noff
        if noff + sum(len(fstr_bytes(n)) + 4 for n in names) != ioff or ioff + 28 * icount != eoff:
            sys.exit(uasset + ': names, imports and exports are not back to back')
        self.after = b[eoff + 104 * ecount:]
        self.uexp = bytearray(open(uasset[:-6] + 'uexp', 'rb').read())

    def name(self, i, n): return self.names[i] if n == 0 else '%s_%d' % (self.names[i], n - 1)
    def iname(self, k): return self.name(self.imports[k][5], self.imports[k][6])
    def iclass(self, k): return self.name(self.imports[k][2], self.imports[k][3])
    def ipath(self, k):
        outer = self.imports[k][4]
        return self.iname(k) if outer == 0 else self.ipath(-outer - 1) + '.' + self.iname(k)
    def export_span(self, i):
        size, off = struct.unpack_from('<qq', self.exports[i], 28)
        return off - self.total, size
    def export_name(self, i): return self.name(*struct.unpack_from('<ii', self.exports[i], 16))
    def export_class(self, i):
        c = struct.unpack_from('<i', self.exports[i], 0)[0]
        return self.iname(-c - 1) if c < 0 else '?'
    def add_name(self, s):
        if s not in self.names: self.names.append(s)
        return self.names.index(s)
    def set_import_name(self, k, text):
        base, number = split_number(text)
        self.imports[k][5:7] = [self.add_name(base), number]

    def write(self, uasset):
        """Header with the new folder, names and imports; every offset after the name map moved by the growth."""
        names = b''.join(fstr_bytes(s) + b'\0\0\0\0' for s in self.names)
        head = bytearray(self.summary[:self.head]) + struct.pack('<i', 0) + fstr_bytes(self.folder)
        head += self.summary[self.after_folder:]
        grow_summary = len(head) - len(self.summary)
        old_names = self.ioff - self.noff
        shift = grow_summary + len(names) - old_names
        fields = self.fields + grow_summary
        struct.pack_into('<ii', head, fields - 8, len(self.names), len(head))
        r = Reader(head, fields)
        offs = []  # (position, width) of every offset field of the summary after the name map
        r.take('i'); offs.append((r.p, 4)); r.take('i')  # gatherable text count, offset
        r.take('i'); offs.append((r.p, 4)); r.take('i')  # exports
        r.take('i'); offs.append((r.p, 4)); r.take('i')  # imports
        offs.append((r.p, 4)); r.take('i')  # depends
        r.take('i'); offs.append((r.p, 4)); r.take('i')  # soft package references
        offs.append((r.p, 4)); r.take('i'); offs.append((r.p, 4)); r.take('i')  # searchable names, thumbnails
        r.p += 16; gens = r.take('i')
        for _ in range(gens): r.take('i'); struct.pack_into('<i', head, r.p, len(self.names)); r.take('i')
        for _ in range(2): r.take('HHHI'); r.fstr()  # saved by, compatible with
        r.take('I')
        if r.take('i') != 0: sys.exit(self.path + ': compressed chunks')
        r.take('I')
        if r.take('i') != 0: sys.exit(self.path + ': additional packages to cook')
        offs.append((r.p, 4)); r.take('i'); offs.append((r.p, 8)); r.take('q'); offs.append((r.p, 4)); r.take('i')
        r.skip(4)  # chunk ids
        r.take('i'); offs.append((r.p, 4)); r.take('i')  # preload dependencies
        for at, w in offs:
            f = '<i' if w == 4 else '<q'
            v = struct.unpack_from(f, head, at)[0]
            if v >= self.noff: struct.pack_into(f, head, at, v + shift)
        total = struct.unpack_from('<i', self.summary, self.head)[0] + shift
        struct.pack_into('<i', head, self.head, total)
        imports = b''.join(struct.pack('<iiiiiii', *i) for i in self.imports)
        exports = bytearray()
        for e in self.exports:
            e = bytearray(e); size, off = struct.unpack_from('<qq', e, 28)
            struct.pack_into('<q', e, 36, off + shift); exports += e
        out = head + names + imports + exports + self.after
        if len(out) != total: sys.exit('%s: header is %d bytes, its summary says %d' % (uasset, len(out), total))
        os.makedirs(os.path.dirname(uasset), exist_ok=True)
        open(uasset, 'wb').write(out); open(uasset[:-6] + 'uexp', 'wb').write(self.uexp)

# -------------------------------------------------------------------------------------------------------- mesh layout

def ref_skeleton(x, names, start, end, where):
    """The RefSkeleton block inside [start, end): (offset, bones as (name, parent, q, t, s)), exactly one required."""
    def name(i, n): return names[i] if n == 0 else '%s_%d' % (names[i], n - 1)
    hits = []
    for root in range(len(names)):  # the block starts with its count, then the root's (name, 0, -1)
        key, f = struct.pack('<iii', root, 0, -1), start
        while (f := x.find(key, f, end)) >= 0:
            at, f = f - 4, f + 1
            n = struct.unpack_from('<i', x, at)[0]
            if not 2 <= n < 4096 or at + 8 + 52 * n > end: continue
            recs = [struct.unpack_from('<iii', x, at + 4 + 12 * i) for i in range(n)]
            if not all(0 <= r[0] < len(names) and r[1] >= 0 and -1 <= r[2] < i and (i == 0 or r[2] >= 0)
                       for i, r in enumerate(recs)): continue
            if struct.unpack_from('<i', x, at + 4 + 12 * n)[0] != n: continue
            hits.append((at, n, recs))
    if len(hits) != 1: sys.exit('%s: %d RefSkeleton blocks, 1 expected' % (where, len(hits)))
    at, n, recs = hits[0]; pose = at + 8 + 12 * n
    bones = []
    for i, r in enumerate(recs):
        v = struct.unpack_from('<10f', x, pose + 40 * i)
        bones.append((name(r[0], r[1]), r[2], v[:4], v[4:7], v[7:]))
    return at, bones

def zen_bones(path):
    """A row body's reference pose from its export bundle chunk (retoc get): the UE 4.26 zen package summary gives
    the name map (2-byte headers, wide names on 2-byte boundaries), the block is found as in a .uexp."""
    b = open(path, 'rb').read()
    noff, nsize = struct.unpack_from('<ii', b, 24)
    names, p = [], noff
    while p < noff + nsize:
        hi, lo = b[p], b[p + 1]; n = ((hi & 0x7f) << 8) | lo; p += 2
        if hi & 0x80: p += p & 1; names.append(b[p:p + 2 * n].decode('utf-16-le')); p += 2 * n
        else: names.append(b[p:p + n].decode('latin-1')); p += n
    return ref_skeleton(b, names, 0, len(b), path)[1]

def mesh_export(pkg):
    found = [i for i in range(len(pkg.exports)) if pkg.export_class(i) == 'SkeletalMesh']
    if len(found) != 1: sys.exit('%s: %d SkeletalMesh exports, 1 expected' % (pkg.path, len(found)))
    return found[0]

def layout(pkg):
    """Where the mesh keeps what the cut changes: bounds, materials, reference pose and each LOD's buffers."""
    i = mesh_export(pkg); start, size = pkg.export_span(i); x = pkg.uexp
    at, bones = ref_skeleton(x, pkg.names, start, start + size, pkg.path)
    n = len(bones)
    mats, m = None, None
    for count in range(1, 256):  # Materials: count, then 40 bytes each (FSkeletalMaterial cooked, no imported name)
        o = at - 4 - 40 * count
        if o < start: break
        if struct.unpack_from('<i', x, o)[0] == count and all(
                struct.unpack_from('<i', x, o + 4 + 40 * k + 12)[0] == 0 for k in range(count)):
            mats, m = [struct.unpack_from('<i', x, o + 4 + 40 * k)[0] for k in range(count)], o
            if all(k == 0 or (k < 0 and 'Material' in pkg.iclass(-k - 1)) for k in mats): break
            mats = None
    if mats is None: sys.exit(pkg.path + ': no Materials array before the RefSkeleton')
    r = Reader(x, at + 8 + 52 * n); r.skip(12)  # RawNameToIndexMap
    if r.take('i') != 1: sys.exit(pkg.path + ': render data not cooked inline')
    lods = []
    for _ in range(r.take('i')):
        lod = {'start': r.p}
        r.take('BB')
        cooked_out, inlined = r.take('ii')
        if cooked_out or not inlined: sys.exit(pkg.path + ': a LOD is not inlined')
        r.skip(2)  # RequiredBones
        sections = []
        for _ in range(r.take('i')):
            strip = r.take('BB'); r.take('H'); r.take('II'); r.take('i'); r.take('B'); r.take('i')
            base = r.take('I'); cloth_at = r.p + 4; cloth = r.take('i'); r.p += 64 * cloth
            nmap = r.take('i'); bonemap = struct.unpack_from('<%dH' % nmap, x, r.p); r.p += 2 * nmap
            nv = r.take('i'); r.take('i'); asset = r.take('h'); r.p += 16; alod = r.take('i')
            if not strip[1] & 1: r.skip(4); r.skip(8)  # duplicated vertices
            r.take('i')
            sections.append({'base': base, 'count': nv, 'bonemap': bonemap, 'cloth': (cloth_at, cloth), 'asset': asset,
                             'alod': alod})
        r.skip(2)  # ActiveBoneIndices
        size_streamed = r.take('I'); streamed = r.p
        r.take('BB'); r.take('B'); es, cnt = r.take('ii'); lod['index'] = (r.p, es, cnt); r.p += es * cnt  # index buffer
        stride, nv = r.take('II'); es, cnt = r.take('ii')
        if (stride, es, cnt) != (12, 12, nv): sys.exit(pkg.path + ': unexpected position buffer')
        lod['pos'], lod['count'] = r.p, nv; r.p += 12 * nv
        r.take('BB'); uvs, nv2, full_uv, high = r.take('IIii'); es, cnt = r.take('ii')
        if nv2 != nv or cnt != nv or es != (16 if high else 8): sys.exit(pkg.path + ': unexpected tangent buffer')
        lod['tan'], lod['high'] = r.p, bool(high); r.p += es * cnt
        es, cnt = r.take('ii'); r.p += es * cnt  # texture coordinates
        r.take('BB'); var, maxinf, nbones, nv3, b16 = r.take('iIIIi'); es, cnt = r.take('ii')
        if nv3 != nv or es != 1: sys.exit(pkg.path + ': unexpected skin weight buffer')
        lod['weights'], lod['var'], lod['maxinf'], lod['b16'] = r.p, bool(var), maxinf, bool(b16); r.p += cnt
        r.take('BB'); nv4 = r.take('I'); es, cnt = r.take('ii'); lod['lookup'] = r.p; r.p += es * cnt
        if var and nv4 != nv: sys.exit(pkg.path + ': unexpected weight lookup')
        lod['sections'] = sections
        lods.append(lod)
        r.p = streamed + size_streamed
    return {'export': i, 'span': (start, size), 'bounds': m - 28, 'materials': mats, 'refskel': at, 'bones': bones,
            'lods': lods}

def vertices(pkg, lod):
    """Positions, frames (tangent X, Z, Z's W byte) and up to 12 (bone index, weight) of each render vertex."""
    x, nv = pkg.uexp, lod['count']
    pos = np.frombuffer(x, '<f4', 3 * nv, lod['pos']).reshape(nv, 3).astype(float)
    if lod['high']:
        t = np.frombuffer(x, '<i2', 8 * nv, lod['tan']).reshape(nv, 2, 4).astype(float) / 32767
    else:
        t = np.frombuffer(x, 'i1', 8 * nv, lod['tan']).reshape(nv, 2, 4).astype(float) / 127
    isz, top = (2 if lod['b16'] else 1), 12
    local = np.zeros((nv, top), int); weights = np.zeros((nv, top))
    if lod['var']:
        word = np.frombuffer(x, '<u4', nv, lod['lookup'])
        for v in range(nv):
            off, k = int(word[v]) >> 8, int(word[v]) & 0xff; at = lod['weights'] + off
            local[v, :k] = np.frombuffer(x, '<u2' if isz == 2 else 'u1', k, at)
            weights[v, :k] = np.frombuffer(x, 'u1', k, at + isz * k) / 255.0
    else:
        k = lod['maxinf']; d = np.frombuffer(x, 'u1', nv * k * (isz + 1), lod['weights']).reshape(nv, k * (isz + 1))
        local[:, :k] = d[:, :k * isz].copy().view('<u2' if isz == 2 else 'u1')
        weights[:, :k] = d[:, k * isz:] / 255.0
    bones = np.zeros((nv, top), int)
    for s in lod['sections']:
        span = slice(s['base'], s['base'] + s['count'])
        if np.any((local[span] >= len(s['bonemap'])) & (weights[span] > 0)): sys.exit('a weight outside its bone map')
        bones[span] = np.array(s['bonemap'])[np.minimum(local[span], len(s['bonemap']) - 1)]
    return pos, t[:, 0, :3], t[:, 1, :3], bones, weights

def morphs(pkg, lods_count):
    """Each UMorphTarget export's LOD deltas: (offset of the first delta, count) per LOD."""
    out = []
    for i in range(len(pkg.exports)):
        if pkg.export_class(i) != 'MorphTarget': continue
        start, size = pkg.export_span(i); x, end, found = pkg.uexp, start + size, None
        for at in range(start, end - 6):  # StripFlags, LOD count, then each LOD; it must end the export
            try:
                r = Reader(x, at + 2); nl = r.take('i')
                if not 1 <= nl <= lods_count: continue
                spans = []
                for _ in range(nl):
                    nd = r.take('i')
                    if nd < 0 or r.p + 28 * nd > end: raise ValueError
                    spans.append((r.p, nd)); r.p += 28 * nd; r.take('i'); ns = r.take('i')
                    if not 0 <= ns < 256: raise ValueError
                    r.p += 4 * ns; r.take('i')
                if r.p == end: found = spans; break
            except (ValueError, struct.error):
                continue
        if found is None: sys.exit('%s: morph target %s not read' % (pkg.path, pkg.export_name(i)))
        out.append((pkg.export_name(i), found))
    return out

def cloth_meshes(pkg):
    """The simulation meshes of each clothing asset: (offset, count) of each Vertices array followed by its Normals."""
    out = []
    for i in range(len(pkg.exports)):
        if pkg.export_class(i) != 'ClothingAssetCommon': continue
        start, size = pkg.export_span(i); x, found = pkg.uexp, []
        for at in range(start, start + size - 8):
            n = struct.unpack_from('<i', x, at)[0]
            if not 3 <= n <= 200000 or at + 8 + 24 * n > start + size: continue
            if struct.unpack_from('<i', x, at + 4 + 12 * n)[0] != n: continue
            with np.errstate(all='ignore'):
                nrm = np.frombuffer(x, '<f4', 3 * n, at + 8 + 12 * n).reshape(n, 3).astype(float)
                # SB's own are unit within 0.61 % (CH_P_EVE_02's LongHair_0, CH_P_EVE_07: 0.9939 to 1.0060)
                unit = np.all(np.abs(np.linalg.norm(nrm, axis=1) - 1) < 1e-2)
            if unit: found.append((at + 4, n))
        if not found: sys.exit('%s: no simulation mesh in %s' % (pkg.path, pkg.export_name(i)))
        out.append((pkg.export_name(i), found))
    return out

# --------------------------------------------------------------------------------------------------------- materials

def read_skins(path):
    """characters/skins.lua: {group: {key: MIC object path}}."""
    text = open(path, encoding='utf-8').read()
    at = text.index('Skins.groups={')
    groups, group = {}, None
    for line in text[at:].splitlines()[1:]:
        if m := re.match(r"^\s{4}([a-z_]+)=\{\s*$", line): group = groups.setdefault(m.group(1), {})
        elif m := re.match(r"^\s+\['([^']+)'\]='([^']+)',?\s*$", line): group[m.group(1)] = m.group(2)
        elif line.strip() == '}': break
    if not groups: sys.exit(path + ': no group map')
    return groups

def mic_of(skin, mesh, material):
    """Roster.skin_on's order: the '<mesh>|<material>' key, then the material's own key."""
    return skin.get(mesh + '|' + material) or skin.get(material)

# --------------------------------------------------------------------------------------------------------------- cut

def object_path(package):
    a = package.rsplit('/', 1)[1]
    return package + '.' + a

def cut(suit_path, row_path, groups, group, out):
    """Writes the cut, checks it read back; returns its manifest entry."""
    pkg = Package(suit_path)
    row_bones = layout(Package(row_path))['bones'] if row_path.endswith('.uasset') else zen_bones(row_path)
    asset = pkg.folder.rsplit('/', 1)[1]
    if pkg.export_name(mesh_export(pkg)) != asset: sys.exit('%s: the mesh is not named as its package' % suit_path)
    mesh = object_path(pkg.folder)
    if not any(pkg.iclass(k) == 'PhysicsAsset' for k in range(len(pkg.imports))):
        sys.exit('%s: no PhysicsAsset reference (SB would look for one beside the cut, world fit critic C6)' % suit_path)
    mats = [k for k in range(len(pkg.imports)) if pkg.iclass(k) in ('MaterialInstanceConstant', 'Material')]
    keyed = {k: {g: mic_of(groups[g], mesh, pkg.ipath(k)) for g in groups} for k in mats}
    skinned = any(v for m in keyed.values() for v in m.values())
    folder = group if skinned else SHARED
    if skinned and group not in groups: sys.exit('no group %s in the skin map' % group)
    swapped = {}
    if skinned:
        for k, by in keyed.items():
            if not by[group]: continue
            outer = -pkg.imports[k][4] - 1
            if sum(1 for i in pkg.imports if i[4] == -outer - 1) != 1:
                sys.exit('%s: package import of %s is shared' % (suit_path, pkg.ipath(k)))
            package, obj = by[group].split('.', 1)
            swapped[pkg.ipath(k)] = by[group]
            pkg.set_import_name(outer, package); pkg.set_import_name(k, obj)
    lay = layout(pkg)
    suit = lay['bones']
    newp = new_pose(suit, row_bones); keep = follows(suit, row_bones)
    k = skin(component(suit), component(newp))
    x, report = pkg.uexp, {'lods': []}
    landed = []
    for li, lod in enumerate(lay['lods']):
        pos, tx, tz, bones, weights = vertices(pkg, lod)
        m = blend(k, bones, weights)
        p, (ntx, ntz) = land(m, pos, [tx, tz])
        x[lod['pos']:lod['pos'] + 12 * lod['count']] = p.astype('<f4').tobytes()
        if lod['high']:
            t = np.frombuffer(bytes(x[lod['tan']:lod['tan'] + 16 * lod['count']]), '<i2').reshape(-1, 2, 4).copy()
            t[:, 0, :3] = np.clip(np.rint(ntx * 32767), -32768, 32767); t[:, 1, :3] = np.clip(np.rint(ntz * 32767), -32768, 32767)
            x[lod['tan']:lod['tan'] + 16 * lod['count']] = t.astype('<i2').tobytes()
        else:
            t = np.frombuffer(bytes(x[lod['tan']:lod['tan'] + 8 * lod['count']]), 'i1').reshape(-1, 2, 4).copy()
            t[:, 0, :3] = pack8(ntx); t[:, 1, :3] = pack8(ntz)
            x[lod['tan']:lod['tan'] + 8 * lod['count']] = t.tobytes()
        fit = np.all(keep[bones] | (weights == 0), axis=1)
        landed.append((m, p, ntz, fit))
        report['lods'].append({'vertices': lod['count'], 'follower_vertices': int(fit.sum())})
        if li == 0:
            lo, hi = p.min(0), p.max(0)
            x[lay['bounds']:lay['bounds'] + 28] = struct.pack('<7f', *((lo + hi) / 2), *((hi - lo) / 2),
                                                                float(np.linalg.norm((hi - lo) / 2)))
    for name, spans in morphs(pkg, len(lay['lods'])):
        for li, (at, nd) in enumerate(spans):
            d = np.frombuffer(bytes(x[at:at + 28 * nd]), np.dtype([('p', '<f4', 3), ('t', '<f4', 3), ('i', '<u4')])).copy()
            r3 = landed[li][0][d['i'], :3, :3]
            d['p'] = np.einsum('vij,vj->vi', r3, d['p']); d['t'] = np.einsum('vij,vj->vi', r3, d['t'])
            x[at:at + 28 * nd] = d.tobytes()
        report.setdefault('morphs', []).append(name)
    cloths = cloth_meshes(pkg)
    if len(cloths) > 1: sys.exit('%s: %d clothing assets, one expected' % (suit_path, len(cloths)))
    for name, meshes in cloths:
        for lk, (at, n) in enumerate(meshes):  # the simulation mesh of clothing LOD lk
            v = np.frombuffer(bytes(x[at:at + 12 * n]), '<f4').reshape(n, 3).astype(float)
            nr = np.frombuffer(bytes(x[at + 4 + 12 * n:at + 4 + 24 * n]), '<f4').reshape(n, 3).astype(float)
            acc, wsum, near_p, near_m = np.zeros((n, 4, 4)), np.zeros(n), [], []
            for li, lod in enumerate(lay['lods']):  # each sim vertex: the render vertices that map onto it, by weight
                orig = np.frombuffer(open(suit_path[:-6] + 'uexp', 'rb').read(), '<f4', 3 * lod['count'], lod['pos']).reshape(-1, 3)
                for s in lod['sections']:
                    cat, cn = s['cloth']
                    if not cn or s['alod'] != lk: continue
                    d = np.frombuffer(bytes(x[cat:cat + 64 * cn]), np.dtype([('p', '<f4', 4), ('n', '<f4', 4), ('t', '<f4', 4),
                                                                            ('i', '<u2', 4), ('w', '<f4'), ('pad', '<u4')]))
                    mm = landed[li][0][s['base']:s['base'] + cn]
                    for c in range(3):
                        b = d['p'][:, c].astype(float); ok = d['i'][:, c] < n
                        np.add.at(acc, d['i'][ok, c], mm[ok] * b[ok, None, None]); np.add.at(wsum, d['i'][ok, c], b[ok])
                    near_p.append(orig[s['base']:s['base'] + cn]); near_m.append(mm)
            if not near_p:  # no section maps onto it: the nearest render vertex of LOD 0
                near_p, near_m = [np.frombuffer(open(suit_path[:-6] + 'uexp', 'rb').read(), '<f4', 3 * lay['lods'][0]['count'],
                                                lay['lods'][0]['pos']).reshape(-1, 3)], [landed[0][0]]
            rp, rm = np.concatenate(near_p), np.concatenate(near_m)
            mv = np.empty((n, 4, 4)); mapped = wsum > 1e-6
            mv[mapped] = acc[mapped] / wsum[mapped, None, None]
            for j in np.nonzero(~mapped)[0]: mv[j] = rm[np.argmin(np.sum((rp - v[j]) ** 2, axis=1))]
            pv, (nv,) = land(mv, v, [nr])
            x[at:at + 12 * n] = pv.astype('<f4').tobytes(); x[at + 4 + 12 * n:at + 4 + 24 * n] = nv.astype('<f4').tobytes()
            report.setdefault('cloth', []).append({'asset': name, 'lod': lk, 'vertices': n, 'mapped': int(mapped.sum())})
    pose_at = lay['refskel'] + 8 + 12 * len(suit)
    for i, (_, _, q, t, s) in enumerate(newp):
        struct.pack_into('<10f', x, pose_at + 40 * i, *q, *t, *s)
    package = CUT_ROOT + folder + '/' + asset
    old_base = split_number(pkg.folder)[0]
    if old_base in pkg.names: pkg.names[pkg.names.index(old_base)] = split_number(package)[0]
    pkg.folder = package
    dest = os.path.join(out, package.replace('/Game/', 'SB/Content/', 1).lstrip('/') + '.uasset')
    pkg.write(dest)
    worst = check(dest, suit_path, row_path, newp, landed)
    report.update(worst)
    if worst['position_cm'] > LIMIT_CM or worst['frame_deg'] > LIMIT_DEG:
        os.remove(dest); os.remove(dest[:-6] + 'uexp')
        sys.exit('%s: the cut is off the follower picture by %.4f cm and %.2f degrees (limits %.2f cm, %.2f degrees)'
                 % (asset, worst['position_cm'], worst['frame_deg'], LIMIT_CM, LIMIT_DEG))
    return {'suit': mesh, 'asset': asset, 'group': group, 'folder': folder, 'cut': object_path(package),
            'materials': swapped, 'row': os.path.basename(row_path).rsplit('.', 1)[0], **report}

def check(dest, suit_path, row_path, newp, landed):
    """The cut read back from its files against the follower picture of the suit under the row's pose."""
    cut_pkg, suit_pkg = Package(dest), Package(suit_path)
    lay, suit_lay = layout(cut_pkg), layout(suit_pkg)
    if [b[0] for b in lay['bones']] != [b[0] for b in newp]: sys.exit(dest + ': bones changed')
    pose = max(float(np.max(np.abs(np.array(a[2:]) - np.array(b[2:])))) for a, b in
               zip([(n, p, *q, *t, *s) for n, p, q, t, s in lay['bones']], [(n, p, *q, *t, *s) for n, p, q, t, s in newp]))
    if pose > 1e-5: sys.exit('%s: reference pose read back off by %g' % (dest, pose))
    pos_cm = deg = 0.0
    for lod, slod, (m, _, _, fit) in zip(lay['lods'], suit_lay['lods'], landed):
        p, _, tz, _, _ = vertices(cut_pkg, lod)
        sp, _, stz, _, _ = vertices(suit_pkg, slod)
        follower = np.einsum('vij,vj->vi', m[:, :3, :3], sp) + m[:, :3, 3]
        ftz = np.einsum('vij,vj->vi', m[:, :3, :3], stz)
        if fit.any():
            pos_cm = max(pos_cm, float(np.max(np.linalg.norm(p[fit] - follower[fit], axis=1))))
            # SB stores a zero normal on some suit vertices (CH_P_EVE_22, _28, _29): zero on both sides is equal
            both0 = ~np.any(tz, axis=1) & ~np.any(stz, axis=1)
            if (fit & ~both0).any(): deg = max(deg, float(np.max(angle(tz[fit & ~both0], ftz[fit & ~both0]))))
    return {'position_cm': pos_cm, 'frame_deg': deg}

def cloth_positions(sim, normals, mapping):
    """Where UE 4.26 draws each cloth-mapped render vertex from the simulation mesh (ClothingPosition in
    GpuSkinVertexFactory.ush): per influence the triangle's vertices, each moved along its normal by the stored
    distance, blended by (x, y, 1 - x - y); influences averaged by weight. A fixed vertex (fourth index 0xFFFF) has
    none: NaN."""
    i = mapping['i'].astype(int); b = mapping['p'].astype(float)
    live = (i[..., 3] < 0xFFFF) & np.all(i[..., :3] < len(sim), axis=-1)
    i3 = np.where(live[..., None], i[..., :3], 0); dist = b[..., 3, None]
    bary = np.stack([b[..., 0], b[..., 1], 1 - b[..., 0] - b[..., 1]], -1)
    p = sum(bary[..., k, None] * (sim[i3[..., k]] + normals[i3[..., k]] * dist) for k in range(3))
    w = (mapping['w'].astype(float) if i.shape[1] > 1 else np.ones(i.shape[:2])) * live
    with np.errstate(all='ignore'):
        return np.where((w.sum(1) > 1e-4)[:, None], np.einsum('vk,vkj->vj', w, p) / w.sum(1)[:, None], np.nan)

def cloth_fit(pkg):
    """Per cloth-mapped section of each LOD: the gap (cm) between each simulated render vertex and where the
    simulation mesh at rest draws it."""
    lay, x, out = layout(pkg), pkg.uexp, []
    cloths = cloth_meshes(pkg)
    if len(cloths) > 1: sys.exit('%s: %d clothing assets, one expected' % (pkg.path, len(cloths)))
    for li, lod in enumerate(lay['lods']):
        pos = np.frombuffer(x, '<f4', 3 * lod['count'], lod['pos']).reshape(-1, 3).astype(float)
        for si, s in enumerate(lod['sections']):
            cat, cn = s['cloth']
            if not cn: continue
            if cn % s['count'] or not cloths or s['alod'] >= len(cloths[0][1]):
                sys.exit('%s: LOD %d section %d: cloth mapping not read' % (pkg.path, li, si))
            d = np.frombuffer(bytes(x[cat:cat + 64 * cn]), np.dtype([('p', '<f4', 4), ('n', '<f4', 4), ('t', '<f4', 4),
                                                                    ('i', '<u2', 4), ('w', '<f4'), ('pad', '<u4')]))
            at, n = cloths[0][1][s['alod']]
            sim = np.frombuffer(bytes(x[at:at + 12 * n]), '<f4').reshape(n, 3).astype(float)
            nrm = np.frombuffer(bytes(x[at + 4 + 12 * n:at + 4 + 24 * n]), '<f4').reshape(n, 3).astype(float)
            drawn = cloth_positions(sim, nrm, d.reshape(s['count'], -1))
            gap = np.linalg.norm(drawn - pos[s['base']:s['base'] + s['count']], axis=1)
            out.append({'lod': li, 'section': si, 'cloth_lod': s['alod'], 'gap': gap})
    return out

def cloth_check(suit_path, cut_path):
    """The cut's cloth gaps against the suit's own, vertex by vertex: CLOTH_CM over the suit's own gap fails."""
    suit, cut_ = cloth_fit(Package(suit_path)), cloth_fit(Package(cut_path))
    key = lambda f: [(c['lod'], c['section'], len(c['gap'])) for c in f]
    if key(suit) != key(cut_): sys.exit('%s: other cloth sections than %s' % (cut_path, suit_path))
    q = lambda v: [round(float(np.percentile(v, k)), 4) for k in (50, 99, 100)] if len(v) else []
    rows, over = [], 0
    for s, c in zip(suit, cut_):
        live = ~np.isnan(s['gap']); more = c['gap'][live] - s['gap'][live]; o = int(np.sum(~(more <= CLOTH_CM)))
        rows.append({'lod': s['lod'], 'section': s['section'], 'cloth_lod': s['cloth_lod'], 'simulated': int(live.sum()),
                     'suit_gap_cm_p50_p99_max': q(s['gap'][live]), 'cut_gap_cm_p50_p99_max': q(c['gap'][live]),
                     'over_suit_cm_p50_p99_max': q(more), 'over': o})
        over += o
    return {'suit': suit_path, 'cut': cut_path, 'limit_cm': CLOTH_CM, 'sections': rows, 'over': over}

def main(a):
    def arg(k, required=True):
        if k not in a:
            if required: sys.exit('missing ' + k)
            return None
        return os.path.abspath(os.path.expanduser(a[a.index(k) + 1]))
    if '--cloth' in a:
        r = cloth_check(arg('--suit'), arg('--cloth')); print(json.dumps(r, indent=1))
        return 1 if r['over'] else 0
    group = a[a.index('--group') + 1] if '--group' in a else sys.exit('missing --group')
    entry = cut(arg('--suit'), arg('--row'), read_skins(arg('--skins')), group, arg('--out'))
    print(json.dumps(entry, indent=1))
    if man := arg('--manifest', False):
        data = json.load(open(man)) if os.path.exists(man) else {'cuts': []}
        data['cuts'] = [c for c in data['cuts'] if (c['asset'], c['group']) != (entry['asset'], entry['group'])] + [entry]
        data['cuts'].sort(key=lambda c: (c['asset'], c['group']))
        json.dump(data, open(man, 'w'), indent=1)

if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
