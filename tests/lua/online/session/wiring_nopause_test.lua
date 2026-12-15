-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- no_pause's ask through main.lua (fixture.lua): main/pass.lua asks the native part nopause on only while
-- online/session/wiring.lua's nopause_shared holds. In a Coop session that needs a member past the handshake on our
-- map, read from her ghost (slot 0: the puppet's her_map) against core/where.lua's me(). A pair on two maps asks off
-- on this PC. It asks on again when they meet. Online and no session ask on as before.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M -- main.lua's state table, as main.lua hands it to the loader.
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
Loader.run=run
assert(M.nopause_shared,'no nopause_shared')
local function last() return nopause_asks[#nopause_asks] end
-- No session: on, as the setting says.
quarter(); assert(last()=='nopause on','no session: '..tostring(last()))
-- Hosting a Coop session with her on our map (yours and hers are /game/e04): still on, nothing asked again.
local asks=#nopause_asks
link_mode='host'
fake_link.members=function() return {{id='9',slot=0,linked=true,name='Kaanta'}} end
quarter(); assert(#nopause_asks==asks,'asked again on the same map')
-- She loads another map: off. She comes back: on.
her_map_v='/game/e07'; quarter(); assert(last()=='nopause off' and #nopause_asks==asks+1,tostring(last()))
her_map_v=nil; quarter(); assert(last()=='nopause off' and #nopause_asks==asks+1,'her map unknown')
her_map_v='/game/e04'; quarter(); assert(last()=='nopause on' and #nopause_asks==asks+2,tostring(last()))
-- Online: on whatever her map.
her_map_v='/game/e07'
local online=M.online
M.online=function() return true end
quarter(); assert(last()=='nopause on' and #nopause_asks==asks+2,'Online')
M.online=online
quarter(); assert(last()=='nopause off','back in the Coop session')
-- no_pause=off: off on the same map too.
her_map_v='/game/e04'; M.settings.no_pause=false
quarter(); assert(last()=='nopause off','the setting off')
M.settings.no_pause=true; quarter(); assert(last()=='nopause on')
link_mode,her_map_v='none','/game/e04'
fake_link.members=function() return {} end
io.stdout:write('online/session/wiring_nopause_test ok\n')
