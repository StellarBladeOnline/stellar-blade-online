-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/residents/post.lua: the raid captain's command post by the Tetrapod in SBO Xion, as the parts of cast.lua's
-- 'raid desk' (Schizo picked mockup A, 23 December 2026). A yellow steel frame spans it and Lieutenant Aria's bay to
-- its left (fight/classes/trainer/ground/ground.lua). All of it is SB's own meshes. The places, sizes and lights were
-- set in the running game that day (build 26123051).
local Post={}
local function named(path) return path..'.'..path:match('[^/]+$') end
-- A place's own axes: x to the right along it, y toward the one who looks at it, z up from its floor, turn on its yaw.
local FRAME={X=-12170,Y=18790,Z=-12,yaw=105}
local DESK={X=-12270,Y=19030,Z=-12,yaw=112}
local TABLE={X=-12430,Y=18828,Z=-12,yaw=112}
local function put(o,x,y,z)
    local r=math.rad(o.yaw)
    local c,s=math.cos(r),math.sin(r)
    return {X=o.X+c*x-s*y,Y=o.Y+s*x+c*y,Z=o.Z+z}
end
-- One of SB's props. e: scale (a number, or one for each axis; 1 if none), solid: EVE cannot walk through it.
local function prop(o,mesh,x,y,z,turn,e)
    e=e or {}
    local s=e.scale or 1
    if type(s)=='number' then s={X=s,Y=s,Z=s} end
    return {mesh=named('/Game/Art/BG/Actor/'..mesh..'_SM'),at=put(o,x,y,z),yaw=o.yaw+(turn or 0),scale=s,solid=e.solid}
end
local function light(o,x,y,z,cd,reach,color) return {light={at=put(o,x,y,z),cd=cd,reach=reach,color=color}} end
local BEHEMOTH='/Game/Art/Character/Monster/CH_M_NA_46/'
-- The console, the actor's root.
Post.ROOT=prop(DESK,'Deco/Controller/001_A',0,0,0,-90,{solid=true})
-- mesh: an object path. at: world cm. yaw: degrees. skinned with clip and look: a hologram (look on every slot).
-- light alone: a point light without a mesh.
Post.PARTS={
    prop(FRAME,'Deco/Crane/005_A',-80,0,-128,0,{scale={X=1.1,Y=1.06,Z=1.28},solid=true}),
    prop(DESK,'Deco/Controller/001_C',0,0,0,-90,{solid=true}),
    light(DESK,0,110,270,30,500,{R=0.45,G=0.7,B=1,A=1}),
    {light={at={X=-12520,Y=18880,Z=300},cd=70,reach=650,color={R=0.75,G=0.88,B=1,A=1}}}, -- over Nova and the table
    -- the table with what the raid is after
    prop(TABLE,'Deco/Pallet/001_B',0,0,0,0,{scale=1.2,solid=true}),
    prop(TABLE,'AltesLab/Actor/Deco/TestTube/006_B',0,0,64,0,{scale=0.2}),
    light(TABLE,0,0,120,4,250,{R=0.1,G=0.85,B=0.95,A=1}),
    {skinned=true,mesh=named(BEHEMOTH..'CH_M_NA_46'),clip=named(BEHEMOTH..'Animation/M_Behemoth_BattleIdle01'),
        look=named('/Game/Art/Character/Monster/CH_M_NA_53/Materials/HologramMat/MI_Holograms_03'),
        at=put(TABLE,0,0,104),yaw=TABLE.yaw-60,scale={X=0.14,Y=0.14,Z=0.14}},
    -- on and behind the console: field phone, computer, radio, servers, old monitors, pole
    prop(DESK,'Deco/Furniture_003/062_A',60,20,85),
    prop(DESK,'Deco/Furniture_003/090_A',-60,-75,216,-90),
    prop(DESK,'Deco/Furniture_003/053_A',20,-80,216),
    prop(DESK,'AltesLab/Actor/Deco/Equipment/004_B',-60,-150,0,90),
    prop(DESK,'Interaction/ControlMachine/001_A',90,-170,0),
    prop(DESK,'Interaction/ControlMachine/002_B',-215,-150,0,0,{scale=1.2}),
    prop(DESK,'Interaction/Camp/001_U',-120,-190,0),
    -- beside it: cases, cable drum, folding chair, crate with two shells, a covered load, generator
    prop(DESK,'Deco/Equipment/058_A',-215,-60,0,-90),
    prop(DESK,'Deco/Equipment/058_B',-215,-60,61,-85,{scale=0.6}),
    prop(DESK,'Interaction/Camp/001_N',-260,60,0,20),
    prop(DESK,'Deco/Furniture_003/092_A',-190,120,0,200),
    prop(DESK,'Deco/Box/028_A',250,120,0,-80,{scale=0.8,solid=true}),
    prop(DESK,'Deco/Equipment/022_A',150,130,56,-14,{scale=0.9}),
    prop(DESK,'Deco/Box/020_A',260,-60,0,20,{scale=0.62}),
    prop(DESK,'Interaction/Generator/001_B',30,-300,0,0,{scale=0.6}),
    -- on the frame: posters, lamps, string lights, tarps, antennas
    prop(DESK,'Deco/Poster/003_A',-178,-10,395,0,{scale=0.9}),
    prop(DESK,'Deco/Poster/004_A',175,-60,395,0,{scale=0.9}),
    prop(FRAME,'Deco/Lamp/020_A',-230,-60,320,0,{scale=1.4}),
    prop(FRAME,'Deco/Lamp/020_A',250,-60,320,0,{scale=1.4}),
    prop(FRAME,'Deco/Wire/031_A',-250,215,300,0,{scale=1.6}),
    prop(FRAME,'Deco/Wire/031_B',0,215,300,0,{scale=1.6}),
    prop(FRAME,'Deco/Wire/031_A',260,215,300,0,{scale=1.6}),
    prop(FRAME,'Deco/Tarp/001_Ab',-250,-20,398,90),
    prop(FRAME,'Deco/Tarp/001_Ad',230,10,398,90),
    prop(FRAME,'Deco/Antenna/002_A',330,-150,385,0,{scale=0.5}),
    prop(FRAME,'Deco/Antenna/003_A',-330,-120,470,120,{scale=0.42}),
}
return Post
