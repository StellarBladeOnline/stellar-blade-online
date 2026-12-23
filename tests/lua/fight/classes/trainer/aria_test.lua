-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/aria.lua with a fake game: her place is Schizo's; no place, no body and no spot; with a place, the body near it
-- only, painted once a spawn, gone on leaving, off a coop save and at sbo off; the spot's reach; sbo class trainer
-- here; a missing part said once with the spot still working; a paint that raises keeps the body.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Aria=require('fight.classes.trainer.aria')
local W=require('ui.text').en
-- her place: Schizo's, read in game with sbo class trainer here (15 December)
local P=Aria.AT
assert(P and P.X==-12219.7 and P.Y==18501.4 and P.Z==75.6 and P.yaw==165.4,'Aria.AT is the place Schizo chose')
local f
local A={X=1000,Y=2000,Z=100,yaw=30}
local function fake(at)
    Aria.AT=at
    f={logs={},mem={},loads=0,made=0,alive=0,claims=0,opened=0,painted=0,shown=true,
        me={map=Aria.MAP,at={X=A.X,Y=A.Y,Z=A.Z}}}
    f.aria=Aria.new({me=function() return f.me end,
        game={load=function(p)
                if p.key==f.missing then return nil end
                if f.mem[p.key] then return {p.key} end
                f.loads=f.loads+1; f.mem[p.key]=true
                return false
            end,
            spawn=function(got,_,yaw)
                assert(got.body and got.face and got.hair and got.hair_anim and got.stand)
                f.made,f.alive,f.yaw=f.made+1,f.alive+1,yaw
                return {path='Actor '..f.made,actor='actor',face='face'}
            end,
            same=function() return true end,remove=function() f.alive=f.alive-1 end,
            sweep=function(path) f.swept=path end},
        skel={claim=function() f.claims=f.claims+1; return true end,release=function() f.claims=f.claims-1 end},
        shown=function() return f.shown end,open=function() f.opened=f.opened+1 end,
        store={load=function() return f.kept end,save=function(p) f.kept=p end},
        paint=function(body) assert(body.path) f.painted=f.painted+1 if f.paint_raise then error('no slot',0) end end,
        log=function(m) f.logs[#f.logs+1]=m end,off=function() return f.off end})
end
local function passes(n) for _=1,n do f.aria.tick() end end
local N=#Aria.PARTS
local function at(cm) f.me.at={X=A.X+cm,Y=A.Y,Z=A.Z} end

-- no place read: no body, no hint, no press
fake(nil); passes(30)
assert(f.loads==0 and f.made==0 and f.aria.hint()==nil and f.aria.press()==false and f.opened==0)
assert(f.aria.status()=='aria: no place' and f.aria.at()==nil)
-- a place: 140 m away she is made and painted once (at 40 m she popped in); 170 m away she goes
fake(A); at(14000); passes(N+1)
assert(f.made==1 and f.alive==1 and f.painted==1 and f.claims==1 and f.yaw==A.yaw and f.kept=='Actor 1')
passes(10); assert(f.made==1 and f.painted==1)
assert(f.aria.place()==A,'her place while she stands')
local b=f.aria.body(); assert(b.actor=='actor' and b.face=='face' and b.yaw==A.yaw,"for the arrival's movie")
at(17000); passes(1); assert(f.alive==0 and f.claims==0 and f.kept=='' and f.aria.place()==nil and f.aria.body()==nil)
-- the spot: 2 m gives her hint and a press opens her page once; 3 m none
at(200)
assert(f.aria.hint().say(W)==W.classes.trainer.hint and f.aria.press()==true and f.opened==1)
local npc=f.aria.hint().npc -- Her point, where the SBO menu draws the talk prompt.
assert(npc.X==Aria.AT.X and npc.Y==Aria.AT.Y and npc.Z==Aria.AT.Z,'the talk prompt at her')
at(300); assert(f.aria.hint()==nil and f.aria.press()==false and f.opened==1)
-- her place for online.tour's marker and its intro's camera: her floor, the anchor over her, the way she faces
local p=f.aria.at()
assert(p.feet.X==A.X and p.feet.Y==A.Y and p.feet.Z==A.Z-Aria.DOWN and p.at.Z==p.feet.Z+Aria.ABOVE and p.yaw==A.yaw)
-- off a coop save (Online, the player's own saves): no body, no spot
at(0); passes(N+1); assert(f.alive==1)
f.shown=false; passes(1); assert(f.alive==0 and f.aria.hint()==nil and f.aria.press()==false and f.aria.at()==nil)
f.shown=true; passes(N+1); assert(f.alive==1)
-- sbo off: gone, then back
f.off=true; passes(1); assert(f.alive==0 and f.claims==0); f.off=nil
passes(N+1); assert(f.alive==1)
-- another map
f.me.map='/game/x'; passes(1); assert(f.alive==0)
-- sbo class trainer here
fake(nil)
assert(f.aria.here({X=1,Y=2,Z=3,yaw=90})=='Aria.AT={X=1.0,Y=2.0,Z=3.0,yaw=90.0}')
f.me.at={X=1,Y=2,Z=3}; assert(f.aria.hint())
passes(N+1); assert(f.alive==1)
-- a new player's intro shows her from where EVE arrives (world/maps/sboxion/data.lua's city): she stands there already
fake(P); f.me.at={X=-8303.969,Y=7201.06,Z=225.0}; passes(N+1); assert(f.alive==1,'made from the arrival')
-- a missing part: said once, the spot works
fake(A); f.missing='hair'; passes(30)
assert(f.made==0 and #f.logs==1 and f.logs[1]:find('SBO_Rael_Hair is missing',1,true),f.logs[1])
assert(f.aria.press() and f.opened==1)
-- the part was only late (its load waited behind a map's): she stands after the next try, with no second no body line
f.missing=nil; passes(Aria.RETRY+N+1)
assert(f.made==1 and f.alive==1 and #f.logs==2 and f.logs[2]:find('aria: stands at',1,true),'a failed build is tried again')
-- a paint that raises: the body stays, one log line says so
fake(A); f.paint_raise=true; passes(N+1)
assert(f.alive==1 and f.logs[1]=='aria: not painted: no slot',f.logs[1])
-- the body left by the last Lua load is swept once
fake(A); f.kept='Actor old'; passes(1); assert(f.swept=='Actor old')
Aria.AT=nil
print('classes trainer aria_test ok')
