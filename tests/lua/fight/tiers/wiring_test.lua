-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/wiring.lua through main.lua (fixture.lua): the module is on, its exports are set, sbo tiers is a word.
-- Without SP the page has no title and a tick writes no file. main/pass.lua ticks the traits' rows and asks them at the
-- title. The group's base is M.escalation.tier().
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['fight.tiers'],'fight.tiers is off')
assert(M.tiers~=Loader.STUB and M.tiers_page~=Loader.STUB)
for _,k in ipairs({'tick','installed','state','line','set','pay','force'}) do
    assert(type(rawget(M.tiers,k))=='function','tiers.'..k..' is not a function')
end
assert(type(M.commands.tiers)=='function','sbo tiers is not a word')
assert(M.tiers.installed()==false and M.tiers_page.title({tiers={title='World tiers'}})==nil)
M.tiers.tick()
-- The tier traits' rows (hurt.lua, export tiers_hurt): main/pass.lua ticks them at each 250 ms pass with sbo off's
-- flag. It asks them at the title only, with whether the save files are the coop ones.
local hurt=M.tiers_hurt
assert(hurt and hurt~=Loader.STUB and type(rawget(hurt,'tick'))=='function' and type(rawget(hurt,'title'))=='function'
    and type(rawget(hurt,'fire'))=='function' and type(rawget(hurt,'ready'))=='function')
local ticks,titles={},{}
hurt.tick=function(off) ticks[#ticks+1]=off end
hurt.title=function(shown,coop) titles[#titles+1]={shown,coop} end
quarter()
assert(#ticks==1 and ticks[1]==false,tostring(ticks[1]))
assert(#titles==0 or titles[#titles][1]==false,'no title')
at_title,saves_info=true,{saves='coop'}
quarter()
assert(#ticks==2 and titles[#titles][1]==true and titles[#titles][2]==true)
saves_info={saves='main'}
quarter()
assert(titles[#titles][1]==true and titles[#titles][2]==false)
at_title,saves_info=false,{}
-- the save's difficulty tier is the group's base; nothing while there is none
M.sp_world={installed=function() return true end,busy=function() end,tiers=function() return {} end,
    lines=function() return {tiers={},bosses={}} end}
M.link.status=function() return 'mod=x steamid=76561198000000000\nslot=coop index=1\n' end
M.link.mode=function() return 'none' end
local tier=2
M.escalation={tier=function() return tier end}
M.tiers.tick()
assert(M.tiers.line():find(', difficulty tier 2,',1,true),M.tiers.line())
tier=nil
M.tiers.tick()
assert(not M.tiers.line():find('difficulty',1,true),M.tiers.line())
-- on the Online save the base is the run's tier, a joined run's before her own, and the page has no title
local own,joined
M.escalation={tier=function() return 6 end,in_play=function() return own end,member=function() return joined end}
M.online=function() return true end
M.link.status=function() return 'slot=online index=0\n' end
M.tiers.tick()
assert(M.tiers.state().why=='no memory mission in play' and M.tiers.base()==0)
own={run='a',mission=1,tier=2}
M.tiers.tick()
assert(M.tiers.state().want=='on' and M.tiers.line():find('Online, difficulty tier 2,',1,true),M.tiers.line())
joined={run='b',mission=1,tier=3}
M.link.mode=function() return 'guest' end
M.tiers.tick()
assert(M.tiers.state().why=='waiting for the line of the host of the Coop session')
assert(M.tiers_page.title({tiers={title='World tiers'}})==nil)
M.online=function() return false end
assert(M.tiers_page.title({tiers={title='World tiers'}})=='World tiers')
io.stdout:write('fight.tiers wiring_test ok\n')
