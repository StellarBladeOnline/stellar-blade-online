-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/wiring.lua through main.lua (fixture.lua): on, its exports set, sbo tour a word, its page the Modes tab's
-- first and its spot the last asked. Then the chain over the game's signals on a coop save, the Online save, and the
-- player's own save, where nothing shows.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['online.tour'],tostring(M.off_modules['online.tour']))
assert(type(M.commands.tour)=='function' and M.SPOTS[#M.SPOTS]=='tour_spot')
for _,k in ipairs({'hint','press'}) do assert(type(rawget(M.tour_spot,k))=='function',k) end
local status='slot=main index=0 marker=none saves=main\n'
local files={}
M.link.status=function() return 'mod=x steamid=7656\n'..status end
M.link.read_file=function(n) return files[n] end
M.link.write_file=function(n,t) files[n]=t; return true end
local said={}
M.tell=function(f) said[#said+1]=f(W) end
local shown={}
M.character_creator={is_open=function() return shown.character end}
M.closet_equip={shown=function() return shown.closet end}
M.gun={out=function() return shown.gun end,key=function() return 'G' end}
local function play(id) shown[id]=true; M.tour.tick(); shown[id]=nil; M.tour.tick() end
M.tour.tick(); assert(M.tour_page.title(W)==nil,'the player\'s own save has no guide')
status='slot=coop index=2 marker=none saves=coop\n'
M.tour.tick(); assert(M.tour_page.title(W)==W.tour.title)
for _,r in ipairs(M.tour_page.rows(W)) do if r.id=='start' then r.select() end end
assert(said[1]=='Lily: '..W.tour.quests.character.say,said[1])
play('character'); play('closet')
assert(files['sbo-tour-7656-2.txt']:find('at=wheel done=character,closet',1,true),files['sbo-tour-7656-2.txt'])
-- the words name her own key
for _,r in ipairs(M.tour_page.rows(W)) do
    if r.id=='now' then
        local _,how=r.select()
        assert(how=='Hold F1, or hold D-pad Right on a controller.',how)
    end
end
-- each quest has a system and a signal: no error on any of them
M.sp_tour={installed=function() return true end,pay=function(n) return 65 end}
M.chat={active=function() return true end}
M.box={is_open=function() return shown.chat end}
M.sp_menu={is_open=function() return shown.clerk end,on=function(id) return id=='rewards' and shown.seeds end}
M.functions={is_open=function() return shown.wheel==true end}
for _,id in ipairs({'wheel','chat','gun','clerk','seeds'}) do play(id); clock=clock+6 end
assert(files['sbo-tour-7656-2.txt']:find('at=story done=character,closet,wheel,chat,gun,clerk,seeds owed=0',1,true),
    files['sbo-tour-7656-2.txt'])
local paid=0
for _,s in ipairs(said) do if s=='Lily: '..W.tour.paid:format(15,65) then paid=paid+1 end end
assert(paid==1)
-- the Online save has a chain of its own
status='slot=online index=0 marker=none saves=online\n'; M.tour.tick()
assert(M.tour_page.title(W)==W.tour.title and files['sbo-tour-7656-online.txt']==nil)
assert(select(2,M.commands.tour()):find('state=new',1,true))
M.off=true; M.tour.tick(); assert(M.tour_page.title(W)==nil)
io.stdout:write('tour_wiring_test ok\n')
