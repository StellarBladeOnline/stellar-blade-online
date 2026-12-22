#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Turn the generated fabric and metal swatches into tileable PBR sets for UE 4.26.

Run: python -I tools/closet/swatches.py <swatches dir>   (numpy + Pillow; Blender renders the shaded previews)
Reads <dir>/raw/<name>.png (2048 RGB). Writes per swatch <dir>/<name>/T_SBO_<Name>_{B,N,ORM}.png at 2048 and
the same names in <dir>/<name>/1024/, then <dir>/swatches.json and <dir>/preview/ (<name>_tile2x2.png,
<name>_shaded.png, contact.png).
B: baked light removed by a per-channel large-radius flatten, then made seamless (seam_coverstitch along x only,
its band centred). N: DirectX (green = -Y) from the high-passed luminance. ORM: R occlusion, G roughness,
B metallic, like the T_*_ORM.png of build/ci09/tex2.
"""
import json
import os
import subprocess
import sys

import numpy as np

# tile: axes that tile. flat: flatten sigma (px). crop: border dropped before anything (px). hp: high-pass sigma
# for the height (px). fine: keep only detail finer than this (px) around the mean colour, for sources whose folds
# or blotches reach into every coarser band. ns: normal strength. rough: roughness range. metal: metallic. cm: cm per tile on a garment.
MATS = {
    "spandex": dict(flat=96, hp=12, ns=1.6, rough=(0.55, 0.72), cm=10),
    "rib_elastic": dict(flat=48, hp=16, ns=2.2, rough=(0.62, 0.80), cm=6),
    "piping": dict(flat=96, hp=10, ns=2.0, rough=(0.32, 0.48), cm=4),
    "gold_brushed": dict(flat=48, hp=8, ns=0.6, rough=(0.18, 0.34), metal=1, cm=8),
    "seam_coverstitch": dict(tile="x", flat=256, hp=12, ns=2.0, rough=(0.58, 0.78), cm=8),
    "jersey": dict(flat=96, hp=10, ns=1.8, rough=(0.62, 0.80), cm=10),
    "twill": dict(flat=96, hp=12, ns=1.8, rough=(0.62, 0.82), cm=12),
    "leather_black": dict(flat=96, hp=16, ns=1.4, rough=(0.45, 0.62), cm=20),
    "nylon_mesh": dict(flat=96, hp=12, ns=2.0, rough=(0.52, 0.68), cm=8),
    "gunmetal": dict(flat=48, hp=8, ns=0.6, rough=(0.24, 0.40), metal=1, cm=8),
    "chiffon": dict(flat=96, fine=6, hp=6, ns=1.2, rough=(0.58, 0.76), cm=10),
    "velvet_crimson": dict(flat=96, crop=40, hp=10, ns=1.0, rough=(0.85, 0.97), cm=15),
    "satin_red": dict(flat=8, fine=6, hp=6, ns=0.3, rough=(0.28, 0.40), cm=20),
    "cord_braided_red": dict(flat=96, hp=24, ns=2.6, rough=(0.48, 0.66), cm=5),
}
SIZE = 2048
AO_K = 0.08  # occlusion darkens a cavity 3 sd deep to 1 - 3 * AO_K
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe")


def blur(a, sigma, wrap=False):
    """Gaussian blur over axes 0 and 1 by FFT. wrap: the image tiles; else an odd reflection pads it, which keeps
    a linear ramp linear up to the edge."""
    a = np.asarray(a, float)
    p = 0 if wrap else min(int(3 * sigma) + 1, a.shape[0] - 1, a.shape[1] - 1)
    if p:
        a = np.pad(a, [(p, p), (p, p)] + [(0, 0)] * (a.ndim - 2), mode="reflect", reflect_type="odd")
    fy, fx = np.fft.fftfreq(a.shape[0]), np.fft.rfftfreq(a.shape[1])
    g = np.exp(-2 * (np.pi * sigma) ** 2 * (fy[:, None] ** 2 + fx[None, :] ** 2))
    if a.ndim == 3:
        g = g[..., None]
    out = np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g, s=a.shape[:2], axes=(0, 1))
    return out[p:out.shape[0] - p, p:out.shape[1] - p] if p else out


def flatten(rgb, sigma):
    """Divide each channel by its own large-radius blur and restore its mean: gradients, vignettes and folds go,
    detail finer than sigma and the mean colour stay."""
    rgb = np.asarray(rgb, float)
    return np.clip(rgb * rgb.mean(axis=(0, 1)) / np.maximum(blur(rgb, sigma), 1e-3), 0.0, 1.0)


def fine_only(rgb, sigma, env=32):
    """The mean colour plus only the detail finer than sigma, its local contrast evened out over env px, so crease
    edges and blotches that sit in every coarser band cannot mottle B, N or roughness. rgb must tile.
    The detail is the luminance's, applied as one relative factor to every channel: a channel whose own envelope
    still followed the folds would mottle once the GPU filters it in linear space."""
    rgb = np.asarray(rgb, float)
    lum = rgb @ [0.2126, 0.7152, 0.0722]
    d = lum - blur(lum, sigma, wrap=True)
    rms = np.sqrt((d * d).mean())
    e = np.maximum(np.sqrt(blur(d * d, env, wrap=True)), 0.25 * rms)  # floor: flat areas keep their noise low
    return np.clip(rgb.mean(axis=(0, 1)) * (1 + d * rms / e / lum.mean())[..., None], 0.0, 1.0)


def _shift(a, axis, q):
    """The roll near half the size along axis where the fine detail best matches itself inside the blend zone
    (weights q along axis), so a regular weave lines up with its rolled copy there and the blend does not ghost."""
    g = detail(a.mean(axis=-1) if a.ndim == 3 else a, 16)
    n = g.shape[axis]
    q = q.reshape([-1 if i == axis else 1 for i in range(2)])
    ac = np.fft.ifft(np.fft.fft(q * g, axis=axis) * np.conj(np.fft.fft(g, axis=axis)), axis=axis)
    ac = ac.real.sum(axis=1 - axis)  # ac[d] = sum q[i] g[i] g[i - d]
    lo, hi = 3 * n // 8, 5 * n // 8
    return lo + int(np.argmax(ac[lo:hi + 1]))


def make_seamless(a, axes="xy", band=0.3):
    """Blend the image with a copy of itself rolled by about half along each axis in axes. Near the edges only
    the rolled copy shows, which is continuous across the wrap; the rolled copy's own seam sits mid-image where
    only the original shows. The blend keeps the variance so the transition does not go soft."""
    a = np.asarray(a, float)
    m = a.mean(axis=(0, 1))
    for axis in [1 if c == "x" else 0 for c in axes]:
        n = a.shape[axis]
        t = (np.arange(n) + 0.5) / n
        e = np.clip(np.minimum(t, 1 - t) / band, 0, 1)
        w = e * e * (3 - 2 * e)
        r = np.roll(a, _shift(a, axis, w * (1 - w)), axis=axis)
        w = w.reshape([-1 if i == axis else 1 for i in range(a.ndim)])
        a = m + (w * (a - m) + (1 - w) * (r - m)) / np.sqrt(w * w + (1 - w) ** 2)
    return np.clip(a, 0.0, 1.0)


def height_to_normal_dx(h, strength):
    """Tangent normal map, DirectX convention (UE): green = -Y, so a height rising down the image gives G < 0.5.
    Central differences wrap, for a tiling height. Returns HxWx3 in 0..1."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2  # rows go down the image
    n = np.stack([-strength * gx, -strength * gy, np.ones_like(h)], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def orm_pack(ao, rough, metal):
    """R occlusion, G roughness, B metallic; metal may be a scalar."""
    return np.clip(np.stack(np.broadcast_arrays(ao, rough, metal), axis=-1), 0.0, 1.0)


def detail(lum, sigma):
    """High-passed luminance in standard deviations: the height every other map comes from."""
    d = lum - blur(lum, sigma, wrap=True)
    return d / max(d.std(), 1e-6)


def half(a):
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4


def build_one(name, mat, raw):
    rgb = raw
    if mat.get("crop"):
        from PIL import Image

        c = mat["crop"]
        im = Image.fromarray((raw[c:-c, c:-c] * 255 + 0.5).astype(np.uint8))
        rgb = np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), float) / 255
    rgb = make_seamless(flatten(rgb, mat["flat"]), mat.get("tile", "xy"))
    if mat.get("fine"):
        rgb = fine_only(rgb, mat["fine"])
    lum = rgb @ [0.2126, 0.7152, 0.0722]
    if mat.get("tile", "xy") == "x":  # roll the stitch band, the rows busiest in detail, to the middle
        busy = blur((detail(lum, 8) ** 2).mean(axis=1)[:, None], 24)[:, 0]
        k = SIZE // 2 - int(np.argmax(busy))
        rgb, lum = np.roll(rgb, k, 0), np.roll(lum, k, 0)
    h = detail(lum, mat["hp"])
    lo, hi = mat["rough"]
    rough = lo + (hi - lo) * np.clip(0.5 - 0.2 * h, 0, 1)  # raised, lit threads smoother, cavities rougher
    ao = 1 - AO_K * np.clip(-blur(h, 1.5, wrap=True), 0, 3)
    return {"B": rgb, "N": height_to_normal_dx(h, mat["ns"]), "ORM": orm_pack(ao, rough, float(mat.get("metal", 0)))}


def save(path, a):
    from PIL import Image

    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)


def camel(name):
    return "".join(p.capitalize() for p in name.split("_"))


def build(root):
    from PIL import Image

    prev = os.path.join(root, "preview")
    index = {}
    for name, mat in MATS.items():
        raw = np.asarray(Image.open(os.path.join(root, "raw", name + ".png")).convert("RGB"), float) / 255
        assert raw.shape[:2] == (SIZE, SIZE), (name, raw.shape)
        maps = build_one(name, mat, raw)
        files = {}
        for k, a in maps.items():
            fn = "T_SBO_%s_%s.png" % (camel(name), k)
            save(os.path.join(root, name, fn), a)
            save(os.path.join(root, name, "1024", fn), half(a))
            files[k] = "%s/%s" % (name, fn)
        save(os.path.join(prev, name + "_tile2x2.png"), half(half(np.tile(maps["B"], (2, 2, 1)))))
        index[name] = {
            "files": files,
            "files_1024": {k: "%s/1024/%s" % (name, os.path.basename(v)) for k, v in files.items()},
            "tiles": mat.get("tile", "xy"),
            "cm_per_tile": mat["cm"],
            "roughness": list(mat["rough"]),
            "normal_strength": mat["ns"],
            "metallic": mat.get("metal", 0),
        }
        print(name, "done", flush=True)
    with open(os.path.join(root, "swatches.json"), "w") as f:
        json.dump(index, f, indent=1)
    subprocess.run([BLENDER, "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", "render", root],
                   check=True)
    contact(root)


def contact(root):
    from PIL import Image, ImageDraw

    cell, cols = 320, 4
    names = list(MATS)
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 2 * cell, rows * (cell + 20)), (24, 24, 24))
    draw = ImageDraw.Draw(sheet)
    for i, name in enumerate(names):
        x, y = (i % cols) * 2 * cell, (i // cols) * (cell + 20)
        for j, kind in enumerate(("tile2x2", "shaded")):
            im = Image.open(os.path.join(root, "preview", "%s_%s.png" % (name, kind))).convert("RGB")
            sheet.paste(im.resize((cell, cell), Image.LANCZOS), (x + j * cell, y + 20))
        draw.text((x + 4, y + 4), name, fill=(230, 230, 230))
    sheet.save(os.path.join(root, "preview", "contact.png"))


def render(root):
    """Inside Blender: each set on a draped cloth strip under a neutral key, fill and grey world, EEVEE."""
    import bpy

    sc = bpy.context.scene
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = 768
    sc.view_settings.view_transform = "Standard"
    sc.world = sc.world or bpy.data.worlds.new("W")
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.18, 0.18, 0.18, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6

    bpy.ops.mesh.primitive_grid_add(x_subdivisions=160, y_subdivisions=160, size=2)
    cloth = bpy.context.active_object
    for v in cloth.data.vertices:  # two soft folds plus a roll toward the camera, like a draped panel
        x, y = v.co.x, v.co.y
        v.co.z = 0.12 * np.sin(2.6 * x + 0.6 * y) - 0.25 * x * x
    bpy.ops.object.shade_smooth()
    for name, d in [("Key", (40, 0, 35)), ("Fill", (55, 0, -120))]:
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        light.data.energy, light.data.size = (300, 4) if name == "Key" else (90, 6)
        light.rotation_euler = [np.radians(a) for a in d]
        light.location = [4 * np.sin(np.radians(d[0])) * np.sin(np.radians(d[2])),
                          -4 * np.sin(np.radians(d[0])) * np.cos(np.radians(d[2])), 4 * np.cos(np.radians(d[0]))]
        sc.collection.objects.link(light)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.location, cam.rotation_euler = (0, -2.6, 2.0), (np.radians(52), 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam

    index = json.load(open(os.path.join(root, "swatches.json")))
    for name, entry in index.items():
        mat = bpy.data.materials.new(name)
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        uv = nt.nodes.new("ShaderNodeTexCoord")
        scale = nt.nodes.new("ShaderNodeMapping")
        scale.inputs["Scale"].default_value = (2, 2 if entry["tiles"] == "xy" else 1, 1)
        nt.links.new(uv.outputs["UV"], scale.inputs["Vector"])
        tex = {}
        for k in ("B", "N", "ORM"):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(root, entry["files"][k]))
            t.image.colorspace_settings.name = "sRGB" if k == "B" else "Non-Color"
            nt.links.new(scale.outputs["Vector"], t.inputs["Vector"])
            tex[k] = t
        orm = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex["ORM"].outputs["Color"], orm.inputs["Color"])
        ao = nt.nodes.new("ShaderNodeMix")
        ao.data_type, ao.blend_type = "RGBA", "MULTIPLY"
        ao.inputs["Factor"].default_value = 1
        nt.links.new(tex["B"].outputs["Color"], ao.inputs["A"])
        nt.links.new(orm.outputs["Red"], ao.inputs["B"])
        nt.links.new(ao.outputs["Result"], bsdf.inputs["Base Color"])
        nt.links.new(orm.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(orm.outputs["Blue"], bsdf.inputs["Metallic"])
        # Blender reads OpenGL normals: flip the DirectX green back
        sep, comb = nt.nodes.new("ShaderNodeSeparateColor"), nt.nodes.new("ShaderNodeCombineColor")
        inv = nt.nodes.new("ShaderNodeMath")
        inv.operation, inv.inputs[0].default_value = "SUBTRACT", 1.0
        nt.links.new(tex["N"].outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], inv.inputs[1])
        nt.links.new(sep.outputs["Red"], comb.inputs["Red"])
        nt.links.new(inv.outputs["Value"], comb.inputs["Green"])
        nt.links.new(sep.outputs["Blue"], comb.inputs["Blue"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(comb.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        cloth.data.materials.clear()
        cloth.data.materials.append(mat)
        sc.render.filepath = os.path.join(root, "preview", name + "_shaded.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if args and args[0] == "render":
        render(args[1])
    else:
        build(args[0])
