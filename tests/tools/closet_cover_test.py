#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/closet/cover.py helpers: sides, smoothing, and the soft crease that replaces the vulva."""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet"))
from cover import (areola_rim, clear_along, crease_window, envelope, fit_uv, from_spoke, groove_depth,  # noqa: E402
                   groove_sigma, loop_fit, pasty_push, pasty_rows, ridge, rounded_box, settle, side_of, smooth_cap,
                   smooth_normals, smooth_rows, smooth_target, smoothstep, spoke)
from cover import PASTY_FEATHER_M, PASTY_MARGIN_M, PUSH_M  # noqa: E402

# lateral coordinate in metres: Blender world Y of the imported body, + is Eve's left (Bip001-L-* bones)
assert side_of(-0.08) == "R"
assert side_of(0.08) == "L"
assert side_of(0.002) == "C"
assert side_of(-0.0049) == "C"
assert side_of(0.005) == "L"

t = smooth_target((9.0, 9.0, 9.0), [(0.0, 0.0, 0.0), (2.0, 0.0, 4.0), (0.0, 2.0, 0.0), (2.0, 2.0, -4.0)])
assert t == (1.0, 1.0, 0.0), t

assert smoothstep(0.0, 1.0, -1.0) == 0.0 and smoothstep(0.0, 1.0, 2.0) == 1.0 and smoothstep(0.0, 1.0, 0.5) == 0.5
assert smoothstep(1.0, 0.0, 0.25) == smoothstep(0.0, 1.0, 0.75)  # reversed edges fall instead of rise

# spokes: angle in the x-z plane round the lateral axis through the pelvis, lateral y, distance from the axis
for p in ((0.06, 0.01, 0.98), (0.02, -0.012, 0.922), (-0.03, 0.0, 0.925)):
    q = from_spoke(*spoke(p))
    assert max(abs(a - b) for a, b in zip(p, q)) < 1e-12, (p, q)
assert spoke((0.0, 0.0, 0.9))[0] < spoke((0.05, 0.0, 0.95))[0] < spoke((0.06, 0.0, 1.0))[0]  # front is up the angle

# groove depth (metres): nil on the mound, capped by Stellar Blade's own panty as the ray grid measures it, nil behind
mm = 0.001
assert groove_depth(0.050, 0.958) == 0.0 and groove_depth(0.055, 0.970) == 0.0
assert groove_depth(0.0, 0.922) == 0.0 and groove_depth(-0.005, 0.922) == 0.0 and groove_depth(-0.03, 0.925) == 0.0
assert groove_depth(-0.045, 0.940) == 0.0  # behind the axis the front table never applies


def angle(x, z):
    return math.atan2(z - 0.975, x)  # the spoke axis: x 0, z 0.975


# the groove is cut along the spoke: a below ray sees depth / |sin|, a front ray depth / |cos|
x, z = 0.010, 0.922
assert abs(groove_depth(x, z) - 1.0 * mm * abs(math.sin(angle(x, z)))) < 1e-12
x, z = 0.047, 0.950  # on the front both rays see it: the smaller wins (the below table there is 0.7 mm)
assert abs(groove_depth(x, z) - min(1.0 * mm * abs(math.cos(angle(x, z))), 0.7 * mm * abs(math.sin(angle(x, z))))) \
    < 1e-12
assert groove_depth(x, z) < 1.0 * mm * abs(math.cos(angle(x, z)))
pts = [(x * mm, z * mm) for x in range(-40, 56) for z in range(918, 962) if math.hypot(x, z - 975) > 40]
below = [groove_depth(x, z) / abs(math.sin(angle(x, z))) for x, z in pts]
assert max(below) <= 1.0 * mm + 1e-12, max(below)  # task-3b-recon-reference.md: 0.5-1.0 mm below, 0 by x 0
assert all(b == 0.0 for b, (x, _) in zip(below, pts) if x <= 0.0)
front = [groove_depth(x, z) / abs(math.cos(angle(x, z))) for x, z in pts if z >= 0.930 and x > 0]
assert max(front) <= 1.2 * mm + 1e-12, max(front)  # 0.5-1.2 mm at z 950-942
column = [groove_depth(0.05, 0.960 - i * 0.001) / abs(math.cos(angle(0.05, 0.960 - i * 0.001))) for i in range(9)]
assert all(a <= b for a, b in zip(column, column[1:])), column  # deepens from the mound down
assert abs(groove_sigma(0.04, 0.95) - 6.4 * mm) < 1e-12 and abs(groove_sigma(0.01, 0.922) - 5.5 * mm) < 1e-12
assert abs(groove_sigma(0.025, 0.925) - 5.95 * mm) < 1e-12

# the window along the spokes: 0 on the mound and behind the vulva, 1 between
assert crease_window(0.05, 0.960) == 0.0 and crease_window(0.045, 0.950) == 1.0 and crease_window(0.0, 0.922) == 1.0
assert crease_window(-0.043, 0.926) == 1.0 and crease_window(-0.052, 0.928) == 0.0
assert 0.0 < crease_window(-0.048, 0.928) < 1.0 and 0.0 < crease_window(0.05, 0.955) < 1.0

# envelope: a convex arc fitted on the lobes beside the slit, never below any sample of the window
ys = [i * 0.5 * mm for i in range(-24, 25)]
arc = [0.05 - 20.0 * y * y for y in ys]  # metres; lower at the sides, like the underside between the thighs
slit = [r - (0.006 if abs(y) < 3 * mm else 0.0) for y, r in zip(ys, arc)]
a, b, c = envelope(ys, slit, 5 * mm, 12 * mm)
assert abs(a - 0.05) < 1e-9 and abs(b + 20.0) < 1e-6 and abs(c) < 1e-9, (a, b, c)
bump = [r + (0.0004 if abs(abs(y) - 7 * mm) < 0.6 * mm else 0.0) for y, r in zip(ys, slit)]
a, b, c = envelope(ys, bump, 5 * mm, 12 * mm)
assert all(a + c * y + b * y * y >= r - 1e-12 for y, r in zip(ys, bump) if abs(y) <= 12 * mm)  # raised over a lobe
assert envelope(ys[:3], slit[:3], 5 * mm, 12 * mm) is None  # too few samples in the window
# the row fits are averaged along the spoke angle: a noisy row no longer kinks the crease. Gaps stay gaps.
rows = [(1.0, 5.0), (3.0, 5.0), None, (2.0, 7.0), (2.0, 7.0)]
out = smooth_rows(rows, 1, (0,))
assert out[2] is None and out[0] == (2.0, 5.0) and out[1] == (2.0, 5.0), out
assert out[3] == (2.0, 7.0) and out[4] == (2.0, 7.0), out
assert smooth_rows(rows, 0, (0, 1)) == rows
# the panty cap is eroded, then averaged: never above the cap it came from, no step left. Misses stay misses.
cap = [[5.0, 5.0, 5.0, 5.0, 5.0], [5.0, 5.0, 2.0, 5.0, 5.0], [5.0, 5.0, 5.0, 5.0, None], [5.0] * 5, [5.0] * 5]
out = smooth_cap(cap, 1)
assert out[2][4] is None
assert all(out[i][j] <= cap[i][j] + 1e-12 for i in range(5) for j in range(5) if cap[i][j] is not None), out
assert out[1][2] == 2.0 and 2.0 < out[0][0] <= 5.0 and out[4][4] == 5.0, out
# the crease as the recon measures it: ridges are the highest points 3 mm..hw out, the centre the mean of |y| <= 1.1 mm
ys = [i * mm for i in range(-25, 26)]
prof = [-1.0 * mm * math.exp(-y * y / (2 * (4 * mm) ** 2)) - (0.0 if abs(y) <= 10 * mm else 0.05 * (abs(y) - 10 * mm))
        for y in ys]
d, w = ridge(ys, prof, 25 * mm)
assert abs(w - 20 * mm) < 1e-12 and abs(d - (prof[15] - sum(prof[24:27]) / 3)) < 1e-12, (d, w)
assert ridge(ys, prof, 10 * mm)[1] == w  # the ridge window ends at hw
assert ridge(ys, [None if y < 0 else p for y, p in zip(ys, prof)], 25 * mm) is None  # one side missing

# the cover keeps off the skin: a close vertex moves along its push past every skin crossing, then until clear
flat_skin = lambda t: abs(0.1 * mm + t)  # noqa: E731 (a vertex 0.1 mm over a flat skin, pushed straight out)
t = clear_along(flat_skin, [], 0.3 * mm, 0.01 * mm, 1 * mm)
assert abs(t - 0.2 * mm) < 0.011 * mm and flat_skin(t) >= 0.3 * mm, t
fold = lambda t: min(abs(t - 0.2 * mm), abs(0.1 * mm + t))  # noqa: E731 (a fold 0.2 mm out, crossed on the way)
t = clear_along(fold, [0.2 * mm], 0.3 * mm, 0.01 * mm, 1 * mm)
assert t > 0.2 * mm and fold(t) >= 0.3 * mm and fold(t) < 0.32 * mm, t
assert clear_along(flat_skin, [], 0.3 * mm, 0.01 * mm, 0.1 * mm) is None  # not clear within reach
assert clear_along(lambda t: 0.5 * mm, [], 0.3 * mm, 0.01 * mm, 1 * mm) == 0.0  # already clear: it stays

# band normals: a speck (one normal off) is averaged into its neighbours'. The fixed vertices keep theirs.
line = {i: (0.0, 0.0, 1.0) for i in range(7)}
line[3] = (1.0, 0.0, 0.0)
adj = {i: [j for j in (i - 1, i + 1) if 0 <= j < 7] for i in range(7)}
soft = smooth_normals(line, adj, [2, 3, 4], 4)
assert soft[0] == soft[1] == soft[5] == soft[6] == (0.0, 0.0, 1.0) and line[3] == (1.0, 0.0, 0.0)
assert soft[3][2] > 0.8 and all(abs(math.sqrt(sum(c * c for c in n)) - 1.0) < 1e-12 for n in soft.values()), soft
assert smooth_normals(line, adj, [3], 0) == line

# the pasty comes down onto the nipple from above: it stops PUSH_M off the skin and bridges a narrow slit.
# A point on the middle line of a slit 0.4 mm wide with its lips 1 mm below the start:
slit = lambda t: math.hypot(1.0 * mm - t, 0.2 * mm) if t < 1.0 * mm else 0.2 * mm  # noqa: E731
t = settle(slit, 0.3 * mm, 0.01 * mm, 3 * mm)
assert abs(t - (1.0 - math.sqrt(0.05)) * mm) < 0.011 * mm and slit(t) >= 0.3 * mm, t  # over the lips, not in the slit
assert settle(slit, 0.3 * mm, 0.01 * mm, 0.5 * mm) <= 0.5 * mm  # comes down no further than reach
assert settle(lambda t: 0.1 * mm, 0.3 * mm, 0.01 * mm, 1 * mm) is None  # starts too close: no pasty point

# the pasty's outer edge feathers onto the skin: 0 off it at the rim, PUSH_M from PASTY_FEATHER_M in, never more.
# The feather lies past the pigment edge (inside the margin): over the pigment the pasty keeps PUSH_M
assert pasty_push(0.0) == 0.0 and pasty_push(PASTY_FEATHER_M) == PUSH_M and pasty_push(0.01) == PUSH_M
steps = [pasty_push(k * PASTY_FEATHER_M / 20) for k in range(21)]
assert all(b >= a for a, b in zip(steps, steps[1:])) and 0.0 < steps[1] < steps[10] < PUSH_M, steps
assert PASTY_FEATHER_M < PASTY_MARGIN_M[0]
# the rows past the nipple out to a rim at 12 mm: the inner ones PUSH_M off the skin, then at least three rows inside
# the feather ramp down (the edge is a feather, not a one-row bevel), then the rim on the skin
rows = pasty_rows(0.007, 0.012, 4)
radii, pushes = [r for r, _ in rows], [h for _, h in rows]
assert all(b > a for a, b in zip(radii, radii[1:])) and radii[-1] == 0.012 and pushes[-1] == 0.0, rows
assert all(h == PUSH_M for r, h in rows if 0.012 - r > PASTY_FEATHER_M - 1e-9), rows
ramp = [h for r, h in rows if 0.012 - r < PASTY_FEATHER_M - 1e-9]
assert len(ramp) >= 4 and all(b < a for a, b in zip(ramp, ramp[1:])) and 0.0 < ramp[-2] < ramp[0] < PUSH_M, rows

# the patch UVs come from a cubic fit of the body UVs around it: a cubic map is found again, also inside the ring
cubic = lambda x, y: (0.5 + 2 * x - y + 30 * x * y + 400 * x ** 3, 0.8 + x + 3 * y - 20 * y * y)  # noqa: E731
ring = [(r * math.cos(a / 10), r * math.sin(a / 10)) for r in (0.030, 0.040, 0.050) for a in range(63)]
uv_at = fit_uv(ring, [cubic(x, y) for x, y in ring])
for x, y in ((0.0, 0.0), (0.01, -0.005), (0.045, 0.02)):
    assert all(abs(p - q) < 1e-9 for p, q in zip(uv_at(x, y), cubic(x, y))), (uv_at(x, y), cubic(x, y))

# the pasty is sized from the areola pigment round (2, 1) mm: index 1 to 13 mm, then 0.5 falling to 0 at 15 mm, on a
# grid of 0.2 mm samples. The skin on its left half is painted darker (index 0.3): its edge is the same.
# A dark spot on the skin further out (a mole) does not pull the centre.
def pigment(x, y):
    r = math.hypot(x - 2 * mm, y - 1 * mm)
    fade = 1.0 if r < 13 * mm else max(0.0, (15 * mm - r) / (4 * mm))
    return (max(fade, 0.3) if x < 2 * mm else fade) + (0.9 if math.hypot(x - 27 * mm, y) < mm else 0)


grid = [(i * 0.2 * mm, j * 0.2 * mm) for i in range(-140, 141) for j in range(-140, 141)]
cx, cy, edges, roundness = areola_rim([(x, y, 0.04, pigment(x, y)) for x, y in grid], 0.15, 8 * mm, 0.25 * mm, 32,
                                     (19 * mm, 24 * mm))
assert abs(cx - 2 * mm) < 0.02 * mm and abs(cy - 1 * mm) < 0.02 * mm, (cx, cy)  # area-weighted, not the grid centre
# the 0.5 line at 13 mm, the fade to index 0.15 of the way to 1 from the skin's mean 0.15 (0.28) 1 mm wide
assert len(edges) == 32 and all(13.75 * mm <= e <= 14.25 * mm for e in edges), edges
assert roundness < 0.15 * mm, roundness
# the rim follows the edge smoothed: a loop of low harmonics is kept, a jagged one smoothed
mid = [2 * math.pi * (k + 0.5) / 32 for k in range(32)]
fit = loop_fit([15 + math.cos(t) - 0.5 * math.sin(2 * t) for t in mid], 3)
assert all(abs(fit(t) - (15 + math.cos(t) - 0.5 * math.sin(2 * t))) < 1e-9 for t in (0.0, 1.0, 4.0))
fit = loop_fit([15 + (0.5 if k % 2 else -0.5) for k in range(32)], 3)
assert all(abs(fit(t) - 15) < 1e-9 for t in mid), [fit(t) for t in mid]
# the cover's cut line: negative inside, 0 on the rim, a quarter circle round each corner
assert abs(rounded_box((-1 * mm, -5 * mm), 3 * mm) + 1 * mm) < 1e-12  # inside, away from a corner: the nearest side
assert abs(rounded_box((1 * mm, -5 * mm), 3 * mm) - 1 * mm) < 1e-12  # outside one side, away from a corner
assert abs(rounded_box((0.0, 0.0), 3 * mm) - (math.sqrt(18) - 3) * mm) < 1e-12  # the corner is cut round
assert abs(rounded_box((-3 * mm + 3 * mm * math.cos(0.3), -3 * mm + 3 * mm * math.sin(0.3)), 3 * mm)) \
    < 1e-12  # on the quarter circle


# The cover's vertex order must be the same on every run: underwear.py fits the bra's nipple points on it. A BMesh
# element hashes by its address, so a set of them iterates in a new order each run. cover.py iterates no set into a
# loop, a bmesh op or a list. It keeps the order with dict.fromkeys. The names below hold sets whose order reaches no
# output: a membership test, a count, a minimum or one value per vertex.
ORDER_FREE = {"factory", "verts", "touched", "cover_verts"}


def set_iterations(source):
    """The set expressions and set-valued names (outside ORDER_FREE) that source iterates, unparsed."""
    import ast

    tree = ast.parse(source)

    def is_set(n):
        return isinstance(n, (ast.Set, ast.SetComp)) or (isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
                                                         and n.func.id == "set" and n.args)

    names = {t.id for n in ast.walk(tree) if isinstance(n, ast.Assign) and is_set(n.value)
             for t in n.targets if isinstance(t, ast.Name)}
    used = [n.iter for n in ast.walk(tree) if isinstance(n, (ast.For, ast.comprehension))]
    used += [n.value for n in ast.walk(tree) if isinstance(n, ast.Starred)]
    calls = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and not (
        isinstance(n.func, ast.Name) and n.func.id in ("set", "len", "min", "max", "any", "all", "sum"))]
    used += [a for n in calls for a in n.args + [k.value for k in n.keywords]]
    return [ast.unparse(n) for n in used if is_set(n) or (isinstance(n, ast.Name) and n.id in names - ORDER_FREE)]


with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools", "closet", "cover.py"),
          encoding="utf-8") as f:
    bad = set_iterations(f.read())
assert not bad, ("cover.py iterates a set of BMesh elements: its output order changes run to run", bad)
assert set_iterations("for v in {a for a in b}: pass") and set_iterations("x = set(b)\nf(verts=x)")
assert set_iterations("ops(geom=[*{v for v in b}])") and not set_iterations("y = [v for v in dict.fromkeys(b)]")
print("closet_cover_test ok")
