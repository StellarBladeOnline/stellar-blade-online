-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/wiring.lua through main.lua (fixture.lua): the sp_world export fight.tiers reads has installed,
-- lines, tiers, pay and busy as functions; the sp_raid export world.raids reads has its ten functions. Its arena
-- refuses a bad tier with nil and why. The sp_menu export is SP's own menu: open_screen and sbo ui reset reach it, the
-- page's first row opens it, a menu error never stops the frame export. SP's scripts get the kit's menu_held, false
-- while the kit has none. The SP clerk and its picks watcher wait while an SB menu is held (no_pause), as in a pause.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M -- main.lua's state table, as main.lua hands it to the loader.
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
local Host=require('online.modes.sp.legacy.host')
local host_start,legacy_o=Host.start
local legacy
Host.start=function(o) legacy_o,legacy=o,host_start(o) return legacy end
local Clerk,Picks=require('online.modes.sp.xion.clerk'),require('core.picks')
local clerk_new,watcher,clerk_o,picks_o=Clerk.new,Picks.watcher
Clerk.new=function(o) clerk_o=o; return clerk_new(o) end
Picks.watcher=function(o) picks_o=o; return watcher(o) end
local Economy=require('online.modes.sp.economy.economy')
local economy_new,sp_here=Economy.new,false -- sp_here: Survival Protocol reads as installed.
Economy.new=function(o)
    local e=economy_new(o)
    local installed=e.installed
    e.installed=function() return sp_here or installed() end
    return e
end
local Trip,Notice=require('online.modes.sp.run.run'),require('online.modes.sp.ui.notice')
local trip_new,notice_new,trip,trip_o,notice_o=Trip.new,Notice.new,nil,nil,nil
local Cards,Row=require('online.modes.sp.cards.cards'),require('online.modes.sp.ui.cards')
local cards_new,row_new,cards_o,cards,row_o=Cards.new,Row.new,nil,nil,nil
Cards.new=function(o) cards_o,cards=o,cards_new(o) return cards end
Row.new=function(o) row_o=o return row_new(o) end
Trip.new=function(o) trip_o,trip=o,trip_new(o) return trip end
Notice.new=function(o) notice_o=o return notice_new(o) end
local SpMenu=require('online.modes.sp.ui.menu')
local menu_new,menu_o=SpMenu.new,nil
SpMenu.new=function(o) menu_o=o return menu_new(o) end
load_main(true)
SpMenu.new=menu_new
Host.start,Clerk.new,Picks.watcher,Economy.new=host_start,clerk_new,watcher,economy_new
Trip.new,Notice.new,Cards.new,Row.new=trip_new,notice_new,cards_new,row_new
-- wiring_sp_clerk_held: the clerk's page waits and its picks watcher looks as on a game screen while an SB menu is held
-- with the world running on (no_pause), also with the kit off.
do
    local kit=M.kit
    local paused,held=false,false
    M.kit={paused=function() return paused end,menu_held=function(always) return held and always==true end}
    assert(clerk_o.paused()==false and picks_o.paused()==false)
    held=true
    assert(clerk_o.paused()==true,'the clerk opens a page over a held SB menu')
    assert(picks_o.paused()==true,'the picks watcher reads no game screen under a held SB menu')
    held,paused=false,true
    assert(clerk_o.paused()==true and picks_o.paused()==true)
    M.kit=kit
end
-- wiring_sp_menu_held: an SB menu held while the world runs on (the kit's menu_held) reaches SP's scripts. A kit with
-- no menu_held, or no kit, reads false.
assert(legacy_o and type(legacy_o.menu_held)=='function','SP\'s scripts get no menu_held')
do
    local kit=M.kit
    M.kit=nil
    assert(legacy_o.menu_held()==false,'no kit: a menu reads as held')
    M.kit={}
    assert(legacy_o.menu_held()==false,'a kit with no menu_held: a menu reads as held')
    local held=true
    M.kit={menu_held=function(always) return held and always==true end} -- (read with the kit off too)
    assert(legacy_o.menu_held()==true,'the kit\'s held menu is not read')
    held=false
    assert(legacy_o.menu_held()==false,'a menu reads as held after the kit let go')
    M.kit=kit
end
local w=M.sp_world
assert(w~=Loader.STUB,'sp_world is the stub: online.modes.sp is off')
for _,k in ipairs({'installed','lines','tiers','pay','busy'}) do
    assert(type(rawget(w,k))=='function','sp_world.'..k..' is not a function')
end
local r=M.sp_raid
assert(r~=Loader.STUB,'sp_raid is the stub: online.modes.sp is off')
for _,k in ipairs({'list','points','keys','pay','spend','busy','leave_xion','left','arena','result'}) do
    assert(type(rawget(r,k))=='function','sp_raid.'..k..' is not a function')
end
-- fight.classes' view (sp_class): the wallet, the respec spend and busy.
local c=M.sp_class
assert(c~=Loader.STUB,'sp_class is the stub: online.modes.sp is off')
for _,k in ipairs({'points','spend','busy'}) do
    assert(type(rawget(c,k))=='function','sp_class.'..k..' is not a function')
end
local id,why=r.arena(9)
assert(id==nil and why=='the tier is a whole number from 1 to 6',tostring(why))
-- wiring_sp_data_check: a run waits for SP's rows batches (no sp1 line here) and its condition pak's three files.
id,why=r.arena(1)
local PAKS='zSBO_SPConditions_P.pak missing, zSBO_SPConditions_P.ucas missing, zSBO_SPConditions_P.utoc missing'
assert(id==nil and why:find('data is not ready (the rows (no sp1 line) missing, '..PAKS..')',1,true),tostring(why))
-- wiring_sp_pak_files: the condition pak is ~mods\SurvivalProtocolConditions\zSBO_SPConditions_P.*. SP's own
-- RoguelikeMode_P.ucas in ~mods over 1 MB (its 14 full tables) is a reason to refuse. The condition-only one is not.
local real_open=io.open
local function with_files(files)
    io.open=function(path,mode)
        for tail,size in pairs(files) do
            if path:sub(-#tail)==tail and path:find('\\Content\\Paks\\~mods\\',1,true) then
                return {close=function() end,seek=function() return size end}
            end
        end
        return real_open(path,mode)
    end
    local fine,id,said=pcall(r.arena,1)
    io.open=real_open
    assert(fine,id)
    return said,id
end
local NEW={['~mods\\SurvivalProtocolConditions\\zSBO_SPConditions_P.pak']=10,
    ['~mods\\SurvivalProtocolConditions\\zSBO_SPConditions_P.ucas']=253514,
    ['~mods\\SurvivalProtocolConditions\\zSBO_SPConditions_P.utoc']=10}
local SET_ASIDE="SP's old tables pak RoguelikeMode_P is in ~mods: set it aside (SBO adds SP's rows itself)"
why=with_files(NEW) -- New pak present: only the rows (none in this fixture) are named.
assert(why:find('data is not ready (the rows (no sp1 line) missing)',1,true),tostring(why))
why=with_files({['~mods\\RoguelikeMode_P.ucas']=253514}) -- Condition-only old pak alone: harmless.
assert(why:find(PAKS..')',1,true) and not why:find('set it aside',1,true),tostring(why))
local big={['~mods\\RoguelikeMode_P.ucas']=6*1024*1024}
for k,v in pairs(NEW) do big[k]=v end
why=with_files(big) -- SP's full tables pak: the set-aside reason.
assert(why:find('data is not ready (the rows (no sp1 line) missing, '..SET_ASIDE..')',1,true),tostring(why))
assert(io.open==real_open)
-- wiring_sp_data_ready: every rows batch in and the new pak present: the data check passes (tables() is nil).
local status_was=status_text
local lines={}
for _,b in ipairs(require('online.modes.sp.rows.rows').LIST) do
    lines[#lines+1]=b.word..'=rows added='..#b.rows..'/'..#b.rows..'\n'
end
status_text=status_was..table.concat(lines)
local said_ready=with_files(NEW)
assert(not tostring(said_ready):find('data is not ready',1,true),tostring(said_ready))
-- wiring_sp_aggro: SP's scripts hear that the aggro order's rows are in once a tick saw them.
assert(legacy_o.aggro()==false,'the aggro order is on without its rows')
status_text=status_text..'spaggro=rows added=2/2\n'
M.sp.tick()
assert(legacy_o.aggro()==true,'the aggro order never comes on')
-- wiring_sp_foes: the enemies by address with their GUID, charId and half health and EVE's frost, once the strains'
-- rows are in. Nothing while the native part reads none and after sbo off.
status_text=status_text..'spfoes=in frost=1 7ff61000.4294967295.985040102.1.1593020001.2 1a0.12.9.0.0.0\n'
M.sp.tick()
assert(legacy_o.foes()==nil,'the strains are on without their rows')
status_text=status_text..'strains=rows added=6/6\n'
M.sp.tick()
local seen=legacy_o.foes()
assert(seen and seen.frost==true and seen.foes[0x7ff61000].guid==4294967295 and seen.foes[0x7ff61000].char==985040102
    and seen.foes[0x7ff61000].low==true and seen.foes[0x1a0].guid==12 and seen.foes[0x1a0].low==false,'the enemies are misread')
-- wiring_sp_arrive: the same enemies with their EventSpawnId and SpawnIndex, only once the arrivals' rows are in.
assert(legacy_o.arrive()==nil,'the arrivals are on without their rows')
status_text=status_text..'arrive=rows added=5/5\n'
M.sp.tick()
seen=legacy_o.arrive()
assert(seen and seen.foes[0x7ff61000].guid==4294967295 and seen.foes[0x7ff61000].spawn==1593020001
    and seen.foes[0x7ff61000].index==2 and seen.foes[0x1a0].spawn==0,'the spawn keys are misread')
status_text=status_text:gsub('spfoes=in[^\n]*','spfoes=in frost=0')
M.sp.tick()
seen=legacy_o.foes()
assert(seen and seen.frost==false and next(seen.foes)==nil,'an empty arena is no reading')
status_text=status_text:gsub('spfoes=in[^\n]*','spfoes=idle')
M.sp.tick()
assert(legacy_o.foes()==nil,'old enemies stay')
status_text=status_was
-- wiring_exports_sp_party
local p=M.sp_party
assert(p~=Loader.STUB,'sp_party is the stub: online.modes.sp is off')
for _,k in ipairs({'n','in_run','wave','party','tier','all_down','absent','public_run','list_word'}) do
    assert(type(rawget(p,k))=='function','sp_party.'..k..' is not a function')
end
assert(p.n()==1 and p.in_run()==false and p.wave()==nil and p.party()==0 and p.tier()==nil)
assert(p.absent('1')==false and p.public_run()==false and p.list_word()==nil)
-- wiring_exports_sp_menu: SP's own menu is the export, not the stub; main/base.lua's open_screen hands it the keys
-- while it is open (nothing else open), not while closed; sbo ui reset closes it.
local m=M.sp_menu
assert(m~=Loader.STUB,'sp_menu is the stub: online.modes.sp is off')
for _,k in ipairs({'open','close','stop','is_open','nav','tick'}) do
    assert(type(rawget(m,k))=='function','sp_menu.'..k..' is not a function')
end
assert(m.is_open()==false and M.open_screen()~=m)
local is_open,close,closed=m.is_open,m.close,0
m.is_open=function() return true end
assert(M.open_screen()==m,'open_screen does not route to the open SP menu')
m.close=function() closed=closed+1 end
M.ui_reset()
assert(closed==1,'sbo ui reset did not close the SP menu')
m.is_open,m.close=is_open,close
-- wiring_end_page_clears_fail: SP's fail screen lies above SBO's end page, so it goes when the page comes on screen.
do
    local was,cleared=legacy.env,0
    legacy.env={rlEndPageShown=function() cleared=cleared+1 error('SP') end}
    menu_o.shown()
    assert(cleared==1,'the fail screen stays over the end page')
    legacy.env=was
    local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
    assert(f:read('a'):find('function rlEndPageShown() if ann then ann.hide() end end',1,true))
    f:close()
    menu_o.shown()
end
-- A closed menu opened out of the game world refuses with why and the player's words.
local ok,why,shown=m.open('rewards')
assert(ok==false and type(why)=='string' and type(shown)=='string',tostring(why))
assert(M.sp_frame()==nil) -- The frame export runs SP's loops and the menu's tick without raising.
-- wiring_page_opens_sp_menu: the page's first row closes the SBO menu; SP's menu opens on PROTOCOL at the next frame
-- once the SBO menu is closed. A menu tick that raises never stops the frame export.
local open,tick=m.open,m.tick
local tabs={}
m.open=function(tab) tabs[#tabs+1]=tab; return true end
local row=M.sp_page.rows(require('ui.text').en)[1]
assert(row.id=='sp_menu',tostring(row.id))
assert(row.select()==true and #tabs==0)
M.sp_frame()
assert(tabs[1]=='protocol' and #tabs==1,table.concat(tabs,','))
M.sp_frame()
assert(#tabs==1,'the page open ran twice')
-- wiring_wheel_opens_sp_menu: the function wheel's slot 6 (export sp_wheel) is Survival Protocol while SP is
-- installed. Its run says nothing (shown false); SP's menu opens on PROTOCOL once the wheel gave the input back.
local entry=M.sp_wheel
assert(entry~=Loader.STUB,'sp_wheel is the stub: online.modes.sp is off')
local en=require('ui.text').en
assert(entry.title(en)==(M.sp.installed() and 'Survival Protocol' or nil),tostring((entry.title(en))))
local kit,holding=M.kit,true
M.kit=setmetatable({holding=function() return holding end},{__index=kit or {}})
tabs={}
local ran,said,shown=entry.run('pad')
assert(ran==true and type(said)=='string' and shown==false,tostring(said))
M.sp_frame()
assert(#tabs==0,'opened while the wheel holds the input')
holding=false
M.sp_frame()
M.sp_frame()
assert(tabs[1]=='protocol' and #tabs==1,table.concat(tabs,','))
M.kit=kit
m.tick=function() error('menu tick boom') end
assert(pcall(M.sp_frame),'a menu error stopped the frame export')
m.open,m.tick=open,tick
-- wiring_off_stops_sp_menu: main/frame.lua skips M.sp_frame after sbo off; M.sp.tick (each 250 ms, after sbo off
-- too) stops SP's menu then. A later open refuses with sbo off's why.
M.off=true
pcall(M.sp.tick)
local ok,why=m.open('rewards')
assert(m.is_open()==false and ok==false and why=='sbo off is active until the game restarts',tostring(why))
-- wiring_the_group: in a run a linked member whose vitals carry its party id has a line on screen and a row on the end
-- page.
do
    local was=M.off
    M.off=false
    local state,party,members,vitals,on=trip.state,trip.party,M.link.members,M.link.vitals,'run'
    trip.state=function() return {phase=on,run='R1',party='R1'} end
    trip.party=function() return on=='run' and 77 or 0 end
    M.link.members=function() return {{id='11',slot=1,name='Ada',linked=true}} end
    M.link.vitals=function() return {hp=50,max_hp=100,life=2,party=77} end
    M.sp.tick()
    local l=notice_o.party()
    assert(#l==1 and l[1].name=='Ada' and l[1].hp==50 and trip_o.members()[1].key=='fight')
    assert(trip_o.host_left()==not M.sp.status.linked)
    on='idle'; M.sp.tick(); assert(#notice_o.party()==0)
    trip.state,trip.party,M.link.members,M.link.vitals=state,party,members,vitals
    M.off=was
end
-- wiring_cards: the cards come from SP's own scripts through the relay's pass and go on through them. A line of the vote
-- reaches them, sbo off takes them away, an error of theirs never stops the pass.
do
    local was=M.off
    M.off=false
    local state,party=trip.state,trip.party
    trip.state=function() return {phase='run',run='R1',party='R1',role='solo'} end
    trip.party=function() return 0 end
    local env,real=legacy.env,{}
    if not env then env={}; legacy.env=env end
    for _,k in ipairs({'rlCardRun','rlCardFits','rlTakeCard','rlHostCard'}) do real[k]=rawget(env,k) end
    local at,took={wave=4,cleared=true},{}
    rawset(env,'rlCardRun',function() return at and {id='R1',wave=at.wave,cleared=at.cleared,joined=1} end)
    rawset(env,'rlCardFits',function() return function() return true end end)
    rawset(env,'rlTakeCard',function(place,wave,team,on) took[#took+1]=place..' '..wave..' '..tostring(team) return on end)
    rawset(env,'rlHostCard',function() return false end)
    M.sp.tick()
    local s=cards.shown()
    assert(s and s.wave==4 and #s.cards==3 and row_o.cards==cards,'no cards after wave 4')
    M.off=true; pcall(M.sp.tick)
    assert(cards_o.run()==nil and row_o.off()==true)
    M.off=false; M.sp.tick()
    assert(cards.pick(2) and took[1]:find('^%d+ 4 false$'),tostring(took[1]))
    at={wave=10,cleared=true}; M.sp.tick()
    assert(cards.shown().team)
    assert(cards_o.take(3,10,true,12)==12,'the wave of the enemy card does not come through')
    trip.state=function() return {phase='idle'} end; M.sp.tick()
    assert(cards.shown()==nil,'the cards stay after the run')
    rawset(env,'rlCardRun',function() error('boom') end)
    trip.state=function() return {phase='run',run='R1',party='R1',role='solo'} end
    assert(pcall(M.sp.tick) and pcall(M.sp_frame),'an error of the cards stops the pass')
    for _,k in ipairs({'rlCardRun','rlCardFits','rlTakeCard','rlHostCard'}) do rawset(env,k,real[k]) end
    trip.state,trip.party=state,party
    M.off=was
end
-- card_keys: the cards' key read keeps one controller and one function. It takes a new controller after a map load or once
-- the old one is gone. It reads nothing without one.
do
    local UE,env,was_name=require('UEHelpers'),legacy.env,rawget(_G,'FName')
    local get,load,names,asked=UE.GetPlayerController,rawget(env,'rlLoadCount'),0,0
    FName=function(n) names=names+1 return n end
    local function pc() return {live=true,IsValid=function(c) return c.live end,IsInputKeyDown=function(c,k) return k.KeyName==c.key end} end
    local mine=pc()
    UE.GetPlayerController=function() asked=asked+1 return mine end
    rawset(env,'rlLoadCount',7)
    mine.key='Six'
    local down=row_o.down()
    assert(down('Six') and not down('Five') and row_o.down()==down and down('Six') and asked==1 and names==2)
    rawset(env,'rlLoadCount',8); assert(row_o.down()==down and asked==2,'the controller of the last map is kept')
    mine.live=false; mine=pc(); mine.key='Five'
    assert(row_o.down()('Five') and asked==3)
    mine.live=false; assert(row_o.down()==nil)
    UE.GetPlayerController=function() error('no world') end
    assert(row_o.down()==nil)
    UE.GetPlayerController=get; rawset(env,'rlLoadCount',load); FName=was_name
end
-- Main.lua has what the wiring calls.
do
    local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
    local text=f:read('a') f:close()
    for _,k in ipairs({'rlCardRun()','rlCardFits(team)','rlTakeCard(place, w, team, on)','rlHostCard()'}) do
        assert(text:find('\nfunction '..k,1,true),k)
    end
end
-- wiring_public_runs_off: sbo sp find and quick are unknown words in Online and out of it. With C.PUBLIC on they answer
-- in Online only. Find a run opens the Sessions screen with the public runs alone.
do
    local was,Coop=M.online,require('online.modes.sp.coop')
    local on=false
    sp_here=true
    M.online=function() return on end
    M.off=false
    local function word(...) local _,said=M.commands.sp(...) return tostring(said) end
    for _=1,2 do
        assert(word('find'):find('Use: sbo sp [status',1,true) and word('quick','1'):find('Use: sbo sp [status',1,true))
        on=true
    end
    Coop.PUBLIC,on=true,false
    assert(word('find'):find('Use: sbo sp [status',1,true))
    on=true
    local mode,screen,opened=M.link.mode,M.sessions,{}
    M.link.mode=function() return 'guest' end
    assert(word('find'):find('leave the session first',1,true) and word('quick','1'):find('leave the session',1,true))
    M.link.mode=function() return 'none' end
    M.sessions={open=function(what) opened[#opened+1]=what return true end}
    assert(word('find'):find('the list of the open runs',1,true) and #opened==0)
    M.sp_frame(); M.sp_frame()
    assert(#opened==1 and opened[1]=='sp','the list of the public runs does not open')
    M.link.mode,M.sessions=mode,screen
    Coop.PUBLIC,M.online,sp_here=false,was,false
    M.off=true
end
-- wiring_online_economy: in Online (M.online()) the economy is the SBO server's (economy/online.lua): the local wallet's
-- calls (world.raids' wallet, fight.tiers' batches) answer nil and why; out of Online they are the local economy's again.
local was_online=M.online
M.online=function() return true end
local n,nw=M.sp_raid.points()
assert(n==nil and tostring(nw):find('not in Online',1,true),tostring(nw))
local paid,pw=M.sp_world.pay('wt-1',5)
assert(paid==nil and tostring(pw):find('not in Online',1,true),tostring(pw))
M.online=was_online
n,nw=M.sp_raid.points()
assert(n==nil and not tostring(nw):find('not in Online',1,true),tostring(nw))
io.stdout:write('online.modes.sp wiring_test ok\n')
