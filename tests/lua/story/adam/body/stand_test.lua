-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/stand.lua with a fake game: SB's own Adam parts; the body at his spot near it only, turned to EVE,
-- gone on leaving, off the Online save, at sbo off and when the map loads again; a missing part said once and tried
-- again after RETRY ticks; the body the last Lua load left swept once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Stand=require('story.adam.body.stand')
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
    f={logs={},mem={},made=0,alive=0,shown=true,same=true,kept='Actor 0',
        me={map=Spot.MAP,at={X=A.X+500,Y=A.Y,Z=A.Z}}}
    f.s=Stand.new({me=function() return f.me end,
        game={load=function(p)
                if p.key==f.missing then return nil end
                if f.mem[p.key] then return {p.key} end
                f.mem[p.key]=true
                return false
            end,
            spawn=function(got,at,yaw)
                assert(got.body and got.face and got.stand)
                f.at=at
                f.made,f.alive,f.yaw=f.made+1,f.alive+1,yaw
                return {path='Actor '..f.made}
            end,
            same=function() return f.same end,remove=function() f.alive=f.alive-1 end,
            sweep=function(path,mesh) f.swept=path; assert(mesh==P.body) end},
        shown=function() return f.shown end,
        store={load=function() return f.kept end,save=function(p) f.kept=p end},
        log=function(m) f.logs[#f.logs+1]=m end,off=function() return f.off end})
end
local function passes(n) for _=1,n do f.s.tick() end end
local N=#Stand.PARTS
fake()
passes(N)
assert(f.swept=='Actor 0','the body the last Lua load left is swept')
assert(f.made==0 and f.s.status()=='body: away','still loading')
passes(1)
assert(f.made==1 and f.alive==1 and f.kept=='Actor 1' and f.s.status()=='body: here' and f.at==A,'he stands')
assert(math.abs(f.yaw-(0+Stand.MESH_YAW))<1e-9,'turned to EVE, who stands on his +X')
assert(f.s.yaw()==0,'the way he faces, for the intro\'s camera')
f.swept=nil; passes(5); assert(f.made==1 and f.swept==nil,'one body, one sweep')
f.me.at.X=A.X+Stand.FAR+1; passes(1); assert(f.alive==0 and f.kept=='' and f.s.yaw()==nil,'gone beyond FAR')
f.me.at.X=A.X+Stand.NEAR+1; passes(3); assert(f.made==1,'not made again between NEAR and FAR')
f.me.at.X=A.X+500; passes(1); assert(f.made==2 and f.alive==1,'made again near him')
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
f.missing=nil; passes(Stand.RETRY); assert(f.made==1 and #f.logs==2,'tried again after RETRY ticks')
-- sbo adam here: the body stands at EVE's place, made again there; the line for Spot.AT
fake(); passes(N+1); assert(f.made==1)
f.me.at={X=A.X+20000,Y=A.Y,Z=A.Z}
local line=f.s.here(f.me.at)
assert(line==string.format('Spot.AT={X=%.0f,Y=%.0f,Z=%.0f}',A.X+20000,A.Y,A.Z) and f.alive==0,line)
passes(1); assert(f.made==2 and f.alive==1 and f.at.X==A.X+20000,'made at her place, far from his spot')
print('story.adam body stand_test ok')
