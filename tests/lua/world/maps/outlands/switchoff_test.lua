-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' switch-off (world/maps/outlands/switchoff.lua) over a fake world: the first pass sweeps, then every D.SWEEP
-- s (8 passes); each sweep looks for SwitchOff.LOOKS classes not found yet, in turn, so all 48 are looked for in 6
-- sweeps, and for one only when the lookup went by the walk; each actor of a found class is switched off once, with one
-- line of counts by kind; an actor gone from its class's list is forgotten and one at the same address later is
-- switched off again; a class whose actors do not read is looked for again; a switch-off that raises is said; sbo off
-- puts back every actor still there and counts the gone ones; a map change forgets everything with no put-back.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local SwitchOff=require('world.maps.outlands.switchoff')
local D=require('world.maps.outlands.data')
assert(D.SWEEP==2 and SwitchOff.LOOKS==8 and #D.SWITCH_OFF==48)
local logs,looked,offs,backs
local loaded={} -- By class path: the class object the game has, or nil.
local lists={} -- By class object: its actors.
local broken={} -- By class object: its actors raise.
local off_error=nil
local gone={} -- By address: actors back() finds gone.
local route='soft path' -- How class() found or missed a class.
local world={
    class=function(path)
        looked[#looked+1]=path
        return loaded[path],route
    end,
    actors=function(c,name)
        assert(c.name==name,'The class\'s short name: '..tostring(name))
        if broken[c] then error('its class is gone',0) end
        return lists[c] or {}
    end,
    key=function(a) return a.address end,
    off=function(a)
        if off_error then error(off_error,0) end
        offs[#offs+1]=a.address
        return {actor=a}
    end,
    back=function(entry)
        if gone[entry.actor.address] then return false end
        backs[#backs+1]=entry.actor.address
        return true
    end,
}
local function class(i)
    local path=D.SWITCH_OFF[i].path
    local c={name=path:match('[^.]+$')}
    loaded[path]=c
    return c
end
local function fresh()
    logs,looked,offs,backs={},{},{},{}
    return SwitchOff.new({log=function(m) logs[#logs+1]=m end,world=world})
end
local function last() return logs[#logs] end
local function pass(s,n) for _=1,n or 1 do s.tick() end end

-- Two classes in the world before the first sweep: SB's triggers (1) and the vending machines (3).
local trig,vend=class(1),class(3)
lists[trig]={{address=0x10},{address=0x20}}
lists[vend]={{address=0x30}}
local s=fresh()
pass(s)
assert(#looked==8 and looked[1]==D.SWITCH_OFF[1].path and looked[8]==D.SWITCH_OFF[8].path,'Eight lookups a sweep')
assert(#offs==3 and last()=='switch-off: trigger 2, vending machine 1; 3 this stay',last())
assert(s.status()=='switch-off 3 actors, 2 of 48 classes found',s.status())
-- Nothing again before D.SWEEP s; the next sweep looks for the next eight and switches nothing twice.
pass(s,7)
assert(#looked==8 and #offs==3)
pass(s)
assert(#looked==16 and looked[9]==D.SWITCH_OFF[9].path and #offs==3 and #logs==1,'Nothing twice, no line')
-- A class found later: its actors at the next sweep. In turn every class is looked for within six sweeps.
local corpse=class(28)
lists[corpse]={{address=0x40}}
pass(s,8*4)
assert(#offs==4 and last()=='switch-off: corpse 1; 4 this stay',last())
local seen={}
for _,p in ipairs(looked) do seen[p]=true end
for _,c in ipairs(D.SWITCH_OFF) do assert(seen[c.path],c.path..' never looked for') end
-- A new actor of a known class, then one gone and a new one at its address: switched off.
lists[trig]={{address=0x10},{address=0x20},{address=0x50}}
pass(s,8)
assert(#offs==5 and offs[5]==0x50 and last()=='switch-off: trigger 1; 5 this stay',last())
lists[trig]={{address=0x10},{address=0x50}}
pass(s,8)
assert(#offs==5,'An actor gone is no new one')
lists[trig]={{address=0x10},{address=0x20},{address=0x50}}
pass(s,8)
assert(#offs==6 and offs[6]==0x20,'One at a forgotten address is switched off again')
-- A class whose actors do not read: said, then looked for again in turn.
broken[vend]=true
local before=#looked
pass(s,8)
assert(last()=='switch-off: a call failed: vending machine: its class is gone',last())
broken[vend]=nil
pass(s,8*6)
local again=0
for i=before+1,#looked do if looked[i]==D.SWITCH_OFF[3].path then again=again+1 end end
assert(again>=1,'The class is looked for again')
-- A switch-off that raises is said, and the actor is tried again at the next sweep.
lists[corpse]={{address=0x40},{address=0x60}}
off_error='SetActorTickEnabled: no such function'
pass(s,8)
assert(last()=='switch-off: a call failed: corpse: SetActorTickEnabled: no such function',last())
off_error=nil
pass(s,8)
assert(offs[#offs]==0x60 and last():find('^switch%-off: corpse 1;'),last())
-- sbo off: every actor still there back, the gone ones counted.
gone[0x10]=true
s.close('sbo off')
-- Known now: the triggers 0x10, 0x20 and 0x50, the vending machine 0x30, the corpses 0x40 and 0x60.
table.sort(backs)
assert(table.concat(backs,',')=='32,48,64,80,96' and last()=='switch-off: 5 actors back as they were, 1 gone (sbo off)',
    last())
assert(s.status()=='switch-off 0 actors, 0 of 48 classes found',s.status())
-- By the walk (the soft path not proven): one lookup a sweep.
s=fresh()
route='walk'
pass(s)
assert(#looked==1,'One walk a sweep')
pass(s,8)
assert(#looked==2 and looked[2]==D.SWITCH_OFF[2].path,'The next class at the next sweep')
route='soft path'
-- A map change: forgotten, nothing put back, the next sweep starts over.
s=fresh()
pass(s)
assert(#offs>0)
local n=#logs
s.forget()
assert(#backs==0 and #logs==n)
offs={}
pass(s)
assert(#offs==4,'Everything is switched off again after a forget')
print('outlands_switchoff_test ok')
