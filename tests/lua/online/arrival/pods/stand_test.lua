-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/stand.lua with fake actors: nothing far away, one pod a pass within 150 m, gone past 160 m, the
-- same four places as the fall's ends, a mesh that is late, a new world, a pod that cannot be made and the store.
-- Then through main.lua: only on the Online save in SBO Xion, away while a fall is on, in the place of the fallen pods
-- after it, away after sbo arrival pods clear.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fall=require('online.arrival.pods.fall')
local Pods=require('online.arrival.pods.pods')
local Stand=require('online.arrival.pods.stand')
local OWN=Fall.PODS[1].at
local f
local function fake()
    f={made={},logs={},asks=0,mem={}}
    f.stand=Stand.new({log=function(m) f.logs[#f.logs+1]=m end,
        player={her=function() return {GetWorld=function() return 'world' end} end},
        load=function(path) f.asks=f.asks+1; if f.late==path then return f.how end return {} end,
        actors={same=function(a) return not a.gone and a or nil end,
            spawn=function(world,at,turn,look)
                if f.fails then error('no actor',0) end
                assert(world=='world' and look.static)
                local d={path='Pod'..#f.made+1,at=at,turn=turn,look=look.path}
                d.actor=d
                f.made[#f.made+1]=d
                return d
            end,
            remove=function(d) d.gone=true end},
        crater=function(d,i,hidden)
            assert(not hidden and d==f.made[#f.made]) d.crater=i d.dug=0
            return {build=function() assert(not d.gone) d.dug=d.dug+1 return d.dug>=2 end}
        end,
        store={load=function() return f.stored end,save=function(p) f.stored=p end,clear=function() f.stored=nil end}})
end
local function off(cm) return {X=OWN.X+cm,Y=OWN.Y,Z=OWN.Z} end
local function left() local n=0 for _,d in ipairs(f.made) do if not d.gone then n=n+1 end end return n end
local function ticks(n,at) local r for _=1,n do r=f.stand.tick(at) end return r end
assert(Stand.NEAR==15000 and Stand.FAR==16000)
fake()
assert(ticks(9,off(15001))==true and f.asks==0 and #f.made==0,'far away it costs nothing')
assert(not f.stand.own())
for i=1,4 do assert(ticks(1,off(14999))==false and #f.made==i and f.stand.own(),'one a pass, the own one first') end
for i=1,4 do assert(ticks(1,off(14999))==false and f.made[i].dug==1,'then a crater a pass') end
assert(ticks(1,off(14999))==true and #f.made==4)
for i,p in ipairs(Fall.PODS) do
    local d=f.made[i]
    local where,turn=Fall.stands(p)
    assert(d.crater==i and d.at.Z==where.Z and d.at.X==where.X and d.turn.Pitch==turn.Pitch and d.turn.Yaw==p.yaw and d.look==(p.opens and Pods.OPEN or Pods.CLOSED))
end
assert(select(2,f.stored:gsub('Pod','Pod'))==4)
local asks=f.asks
assert(ticks(9,off(15999))==true and left()==4 and f.asks==asks,'they stay up to 160 m')
assert(ticks(1,off(16001))==true and left()==0 and f.stored==nil and not f.stand.own())
ticks(9,off(15500)); assert(#f.made==4,'150 m again'); ticks(9,off(0)); assert(left()==4 and #f.made==8)
assert(ticks(1,nil)==false and left()==0)
-- a late mesh holds back its own pod only; said once
fake(); f.late,f.how=Pods.OPEN,false; assert(ticks(6,off(0))==false and #f.made==3 and #f.logs==0)
f.how=nil; ticks(3,off(0)); assert(#f.logs==1 and f.logs[1]:find('DropPod_Open_Static is late',1,true))
f.late=nil; ticks(5,off(0)); assert(ticks(1,off(0))==true and #f.made==4)
-- the world went: made again there
for _,d in ipairs(f.made) do d.gone=true end; ticks(4,off(0)); assert(left()==4 and #f.made==8)
-- one that cannot be made: said once, no more try until they are not wanted
fake(); f.fails=true; assert(ticks(4,off(0))==false and f.asks==1 and #f.logs==1 and f.logs[1]=='standing pods: no actor')
f.fails=nil; ticks(4,off(0)); assert(#f.made==0); ticks(1,nil); ticks(4,off(0)); assert(#f.made==4)
-- the store says which one is open, for the sweep after a Lua reload (Pods.sweeper)
fake(); ticks(4,off(0)); assert(select(2,f.stored:gsub('%*',''))==1 and f.stored:find('*Pod1',1,true),f.stored)

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
local fall={on=false,over=false,clears=0}
Pods.new=function()
    return {play=function() fall.on=true end,is_on=function() return fall.on end,over=function() return fall.over end,
        frame=function() end,tick=function() end,
        clear=function() fall.on,fall.over,fall.clears=false,false,fall.clears+1 end}
end
local at,all
Stand.new=function() return {tick=function(x) at=x return x~=nil and all end,own=function() return at~=nil end} end
local store=fake_link.store
fake_link.store=function(name) -- No pod of an earlier Lua load.
    return name:find('^sbo%-arrival') and {load=function() end,save=function() end,clear=function() end} or store(name)
end
load_main(true)
local online=true
M.online=function() return online end
local place={X=1,Y=2,Z=3}
bt.me={map='/game/sbo_world/xion_p',at=place}
local function tick() at=nil; M.arrival.tick() return at end
assert(tick()==place); online=false; assert(tick()==nil,'the Online save only'); online=true
bt.me.map='/game/x'; assert(tick()==nil); bt.me.map='/game/sbo_world/xion_p'
M.commands.arrival('pods'); assert(tick()==nil,'away while the pods fall')
fall.over=true; assert(tick()==place and fall.on,'the fallen ones wait for them')
all=true; assert(tick()==place and not fall.on,'then they go'); local n=fall.clears; tick(); assert(fall.clears==n)
M.commands.arrival('pods','clear'); assert(tick()==nil and tick()==nil,'cleared by hand')
M.commands.arrival('pods'); fall.over=true; assert(tick()==place)
M.commands.arrival('pods','clear'); bt.me.map='/game/x'; tick(); bt.me.map='/game/sbo_world/xion_p'
assert(tick()==place,'back after another map')
sbo('off'); assert(tick()==nil,'sbo off')
