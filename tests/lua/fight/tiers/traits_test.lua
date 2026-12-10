-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/traits.lua: each trait behind its own switch (set, state), the ones that move an enemy off in a Coop
-- session; frenzy: a tier 1 enemy that leaves the list (it fell) speeds up the other tier 1 enemies within 20 m for
-- 6 s, at most once a second, then gives them their tier's speed back; stop() ends every frenzy. Fakes with neutral
-- names.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Traits=require('fight.tiers.traits')

local speeds -- by address: the last speed asked (false: the tier's)
local body={speed=function(a,mul) speeds[a.address]=mul or false return true end}
local function actor(address,x)
    return {address=address,at={X=x,Y=0,Z=0},K2_GetActorLocation=function(self) return self.at end}
end
local U={valid=function(o) return o~=nil and o.gone~=true and o or nil end,address=function(o) return o.address end}
local t,coop,logs
local function new()
    speeds,t,coop,logs={},100,false,{}
    return Traits.new({U=U,body=body,clock=function() return t end,coop=function() return coop end,
        eve=function() return nil end,random=function() return 0.5 end,log=function(m) logs[#logs+1]=m end})
end
local function rec(a,tier,listed) return {address=a.address,actor=a,tier=tier,boss=false,listed=listed} end

-- the switches: frenzy on by default; an unknown name refused
local tr=new()
assert(tr.on('frenzy'))
assert(tr.set('frenzy',false)==true and not tr.on('frenzy'))
assert(tr.set('x',true)==false)
assert(tr.state()=='traits: frenzy off')
tr.set('frenzy',true)
-- frenzy holds in a Coop session: it moves no enemy
coop=true
assert(tr.on('frenzy') and tr.state()=='traits: frenzy on')

-- frenzy: c falls (leaves the list); a (5 m) speeds up, b (30 m) and d (tier 2) do not
tr=new()
local a,b,c,d=actor(1,500),actor(2,3000),actor(3,0),actor(4,100)
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,true),rec(d,2,true)})
assert(next(speeds)==nil)
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,false),rec(d,2,true)})
assert(math.abs(speeds[1]-1.30*1.35)<1e-9 and speeds[2]==nil and speeds[4]==nil)
assert(logs[1]=='world tiers: frenzy: a tier 1 enemy fell, 1 nearby faster for 6 s',logs[1])
-- the same fall seen again: nothing more
speeds={}
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,false)})
assert(next(speeds)==nil)
-- 6 s later: the tier's speed back
t=t+6.1
tr.tick({rec(a,1,true),rec(b,1,true)})
assert(speeds[1]==false)
-- off: no frenzy
tr=new()
tr.set('frenzy',false)
tr.tick({rec(a,1,true),rec(c,1,true)})
tr.tick({rec(a,1,true),rec(c,1,false)})
assert(next(speeds)==nil)
-- two falls within a second: one frenzy
tr=new()
local e=actor(5,200)
tr.tick({rec(a,1,true),rec(c,1,true),rec(e,1,true)})
tr.tick({rec(a,1,true),rec(c,1,false),rec(e,1,true)})
speeds={}
t=t+0.5
tr.tick({rec(a,1,true),rec(e,1,false)})
assert(next(speeds)==nil)
-- a freed actor that left the list did not fall in sight: no frenzy
tr=new()
local g=actor(6,0)
tr.tick({rec(a,1,true),rec(g,1,true)})
g.gone=true
tr.tick({rec(a,1,true),rec(g,1,false)})
assert(next(speeds)==nil)
-- stop(): every frenzy ends at once
tr=new()
tr.tick({rec(a,1,true),rec(c,1,true)})
c.gone=nil
tr.tick({rec(a,1,true),rec(c,1,false)})
speeds={}
tr.stop()
assert(speeds[1]==false)

print('traits_test ok')
