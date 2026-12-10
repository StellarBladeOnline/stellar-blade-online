-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The menu shield's wiring through main.lua (fixture.lua): online/session/wiring.lua hands online/session/shield.lua
-- the kit's held menu (read with the kit off too), a Coop session (the link's host, not Online), SP's run (its party
-- export) and sbo off. main/pass.lua ticks it every 250 ms, after sbo off too.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M -- main.lua's state table, as main.lua hands it to the loader.
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
local Shield=require('online.session.shield')
local new,o,ticks=Shield.new,nil,0
Shield.new=function(opts) o=opts; return {tick=function() ticks=ticks+1 end} end
load_main(true)
Shield.new,Loader.run=new,run
assert(o and M.menu_shield,'no menu shield')
-- Held: the kit's menu_held, also with the kit off.
assert(o.held()==false)
kit_held=true; assert(o.held()==true,'a held SB menu')
kit_off=true; assert(o.held()==true,'a held SB menu with the kit off'); kit_off,kit_held=false,false
-- A Coop session: the link's host, never in Online.
assert(o.coop()==false,'no session')
fake_link.host=function() return {id='9'} end
assert(o.coop()==true,'a Coop session')
local online=M.online
M.online=function() return true end
assert(o.coop()==false,'Online')
M.online=online
fake_link.host=function() return nil end
-- SP's run: its party export's in_run.
local party=M.sp_party
M.sp_party={in_run=function() return true end}
assert(o.sp_run()==true,'an SP run')
M.sp_party={in_run=function() return false end}
assert(o.sp_run()==false)
M.sp_party=party
assert(o.off()==false)
-- main/pass.lua's 250 ms loop ticks it, after sbo off too.
local n=ticks
quarter(); assert(ticks==n+1,'not ticked by the pass')
M.off=true; quarter(); assert(ticks==n+2,'not ticked after sbo off'); assert(o.off()==true)
M.off=false
io.stdout:write('online/session/wiring_shield_test ok\n')
