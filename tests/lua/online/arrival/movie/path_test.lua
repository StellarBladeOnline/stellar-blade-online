-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/path.lua and shots.lua: a cut's way at one speed, the next cut, a held end, the punch, the kick,
-- the beat, the shake, the three kinds of focus. Then the film: its cuts, the jumps for a cut's last second, the faces,
-- a few pictures as they were filmed and never more than three kicks of light in one second.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Path=require('online.arrival.movie.path')
local Shots=require('online.arrival.movie.shots')
local function near(a,b,why,by)
    assert(math.abs(a-b)<(by or 1e-6),(why or '')..' '..tostring(a)..' is not '..tostring(b))
end
local function point(x,yaw,fov,focus) return {x,-x,5,x/10,yaw,fov,fov/40,0,focus=focus} end
local L={ColorSaturation={X=1,Y=2,Z=3,W=1},SceneFringeIntensity=2}

local two={{t=0,from=point(0,10,60),to=point(100,30,80)},{t=4,from=point(900,0,50),to=point(900,0,50)},ends=6}
local at,rot,fov,post=Path.at(two,1)
near(at.X,25,'one speed'); near(at.Y,-25); near(at.Z,5); near(rot.Pitch,2.5); near(rot.Yaw,15); near(rot.Roll,0)
near(fov,65); near(post.AutoExposureBias,1.625)
assert(next(post,next(post))==nil,'no look: the light alone')
assert(Path.at(two,-1).X==0 and Path.at(two,4).X==900 and Path.at(two,99).X==900,'before, the next cut, past the end')
near(Path.at(two,4,true).X,100,'held: the end of the cut before'); near(Path.at(two,0,true).X,0)
near(Path.at(two,3.999999).X,100,'open until it',1e-3)

-- the blow at a cut: a wider view and more light, both gone after a while
local cut={{t=2,from=point(0,0,60),to=point(0,0,60),punch=0.1,kick=2},ends=9}
at,rot,fov,post=Path.at(cut,2); near(fov,66); near(post.AutoExposureBias,3.5)
at,rot,fov,post=Path.at(cut,2.1); assert(fov<66 and fov>60 and post.AutoExposureBias<3.5 and post.AutoExposureBias>1.5)
at,rot,fov,post=Path.at(cut,2.6); near(fov,60*(1+0.1*math.exp(-5.4)),'no jump of the view as it dies away')
at,rot,fov,post=Path.at(cut,3); assert(fov==60 and post.AutoExposureBias==1.5,'gone, so nothing is written any more')
-- the beat, only with a look: every 2 s from 10 on, every second from 26 on, every half from 40 on
local film={{t=0,from=point(0,0,60),to=point(0,0,60),look=L},ends=60}
local function fringe(t) local _,_,w,p=Path.at(film,t) return p.SceneFringeIntensity,w end
assert(fringe(8)==2 and fringe(10)==6 and fringe(11)==2 and fringe(12)==6 and fringe(27)==9 and fringe(39.5)<2.1
    and fringe(40.5)==9 and fringe(10.6)==2)
near(select(2,fringe(10)),58.8); assert(fringe(10.4)==2 and fringe(10.38)>2.1,'the beat ends as filmed')
-- a hand holds the camera, a hard shake from 0.5 on
local function moved(shake,t)
    local _,r=Path.at({{t=0,from=point(0,0,60),to=point(0,0,60),shake=shake},ends=60},t)
    return math.max(math.abs(r.Pitch),math.abs(r.Yaw)),math.abs(r.Roll)
end
local soft,rough,tilt=0,0,0
for t=0,5,0.01 do
    assert(moved(0,t)==0 and select(2,moved(0.3,t))==0)
    soft,rough,tilt=math.max(soft,(moved(0.3,t))),math.max(rough,(moved(2,t))),math.max(tilt,select(2,moved(2,t)))
end
assert(soft>0.2 and soft<=0.6 and rough>1.5 and tilt>1)
-- the focus: on a face, pulled from near to far, everything sharp
local face={{t=0,from=point(0,0,60,60),to=point(0,0,60,40),look=L},ends=2}
post=select(4,Path.at(face,1)); assert(post.DepthOfFieldFocalDistance==50 and post.DepthOfFieldFstop==1.6)
assert(post.DepthOfFieldSensorWidth==36); face[1].from.focus=43; assert(select(4,Path.at(face,1)).DepthOfFieldFstop==5)
film[1].rack=true
local function focus(t) local p=select(4,Path.at(film,t)) return p.DepthOfFieldFocalDistance,p.DepthOfFieldFstop end
near(focus(0),60); near(select(2,focus(0)),1.2); assert(focus(0.3)>60 and focus(0.5)>focus(0.3))
assert(focus(0.6)==0 and select(2,focus(0.6))==22); film[1].rack=nil; assert(focus(0)==0)

-- the film
local CUTS=Shots.CUTS
assert(#CUTS==56 and CUTS[1].t==0 and CUTS.ends==65.4)
local LOOKED={}
for i,c in ipairs(CUTS) do
    local to=CUTS[i+1] and CUTS[i+1].t or CUTS.ends
    assert(to>c.t,'cut '..i)
    LOOKED[c.look or 'none']=true
    assert((c.look==nil)==(c.t>=57),'cut '..i..': a look until EVE is there')
    for _,p in ipairs({c.from,c.to}) do
        for k=1,8 do assert(type(p[k])=='number' and p[k]==p[k],'cut '..i..', number '..k) end
        assert(p[6]>=15 and p[6]<=125 and p[7]>=0.8 and p[7]<=2.8,'cut '..i)
    end
    assert(math.abs(c.to[5]-c.from[5])<90 and (c.from.focus==nil)==(c.to.focus==nil),'cut '..i..' turns the short way')
end
for name,l in pairs(Shots.LOOKS) do assert(LOOKED[l],name..' is used') end
-- never more than three kicks of light in one second
for _,c in ipairs(CUTS) do
    local n=0
    for _,d in ipairs(CUTS) do if (d.kick or 0)>0 and d.t>=c.t and d.t<=c.t+1 then n=n+1 end end
    assert(n<=3,n..' kicks of light in the second after '..c.t)
end
-- a jump: the last second of a cut closer and tilted to the other side, from where the camera is
local function find(t) for i,c in ipairs(CUTS) do if c.t==t then return c,CUTS[i+1] end end end
local a,b=find(10)
assert(b.t==11 and a.look==b.look and a.rack and not b.rack and b.kick==0.4 and b.from[1]==a.to[1] and b.from[2]==a.to[2])
near(b.from[6],a.to[6]*0.55); near(b.to[6],55*0.55*0.94); near(b.from[8],-(a.to[8]+4)); near(a.to[2],300)
a,b=find(19.5); assert(b.t==20.5); near(b.from[6],a.to[6]*0.68); near(b.from.focus,a.to.focus)
for _,t in ipairs({0,4,7,40,54.9}) do a,b=find(t) assert(b.kick~=0.4,'no jump in the cut of '..t) end
-- a face: far cm before it, up over the eyes, looked at
for name,h in pairs(Shots.HEADS) do
    local p=Shots.face(name,50,20,3,40,1)
    local w=math.rad(h.facing)
    local eye={h[1]+7*math.cos(w),h[2]+7*math.sin(w),h[3]+h.eye}
    near(math.sqrt((p[1]-eye[1])^2+(p[2]-eye[2])^2),50,name); near(p[3]-eye[3],3); assert(p.focus==44)
    local yaw=math.rad(p[5])
    near(p[1]+50*math.cos(yaw),eye[1],name); near(p[2]+50*math.sin(yaw),eye[2]); near(p[4],math.deg(math.atan(-3,50)))
    assert(p[5]>=-180 and p[5]<180)
end
-- pictures of the film of 22 December 2026, reckoned by its prototype, those of people and of the
-- hits as they are since the day after: second, place, turn, field of view, light
for _,s in ipairs({
    {2.5,6000562.5,974.3,7150475.0,-21.821,241.814,0.000,56.88,1.600},
    {8,-15666.7,15666.7,18666.7,-60.691,-36.585,4.667,50.00,2.000},
    {15.3,-13471.0,13177.2,261.6,6.287,-33.192,-3.650,29.15,1.311},
    {20.7,-4329.9,2675.1,276.2,4.994,106.296,-3.200,30.14,1.236},
    {34,-12583.3,18893.9,137.0,5.494,36.520,-3.333,34.07,1.600},
    {40.25,-13429.6,13163.3,271.0,1.908,-43.591,0.000,35.87,1.450},
    {44.6,-4316.1,2720.8,283.0,2.809,122.406,-7.698,43.78,1.561},
    {48,6000300.0,519.6,7150525.0,-20.920,240.815,-0.143,66.64,1.500},
    {51.7,5999306.3,198.4,7150241.7,-25.263,266.060,-0.478,67.14,1.301},
    {53,6000000.0,0.0,7150200.0,-69.313,237.294,23.186,114.50,1.846},
    {54,-6531.5,16167.2,11489.3,-38.481,170.858,-2.531,78.05,1.801},
    {55.5,-17771.4,17138.6,612.9,7.375,140.749,0.168,64.92,1.800},
}) do
    at,rot,fov,post=Path.at(CUTS,s[1])
    near(at.X,s[2],'at '..s[1],0.5); near(at.Y,s[3],nil,0.5); near(at.Z,s[4],nil,0.5); near(rot.Pitch,s[5],nil,0.01)
    near(rot.Yaw,s[6],nil,0.01); near(rot.Roll,s[7],nil,0.01); near(fov,s[8],nil,0.25); near(post.AutoExposureBias,s[9],nil,0.05)
end
-- the hits of the pods shake the camera at once, the own one the most, then less and less
assert(#CUTS.hits==4)
local quiet={ends=CUTS.ends}
for i,c in ipairs(CUTS) do quiet[i]=c end
local function jolt(t) -- The most it moves the view within 0.3 s.
    local most=0
    for d=0,0.3,0.01 do
        local _,a=Path.at(CUTS,t+d); local _,b=Path.at(quiet,t+d)
        most=math.max(most,math.abs(a.Pitch-b.Pitch),math.abs(a.Yaw-b.Yaw))
    end
    return most
end
assert(jolt(54.8)==0 and jolt(55.2)>1 and jolt(56)>2*jolt(55.2) and jolt(56.58)<jolt(56)/3,jolt(56.58))
print('arrival_path_test ok')
