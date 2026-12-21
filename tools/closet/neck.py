#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Fit the top neck ring of a curated body onto a character's game head, so the two meet with no seam.

Run: blender -b --factory-startup --python-exit-code 1 -P tools/closet/neck.py --
  <body.fbx> <head.glb> <head base colour .png> <skin map folder> <out.fbx>
  [--orss <head ORSS .png> <body ORSS .png>] [--normal <head normal .png> <body normal .png>] [--ref <body.glb> <slot>]
  [--head-out <head.fbx>]
body.fbx is a curated body build (build/sbo01/body/sbo_eve_body_cover.fbx). head.glb is the glTF export of the game
head (Y up, metres, bind pose). The head colour map is the base colour of the head's skin slot. The skin map folder
holds the character's skin maps (SKIN_MAPS). OG_SBFBX must point at the Stellar Blade FBX exporter fork (see bake.py).
Writes <out.fbx>, <out.fbx without extension>.json (the numbers below) and the changed maps in <out folder>/tex/.
With --orss the body's ORSS map (occlusion, roughness, specular) takes the head's in the neck band the same way as
the colour. With --normal the body's normal map takes the head's normal detail (see Detail). The written maps only
help if the body's material uses them: the run writes them, the material wiring is the build's job.

Shape. The body's neck ring is its open boundary loop nearest the head's lowest open loop (the head ring). First the
rows of quads under it get NECK_CUTS new edge loops (band_loops, add_loops): the head's neck turns 40 to 55 degrees
into the body's shoulder there, so the turn needs more rows to spread over (the first body rows lie about 2, 6, 12
and 19 mm under the fitted ring). The new vertices, UVs, colours, weights and normals blend those of their rung's
ends, inside one old quad. With as many vertices on both, each body ring vertex goes onto the head ring vertex
nearest in angle round the head ring's centre (one turn of the order for the whole ring), so the two polylines are
one. Else it goes to the head ring at its own angle. The body vertices within BAND_M of the ring (straight-line
distance to the ring polyline) move by a least squares solve (see fit): the move bends as little as it can, the
surface bends as little as it can (read with the head's rows over the ring, so the body leaves the ring along the
head's surface and turns into the shoulder over the rows) and each body face on a ring edge lies in the plane of the
head face on that edge (ring_faces), so the seam has no crease. No other vertex moves. The run fails if the seam
crease p90 is over the head's own edge p90 in the CREASE_REF_M over the ring.
Shoulder: then the body's shoulder top 4 to 90 mm from the ring (RESHAPE_HOLD_M, RESHAPE_M) at the sides and the
back moves along its normals so the surface, read with the head's rows over the ring, bends as little as it can
(shoulder_reshape). The fit alone turns the head's neck 25 to 35 degrees into the shoulder within 5 mm under the ring
at the sides: that turn draws a line in a head turn. The move fades out C1 to 0 at RESHAPE_M and over the arc ends
(RESHAPE_ARC_DEG, the throat keeps its shape). The move keeps the shoulder's volume (RESHAPE_KEEP_VOLUME). The run
fails if a vertex past RESHAPE_M moves.
Front: before the shoulder reshape the body FRONT_M under the front of the ring is redrawn along its meridians
(front_fair): each starts with the head's pitch and turn at the ring and ends on the body's own meridian FRONT_M down
with its pitch and turn, so the turn from the throat into the chest spreads over 15 to 25 mm. The fit alone turns it
within 7 mm, so a glossy highlight on the throat ends on the ring. Full to FRONT_ARC_DEG[0] from the front, gone at
FRONT_ARC_DEG[1]. The run fails if a meridian has no solution or folds, or if a vertex past FRONT_M moves.
Normals: the ring corners take the head ring's normal. In the fade each corner's own normal (turned with the surface)
is blended into the head normal at its angle by w = 1 - smoothstep(distance / BAND_M). The reshaped corners past the
fade keep their own normal turned with the surface. Every moved corner then lies at most NORMAL_OFF_MAX_DEG off the
welded surface's own normal (weld_normals; on the ring the mean of the body's and the head's), else it is turned back
to that limit (clamp_turn). The run fails past the limit.
Weights: the ring vertices take the head ring vertex's bone weights, so the seam has no gap in any pose. The body
under the ring, to WEIGHT_BAND_M along the surface (edge paths), takes the weights that bend least across the ring:
the head's rows over the ring and the body past the band are held, the band between is solved (skin_fill). So the
head's weight slope runs on down the neck with no kink: a kink is a fold at the ring when the neck bends. The
clavicle shares come from a second fill over CLAVICLE_BAND_M (spread_columns, the difference goes to Spine2), so their
ramp bends less near the ring when the shoulders shrug. A game head
made to sit under a collar has a ring that is mostly Spine2 with a Neck share that rises up the head, where a body
made for its own head has mostly Neck at its ring. With --ref (the game's own body for that head, read at run time,
and its skin slot) the body REF_FROM_M to REF_TO_M under the ring takes that body's split between REF_BONES where its
skin lies within REF_NEAR_M (ref_split), held in a second fill. It is an option: where the head ring has no clavicle
share, a clavicle share held this close under the ring folds the body more when the shoulders shrug than the plain
fill does. The head ring's bones must sit where the body's do (BONE_TOL_M), so both land alike.
Head (--head-out, ruling R72): the game head folds its own lowest 20 mm in a head turn (its Neck share climbs 0.2 to
0.69 there), so no body change removes the line at the ring. With --head-out the run also writes SBO's own copy of the
head: the Neck share is solved across the ring on the body to JOINT_BAND_M and on the head to HEAD_BAND_M as one
surface (joint_fill), the Head share across the ring on the body to RING_BAND_M only, the Ab-NeckSub share on the
head's rows only. Then the Neck and Head shares within RING_MATCH_BODY_M under and RING_MATCH_HEAD_M over the ring move
until both meshes' normals, rebuilt from their own posed faces, turn alike at the ring (ring_match): apart, they draw a
thin line on it. The head past HEAD_BAND_M (60 mm, ruling R76) keeps its weights, and no head vertex moves. The copy
is written with its glb's positions, normals, UVs, colours, materials and morph targets, skinned to a copy of the
body's armature that also holds every glb joint the body lacks (the face joints and sockets, at their glb rest
frames), by write_head, with <head.fbx without extension>.json. The game's own head asset is never written. The run
fails if a head row past HEAD_BAND_M would change.
Colour: the mean head colour 0 to SAMPLE_M above the ring and the body colour 0 to SAMPLE_M under it, per SECTORS
sector round the ring, give a gain per sector. The body texels take it in full to COLOUR_HOLD_M from the ring and
fade it out by COLOUR_FADE_M (60 mm, past the 30 mm shape fade: the skin tone changes slowly down the neck). One gain
per texel, so a texel two triangles share is changed once.
Detail: in the top DETAIL_M of the body the gained colour (and ORSS) goes over into the head's own texels mirrored
across the ring (a body point d under the ring takes the head texel d over it at its angle), in full to DETAIL_HOLD_M,
gone at DETAIL_M. So the head's skin detail runs on over the seam. Normal maps the same way, as world vectors in the
plane of the surface (the head's from its own UV frame, written back in the body's UV frame). Unreal normal maps are
read with green down (DirectX). The changed texels also go DILATE_PX texels into the map space no triangle uses.
ORSS moves all 4 channels (LAYER_CHANNELS): the head's 4th channel reads about 149 over the ring, Eve's body 111.
Skin detail: the body's own texel detail (what a DETAIL_LP_M box mean leaves) is weaker than the head detail mirrored
into its top. So under the mirror the skin reads smoother than the head next to it. On the base slot the body's
own detail is lifted to the mirrored detail's strength (match_detail; colour and normal x, y; ORSS needs none), in
full to DETAIL_M, gone at COLOUR_FADE_M. Inside the mirror zone the lift acts on the body's share of the blend only
(lift_band; a texel the mirror read nothing for is all the body's). The mirror's cross-fade of two unrelated
textures loses detail (0.71 of it at half and half): keep_detail gives it back.
Midline: the body's own normal map tilts apart on the two sides of its middle column at the throat (level_midline). The
two sides meet there with a jump of up to 6 degrees that the detail lift doubles: a highlight on the throat ends on it in
a straight vertical edge. The run takes the tilt off the body's normal map before the detail goes on.
UV: a body whose ring corners copy the UV of the row under the ring (Eve's curated body does: its top faces have no
UV height, so their tangents are undefined and a normal map draws a line along the seam) gets UVs for those corners
from the faces round them (ring_uv). The run fails if the new faces cover another face's texels or turn over.
The helpers above main() need numpy only (tests/tools/closet_neck_test.py runs them without Blender).
"""
import json
import os
import struct
import sys

import numpy as np

BAND_M = 0.03  # the shape and normal fade down the neck
BAND_MARGIN_M = 0.03  # mesh past the band the bending solve reads (two rings of neighbours)
WEIGHT_BAND_M = 0.06  # the bone weights change this far under the ring, along the surface (see skin_fill)
WEIGHT_MARGIN_M = 0.03  # mesh past the weight band held at its own weights (two rings of neighbours)
# the clavicle shares are filled over a wider band than the other bones (spread_columns, the rest goes to Spine2). Over
# WEIGHT_BAND_M their ramp bends 8 to 15 mm under the ring at the sides: a 15 degree shrug raised the band's curvature
# 15.5 1/m (R2b2 14.0). Over 90 mm it rises 8.0. The other bones keep the 60 mm fill: wider, a 45 degree head turn
# folds the band more (dihedral rise 6.9 against 4.8 degrees)
CLAVICLE_BAND_M = 0.09
CLAVICLE_BONES = ("Bip001-L-Clavicle", "Bip001-R-Clavicle")
HEAD_ROWS_M = 0.03  # the head's rows over the ring: held at the head's weights (skin_fill), read by the fit's bending
# with --head-out (SBO's own copy of the head, ruling R72): the shares of JOINT_BONES are solved across the ring on
# the body to JOINT_BAND_M and on the head to HEAD_BAND_M (joint_fill). The head past HEAD_BAND_M is never changed.
# 60 mm (ruling R76): with 30 mm the slope change lands at the band's top and leaves a crease in a turn, tilt or nod
HEAD_BAND_M = 0.06
# 100 mm is Schizo's pick (R4b) out of 120, 100, 90 and 75 mm. In a 45 degree turn the tendon band 3 to 6 mm under the
# ring is weaker than at 120 mm (side near 6.37 against 7.35). At 90 mm and under soft patches show on the neck and at
# 60 mm the body folds past its gate 30 to 60 mm under the ring
JOINT_BAND_M = 0.10
JOINT_BONES = ("Bip001-Neck",)
# Bip001-Head (R2f): solved on the head's rows only, its share rose from 0 at the ring with no slope under it, so a
# head-only nod of 30 degrees left a 3.8 degree crease on the ring. Solved across the ring to JOINT_BAND_M, a head-only
# move bent the body 30 to 60 mm under the ring (4.0 degrees in that nod, R2b2 0). So it runs across the ring on the
# body to RING_BAND_M only: the body past it keeps no Head share
RING_BONES = ("Bip001-Head",)
RING_BAND_M = 0.03
HEAD_ONLY_BONES = ("Ab-NeckSub",)  # a bone the body does not use (Spine2's child, not moved by the rig): head rows only
# R4: round the sides the head rows go back to the head's own weights from 27 to 48 mm over the ring (along the head):
# the solved Neck share held lower there than the game's (0.29 against 0.41 at 45 to 55 mm), so a chin-down with the
# jaw open pressed a darker pocket under the chin than R2d (clay, 687 pixels 40 levels under the median against 117;
# now 118). HEAD_OWN_ARC_DEG: none within the 1st angle of the front, full from the 2nd to the 3rd, none past the 4th.
# 9 and 28, not 10 and 30 (R4b): with the 100 mm body band the pocket's darkest pixel was 89 there (R2d 92, now 93).
# From 7 and 25 the pocket is the same (117) and the throat outline moves more in a turn (2.5 pixels against 2.0).
# 27 to 48 mm, not 30 to 45 (R4b): the blend leaves a soft fold beside the pocket. It was 4.4 grey levels deep at
# 120 mm, is 6.0 from 30 to 45 with these angles and 2.9 from 27 to 48. From 15 or 20 mm it is as soft (2.4, 2.8)
# and the head's lowest 30 mm fold twice as much in a turn (10.9 and 8.4 degrees against 5.5).
# From 15 mm and at the front midline the throat profile turned a corner in a chin-down (the game rows' fold under
# solved rows). Round the back the game head's nape lines came back in a chin-up
HEAD_OWN_M = (0.027, 0.048)
# ring_match (R4b): body and head are two meshes, so an engine that rebuilds normals from the posed faces (Blender does)
# turns the two sides of the ring apart. With joint_fill's weights that was 2.3 degrees at the left nape in a 45 degree
# turn: a thin line on the ring there, 3.5 grey levels in one pixel. ring_match moves the Neck share on the body to
# RING_MATCH_BODY_M and on the head to RING_MATCH_HEAD_M (the Head share on the body to RING_MATCH_ROOT_M only, so a
# head-only move does not bend the body 30 to 60 mm under the ring) until both sides turn alike in RING_POSES.
# Over the full 100 mm of the body band the side near in that turn is 6.8, over R4b's 6.5 (6.2 at 70 mm). 20 mm of
# head rows fold more in a head-only nod (5.4 degrees against 3.4 at 12 mm)
RING_MATCH_BODY_M = 0.07
RING_MATCH_HEAD_M = 0.012
RING_MATCH_ROOT_M = 0.02
# bending of the move against the match for the Neck and the Head share. A softer Head share matches a head-only move
# better and folds the body more there (7.0 degrees at 5 against 5.2 at 8)
RING_MATCH_BEND = (3.0, 8.0)
RING_MATCH_KEEP = 1e-4  # pull of each share to its own value (radians against share)
RING_MATCH_ROUNDS = 6
RING_SPLIT_MAX_DEG = 1.0  # the two sides' normals may turn this far apart in a pose of RING_POSES
RING_POSES = {  # turns about the world axes (z up, x front) through the bone, in order: (Neck or Head, axis, degrees)
    "turn_l45": ((0, 2, 45),), "turn_r45": ((0, 2, -45),), "chin_up30": ((0, 1, -30),), "chin_down30": ((0, 1, 30),),
    "tilt20": ((0, 0, 20),), "tilt20r": ((0, 0, -20),), "turn_l45h": ((1, 2, 45),), "turn_r45h": ((1, 2, -45),),
    "chin_up30h": ((1, 1, -30),), "turn_l45s": ((0, 2, 22.5), (1, 2, 22.5)),
    "chin_up30s": ((0, 1, -15), (1, 1, -15)), "tilt20s": ((0, 0, 10), (1, 0, 10))}
NONNEG_TOL = 1e-12  # nonneg_fill: a value or a pull this far under 0 is rounding
HEAD_OWN_ARC_DEG = (9.0, 28.0, 100.0, 130.0)
TANGENT_WEIGHT = 3.0  # pull of the faces on the ring into the head faces' planes, against the bending
# bending of the surface itself against the bending of the move (spreads the turn over the band). 1.25, not 1.0: with
# Raven's NECK_CUTS it keeps the seam crease rise in a 45 degree head turn under R2b's plus 0.5 degrees
FAIR_WEIGHT = 1.25
# shoulder reshape (see shoulder_reshape): the body to RESHAPE_M from the ring moves along its normals, nothing past
# it. The first RESHAPE_HOLD_M under the ring stays as the fit left it (the seam faces keep the head's planes).
# RESHAPE_BETA: the move's own bending against the surface's (smaller fills the corner more, 0.1 moves the shoulder
# top up to 3.4 mm). RESHAPE_ARC_DEG: the move is full from the 2nd to the 3rd angle round the ring (0 = front) and
# fades out to the 1st and 4th. The throat keeps its shape. Full to the spine, the move lifts a 6 mm back edge 5.05
# degrees in a 45 degree head turn (over R2b2 + 0.5)
RESHAPE_M = 0.09
RESHAPE_HOLD_M = 0.004
RESHAPE_BETA = 0.1
RESHAPE_ARC_DEG = (40.0, 65.0, 160.0, 180.0)
# the reshape keeps the shoulder's volume (the dip under the ring is paid back outward farther out). Without it 993
# of 1374 vertices move inward (up to 3.19 mm) and the trapezius line reads thinner
RESHAPE_KEEP_VOLUME = True
# the reshape tapers to 0 over its last 20 mm before RESHAPE_M (smoothstep, flat at both ends): without it the row
# 85-90 mm out still moved 0.62 mm and the move stopped with a step in slope at 90 mm
RESHAPE_FADE_M = 0.02
# front fairing (see front_fair): under the front of the ring the fit turned the head's throat (normal pitch about 40
# degrees in the ring frame, turning 0.5 to 0.8 degrees a mm) into the body's shelf within 7 mm (pitch 48 at 2 mm, 72
# at 7 mm). A glossy highlight on the throat ends on a line along the ring there. The body FRONT_M from the ring is
# redrawn along its meridians with the head's pitch and turn at the ring: the turn spreads over 15 to 25 mm (pitch 42
# at the ring, 50 at 7 mm, 73 at 17 mm). Full to FRONT_ARC_DEG[0] from the front, gone at FRONT_ARC_DEG[1], so it
# overlaps the shoulder reshape's arc. 50 mm: 60 mm spreads it more (66 at 17 mm) with moves of 12 mm, not 10
FRONT_M = 0.05
FRONT_ARC_DEG = (50.0, 80.0)
FRONT_STEP_DEG = 2.0  # knot angles of the meridians
FRONT_SMOOTH_DEG = 4.0  # the knots' ends, lengths and moves are smoothed over this (a Gaussian's sigma)
FRONT_HEAD_DEG = 10.0  # head vertices this far either side of a knot give its pitch and turn at the ring
FRONT_SAMPLES = 400  # steps along a meridian
# a moved corner's normal lies at most this far from the welded surface's own normal (weld_normals; on the ring the
# mean of the body's and the head's): more is a shading trick that hides the shape. It is also wrong on the turned neck
NORMAL_OFF_MAX_DEG = 10.0
COLOUR_HOLD_M, COLOUR_FADE_M = 0.02, 0.06  # the colour gain is full to the hold, gone at the fade
SAMPLE_M = 0.015  # the head and body colour bands either side of the ring
SECTORS = 24  # colour sectors round the ring
BONE_TOL_M = 0.0001  # head ring bones and their children sit this close to the body's
GAP_M = 0.0002  # gap allowed at the ring after the fit (0.2 mm)
CREASE_REF_M = 0.02  # the seam crease p90 must stay under the head's own edge p90 this far over the ring
REF_FROM_M, REF_TO_M = 0.008, 0.02  # with --ref: the body this far under the ring (edge paths) takes its split
REF_NEAR_M = 0.008  # reference vertices this close to a body vertex give its split
REF_BONES = ("Bip001-Neck", "Bip001-Spine2", "Bip001-L-Clavicle", "Bip001-R-Clavicle")
MAX_INFLUENCES = 8
# a glb joint added to SBO's head skeleton (write_head) lies this close to its glb frame. A Blender bone cannot hold every
# frame exactly: a bone that points back along its parent (y near the parent's -y) gets its roll from an approximation
# (0.1 to 0.28 degrees off on 11 of Raven's 134 face joints). Positions stay within 0.0002 mm
JOINT_TOL_DEG = 0.5
WELD_M = 0.00001
SKIN_MAPS = {"MI_Basebody_V02_F2": "T_FitBase_Body_A.png", "MI_FitBase_Detail": "T_FitBase_Detail_A.png"}
DILATE_PX = 4  # the changed colours also go this many texels past the band into empty map space (mip and filter bleed)
DETAIL_M = 0.01  # the body's top DETAIL_M takes the head's own texels mirrored across the ring, fading out
DETAIL_HOLD_M = 0.002  # in full to here (the body's first texels lie 1 to 2 mm under the ring)
DETAIL_CELL_M = 0.0002  # grid cell of the mirrored head texels
# new edge loops between rows 0-1, 1-2, 2-3 and 3-4 under the ring: rows about 2, 4, 3 x 2 and 3 x 2.3 mm wide. One
# loop between rows 1 and 2 puts a dihedral spike of 6.4 degrees on its short rungs in a 45 degree head turn (R2b 4.5),
# two loops there turn ring UVs over
NECK_CUTS = (0, 0, 2, 2)
UV_CHECK_PX = 4096  # texel grid of the ring UV overlap check (the body maps' size)
# channels each layer moves: ORSS has a 4th channel (Raven's head about 149 over the ring, Eve's body 111). Unreal reads
# what it means from the material (MA_Skin_EVE); a step in it is a step in the skin there
LAYER_CHANNELS = {"colour": 3, "orss": 4, "normal": 3}
# skin detail lift (match_detail): detail is what a box mean over DETAIL_LP_M leaves. The body's own detail is lifted to
# the strength of the mirrored head detail 2 to 5 mm under the ring, in full from DETAIL_M, gone at COLOUR_FADE_M.
# Without it the body's skin reads smoother from 5 mm under the ring (render detail 0.13 L* against 0.21 over it)
DETAIL_LP_M = 0.0015
DETAIL_GAIN_MAX = 3.0
# level_midline: from the ring down to the collarbones (body heights, rest pose: none under the first, full from the
# second). Under it the map tilts apart by under 1 degree and shows no edge, on the breastbone it is the skin's own
# relief. The tilt goes in full on the midline and fades out over MIDLINE_HALF_M: with 8 mm, or with the jump alone
# taken off, the tilt that is left still turns 9 degrees within 4 mm of the line. MIDLINE_MEAN_M: the tilt is read as a
# mean over this much height (a Gaussian's sigma), so the pores stay. Over 3 mm a jump of 7 degrees was left in one spot
MIDLINE_Z_M = (1.404, 1.414)
MIDLINE_HALF_M = 0.012
MIDLINE_MEAN_M = 0.0015


# copy of tools/characters/neckfit.py (weld, frame, at_angle, seg_dist, smoothstep), not imported
# ---- rings (numpy) ----
def weld(P):
    """Welded vertex id per vertex: vertices at one spot (UV and normal splits) are one."""
    return np.unique(np.round(np.asarray(P) / WELD_M), axis=0, return_inverse=True)[1].ravel()


def open_loops(P, T):
    """Open boundary loops by welded position: the loops (arrays of welded ids in order), the ids and the positions."""
    wid = weld(P)
    Q = np.zeros((wid.max() + 1, 3))
    Q[wid] = P
    t = wid[np.asarray(T)]
    E = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    E = E[E[:, 0] != E[:, 1]]
    u, c = np.unique(E, axis=0, return_counts=True)
    nb = {}
    for a, b in u[c == 1]:
        nb.setdefault(a, []).append(b)
        nb.setdefault(b, []).append(a)
    seen, out = set(), []
    for s in nb:
        if s in seen or len(nb[s]) != 2:
            continue
        lp, prev, cur = [s], None, s
        seen.add(s)
        while True:
            nx = [x for x in nb[cur] if x != prev]
            if not nx or len(nb[cur]) != 2:
                lp = None
                break
            prev, cur = cur, nx[0]
            if cur == s:
                break
            if cur in seen:
                lp = None
                break
            lp.append(cur)
            seen.add(cur)
        if lp and len(lp) >= 8:
            out.append(np.array(lp))
    return out, wid, Q


def frame(ring):
    """Centre, up normal and two in-plane axes of the best fit plane of a ring."""
    c = ring.mean(0)
    n = np.linalg.svd(ring - c)[2][2]
    if n[2] < 0:
        n = -n
    e1 = np.cross([0.0, 1.0, 0.0], n)
    e1 /= np.linalg.norm(e1)
    return c, n, e1, np.cross(n, e1)


def angles(F, X):
    c, n, e1, e2 = F
    d = np.atleast_2d(X) - c
    return np.arctan2(d @ e2, d @ e1)


def at_angle(F, ring, th):
    """Point of the closed polyline ring at angle th round the frame's centre (in the frame's plane)."""
    c, n, e1, e2 = F
    u = np.cos(th) * e1 + np.sin(th) * e2
    m = np.cross(n, u)
    a, b = ring, np.roll(ring, -1, 0)
    sa, sb = (a - c) @ m, (b - c) @ m
    for i in np.nonzero((sa <= 0) != (sb <= 0))[0]:
        t = sa[i] / (sa[i] - sb[i])
        x = a[i] + t * (b[i] - a[i])
        if (x - c) @ u > 0:
            return x
    raise ValueError("no ring point at angle %.4f" % th)


def seg_dist(X, ring):
    """Distance of each point to the closed polyline ring."""
    a, b = ring, np.roll(ring, -1, 0)
    ab = b - a
    out = np.empty(len(X))
    for s in range(0, len(X), 2048):
        x = X[s:s + 2048]
        t = np.clip(np.einsum("pkj,kj->pk", x[:, None] - a[None], ab) / (ab * ab).sum(1), 0, 1)
        out[s:s + 2048] = np.linalg.norm(x[:, None] - (a[None] + t[..., None] * ab[None]), axis=2).min(1)
    return out


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def by_angle(F, ring):
    return ring[np.argsort(angles(F, ring))]


def ring_gap(X, H, F):
    """Largest distance from the points X (a ring) to the head ring polyline and from the head ring to X's polyline.
    With as many vertices on both rings the two polylines are one, so both are 0. With other counts the second also
    holds the chord error of X's polyline under the head's corners (the test bounds it): main() gates both."""
    return float(seg_dist(X, by_angle(F, H)).max()), float(seg_dist(H, by_angle(F, X)).max())


def wrap(x):
    return (x + np.pi) % (2 * np.pi) - np.pi


def interp_angle(th_knots, values, th):
    """Values (k, c) at knot angles, linear in angle round the circle, at the angles th."""
    o = np.argsort(th_knots)
    ks, vs = th_knots[o], values[o]
    ks = np.concatenate([ks[-1:] - 2 * np.pi, ks, ks[:1] + 2 * np.pi])
    vs = np.concatenate([vs[-1:], vs, vs[:1]])
    return np.stack([np.interp(th, ks, vs[:, i]) for i in range(vs.shape[1])], 1)


def cotan_laplacian(X, t):
    """Cotangent Laplacian L (n x n, rows sum to 0) and lumped vertex areas M (n) of the triangles t over X."""
    n = len(X)
    L, M = np.zeros((n, n)), np.zeros(n)
    area = np.linalg.norm(np.cross(X[t[:, 1]] - X[t[:, 0]], X[t[:, 2]] - X[t[:, 0]]), axis=1) / 2
    for i, j, k in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        u, v = X[t[:, i]] - X[t[:, k]], X[t[:, j]] - X[t[:, k]]
        cot = (u * v).sum(1) / np.maximum(np.linalg.norm(np.cross(u, v), axis=1), 1e-18)
        np.add.at(L, (t[:, i], t[:, j]), cot / 2)
        np.add.at(L, (t[:, j], t[:, i]), cot / 2)
        np.add.at(M, t[:, i], area / 3)
    L[np.diag_indices(n)] = -L.sum(1)
    return L, M


def fit(P, T, H, Hu, band, tangent=TANGENT_WEIGHT, fair=FAIR_WEIGHT, Hf=None, head=None, head_rows=HEAD_ROWS_M,
        rounds=2):
    """Move the body ring (of the body P, T) onto the head ring H (ordered loop) and fade the move over band.
    Hu: per head ring vertex the unit direction up the head's lowest row of faces, across the ring.
    Hf (optional, ring_faces): per head ring edge k (H[k] to H[k + 1]) the unit normal of the head face on it. With it
    and as many vertices on both rings, each body face on a ring edge goes into the plane of the head face on that edge
    (the head's own twist there included), not the plane of the edge and Hu.
    The ring vertices go onto the head ring. The other vertices within band of the ring (distance to the ring
    polyline) move by the least squares solve of three terms, with no move past the band: the bending of the move (its
    squared cotangent Laplacian, biharmonic), fair times the bending of the moved surface (it spreads the turn from the
    head's surface to the body's over the band) and tangent times the distance of each body face on a ring edge from the
    plane of that edge and the head's direction across the ring (the body continues the head's surface, so the seam
    has almost no crease). Vertices past the band stay, so the move and its slope fade out at the band's end.
    head = (positions, triangles) of the head mesh (optional, with as many vertices on both rings): its vertices within
    head_rows over the ring (edge paths) join the surface whose bending is least, so the body continues the head's
    surface across the ring and the turn into the body spreads over the band. The cotangent weights of that surface come
    from the last solve (rounds times, the first solve without the head).
    Returns new positions, the fade weight w (1 - smoothstep(distance / band), for normals), the distance
    to the ring, the ring mask, the ring order (for each ring vertex its place in the ring loop), the pair (head ring
    index per ring loop place, or None), the frame and the head rows joined."""
    P = np.asarray(P, float)
    loops, wid, Q = open_loops(P, T)
    lp = min(loops, key=lambda l: np.linalg.norm(Q[l].mean(0) - H.mean(0)))
    B = Q[lp]
    F = frame(H)
    th_b, th_h = angles(F, B), angles(F, H)
    pair, snap = None, None
    if len(lp) == len(H):  # same count: vertex to vertex, so the two polylines are one
        fo, to = np.argsort(th_b), np.argsort(th_h)
        s = min(range(len(lp)), key=lambda s: np.abs(wrap(th_b[fo] - th_h[np.roll(to, -s)])).sum())
        pair = np.empty(len(lp), int)
        pair[fo] = np.roll(to, -s)
        snap = float(np.degrees(np.abs(wrap(th_b - th_h[pair])).max()))
        goal, up = H[pair], Hu[pair]
    else:
        goal = np.array([at_angle(F, H, t) for t in th_b])
        up = interp_angle(th_h, Hu, th_b)
    dl = goal - B
    place = np.full(wid.max() + 1, -1)
    place[lp] = np.arange(len(lp))
    ring_mask = place[wid] >= 0
    dist = np.full(len(P), np.inf)
    near = ~ring_mask & (np.linalg.norm(P - B.mean(0), axis=1) < band + COLOUR_FADE_M + 0.05)
    dist[near] = seg_dist(P[near], B)
    dist[ring_mask] = 0.0
    w = np.where(np.isfinite(dist), 1.0 - smoothstep(dist / band), 0.0)
    # the welded mesh round the ring: the ring is set, the band is solved, the rest stays
    dq = np.full(len(Q), np.inf)
    dq[wid] = dist
    tw = wid[np.asarray(T)]
    tw = tw[(tw[:, 0] != tw[:, 1]) & (tw[:, 1] != tw[:, 2]) & (tw[:, 2] != tw[:, 0])]
    region = np.nonzero(dq < band + BAND_MARGIN_M)[0]
    loc = np.full(len(Q), -1)
    loc[region] = np.arange(len(region))
    tl = loc[tw[(loc[tw] >= 0).all(1)]]
    rl = loc[lp]
    free = np.nonzero((dq[region] < band) & ~np.isin(np.arange(len(region)), rl))[0]
    # the solve reads the Laplacian rows of the free vertices and of their neighbours: each needs all its faces
    E = np.concatenate([tl[:, [0, 1]], tl[:, [1, 2]], tl[:, [2, 0]]])
    E = np.concatenate([E, E[:, ::-1]])
    rows = region[np.unique(np.r_[free, E[np.isin(E[:, 0], free), 1]])]
    G = np.concatenate([tw[:, [0, 1]], tw[:, [1, 2]], tw[:, [2, 0]]])
    G = np.concatenate([G, G[:, ::-1]])
    if (loc[G[np.isin(G[:, 0], rows), 1]] < 0).any():
        raise ValueError("the band's neighbourhood reaches past BAND_MARGIN_M")
    disp = np.zeros((len(region), 3))
    disp[rl] = dl
    new = P.copy()
    joined = 0
    if len(free):
        Lc, Mc = cotan_laplacian(Q[region], tl)
        K = Lc.T @ (Lc / np.maximum(Mc, 1e-18)[:, None])
        fixed = np.setdiff1d(np.arange(len(region)), free)
        lam = tangent * float(np.median(np.diag(K)[free]))
        fi = np.full(len(region), -1)
        fi[free] = np.arange(len(free))
        rp = {int(r): i for i, r in enumerate(rl)}
        pulls = []
        for t3 in tl:  # body faces on a ring edge: the third vertex into the plane of the edge and the head's direction
            on = [int(x) in rp for x in t3]
            if sum(on) != 2 or fi[t3[on.index(False)]] < 0:
                continue
            ia, ib = [rp[int(x)] for x, o in zip(t3, on) if o]
            k = None  # the head edge under this body edge, when both rings pair vertex for vertex
            if Hf is not None and pair is not None:
                k = {1: pair[ia], len(H) - 1: pair[ib]}.get((pair[ib] - pair[ia]) % len(H))
            n = np.cross(goal[ib] - goal[ia], up[ia] + up[ib]) if k is None else Hf[k].copy()
            pulls.append((fi[t3[on.index(False)]], n / np.linalg.norm(n), goal[ia]))

        def solve(K2, X0):
            """The free vertices' move: least squares of the move's bending (K), fair times the bending of the moved
            surface X0 (K2, X0 with the free vertices unmoved) and the pull, over 1 + fair."""
            A = np.kron(K[np.ix_(free, free)] + fair * K2[np.ix_(free, free)], np.eye(3)) / (1 + fair)
            rhs = (-(K[np.ix_(free, fixed)] @ disp[fixed]) - fair * (K2[free] @ X0)).ravel() / (1 + fair)
            for j, n, g in pulls:
                A[3 * j:3 * j + 3, 3 * j:3 * j + 3] += lam * np.outer(n, n)
                rhs[3 * j:3 * j + 3] += lam * n * (n @ (g - Q[region[free[j]]]))
            return np.linalg.solve(A, rhs).reshape(-1, 3)
        disp[free] = solve(K, Q[region] + disp)
        if head is not None and pair is not None:  # again with the head's rows over the ring in the surface's bending
            hid, HQ, ht, HE = welded_mesh(*head)
            hr = np.array([int(np.argmin(np.linalg.norm(HQ - g, axis=1))) for g in goal])
            if np.linalg.norm(HQ[hr] - goal, axis=1).max() > WELD_M:
                raise ValueError("the head mesh has no vertex on a ring point")
            hrows = np.setdiff1d(np.nonzero(edge_paths(HQ, HE, hr) < head_rows)[0], hr)
            hl = np.full(len(HQ), -1)
            hl[hr] = rl
            hl[hrows] = len(region) + np.arange(len(hrows))
            t2 = np.r_[tl, hl[ht[(hl[ht] >= 0).all(1)]]]
            for _ in range(rounds):  # the cotangent weights from the last solve's surface (the input's ring is off)
                L2, M2 = cotan_laplacian(np.r_[Q[region] + disp, HQ[hrows]], t2)
                K2 = L2.T @ (L2 / np.maximum(M2, 1e-18)[:, None])
                X0 = np.r_[Q[region] + np.where(np.isin(np.arange(len(region)), free)[:, None], 0, disp), HQ[hrows]]
                disp[free] = solve(K2, X0)
            joined = len(hrows)
        dQ = np.zeros_like(Q)
        dQ[region] = disp
        inb = np.isin(wid, region[free])
        new[inb] += dQ[wid[inb]]
    ring_order = place[wid[ring_mask]]
    new[ring_mask] = goal[ring_order]
    return {"new": new, "w": w, "dist": dist, "ring_mask": ring_mask, "ring_order": ring_order, "pair": pair,
            "frame": F, "snap_deg": snap, "ring_before": B, "move_m": np.linalg.norm(dl, axis=1), "head_rows": joined}


def crease_deg(P, T, Hp, Ht, R):
    """Angle between the body face and the head face on each ring edge. R: the ring points in loop order, a vertex
    of both meshes each (the fitted ring lies on the head ring vertex for vertex)."""
    def faces(P, T):
        w = weld(P)
        Qw = np.zeros((w.max() + 1, 3))
        Qw[w] = P
        ids = [int(np.argmin(np.linalg.norm(Qw - r, axis=1))) for r in R]
        if max(np.linalg.norm(Qw[ids] - R, axis=1)) > WELD_M:
            raise ValueError("a ring point is not a vertex of the mesh")
        pos = {k: i for i, k in enumerate(ids)}
        t = w[np.asarray(T)]
        n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-18)
        out = {}
        for f, tt in enumerate(t):
            for x, y in ((tt[0], tt[1]), (tt[1], tt[2]), (tt[2], tt[0])):
                if x in pos and y in pos:
                    out[frozenset((pos[x], pos[y]))] = n[f]
        return out
    fb, fh = faces(P, T), faces(Hp, Ht)
    return np.array([np.degrees(np.arccos(np.clip(fb[e] @ fh[e], -1, 1))) for e in fb if e in fh])


def dihedral_deg(P, T, keep):
    """Angle between the two faces of each inner edge (welded) whose two vertices are both kept (keep per vertex)."""
    w = weld(P)
    t = w[np.asarray(T)]
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-18)
    kw = np.zeros(w.max() + 1, bool)
    kw[w[keep]] = True
    E = {}
    for f, tt in enumerate(t):
        for x, y in ((tt[0], tt[1]), (tt[1], tt[2]), (tt[2], tt[0])):
            if x != y and kw[x] and kw[y]:
                E.setdefault((min(x, y), max(x, y)), []).append(f)
    fs = np.array([v for v in E.values() if len(v) == 2], int).reshape(-1, 2)
    return np.degrees(np.arccos(np.clip((n[fs[:, 0]] * n[fs[:, 1]]).sum(1), -1, 1)))


def ring_values(f, H, V):
    """Per body vertex the head ring value (V, one row per head ring vertex) where it lands: the paired head vertex on
    the ring, else linear in angle between head ring vertices."""
    V = np.asarray(V, float)
    out = interp_angle(angles(f["frame"], H), V, angles(f["frame"], f["new"]))
    if f["pair"] is not None:
        out[f["ring_mask"]] = V[f["pair"][f["ring_order"]]]
    return out


def ring_uv(P, lv, lf, uv, ring, tol=1e-7):
    """New UVs for the ring corners that copy the UV of a vertex next to them. The faces on such a ring have no UV
    height: they stretch one line of texels and their tangents are undefined, so a normal map draws a line along the
    ring. Each such corner (loop l, vertex lv[l], face lf[l]) takes the UV of its position in the UV map of the faces
    round that neighbour (least squares in their plane, faces with no ring vertex only). Returns the UVs (a copy) and
    the changed loops."""
    out = uv.copy()
    nf = int(lf.max()) + 1
    ring_face = np.zeros(nf, bool)
    ring_face[lf[ring[lv]]] = True
    o = np.argsort(lf, kind="stable")
    face_loops = np.split(o, np.cumsum(np.bincount(lf, minlength=nf))[:-1])
    o = np.argsort(lv, kind="stable")
    vert_loops = np.split(o, np.cumsum(np.bincount(lv, minlength=len(P)))[:-1])
    changed = []
    for l in np.nonzero(ring[lv])[0]:
        near = np.concatenate([face_loops[lf[m]] for m in vert_loops[lv[l]]])
        same = near[~ring[lv[near]] & (np.abs(uv[near] - uv[l]).max(1) < tol)]
        if not len(same):
            continue
        b = lv[same[0]]
        fs = [lf[m] for m in vert_loops[b] if not ring_face[lf[m]] and np.abs(uv[m] - uv[l]).max() < tol]
        if not fs:
            continue
        ls = np.unique(np.concatenate([face_loops[x] for x in fs]))
        X = P[lv[ls]] - P[b]
        E = np.linalg.svd(X, full_matrices=False)[2][:2]  # the plane of those faces
        A = np.linalg.lstsq(X @ E.T, uv[ls] - uv[l], rcond=None)[0]
        out[l] = uv[l] + (P[lv[l]] - P[b]) @ E.T @ A
        changed.append(l)
    return out, np.array(changed, int)


def edge_paths(Q, E, src):
    """Shortest distance along the mesh edges E (k, 2) over the points Q from the source ids (a distance over the
    surface, not a straight line)."""
    import heapq
    nb = [[] for _ in range(len(Q))]
    for (a, b), d in zip(E.tolist(), np.linalg.norm(Q[E[:, 0]] - Q[E[:, 1]], axis=1).tolist()):
        nb[a].append((b, d))
        nb[b].append((a, d))
    out = np.full(len(Q), np.inf)
    out[src] = 0.0
    todo = [(0.0, int(s)) for s in src]
    heapq.heapify(todo)
    while todo:
        x, u = heapq.heappop(todo)
        if x > out[u]:
            continue
        for v, d in nb[u]:
            if x + d < out[v]:
                out[v] = x + d
                heapq.heappush(todo, (x + d, v))
    return out


def head_rows(P, T, ring, reach):
    """The vertices of the triangles T of P whose centre lies closer than reach to the polyline ring, with every copy
    of each at its spot: a split vertex whose other copy sits only in triangles past reach must get the same row."""
    wid = weld(P)
    return np.nonzero(np.isin(wid, wid[np.unique(T[seg_dist(P[T].mean(1), ring) < reach])]))[0]


def welded_mesh(P, T):
    """Welded ids per vertex, welded positions, welded triangles (none with a repeated id) and their edges."""
    wid = weld(P)
    Q = np.zeros((wid.max() + 1, 3))
    Q[wid] = P
    t = wid[np.asarray(T)]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
    E = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
    return wid, Q, t, E


def weld_normals(P, T):
    """Unit normal per vertex of the welded surface P, T: the face normals summed with the corner angle as weight.
    Copies of one position (UV and normal splits) get the same normal."""
    wid, Q, t, E = welded_mesh(P, T)
    return vertex_normals(Q, t)[wid]


def vertex_normals(Q, t):
    """Unit normal per vertex of the triangles t over Q: the face normals summed with the corner angle as weight."""
    fn = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-18)
    n = np.zeros_like(Q)
    for i in range(3):
        u, v = Q[t[:, (i + 1) % 3]] - Q[t[:, i]], Q[t[:, (i + 2) % 3]] - Q[t[:, i]]
        cosa = (u * v).sum(1) / np.maximum(np.linalg.norm(u, axis=1) * np.linalg.norm(v, axis=1), 1e-18)
        np.add.at(n, t[:, i], np.arccos(np.clip(cosa, -1, 1))[:, None] * fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-18)


def shoulder_reshape(P, T, H, head, R=RESHAPE_M, margin=BAND_MARGIN_M, hold=RESHAPE_HOLD_M, head_rows=HEAD_ROWS_M,
                     beta=RESHAPE_BETA, arc=RESHAPE_ARC_DEG, volume=RESHAPE_KEEP_VOLUME, fade=RESHAPE_FADE_M):
    """Fill the corner where the body's shoulder top meets the neck ring (the body P, T with its ring on the head
    ring H, head = (head P, head T)). Each body vertex hold to R from the ring moves along its vertex normal by h;
    the h minimise sum s |L X|^2 / M + (s + beta) |L (h n)|^2 / M over the body to R + margin and the head's rows
    over the ring (L the cotangent Laplacian, M the vertex areas, s the arc weight at the vertex's angle). The first
    term bends the surface as little as it can (a sharp turn into the neck is a large |L X|), the second keeps the
    move itself smooth. The move is then scaled by s, so it fades out over the arc ends. It is also scaled by
    1 - smoothstep over the last fade to R, so it reaches 0 at R with no slope (C1).
    With volume the solve keeps sum M h at 0: the dip under the ring is paid back outward farther out, so the
    shoulder keeps its volume (no thinner trapezius). The ring, the head rows and the body under hold or past R stay.
    Returns the new P and h per vertex (metres, along the outward normal)."""
    wid, Q, tw, E = welded_mesh(P, T)
    F = frame(H)
    Hs = by_angle(F, H)
    dist = np.full(len(Q), np.inf)
    near = np.linalg.norm(Q - F[0], axis=1) < np.linalg.norm(H - F[0], axis=1).max() + R + margin
    dist[near] = seg_dist(Q[near], Hs)
    region = np.nonzero(dist < R + margin)[0]
    loc = np.full(len(Q), -1)
    loc[region] = np.arange(len(region))
    tl = loc[tw[(loc[tw] >= 0).all(1)]]
    hid, HQ, ht, HE = welded_mesh(*head)
    rv = np.nonzero(dist < 1e-6)[0]
    hr = np.array([int(np.argmin(np.linalg.norm(HQ - Q[v], axis=1))) for v in rv])
    hrows = np.setdiff1d(np.nonzero(edge_paths(HQ, HE, hr) < head_rows)[0], hr)
    hl = np.full(len(HQ), -1)
    hl[hr] = loc[rv]
    hl[hrows] = len(region) + np.arange(len(hrows))
    t2 = np.r_[tl, hl[ht[(hl[ht] >= 0).all(1)]]]
    X = np.r_[Q[region], HQ[hrows]]
    L, M = cotan_laplacian(X, t2)
    fa = np.cross(X[t2[:, 1]] - X[t2[:, 0]], X[t2[:, 2]] - X[t2[:, 0]])
    n = np.zeros_like(X)
    for i in range(3):
        np.add.at(n, t2[:, i], fa)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-18)
    if arc is None:
        s = np.ones(len(X))
    else:
        x = np.degrees(np.abs(wrap(angles(F, X))))
        s = smoothstep((x - arc[0]) / (arc[1] - arc[0])) * (1 - smoothstep((x - arc[2]) / (arc[3] - arc[2])))
    # outside the arc (s = 0) the body is held like the body past R
    free = np.nonzero((dist[region] < R) & (dist[region] > max(hold, 1e-6)) & (s[:len(region)] > 0))[0]
    Mi = 1 / np.maximum(M, 1e-18)
    LX = L @ X
    A = np.zeros((len(free), len(free)))
    b = np.zeros(len(free))
    for k in range(3):
        Ak = L[:, free] * n[free, k][None, :]
        A += Ak.T @ ((Mi * (s + beta))[:, None] * Ak)
        b -= Ak.T @ (Mi * s * LX[:, k])
    h = np.zeros(len(Q))
    # the move as it lands: times s and an outer taper that is flat at R (smoothstep), so the move fades out C1
    g = s[free] * (1 - smoothstep((dist[region[free]] - (R - fade)) / fade))
    if volume:  # one more row: sum M g x = 0, the volume the landed move adds
        c = M[free] * g
        c /= np.linalg.norm(c)
        sc = float(np.median(np.diag(A)))
        kkt = np.block([[A / sc, c[:, None]], [c[None, :], np.zeros((1, 1))]])
        x = np.linalg.solve(kkt, np.r_[b / sc, 0.0])[:-1]
    else:
        x = np.linalg.solve(A, b)
    # times s: the beta term alone lets the arc ends move, so a held centre line (s = 0) would show as a step.
    # shortcut: the solve does not see this scale g (its bending term is for the unscaled move), so the arc ends and
    # the outer fade bend a little more than solved for; put g inside the unknown (h = g y) if they show a step
    h[region[free]] = x * g
    nq = np.zeros((len(Q), 3))
    nq[region] = n[:len(region)]
    return P + h[wid][:, None] * nq[wid], h[wid]


def gauss_rows(x, knots, sigma):
    """Rows x (one per knot angle, degrees) smoothed over the knots by a Gaussian of sigma degrees (open ends)."""
    W = np.exp(-0.5 * ((knots[:, None] - knots[None]) / sigma) ** 2)
    return np.tensordot(W / W.sum(1, keepdims=True), x, axes=(1, 0))


def pitch_curve(p, L):
    """The (r, v) points of a meridian from (0, 0) whose pitch (the normal's angle up from the radial direction; 0 is
    a wall going straight down, pi/2 a flat shelf going out) is p at evenly spaced steps over the length L."""
    ds = L / (len(p) - 1)
    dr, dv = np.sin(p), -np.cos(p)
    return (np.r_[0.0, np.cumsum((dr[1:] + dr[:-1]) / 2) * ds], np.r_[0.0, np.cumsum((dv[1:] + dv[:-1]) / 2) * ds])


def meridian(p0, k0, p1, k1, end, L, ns=FRONT_SAMPLES):
    """Pitch along a meridian of length L from p0 (turning k0 radians a metre) to p1 (k1) whose far end lands on end
    (r, v from the start): the cubic Hermite from (p0, k0) to (p1, k1) plus a t^2 (1-t)^2 and a t^2 (1-t)^2 (2t - 1)
    bump, both solved for the end point (Newton). Returns the pitch and the (r, v) points, or None with no solution."""
    t = np.linspace(0.0, 1.0, ns)
    base = ((2 * t ** 3 - 3 * t ** 2 + 1) * p0 + (t ** 3 - 2 * t ** 2 + t) * k0 * L + (3 * t ** 2 - 2 * t ** 3) * p1
            + (t ** 3 - t ** 2) * k1 * L)
    b = t ** 2 * (1 - t) ** 2
    B = np.stack([b, b * (2 * t - 1)])
    q = np.zeros(2)
    for _ in range(200):
        p = base + q @ B
        r, v = pitch_curve(p, L)
        res = np.array([r[-1] - end[0], v[-1] - end[1]])
        if np.abs(res).max() < 1e-9:
            return p, r, v
        J = np.stack([(np.cos(p) * B).sum(1), (np.sin(p) * B).sum(1)]) * L / (ns - 1)  # d end / d q
        dq = np.linalg.solve(J, res)
        q -= dq * min(1.0, 0.5 / max(np.abs(dq).max(), 1e-12))  # at most 0.5 rad a step
    return None


def slice_at(F, Q, t, th):
    """(r, v) in the frame F of the points where the half plane at angle th round the frame's axis cuts the edges of
    the triangles t over Q."""
    c, n, e1, e2 = F
    u = np.cos(th) * e1 + np.sin(th) * e2
    sd = (Q - c) @ np.cross(n, u)
    out = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        a, b = t[:, i], t[:, j]
        x = (sd[a] <= 0) != (sd[b] <= 0)
        X = Q[a[x]] + (sd[a[x]] / (sd[a[x]] - sd[b[x]]))[:, None] * (Q[b[x]] - Q[a[x]])
        out.append(X[(X - c) @ u > 0])
    X = np.concatenate(out) - c
    v = X @ n
    return np.linalg.norm(X - v[:, None] * n, axis=1), v


def front_fair(P, T, H, head, R=FRONT_M, arc=FRONT_ARC_DEG, step=FRONT_STEP_DEG, sigma=FRONT_SMOOTH_DEG,
               head_deg=FRONT_HEAD_DEG, head_m=HEAD_ROWS_M):
    """Spread the turn from the head's throat into the body under the front of the ring (the body P, T with its ring
    on the head ring H, head = (head P, head T)). The surface is read as meridians: (r, v) round and along the ring
    frame's axis at each knot angle (step degrees apart). Per knot the head's rows over the ring give the pitch p0 and
    its turn k0 per metre at the ring (a quadratic r(v) through the ring point, head vertices head_deg either side and
    head_m over it). The body's own meridian (slice_at) gives the end: its point R from the ring point, with the pitch
    and turn there. The new meridian runs from the ring with the head's pitch and turn to that end with the body's
    (meridian, C2 at both ends), its length the one whose turn is least (sum k^2); p0, k0, the end's pitch and turn
    and the length are smoothed over the knots (sigma degrees). Each body vertex under the ring and under R from its
    ring point moves by the new meridian against the old one at its distance from the ring point (the moves smoothed
    over the knots, read between the knots and distances), times s = 1 - smoothstep over the arc (full to arc[0]
    degrees from the front, gone at arc[1]; arc None: all round). The ring and the body past R stay.
    Returns the new P, the move per vertex (metres) and per knot the angle, the largest pitch and the largest turn
    per metre in the first 6 mm and in all (radians). Raises ValueError where a meridian has no solution or folds."""
    wid, Q, tw, E = welded_mesh(P, T)
    F = frame(H)
    c, n, e1, e2 = F
    Hs = by_angle(F, H)

    def cyl(X):
        d = np.atleast_2d(X) - c
        v = d @ n
        return np.degrees(angles(F, X)), np.linalg.norm(d - v[:, None] * n, axis=1), v

    def ring_rv(a):
        return [x[0] for x in cyl(at_angle(F, Hs, np.radians(a)))[1:]]

    def off(x, a):
        return np.abs((x - a + 180) % 360 - 180)

    lim = 180.0 if arc is None else arc[1]
    knots = np.arange(-lim - 3 * step, lim + 3 * step + 1e-9, step) if arc is not None else np.arange(-180, 180, step)
    dist = np.full(len(Q), np.inf)
    near = np.linalg.norm(Q - c, axis=1) < np.linalg.norm(H - c, axis=1).max() + R + 0.03
    dist[near] = seg_dist(Q[near], Hs)
    tz = tw[(dist[tw] < R + 0.02).all(1)]
    hid, HQ, ht, HE = welded_mesh(*head)
    hth, hr, hv = cyl(HQ)
    hd = np.full(len(HQ), np.inf)
    hnear = np.linalg.norm(HQ - c, axis=1) < np.linalg.norm(H - c, axis=1).max() + head_m
    hd[hnear] = seg_dist(HQ[hnear], Hs)
    ring0 = np.array([ring_rv(a) for a in knots])
    D = np.linspace(0.0, R, 241)
    rows = []
    for a, (r0, v0) in zip(knots, ring0):
        x, y = [], []
        for i in np.nonzero((off(hth, a) < head_deg) & (hd > 0.0005) & (hd < head_m))[0]:
            rq, vq = ring_rv(hth[i])
            if hv[i] > vq + 0.0005:  # over the ring: x is the height under the ring (negative), y the radius past it
                x.append(vq - hv[i])
                y.append(hr[i] - rq)
        x, y = np.array(x), np.array(y)
        if len(x) < 3:
            raise ValueError(f"front_fair: {len(x)} head vertices over the ring at {a:.0f} degrees")
        a1, a2 = np.linalg.lstsq(np.c_[x, x * x], y, rcond=None)[0]
        br, bv = slice_at(F, Q, tz, np.radians(a))
        k = bv < v0 + 1e-6
        br, bv = br[k] - r0, bv[k] - v0
        dd = np.hypot(br, bv)
        o = np.argsort(dd)
        dd, br, bv = dd[o], br[o], bv[o]
        m = np.abs(dd - R) < 0.008
        if m.sum() < 3 or dd.max() < R + 0.004:
            raise ValueError(f"front_fair: the body's meridian at {a:.0f} degrees does not reach {R * 1000:.0f} mm")
        kr, kv = np.polyfit(dd[m] - R, br[m], 2), np.polyfit(dd[m] - R, bv[m], 2)
        dx, dy, ddx, ddy = kr[1], kv[1], 2 * kr[0], 2 * kv[0]
        rows.append([np.arctan(a1), 2 * a2 / (1 + a1 * a1) ** 1.5, np.arctan2(dx, -dy),
                     (dy * ddx - dx * ddy) / (dx * dx + dy * dy) ** 1.5, np.interp(R, dd, br), np.interp(R, dd, bv),
                     np.interp(D, dd, br), np.interp(D, dd, bv)])
    p0, k0, p1, k1 = (gauss_rows(np.array([r[i] for r in rows]), knots, sigma) for i in range(4))
    ends = np.array([r[4:6] for r in rows])
    chord = np.linalg.norm(ends, axis=1)
    best = []
    for i in range(len(knots)):
        en = []
        for f_ in np.linspace(1.0, 1.4, 41):
            s = meridian(p0[i], k0[i], p1[i], k1[i], ends[i], f_ * chord[i])
            en.append((np.diff(s[0]) ** 2).sum() / (f_ * chord[i]) if s is not None else np.inf)
        if not np.isfinite(min(en)):
            raise ValueError(f"front_fair: no meridian at {knots[i]:.0f} degrees")
        best.append(1.0 + 0.01 * int(np.argmin(en)))
    Lf = gauss_rows(np.array(best), knots, sigma) * chord
    dR, dV, info = [], [], []
    for i, a in enumerate(knots):
        s = meridian(p0[i], k0[i], p1[i], k1[i], ends[i], Lf[i])
        if s is None:
            raise ValueError(f"front_fair: no meridian at {a:.0f} degrees")
        p, r, v = s
        dd = np.hypot(r, v)
        if (np.diff(dd) <= 0).any():
            raise ValueError(f"front_fair: the meridian at {a:.0f} degrees folds back to the ring")
        dR.append(np.interp(D, dd, r) - rows[i][6])
        dV.append(np.interp(D, dd, v) - rows[i][7])
        sl = np.linspace(0, Lf[i], len(p))
        kk = np.gradient(p, sl)
        info.append([float(a), float(p.max()), float(kk[sl < 0.006].max()), float(kk.max())])
    dR, dV = gauss_rows(np.array(dR), knots, sigma), gauss_rows(np.array(dV), knots, sigma)
    th, r_, v_ = cyl(Q)
    sel = np.nonzero((dist < R + 0.01) & (off(th, 0.0) < lim) & (dist > 1e-6))[0]
    fi = np.interp(th[sel], knots, np.arange(len(knots)))
    j = np.clip(fi.astype(int), 0, len(knots) - 2)
    fj = fi - j
    r0v = ring0[j, 0] + fj * (ring0[j + 1, 0] - ring0[j, 0])
    v0v = ring0[j, 1] + fj * (ring0[j + 1, 1] - ring0[j, 1])
    ddv = np.hypot(r_[sel] - r0v, v_[sel] - v0v)
    k = (ddv < R) & (v_[sel] < v0v + 1e-6)
    sel, j, fj, ddv = sel[k], j[k], fj[k], ddv[k]
    fd = ddv / (D[1] - D[0])
    jd = np.clip(fd.astype(int), 0, len(D) - 2)
    g = fd - jd

    def at(M):
        lo = (1 - g) * M[j, jd] + g * M[j, jd + 1]
        hi = (1 - g) * M[j + 1, jd] + g * M[j + 1, jd + 1]
        return lo + fj * (hi - lo)
    s = np.ones(len(sel)) if arc is None else 1 - smoothstep((off(th[sel], 0.0) - arc[0]) / (arc[1] - arc[0]))
    u = np.cos(np.radians(th[sel]))[:, None] * e1 + np.sin(np.radians(th[sel]))[:, None] * e2
    mv = np.zeros((len(Q), 3))
    mv[sel] = s[:, None] * (at(dR)[:, None] * u + at(dV)[:, None] * n)
    return P + mv[wid], np.linalg.norm(mv, axis=1)[wid], np.array(info)


def band_loops(P, T, ring, cuts):
    """New edge loops in the rows of quads under the ring of the triangle mesh P, T (ring: its vertex ids). Row k is
    the vertices k edges from the ring. The triangles between rows k and k + 1 must form a strip of quads (two
    triangles each, one rung edge per vertex of row k to row k + 1, each rung the shortest edge from both its ends
    into the other row, else the run fails: a diagonal could pass for a rung). cuts[k] new loops go into that strip,
    evenly along each rung, so each quad becomes cuts[k] + 1 quads split as the old one was. Returns (parents, t, T2,
    ref, rt, gone): new vertex i lies at (1 - t[i]) P[a] + t[i] P[b] for parents[i] = (a, b); its id is len(P) + i.
    T2 are the new triangles (gone, the old band triangles, are dropped). Each corner c of T2[j] reads its attributes
    as (1 - rt[j, c]) times corner ref[j, c, 0] plus rt[j, c] times corner ref[j, c, 1], where a corner is (old
    triangle, 0 to 2): corner values (UVs, normals) interpolate inside one old quad, so a UV seam between quads
    stays."""
    T = np.asarray(T)
    wid = weld(P)
    nb = [[] for _ in range(len(P))]
    for a, b in np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0).tolist():
        nb[a].append(b)
        nb[b].append(a)
    hop = np.full(len(P), -1)
    hop[ring] = 0
    cur = list(ring)
    for k in range(1, len(cuts) + 1):
        cur = sorted({j for i in cur for j in nb[i] if hop[j] < 0})
        hop[cur] = k
    band = hop >= 0
    if len(np.unique(wid[band])) != band.sum():
        raise ValueError("two band vertices share one position")
    ht = hop[T]
    parents, ts, T2, ref, rt, gone = [], [], [], [], [], []
    for k, n in enumerate(cuts):
        tris = np.nonzero((ht >= k).all(1) & (ht <= k + 1).all(1) & (ht == k).any(1) & (ht == k + 1).any(1))[0]
        nk, nk1 = (hop == k).sum(), (hop == k + 1).sum()
        if nk != nk1 or len(tris) != 2 * nk:
            raise ValueError(f"row {k} to {k + 1} is no strip of quads ({nk}, {nk1} vertices, {len(tris)} triangles)")
        if not n:
            continue
        # the edges across the strip in order round it: a triangle's two crossing edges, then the next triangle's
        cross = {}
        for f in tris:
            for c in range(3):
                a, b = T[f, c], T[f, (c + 1) % 3]
                if hop[a] != hop[b]:
                    cross.setdefault((min(a, b), max(a, b)), []).append(f)
        if any(len(v) != 2 for v in cross.values()):
            raise ValueError(f"row {k} to {k + 1} is no closed strip")
        e0 = next(iter(cross))
        seq, fseq, f = [e0], [], cross[e0][0]
        while True:
            fseq.append(f)
            e = next(x for x in cross if f in cross[x] and x != seq[-1])
            if e == e0:
                break
            seq.append(e)
            f = cross[e][1] if cross[e][0] == f else cross[e][0]
        L = np.array([np.linalg.norm(P[a] - P[b]) for a, b in seq])
        par = int(L[1::2].sum() < L[0::2].sum())  # the rungs are the shorter half of the crossing edges
        rungs = [tuple(sorted(e, key=lambda v: hop[v])) for e in seq[par::2]]  # (row k, row k + 1)
        if len({a for a, _ in rungs}) != nk or len({b for _, b in rungs}) != nk:
            raise ValueError(f"row {k} to {k + 1}: the rungs are no one to one match")
        # a rung joins each end to its nearest vertex in the other row, else a diagonal may pass for it (sheared quads)
        for a, b in rungs:
            ab = np.linalg.norm(P[a] - P[b])
            if any(np.linalg.norm(P[v] - P[x]) < ab for v, h in ((a, k + 1), (b, k)) for x in nb[v] if hop[x] == h):
                raise ValueError(f"row {k} to {k + 1}: a diagonal is shorter than the rung {a}-{b}")
        base = len(P) + len(parents)
        rid = {}  # new vertex ids along each rung, ends included
        for r, (a, b) in enumerate(rungs):
            rid[(a, b)] = [a] + [base + r * n + i for i in range(n)] + [b]
            parents += [(a, b)] * n
            ts += [(i + 1) / (n + 1) for i in range(n)]
        for q in range(len(rungs)):
            f1, f2 = fseq[(par + 2 * q) % len(fseq)], fseq[(par + 2 * q + 1) % len(fseq)]
            r0, r1 = rungs[q], rungs[(q + 1) % len(rungs)]
            if not ({*r0, *r1} >= set(T[f1]) | set(T[f2])):
                raise ValueError(f"row {k} to {k + 1}: a quad does not lie between two rungs")
            diag = set(T[f1]) & set(T[f2])
            nrm = np.cross(P[T[f1, 1]] - P[T[f1, 0]], P[T[f1, 2]] - P[T[f1, 0]])

            def corner(v, other):  # (old corner at v, old corner at the rung's other end) in one old triangle
                f = f1 if v in T[f1] and other in T[f1] else f2
                return (f, int(np.nonzero(T[f] == v)[0][0])), (f, int(np.nonzero(T[f] == other)[0][0]))
            pts = []  # per line i across the quad: (id, corner pair, t) on rung r0 and on rung r1
            for i in range(n + 2):
                row = []
                for (a, b) in (r0, r1):
                    ca, cb = corner(a, b)
                    row.append((rid[(a, b)][i], (ca, cb), i / (n + 1)))
                pts.append(row)
            for i in range(n + 1):
                p0, p1, q1, q0 = pts[i][0], pts[i][1], pts[i + 1][1], pts[i + 1][0]
                # the same diagonal as the old quad: from rung r0's row k end to r1's row k + 1 end, or the other
                tri2 = [(p0, p1, q1), (p0, q1, q0)] if {r0[0], r1[1]} == diag else [(p0, p1, q0), (p1, q1, q0)]
                for tr in tri2:
                    X = [(1 - x[2]) * P[T[x[1][0]]] + x[2] * P[T[x[1][1]]] for x in tr]
                    if np.cross(X[1] - X[0], X[2] - X[0]) @ nrm < 0:
                        tr = (tr[0], tr[2], tr[1])
                    T2.append([x[0] for x in tr])
                    ref.append([x[1] for x in tr])
                    rt.append([x[2] for x in tr])
            gone += [f1, f2]
    return (np.array(parents, int).reshape(-1, 2), np.array(ts), np.array(T2, int).reshape(-1, 3),
            np.array(ref, int).reshape(-1, 3, 2, 2), np.array(rt).reshape(-1, 3), np.array(gone, int))


def split_mesh(P, T, ring, cuts):
    """band_loops applied to the positions and triangles: new positions, triangles (kept old ones first, in order,
    then the new) and band_loops' result."""
    b = band_loops(P, T, ring, cuts)
    parents, t, T2 = b[:3]
    P2 = np.r_[P, (1 - t)[:, None] * P[parents[:, 0]] + t[:, None] * P[parents[:, 1]]]
    keep = np.setdiff1d(np.arange(len(T)), b[5])
    return P2, np.r_[np.asarray(T)[keep], T2], b


def ref_split(rows, X, ref_X, ref_rows, cols, near):
    """rows (n, bones) of the body points X; a reference body's vertices ref_X with ref_rows (same bone columns). Each
    row with reference vertices closer than near takes their mean split between the bones cols: the share of cols in
    the row stays, it is divided as in the reference. Other bones keep their weights. Returns the new rows and the mask
    of the rows that had a reference."""
    out, has = rows.copy(), np.zeros(len(rows), bool)
    for i, x in enumerate(X):
        split = ref_rows[np.linalg.norm(ref_X - x, axis=1) < near][:, cols].sum(0)
        if split.sum() > 0:
            out[i, cols] = rows[i, cols].sum() * split / split.sum()
            has[i] = True
    return out, has


def skin_fill(P, T, own, ring, ring_val, band=WEIGHT_BAND_M, margin=WEIGHT_MARGIN_M, head=None, head_rows=HEAD_ROWS_M,
              hold=None):
    """Bone weights round the ring of the body P, T (own: its weights, one column per bone). The ring vertices take
    ring_val (one row per ring vertex, in vertex order: the head ring's weights). The body vertices under the ring
    closer than band along the surface (edge paths) take the weights that bend least: the squared cotangent Laplacian
    of each bone's weight is least over the band, the mesh past it (to band + margin) is held at its own weights.
    head = (positions, triangles, weights) of the head mesh: its rows within head_rows over the ring are held too and
    join the body at the ring points (where both meshes have a vertex), so the weights run on across the ring with no
    kink in their slope. A kink is a fold in every pose that bends the neck. Negative weights are cut to 0, each row
    then sums to 1. hold = (mask, rows): body vertices held at those rows too (rows sum to 1, see ref_split).
    Returns the weights, the edge path distance to the ring per vertex and a report."""
    wid, Q, t, E = welded_mesh(P, T)
    rw = np.unique(wid[ring])
    g = edge_paths(Q, E, rw)
    Wq = np.zeros((len(Q), own.shape[1]))
    Wq[wid] = own
    Wq[wid[ring]] = ring_val
    held = np.zeros(len(Q), bool)
    if hold is not None:
        Wq[wid[hold[0]]] = hold[1]
        held[wid[hold[0]]] = True
    region = np.nonzero(g < band + margin)[0]
    loc = np.full(len(Q), -1)
    loc[region] = np.arange(len(region))
    X, V, tri = Q[region], Wq[region], [loc[t[(loc[t] >= 0).all(1)]]]
    joined = 0
    if head is not None:
        hid, HQ, ht, HE = welded_mesh(head[0], head[1])
        hr = np.array([int(np.argmin(np.linalg.norm(HQ - x, axis=1))) for x in Q[rw]])
        if np.linalg.norm(HQ[hr] - Q[rw], axis=1).max() <= WELD_M:  # else the rings do not share vertices: body only
            hg = edge_paths(HQ, HE, hr)
            rows = np.setdiff1d(np.nonzero(hg < head_rows)[0], hr)
            hl = np.full(len(HQ), -1)
            hl[rows] = len(region) + np.arange(len(rows))
            hl[hr] = loc[rw]
            HW = np.zeros((len(HQ), own.shape[1]))
            HW[hid] = head[2]
            X, V = np.r_[X, HQ[rows]], np.r_[V, HW[rows]]
            tri.append(hl[ht[(hl[ht] >= 0).all(1)]])
            joined = len(rows)
    tri = np.concatenate(tri)
    free = np.nonzero((g[region] < band) & ~np.isin(region, rw) & ~held[region])[0]
    # the energy reads the Laplacian rows of the free vertices and of their neighbours: each needs all its faces
    Et = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    Et = np.concatenate([Et, Et[:, ::-1]])
    rows = np.unique(np.r_[free, Et[np.isin(Et[:, 0], free), 1]])
    rows = region[rows[rows < len(region)]]  # body ids (no head row lies next to a free vertex)
    Eb = np.concatenate([E, E[:, ::-1]])
    if (loc[Eb[np.isin(Eb[:, 0], rows), 1]] < 0).any():
        raise ValueError("the weight band's neighbourhood reaches past WEIGHT_MARGIN_M")
    out = own.copy()
    rep = {"band_mm": band * 1000, "head_rows": joined, "changed": 0, "cut_min": 0.0}
    if len(free):
        L, M = cotan_laplacian(X, tri)
        K = L.T @ (L / np.maximum(M, 1e-18)[:, None])
        fixed = np.setdiff1d(np.arange(len(X)), free)
        x = np.linalg.solve(K[np.ix_(free, free)], -K[np.ix_(free, fixed)] @ V[fixed])
        rep["cut_min"] = float(min(x.min(), 0.0))
        x = np.clip(x, 0, None)
        Wq[region[free]] = x / np.maximum(x.sum(1, keepdims=True), 1e-12)
        inb = np.isin(wid, region[free])
        out[inb] = Wq[wid[inb]]
        rep["changed"] = int(inb.sum())
    if hold is not None:
        out[hold[0]] = hold[1]
        rep["held"] = int(hold[0].sum())
    out[ring] = ring_val
    return out, g[wid], rep


def spread_columns(base, wide, cols, into):
    """base (weights, one column per bone) with the columns cols taken from wide (a fill over a wider band). The
    difference goes into the column into, so each row keeps its sum. The run fails if into would go negative."""
    out = base.copy()
    out[:, cols] = wide[:, cols]
    out[:, into] -= (wide[:, cols] - base[:, cols]).sum(1)
    if out[:, into].min() < -1e-9:
        raise ValueError(f"spreading the columns {cols} takes column {into} under 0 ({out[:, into].min():.4f})")
    out[:, into] = np.maximum(out[:, into], 0.0)
    return out


def nonneg_fill(K, f, h, Vh):
    """The values on the rows f whose energy y K y is least with the rows h held at Vh (one column each), none under
    0. A plain solve's rows under 0 are held at 0 and the rest solved again. A held row is let go again while the
    energy falls as it rises. So the values meet 0 with no kink in their slope (a cut to 0 leaves one). Returns the
    values, the plain solve's lowest value (0 if none is under 0) and the number of rows held at 0."""
    A, B = K[np.ix_(f, f)], K[np.ix_(f, h)]
    b = B @ Vh
    Y = np.linalg.solve(A, -b)
    low, zero = float(min(Y.min(), 0.0)) if Y.size else 0.0, 0
    for c in range(Y.shape[1]):
        if Y[:, c].min() >= 0:
            continue
        act = Y[:, c] < 0
        for _ in range(len(f)):
            y = np.zeros(len(f))
            y[~act] = np.linalg.solve(A[np.ix_(~act, ~act)], -b[~act, c])
            if (y < -NONNEG_TOL).any():
                act |= y < -NONNEG_TOL
                continue
            back = np.nonzero(act)[0][A[act] @ y + b[act, c] < -NONNEG_TOL]
            if not len(back):
                break
            act[back] = False
        else:
            raise ValueError("the joint weights under 0 did not settle")
        Y[:, c] = np.maximum(y, 0.0)  # rounding (1e-17) only: the loop above left nothing under -NONNEG_TOL
        zero += int(act.sum())
    return Y, low, zero


def joint_surface(P, T, ring, head, band, head_band, margin=WEIGHT_MARGIN_M):
    """The body P, T round its ring and the head's lowest rows as one welded surface. head = (positions, triangles, ...)
    with a vertex at each ring point. Returns the welded ids of the body and of the head, the ring's welded ids on both
    (paired), the edge paths from the ring on both, the welded vertices joined (the body's closer than band + margin,
    then the head's closer than head_band + margin, the ring counted with the body), their positions and triangles, a
    mask of those under the bands and the bending energy (the squared cotangent Laplacian). Raises ValueError if the
    rings do not share vertices or the joined rows do not close the energy of the masked ones."""
    wid, Q, t, E = welded_mesh(P, T)
    rw = np.unique(wid[ring])
    g = edge_paths(Q, E, rw)
    hid, HQ, ht, HE = welded_mesh(head[0], head[1])
    hr = np.array([int(np.argmin(np.linalg.norm(HQ - x, axis=1))) for x in Q[rw]])
    if np.linalg.norm(HQ[hr] - Q[rw], axis=1).max() > WELD_M:
        raise ValueError("the head ring and the body ring do not share vertices")
    hg = edge_paths(HQ, HE, hr)
    breg = np.nonzero(g < band + margin)[0]
    hreg = np.setdiff1d(np.nonzero(hg < head_band + margin)[0], hr)
    bl = np.full(len(Q), -1)
    bl[breg] = np.arange(len(breg))
    hl = np.full(len(HQ), -1)
    hl[hreg] = len(breg) + np.arange(len(hreg))
    hl[hr] = bl[rw]
    X = np.r_[Q[breg], HQ[hreg]]
    tri = np.r_[bl[t[(bl[t] >= 0).all(1)]], hl[ht[(hl[ht] >= 0).all(1)]]]
    free = np.r_[g[breg] < band, hg[hreg] < head_band]
    # the energy reads the Laplacian rows of the free vertices and of their neighbours: each needs all its faces
    for loc, Ex in ((bl, E), (hl, HE)):
        a, b = loc[Ex[:, 0]], loc[Ex[:, 1]]
        near = free.copy()
        near[b[(a >= 0) & (b >= 0) & free[np.maximum(a, 0)]]] = True
        near[a[(a >= 0) & (b >= 0) & free[np.maximum(b, 0)]]] = True
        if ((a >= 0) & (b < 0) & near[np.maximum(a, 0)]).any() or ((b >= 0) & (a < 0) & near[np.maximum(b, 0)]).any():
            raise ValueError("the joint weight band's neighbourhood reaches past its margin")
    L, M = cotan_laplacian(X, tri)
    return wid, hid, rw, hr, g, hg, breg, hreg, X, tri, free, L.T @ (L / np.maximum(M, 1e-18)[:, None])


def joint_fill(P, T, own, ring, head, cols, into, head_cols=(), band=JOINT_BAND_M, head_band=HEAD_BAND_M,
               margin=WEIGHT_MARGIN_M, ring_cols=(), ring_band=RING_BAND_M):
    """Bone weights across the ring of the body P, T (own: its weights, one column per bone) and of the head's
    lowest rows. head = (positions, triangles, weights in own's columns) of the head mesh, its ring on the body's
    ring (both have a vertex at each ring point). The columns cols are solved on the body and the head as one
    surface: the body closer than band to the ring along the surface, the ring and the head closer than head_band
    take the weights whose squared cotangent Laplacian is least, the mesh past them (to margin further) is held at
    its own weights. So each share runs across the ring with no kink in its value or slope (C1) and lands on the
    head's own weights at head_band. A kink folds the side it is on when the neck bends: the game head's Neck share
    rises 0.2 to 0.69 in its lowest 20 mm, so a 45 degree turn folds those rows 20 degrees. The columns head_cols
    (bones the body does not use) are solved on the head's rows only, with the body held: a share that rises up
    the head would run on into the body under 0 and be cut there, which is a kink. The columns ring_cols are solved
    across the ring like cols with the body free only closer than ring_band (under band): the body past it keeps its
    own share of them, so a move of those bones alone does not bend the body there. The column into takes
    what is left of each changed row (the rows keep their sum, the others are scaled down if they pass it). Other
    columns keep their values. No weight goes under 0: the rows a solve puts under 0 are held at 0 and the others
    solved again (nonneg_fill), so a share meets 0 with no kink in its slope. Returns the body weights, the head
    weights and a report (per set of columns the plain solve's lowest value and the rows held at 0). Raises
    ValueError if the column sets overlap, the rings do not share vertices, the held rows do not close the solve or a
    row past the bands would change."""
    sets = [set(cols), set(head_cols), set(ring_cols)]
    if sum(len(x) for x in sets) != len(set.union(*sets)) or into in set.union(*sets):
        raise ValueError("the joint column sets overlap")
    wid, hid, rw, hr, g, hg, breg, hreg, X, _, free, K = joint_surface(P, T, ring, head, band, head_band, margin)
    Wq = np.zeros((len(g), own.shape[1]))
    Wq[wid] = own
    HW = np.zeros((len(hg), own.shape[1]))
    HW[hid] = head[2]
    V = np.r_[Wq[breg], HW[hreg]]
    fr = np.nonzero(free)[0]
    out = V.copy()
    rep = {"band_mm": band * 1000, "head_band_mm": head_band * 1000}
    for name, c_, f_ in (("cols", list(cols), fr),
                         ("head_cols", list(head_cols), np.nonzero(free & (np.arange(len(X)) >= len(breg)))[0]),
                         ("ring_cols", list(ring_cols),
                          np.nonzero(free & np.r_[g[breg] < ring_band, np.ones(len(hreg), bool)])[0])):
        if not c_:
            continue
        h_ = np.setdiff1d(np.arange(len(X)), f_)
        out[np.ix_(f_, c_)], low, zero = nonneg_fill(K, f_, h_, V[np.ix_(h_, c_)])
        rep[f"cut_min_{name}"], rep[f"zeroed_{name}"] = low, zero
    rep["cut_min"] = min((v for k, v in rep.items() if k.startswith("cut_min_")), default=0.0)
    if len(ring_cols):
        rep["ring_band_mm"] = ring_band * 1000
    rest = [c for c in range(V.shape[1]) if c != into]
    s = out[fr][:, rest].sum(1)
    k = s > 1
    out[fr[k][:, None], rest] /= s[k, None]
    out[fr, into] = np.clip(1 - out[fr][:, rest].sum(1), 0, None)
    Wq[breg] = out[:len(breg)]
    HW[hreg] = out[len(breg):]
    HW[hr] = Wq[rw]
    bw, hw = Wq[wid], HW[hid]
    hd = hg[hid]
    if np.abs(bw - own)[g[wid] >= band].max() > 0 or np.abs(hw - head[2])[hd >= head_band].max() > 0:
        raise ValueError("a weight past the joint bands changed")
    rep.update({"body_changed": int((np.abs(bw - own).max(1) > 1e-9).sum()),
                "head_changed": int((np.abs(hw - head[2]).max(1) > 1e-9).sum()), "scaled_rows": int(k.sum())})
    return bw, hw, g[wid], hd, rep


def head_joint(P, T, sw, ring, head, col):
    """main's joint step for SBO's own head: joint_fill with JOINT_BONES, HEAD_ONLY_BONES and RING_BONES by name
    (col: bone name to column, the rest of each row to Bip001-Spine2). Round the sides the head rows then go back
    to the head's own weights over HEAD_OWN_M (smoothstep along the head and round it over HEAD_OWN_ARC_DEG, 0 at the
    front). The head rows that changed are cut to MAX_INFLUENCES. head =
    (positions, triangles, weights). Returns what joint_fill returns."""
    pick = lambda names: [col[b] for b in names if b in col]  # noqa: E731
    sw, hw, gd, hd, rep = joint_fill(P, T, sw, ring, head, pick(JOINT_BONES), col["Bip001-Spine2"],
                                     pick(HEAD_ONLY_BONES), ring_cols=pick(RING_BONES))
    th = np.degrees(np.abs(angles(frame(P[ring]), head[0])))
    a0, a1, a2, a3 = HEAD_OWN_ARC_DEG
    s = (smoothstep((hd - HEAD_OWN_M[0]) / (HEAD_OWN_M[1] - HEAD_OWN_M[0])) * smoothstep((th - a0) / (a1 - a0))
         * (1 - smoothstep((th - a2) / (a3 - a2))))
    # exact where the solve left a row (head - hw is 0 there) and at s 1 (the head's own row)
    own = np.where(s[:, None] == 1, head[2], hw + s[:, None] * (head[2] - hw))
    rep["head_own_rows"] = int((own != hw).any(1).sum())  # the rows the blend changed
    hw = own
    changed = np.abs(hw - head[2]).max(1) > 0
    hw[changed] = prune_rows(hw[changed])
    return sw, hw, gd, hd, rep


def pose_matrices(turns, pivots):
    """3 x 4 matrices of the bones that stay, that go with the Neck and that go with the Head, for the turns
    ((0 Neck or 1 Head, axis, degrees), in order) through the bones' rest positions pivots (the Head follows the Neck)."""
    M = np.tile(np.eye(4), (3, 1, 1))
    for bone, axis, deg in turns:
        at = (M[bone + 1] @ np.r_[pivots[bone], 1.0])[:3]
        i, j, c, s = (axis + 1) % 3, (axis + 2) % 3, np.cos(np.radians(deg)), np.sin(np.radians(deg))
        X = np.eye(4)
        X[i, i], X[j, j], X[i, j], X[j, i] = c, c, -s, s
        X[:3, 3] = at - X[:3, :3] @ at
        M[bone + 1:] = X @ M[bone + 1:]
    return M[:, :3]


def ring_split(X, faces, order, G, normals, poses):
    """How far the ring's normals turn apart when each side rebuilds them from its own posed faces. X: joined surface
    (joint_surface), faces: the ring's faces on the body and on the head, order: the ring round the neck, G: per vertex
    the shares of pose_matrices' three bone groups, normals: the ring's rest normals. A side keeps the rest normal's
    place in the frame of its own surface normal and the ring's direction. Returns (poses, ring, 3): the body's posed
    normal minus the head's."""
    def frames(Y, f):
        n, e = vertex_normals(Y, f)[order], Y[np.roll(order, -1)] - Y[np.roll(order, 1)]
        e = e - (e * n).sum(1)[:, None] * n
        e /= np.linalg.norm(e, axis=1, keepdims=True)
        return np.stack([n, e, np.cross(n, e)], 2)
    local = [np.einsum("rij,ri->rj", frames(X, f), normals) for f in faces]
    X1 = np.c_[X, np.ones(len(X))]
    out = []
    for M in poses:
        Y = np.einsum("vb,bij,vj->vi", G, M, X1)
        a, b = (np.einsum("rij,rj->ri", frames(Y, f), q) for f, q in zip(faces, local))
        out.append(a - b)
    return np.array(out)


def ring_match(P, T, sw, ring, head, normals, group, pivots, cols, into):
    """Moves the shares cols (the Neck's and the Head's column) near the ring, against the column into, until the body's
    and the head's normals turn alike at the ring in RING_POSES (ring_split), with the least bending of the move
    (RING_MATCH_BEND). head = (positions, triangles, weights), normals: per body vertex the ring's normal (read on the
    ring), group: per column the bone group of pose_matrices, pivots: the Neck's and the Head's rest position. Nothing
    past RING_MATCH_BODY_M on the body or RING_MATCH_HEAD_M on the head changes, no share goes under 0, a ring vertex
    keeps one row on both meshes. Returns the body weights, the head weights (changed rows cut to MAX_INFLUENCES) and a
    report. Raises ValueError if the column into runs out or a pose stays over RING_SPLIT_MAX_DEG."""
    wid, hid, rw, hr, g, hg, breg, hreg, X, tri, free, K = joint_surface(P, T, ring, head, RING_MATCH_BODY_M,
                                                                        RING_MATCH_HEAD_M)
    nb, bw, hw = len(breg), np.zeros((len(g), sw.shape[1])), np.zeros((len(hg), sw.shape[1]))
    bw[wid], hw[hid] = sw, head[2]
    V = np.r_[bw[breg], hw[hreg]]
    order = np.searchsorted(breg, rw)
    order = order[np.argsort(angles(frame(X[order]), X[order]))]
    n = np.zeros((len(g), 3))
    n[wid] = normals
    n = n[breg[order]] / np.linalg.norm(n[breg[order]], axis=1, keepdims=True)
    at = np.isin(tri, order)
    on_body = (tri < nb).all(1) & ~(at.all(1))  # a face of three ring vertices would belong to neither side
    faces = [tri[at.any(1) & on_body], tri[at.any(1) & ~on_body & ~at.all(1)]]
    near = np.unique(np.concatenate(faces))  # the only vertices the ring's normals read
    G = np.stack([V[near][:, np.asarray(group) == k].sum(1) for k in range(3)], 1)
    poses = [pose_matrices(x, pivots) for x in RING_POSES.values()]
    # unknowns: the Neck share of the free rows, then the Head share (on the body to RING_MATCH_ROOT_M only)
    path = np.r_[g[breg], hg[hreg]]
    fv = [np.nonzero(free)[0], np.nonzero(free & ((np.arange(len(X)) >= nb) | (path < RING_MATCH_ROOT_M)))[0]]
    row, part = np.concatenate(fv), np.repeat([0, 1], [len(x) for x in fv])
    y0 = V[row, np.asarray(cols)[part]]
    R = np.zeros((len(row), len(row)))
    for c, w in enumerate(RING_MATCH_BEND):
        k = part == c
        R[np.ix_(k, k)] = w * K[np.ix_(row[k], row[k])] / np.median(np.diag(K)[fv[0]]) + RING_MATCH_KEEP * np.eye(k.sum())

    read = np.nonzero(np.isin(row, near))[0]
    nrow, norder = np.searchsorted(near, row[read]), np.searchsorted(near, order)
    nfaces = [np.searchsorted(near, x) for x in faces]

    def split(y):
        g_, dy = G.copy(), (y - y0)[read]
        np.add.at(g_, (nrow, part[read] + 1), dy)
        np.add.at(g_, (nrow, 0), -dy)
        return ring_split(X[near], nfaces, norder, g_, n, poses)
    y, first = y0, split(y0)
    for _ in range(RING_MATCH_ROUNDS):
        r = split(y).ravel()
        J = np.zeros((len(r), len(row)))
        for j in read:
            z = y.copy()
            z[j] += 1e-4
            J[:, j] = (split(z).ravel() - r) / 1e-4
        c = J.T @ (r - J @ y) - R @ y0
        A = np.block([[J.T @ J + R, c[:, None]], [c[None], np.zeros((1, 1))]])
        y = nonneg_fill(A, np.arange(len(row)), [len(row)], np.ones((1, 1)))[0][:, 0]
    last = split(y)
    new = V.copy()
    new[row, np.asarray(cols)[part]] = y
    np.add.at(new, (row, np.full(len(row), into)), y0 - y)
    if new.min() < 0:
        raise ValueError(f"the ring match takes more than column {into} holds ({new.min():.4f})")
    deg = lambda q: np.degrees(np.linalg.norm(q, axis=2).max(1))  # noqa: E731
    rep = {"split_deg_before": dict(zip(RING_POSES, deg(first).round(3).tolist())),
           "split_deg": dict(zip(RING_POSES, deg(last).round(3).tolist())),
           "share_move_max": round(float(np.abs(y - y0).max()), 4)}
    if deg(last).max() > RING_SPLIT_MAX_DEG:
        raise ValueError(f"the ring's normals turn apart in a pose: {rep['split_deg']}")
    bw[breg], hw[hreg] = new[:nb], new[nb:]
    hw[hr] = bw[rw]
    sw2, hw2 = bw[wid], hw[hid]
    hw2[hg[hid] >= RING_MATCH_HEAD_M] = head[2][hg[hid] >= RING_MATCH_HEAD_M]
    sw2[g[wid] >= RING_MATCH_BODY_M] = sw[g[wid] >= RING_MATCH_BODY_M]
    changed = np.abs(hw2 - head[2]).max(1) > 0
    hw2[changed] = prune_rows(hw2[changed])
    rep.update({"body_changed": int((sw2 != sw).any(1).sum()), "head_changed": int(changed.sum())})
    return sw2, hw2, rep


def prune_rows(W, n=MAX_INFLUENCES, small=1e-4):
    """Weight rows with at most n bones (the largest), shares under small dropped, each row then summing to 1."""
    W = W.copy()
    o = np.argsort(-W, axis=1)
    np.put_along_axis(W, o[:, n:], 0.0, axis=1)
    W[W < small] = 0.0
    return W / W.sum(1, keepdims=True)


def blend_rows(own, head, w, unit=False):
    """(1 - w) own + w head per row, then made unit length (normals) or made to sum to 1 (weights)."""
    out = (1.0 - w)[:, None] * own + w[:, None] * head
    keep = w == 0
    out[keep] = own[keep]
    if unit:
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)
    return out / np.maximum(out.sum(1, keepdims=True), 1e-12)


def clamp_turn(a, b, max_deg):
    """Unit rows b, each turned back towards unit row a (on their great circle) to at most max_deg from it."""
    a = a / np.linalg.norm(a, axis=1, keepdims=True)
    b = b / np.linalg.norm(b, axis=1, keepdims=True)
    ang = np.arccos(np.clip((a * b).sum(1), -1, 1))
    lim = np.radians(max_deg)
    over = ang > lim
    out = b.copy()
    if over.any():
        t = (lim / ang[over])[:, None]
        sa = np.sin(ang[over])[:, None]
        out[over] = (np.sin((1 - t) * ang[over][:, None]) * a[over] + np.sin(t * ang[over][:, None]) * b[over]) / sa
    return out


def raster(uv, vals, W, H):
    """Texels whose centres fall inside each UV triangle (uv (k, 3, 2), v up, row 0 at v = 0) and the corner values
    (vals (k, 3, c)) blended by barycentric weight there. Returns rows, columns and values."""
    ys, xs, vs = [], [], []
    for t, v in zip(uv, vals):
        p = t * [W, H] - 0.5
        x0, y0 = np.ceil(p.min(0) - 1e-9).astype(int)
        x1, y1 = np.floor(p.max(0) + 1e-9).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, W - 1), min(y1, H - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        gx, gy = gx.ravel(), gy.ravel()
        a, b, c = p
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
        l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
        L = np.c_[l0, l1, 1 - l0 - l1]
        m = (L >= -1e-9).all(1)
        ys.append(gy[m])
        xs.append(gx[m])
        vs.append(L[m] @ v)
    if not ys:
        return np.zeros(0, int), np.zeros(0, int), np.zeros((0, vals.shape[2]))
    return np.concatenate(ys), np.concatenate(xs), np.concatenate(vs)


def sector_means(th, col):
    """Mean colour per sector (SECTORS round the ring). A sector with no sample takes its neighbours' value."""
    k = ((wrap(th) + np.pi) / (2 * np.pi) * SECTORS).astype(int) % SECTORS
    out = np.full((SECTORS, col.shape[1]), np.nan)
    for s in range(SECTORS):
        if (k == s).any():
            out[s] = col[k == s].mean(0)
    good = ~np.isnan(out[:, 0])
    idx = np.arange(SECTORS)
    for i in range(col.shape[1]):
        out[:, i] = np.interp(idx, np.r_[idx[good] - SECTORS, idx[good], idx[good] + SECTORS], np.tile(out[good, i], 3))
    return out


def sector_gain(th_head, col_head, th_body, col_body):
    """Per sector the head colour mean over the body colour mean, smoothed round the ring."""
    g = sector_means(th_head, col_head) / np.maximum(sector_means(th_body, col_body), 1e-6)
    return (np.roll(g, 1, 0) + 2 * g + np.roll(g, -1, 0)) / 4


def sector_angles():
    return -np.pi + (np.arange(SECTORS) + 0.5) * 2 * np.pi / SECTORS


# ---- glb (UE head export: Y up, metres, bind pose) ----
def read_head(path):
    """Positions and normals in Blender's frame (Z up, metres), UV0 (v down), bone names and weights per vertex,
    triangles and the material name of each."""
    from measure import to_blender
    with open(path, "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    base = 20 + n + 8

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        dt = np.dtype({5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}[a["componentType"]])
        stride = bv.get("byteStride") or dt.itemsize * comps
        out = np.ndarray((a["count"], comps), dt, b, base + bv.get("byteOffset", 0) + a.get("byteOffset", 0),
                         (stride, dt.itemsize)).astype(float)
        if a.get("normalized"):
            out /= {5121: 255.0, 5123: 65535.0}[a["componentType"]]
        return out
    nodes = j["nodes"]
    joints = [nodes[k]["name"] for k in j["skins"][0]["joints"]]
    P, N, UV, J, Wt, T, M = [], [], [], [], [], [], []
    off = 0
    for p in j["meshes"][0]["primitives"]:
        at = p["attributes"]
        P.append(to_blender(acc(at["POSITION"])))
        N.append(to_blender(acc(at["NORMAL"])))
        UV.append(acc(at["TEXCOORD_0"]))
        J.append(np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("JOINTS_")], 1).astype(int))
        Wt.append(np.concatenate([acc(at[k]) for k in sorted(at) if k.startswith("WEIGHTS_")], 1))
        t = acc(p["indices"]).reshape(-1, 3).astype(int) + off
        T.append(t)
        M += [j["materials"][p["material"]].get("name", "")] * len(t)
        off += len(P[-1])
    Wt = np.concatenate(Wt)
    return {"P": np.concatenate(P), "N": np.concatenate(N), "UV": np.concatenate(UV),
            "names": np.array(joints)[np.concatenate(J)], "w": Wt / Wt.sum(1, keepdims=True),
            "T": np.concatenate(T), "mat": np.array(M)}


def quat_matrix(q):
    """3 x 3 rotation of the unit quaternion q = (x, y, z, w) (glTF order)."""
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def glb_joints(path):
    """The joints of the first skin of a glb: names, parent joint names ("" for a root) and rest world matrices
    (4 x 4, glTF axes and units) from the node transforms."""
    with open(path, "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    nodes = j["nodes"]
    par = {c: i for i, x in enumerate(nodes) for c in x.get("children", [])}

    def local(x):
        if "matrix" in x:
            return np.array(x["matrix"], float).reshape(4, 4).T  # glTF matrices are column major
        m = np.eye(4)
        m[:3, :3] = quat_matrix(x.get("rotation", (0, 0, 0, 1))) * np.array(x.get("scale", (1, 1, 1)), float)
        m[:3, 3] = x.get("translation", (0, 0, 0))
        return m

    def world(i):
        m = local(nodes[i])
        while i in par:
            i = par[i]
            m = local(nodes[i]) @ m
        return m
    ids = j["skins"][0]["joints"]
    names = [nodes[i]["name"] for i in ids]
    parents = [nodes[par[i]]["name"] if i in par and par[i] in ids else "" for i in ids]
    return names, parents, np.array([world(i) for i in ids])


GLTF_TO_BLENDER = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float)  # Y up to Z up


def joint_frames(arm_mw, shared_local, shared_world, world):
    """Armature-space rest matrices for glb joints. arm_mw: the armature's world matrix. shared_local: the
    matrix_local of the bones the armature and the glb both have, shared_world: the same joints' glb world matrices
    (glTF axes). The axis change from a glb joint's frame to its bone's frame is one matrix for all shared bones (the
    run fails if not): it is applied to each matrix of world. Returns the matrices and the largest spread of the axis
    change over the shared bones."""
    C = [np.linalg.inv(GLTF_TO_BLENDER @ w) @ arm_mw @ m for m, w in zip(shared_local, shared_world)]
    spread = float(max(np.abs(c - C[0]).max() for c in C) / np.abs(C[0]).max())
    inv = np.linalg.inv(arm_mw)
    return np.array([inv @ GLTF_TO_BLENDER @ w @ C[0] for w in world]), spread


def head_ring(head):
    """The head's lowest open loop: positions, unit normals and bone weights ({name: weight}) per welded vertex."""
    loops, wid, Q = open_loops(head["P"], head["T"])
    lp = min(loops, key=lambda l: Q[l][:, 2].mean())
    N, W = [], []
    for k in lp:
        vs = np.nonzero(wid == k)[0]
        n = head["N"][vs].sum(0)
        N.append(n / np.linalg.norm(n))
        ws = [{str(a): float(x) for a, x in zip(head["names"][v], head["w"][v]) if x > 0} for v in vs]
        assert all(set(x) == set(ws[0]) and all(abs(x[k2] - ws[0][k2]) < 1e-4 for k2 in x) for x in ws), ws
        W.append(ws[0])
    return Q[lp], np.array(N), W, wid, lp


def across(P, T, wid, lp):
    """Per vertex of the open loop lp (welded ids, in order) the unit direction off the loop across the mesh's first
    row of faces: the mean of its unit edges to vertices off the loop, less the part along the loop."""
    Q = np.zeros((wid.max() + 1, 3))
    Q[wid] = P
    pos = {int(k): i for i, k in enumerate(lp)}
    t = wid[np.asarray(T)]
    acc = np.zeros((len(lp), 3))
    for tt in t[np.isin(t, lp).any(1)]:
        for x in tt:
            for y in tt:
                if int(x) in pos and int(y) not in pos:
                    e = Q[y] - Q[x]
                    acc[pos[int(x)]] += e / np.linalg.norm(e)
    R = Q[lp]
    tau = np.roll(R, -1, 0) - np.roll(R, 1, 0)
    tau /= np.linalg.norm(tau, axis=1, keepdims=True)
    acc -= (acc * tau).sum(1, keepdims=True) * tau
    return acc / np.linalg.norm(acc, axis=1, keepdims=True)


def ring_faces(P, T, wid, lp):
    """Per edge k of the open loop lp (welded ids, in order: lp[k] to lp[k + 1]) the unit normal of the face on it."""
    pos = {int(k): i for i, k in enumerate(lp)}
    t = wid[np.asarray(T)]
    out = np.zeros((len(lp), 3))
    for f in np.nonzero(np.isin(t, lp).sum(1) >= 2)[0]:
        for x, y in ((t[f, 0], t[f, 1]), (t[f, 1], t[f, 2]), (t[f, 2], t[f, 0])):
            a, b = pos.get(int(x)), pos.get(int(y))
            if a is not None and b is not None and (b - a) % len(lp) in (1, len(lp) - 1):
                k = a if (b - a) % len(lp) == 1 else b
                n = np.cross(P[T[f][1]] - P[T[f][0]], P[T[f][2]] - P[T[f][0]])
                out[k] = n / np.linalg.norm(n)
    if not np.linalg.norm(out, axis=1).all():
        raise ValueError("a loop edge has no face")
    return out


def mirror_grid(th, h, col, radius, cell, depth):
    """Mean value per cell of a grid round the ring (cell metres along the ring at radius, cell metres up, to depth)
    of the head texels at angle th and height h over the ring (rows up, columns round). A cell with no texel takes
    its neighbours' mean (up to 3 cells away), else it stays NaN."""
    ns, nh = int(np.ceil(2 * np.pi * radius / cell)), int(np.ceil(depth / cell))
    ix = ((wrap(th) + np.pi) / (2 * np.pi) * ns).astype(int) % ns
    iy = np.floor(h / cell).astype(int)
    m = (iy >= 0) & (iy < nh)
    k = iy[m] * ns + ix[m]
    cnt = np.bincount(k, minlength=ns * nh)
    out = np.stack([np.bincount(k, col[m, c], ns * nh) for c in range(col.shape[1])], 1) / np.maximum(cnt, 1)[:, None]
    out[cnt == 0] = np.nan
    out = out.reshape(nh, ns, -1)
    for _ in range(3):  # an empty cell takes the mean of its filled neighbours (round the ring wraps)
        gap = np.isnan(out[..., 0])
        if not gap.any():
            break
        nbs = np.stack([np.roll(out, 1, 1), np.roll(out, -1, 1), _shift(out, 1, 0) + np.where(np.arange(nh)[:, None, None] == 0, np.nan, 0),
                        _shift(out, -1, 0) + np.where(np.arange(nh)[:, None, None] == nh - 1, np.nan, 0)])
        have = ~np.isnan(nbs[..., 0])
        fill = np.where(have[..., None], nbs, 0).sum(0) / np.maximum(have.sum(0), 1)[..., None]
        take = gap & have.any(0)
        out[take] = fill[take]
    return out


def mirror_read(G, th, d):
    """The grid's value at angle th and height d over the ring: a body point d under the ring reads the head point
    d over it, its mirror image across the ring. Points past the grid's depth read its top row."""
    nh, ns = G.shape[:2]
    ix = ((wrap(th) + np.pi) / (2 * np.pi) * ns).astype(int) % ns
    return G[np.clip((d / DETAIL_CELL_M).astype(int), 0, nh - 1), ix]


def tri_frames(X, UV):
    """Unit tangent (along u), bitangent (along v, up) and normal of each triangle (corners X (k, 3, 3), UV (k, 3, 2))."""
    e1, e2 = X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]
    d1, d2 = UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0]
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)[:, None]
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r
    b = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r
    n = np.cross(e1, e2)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-18)
    t -= (t * n).sum(1, keepdims=True) * n
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-18)
    bb = np.cross(n, t)
    return t, bb * np.sign((bb * b).sum(1, keepdims=True) + 1e-30), n


def decode_normal(rgb):
    """Unit tangent space normals of an Unreal (DirectX: green down) normal map texel (0 to 1), y along v up."""
    v = rgb * 2 - 1
    v[:, 1] = -v[:, 1]
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)


def encode_normal(xy):
    """Texel (0 to 1) of an Unreal normal map for the tangent x and y (y along v up), z from unit length."""
    xy = xy / np.maximum(1, np.linalg.norm(xy, axis=1, keepdims=True))
    z = np.sqrt(np.clip(1 - (xy ** 2).sum(1), 0, 1))
    return np.c_[(xy[:, 0] + 1) / 2, (1 - xy[:, 1]) / 2, (z + 1) / 2]


def normal_detail(rgb, t, b):
    """Normal map texels as world detail vectors: the tangent plane part of the mapped normal (frames t, b per texel).
    The vector is kept as it is at the mirrored place: flipped, the head's own slight tilt would turn into a step."""
    v = decode_normal(rgb)
    return v[:, :1] * t + v[:, 1:2] * b


def _shift(a, dy, dx):
    """a moved dy rows and dx columns, zeros where nothing moves in (no wrap)."""
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def dilate(img, done, used, steps):
    """Spread the values of the done texels into the texels next to them that no triangle uses (used False), steps
    texels far (4 neighbours, no wrap at the edges). img (h, w, c) and done (h, w) change in place."""
    for _ in range(steps):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            take = _shift(done, dy, dx) & ~done & ~used
            img[take] = _shift(img, dy, dx)[take]
            done |= take
    return img


def box_mean(img, mask, r):
    """Mean of img (h, w, c) over a (2r+1)^2 box of texels, reading only the texels in mask (h, w). A texel with no
    mask texel in its box gets 0."""
    def box_sum(x):
        c = np.cumsum(np.cumsum(np.pad(x, ((r + 1, r), (r + 1, r)) + ((0, 0),) * (x.ndim - 2)), 0), 1)
        return c[2 * r + 1:, 2 * r + 1:] - c[:-2 * r - 1, 2 * r + 1:] - c[2 * r + 1:, :-2 * r - 1] + c[:-2 * r - 1, :-2 * r - 1]
    w = box_sum(mask.astype(np.float64))
    return box_sum(np.where(mask[..., None], img, 0.0)) / np.maximum(w, 1e-12)[..., None]


def match_detail(own, prov, used, ys, xs, d, r):
    """The body's own detail (own (h, w, c) less its box mean over 2r+1 texels) lifted to the strength of the mirrored
    head detail in prov (own with the mirror blended in) DETAIL_HOLD_M to DETAIL_M / 2 under the ring: per channel the
    gain is the RMS there over the own detail's RMS DETAIL_M to DETAIL_M + 15 mm under it (1 to DETAIL_GAIN_MAX). It is
    full from the ring to DETAIL_M and fades out (smoothstep) by COLOUR_FADE_M. ys, xs, d: the band texels and their
    distances to the ring. Returns the band's new values, the gain and RMS numbers for the report."""
    lp = box_mean(own, used, r)[ys, xs]
    hp = own[ys, xs] - lp
    hpm = prov[ys, xs] - box_mean(prov, used, r)[ys, xs]
    near = (d >= DETAIL_HOLD_M) & (d < DETAIL_M / 2)
    far = (d >= DETAIL_M) & (d < DETAIL_M + 0.015)
    if not near.any() or not far.any():
        raise ValueError("the band has no texels 2 to 5 mm or 10 to 25 mm under the ring")
    rn, rf = np.sqrt((hpm[near] ** 2).mean(0)), np.sqrt((hp[far] ** 2).mean(0))
    gain = np.clip(rn / np.maximum(rf, 1e-9), 1.0, DETAIL_GAIN_MAX)
    w = 1 - smoothstep((d - DETAIL_M) / (COLOUR_FADE_M - DETAIL_M))
    return lp + (1 + (gain - 1) * w[:, None]) * hp, gain, {"near_rms": rn.round(5).tolist(), "own_rms": rf.round(5).tolist()}


def keep_detail(img, used, ys, xs, m, r):
    """The band texels ys, xs of img (h, w, c), a blend of two unrelated textures by m (share of one, 0 to 1), with
    their detail (img less its box mean over 2r+1 texels) scaled by 1 / sqrt(m^2 + (1 - m)^2): the detail a blend of
    two equally detailed textures loses (0.71 of it is left at m 0.5). The box mean stays."""
    lp = box_mean(img, used, r)[ys, xs]
    k = 1 / np.sqrt(m ** 2 + (1 - m) ** 2)
    return np.where((m >= 1)[:, None], img[ys, xs], lp + k[:, None] * (img[ys, xs] - lp))


def lift_band(patch, own, v, m, d, used, ys, xs, r, normal):
    """The base slot's band texels ys, xs of patch (h, w, c: the map round the band) after the mirror blend (v), with
    the body's own detail lifted to the mirrored strength (match_detail) on the body's share 1 - m of the blend, then
    the blend's detail loss given back (keep_detail). own: the band before the mirror. m: the mirror's share per texel
    (0 where the mirror read nothing). Normal maps (encoded texels) work in tangent x and y. Texels COLOUR_FADE_M or
    more under the ring keep v. Returns the band's new values, the gain and the RMS numbers."""
    to = (lambda t: decode_normal(t)[:, :2]) if normal else (lambda t: t)
    base_img = to(patch.reshape(-1, patch.shape[2])).reshape(patch.shape[:2] + (-1,))
    o_img, p_img = base_img.copy(), base_img.copy()
    o_img[ys, xs], p_img[ys, xs] = to(own), to(v)
    lift, gain, info = match_detail(o_img, p_img, used, ys, xs, d, r)
    new = to(v) + (1 - m[:, None]) * (lift - to(own))
    n_img = base_img.copy()
    n_img[ys, xs] = new
    sel = d < COLOUR_FADE_M
    new = keep_detail(n_img, used, ys, xs, np.clip(m, 0, 1), r)[sel]
    out = v.copy()
    out[sel] = encode_normal(new) if normal else np.clip(new, 0, 1)
    return out, gain, info


def level_midline(img, UV, X):
    """The normal map img (h, w, c, rows bottom up, 0 to 1) with its two halves level where they meet on the throat.
    UV (k, 3, 2) and X (k, 3, 3): the slot's triangles' corner UVs and body points (y = 0 the mirror plane, x to the
    front). The map's middle column lies on the front midline. The tilt is half the difference of a texel's tangent x, y
    and its mirror texel's, as a mean along the midline (MIDLINE_MEAN_M). Each half gives its tilt up in full on the
    midline, fading out over MIDLINE_HALF_M to the side and over MIDLINE_Z_M down the body. Rows with no front triangle
    on the midline keep their values. Returns the new map and a report."""
    h, w = img.shape[:2]
    k = (X[..., 0].min(1) > 0) & (UV[..., 0].min(1) * w < w / 2 + 1) & (UV[..., 0].max(1) * w > w / 2 - 1)
    ys, xs, v = raster(UV[k], X[k], w, h)
    z = np.full((h, 2), np.nan)
    for i in (0, 1):
        on = xs == w // 2 - 1 + i
        z[ys[on], i] = v[on, 2]
    z = z.mean(1)
    rows = np.nonzero(z > MIDLINE_Z_M[0])[0]
    if not len(rows):
        raise ValueError("no front triangle lies on the map's midline at the throat")
    e, f = UV[k, 1] - UV[k, 0], UV[k, 2] - UV[k, 0]
    texel = float(np.sqrt(np.median(np.linalg.norm(np.cross(X[k, 1] - X[k, 0], X[k, 2] - X[k, 0]), axis=1)
                                    / np.maximum(np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]) * w * h, 1e-12))))
    n = int(np.ceil(MIDLINE_HALF_M / texel))
    half = [img[rows][:, w // 2 - n:w // 2][:, ::-1], img[rows][:, w // 2:w // 2 + n]]  # both from the midline out
    xy = [decode_normal(a.reshape(-1, a.shape[2])[:, :3])[:, :2].reshape(len(rows), n, 2) for a in half]
    near = np.exp(-0.5 * ((rows[:, None] - rows[None]) * texel / MIDLINE_MEAN_M) ** 2)
    tilt = np.einsum("ij,jkc->ikc", near / near.sum(1, keepdims=True), (xy[1] - xy[0]) / 2)
    cut = (tilt * (1 - smoothstep((np.arange(n) + 0.5) * texel / MIDLINE_HALF_M))[None, :, None]
           * smoothstep((z[rows] - MIDLINE_Z_M[0]) / (MIDLINE_Z_M[1] - MIDLINE_Z_M[0]))[:, None, None])
    out = img.copy()
    out[rows[:, None], w // 2 - 1 - np.arange(n), :3] = encode_normal((xy[0] + cut).reshape(-1, 2)).reshape(-1, n, 3)
    out[rows[:, None], w // 2 + np.arange(n), :3] = encode_normal((xy[1] - cut).reshape(-1, 2)).reshape(-1, n, 3)
    deg = lambda x: round(float(np.degrees(np.abs(x).max())), 2)  # noqa: E731
    return out, {"rows": int(len(rows)), "z_m": [round(float(z[rows].min()), 4), round(float(z[rows].max()), 4)],
                 "texel_mm": round(texel * 1000, 3), "jump_deg_max": deg(2 * tilt[:, 0]), "cut_deg_max": deg(cut)}


def sample_band(P, T, UVt, tex, F, ring, lo, hi, rng, per_mm2=1.0, ch=3):
    """Texture colour (tex rows bottom up, UVt the UV of each triangle corner, v up, its first ch channels) at random
    points of the triangles whose centre lies lo to hi from the ring polyline (signed: + over the ring along the frame
    normal). Returns angles and colours."""
    C = P[T].mean(1)
    d = seg_dist(C, ring) * np.sign((C - F[0]) @ F[1] - np.interp(angles(F, C), *ring_height(F, ring)))
    keep = np.nonzero((d >= lo) & (d <= hi))[0]
    th, col = [], []
    Hh, Ww = tex.shape[:2]
    for t in keep:
        p, u = P[T[t]], UVt[t]
        area = np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) / 2 * 1e6
        k = int(min(40, max(1, area * per_mm2)))
        bc = rng.dirichlet((1, 1, 1), k)
        q, uv = bc @ p, bc @ u
        x = np.clip((uv[:, 0] * Ww).astype(int), 0, Ww - 1)
        y = np.clip((uv[:, 1] * Hh).astype(int), 0, Hh - 1)
        th.append(angles(F, q))
        col.append(tex[y, x, :ch])
    return np.concatenate(th), np.concatenate(col)


def ring_height(F, ring):
    """Knots (angles, heights along the frame normal) of the ring, wrapped, for np.interp."""
    th = angles(F, ring)
    h = (ring - F[0]) @ F[1]
    o = np.argsort(th)
    return np.r_[th[o][-1] - 2 * np.pi, th[o], th[o][0] + 2 * np.pi], np.r_[h[o][-1], h[o], h[o][0]]


# ---- build (Blender 5.x) ----
def add_loops(bpy, me, P, T, mw, bl):
    """Put band_loops' result (bl, for the triangles T of me.loop_triangles over the world positions P) into the mesh
    me: new vertices with the weights of their rung ends blended, new triangles with the material, UVs and colours of
    the old triangle they lie in (bmesh face interpolation), the old band triangles gone. Custom normals blend as
    band_loops says. Vertex order stays (new vertices at the end), so do the kept faces (new faces at the end)."""
    import bmesh
    parents, t, T2, ref, rt, gone = bl
    poly = np.zeros(len(me.loop_triangles), int)
    me.loop_triangles.foreach_get("polygon_index", poly)
    sizes = np.zeros(len(me.polygons), int)
    me.polygons.foreach_get("loop_total", sizes)
    start = np.zeros(len(me.polygons), int)
    me.polygons.foreach_get("loop_start", start)
    if (sizes != 3).any():
        raise ValueError("the body has faces that are not triangles")
    # new vertices get default values on shape keys and point-domain layers: refuse a body that has them
    if me.shape_keys is not None:
        raise ValueError("the body has shape keys: the neck loops do not carry them")
    pts = [a.name for a in me.attributes if a.domain == "POINT" and a.name != "position" and not a.name.startswith(".")]
    if pts:
        raise ValueError(f"the body has point attributes the neck loops do not carry: {pts}")
    lt = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", lt)
    lt = lt.reshape(-1, 3)
    cn = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn)
    cn = cn.reshape(-1, 3)
    inv = np.linalg.inv(mw)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    dl = bm.verts.layers.deform.active
    nv = len(bm.verts)
    verts = list(bm.verts)
    for (a, b), x in zip(parents, t):
        v = bm.verts.new(tuple(((1 - x) * P[a] + x * P[b]) @ inv[:3, :3].T + inv[:3, 3]))
        if dl is not None:
            wa, wb = verts[a][dl], verts[b][dl]
            for g in set(wa.keys()) | set(wb.keys()):
                v[dl][g] = (1 - x) * wa.get(g, 0.0) + x * wb.get(g, 0.0)
    bm.verts.ensure_lookup_table()
    faces = list(bm.faces)
    for tri, rf in zip(T2, ref):
        fc = bm.faces.new([bm.verts[int(i)] for i in tri], faces[poly[rf[0, 0, 0]]])
        for l, r in zip(fc.loops, rf):  # the corner's values from the old triangle that holds its rung
            l.copy_from_face_interp(faces[poly[r[0, 0]]], False)
    bmesh.ops.delete(bm, geom=[faces[poly[f]] for f in gone], context="FACES")
    if len(bm.verts) != nv + len(parents):
        raise ValueError("adding the neck loops lost a vertex")
    bm.to_mesh(me)
    bm.free()
    me.update()
    keep = np.setdiff1d(np.arange(len(poly)), gone)
    kp = np.setdiff1d(np.arange(len(sizes)), poly[gone])  # the kept faces, in order
    old = cn[(start[kp][:, None] + np.arange(3)).ravel()]
    new = ((1 - rt)[..., None] * cn[lt[ref[..., 0, 0], ref[..., 0, 1]]]
           + rt[..., None] * cn[lt[ref[..., 1, 0], ref[..., 1, 1]]])
    new /= np.linalg.norm(new, axis=2, keepdims=True)
    lv = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    want = np.r_[np.asarray(T)[keep], T2].ravel()
    if len(lv) != len(want) or (lv != want).any():
        raise ValueError("the mesh's corners after the neck loops are not in the expected order")
    me.normals_split_custom_set(np.r_[old, new.reshape(-1, 3)].tolist())
    me.update()


def keep_glb_normals(me, P, N):
    """Sets the glb's own NORMAL on every corner of me as a float custom normal. Blender's glTF import keeps custom
    normals as 16-bit angles (INT16_2D custom_normal), up to 0.13 degrees off the glb's float32 values: with the
    float attribute the FBX exporter reads them back bit for bit. P and N are the glb's positions and normals in
    Blender's frame (read_head). Fails if me's vertices are not the glb's in its order or a normal does not read back.
    Returns the number of corners set."""
    co = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    if len(co) != P.size or np.abs(co.reshape(-1, 3) - P).max() > 1e-6:
        raise ValueError("the imported head's vertices are not the glb's in its order")
    lv = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    want = N.astype(np.float32)[lv]
    if "custom_normal" in me.attributes:
        me.attributes.remove(me.attributes["custom_normal"])
    me.attributes.new("custom_normal", "FLOAT_VECTOR", "CORNER").data.foreach_set("vector", want.ravel())
    me.update()
    got = np.zeros(want.size, np.float32)
    me.corner_normals.foreach_get("vector", got)
    if (got.reshape(-1, 3) != want).any():
        raise ValueError("the head's corner normals do not read back as the glb's")
    return len(lv)


def write_head(bpy, glb, arm, X, rows, bones, name, path):
    """SBO's own copy of the game head glb: its vertices at the world positions X take the weight rows rows (one
    column per bone in bones), every other vertex keeps the glb's own weights. Positions, UVs, colours, materials
    and morph targets stay as the glTF import gives them. The normals are the glb's float ones (keep_glb_normals).
    The mesh is skinned to a copy of arm (the body's armature: the head's bones sit where the body's do) with each glb
    joint arm lacks added at its glb rest frame and parent, and written to path with the Stellar Blade exporter fork.
    The run fails if an added joint is off its glb position by 0.01 mm, its frame by JOINT_TOL_DEG or its parent
    differs. Returns a report: the vertices set, the
    bones, the most influences, each morph target that moves a vertex set (its largest move there in mm) and the
    skeleton."""
    from bake import export_sbfbx
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb)
    new = [o for o in bpy.data.objects if o not in before]
    ob = [o for o in new if o.type == "MESH" and o.vertex_groups]  # the importer adds an unskinned bone shape mesh
    if len(ob) != 1:
        raise ValueError(f"the head glb has {len(ob)} skinned meshes, not 1")
    ob = ob[0]
    mw = ob.matrix_world.copy()
    ob.parent = None
    ob.matrix_world = mw
    for o in new:
        if o is not ob:
            bpy.data.objects.remove(o)
    me = ob.data
    g = read_head(glb)
    corners = keep_glb_normals(me, g["P"], g["N"])
    co = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    m = np.array(mw)
    co = co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
    hit, near = {}, np.inf  # head vertex -> row: every vertex within 1 micrometre of a row's position (split copies)
    for i, x in enumerate(X):
        dd = np.linalg.norm(co - x, axis=1)
        vs_ = np.nonzero(dd < 1e-6)[0]
        if not len(vs_):
            near = min(near, float(dd.min()))
        for v in vs_.tolist():
            if v in hit and not np.array_equal(rows[hit[v]], rows[i]):
                raise ValueError(f"two weight rows differ at head vertex {v}")
            hit[v] = i
    if near < np.inf:
        raise ValueError(f"a weight row has no head vertex at its position (misses by {near:.3g} m)")
    hit = sorted(hit.items())
    used = sorted({bones[c] for c in np.nonzero(rows.any(0))[0]})
    vg = {b: ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b) for b in used}
    for v, i in hit:
        for g in list(me.vertices[v].groups):
            ob.vertex_groups[g.group].remove([v])
        for c in np.nonzero(rows[i] > 0)[0]:
            vg[bones[c]].add([v], float(rows[i, c]), "REPLACE")
    vs = np.array([v for v, _ in hit], int)
    morphs = {}
    keys = me.shape_keys.key_blocks if me.shape_keys else []
    if len(keys) and len(vs):
        base = np.zeros(len(me.vertices) * 3)
        keys[0].data.foreach_get("co", base)
        base = base.reshape(-1, 3)[vs]
        for kb in list(keys)[1:]:
            k = np.zeros(len(me.vertices) * 3)
            kb.data.foreach_get("co", k)
            d = float(np.linalg.norm((k.reshape(-1, 3)[vs] - base) @ m[:3, :3].T, axis=1).max())
            if d > 0:
                morphs[kb.name] = round(d * 1000, 3)
    # the head's skeleton: the body's armature plus every glb joint it lacks (face joints, sockets), each at its glb
    # rest transform in the body bones' axis convention (joint_frames), parented as in the glb
    jn, jp, jw = glb_joints(glb)
    shared = [k for k, b in enumerate(jn) if b in arm.data.bones]
    amw = np.array(arm.matrix_world)
    frames, spread = joint_frames(amw, [np.array(arm.data.bones[jn[k]].matrix_local) for k in shared], jw[shared], jw)
    if spread > 1e-4:
        raise ValueError(f"the head glb's joints and the body's bones differ in axes (spread {spread:.3g})")
    harm = arm.copy()
    harm.data = arm.data.copy()
    harm.name = harm.data.name = name + "_skeleton"
    bpy.context.scene.collection.objects.link(harm)
    for o in bpy.context.view_layer.objects:
        o.select_set(o is harm)
    bpy.context.view_layer.objects.active = harm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = harm.data.edit_bones
    added = [k for k, b in enumerate(jn) if b not in arm.data.bones]
    for k in added:
        e = eb.new(jn[k])  # head, tail along the frame's y, roll from its z
        f = frames[k]
        e.head, e.tail = f[:3, 3].tolist(), (f[:3, 3] + f[:3, 1]).tolist()
        e.align_roll(f[:3, 2].tolist())
    for k in added:
        if jp[k]:
            eb[jn[k]].parent = eb[jp[k]]
    bpy.ops.object.mode_set(mode="OBJECT")
    hmw = np.array(harm.matrix_world)
    got = np.array([hmw @ np.array(harm.data.bones[b].matrix_local) for b in jn])
    pos = np.linalg.norm(got[:, :3, 3] - (GLTF_TO_BLENDER @ jw)[:, :3, 3], axis=1) * 1000
    want = amw @ frames
    rg = got[:, :3, :3] / np.linalg.norm(got[:, :3, 0], axis=1)[:, None, None]
    rw = want[:, :3, :3] / np.linalg.norm(want[:, :3, 0], axis=1)[:, None, None]
    ang = np.degrees(np.arccos(np.clip((np.einsum("kij,kij->k", rg, rw) - 1) / 2, -1, 1)))
    pos_mm, ang = float(pos[added].max()), float(ang[added].max())  # the shared bones are the body's own
    wrong_parent = [b for b, p in zip(jn, jp) if (harm.data.bones[b].parent.name if harm.data.bones[b].parent else "") != p]
    if pos_mm > 0.01 or ang > JOINT_TOL_DEG or wrong_parent:
        raise ValueError(f"the head skeleton's joints miss the glb's: {pos_mm:.4f} mm, {ang:.4f} deg, parents {wrong_parent}")
    for md in list(ob.modifiers):
        ob.modifiers.remove(md)
    ob.parent = harm
    ob.matrix_parent_inverse = harm.matrix_world.inverted()
    ob.modifiers.new("Armature", "ARMATURE").object = harm
    ob.name = me.name = name
    export_sbfbx(bpy, [ob], harm, path)
    return {"vertices_set": int(len(vs)), "bones": used, "max_influences": int((rows > 0).sum(1).max()) if len(rows) else 0,
            "shape_keys": max(len(keys) - 1, 0), "morphs_in_band_mm": morphs,
            "materials": [x.name for x in me.materials if x], "uv_layers": len(me.uv_layers), "glb_normal_corners": corners,
            "skeleton": {"glb_joints": len(jn), "from_body": len(shared), "added": len(added),
                         "bones": len(harm.data.bones), "joint_max_mm": round(pos_mm, 6), "joint_max_deg": round(ang, 6)}}


def stop(fails, rep):
    for x in fails:
        print("FAIL", x)
    print("NECK", json.dumps(rep))
    sys.exit(1)


def main():
    import bpy

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from bake import export_sbfbx
    from measure import read_glb

    body_fbx, head_glb, head_tex, skin_dir, out = sys.argv[sys.argv.index("--") + 1:][:5]
    out_dir = os.path.dirname(os.path.abspath(out))
    fails, rep = [], {"body": body_fbx, "head": os.path.basename(head_glb), "band_mm": BAND_M * 1000}
    factory = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=body_fbx, automatic_bone_orientation=False,
                             primary_bone_axis="Y", secondary_bone_axis="X")
    for name in factory:
        bpy.data.objects.remove(bpy.data.objects[name])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    body = [o for o in bpy.data.objects if o.type == "MESH"]
    assert len(arm) == 1 and len(body) == 1, (arm, body)
    arm, body = arm[0], body[0]
    me = body.data
    mw = np.array(body.matrix_world)
    head = read_head(head_glb)
    H, Hn, Hw, hwid, hlp = head_ring(head)
    head_slot = [m for m in np.unique(head["mat"][np.isin(hwid[head["T"]], hlp).any(1)])]
    assert len(head_slot) == 1, head_slot
    hts = head["T"][head["mat"] == head_slot[0]]

    def geometry():
        co = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        me.calc_loop_triangles()
        tv = np.zeros(len(me.loop_triangles) * 3, int)
        me.loop_triangles.foreach_get("vertices", tv)
        return co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3], tv.reshape(-1, 3)
    P, T = geometry()
    # the rows under the neck ring get NECK_CUTS new edge loops (band_loops), so the fit can spread the turn
    loops, lwid, LQ = open_loops(P, T)
    lp = min(loops, key=lambda l: np.linalg.norm(LQ[l].mean(0) - H.mean(0)))
    bl = band_loops(P, T, np.nonzero(np.isin(lwid, lp))[0], NECK_CUTS)
    rep["neck_loops"] = {"cuts": list(NECK_CUTS), "vertices": [len(P), len(P) + len(bl[0])],
                         "triangles": [len(T), len(T) - len(bl[5]) + len(bl[2])]}
    add_loops(bpy, me, P, T, mw, bl)
    P, T = geometry()
    rep["neck_loops"]["corners"] = len(me.loops)
    X = P[T[len(T) - len(bl[2]):]]  # the new triangles (at the end): their shape, for "no long thin faces"
    el = np.linalg.norm(X - np.roll(X, -1, 1), axis=2)
    ang = np.degrees(np.arccos(np.clip(np.einsum("ijk,ijk->ij", np.roll(X, 1, 1) - X, np.roll(X, -1, 1) - X)
                                       / (np.roll(el, 1, 1) * el), -1, 1)))
    rep["neck_loops"].update({"min_angle_deg": round(float(ang.min()), 2),
                              "edge_mm": [round(float(el.min()) * 1000, 2), round(float(el.max()) * 1000, 2)],
                              "max_aspect": round(float((el.max(1) / el.min(1)).max()), 2)})
    if len(P) != rep["neck_loops"]["vertices"][1] or len(T) != rep["neck_loops"]["triangles"][1]:
        fails.append(f"the new neck loops did not land: {rep['neck_loops']}")
    nv = len(me.vertices)

    # the head ring's bones and their children sit where the body's do, so both land alike in every pose
    hb = read_glb(head_glb)
    hpos = dict(zip(hb["names"], hb["heads"]))
    ring_bones = sorted({b for x in Hw for b in x})
    check = set(ring_bones) | {hb["names"][k] for k, p in enumerate(hb["parent"])
                               if p >= 0 and hb["names"][p] in ring_bones}
    amw = np.array(arm.matrix_world)
    bone_off = {}
    for b in sorted(check):
        if b not in arm.data.bones:
            if b in ring_bones:
                fails.append(f"head ring bone {b} is not in the body's armature")
            continue
        bh = amw[:3, :3] @ np.array(arm.data.bones[b].head_local) + amw[:3, 3]
        bone_off[b] = float(np.linalg.norm(bh - hpos[b]))
    rep["bones_mm"] = {b: round(v * 1000, 4) for b, v in bone_off.items()}
    if bone_off and max(bone_off.values()) > BONE_TOL_M:
        fails.append(f"head ring bones off the body's by {max(bone_off.values()) * 1000:.3f} mm")

    Hu = across(head["P"], head["T"], hwid, hlp)
    f = fit(P, T, H, Hu, BAND_M, Hf=ring_faces(head["P"], head["T"], hwid, hlp), head=(head["P"], hts))
    ring, w = f["ring_mask"], f["w"]
    fitted = f["new"]
    try:
        fronted, front_h, front_info = front_fair(fitted, T, H, (head["P"], hts))
    except ValueError as e:
        stop([str(e)], rep)
    f["new"], reshape_h = shoulder_reshape(fronted, T, H, (head["P"], hts))
    if (f["dist"][rep["neck_loops"]["vertices"][0]:] >= BAND_M).any():
        fails.append("a new neck loop vertex lies past the shape fade")
    rep["neck_loops"]["head_rows"] = f["head_rows"]
    F = f["frame"]
    rep["ring_vertices"] = {"body": int(len(f["ring_before"])), "head": int(len(H)), "pair": f["pair"] is not None,
                            "pair_snap_deg": f["snap_deg"]}
    rep["gap_before_mm"] = [round(x * 1000, 3) for x in ring_gap(f["ring_before"], H, F)]
    gap = ring_gap(f["new"][ring], H, F)
    rep["gap_after_mm"] = [round(x * 1000, 4) for x in gap]
    if max(gap) > GAP_M:
        fails.append(f"gap after the fit {max(gap) * 1000:.3f} mm")
    rep["ring_move_mm"] = [round(float(f["move_m"].min()) * 1000, 2), round(float(f["move_m"].max()) * 1000, 2)]
    if f["pair"] is not None:  # the body face against the head face on each ring edge
        cr = crease_deg(f["new"], T, head["P"], head["T"], H[f["pair"]])
        # for scale: the head's own edges in its lowest CREASE_REF_M
        own = dihedral_deg(head["P"], head["T"], seg_dist(head["P"], H) < CREASE_REF_M)
        rep["seam_crease_deg"] = {"edges": int(len(cr)), "median": round(float(np.median(cr)), 2),
                                  "p90": round(float(np.percentile(cr, 90)), 2), "max": round(float(cr.max()), 2),
                                  "head_low_neck_p90": round(float(np.percentile(own, 90)), 2)}
        if len(cr) != len(H) or np.percentile(cr, 90) > np.percentile(own, 90):
            fails.append(f"seam crease {rep['seam_crease_deg']}: the ring edges must be as smooth as the head's own")
    moved = (w > 0) | (reshape_h != 0) | (front_h != 0)
    fk = np.abs(front_info[:, 0]) <= FRONT_ARC_DEG[1]
    rep["front_fair"] = {
        "vertices": int((front_h != 0).sum()), "max_mm": round(float(front_h.max()) * 1000, 3),
        "move_past_m": float(front_h[seg_dist(P, by_angle(f["frame"], H)) >= FRONT_M].max()),
        "peak_pitch_deg": round(float(np.degrees(front_info[fk, 1]).max()), 1),
        "turn_first_6mm_deg_per_mm": round(float(np.degrees(front_info[fk, 2]).max()) / 1000, 3),
        "turn_max_deg_per_mm": round(float(np.degrees(front_info[fk, 3]).max()) / 1000, 3)}
    if rep["front_fair"]["move_past_m"] != 0.0:
        fails.append("a vertex past the front fairing moved")
    rep["fade_vertices"] = int((w > 0).sum())
    out_move = float(np.abs(fitted[w == 0] - P[w == 0]).max())
    rep["move_outside_fade_m"] = out_move
    if out_move != 0.0:
        fails.append("a vertex outside the fade moved in the fit")
    d_ring = seg_dist(P, by_angle(F, H))
    past = float(np.abs(f["new"][d_ring >= RESHAPE_M] - P[d_ring >= RESHAPE_M]).max())
    dm = np.linalg.norm(f["new"] - fronted, axis=1)
    k = int(np.argmax(dm))
    rep["shoulder_reshape"] = {
        "vertices": int((dm > 0).sum()), "max_mm": round(float(dm.max()) * 1000, 3),
        "p95_mm": round(float(np.percentile(dm[dm > 0], 95)) * 1000, 3) if (dm > 0).any() else 0.0,
        "max_at_deg": round(float(np.degrees(angles(F, f["new"][k])[0])), 1),
        "max_at_mm": round(float(d_ring[k]) * 1000, 1), "move_past_m": past,
        "total_vs_input_max_mm": round(float(np.linalg.norm(f["new"] - P, axis=1).max()) * 1000, 3)}
    if past != 0.0:
        fails.append("a vertex past the shoulder reshape moved")
    # no overlap: no fade vertex rises over the head ring at its angle
    rk = ring_height(F, H)
    up = ((f["new"][moved] - F[0]) @ F[1]) - np.interp(angles(F, f["new"][moved]), *rk)  # fade and reshape
    rep["fade_over_ring_mm"] = round(float(up.max()) * 1000, 4)
    if up.max() > GAP_M:
        fails.append(f"a fade vertex lies {up.max() * 1000:.2f} mm over the head ring")
    slot = np.zeros(len(me.polygons), int)
    me.polygons.foreach_get("material_index", slot)
    names = [m.name for m in me.materials]
    pv = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", pv)
    poly_of_loop = np.repeat(np.arange(len(me.polygons)), [p.loop_total for p in me.polygons])
    rep["fade_slots"] = sorted({names[s] for s in slot[poly_of_loop[(w > 0)[pv]]]})
    rep["shoulder_reshape"]["slots"] = sorted({names[s] for s in slot[poly_of_loop[(reshape_h != 0)[pv]]]})
    rep["front_fair"]["slots"] = sorted({names[s] for s in slot[poly_of_loop[(front_h != 0)[pv]]]})
    if "MI_SBO_Cover" in rep["front_fair"]["slots"]:
        fails.append("the front fairing reaches the cover slot MI_SBO_Cover")
    if "MI_SBO_Cover" in rep["shoulder_reshape"]["slots"]:
        fails.append("the shoulder reshape reaches the cover slot MI_SBO_Cover")
    if "MI_SBO_Cover" in rep["fade_slots"]:
        fails.append("the neck fade reaches the cover slot MI_SBO_Cover")

    # normals: read before the move (Blender keeps custom normals relative to the faces)
    cn0 = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn0)
    cn0 = cn0.reshape(-1, 3)
    vn0 = np.zeros(nv * 3)
    me.vertex_normals.foreach_get("vector", vn0)
    vn0 = vn0.reshape(-1, 3)
    inv = np.linalg.inv(mw)
    me.vertices.foreach_set("co", (f["new"] @ inv[:3, :3].T + inv[:3, 3]).ravel())
    me.update()
    vn1 = np.zeros(nv * 3)
    me.vertex_normals.foreach_get("vector", vn1)
    vn1 = vn1.reshape(-1, 3)
    R = mw[:3, :3] / np.linalg.norm(mw[:3, 0])  # mesh to world rotation (uniform scale)
    head_n = ring_values(f, H, Hn) @ R  # world to mesh space
    li = np.nonzero(moved[pv])[0]
    own = cn0[li].copy()
    for k, l in enumerate(li):  # the corner's own normal turned with the surface there
        a, b = vn0[pv[l]], vn1[pv[l]]
        v = np.cross(a, b)
        s = np.linalg.norm(v)
        if s < 1e-9:
            continue
        K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]) / s
        t = np.arctan2(s, a @ b)
        own[k] = (np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K) @ own[k]
    cn1 = cn0.copy()
    cn1[li] = blend_rows(own, head_n[pv[li]], w[pv[li]], unit=True)
    off = ~ring[pv[li]]  # the ring corners keep the head's normal: half the body/head turn off the seam's
    # the surface's own normal (welded, angle weighted); on the ring the mean of the body's and the head's one-sided
    geo_v = weld_normals(f["new"], T)
    hgeo = weld_normals(head["P"], hts)[[int(np.argmin(np.linalg.norm(head["P"] - x, axis=1))) for x in H]]
    hside = ring_values(f, H, hgeo)
    geo_v[ring] = geo_v[ring] + hside[ring] / np.linalg.norm(hside[ring], axis=1, keepdims=True)
    geo = geo_v[pv[li]] @ R  # world to mesh space
    geo /= np.linalg.norm(geo, axis=1, keepdims=True)
    cn1[li] = clamp_turn(geo, cn1[li], NORMAL_OFF_MAX_DEG)
    dev = np.degrees(np.arccos(np.clip((geo * cn1[li]).sum(1), -1, 1)))
    rep["normal_off_surface_deg"] = {"fade_max": round(float(dev[off].max()), 3) if off.any() else 0.0,
                                     "ring_max": round(float(dev[~off].max()), 3) if (~off).any() else 0.0,
                                     "clamped": int((dev > NORMAL_OFF_MAX_DEG - 1e-3).sum())}
    if (dev > NORMAL_OFF_MAX_DEG + 1e-3).any():
        fails.append(f"a corner normal lies over {NORMAL_OFF_MAX_DEG} degrees off the surface: "
                     f"{rep['normal_off_surface_deg']}")
    me.normals_split_custom_set(cn1.tolist())
    me.update()
    cn2 = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", cn2)
    cn2 = cn2.reshape(-1, 3)
    far = ~moved[pv]
    rep["normal_error"] = {"fade": float(np.abs(cn2 - cn1).max()), "outside": float(np.abs(cn2[far] - cn0[far]).max())}
    hn_u = head_n[pv] / np.linalg.norm(head_n[pv], axis=1, keepdims=True)
    hr_err = float(np.abs(cn2[ring[pv]] - hn_u[ring[pv]]).max())
    rep["normal_error"]["ring_vs_head"] = hr_err
    if rep["normal_error"]["fade"] > 2e-3 or rep["normal_error"]["outside"] > 2e-3:
        fails.append(f"custom normals were not kept: {rep['normal_error']}")

    # weights: the ring takes the head ring's, the body under it the least bending fill along the surface (skin_fill)
    head_out = sys.argv[sys.argv.index("--head-out") + 1] if "--head-out" in sys.argv else None
    reach = max(HEAD_ROWS_M, HEAD_BAND_M + WEIGHT_MARGIN_M if head_out else 0.0) + 0.01
    near_head = head_rows(head["P"], hts, H, reach)
    head_bones = {str(b) for b, x in zip(head["names"][near_head].ravel(), head["w"][near_head].ravel()) if x > 0}
    for b in sorted(head_bones - set(arm.data.bones.keys())):
        fails.append(f"head bone {b} over the ring is not in the body's armature")
    bones = sorted({g.name for g in body.vertex_groups} | set(ring_bones) | (head_bones & set(arm.data.bones.keys())))
    col = {b: i for i, b in enumerate(bones)}
    own_w = np.zeros((nv, len(bones)))
    for v in me.vertices:
        for g in v.groups:
            own_w[v.index, col[body.vertex_groups[g.group].name]] = g.weight
    head_w = np.zeros((len(H), len(bones)))
    for k, x in enumerate(Hw):
        for b, val in x.items():
            head_w[k, col[b]] = val
    hw_all = np.zeros((len(head["P"]), len(bones)))
    for v in near_head:
        for b, x in zip(head["names"][v], head["w"][v]):
            if x > 0 and str(b) in col:
                hw_all[v, col[str(b)]] += x
    hv = ring_values(f, H, head_w)
    fill = (f["new"], T, own_w, ring, hv[ring])
    hold = None
    sw, gd, wrep = skin_fill(*fill, head=(head["P"], hts, hw_all))
    if "--ref" in sys.argv:  # a reference body: its split between REF_BONES at REF_FROM_M to REF_TO_M under the ring
        k = sys.argv.index("--ref")
        rb = read_head(sys.argv[k + 1])
        rv = np.unique(rb["T"][rb["mat"] == sys.argv[k + 2]])
        if not len(rv):
            stop([f"the reference has no slot {sys.argv[k + 2]}"], rep)
        ref_w = np.zeros((len(rv), len(bones)))
        for i, v in enumerate(rv):
            for b, x in zip(rb["names"][v], rb["w"][v]):
                if x > 0 and str(b) in col:
                    ref_w[i, col[str(b)]] += x
        win = np.nonzero((gd >= REF_FROM_M) & (gd < REF_TO_M) & ~ring)[0]
        rows, has = ref_split(sw[win], f["new"][win], rb["P"][rv], ref_w, [col[b] for b in REF_BONES if b in col],
                              REF_NEAR_M)
        held = np.zeros(nv, bool)
        held[win[has]] = True
        hold = (held, rows[has])
        sw, gd, wrep = skin_fill(*fill, head=(head["P"], hts, hw_all), hold=hold)
        wrep["ref"] = os.path.basename(sys.argv[k + 1])
    # the clavicle shares from a fill over CLAVICLE_BAND_M (a 15 degree shrug bends the band less), the rest to Spine2
    clav = [col[b] for b in CLAVICLE_BONES if b in col]
    if clav:
        wide, gd, _ = skin_fill(*fill, band=CLAVICLE_BAND_M, head=(head["P"], hts, hw_all), hold=hold)
        sw = spread_columns(sw, wide, clav, col["Bip001-Spine2"])
        wrep["clavicle_band_mm"] = CLAVICLE_BAND_M * 1000
    if head_out:  # SBO's own head: the Neck share solved across the ring on the body and the head's lowest rows
        try:
            sw, new_hw, gd, head_d, jrep = head_joint(f["new"], T, sw, ring, (head["P"], hts, hw_all), col)
            up = {b.name: {b.name} | {p.name for p in b.parent_recursive} for b in arm.data.bones}
            group = [0 if up[b] & set(CLAVICLE_BONES) else 2 if "Bip001-Head" in up[b] else int("Bip001-Neck" in up[b])
                     for b in bones]  # the clavicles hang on the Neck and are held when it turns
            piv = [amw[:3, :3] @ np.array(arm.data.bones[b].head_local) + amw[:3, 3]
                   for b in ("Bip001-Neck", "Bip001-Head")]
            sw, new_hw, jrep["ring_match"] = ring_match(
                f["new"], T, sw, ring, (head["P"], hts, new_hw), ring_values(f, H, Hn), group, piv,
                [col["Bip001-Neck"], col["Bip001-Head"]], col["Bip001-Spine2"])
            head_changed = np.abs(new_hw - hw_all).max(1) > 0
        except ValueError as e:
            stop([str(e)], rep)
        hv = ring_values(f, H, new_hw[[int(np.argmin(np.linalg.norm(head["P"] - x, axis=1))) for x in H]])
        wrep["joint"] = jrep
    fv = np.nonzero(gd < max(WEIGHT_BAND_M, CLAVICLE_BAND_M if clav else 0.0, JOINT_BAND_M if head_out else 0.0))[0]
    nw = prune_rows(sw[fv])
    used = sorted({bones[i] for i in np.nonzero(nw.any(0))[0]})
    vg = {b: body.vertex_groups.get(b) or body.vertex_groups.new(name=b) for b in used}
    for r, v in enumerate(fv):
        for g in list(me.vertices[v].groups):
            body.vertex_groups[g.group].remove([int(v)])
        for b, x in zip(bones, nw[r]):
            if x > 0:
                vg[b].add([int(v)], float(x), "REPLACE")
    rw = nw[ring[fv]]
    wrep.update({"bones": used, "ring_vs_head": float(np.abs(rw - hv[ring]).max()),
                 "vertices": int(len(fv)), "max_influences": int((nw > 0).sum(1).max()),
                 "slots": sorted({names[s] for s in slot[poly_of_loop[np.isin(pv, fv)]]})})
    rep["weights"] = wrep
    if wrep["ring_vs_head"] > 1e-6:
        fails.append(f"the ring's weights are not the head ring's: {wrep['ring_vs_head']}")
    if "MI_SBO_Cover" in wrep["slots"]:
        fails.append("the weight band reaches the cover slot MI_SBO_Cover")

    # UV: ring corners that copy the UV of the row under them get a UV height (ring_uv). The new UV faces must not
    # cover texels of another face of their slot or turn over against the faces round them.
    uv0 = np.zeros(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uv0)
    uv0 = uv0.reshape(-1, 2)
    uv1, ch = ring_uv(f["new"], pv, poly_of_loop, uv0, ring)
    rep["ring_uv"] = {"corners": int(len(ch)), "move_px_max": round(float(np.abs(uv1 - uv0).max() * UV_CHECK_PX), 2),
                      "overlap_texels": 0, "turned_faces": 0}
    if len(ch):
        tl = np.zeros(len(me.loop_triangles) * 3, int)
        me.loop_triangles.foreach_get("loops", tl)
        tl = tl.reshape(-1, 3)
        ts = np.zeros(len(me.loop_triangles), int)
        me.loop_triangles.foreach_get("material_index", ts)
        e1, e2 = uv1[tl[:, 1]] - uv1[tl[:, 0]], uv1[tl[:, 2]] - uv1[tl[:, 0]]
        area = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        rt = np.isin(tl, ch).any(1)
        for s in np.unique(ts[rt]):
            a = rt & (ts == s)
            lo, hi = uv1[tl[a]].min((0, 1)), uv1[tl[a]].max((0, 1))
            o = ~rt & (ts == s) & (uv1[tl].max(1) >= lo).all(1) & (uv1[tl].min(1) <= hi).all(1)
            ta = uv1[tl[a]]
            c = ta.mean(1, keepdims=True)  # pulled in by 0.01 texel: a texel centre on a shared edge is no overlap
            rad = np.maximum(np.linalg.norm(c - ta, axis=2, keepdims=True), 1e-12)
            ta = ta + (c - ta) * np.minimum(1, 0.01 / UV_CHECK_PX / rad)
            ya, xa, _ = raster(ta, np.zeros((a.sum(), 3, 1)), UV_CHECK_PX, UV_CHECK_PX)
            yb, xb, _ = raster(uv1[tl[o]], np.zeros((o.sum(), 3, 1)), UV_CHECK_PX, UV_CHECK_PX)
            rep["ring_uv"]["overlap_texels"] += len(np.intersect1d(ya * UV_CHECK_PX + xa, yb * UV_CHECK_PX + xb))
            side = np.sign(np.median(area[o])) if o.any() else 1.0
            rep["ring_uv"]["turned_faces"] += int((area[a] * side <= 0).sum())
        if rep["ring_uv"]["overlap_texels"] or rep["ring_uv"]["turned_faces"]:
            fails.append(f"the ring's new UVs overlap or turn over: {rep['ring_uv']}")
        me.uv_layers[0].data.foreach_set("uv", uv1.ravel())
        me.update()

    if fails:
        stop(fails, rep)

    # colour (and with --orss the ORSS map): per sector gain from the body's band under the ring to the head's over it
    rng = np.random.default_rng(1)

    def load(path):
        img = bpy.data.images.load(path)
        a = np.zeros(img.size[0] * img.size[1] * 4, np.float32)
        img.pixels.foreach_get(a)
        return img, a.reshape(img.size[1], img.size[0], 4)
    ht = head["T"][head["mat"] == head_slot[0]]
    huv = head["UV"].copy()
    huv[:, 1] = 1 - huv[:, 1]  # glTF v down, Blender rows bottom up
    uvl = np.zeros(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uvl)
    uvl = uvl.reshape(-1, 2)
    tri_loops = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", tri_loops)
    tri_loops = tri_loops.reshape(-1, 3)
    tri_slot = np.zeros(len(me.loop_triangles), int)
    me.loop_triangles.foreach_get("material_index", tri_slot)
    base = names.index("MI_Basebody_V02_F2")
    bt = tri_slot == base
    wc = np.where(np.isfinite(f["dist"]), 1 - smoothstep((f["dist"] - COLOUR_HOLD_M) / (COLOUR_FADE_M - COLOUR_HOLD_M)), 0)
    os.makedirs(os.path.join(out_dir, "tex"), exist_ok=True)
    layers = [("colour", head_tex, {s: os.path.join(skin_dir, SKIN_MAPS[m]) for s, m in enumerate(names) if m in SKIN_MAPS})]
    if "--orss" in sys.argv:
        k = sys.argv.index("--orss")
        layers.append(("orss", sys.argv[k + 1], {base: sys.argv[k + 2]}))
    if "--normal" in sys.argv:
        k = sys.argv.index("--normal")
        layers.append(("normal", sys.argv[k + 1], {base: sys.argv[k + 2]}))
    rep["colour"] = {"hold_mm": COLOUR_HOLD_M * 1000, "fade_mm": COLOUR_FADE_M * 1000, "detail_mm": DETAIL_M * 1000}
    for _, _, body_maps in layers:  # never write over a source map (a re-run would stack the gain)
        for src in body_maps.values():
            dst = os.path.join(out_dir, "tex", os.path.basename(src))
            if os.path.normcase(os.path.abspath(src)) == os.path.normcase(os.path.abspath(dst)):
                fails.append(f"the source map {src} is the output map")
    if fails:
        stop(fails, rep)
    radius = float(np.linalg.norm((H - F[0]) - ((H - F[0]) @ F[1])[:, None] * F[1], axis=1).mean())
    hsel = ht[seg_dist(head["P"][ht].mean(1), H) < DETAIL_M + 0.003]
    hframe = np.repeat(np.concatenate(tri_frames(head["P"][hsel], huv[hsel])[:2], 1)[:, None], 3, 1)
    for layer, head_map, body_maps in layers:
        _, htex = load(head_map)
        bimg, btex = load(body_maps[base])
        normal = layer == "normal"  # tangent space normal map: no gain, the detail is mirrored as a vector
        C = LAYER_CHANNELS[layer]
        # the head's own texels near the ring, by angle and height over it: the body's top takes them mirrored
        hy, hx, hv = raster(huv[hsel], np.concatenate([head["P"][hsel], hframe], 2), htex.shape[1], htex.shape[0])
        hp = hv[:, :3]
        hval = htex[hy, hx, :C]
        if normal:
            hval = normal_detail(hval, hv[:, 3:6], hv[:, 6:9])
            fac = np.ones((len(P), C))
            lr = rep["colour"][layer] = {"maps": {}}
            try:  # before the detail lift, which would double the jump
                btex, lr["midline"] = level_midline(btex, uvl[tri_loops[bt]], f["new"][T[bt]])
            except ValueError as e:
                stop([str(e)], rep)
        else:
            th_h, c_h = sample_band(head["P"], ht, huv[ht], htex, F, H, 0.0, SAMPLE_M, rng, ch=C)
            th_b, c_b = sample_band(f["new"], T[bt], uvl[tri_loops[bt]], btex, F, H, -SAMPLE_M, 0.0, rng, ch=C)
            gain = sector_gain(th_h, c_h, th_b, c_b)
            fac = 1 + wc[:, None] * (interp_angle(sector_angles(), gain, angles(F, f["new"])) - 1)
            lr = rep["colour"][layer] = {"head_mean": (c_h.mean(0) * 255).round(1).tolist(),
                                         "body_mean": (c_b.mean(0) * 255).round(1).tolist(),
                                         "gain_min": gain.min(0).round(4).tolist(),
                                         "gain_max": gain.max(0).round(4).tolist(), "maps": {}}
        G = mirror_grid(angles(F, hp), seg_dist(hp, H), hval, radius, DETAIL_CELL_M, DETAIL_M)
        lr["mirror_cells_empty"] = round(float(np.isnan(G[..., 0]).mean()), 4)
        for s, mname in enumerate(names):
            hit = (tri_slot == s) & (wc[T] > 0).any(1)
            if not hit.any():
                continue
            if s not in body_maps:
                if mname in SKIN_MAPS:
                    fails.append(f"the {layer} fade reaches slot {mname}, no {layer} map is given for it")
                continue
            img, a = (bimg, btex) if s == base else load(body_maps[s])
            Hh, Ww = a.shape[:2]
            bframe = np.repeat(np.concatenate(tri_frames(f["new"][T[hit]], uvl[tri_loops[hit]])[:2], 1)[:, None], 3, 1)
            ys, xs, vals = raster(uvl[tri_loops[hit]], np.concatenate([fac[T[hit]], f["new"][T[hit]], bframe], 2), Ww, Hh)
            x0, x1 = max(xs.min() - DILATE_PX, 0), min(xs.max() + DILATE_PX + 1, Ww)
            y0, y1 = max(ys.min() - DILATE_PX, 0), min(ys.max() + DILATE_PX + 1, Hh)
            patch = a[y0:y1, x0:x1, :C].copy()
            X, fr = vals[:, C:C + 3], vals[:, C + 3:]
            v = np.clip(patch[ys - y0, xs - x0] * vals[:, :C], 0, 1)
            d = seg_dist(X, H)
            m = 1 - smoothstep((d - DETAIL_HOLD_M) / (DETAIL_M - DETAIL_HOLD_M))
            k = np.nonzero(m > 0)[0]
            mir = mirror_read(G, angles(F, X[k]), d[k])
            ok = ~np.isnan(mir[:, 0])
            k, mir = k[ok], mir[ok]
            own = v.copy()  # the band with the gain, before the mirror
            if normal:  # the mirrored world detail in this texel's tangent frame, blended in tangent x and y
                xy = decode_normal(v[k])[:, :2]
                xy += m[k, None] * (np.c_[(mir * fr[k, :3]).sum(1), (mir * fr[k, 3:6]).sum(1)] - xy)
                v[k] = encode_normal(xy)
            else:
                v[k] += m[k, None] * (mir - v[k])
            # texels of this slot's triangles in the patch (the dilation does not spread into them)
            uvt = uvl[tri_loops[tri_slot == s]]
            box = ((uvt[..., 0].max(1) * Ww >= x0) & (uvt[..., 0].min(1) * Ww <= x1) &
                   (uvt[..., 1].max(1) * Hh >= y0) & (uvt[..., 1].min(1) * Hh <= y1))
            cy, cx, _ = raster(uvt[box], np.zeros((box.sum(), 3, 1)), Ww, Hh)
            used = np.zeros(patch.shape[:2], bool)
            inb = (cy >= y0) & (cy < y1) & (cx >= x0) & (cx < x1)
            used[cy[inb] - y0, cx[inb] - x0] = True
            if s == base:  # the body's own skin detail lifted to the mirrored head detail's strength (normals in x, y)
                tu, tx = uvl[tri_loops[hit]], f["new"][T[hit]]
                a3 = np.linalg.norm(np.cross(tx[:, 1] - tx[:, 0], tx[:, 2] - tx[:, 0]), axis=1)
                auv = np.abs(np.cross(tu[:, 1] - tu[:, 0], tu[:, 2] - tu[:, 0])) * Ww * Hh
                texel = float(np.sqrt(np.median(a3[auv > 0] / auv[auv > 0])))
                r = max(1, int(round(DETAIL_LP_M / 2 / texel)))
                m_got = np.zeros_like(m)  # a texel the mirror read nothing for is all the body's own
                m_got[k] = m[k]
                try:
                    v, dg, info = lift_band(patch, own, v, m_got, d, used, ys - y0, xs - x0, r, normal)
                except ValueError as e:
                    stop([f"the {layer} detail lift: {e}"], rep)
                lr["detail_lift"] = {"gain": dg.round(3).tolist(), **info, "texel_mm": round(texel * 1000, 3),
                                     "box_texels": 2 * r + 1}
            patch[ys - y0, xs - x0] = v
            done = np.zeros(patch.shape[:2], bool)
            done[ys - y0, xs - x0] = True
            # texels no triangle of this slot covers take the new colour of a band texel next to them
            dilate(patch, done, used, DILATE_PX)
            a[y0:y1, x0:x1, :C] = patch
            if s == base and not normal:  # the band under the ring again, from the changed map: against the head
                th_a, c_a = sample_band(f["new"], T[bt], uvl[tri_loops[bt]], a, F, H, -SAMPLE_M, 0.0, rng, ch=C)
                hm = sector_means(th_h, c_h)
                lr["sector_diff_255"] = {"before": round(float(np.abs(sector_means(th_b, c_b) - hm).max() * 255), 2),
                                         "after": round(float(np.abs(sector_means(th_a, c_a) - hm).max() * 255), 2)}
            dst = os.path.join(out_dir, "tex", os.path.basename(body_maps[s]))
            img.pixels.foreach_set(a.ravel())
            img.filepath_raw = dst + ".partial.png"
            img.file_format = "PNG"
            img.save()
            os.replace(dst + ".partial.png", dst)
            lr["maps"][os.path.basename(dst)] = {"slot": mname, "texels": int(len(ys)), "mirrored_texels": int(len(k)),
                                                 "uv_box_px": [int(xs.min()), int(Hh - 1 - ys.max()), int(xs.max()),
                                                               int(Hh - 1 - ys.min())]}
    if fails:
        stop(fails, rep)

    stem = os.path.splitext(out)[0]
    if head_out:  # SBO's own head (never the game's asset name), next to the body build
        hstem = os.path.splitext(head_out)[0]
        os.makedirs(os.path.dirname(os.path.abspath(head_out)), exist_ok=True)
        hk = np.nonzero(head_changed)[0]
        hrep = {"glb": os.path.basename(head_glb), "band_mm": HEAD_BAND_M * 1000,
                "changed_max_mm": round(float(head_d[hk].max()) * 1000, 3) if len(hk) else 0.0}
        try:
            hrep.update(write_head(bpy, head_glb, arm, head["P"][hk], new_hw[hk], bones, os.path.basename(hstem),
                                   hstem + ".partial.fbx"))
        except ValueError as e:
            stop([str(e)], rep)
        if hrep["changed_max_mm"] >= HEAD_BAND_M * 1000 or hrep["max_influences"] > MAX_INFLUENCES:
            stop([f"the head change passes its band or its influences: {hrep}"], rep)
        rep["head"] = hrep
    export_sbfbx(bpy, [body], arm, stem + ".partial.fbx")
    with open(stem + ".partial.json", "w") as fh:
        json.dump(rep, fh, indent=1)
    if head_out:
        with open(hstem + ".partial.json", "w") as fh:
            json.dump(rep["head"], fh, indent=1)
        os.replace(hstem + ".partial.fbx", head_out)
        os.replace(hstem + ".partial.json", hstem + ".json")
    os.replace(stem + ".partial.fbx", out)
    os.replace(stem + ".partial.json", stem + ".json")
    print("NECK", json.dumps(rep))


if __name__ == "__main__":
    main()
