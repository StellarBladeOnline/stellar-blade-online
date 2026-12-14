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
for _,k in ipairs({'tick','go','leave','state','status','tier'}) do
    assert(type(rawget(M.raid,k))=='function','raid.'..k..' is not a function')
end
for _,k in ipairs({'hint','press'}) do
    assert(type(rawget(M.raid_kiosk,k))=='function','raid_kiosk.'..k..' is not a function')
end
assert(type(M.commands.raid)=='function','sbo raid is not a word')
assert(M.raid_page.title({raids={title='Raid bosses'}})==nil and M.raid_kiosk.hint()==nil)
M.raid.tick()
assert(M.raid.state().phase=='idle')
-- tier: the tier of the boss that is up on the native raid line, whichever flow asked for it; nil else
assert(M.raid.tier()==nil)
local was=status_text
status_text=was..'raid=up why=none tier=5 guid=9 hp=100 killer=0 by=0 world=1 guid2=0 asks=1\n'
assert(M.raid.tier()==5)
status_text=was..'raid=killed why=none tier=5 guid=9 hp=0 killer=1 by=1 world=1 guid2=0 asks=1\n'
assert(M.raid.tier()==nil)
status_text=was
io.stdout:write('world.raids wiring_test ok\n')
