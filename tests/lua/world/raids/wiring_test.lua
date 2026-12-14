-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/wiring.lua through main.lua (fixture.lua): the module is on, its exports are set, sbo raid is a word.
-- Without SP the page has no title, the kiosk no hint and a tick goes through.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['world.raids'],'world.raids is off')
assert(M.raid~=Loader.STUB and M.raid_page~=Loader.STUB and M.raid_kiosk~=Loader.STUB)
for _,k in ipairs({'tick','go','leave','state','status'}) do
    assert(type(rawget(M.raid,k))=='function','raid.'..k..' is not a function')
end
for _,k in ipairs({'hint','press'}) do
    assert(type(rawget(M.raid_kiosk,k))=='function','raid_kiosk.'..k..' is not a function')
end
assert(type(M.commands.raid)=='function','sbo raid is not a word')
assert(M.raid_page.title({raids={title='Raid bosses'}})==nil and M.raid_kiosk.hint()==nil)
M.raid.tick()
assert(M.raid.state().phase=='idle')
-- the gap rule through core/effect.lua: the test boss two tiers above EVE. No row is asked before the native part says
-- the raidgap batch is in, none without EVE's GUID, then the three rows of that gap; nothing while closed
local Effect,asked=require('core.effect'),{}
local target='no EVE in the world'
Effect.target=function() if target then return nil,target end return 77,'pc' end
Effect.apply=function(pc,guid,id) asked[#asked+1]=pc..' '..guid..' '..id end
FindAllOf=function() return nil end -- no boss bar and no SBCharacter in this world
local status='slot=coop index=1 marker=none saves=coop\n'
M.link.status=function() return status end
M.link.mode=function() return 'none' end
M.ask=function() return function() return true end end
M.kit.paused=function() return false end
local me=bt.me
bt.me={map=require('core.worlds').WasteLandA,at={X=0,Y=0,Z=0}}
local words={}
M.tell=function(f) words[#words+1]=f({raids={near='near',gap2='gap2'}}) end
local tier=1
M.escalation={tier=function() return tier end,beaten=function() error('the test boss raises nothing') end}
assert(M.commands.raid('try','raven','3'))
local function pass(line) status='slot=coop index=1 marker=none saves=coop\n'..line clock=clock+2 M.raid.tick() end
for _=1,3 do pass('raid=asked why=none tier=3') end
pass('raid=up why=none tier=3 guid=5'); pass('raid=up why=none tier=3 guid=5')
assert(words[1]=='near' and words[2]=='gap2' and #asked==0,table.concat(words,' '))
pass('raid=up why=none tier=3 guid=5\nraidgap=rows asks=1'); assert(#asked==0)
target=nil
pass('raid=up why=none tier=3 guid=5\nraidgap=rows asks=1')
assert(table.concat(asked,',')=='pc 77 9103004,pc 77 9103005,pc 77 9103006',table.concat(asked,','))
tier=nil; pass('raid=up why=none tier=3 guid=5\nraidgap=rows asks=1'); assert(#asked==3)
M.commands.raid('try','off'); M.escalation=nil; bt.me=me
io.stdout:write('world.raids wiring_test ok\n')
