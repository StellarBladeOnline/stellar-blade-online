-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/stand.lua with a fake game: SB's own Adam parts; the body at his spot near it only, turned to EVE,
-- gone on leaving, off the Online save, at sbo off and when the map loads again; a missing part said once and tried
-- again after SOON, then RETRY ticks; the body the last Lua load left swept once. The hologram look and the memory pod
-- behind him: he does not wait for them, one that is late comes when it is in, and one that fails is said once. The
-- pod's own look by slot: a material that is missing keeps the burnt one, and the look comes when it is in.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Stand=require('story.adam.body.stand')
local Holo=require('story.adam.body.holo')
local Spot=require('story.adam.spot')
local A=Spot.AT
local P={}
for _,p in ipairs(Stand.PARTS) do P[p.key]=p.path end
assert(P.body=='/Game/Art/Character/NPC/CH_NPC_Adam_01/CH_NPC_Adam_01_Body.CH_NPC_Adam_01_Body','his body')
assert(P.face=='/Game/Art/Character/NPC/CH_NPC_Adam_01/CH_NPC_Adam_01_Face_Jali.CH_NPC_Adam_01_Face_Jali','his face')
assert(P.stand=='/Game/Art/Character/NPC/CH_NPC_Adam_01/Animation/BlendSpace/IdleRun_BS_Peaceful.IdleRun_BS_Peaceful',
    'his own standing blend space')
local f
local function fake()
    f={logs={},mem={},made=0,alive=0,pods=0,shown=true,same=true,kept='Actor 0',kept_pod='Pod 0',
        me={map=Spot.MAP,at={X=A.X+500,Y=A.Y,Z=A.Z}}}
    f.s=Stand.new({me=function() return f.me end,
        game={load=function(p)
                if p.key==f.missing then return nil end
                f.asked=(f.asked or 0)+1
                if f.mem[p.key] then return {p.key} end
                f.mem[p.key]=true
                return false
            end,
            spawn=function(got,at,yaw)
                assert(got.body and got.face and got.stand)
                f.at=at
                f.made,f.alive,f.yaw=f.made+1,f.alive+1,yaw
                return {path='Actor '..f.made,actor='actor',face='face'}
            end,
            holo=function(d,got)
                assert(d.path=='Actor '..f.made and got.holo_cloth and got.holo_head)
                if f.holo_fails then error('no look for his material X') end
                f.holo=d.path
            end,
            pod=function(got,at,yaw)
                assert(got.pod)
                if f.pod_fails then error('no pod') end
                f.pod_at,f.pod_yaw,f.pods=at,yaw,f.pods+1
                return {path='Pod '..f.pods,pod=true}
            end,
            pod_look=function(d,got)
                assert(d.path=='Pod '..f.pods and got.pod_0[1]=='pod_0' and got.pod_2[1]=='pod_2')
                f.looks=(f.looks or 0)+1
                if f.look_fails then error('no light') end
            end,
            same=function() return f.same end,
            remove=function(d) if d.pod then f.pods=f.pods-1 else f.alive=f.alive-1 end end,
            sweep=function(path,mesh)
                if mesh==Stand.POD.path then f.swept_pod=path else f.swept=path; assert(mesh==P.body) end
            end},
        shown=function() return f.shown end,
        store={load=function() return f.kept end,save=function(p) f.kept=p end},
        pod_store={load=function() return f.kept_pod end,save=function(p) f.kept_pod=p end},
        log=function(m) f.logs[#f.logs+1]=m end,off=function() return f.off end})
end
local function passes(n) for _=1,n do f.s.tick() end end
local N=#Stand.PARTS
fake()
passes(N)
assert(f.swept=='Actor 0' and f.swept_pod=='Pod 0','the body and the pod the last Lua load left are swept')
assert(f.made==0 and f.s.status()=='body: away','still loading')
passes(1)
assert(f.made==1 and f.alive==1 and f.kept=='Actor 1' and f.s.status()=='body: here' and f.at==A,'he stands')
assert(math.abs(f.yaw)<1e-9,'turned to EVE, who stands on his +X')
assert(f.holo==nil and f.pods==0,'he does not wait for the hologram and the pod')
f.asked=0; passes(1); assert(f.asked==#Holo.PARTS+1,'they are asked for at once')
passes(1)
assert(f.holo=='Actor 1','he is a hologram')
assert(f.pods==1 and f.pod_at.X==Stand.POD.X and f.pod_yaw==Stand.POD.yaw-90 and f.kept_pod=='Pod 1','the memory pod stands')
do
    local dx,dy=Stand.POD.X-A.X,Stand.POD.Y-A.Y
    local d=math.sqrt(dx*dx+dy*dy)
    assert(d>=200 and d<=300,'2 to 3 m from him')
end
passes(1); assert(f.looks==1,'in its own look')
f.asked=0; passes(20); assert(f.asked==0 and f.pods==1 and f.looks==1,'nothing more to load')
assert(f.s.yaw()==0,'the way he faces, for the intro\'s camera')
local b=f.s.body(); assert(b.actor=='actor' and b.face=='face' and b.yaw==0,"for the arrival's movie")
f.swept=nil; passes(5); assert(f.made==1 and f.swept==nil,'one body, one sweep')
f.me.at.X=A.X+Stand.FAR+1; passes(1); assert(f.alive==0 and f.kept=='' and f.s.yaw()==nil and f.s.body()==nil,'gone beyond FAR')
assert(f.pods==0 and f.kept_pod=='','the pod goes with him')
f.me.at.X=A.X+Stand.NEAR+1; passes(3); assert(f.made==1,'not made again between NEAR and FAR')
f.me.at.X=A.X+500; passes(1); assert(f.made==2 and f.alive==1,'made again near him')
passes(1); assert(f.holo=='Actor 2' and f.pods==1 and f.looks==2,'with his look and his pod')
f.shown=false; passes(1); assert(f.alive==0,'gone off the Online save')
f.shown=true; passes(1); assert(f.alive==1)
f.off=true; passes(1); assert(f.alive==0,'gone at sbo off'); f.off=nil
passes(1); assert(f.alive==1)
f.me.map='/game/art/bg/worldmap/level_p/e04'; passes(1); assert(f.alive==0,'gone on another map')
f.me.map=Spot.MAP; passes(1); assert(f.alive==1)
local made=f.made
f.same=false; passes(1); assert(f.alive==1 and f.made==made+1,'the map was loaded again: made anew'); f.same=true
-- a new player's intro shows him from where EVE arrives (world/maps/sboxion/data.lua's city): he stands there already
fake(); f.me.at={X=-8303.969,Y=7201.06,Z=225.0}; passes(N+1); assert(f.alive==1,'made from the arrival')
fake(); f.missing='face'
passes(N+3)
assert(f.made==0 and #f.logs==1 and f.logs[1]:find('CH_NPC_Adam_01_Face_Jali is missing on this PC',1,true),
    'a missing part said once')
assert(f.s.status()=='body: none')
passes(Stand.SOON+3); f.missing=nil; passes(Stand.SOON); assert(f.made==0,'the second time it waits longer')
passes(Stand.RETRY); assert(f.made==1 and #f.logs==2,'tried again after RETRY ticks')
fake(); f.missing='face'; passes(N+3); f.missing=nil; passes(Stand.SOON)
assert(f.made==1 and #f.logs==2,'the first time it is tried again after SOON ticks')
-- a hologram part or the pod that comes late (the map's load holds the queue): said once, he stands without it and has
-- it when it is in, also after he was made again
for _,key in ipairs({'holo_head','pod'}) do
    fake(); f.missing=key
    passes(N+3)
    assert(f.made==1 and f.alive==1,'he stands without '..key)
    assert((f.holo==nil)==(key=='holo_head') and f.pods==(key=='pod' and 0 or 1))
    assert(#f.logs==2 and f.logs[2]:find('he stands without it',1,true),table.concat(f.logs,' | '))
    f.me.at.X=A.X+Stand.FAR+1; passes(1); f.me.at.X=A.X+500; passes(Stand.RETRY*2)
    assert(f.made==2 and #f.logs==3,'it is said once a Lua load')
    f.missing=nil; passes(Stand.RETRY+3)
    assert(f.holo=='Actor 2' and f.pods==1 and f.made==2,key..' came late')
end
fake(); f.holo_fails=true; passes(N+9)
assert(f.alive==1 and f.pods==1 and #f.logs==2 and f.logs[2]:find('no hologram: ',1,true) and f.logs[2]:find('material X',1,true))
fake(); f.pod_fails=true; passes(N+9)
assert(f.alive==1 and f.holo and f.pods==0 and #f.logs==2 and f.logs[2]:find('no pod: ',1,true))
-- the pod's own look: SB's clean materials on the slots of the burnt ones
local L=Stand.POD.LOOK
assert(#L==2 and L[1].slot==0 and L[1].path:find('/MI_Droppod_02.',1,true) and L[2].slot==2
    and L[2].path:find('/MI_Droppod_01.',1,true))
fake(); f.missing='pod_2'; passes(N+9)
assert(f.pods==1 and not f.looks,'it stays burnt')
assert(#f.logs==2 and f.logs[2]:find('MI_Droppod_01 is not loaded yet',1,true))
f.missing=nil; passes(Stand.RETRY+Stand.SOON+3); assert(f.looks==1 and #f.logs==2,'its look came late')
fake(); f.look_fails=true; passes(N+9)
assert(f.pods==1 and f.looks==1 and #f.logs==2 and f.logs[2]:find('no look of its own: ',1,true))
-- sbo adam pod: the pod stands at EVE's place, turned as she is; the line for Stand.POD
fake(); passes(N+3)
local pod=f.s.pod_here({X=A.X+100,Y=A.Y+200,Z=A.Z},45)
assert(pod==string.format('Stand.POD.X,Y,Z,yaw=%.0f,%.0f,%.0f,45',A.X+100,A.Y+200,A.Z) and f.pods==0,pod)
passes(2); assert(f.pods==1 and f.pod_at.X==A.X+100 and f.pod_yaw==45-90 and f.made==2)
-- sbo adam here: the body stands at EVE's place, made again there; the line for Spot.AT
fake(); passes(N+1); assert(f.made==1)
f.me.at={X=A.X+20000,Y=A.Y,Z=A.Z}
local line=f.s.here(f.me.at)
assert(line==string.format('Spot.AT={X=%.0f,Y=%.0f,Z=%.0f}',A.X+20000,A.Y,A.Z) and f.alive==0,line)
passes(1); assert(f.made==2 and f.alive==1 and f.at.X==A.X+20000,'made at her place, far from his spot')
-- the first time a part is late it is asked for again soon (game log of 21 December 2026: 10 s late at an arrival,
-- so a new player's intro showed him without his look), from then on after RETRY ticks
for _,key in ipairs({'holo_head','pod'}) do
    local function has() return f.holo=='Actor 1' and f.pods==1 end
    fake(); f.missing=key; passes(N+3); f.missing=nil; passes(Stand.SOON+1)
    assert(has() and #f.logs==2,key..' in after SOON ticks')
    fake(); f.missing=key; passes(N+Stand.SOON+5); f.missing=nil; passes(Stand.SOON+1)
    assert(not has(),key..' late twice waits longer')
    passes(Stand.RETRY); assert(has() and #f.logs==2,key..' in after RETRY ticks')
end
print('story.adam body stand_test ok')
