-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/shots.lua: the cuts of the arrival's movie for movie/path.lua, their colours and the people they
-- show. cm and degrees on SBO Xion's map. The field of view is horizontal. Filmed in the game on 22 December 2026.
local Fall=require('online.arrival.pods.fall')
local Shots={}

-- The looks: FPostProcessSettings fields by name, read in Ghidra (build 26123051) in that struct's list of 393
-- properties at 0x14663f450, each with its bOverride_ twin: ColorSaturation 0x146643300, ColorContrast 0x146643330,
-- ColorGainShadows 0x146643480, ColorGainHighlights 0x146640ae8 (each a vector of four), SceneFringeIntensity
-- 0x1466409d0, VignetteIntensity 0x1466413a8, GrainIntensity 0x1466414a8, BloomIntensity 0x146640ac0. path.lua adds
-- AutoExposureBias 0x146641630, DepthOfFieldFstop 0x146640fa0, DepthOfFieldSensorWidth 0x146641a60 and
-- DepthOfFieldFocalDistance 0x146641a88.
local function look(saturation,contrast,shadows,highlights,fringe,vignette,grain,bloom)
    local function v(x) return type(x)=='table' and {X=x[1],Y=x[2],Z=x[3],W=1} or {X=x,Y=x,Z=x,W=1} end
    return {ColorSaturation=v(saturation),ColorContrast=v(contrast),ColorGainShadows=v(shadows),
        ColorGainHighlights=v(highlights),SceneFringeIntensity=fringe,VignetteIntensity=vignette,GrainIntensity=grain,
        BloomIntensity=bloom}
end
Shots.LOOKS={
    neon=look(1.6,1.22,{0.7,1.05,1.75},{1.2,0.98,0.95},2.5,0.8,0.35,1.6),
    cold=look(0.45,1.35,{0.7,0.95,1.4},{0.95,1,1.08},1.5,0.9,0.5,1.2),
    mono=look(0,1.6,1,1.1,0,1.1,0.9,1.4),
    hot=look(1.2,1.35,{1.3,0.8,0.8},{1.25,0.95,0.7},5,1,0.6,2),
    magenta=look(1.5,1.25,{1.6,0.6,2},{0.95,1.1,1.05},4,0.9,0.4,1.8),
}

-- The people: the head bone's place and where the face looks, measured in the game on 22 December 2026. eye: cm from
-- the bone up to the eyes. Someone who moves is one changed line here.
Shots.HEADS={
    kasim={-4369,2802,282,facing=-48,eye=5},
    adam={-12934,19211,150,facing=-69,eye=6},
    aria={-12222,18498,148,facing=165,eye=3.5},
    lily={-13382,13117,267,facing=129,eye=6},
    nova={-12487,18965,143,facing=-157,eye=6},
    kaya={-8181.8,-2108.1,49.6,facing=90,eye=5},
}
-- The point far cm before a face and off degrees around it, up cm over the eyes, that looks at them. They are sharp.
function Shots.face(name,far,off,up,fov,light,roll)
    local h=Shots.HEADS[name]
    local w=math.rad(h.facing)
    local a=w+math.rad(off)
    return {h[1]+7*math.cos(w)+far*math.cos(a),h[2]+7*math.sin(w)+far*math.sin(a),h[3]+h.eye+up,
        math.deg(math.atan(-up,far)),(h.facing+off)%360-180,fov,light,roll or 0,focus=far-6}
end
local F=Shots.face
local function V(x,y,z,pitch,yaw,fov,light,roll) return {x,y,z,pitch,yaw,fov,light or 1.5,roll or 0} end
local function S(ahead,right,up,...) -- Over Earth.
    local p=Fall.over(ahead,right,up)
    return V(p.X,p.Y,p.Z,...)
end
local function L(far,side,up,...) -- Beside the pods' line down to the road.
    local p=Fall.beside(far,side,up)
    return V(p.X,p.Y,p.Z,...)
end
-- Each cut: its second, its two points, its look, its shake (from 0.5 on a hard one), its punch (the part by which the
-- field of view is wider at first) and its kick (stops of light at first). Never more than three kicks in one second,
-- for players whom flashing light harms: so 46.25, 46.5 and 46.75 have none.
local LIST={
    -- Earth, the pods before it.
    {0,S(-30,0,6,-20,240,60,1.6),S(0,0,4,-23,243,55,1.6),'cold',0.05},
    {4,S(2,-9,0,-20,262,58,2.4,-10),S(8,-7,1,-28,268,50,2.4,6),'cold',0.1},
    -- Xion, its places and its people.
    {7,V(-16000,16000,20000,-60,-45,50,2),V(-15000,15000,16000,-62,-20,50,2,14),'neon',0.15,0.03},
    {10,V(-8000,1200,5200,-26,-84,60,2),V(-8000,-600,4200,-24,-78,55,2),'neon',0.2,0.03,rack=true},
    {12,V(-8110,-1240,40,16,-97,62,2,-7),V(-8080,-1420,70,17,-94,55,2,4),'neon',0.3,0.05},
    {14,F('lily',118,24,-14,46,1.3,-3),F('lily',92,14,-10,42,1.3,2),'neon',0.15,0.05},
    {16,V(-12150,14250,240,9,-118,60,2),V(-11850,13850,300,9,-108,55,2),'neon',0.2,0.03,rack=true},
    {18,V(-6575,1545,495,12,-121,50,2.4,8),V(-6480,1420,520,11,-116,46,2.4,-2),'neon',0.3,0.05},
    {19.5,F('kasim',150,-40,-14,48,1.2),F('kasim',122,-22,-10,44,1.2),'cold',0.2,0.05},
    {21,V(-10300,9400,2100,-10,-62,62,2),V(-9700,8300,2700,-16,-58,58,2),'neon',0.2,0.03,rack=true},
    {22.5,F('aria',118,-36,-14,48,0.9,4),F('aria',94,-22,-10,44,0.9,-2),'neon',0.15,0.05},
    {24,V(-15700,16900,300,16,62,70,2.2,-6),V(-15350,17350,420,16,70,64,2.2,3),'neon',0.3,0.04},
    {26,F('kaya',116,24,-10,46,1,3),F('kaya',90,10,-6,42,1,-2),'magenta',0.15,0.05},
    {28,V(-12690,18640,30,14,124,62,2.2,-5),V(-12780,18820,40,14,120,58,2.2,3),'neon',0.2,0.04,rack=true},
    {30,F('adam',112,-30,-8,46,1),F('adam',88,-10,-6,42,1),'cold',0.25,0.05},
    {31.5,V(-12800,18770,0,18,22,62,1.6,8),V(-12720,18830,20,14,16,56,1.6,-2),'neon',0.25,0.05},
    {33,F('nova',134,24,-16,50,1.2,-6),F('nova',104,8,-10,46,1.2,2),'magenta',0.2,0.06},
    {34.5,V(-12100,14100,230,14,-108,38,2.2),V(-11900,13900,260,13,-100,34,2.2),'neon',0.25,0.04},
    {36,V(-3500,7500,9500,-38,-160,62,2,-10),V(-6500,9500,7500,-36,-135,56,2,6),'neon',0.3,0.04,rack=true},
    {38,V(-13500,13350,420,-3,-48,85,1.8),V(-10300,9500,520,2,-48,95,1.8),'neon',0.6,0.05},
    -- Faster and closer up to the title.
    {40,F('lily',62,8,-2,36,1.4),F('lily',52,6,-2,34,1.4),'mono',0.3,0.12,1},
    {41,V(-6590,1560,505,13,-121,32,2.6,-10),V(-6560,1530,515,13,-121,27,2.6,-6),'magenta',0.4,0.12,1},
    {42,F('aria',60,-12,-2,36,0.9),F('aria',50,-8,-2,34,0.9),'mono',0.4,0.12,1},
    {43,V(-15350,17400,330,10,66,32,2.4,8),V(-15300,17480,340,10,66,28,2.4,4),'hot',0.5,0.12,1},
    {44,F('nova',92,10,-8,44,0.8),F('nova',80,8,-8,42,0.8),'magenta',0.6,0.15,1.2},
    {44.5,F('kasim',92,-10,-4,42,1.2,-8),F('kasim',82,-8,-4,40,1.2,-6),'hot',0.6,0.15,1.2},
    {45,F('kaya',76,8,-6,42,1),F('kaya',66,6,-6,40,1),'mono',0.7,0.15,1.2},
    {45.5,F('adam',80,-14,-2,42,1),F('adam',72,-12,-2,40,1),'cold',0.7,0.15,1.2},
    {46,V(-8110,-1240,40,17,-97,36,2.2,10),V(-8104,-1260,42,17,-97,32,2.2,8),'magenta',0.9,0.2,1.5},
    {46.25,F('aria',28,-6,2,26,0.9,6),F('aria',26,-6,2,25,0.9,6),'hot',0.9,0.2},
    {46.5,V(-6540,1500,515,13,-119,26,2.8,-12),V(-6535,1495,515,13,-119,24,2.8,-12),'mono',0.9,0.2},
    {46.75,F('nova',110,6,-12,46,0.8,-8),F('nova',100,6,-12,43,0.8,-8),'hot',1.1,0.2},
    -- The title over Earth, then the pods dive.
    {47,S(-10,0,5,-19,240,70,1.5),S(6,0,6,-25,240,62,1.5),'hot',0.5,0.25,3},
    {51,S(0,-7,3,-22,262,72,1.3,-14),S(3,-7,2,-26,266,64,1.3,10),'hot',2.2,0.2,3},
    {52.2,S(0,0,2,-62,240,95,0.9,-25),S(0,0,2,-74,240,125,2.2,40),'hot',3.2,0.2,1.5},
    -- Down the crack in the rock, then the four hits on the gate road. It starts past the yellow container there.
    {53.3,L(204,-5,6,-41,171,84,1.8,-10),L(112,-5,6,-37,173,74,1.8,8),'hot',1.4,0.15,3},
    {54.9,V(-17720,17094,618,8,141,66,1.8),V(-17900,17250,600,2,144,60,1.8),'hot',0.6,0.1,1},
    -- EVE at her landing, from the front (black until movie.lua's LIFT). Then behind her right side: the gate bridge and
    -- the city before her.
    {57,V(-17850,17213,590,2,144,56),V(-17950,17287,610,2,144,62)},
    {63,V(-18536,17914,740,-6,-44,75,1),V(-18536,17914,740,-6,-44,75,1)},
}
local ENDS=65.4

-- A cut of the city that is 1.5 s or longer jumps for its last second (its last half second when it is shorter than
-- 2 s): closer, and tilted to the other side.
-- hits: when a pod hits the road and how hard that shakes the camera. The own pod, the nearest, the most.
Shots.CUTS={ends=ENDS,hits={}}
for _,p in ipairs(Fall.PODS) do Shots.CUTS.hits[#Shots.CUTS.hits+1]={p.hit,p.opens and 7 or 2.5} end
local function add(t,from,to,c,shake,punch,kick,rack)
    Shots.CUTS[#Shots.CUTS+1]={t=t,from=from,to=to,look=Shots.LOOKS[c[4]],shake=shake,punch=punch,kick=kick,rack=rack}
end
for i,c in ipairs(LIST) do
    local t,a,b=c[1],c[2],c[3]
    local long=(LIST[i+1] and LIST[i+1][1] or ENDS)-t
    if t<10 or t>=40 or long<1.5 then add(t,a,b,c,c[5],c[6],c[7],c.rack)
    else
        local first=long-(long>=2 and 1 or 0.5)
        local mid,from,to={},{},{}
        for k=1,8 do mid[k]=a[k]+(b[k]-a[k])*first/long end
        mid.focus=a.focus and a.focus+(b.focus-a.focus)*first/long
        for k=1,8 do from[k],to[k]=mid[k],b[k] end
        local closer=a.focus and 0.68 or 0.55
        from[6],to[6],from[8],to[8]=mid[6]*closer,b[6]*closer*0.94,-(mid[8]+4),-(b[8]+2)
        from.focus,to.focus=mid.focus,b.focus
        add(t,a,mid,c,c[5],c[6],c[7],c.rack)
        add(t+first,from,to,c,c[5]+0.1,0.08,0.4)
    end
end
return Shots
