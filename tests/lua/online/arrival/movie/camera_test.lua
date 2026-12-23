-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/camera.lua with a fake engine: the view is taken only from EVE or our own camera, moved each
-- frame along the path, held at its end; a second shot uses the same camera; the fields of each cut's look written on
-- change only and off again after it; a start in the middle and a held picture; stop gives the view back, then the
-- camera goes; a cutscene's view, a map change and a missing controller; a camera a Lua reload left in the middle; a failure.
-- Then through main.lua: sbo arrival shot, its screen, the map change and sbo off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Camera=require('online.arrival.movie.camera')
local function point(x,fov) return {x,0,0,0,0,fov,fov/40,0} end
local L={ColorSaturation={X=1,Y=2,Z=3,W=1},SceneFringeIntensity=2}
local A,B={{t=0,from=point(0,60),to=point(100,80)},ends=4},{{t=0,from=point(900,50),to=point(900,50)},ends=1}
local C={{t=0,from=point(0,60),to=point(100,60),look=L},{t=4,from=point(500,60),to=point(500,60)},ends=6}
local f
local function fake(stored)
    f=f and stored and {stored=f.stored,view=f.view,made=f.made} or {made={},view='eve'}
    f.t,f.logs,f.blends,f.removed,f.swept,f.writes=100,{},{},{},{},{}
    local eve={GetWorld=function() return 'world' end}
    local pc={}
    function pc:GetViewTarget() return f.view=='eve' and eve or f.view end
    function pc:SetViewTargetWithBlend(to,blend) f.view=to==eve and 'eve' or to; f.blends[#f.blends+1]=blend end
    local function find(a,path)
        for _,c in ipairs(f.made) do if c.actor==a and c.path==path and not c.dead then return a end end
    end
    f.cam=Camera.new({now=function() return f.t end,log=function(m) f.logs[#f.logs+1]=m end,
        player={her=function() return not f.gone and eve or nil end,
            controller=function() return not f.gone and pc or nil end},
        unreal={valid=function(x) return x end,address=function(x) return tostring(x) end},
        actors={spawn=function(world,at,rot,look)
                assert(world=='world' and look.camera and at and rot)
                if f.fails then error('no camera',0) end
                local c={actor={},path='Cam '..#f.made+1,puts=0}
                local fields={ColorSaturation={}} -- Each write is told.
                c.post=setmetatable({},{__index=fields,
                    __newindex=function(_,k,v) f.writes[#f.writes+1]=k fields[k]=v end})
                c.mesh={PostProcessSettings=c.post,SetFieldOfView=function(_,v) c.fov=v end,
                    K2_SetWorldLocationAndRotation=function(_,p,r,sweep,_,teleport)
                        assert(r.Roll==0 and sweep==false and teleport==true)
                        if f.fails then error('no move',0) end
                        c.x,c.puts=p.X,c.puts+1
                    end}
                f.made[#f.made+1]=c
                return c
            end,
            same=find,
            remove=function(c) assert(find(c.actor,c.path)); c.dead=true; f.removed[#f.removed+1]=c.path end,
            sweep=function(path,what) assert(what=='camera'); f.swept[#f.swept+1]=path; return true end},
        store={load=function() return f.stored end,save=function(p) f.stored=p end,clear=function() f.stored=nil end}})
end

fake()
f.cam.tick(); f.cam.frame(); f.cam.stop()
assert(not f.cam.is_on() and #f.made==0 and #f.blends==0,'nothing plays: nothing touched')
-- taken from EVE as a cut, moved each frame, held at the end
assert(f.cam.play(A) and f.cam.is_on())
local c=f.made[1]
local function light()
    local look=c.mesh.PostProcessSettings
    return look.bOverride_AutoExposureBias and look.AutoExposureBias
end
assert(f.view==c.actor and f.blends[1]==0 and c.x==0 and c.fov==60 and f.stored=='Cam 1','on the first point')
f.t=f.t+2; f.cam.frame(); assert(c.x==50 and c.fov==70 and light()==1.75,'half way')
f.t=f.t+9; f.cam.frame(); f.cam.tick(); assert(c.x==100 and c.fov==80 and f.cam.is_on() and f.view==c.actor,'held')
-- the next shot: the same camera, the view stays
assert(f.cam.play(B) and #f.made==1 and #f.blends==1 and c.x==900 and c.fov==50 and f.view==c.actor)
-- a look: every field with its override bit, each only when it changes, all but the light off again without one
f.writes={}; assert(f.cam.play(C,1)); local post=c.post
local function wrote(field) local n=0 for _,k in ipairs(f.writes) do if k==field then n=n+1 end end return n end
assert(c.x==25 and post.bOverride_ColorSaturation and post.ColorSaturation.Z==3 and post.SceneFringeIntensity==2
    and post.bOverride_SceneFringeIntensity and post.DepthOfFieldFstop==22 and wrote('ColorSaturation')==0,'from second 1 on')
f.writes={}; f.t=f.t+1; f.cam.frame(); assert(c.x==50 and #f.writes==0,'nothing changed: nothing written')
f.t=f.t+2; f.cam.frame()
assert(c.x==500 and post.bOverride_ColorSaturation==false and post.bOverride_SceneFringeIntensity==false
    and post.bOverride_DepthOfFieldFstop==false and post.bOverride_AutoExposureBias)
-- one cut, then its last picture held
f.cam.play(C,1,4); f.t=f.t+3; f.cam.frame(); assert(c.x==100 and post.bOverride_ColorSaturation)
f.t=f.t+9; f.cam.frame(); assert(c.x==100 and f.cam.is_on())
f.cam.play(B)
-- the end: EVE's view at once, the camera gone once the view is hers
f.cam.stop(); assert(f.view=='eve' and f.blends[2]==0 and #f.removed==0 and f.stored=='Cam 1' and not f.cam.is_on())
f.cam.tick(); assert(f.removed[1]=='Cam 1' and f.stored==nil); f.cam.tick(); assert(#f.removed==1,'once')
assert(f.cam.play(A) and f.view==f.made[2].actor,'made anew the next time')
-- a blend back to EVE: the camera stays until it is over; a stop or a shot in the middle of it cuts
fake(); f.cam.play(A); f.cam.stop(1.2); assert(f.view=='eve' and f.blends[2]==1.2 and not f.cam.is_on())
f.t=f.t+1.1; f.cam.tick(); assert(#f.removed==0 and #f.blends==2,'left alone in the blend')
f.t=f.t+0.2; f.cam.tick(); assert(#f.removed==1 and #f.blends==2)
fake(); f.cam.play(A); local mid=f.view; f.cam.stop(1.2); f.view=mid; f.cam.stop()
assert(f.view=='eve' and f.blends[3]==0,'at once'); f.cam.tick(); assert(#f.removed==1)
fake(); f.cam.play(A); f.cam.stop(1.2); assert(f.cam.play(B) and f.view==f.made[1].actor); f.t=f.t+9; f.cam.tick()
assert(f.view==f.made[1].actor and #f.removed==0)
-- a cutscene has the view: never taken
fake(); f.view={}; local theirs=f.view
local ok,why=f.cam.play(A)
assert(not ok and why=='another camera has the view' and f.view==theirs and #f.made==0 and not f.cam.is_on())
-- a cutscene takes it in the middle: the play ends, its view stays, ours is given back later
fake(); f.cam.play(A); local cam=f.view; f.view={}; theirs=f.view
f.cam.frame(); assert(not f.cam.is_on() and f.view==theirs and #f.blends==1,'theirs is not touched')
f.cam.tick(); assert(#f.removed==0,'our camera stays while the view is not on EVE')
f.view=cam; f.cam.tick(); assert(f.view=='eve','given back to our camera: on to EVE')
f.cam.tick(); assert(#f.removed==1 and not f.stored)
-- the map went with its actors, no controller for a while: no call on them, a new camera on the new map
fake(); f.cam.play(A); f.gone=true; f.cam.frame(); assert(not f.cam.is_on())
f.cam.tick(); f.made[1].dead=true; f.view,f.gone='eve',nil; f.cam.tick()
assert(#f.removed==0 and #f.blends==1,'nothing left to give or remove')
assert(f.cam.play(A) and #f.made==2 and f.view==f.made[2].actor)
-- no EVE: no shot
fake(); f.gone=true; ok,why=f.cam.play(A); assert(not ok and why=='EVE is not there yet' and #f.made==0)
-- a Lua reload in the middle: the first tick with EVE there gives the view back and removes the camera, once
fake(); f.cam.play(A); fake(true)
f.gone=true; assert(not f.cam.tick()); assert(#f.swept==0 and f.stored=='Cam 1','no controller yet: asked again')
f.gone=nil; assert(f.cam.tick()==true,'it looked one up')
assert(f.view=='eve' and f.blends[1]==0 and f.swept[1]=='Cam 1' and f.stored==nil)
assert(not f.cam.tick() and #f.swept==1)
-- a camera that cannot be made, one that stops moving: said once, the view is EVE's
fake(); f.fails=true; ok,why=f.cam.play(A)
assert(not ok and why:find('UE4SS.log',1,true) and f.logs[1]=='camera: no camera' and f.view=='eve')
f.cam.play(A); assert(#f.logs==1,'said once')
f.fails=nil; f.cam.play(A); f.fails=true; f.cam.frame(); assert(not f.cam.is_on() and f.logs[2]=='camera: no move')
f.cam.tick(); assert(f.view=='eve')

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M,made
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
Camera.new=function(o)
    made={o=o,on=false,frames=0,ticks=0,stops=0}
    return {play=function(p,from,hold) made.on,made.points,made.from,made.hold=true,p,from,hold return true end,is_on=function() return made.on end,
        frame=function() made.frames=made.frames+1 end,tick=function() made.ticks=made.ticks+1 end,
        stop=function() made.on,made.stops=false,made.stops+1 end}
end
local space={}
require('online.arrival.movie.space').new=function()
    return {prepare=function() space.on='made' end,show=function() space.on='shown' end,tick=function() end,
        is_on=function() return space.on~=nil end,ready=function() return space.on~=nil end,
        clear=function() space.on=nil end}
end
load_main(true)
local Shots=require('online.arrival.movie.shots')
local function arrival(...) return M.commands.arrival(...) end
bt.me={map='/game/x',at={X=0,Y=0,Z=0}}
ok,why=arrival('shot','4'); assert(not ok and why=='EVE is not in SBO Xion',why)
bt.me.map='/game/sbo_world/xion_p'
for _,n in ipairs({'0','57','1.5','x'}) do
    ok,why=arrival('shot',n)
    assert(not ok and why=='Use: sbo arrival [status|play [<second>]|skip|shot <1-41>|shot off|screen|pods [clear]|land]',why)
end
assert(not arrival('shot') and not arrival('shot','1','x') and not made.on)
assert(M.open_screen()==nil)
ok,why=arrival('shot','4')
assert(ok and why=='arrival: shot 4, second 10 to 12, then held until sbo arrival shot off',why)
assert(made.points==Shots.CUTS and made.from==10 and made.hold==12 and space.on=='shown' and M.open_screen()==M.arrival,'a shot counts as an open screen')
M.open_screen().nav('back'); M.open_screen().nav('select'); assert(made.on,'a key does not end it')
assert(arrival('shot','41') and made.from==66.83 and made.hold==73.5,'from one shot to the next')
local frames,ticks=made.frames,made.ticks
loops[1].f(); quarter()
assert(made.frames==frames+1 and made.ticks>ticks and made.on,'the frame loop and the 250 ms pass run it')
ok,why=arrival('shot','off')
assert(ok and why=="arrival: EVE's camera is back" and not made.on and M.open_screen()==nil and not space.on)
arrival('shot','1'); bt.me.map='/game/x'; M.arrival.tick(); assert(not made.on and not space.on,'another map: over')
bt.me.map='/game/sbo_world/xion_p'
arrival('shot','1'); made.on=false; M.arrival.tick(); assert(not space.on,'the view went to something else')
arrival('shot','1'); M.ui_reset(); assert(not made.on and not space.on,'sbo ui reset ends it')
local menu=M.menu.is_open
M.menu.is_open=function() return true end
ok,why=arrival('shot','1'); assert(not ok and why=='another screen of SBO is open',why)
M.menu.is_open=menu
arrival('shot','1'); sbo('off'); quarter(); assert(not made.on and not space.on,'sbo off ends it')
print('arrival_camera_test ok')
