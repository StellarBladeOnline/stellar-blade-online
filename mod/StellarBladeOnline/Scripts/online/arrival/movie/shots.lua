-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/shots.lua: the cuts of the arrival's movie for movie/path.lua, their colours and the people they
-- show. cm and degrees on SBO Xion's map. The field of view is horizontal. Filmed in the game on 22 and 23 December 2026.
-- Captain Nova is not in it yet: a masked stand-in holds her place in the city until her own look is made.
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
    dusk=look(0.95,1.3,{0.6,0.85,1.3},{1.15,0.95,0.8},1.2,0.9,0.5,2.2),
    mono=look(0,1.6,1,1.1,0,1.1,0.9,1.4),
    -- Lily's own colours: a harder one took them away (MotherSphere, 23 December 2026).
    lily=look(1.12,1.12,{0.95,1,1.08},{1.06,1,0.96},0,0.5,0.15,1),
    hot=look(1.2,1.35,{1.3,0.8,0.8},{1.25,0.95,0.7},3.5,1,0.6,2),
    magenta=look(1.5,1.25,{1.6,0.6,2},{0.95,1.1,1.05},4,0.9,0.4,1.8),
}

-- The people: the head bone's place and where the face looks, measured in the game on 22 December 2026. eye: cm from
-- the bone up to the eyes. Someone who moves is one changed line here.
Shots.HEADS={
    kasim={-4369,2802,282,facing=-48,eye=5},
    adam={-12934,19211,150,facing=-69,eye=6},
    aria={-12222,18498,148,facing=165,eye=3.5},
    lily={-13382,13117,267,facing=129,eye=6},
    kaya={-8181.8,-2108.1,49.6,facing=90,eye=5},
}
-- The point far cm before a face and off degrees around it, up cm over the eyes, that looks at them. They are sharp.
-- turned: where the face looks once acts.lua has turned the person. lift: cm that the eyes are higher as the head is up,
-- they are more than twice as much farther back.
function Shots.face(name,far,off,up,fov,light,roll,turned,lift)
    local h=Shots.HEADS[name]
    local facing=turned or h.facing
    local w=math.rad(facing)
    local a=w+math.rad(off)
    return {h[1]+7*math.cos(w)+far*math.cos(a),h[2]+7*math.sin(w)+far*math.sin(a),h[3]+h.eye+up+(lift or 0),
        math.deg(math.atan(-up,far)),(facing+off)%360-180,fov,light,roll or 0,focus=far-6+2.25*(lift or 0)}
end
local F=Shots.face
local function V(x,y,z,pitch,yaw,fov,light,roll) return {x,y,z,pitch,yaw,fov,light or 1.5,roll or 0} end
-- From a place to the point far cm up the pods' line, then turned by yaw and pitch.
local function A(x,y,z,far,fov,light,roll,yaw,pitch)
    local p=Fall.line(far)
    local dx,dy,dz=p.X-x,p.Y-y,p.Z-z
    return V(x,y,z,math.deg(math.atan(dz,math.sqrt(dx*dx+dy*dy)))+(pitch or 0),math.deg(math.atan(dy,dx))+(yaw or 0),
        fov,light,roll)
end
-- Behind a person who looks along yaw: back and side cm from the head (side: to the right), up over the eyes. The same
-- place is used for both ends, pitch and yaw or the pods (far) say where the camera looks.
local function behind(name,yaw,back,side,up)
    local h,w=Shots.HEADS[name],math.rad(yaw)
    return h[1]-back*math.cos(w)-side*math.sin(w),h[2]-back*math.sin(w)+side*math.cos(w),h[3]+h.eye+up
end
local function B(name,yaw,back,side,up,pitch,...)
    local x,y,z=behind(name,yaw,back,side,up)
    return V(x,y,z,pitch,yaw,...)
end
local function BA(name,yaw,back,side,up,...) -- The same, up to the pods.
    local x,y,z=behind(name,yaw,back,side,up)
    return A(x,y,z,...)
end
local function S(ahead,right,up,...) -- Over Earth.
    local p=Fall.over(ahead,right,up)
    return V(p.X,p.Y,p.Z,...)
end
local function L(far,side,up,...) -- Beside the pods' line down to the road.
    local p=Fall.beside(far,side,up)
    return V(p.X,p.Y,p.Z,...)
end
-- Lily turns to the sky the pods come from (acts.lua): the yaw from her to their line.
Shots.TO_SKY=8
local SKY=Shots.TO_SKY
-- The hits of the music (arrival_v8a.wav of 23 December 2026), measured on the wave. The cuts are on them. From 41.06
-- on it has 120 beats a minute.
local BEATS={14.05,16.05,18.07,20.06,22.07,24.07,25.07,26.07,27.07,28.07,29.07,30.08,30.8,33.05,34.05,36.06,37.06,37.56,
    38.05}
for i=0,28 do BEATS[#BEATS+1]=41.06+0.5*i end -- To 55.06.
-- Each cut: its second, its two points, its look, its shake (from 0.5 on a hard one), its punch (the part by which the
-- field of view is wider at first) and its kick (stops of light at first). Never more than three kicks in one second,
-- for players whom flashing light harms. ease: the camera starts and ends at a stand. jump: see below.
-- The film follows the music: calm and slow until its beat comes (14), the city lives (to 32), its first hole (32) and
-- its silence (35) in which Lily sees the lights in the sky, the second silence (39.5) on her eyes, then
-- quicker from hit to hit until the title (47), the fall, and black on the hardest hit of all (56.05).
local LIST={
    -- Earth, the pods before it.
    {0,S(-30,0,6,-20,240,60,1.6),S(0,0,4,-23,243,55,1.6),'cold',0.05},
    {4,S(2,-9,0,-20,262,58,2.4,-10),S(8,-7,1,-28,268,50,2.4,6),'cold',0.1},
    -- Xion from high above, down into it.
    {7,V(-16000,16000,20000,-60,-45,50,2),V(-15000,15000,16000,-62,-20,50,2,14),'neon',0.1,0.03},
    {10,V(-8000,1200,5200,-26,-84,60,2),V(-8000,-600,4200,-24,-78,55,2),'neon',0.1,0.03,rack=true},
    {12,V(-8110,-1240,40,16,-97,62,2,-7),V(-8080,-1420,70,17,-94,55,2,4),'neon',0.2,0.05},
    -- Its people: Lily, a sign, low from below, round her, over the counter, round him.
    -- Lily close by, slowly nearer: what is behind her stays as blurred as it is all along.
    {14.05,F('lily',165,20,-4,38,1.35),F('lily',145,12,-4,38,1.35),'lily',0.05},
    {16.05,V(-12150,14250,240,9,-118,60,2),V(-11850,13850,300,9,-108,55,2),'neon',0.2,0.03,jump=true},
    {18.07,V(-6575,1545,495,12,-121,50,2.4,8),V(-6480,1420,520,11,-116,46,2.4,-2),'neon',0.3,0.05},
    {19.5,F('kasim',250,-42,-95,52,1.2,-4),F('kasim',170,-24,-70,46,1.2,2),'cold',0.2,0.05},
    {21,V(-10300,9400,2100,-10,-62,62,2),V(-9700,8300,2700,-16,-58,58,2),'neon',0.2,0.03,rack=true,jump=true},
    {22.5,F('aria',135,-58,-4,42,0.9),F('aria',115,30,-8,42,0.9),'neon',0.1,0.05},
    {24.07,V(-15700,16900,300,16,62,70,2.2,-6),V(-15350,17350,420,16,70,64,2.2,3),'neon',0.3,0.04},
    {26.07,F('kaya',230,26,14,54,1,3),F('kaya',95,10,-4,44,1,-2),'neon',0.15,0.05,ease=true},
    {28.07,V(-12690,18640,30,14,124,62,2.2,-5),V(-12780,18820,40,14,120,58,2.2,3),'neon',0.2,0.04,rack=true},
    {30.08,F('adam',130,-44,-4,44,1),F('adam',98,-18,-2,44,1),'cold',0.2,0.05},
    -- The beat stops. A light over the city.
    {32,V(-10974,9853,60,4,18,66,1.2),A(-10974,9853,60,30000,62,0.8,0,0,-4),'dusk',0.05,ease=true},
    -- Silence: Lily's smile goes, she looks up, the camera goes up with her look.
    {34.6,F('lily',78,-18,4,38,1.5),F('lily',62,-12,8,36,1.5),'lily',0.08},
    {36.06,B('lily',SKY,150,42,-14,2,62,1.3),BA('lily',SKY,120,34,-40,25000,58,0.6,0,7,2),'lily',0.1,0.04,ease=true},
    {39.45,F('lily',36,14,3,30,1.7,0,SKY,4),F('lily',30,10,3,27,1.7,0,SKY,4),'lily',0.05},
    -- From hit to hit: one after the other looks up, the lights come nearer.
    {41.06,F('aria',95,-16,22,44,0.9,-3),F('aria',82,-12,20,42,0.9,-3),'neon',0.25,0.06,0.5},
    {41.56,A(-8110,-1240,40,25000,64,1,-6),A(-8110,-1240,40,24000,58,1,-4),'dusk',0.35,0.08},
    {42.06,F('kaya',112,14,8,46,1,4),F('kaya',98,12,6,44,1,4),'neon',0.35,0.08,0.5},
    {42.56,A(-8000,1200,5200,24000,70,1,-6,-8,-10),A(-8100,1500,5150,23000,64,1,-3,-4,-7),'dusk',0.4,0.08},
    {43.06,F('adam',105,-46,16,44,1),F('adam',92,-40,14,42,1),'cold',0.4,0.08,0.5},
    {43.56,B('lily',SKY,560,60,-90,8,50,1.2,4),BA('lily',SKY,520,40,-90,20500,64,0.7,-2,5,-5),'lily',0.45,0.1,ease=true},
    {44.56,F('aria',40,-8,4,32,0.9,6,nil,2.5),F('aria',36,-6,4,30,0.9,6,nil,2.5),'hot',0.5,0.12,0.8},
    {45.06,A(-10974,9853,60,18500,48,0.9,10),A(-10974,9853,60,17800,38,0.9,5),'dusk',0.6,0.12},
    {45.56,F('kaya',66,8,2,38,1,-6),F('kaya',60,6,2,36,1,-6),'magenta',0.6,0.15,0.8},
    {46.06,A(-12222,18440,150,17500,60,0.7,-12,8,-6),A(-12222,18440,150,16500,50,0.7,-6,6,-6),'dusk',0.7,0.15},
    {46.31,F('adam',100,-42,10,42,1,8),F('adam',90,-38,10,40,1,8),'mono',0.8,0.15,0.8},
    {46.56,F('lily',27,6,2,25,1.7,-6,SKY,4),F('lily',25,6,2,23,1.7,-6,SKY,4),'lily',0.3,0.2},
    -- The title over Earth, then the pods dive.
    {47,S(-10,0,5,-19,240,70,1.5),S(6,0,6,-25,240,62,1.5),'hot',0.5,0.25,3},
    {51.06,S(0,-7,3,-22,262,72,1.3,-14),S(3,-7,2,-26,266,64,1.3,10),'hot',2.2,0.2,3},
    {52.06,S(0,0,2,-62,240,95,0.9,-25),S(0,0,2,-74,240,125,2.2,40),'hot',3.2,0.2,1.5},
    -- Down the crack in the rock, over the heads of the people, then the hits on the gate road, each nearer.
    {53.31,L(204,-5,6,-41,171,84,1.8,-10),L(146,-5,6,-38.5,172,77,1.8,1),'hot',1.4,0.15,3},
    {54.06,B('aria',186,150,-52,-40,26,100,1.6,5),B('aria',186,130,-46,-40,19,92,1.6,-3),'hot',1,0.12,1},
    {54.81,V(-17720,17094,618,8,141,66,1.8),V(-17900,17250,600,2,144,60,1.8),'hot',0.6,0.1,1},
    -- EVE comes out of the smoke of her pod (limp.lua), from the front (black until movie.lua's LIFT). Then behind her
    -- right side: the gate bridge and the city before her, own: with the game's own light, which her own camera has too
    -- (movie.lua's GIVE). The engine drops the light of our camera in the last frame of the blend, so any other flips
    -- the picture. The game's own is no fixed number: it was -1 at night and about -0.4 by day at this place (measured
    -- on pictures of 23 December 2026).
    {56.05,V(-17830,17200,590,2,144,50,1.6),V(-17975,17309,632,-1,144,52,1.1),ease=true},
    {71,V(-18485,17890,765,-7,-44,72,1),V(-18431,17838,740,-6,-44,75,0),ease=true,own=true},
    {74.5,V(-18431,17838,740,-6,-44,75,0),V(-18431,17838,740,-6,-44,75,0),own=true},
}
local ENDS=76.5

-- A cut with jump= jumps for its last second: closer, and tilted to the other side.
-- hits: when a pod hits the road and how hard that shakes the camera. The own pod, the nearest, the most.
Shots.CUTS={ends=ENDS,hits={},beats=BEATS}
for _,p in ipairs(Fall.PODS) do Shots.CUTS.hits[#Shots.CUTS.hits+1]={p.hit,p.opens and 7 or 2.5} end
local function add(t,from,to,c,shake,punch,kick,rack)
    Shots.CUTS[#Shots.CUTS+1]={t=t,from=from,to=to,look=Shots.LOOKS[c[4]],shake=shake,punch=punch,kick=kick,rack=rack,
        ease=c.ease,own=c.own}
end
for i,c in ipairs(LIST) do
    local t,a,b=c[1],c[2],c[3]
    if not c.jump then add(t,a,b,c,c[5],c[6],c[7],c.rack)
    else
        local long=LIST[i+1][1]-t
        local first=long>=2 and long-1 or long-0.5
        local mid,from,to={},{},{}
        for k=1,8 do mid[k]=a[k]+(b[k]-a[k])*first/long end
        for k=1,8 do from[k],to[k]=mid[k],b[k] end
        from[6],to[6],from[8],to[8]=mid[6]*0.55,b[6]*0.55*0.94,-(mid[8]+4),-(b[8]+2)
        add(t,a,mid,c,c[5],c[6],c[7],c.rack)
        add(t+first,from,to,c,c[5]+0.1,0.08,0.4)
    end
end
return Shots
