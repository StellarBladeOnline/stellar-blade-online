-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/path.lua and shots.lua: a point, the soft start and end, the turn over 180 degrees the short way
-- both ways, the field of view, a cut, the end. Then the table: each shot but 2, in the order of its times, one that
-- goes on where the shot before it ended.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Path=require('online.arrival.movie.path')
local Shots=require('online.arrival.movie.shots')
local function near(a,b,why) assert(math.abs(a-b)<1e-6,(why or '')..' '..tostring(a)..' is not '..tostring(b)) end
local function point(t,x,yaw,fov) return {t=t,at={X=x,Y=-x,Z=5},pitch=x/10,yaw=yaw,fov=fov,light=fov/40} end
local two={point(0,0,170,60),point(4,100,-170,80)}
local at,rot,fov,over=Path.at(two,0)
near(at.X,0); near(at.Y,0); near(at.Z,5); near(rot.Pitch,0); near(rot.Yaw,170); near(fov,60); assert(not over)
at,rot,fov=Path.at(two,2)
near(at.X,50,'half way'); near(at.Y,-50); near(rot.Pitch,5); near(fov,70)
near(select(5,Path.at(two,2)),1.75,'the light goes along')
near(rot.Yaw,180,'over 180, not back over 0')
assert(Path.at(two,0.4).X<100*0.1 and Path.at(two,3.6).X>100*0.9,'a soft start and a soft end')
at,rot,fov,over=Path.at(two,4)
near(at.X,100); near(rot.Yaw%360,190); near(fov,80); assert(over,'the end')
assert(Path.at(two,99).X==100 and select(4,Path.at(two,99)),'held past the end')
assert(Path.at(two,-1).X==0,'before the start')
near(select(2,Path.at({point(0,0,-170,60),point(1,0,170,60)},0.5)).Yaw,-180,'the other way round')
-- a cut: two points at one time
local cut={point(0,0,0,60),point(1,10,0,60),point(1,500,90,75),point(2,500,90,75)}
assert(math.abs(Path.at(cut,0.999999).X-10)<1e-3,'before it'); assert(Path.at(cut,1).X==500 and select(3,Path.at(cut,1))==75,'after it')
assert(not select(4,Path.at(cut,1.5)) and select(4,Path.at(cut,2)))
-- the shots
for n=1,13 do
    local s=Shots.LIST[n]
    assert((s~=nil)==(Shots.LEFT_OUT[n]==nil),'shot '..n..' is there or left out')
    if s then
        assert(#s>=2 and s[1].t==0,'shot '..n)
        for i=2,#s do assert(s[i].t>=s[i-1].t and s[i].fov>=40 and s[i].fov<=90 and s[i].light>=0
            and s[i].light<=2,'shot '..n..', point '..i) end
    end
end
local last,first=Shots.LIST[9][2],Shots.LIST[10][1]
assert(last.at.X==first.at.X and last.at.Y==first.at.Y and last.at.Z==first.at.Z and last.yaw==first.yaw
    and last.pitch==first.pitch and last.fov==first.fov and last.light==first.light,'shot 10 goes on where shot 9 ends')
print('arrival_path_test ok')
