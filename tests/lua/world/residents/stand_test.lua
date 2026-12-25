-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/residents/stand.lua and cast.lua over a fake EVE and a fake engine: one body a pass, each while EVE is near it
-- in SBO Xion, Kasim and Nova on the Online save only; a late part said once and asked for again; the greeting once a
-- visit; Nova's talk clips one after the other; all gone off the map and after sbo off; the actors of an earlier Lua
-- load swept.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Cast=require('world.residents.cast')
local Stand=require('world.residents.stand')
-- the cast: whole object paths, a place each, clips for the people only
local seen={}
for _,r in ipairs(Cast.LIST) do
    assert(not seen[r.key] and r.at.X and r.at.Y and r.at.Z and r.yaw,r.key); seen[r.key]=true
    assert((r.idle==nil)==(r.static==true),r.key..': an idle for each body, none for a prop')
end
local paths=Cast.clips()
for _,r in ipairs(Cast.LIST) do paths[#paths+1]=r.mesh; paths[#paths+1]=r.idle end
for _,p in ipairs(paths) do
    local file,name=p:match('/([^/.]+)%.([^/.]+)$')
    assert(p:sub(1,6)=='/Game/' and file==name and file,p)
end
assert(seen.kaya and seen.kasim and seen.nova and Cast.of('nova').at.X==-12475 and Cast.of('nobody')==nil)
-- Copies of these places: the shop spot's npc (online/modes/sp/xion/spots.lua) and the raid kiosk
-- (world/raids/spots.lua), pinned to the same numbers in their own tests.
local kaya,nova=Cast.of('kaya').at,Cast.of('nova').at
assert(kaya.X==-8178.9 and kaya.Y==-2105.1 and math.abs(kaya.Z+Cast.FOOT-11.3)<0.01)
assert(nova.X==-12475 and nova.Y==18965 and nova.Z+Cast.FOOT==87)

local f={online=true,off=false,me=nil,talking=false,stored='',logs={},parts={},swept={},missing={},loading={}}
local alive,made={},0
local shown={} -- The clips shown, in order.
local busy=false
local stand=Stand.new({me=function() return f.me end,online=function() return f.online end,off=function() return f.off end,
    talking=function(key) return key=='nova' and f.talking end,
    game={load=function(p) if f.missing[p] then return nil end return not f.loading[p] and p end,
        spawn=function(r,got)
            assert(got.mesh==r.mesh and (not r.idle or got.idle==r.idle))
            if f.fault==r.key then error('no room') end
            made=made+1
            local d={path='/Game/Map.Map:PersistentLevel.Actor_'..made}
            alive[d.path]=r.key
            return d
        end,
        add=function(d,p,got)
            assert(alive[d.path]=='raid desk' and got.mesh==p.mesh and got.clip==p.clip and got.look==p.look)
            if f.no_part==p then error('no material') end
            f.parts[#f.parts+1]=p
        end,
        same=function(d) return alive[d.path]~=nil end,remove=function(d) alive[d.path]=nil end,
        sweep=function(path,mesh) f.swept[#f.swept+1]=path..' '..mesh end},
    gestures=function() return {busy=function() return busy end,tick=function() end,
        show=function(p) shown[#shown+1]=p:match('[^.]+$') end} end,
    store={load=function() return f.stored end,save=function(l) f.stored=l end},log=function(m) f.logs[#f.logs+1]=m end})
local function count() local n=0 for _ in pairs(alive) do n=n+1 end return n end
local function run(n) for _=1,n do stand.tick() end end
local function at(key,away)
    local p=Cast.of(key).at
    f.me={map=Cast.MAP,at={X=p.X+(away or 0),Y=p.Y,Z=p.Z+Cast.FOOT}}
end
-- the sweep of an earlier load, once, then nothing without EVE
f.stored='/Game/A.A:P.Actor_7|/Game/x.x;/Game/A.A:P.Actor_8|/Game/y.y'
run(2)
assert(#f.swept==2 and f.swept[2]=='/Game/A.A:P.Actor_8 /Game/y.y' and count()==0,#f.swept)
-- one a pass; by the raid post all five are within reach of 150 m but Kaya
at('nova',500)
f.loading[Cast.of('nova').idle]=true
stand.tick(); assert(count()==1,'One a pass')
run(6); assert(not stand.stands('nova'),'Her idle still loads')
f.loading={}
run(6)
assert(stand.stands('nova') and stand.stands('raid desk') and stand.stands('raid terminal'))
assert(select(2,f.stored:gsub('|',''))==count() and #shown==0,'The store holds them all; 5 m away nobody greets')
-- the raid post: a part a pass after its console, in their order, then nothing more to do
local Post=require('world.residents.post')
run(#Post.PARTS+5)
assert(#f.parts==#Post.PARTS and f.parts[1]==Post.PARTS[1] and f.logs[#f.logs]=='raid desk is complete',#f.parts)
for _,p in ipairs(Post.PARTS) do
    assert(p.light or p.at.X and p.yaw and p.scale.X>0 and p.mesh:match('^/Game/.+/([^/.]+)%.([^/.]+)$'))
    local a=p.at or p.light.at
    assert(math.abs(a.X+12270)<600 and math.abs(a.Y-18790)<600 and a.Z>-150 and a.Z<500,p.mesh)
    -- nothing solid but the frame, whose middle is open, within a step of the raid captain or in front of the terminal
    if p.solid and p~=Post.PARTS[1] then
        assert(math.sqrt((a.X-nova.X)^2+(a.Y-nova.Y)^2)>120,p.mesh)
    end
end
-- The level's own pieces, read from the game's pak (E04_Area03_Architecture_A_01, build 26123051): the Tetrapod's front
-- landing leg stands behind the terminal. The terminal's mesh is clear of it at (-12412, 19191) and cuts it 5 cm further
-- along Y or 10 cm further along X.
local terminal=Cast.of('raid terminal').at
assert(terminal.X<=-12412 and terminal.Y<=19191,'the terminal stands in the landing leg')
local function part(name) for _,p in ipairs(Post.PARTS) do if p.mesh and p.mesh:find(name,1,true) then return p.at end end end
-- The frame's leg by Aria: its near corner is 90 cm and 531 cm off the frame's middle. The pipe's face there is at
-- Y 18164 for X -12230 and rises 0.67 cm a cm of X.
local frame=part('Crane/005_A')
local x,y=frame.X-89.7,frame.Y-530.8
assert(y<18164+0.67*(x+12230),'a leg of the frame stands in the pipe')
-- The posters hang on the frame's beam: 162 cm and 519 cm along it, 3 cm before and 4 cm behind its middle.
for name,want in pairs({['Poster/003_A']={162,3},['Poster/004_A']={519,-4}}) do
    local at,r=part(name),math.rad(105)
    local dx,dy=at.X-frame.X,at.Y-frame.Y
    assert(math.abs(dx*math.cos(r)+dy*math.sin(r)-want[1])<2 and math.abs(dy*math.cos(r)-dx*math.sin(r)-want[2])<2,name)
end
-- The pole's mesh starts 12.4 cm above its place. The deck is at Z -16.8.
assert(math.abs(part('Camp/001_U').Z+12.4+16.8)<0.5,'the pole stands on the deck')
-- a part that is missing and one that raises: each said once, the others stand, both asked for again; gone with the post
f.me=nil; run(1); f.me={map=Cast.MAP,at={X=-12000,Y=18965,Z=87}}
f.parts,f.missing[Post.PARTS[2].mesh],f.no_part={},true,Post.PARTS[5]
local first=#f.logs
run(#Post.PARTS+3*Stand.RETRY)
local lacks=0
for i=first+1,#f.logs do if f.logs[i]:find('raid desk lacks a part',1,true) then lacks=lacks+1 end end
assert(#f.parts==#Post.PARTS-2 and lacks==2,#f.parts..' '..lacks)
f.missing,f.no_part={},nil; run(2*Stand.RETRY+5); assert(#f.parts==#Post.PARTS and f.logs[#f.logs]=='raid desk is complete')
-- the greeting, once a visit
at('nova',300); run(3); assert(#shown==1 and shown[1]=='N_Scavenger_Stand_WaveHand',tostring(shown[1]))
at('nova',900); run(1); at('nova',300); run(1); assert(#shown==1,'Not again after a few steps')
at('nova',1300); run(1); at('nova',300); run(1); assert(#shown==2,'Again after she was away')
-- her talk: a clip after the other
f.talking=true
run(1); busy=true; run(3); busy=false; run(1); f.talking=false
assert(#shown==4 and shown[3]=='N_Scavenger_Stand_Give' and shown[4]=='N_Scavenger_Stand_Affirm',#shown)
-- off the Online save Kasim and Nova go, the post stays
f.online=false; run(3); assert(not stand.stands('nova') and not stand.stands('kasim') and stand.stands('raid desk'))
f.online=true
-- far away: gone
f.me={map=Cast.MAP,at={X=90000,Y=0,Z=0}}; run(1); assert(count()==0 and f.stored=='')
-- a part that is missing: said once, asked for again after SOON ticks, then each RETRY; Kaya's neighbours stand
at('kaya'); f.missing[Cast.of('kaya').mesh]=true
local before=#f.logs
run(Stand.SOON+Stand.RETRY+10)
local said=0 for i=before+1,#f.logs do if f.logs[i]:find('^no kaya') then said=said+1 end end
assert(said==1 and not stand.stands('kaya') and stand.stands('kasim'),said)
f.missing={}; run(Stand.RETRY+2); assert(stand.stands('kaya') and shown[#shown]=='N_Kaya_Wavehand',tostring(stand.stands('kaya'))..' '..tostring(shown[#shown]))
-- a build that raises: said, tried again
f.me=nil; run(1); assert(count()==0,'No EVE: gone')
f.fault='kaya'; at('kaya'); run(5); assert(not stand.stands('kaya')); f.fault=nil; run(Stand.SOON+3); assert(stand.stands('kaya'))
-- the map loaded again: its actors are no longer ours, new ones stand
alive={}; run(6); assert(stand.stands('kaya') and count()>1)
-- another map, sbo off
f.me.map='/game/e04'; run(1); assert(count()==0)
at('kaya'); run(6); f.off=true; run(1); assert(count()==0 and f.stored=='')
print('residents stand_test ok')
