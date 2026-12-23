-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/lily.lua with a fake game: her parts one after the other, the body anywhere on SBO Xion's map, kept while
-- EVE walks away, gone at sbo off and on a new map, a missing pak said once with the spot still working, the last load's body swept, the spot's reach.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Lily=require('online.tour.lily')
local A=Lily.AT
local f
local function fake(kept)
    f={logs={},mem={},loads=0,made=0,alive=0,claims=0,opened=0,kept=kept,shown=true,
        me={map=Lily.MAP,at={X=A.X,Y=A.Y,Z=A.Z}}}
    f.lily=Lily.new({me=function() return f.me end,
        game={load=function(p) -- Each part takes one pass to load.
                if p.key==f.missing then return nil end
                if f.mem[p.key] then return {p.key} end
                f.loads=f.loads+1; f.mem[p.key]=true
                return false
            end,
            spawn=function(got,_,yaw)
                if f.raise then error('no actor',0) end
                assert(got.body and got.face and got.hair and got.hair_anim and got.stand)
                f.made,f.alive,f.yaw=f.made+1,f.alive+1,yaw
                return {path='Actor '..f.made,actor='actor',face='face'}
            end,
            same=function() return not f.lost end,remove=function() f.alive=f.alive-1 end,
            sweep=function(path,mesh) f.swept=path; assert(mesh==Lily.PARTS[1].path) end},
        skel={claim=function() if f.refuse then return false,'refused' end f.claims=f.claims+1; return true end,
            release=function() f.claims=f.claims-1 end},
        shown=function() return f.shown end,open=function() f.opened=f.opened+1 end,
        store={load=function() return f.kept end,save=function(p) f.kept=p end},
        log=function(m) f.logs[#f.logs+1]=m end,off=function() return f.off end})
end
local function passes(n) for _=1,n do f.lily.tick() end end
local N=#Lily.PARTS

fake('Actor old')
passes(1); assert(f.swept=='Actor old' and f.loads==1,'one part at a time')
passes(N-1); assert(f.made==0); passes(1)
assert(f.made==1 and f.kept=='Actor 1' and f.claims==1 and f.yaw==A.yaw,'she faces her place\'s yaw')
passes(20); assert(f.made==1 and f.loads==N)
local b=f.lily.body(); assert(b.actor=='actor' and b.face=='face' and b.yaw==A.yaw,"for the arrival's movie")
-- she stays while EVE walks away on the map
f.me.at={X=A.X+6000,Y=A.Y,Z=A.Z}; passes(20); assert(f.made==1 and f.alive==1 and f.claims==1)
f.me.at={X=A.X,Y=A.Y,Z=A.Z}
-- the map loaded again, another map, sbo off
f.lost=true; assert(f.lily.body()==nil,'the actor is gone'); passes(1); f.lost=false; passes(N+1); assert(f.made==2 and f.claims==1)
f.me.map='/game/x'; passes(1); assert(f.alive==0 or f.claims==0)
f.me.map=Lily.MAP; passes(N+1); local made=f.made
f.off=true; passes(3); assert(f.claims==0 and f.made==made and not f.lily.status():find('here',1,true)); f.off=nil
-- no save of ours: no body, no hint
fake(); f.shown=false; passes(20); assert(f.loads==0 and f.lily.hint()==nil and f.lily.press()==false)
-- a part missing: said once, the spot works; tried again after RETRY ticks and at the next visit
fake(); f.missing='face'; passes(30)
assert(f.made==0 and #f.logs==1 and f.logs[1]:find('SBO_Lily_Artemis_Face is missing',1,true),f.logs[1])
assert(f.lily.hint().say(require('ui.text').en)=='Lily' and f.lily.press() and f.opened==1)
local npc=f.lily.hint().npc -- Her point, where the SBO menu draws the talk prompt.
assert(npc.X==A.X and npc.Y==A.Y and npc.Z==A.Z,'the talk prompt at her')
f.me.map='/game/x'; passes(1); f.me.map=Lily.MAP; f.missing=nil; passes(N+1); assert(f.made==1)
fake(); f.missing='hair'; passes(N); f.missing=nil; passes(Lily.SOON+N+1)
assert(f.made==1 and #f.logs==2 and f.logs[2]:find('lily: stands at',1,true),'a late part: she stands at the next try')
-- not on this PC: one try soon, then one each RETRY
fake(); f.raise=true; passes(N+1); f.raise=nil; f.missing='face'; passes(Lily.SOON+1); f.missing=nil; passes(Lily.RETRY)
assert(f.made==0,'the second try failed: RETRY ticks before the next'); passes(1); assert(f.made==1)
-- a spawn that raises and a refused size leave nothing held
fake(); f.raise=true; passes(30); assert(#f.logs==1 and f.claims==0 and f.alive==0)
fake(); f.refuse=true; passes(30); assert(#f.logs==1 and f.made==0 and f.claims==0)
-- she loads with the hub: EVE 80 m away on SBO Xion's map
fake(); f.me.at={X=A.X+8000,Y=A.Y,Z=A.Z}; passes(N+1); assert(f.made==1 and f.alive==1)
-- the spot's reach
fake(); f.me.at.X=A.X+Lily.TALK+1; assert(f.lily.hint()==nil and not f.lily.press() and f.opened==0)
f.me=nil; assert(f.lily.hint()==nil); passes(2)
-- sbo tour here
fake(); passes(N+1)
assert(f.lily.here({X=1,Y=2,Z=3,yaw=90})=='Lily.AT={X=1.0,Y=2.0,Z=3.0,yaw=90.0}' and f.alive==0)
assert(f.lily.hint()==nil); f.me.at={X=1,Y=2,Z=3}; assert(f.lily.hint())
print('tour_lily_test ok')
