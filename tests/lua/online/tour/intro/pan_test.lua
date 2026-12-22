-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/intro/pan.lua with a fake engine: the shot stands before the NPC and looks at them; the view goes from
-- EVE to Adam to Aria and back; a pan is busy for its blend and HOLD; another screen's view is never taken; a far NPC
-- gets no pan; the cameras go once the view is EVE's, never under a view they hold; a camera left by the last Lua load
-- is swept, its view given back.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Pan=require('online.tour.intro.pan')
local function near(a,b) return math.abs(a-b)<1e-6 end
-- The shot: BACK cm before them, UP over their feet, turned back to them
local at,rot=Pan.shot({feet={X=100,Y=200,Z=0},yaw=90},{X=0,Y=0,Z=0})
assert(near(at.X,100) and near(at.Y,200+Pan.BACK) and near(at.Z,Pan.UP),'before them, where they face')
assert(near((rot.Yaw+90)%360,0) and near(rot.Pitch,math.deg(math.atan(Pan.AIM-Pan.UP,Pan.BACK))) and rot.Roll==0)
at=Pan.shot({feet={X=0,Y=0,Z=0}},{X=-500,Y=0,Z=0})
assert(near(at.X,-Pan.BACK) and near(at.Y,0),'no yaw (no body): the side EVE is on')

-- Lily's: close, SIDE degrees to her right, or to her left while EVE stands near on her right
local L=Pan.SHOTS.lily
for _,c in ipairs({{eve={X=900,Y=20,Z=0},side=1},{eve={X=100,Y=-20,Z=0},side=1},{eve={X=100,Y=20,Z=0},side=-1}}) do
    at,rot=Pan.shot({feet={X=0,Y=0,Z=0},yaw=0},c.eve,'lily')
    local turn=math.rad(L.SIDE*c.side)
    assert(near(at.X,L.BACK*math.cos(turn)) and near(at.Y,L.BACK*math.sin(turn)) and near(at.Z,L.UP),'EVE at '..c.eve.X)
    assert(near((rot.Yaw-L.SIDE*c.side)%360,180) and near(rot.Pitch,math.deg(math.atan(L.AIM-L.UP,L.BACK))))
end
at=Pan.shot({feet={X=0,Y=0,Z=0},yaw=350},{X=100,Y=20,Z=0},'lily') -- EVE at 11 degrees, over the turn from 360 to 0.
assert(near(at.X,L.BACK*math.cos(math.rad(350-L.SIDE))) and near(at.Y,L.BACK*math.sin(math.rad(350-L.SIDE))))

local f
local function fake()
    f={t=100,logs={},view='eve',made={},removed={},swept={},stores={},blends={},
        places={adam={feet={X=1000,Y=0,Z=0},yaw=0},aria={feet={X=2000,Y=0,Z=0},yaw=0},
            lily={feet={X=500,Y=0,Z=0},yaw=180}},
        me={map='x',at={X=0,Y=0,Z=90}}}
    local eve={name='eve',GetWorld=function() return 'world' end}
    local pc={PlayerCameraManager={GetFOVAngle=function() return 70 end}}
    function pc:GetViewTarget() return f.view=='eve' and eve or f.view end
    function pc:SetViewTargetWithBlend(to,blend) f.view=to==eve and 'eve' or to; f.blends[#f.blends+1]=blend end
    f.pc,f.eve=pc,eve
    f.pan=Pan.new({now=function() return f.t end,log=function(m) f.logs[#f.logs+1]=m end,
        me=function() return f.me end,place=function(id) return f.places[id] end,
        player={her=function() return not f.gone and eve or nil end,controller=function() return pc end},
        unreal={valid=function(x) return x end,value_of=function(x) return x end,
            address=function(x) return tostring(x) end},
        actors={spawn=function(world,where,turn,look)
                assert(world=='world' and look.camera and where and turn)
                if f.fails then error('no camera',0) end
                local c={actor={},path='Cam '..#f.made+1}
                c.mesh={SetFieldOfView=function(_,fov) c.fov=fov end}
                f.made[#f.made+1]=c
                return c
            end,
            same=function(a,path)
                for _,c in ipairs(f.made) do if c.actor==a and c.path==path and not c.dead then return a end end
                return f.left and a==f.left and path=='Cam old' and a or nil
            end,
            remove=function(c) f.removed[#f.removed+1]=c.path end,
            sweep=function(path,what) assert(what=='camera'); f.swept[#f.swept+1]=path; return true end},
        store=function(id) return {load=function() return f.stores[id] end,save=function(p) f.stores[id]=p end,
            clear=function() f.stores[id]=nil end} end})
end

-- A cut takes the view at once and holds no key; the way back to EVE still blends
fake()
f.pan.look('lily',true)
assert(f.view==f.made[1].actor and f.blends[1]==0 and not f.pan.busy(),'a cut')
f.pan.look(nil)
assert(f.view=='eve' and f.blends[2]==Pan.BLEND)
fake()
f.pan.tick() -- The sweep, as in the game before any intro.
f.pan.look(nil); assert(#f.made==0 and #f.blends==0 and not f.pan.busy(),'nothing to give back')
f.pan.look('adam')
assert(f.view==f.made[1].actor and f.blends[1]==Pan.BLEND and f.made[1].fov==70 and f.stores.adam=='Cam 1','on Adam')
assert(f.pan.busy()); f.t=f.t+Pan.BLEND+Pan.HOLD-0.1; assert(f.pan.busy(),'held in full')
f.t=f.t+0.2; assert(not f.pan.busy())
f.pan.look('aria'); assert(f.view==f.made[2].actor and f.pan.busy(),'on to Aria')
f.t=f.t+10; f.pan.look('aria'); assert(#f.made==2 and #f.blends==2 and not f.pan.busy(),'her second line: no new pan')
f.pan.look(nil); assert(f.view=='eve' and f.blends[3]==Pan.BLEND and f.pan.busy(),'back on EVE, busy while it flies')
f.t=f.t+Pan.BLEND; assert(not f.pan.busy()); f.pan.tick()
assert(#f.removed==0 and f.stores.adam=='Cam 1','the cameras stay GONE s more, their paths kept')
f.t=f.t+Pan.GONE; f.pan.tick(); f.pan.tick()
assert(#f.removed==2 and f.stores.adam==nil and f.stores.aria==nil,'then they go, once')
f.pan.look('adam'); assert(#f.made==3 and f.view==f.made[3].actor,'made anew at the next intro')
-- played again before the cameras went: they stay
f.pan.look(nil); f.pan.look('adam'); f.t=f.t+20; f.pan.tick()
assert(#f.removed==2 and f.view==f.made[3].actor,'a shown camera is never removed')
-- a cutscene holds the view when the intro ends, then gives it back to our camera: the cameras stay and EVE gets it
fake(); f.pan.look('adam'); local cam=f.view
f.view={}; f.pan.look(nil); assert(#f.blends==1 and not f.pan.busy(),'theirs is not touched')
f.t=f.t+20; f.pan.tick(); assert(#f.removed==0,'no camera goes while the view is not on EVE')
f.view=cam; f.t=f.t+20; f.pan.tick(); assert(f.view=='eve' and #f.blends==2 and #f.removed==0,'given back, not cut')
f.t=f.t+20; f.pan.tick(); assert(#f.removed==1 and not f.stores.adam,'then it goes')
-- EVE unread when the intro ends: the same
fake(); f.pan.look('adam'); f.gone=true; f.pan.look(nil); f.t=f.t+20; f.pan.tick()
assert(f.view==f.made[1].actor and #f.removed==0); f.gone=nil; f.t=f.t+20; f.pan.tick(); assert(f.view=='eve')
-- Lily: no hold, a press goes on once the blend is over
fake() f.pan.look('lily') assert(f.view==f.made[1].actor and f.stores.lily=='Cam 1' and f.pan.busy(),'on Lily')
f.t=f.t+Pan.BLEND+0.01 assert(not f.pan.busy()) f.pan.look('adam') assert(f.view==f.made[2].actor,'on to Adam')
f.pan.look('lily') assert(f.view==f.made[1].actor and #f.made==2,'and back')
f.pan.look(nil) f.t=f.t+10 f.pan.tick() f.pan.tick() assert(#f.removed==2 and not f.stores.lily)
-- the map went with its actors: no call on them, no hold
fake(); f.pan.look('adam')
f.made[1].dead=true; f.view='eve'
f.pan.look(nil); assert(#f.blends==1,'the view is no longer ours to give')
f.pan.look('adam'); assert(#f.made==2 and f.view==f.made[2].actor,'the new map gets a camera of its own')
-- a cutscene has the view: not taken, no hold
fake(); f.view={}; local theirs=f.view
f.pan.look('adam'); assert(f.view==theirs and #f.blends==0 and not f.pan.busy(),'never another camera\'s view')
-- too far (played again from her page elsewhere in Xion), no place, no EVE: no pan
fake(); f.me.at.X=1000+Pan.REACH+1; f.pan.look('adam'); assert(#f.made==0 and not f.pan.busy(),'too far')
fake(); f.places.adam=nil; f.pan.look('adam'); assert(#f.made==0 and not f.pan.busy(),'no place')
fake(); f.gone=true; f.pan.look('adam'); assert(#f.made==0 and not f.pan.busy(),'no EVE')
-- Adam seen, Aria has no place: the view goes back rather than stay on him
fake(); f.places.aria=nil; f.pan.look('adam'); f.pan.look('aria'); assert(f.view=='eve')
-- a failure: said once, the intro goes on
fake(); f.fails=true; f.pan.look('adam'); f.pan.look(nil); f.pan.look('adam')
assert(#f.logs==1 and f.logs[1]=='intro: camera: no camera' and f.view=='eve' and not f.pan.busy(),f.logs[1])
-- the last Lua load's camera holds the view: given back, then swept
fake(); f.stores.aria='Cam old'; f.left={}; f.view=f.left
f.pan.tick(); assert(f.view=='eve' and f.blends[1]==0 and f.swept[1]=='Cam old' and #f.swept==1 and not f.stores.aria)
f.pan.tick(); assert(#f.swept==1,'one sweep')
print('tour_pan_test ok')
