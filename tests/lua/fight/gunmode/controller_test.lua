-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Gun mode notices a new controller on the game thread, over a fake UE4SS (fake.lua with its wrappers): neither its
-- wiring nor its start registers a NotifyOnNewObject (its callback runs Lua on the thread that builds the object). The
-- tick resets gun mode once for a controller at a new address. The first controller and the same one again do not
-- reset it. A lost controller is looked for once a second at most. The wiring's fallen() reads EVE's life state off the
-- native status line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fake=dofile('tests/lua/fight/gunmode/fake.lua')
-- The laser sight needs Niagara's objects, which the fake lacks: here a laser that draws nothing.
package.loaded['fight.gunmode.laser']=function() return function() end,function() end end
local clock=100
os.clock=function() return clock end
local function frames(gun,n) for _=1,n do clock=clock+1/60; gun.tick() end end

local w=Fake.new(); w.install()
local _,restore=Fake.ue4ss()
local finds=0
local ffo=FindFirstOf
FindFirstOf=function(c) finds=finds+1; return ffo(c) end
local notified=0
NotifyOnNewObject=function() notified=notified+1 end
RegisterHook=function() end

-- 1. The wiring builds and starts gun mode with no NotifyOnNewObject.
local M={off_modules={},print=function() end,tell=function() end,run=function() end}
local Mode,env=require('fight.gunmode.mode'),nil
local new=Mode.new
Mode.new=function(e) env=e; return new(e) end
require('fight.gunmode.wiring').new(M)
Mode.new=new
local gun=M.gun
assert(notified==0,'no NotifyOnNewObject: '..notified)

local resets=0
local reset=gun.new_controller
gun.new_controller=function(pc) resets=resets+1; return reset(pc) end
-- A controller built in a map load: at another address than the last one.
local down,fov=w.pc.IsInputKeyDown,w.pc.FOV
local function new_pc()
    local pc={full='SBPlayerController Test.PC_'..clock,Pawn=w.pawn,IsInputKeyDown=down,FOV=fov}
    pc.IsValid=function(o) return not o.dead end
    pc.GetAddress=function(o) return o end
    pc.GetFullName=function(o) return o.full end
    pc.GetFName=function(o) return {ToString=function() return o.full end} end
    return pc
end

-- 2. The first controller found is no new one: gun mode had none before it.
frames(gun,120)
assert(resets==0,'the first controller resets nothing: '..resets)

-- 3. A controller at a new address resets gun mode once. The same controller does not again.
w.pc.dead=true; w.pc=new_pc()
frames(gun,1)
assert(resets==1,'a new controller resets gun mode: '..resets)
assert(gun.state.give_back==true or gun.state.pause>clock,'its reset ran')
frames(gun,600)
assert(resets==1,'the same controller resets nothing: '..resets)

-- 4. A lost controller is looked for once a second at most. The next one resets gun mode again.
w.pc.dead=true; w.pc=nil
finds=0
frames(gun,180)
assert(finds<=4,'FindFirstOf once a second at most: '..finds)
assert(resets==1,'no controller resets nothing: '..resets)
w.pc=new_pc()
frames(gun,61)
assert(resets==2,'the next controller resets gun mode again: '..resets)
frames(gun,300)
assert(resets==2,'once for it: '..resets)

-- 5. A new controller built at the old one's freed address while no tick ran (a map load): the cached one stays valid
-- with a new name. Its name is read again once a second, so gun mode resets once.
w.pc.full='SBPlayerController Test.PC_reused'
frames(gun,61)
assert(resets==3,'a controller at the old address resets gun mode: '..resets)
frames(gun,300)
assert(resets==3,'once for it: '..resets)

-- 6. fallen(): the engine line's gun_life= 2 (Coma) to 5 (Destroy): a dead body's timer moves life 3 to 4 and 5 while
--    the death screen waits. Any other life, no word, no line or no link: false. A refused status read: nil.
assert(env.fallen()==false,'no link: not down')
local text
M.link={status=function() return text end}
for value,want in pairs({['2']=true,['3']=true,['4']=true,['5']=true,['0']=false,['1']=false,['6']=false,['23']=false}) do
    text='tiers=on\nengine=on me=234 gun_life='..value..' race_hold=0\nraid=idle'
    assert(env.fallen()==want,'life '..value)
end
for _,t in ipairs({'engine=on me=234 bike=ready','other=on gun_life=2','engine=on bike_life=2'}) do
    text=t
    assert(env.fallen()==false,'not down: '..t)
end
text=nil
assert(env.fallen()==nil,'a refused read says nothing')

restore()
print('gunmode controller: ok')
