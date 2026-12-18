-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The notices' wiring (online/notices/wiring.lua) over the main fixture, with a fake view of the sanction card: the card
-- of online.entry's entry_card export (a call of the Online flow refused for a ban) reaches the card's watch and shows
-- once, with no hold; none while the export gives none.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M -- main.lua's state table, as main.lua hands it to the loader.
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
local shown={}
local view={is_open=function() return false end,shown=function() return nil end,pressed=function() return nil end,
    show=function(c,hold,id) shown[#shown+1]={card=c,hold=hold,id=id} end,hide=function() end,slow=function() end,
    stop=function() end}
M.sanction_card.made(view)
M.entry_card=function() return nil end
M.notices_tick()
assert(#shown==0,'no card while entry_card gives none')
local CARD={n=1,kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='Speed hack'}
M.entry_card=function() return CARD end
M.notices_tick()
assert(#shown==1 and shown[1].card==CARD and shown[1].id=='entry 1' and shown[1].hold==false)
view.shown=function() return 'entry 1' end
M.notices_tick()
assert(#shown==1,'shown once')
