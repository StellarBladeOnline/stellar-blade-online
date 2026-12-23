-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/path.lua and shots.lua: a cut's way at one speed, the next cut, a held end, the punch, the kick,
-- the beat, the shake, the way from a stand to a stand, the three kinds of focus. Then the film: its cuts, the jumps for a cut's last second, the faces,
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
-- the beat, only with a look: at each hit of the music in the list, harder from 26 on
local film={{t=0,from=point(0,0,60),to=point(0,0,60),look=L},ends=60,beats={10,12,27,40.5}}
local function fringe(t) local _,_,w,p=Path.at(film,t) return p.SceneFringeIntensity,w end
assert(fringe(8)==2 and fringe(10)==6 and fringe(11)==2 and fringe(12)==6 and fringe(27)==7 and fringe(39.5)<2.1
    and fringe(40.5)==7 and fringe(10.6)==2)
near(select(2,fringe(10)),58.8); assert(fringe(10.4)==2 and fringe(10.38)>2.1,'the beat ends as filmed')
film.beats=nil; assert(fringe(10)==2,'no list, no beat'); film.beats={10}
-- ease: from a stand to a stand, the middle as at one speed
local eased={{t=0,from=point(0,0,60),to=point(100,0,60),ease=true},ends=4}
near(Path.at(eased,2).X,50); assert(Path.at(eased,0.4).X<4 and Path.at(eased,3.6).X>96); near(Path.at(eased,4).X,100)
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
local face={{t=0,from=point(0,0,60,90),to=point(0,0,60,70),look=L},ends=2}
post=select(4,Path.at(face,1)); assert(post.DepthOfFieldFocalDistance==80 and post.DepthOfFieldFstop==2.4)
assert(post.DepthOfFieldSensorWidth==36); face[1].from.focus=43; assert(select(4,Path.at(face,1)).DepthOfFieldFstop==5)
film[1].rack=true
local function focus(t) local p=select(4,Path.at(film,t)) return p.DepthOfFieldFocalDistance,p.DepthOfFieldFstop end
near(focus(0),60); near(select(2,focus(0)),1.2); assert(focus(0.3)>60 and focus(0.5)>focus(0.3))
assert(focus(0.6)==0 and select(2,focus(0.6))==22); film[1].rack=nil; assert(focus(0)==0)

-- the film
local CUTS=Shots.CUTS
assert(#CUTS==42 and CUTS[1].t==0 and CUTS.ends==76.5)
local LOOKED={}
for i,c in ipairs(CUTS) do
    local to=CUTS[i+1] and CUTS[i+1].t or CUTS.ends
    assert(to>c.t,'cut '..i)
    LOOKED[c.look or 'none']=true
    assert((c.look==nil)==(c.t>=56),'cut '..i..': a look until EVE is there')
    for _,p in ipairs({c.from,c.to}) do
        for k=1,8 do assert(type(p[k])=='number' and p[k]==p[k],'cut '..i..', number '..k) end
        assert(p[6]>=15 and p[6]<=125 and p[7]>=(c.t<56 and 0.6 or 0) and p[7]<=2.8,'cut '..i)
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
-- the last light is the game's own long before the movie lets go of it: nothing is left to flip
for t=74.5,76.5,0.1 do assert(select(4,Path.at(CUTS,t)).AutoExposureBias==0) end
local was=select(4,Path.at(CUTS,71)).AutoExposureBias; assert(was==1)
for t=71.05,74.5,0.05 do
    local now=select(4,Path.at(CUTS,t)).AutoExposureBias
    assert(now<=was and was-now<0.03,'a slow way there'); was=now
end
-- Lily has her own colours in each of her shots
local lily=0
for _,c in ipairs(CUTS) do if c.look==Shots.LOOKS.lily then lily=lily+1 assert(c.look.SceneFringeIntensity==0) end end
assert(lily==6)
-- a jump: the last second of a cut closer and tilted to the other side, from where the camera is
local function find(t) for i,c in ipairs(CUTS) do if c.t==t then return c,CUTS[i+1] end end end
local a,b=find(21)
assert(b.t==22 and a.look==b.look and a.rack and not b.rack and b.kick==0.4 and b.from[1]==a.to[1] and b.from[2]==a.to[2])
near(b.from[6],a.to[6]*0.55); near(b.to[6],58*0.55*0.94); near(b.from[8],-(a.to[8]+4)); near(a.to[2],9400-1100*2/3)
a,b=find(16.05); assert(math.abs(b.t-17.07)<1e-6 and b.kick==0.4)
for _,t in ipairs({0,4,7,19.5,36.06,54.81}) do a,b=find(t) assert(b.kick~=0.4,'no jump in the cut of '..t) end
-- the cuts are on hits of the music, from its beat on
for _,c in ipairs(CUTS) do
    local on=c.t<14 or c.t>56
    for _,t in ipairs(CUTS.beats) do on=on or math.abs(c.t-t)<0.01 end
    on=on or c.t>41 and math.abs((c.t-41.06)*4%1)<0.01 -- Or half way between two.
    if c.t>=36 and c.t~=39.45 and c.t~=47 then assert(on,'cut at '..c.t) end
end
for i=2,#CUTS.beats do assert(CUTS.beats[i]>CUTS.beats[i-1]) end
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
-- someone who has turned: the camera is before the face as it looks now
local turned=Shots.face('lily',50,0,0,40,1,0,Shots.TO_SKY)
assert(turned[1]>Shots.HEADS.lily[1]+50); near(turned[5],Shots.TO_SKY-180)
-- pictures of the film of 23 December 2026 as it was seen in the game: second, place, turn, field of view, light
for _,s in ipairs({
    {2.5,6000562.5,974.3,7150475.0,-21.821,241.814,0.000,56.88,1.600},
    {8,-15666.7,15666.7,18666.7,-60.683,-36.612,4.667,50.00,2.000},
    {15,-13552.8,13263.9,252.3,5.014,-38.395,0.000,47.22,1.354},
    {17.5,-11934.7,13962.9,283.1,8.695,-110.492,-3.140,30.30,2.002},
    {20.5,-4329.3,2605.7,208.7,21.731,101.921,0.000,48.00,1.200},
    {23.3,-12304.7,18548.0,145.5,2.916,-28.310,0.000,42.00,0.900},
    {33.3,-10974.0,9853.0,60.0,25.162,19.468,0.000,63.87,1.000},
    {37.8,-13520.4,13135.8,245.5,27.398,13.478,0.000,59.78,0.936},
    {40,-13343.3,13130.0,280.0,-5.024,-159.378,0.000,28.98,1.700},
    {42.7,-8028.0,1284.0,5186.0,23.379,56.467,-5.160,69.47,1.000},
    {46.7,-13349.5,13124.4,279.0,-4.233,-166.421,-6.000,25.60,1.700},
    {48,6000303.0,524.7,7150524.6,-20.898,240.815,-0.143,68.03,1.500},
    {51.7,5999297.8,183.7,7150236.0,-25.490,266.286,0.882,66.54,1.300},
    {53,6000000.0,0.0,7150200.0,-69.609,237.294,24.794,117.56,1.878},
    {54,-7532.0,16254.8,10646.6,-37.931,170.903,-0.286,77.58,1.800},
    {54.6,-12092.1,18559.6,111.5,20.636,186.640,-0.923,93.01,1.602},
    {55.5,-17820.2,17180.8,608.0,5.392,142.107,0.100,63.61,1.800},
    {66,-18014.8,17336.8,621.0,-0.218,144.000,0.000,51.48,1.230},
    {72,-18579.3,17955.7,760.0,-6.802,-44.000,0.000,72.59,0.802},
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
assert(jolt(54.7)==0 and jolt(55.06)>1 and jolt(55.56)>1)
local own=CUTS.hits[1]; assert(own[1]==56.03 and own[2]>2*CUTS.hits[2][2],'the own pod, on the last frame before the black')
print('arrival_path_test ok')
