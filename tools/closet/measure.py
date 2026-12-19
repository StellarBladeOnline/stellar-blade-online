#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Measure one character on a reference mesh, measure PFR the same way and solve the character's FB_* key mix.

Run: blender -b --factory-startup -P tools/closet/measure.py -- <fitbase.fbx> <out.json> <ref.glb> --skin <slot>[,..]
  [--suit <slot>[,..] --suit-on-eve <suit.glb> [--eve-skin <slot>[,..]]]
The glb files are glTF exports of game skeletal meshes (Y up, metres, in the bind pose). A girth over the skin slots
counts where the skin goes all the way round the cut: cloth adds girth. Where the reference shows no skin there (a
body suit) and --suit is given, the cut goes through the suit slots and the skin it shows, on the reference and on the
same suit worn by EVE (--suit-on-eve, with EVE's skin slots --eve-skin). The suit is as thick on both, so the
reference's skin is Eve's skin plus the difference. Eve's skin is PFR at Eve's mix (the body SBO ships as Eve).
A landmark that neither route measures keeps the PFR value (Eve's mix) and is marked so.
fitbase.fbx is the PFR source (build/fb49/fitbase.fbx) with its FB_* keys.

Every landmark is placed by the body's own bones (a share t of the way from one bone head to another), so it falls on
the same spot of a tall and a short body. A girth is the convex hull of the cut through the mesh in the plane across
the landmark (the tape measure). The shoulder width is the span of the mesh across the upper arm heads. The left and
right halves are joined by mirroring (the bodies are symmetric).
PFR is cut at Eve's mix (every key 0, FB_AbsSmooth 1) and with each key at 1 on top of it. The key mix is the bounded
least squares fit of those girths to the character's (each key within its slider range, FB_AbsSmooth stays 1).
Writes <out.json>: ref (per landmark: value, source, coverage), joints (bone heads and the Bip001 segment lengths of
the reference), pfr (the girths at Eve's mix, per key and at the solved mix), mix and residual (solved PFR minus the
character, per landmark, cm).
The helpers above main() need numpy only (tests/tools/closet_measure_test.py runs them without Blender).
"""
import json
import math
import os
import struct
import sys

import numpy as np

BINS = 24  # a skin cut counts when its points fill every one of this many angle sectors round its middle
FIT_KEYS = ("FB_BreastSize", "FB_BreastLift", "FB_BreastProjection", "FB_BreastSpacing", "FB_BreastFullness",
            "FB_BreastVolume", "FB_GluteSize", "FB_GluteLift", "FB_GluteProjection", "FB_Hips", "FB_Waist",
            "FB_Belly", "FB_Thighs", "FB_ThighGap", "FB_Calves")  # FB_NippleSize, FB_AreolaSize stay 0 (the pasties)
# name: (kind, from bone, to bone, t, regions, cut). Regions: torso, legs, arms (by each vertex's main bone).
# 'up' cuts are level, 'bone' cuts are square to the from-to line. L bones: the right side is mirrored onto the left.
LANDMARKS = {
    "neck": ("girth", "Bip001-Neck", "Bip001-Head", 0.5, ("torso",), "bone"),
    "shoulder_width": ("width", "Bip001-L-UpperArm", "Bip001-L-UpperArm", 0.0, ("torso", "arms"), "up"),
    "bust": ("girth", "Bip001-Spine2", "Bip001-Neck", 0.0, ("torso",), "up"),
    "underbust": ("girth", "Bip001-Spine1", "Bip001-Spine2", 0.0, ("torso",), "up"),
    "waist": ("girth", "Bip001-Spine", "Bip001-Spine1", 0.0, ("torso",), "up"),
    "high_hip": ("girth", "Bip001-Pelvis", "Bip001-Spine", 0.5, ("torso", "legs"), "up"),
    "hip": ("girth", "Bip001-Pelvis", "Bip001-L-Calf", 0.15, ("torso", "legs"), "up"),  # the fullest seat
    "thigh": ("girth", "Bip001-L-Thigh", "Bip001-L-Calf", 0.25, ("legs",), "bone"),
    "calf": ("girth", "Bip001-L-Calf", "Bip001-L-Foot", 0.3, ("legs",), "bone"),
    "upper_arm": ("girth", "Bip001-L-UpperArm", "Bip001-L-Forearm", 0.45, ("arms",), "bone"),
}
SHOULDER_BAND_M = (-0.02, 0.03)  # the shoulder width looks at the mesh this far under and over the upper arm head
_DT = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}
_NORM = {5121: 255.0, 5123: 65535.0}


def read_glb(path):
    """Bones (names, heads, parents), positions, each vertex's main bone and the triangles per material, in
    Blender's frame (Z up, metres; -Y is the glTF +Z). Interleaved buffers (byteStride) and one vertex list per
    primitive are both read."""
    with open(path, "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    base = 20 + n + 8

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        dt = np.dtype(_DT[a["componentType"]])
        off = base + bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride") or dt.itemsize * comps
        out = np.ndarray((a["count"], comps), dt, b, off, (stride, dt.itemsize)).astype(float)
        return out / _NORM[a["componentType"]] if a.get("normalized") else out

    nodes = j["nodes"]
    world, par = {}, {}

    def walk(k, m):
        nd = nodes[k]
        if "matrix" in nd:
            loc = np.array(nd["matrix"], float).reshape(4, 4).T
        else:
            x, y, z, w = nd.get("rotation", (0, 0, 0, 1))
            loc = np.eye(4)
            loc[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                                    [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                                    [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            loc[:3, :3] = loc[:3, :3] @ np.diag(nd.get("scale", (1, 1, 1)))
            loc[:3, 3] = nd.get("translation", (0, 0, 0))
        world[k] = m @ loc
        for c in nd.get("children", []):
            par[c] = k
            walk(c, world[k])

    for k in j["scenes"][j.get("scene", 0)]["nodes"]:
        walk(k, np.eye(4))
    joints = j["skins"][0]["joints"]
    names = [nodes[k]["name"] for k in joints]
    heads = to_blender(np.array([world[k][:3, 3] for k in joints]))
    parent = [joints.index(par[k]) if par.get(k) in joints else -1 for k in joints]
    pos, dom, tris = [], [], {}
    for p in j["meshes"][0]["primitives"]:
        at = p["attributes"]
        start = sum(len(x) for x in pos)
        pos.append(to_blender(acc(at["POSITION"])))
        jj = np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("JOINTS_")], 1).astype(int)
        ww = np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("WEIGHTS_")], 1)
        dom.append(jj[np.arange(len(jj)), ww.argmax(1)])
        name = j["materials"][p["material"]].get("name", "") if "material" in p else ""
        tris.setdefault(name, []).append(acc(p["indices"]).reshape(-1, 3).astype(int) + start)
    return {"names": names, "heads": heads, "parent": parent, "pos": np.concatenate(pos),
            "dom": np.concatenate(dom), "tris": {k: np.concatenate(v) for k, v in tris.items()}}


def to_blender(p):
    """glTF (Y up, +Z front) to Blender (Z up, -Y front)."""
    return np.c_[p[:, 0], -p[:, 2], p[:, 1]]


def bone_regions(names, parent):
    """Per bone: 'arms' under an upper arm, 'legs' under a thigh, else 'torso'; and its side (L, R or '')."""
    region, side = [], []
    for k in range(len(names)):
        r, s, i = "torso", "", k
        while i >= 0:
            m = names[i]
            if m in ("Bip001-L-UpperArm", "Bip001-R-UpperArm"):
                r, s = "arms", m[7]
                break
            if m in ("Bip001-L-Thigh", "Bip001-R-Thigh"):
                r, s = "legs", m[7]
                break
            i = parent[i]
        region.append(r)
        side.append(s)
    return region, side


def front_axis(heads, names):
    """The unit vector the body faces, level: square to the left-right line of the thighs, toes in front."""
    lr = heads[names.index("Bip001-L-Thigh")] - heads[names.index("Bip001-R-Thigh")]
    f = np.cross(lr, [0.0, 0.0, 1.0])
    f[2] = 0.0
    f /= np.linalg.norm(f)
    toe = heads[names.index("Bip001-L-Toe0")] - heads[names.index("Bip001-L-Foot")]
    return f if f @ toe >= 0 else -f


def canonical(pos, heads, names):
    """Positions and heads turned about Z so the body faces +X with its left side at +Y, origin between the feet.
    The glb exports face -Y (UE +X front), Blender's PFR faces +X: one frame for both."""
    f = front_axis(heads, names)
    left = np.cross([0.0, 0.0, 1.0], f)
    rot = np.array([f, left, [0.0, 0.0, 1.0]])
    o = (heads[names.index("Bip001-L-Foot")] + heads[names.index("Bip001-R-Foot")]) / 2
    o[2] = 0.0
    return (pos - o) @ rot.T, (heads - o) @ rot.T


def section(pos, tris, origin, normal):
    """The points where the plane (origin, normal) cuts the triangle edges."""
    d = (pos - origin) @ normal
    out = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        da, db = d[tris[:, a]], d[tris[:, b]]
        cut = (da < 0) != (db < 0)
        t = (da[cut] / (da[cut] - db[cut]))[:, None]
        out.append(pos[tris[cut, a]] + t * (pos[tris[cut, b]] - pos[tris[cut, a]]))
    return np.concatenate(out) if out else np.zeros((0, 3))


def _cross(o, a, b):
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def hull(pts):
    """Convex hull of 2D points (monotone chain), counter-clockwise."""
    p = np.unique(np.round(pts, 7), axis=0)
    if len(p) < 3:
        return p

    def half(seq):
        h = []
        for q in seq:
            while len(h) >= 2 and _cross(h[-2], h[-1], q) <= 0:
                h.pop()
            h.append(q)
        return h

    lower, upper = half(p), half(p[::-1])
    return np.array(lower[:-1] + upper[:-1])


def perimeter(poly):
    return float(np.linalg.norm(poly - np.roll(poly, 1, 0), axis=1).sum()) if len(poly) >= 3 else 0.0


def coverage(pts, bins=BINS):
    """Share of the angle sectors round the middle of the hull that hold a cut point."""
    if len(pts) < 3:
        return 0.0
    c = hull(pts).mean(0)
    a = np.arctan2(pts[:, 1] - c[1], pts[:, 0] - c[0])
    return len(np.unique(((a + math.pi) / (2 * math.pi) * bins).astype(int) % bins)) / bins


def plane_axes(normal):
    """Two axes across the cut: the first points to the front (+X) as far as the normal allows."""
    u = np.array([1.0, 0.0, 0.0]) - normal * normal[0]
    if np.linalg.norm(u) < 1e-6:
        u = np.array([0.0, 1.0, 0.0]) - normal * normal[1]
    u /= np.linalg.norm(u)
    return u, np.cross(normal, u)


def landmark_frame(heads, names, lm):
    _, a, b, t, _, cut = LANDMARKS[lm]
    pa, pb = heads[names.index(a)], heads[names.index(b)]
    origin = pa + t * (pb - pa)
    if cut == "bone":
        n = (pb - pa) / np.linalg.norm(pb - pa)
    else:
        n = np.array([0.0, 0.0, 1.0])
    return origin, n


def measure(pos, tris, names, parent, dom, heads, lm):
    """One landmark on one body in the canonical frame: (value in metres, coverage). tris: the triangles to cut."""
    kind, a, _, _, regions, _ = LANDMARKS[lm]
    reg, side = bone_regions(names, parent)
    vreg, vside = np.array(reg)[dom], np.array(side)[dom]
    origin, normal = landmark_frame(heads, names, lm)
    keep = np.isin(vreg[tris], regions).all(1)
    t = tris[keep]
    if kind == "width":
        vid = np.unique(t)
        dz = pos[vid, 2] - origin[2]
        band = vid[(dz >= SHOULDER_BAND_M[0]) & (dz <= SHOULDER_BAND_M[1])]
        if len(band) == 0:
            return 0.0, 0.0
        return 2 * float(np.abs(pos[band, 1]).max()), 1.0
    if a.split("-")[1:2] == ["L"]:  # a limb: the right side mirrored onto the left
        p = pos.copy()
        p[vside == "R", 1] *= -1
        pts = section(p, t, origin, normal)
    else:  # the torso: both halves joined by mirroring
        pts = section(pos, t, origin, normal)
        pts = np.r_[pts, pts * [1, -1, 1]]
    if len(pts) < 3:
        return 0.0, 0.0
    u, v = plane_axes(normal)
    pts2 = np.c_[(pts - origin) @ u, (pts - origin) @ v]
    if a.split("-")[1:2] == ["L"]:  # keep the cut round this limb only (the other leg or the body lie further out)
        r = np.linalg.norm(pts2, axis=1)
        pts2 = pts2[r <= np.percentile(r, 50) * 2.0]
    return perimeter(hull(pts2)), coverage(pts2)


def segment_lengths(names, parent, heads):
    """Per Bip001 bone with a Bip001 parent chain: the distance from its parent joint to its head, in metres."""
    out = {}
    for k, n in enumerate(names):
        if n.startswith("Bip001") and parent[k] >= 0:
            out[n] = float(np.linalg.norm(heads[k] - heads[parent[k]]))
    return out


def box_lsq(a, b, lo, hi, rounds=2000):
    """min |a x - b|^2 with lo <= x <= hi, by cyclic coordinate descent (exact per coordinate)."""
    x = np.clip(np.zeros(a.shape[1]), lo, hi)
    col = (a * a).sum(0)
    r = b - a @ x
    for _ in range(rounds):
        moved = 0.0
        for k in range(a.shape[1]):
            if col[k] <= 0:
                continue
            nx = min(hi[k], max(lo[k], x[k] + (a[:, k] @ r) / col[k]))
            if nx != x[k]:
                r -= a[:, k] * (nx - x[k])
                moved = max(moved, abs(nx - x[k]))
                x[k] = nx
        if moved < 1e-12:
            break
    return x


def solve_mix(base, per_key, target, lo, hi, weight=None):
    """The key values x (lo <= x <= hi) whose linear girth model base + sum x_k (per_key[k] - base) is closest to
    target. base, target: per landmark; per_key: keys x landmarks (the girths with that key at 1). Landmarks with a
    target of None do not count. weight: per landmark (default 1)."""
    base, per_key = np.asarray(base, float), np.asarray(per_key, float)
    use = np.array([t is not None for t in target])
    tgt = np.array([t if t is not None else 0.0 for t in target], float)
    w = np.ones(len(base)) if weight is None else np.asarray(weight, float)
    a = ((per_key - base).T * w[:, None])[use]
    return box_lsq(a, ((tgt - base) * w)[use], np.asarray(lo, float), np.asarray(hi, float))


def main():
    import bpy

    args = sys.argv[sys.argv.index("--") + 1:]

    def opt(k, default=None):
        return args[args.index(k) + 1] if k in args else default

    fitbase, out, ref_path = args[:3]
    skin = opt("--skin").split(",")
    suit = opt("--suit").split(",") if opt("--suit") else []
    ref = read_glb(ref_path)
    rpos, rheads = canonical(ref["pos"], ref["heads"], ref["names"])
    on_eve = read_glb(opt("--suit-on-eve")) if suit else None
    eve_skin = opt("--eve-skin", "").split(",") if opt("--eve-skin") else []
    if on_eve:
        opos, oheads = canonical(on_eve["pos"], on_eve["heads"], on_eve["names"])

    def cut(g, pos, heads, slots, lm):
        t = [g["tris"][s] for s in slots if s in g["tris"]]
        if not t:
            return 0.0, 0.0
        return measure(pos, np.concatenate(t), g["names"], g["parent"], g["dom"], heads, lm)

    res = {}
    for lm in LANDMARKS:
        v, c = cut(ref, rpos, rheads, skin, lm)
        if c == 1.0 and LANDMARKS[lm][0] == "girth":  # a width over skin only says where the skin ends
            res[lm] = {"value": v, "source": "skin"}
            continue
        if suit:  # the suit (with any skin it shows) on her and on EVE: the difference is the body's
            sv, sc = cut(ref, rpos, rheads, suit + skin, lm)
            ev, ec = cut(on_eve, opos, oheads, suit + eve_skin, lm)
            if sc == 1.0 and ec == 1.0:
                res[lm] = {"delta": sv - ev, "source": "suit", "suit": sv, "suit_on_eve": ev, "skin_coverage": c}
                continue
        res[lm] = {"value": None, "source": "pfr", "skin_coverage": c}

    # PFR: Eve's mix and each key at 1, cut on its own armature
    factory = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=fitbase, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    for name in factory:
        bpy.data.objects.remove(bpy.data.objects[name])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    body = bpy.data.objects["fitbase_body"]
    names = [b.name for b in arm.data.bones]
    parent = [names.index(b.parent.name) if b.parent else -1 for b in arm.data.bones]
    heads = np.array([list(arm.matrix_world @ b.head_local) for b in arm.data.bones])
    me = body.data
    vg = {g.index: g.name for g in body.vertex_groups}
    dom = np.array([names.index(vg[max(v.groups, key=lambda g: g.weight).group]) for v in me.vertices])
    me.calc_loop_triangles()
    tris = np.array([list(t.vertices) for t in me.loop_triangles])
    keys = me.shape_keys.key_blocks
    ranges = {k.name: (k.slider_min, k.slider_max) for k in keys}
    fit = [k for k in FIT_KEYS if k in keys]
    mw = np.array(body.matrix_world)

    def girths(values):
        for k in keys:
            k.slider_max = max(k.slider_max, 1.0)
            k.value = values.get(k.name, 0.0)
        dg = bpy.context.evaluated_depsgraph_get()
        m = body.evaluated_get(dg).to_mesh()
        p = np.array([list(v.co) for v in m.vertices])
        body.evaluated_get(dg).to_mesh_clear()
        p = p @ mw[:3, :3].T + mw[:3, 3]
        cp, ch = canonical(p, heads, names)
        return [measure(cp, tris, names, parent, dom, ch, lm)[0] for lm in LANDMARKS]

    eve = {"FB_AbsSmooth": 1.0}
    base = girths(eve)
    per_key = [girths(dict(eve, **{k: 1.0})) for k in fit]
    for lm, b in zip(LANDMARKS, base):  # the suit route: Eve's skin is PFR at Eve's mix, the suit is as thick on both
        if res[lm]["source"] == "suit":
            res[lm]["value"] = b + res[lm]["delta"]
    target = [res[lm]["value"] for lm in LANDMARKS]
    lo = [max(ranges[k][0], 0.0) for k in fit]  # shortcut: negative slider values are not fitted; widen if needed
    hi = [ranges[k][1] for k in fit]
    x = solve_mix(base, per_key, target, lo, hi)
    mix = dict(eve, **{k: float(round(v, 3)) for k, v in zip(fit, x) if round(v, 3) != 0.0})
    solved = girths(mix)
    _, ch = canonical(heads, heads, names)
    out_json = {
        "ref": res,
        "joints": {"ref_heads": {n: [round(float(c), 5) for c in h] for n, h in zip(ref["names"], rheads)
                                 if n.startswith("Bip001")},
                   "ref_lengths": segment_lengths(ref["names"], ref["parent"], rheads),
                   "pfr_lengths": segment_lengths(names, parent, ch),
                   "ref_height": float(rpos[:, 2].max()), "pfr_height": None},
        "pfr": {"eve": dict(zip(LANDMARKS, base)), "keys": {k: dict(zip(LANDMARKS, g)) for k, g in zip(fit, per_key)},
                "solved": dict(zip(LANDMARKS, solved))},
        "mix": mix, "ranges": {k: ranges[k] for k in fit},
        "residual_cm": {lm: (None if t is None else round((s - t) * 100, 2))
                        for lm, s, t in zip(LANDMARKS, solved, target)},
    }
    tmp = out + ".partial"
    with open(tmp, "w") as f:
        json.dump(out_json, f, indent=1)
    os.replace(tmp, out)
    print("measure: mix", mix)
    print("measure: residual cm", out_json["residual_cm"])


if __name__ == "__main__":
    main()
