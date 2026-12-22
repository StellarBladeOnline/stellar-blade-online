-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/wiring.lua through main.lua (fixture.lua): on, its exports set, sbo tour a word, its page the Modes tab's
-- first and its spot the last asked. Then the chain over the game's signals on the Online save; the player's own save
-- and a coop save show nothing. Two character slots share the account's file and keep an intro file each.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
local Pan=require('online.tour.intro.pan') -- Its wiring only: intro/pan_test.lua tests the camera.
local pan,looks,cuts,panning,pan_ticks=nil,{},{},false,0
Pan.new=function(o)
    pan=o
    return {look=function(id,cut)
            looks[#looks+1]=id or 'eve'
            if cut then cuts[#cuts+1]=#looks end
        end,busy=function() return panning end,
        tick=function() pan_ticks=pan_ticks+1 end}
end
local kept={}
local Keep=require('core.keep')
local want=Keep.want
Keep.want=function(paths) for _,p in ipairs(paths) do kept[p]=true end return want(paths) end
load_main(true)
for _,p in ipairs(require('online.tour.lily').PARTS) do
    assert(kept[p.path] and Keep.path_ok(p.path),p.path..' is kept: she stands when EVE arrives')
end
assert(not M.off_modules['online.tour'],tostring(M.off_modules['online.tour']))
assert(type(M.commands.tour)=='function' and M.SPOTS[#M.SPOTS]=='tour_spot')
for _,k in ipairs({'hint','press'}) do assert(type(rawget(M.tour_spot,k))=='function',k) end
local status='slot=main index=0 marker=none saves=main\n'
local engine='engine=on fight=waiting warp=idle me=764\n' -- SB's loading screen is gone.
local files={}
M.link.status=function() return 'mod=x steamid=7656\n'..status..engine end
M.link.read_file=function(n) return files[n] end
M.link.write_file=function(n,t) files[n]=t; return true end
local said={}
M.tell=function(f) said[#said+1]=f(W) end
M.tour.tick(); assert(M.tour_page.title(W)==nil,'the player\'s own save has no guide')
status='slot=coop index=2 marker=none saves=coop\n'
M.tour.tick(); assert(M.tour_page.title(W)==nil,'a coop save has no guide')
status='slot=online index=0 marker=none saves=online\n'
M.tour.tick(); assert(M.tour_page.title(W)==W.tour.title)
-- the objective: fight.classes' Online class record not read yet (state() nil and 'server'): no target, so Adam never
-- leads before Aria (17 Dec game test)
assert(M.classes.state()==nil and select(2,M.classes.state())=='server',tostring(select(2,M.classes.state())))
assert(M.tour.target()==nil,tostring(M.tour.target()))
-- an SBO server without the class routes (state() nil and 'online'): Aria is not there and Adam sends EVE to her first,
-- so neither is a target, a marker or a quest of the list
local state=M.classes.state
M.classes.state=function() return nil,'online' end
assert(M.tour.target()==nil and M.tour.objective(W)==nil,tostring(M.tour.target()))
bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
assert(next(M.tour.marks())==nil,'no marker')
bt.me=nil
for _,r in ipairs(M.tour_page.rows(W)) do assert(r.id~='quest_adam','no quest that cannot end') end
-- a save fight.classes reads: Aria without a class, then Adam, then nothing (below, once his framing line is heard)
M.classes.state=function() return nil,nil,'k' end
assert(M.tour.target()=='aria',tostring(M.tour.target()))
-- Aria met with no class picked yet (the record's met, export classes' met()): Adam
local met=M.classes.met
M.classes.met=function() return true end
assert(M.tour.target()=='adam',tostring(M.tour.target()))
M.classes.met=met
assert(M.tour.objective(W)=='Get a discipline from Lieutenant Aria',M.tour.objective(W))
M.classes.state=function() return 'lancer',nil,'k' end
assert(M.tour.target()=='adam' and M.tour.objective(W)=='Talk to Adam')
-- the HUD line shows in the world only: never on the entry flow's screens (Characters, Identity...), another of our
-- screens or at the title (17 Dec game test)
local drawn,title='-','-'
M.tour.hud={draw=function(q,t) title,drawn=q,t end}
M.tour.tick(); assert(drawn=='Talk to Adam' and title==W.tour.title,tostring(drawn))
local flow_open=M.entry_flow.is_open
M.entry_flow.is_open=function() return true end
M.tour.tick(); assert(drawn==nil,'the entry flow open: hidden')
M.entry_flow.is_open=flow_open
M.tour.tick(); assert(drawn=='Talk to Adam')
M.at_title=true; M.tour.tick(); assert(drawn==nil and title==nil,'the title: hidden'); M.at_title=false
local lit=engine
engine='engine=on fight=waiting warp=busy me=764\n'
M.tour.tick(); assert(drawn==nil,'the loading screen: hidden')
engine=lit; M.tour.tick(); assert(drawn=='Talk to Adam','the loading screen lifted: back')
local box=M.box
M.box={is_open=function() return true end}
M.tour.tick(); assert(drawn==nil,'the chat\'s open box covers its place: hidden')
M.box=box
-- the world markers (Q14): Adam's at his talk spot (story.adam's adam.at()), Aria's none while fight.classes exports
-- no place; each with one until its first talk
M.classes.state=function() return nil,nil,'k' end
local spot=M.adam_spot.at().feet
bt.me={map='/game/x',at={X=0,Y=0,Z=0}}
assert(next(M.tour.marks())==nil and pan.place('adam')==nil,'on another map: no marker and no pan')
bt.me.map='/game/sbo_world/xion_p'
local mk=M.tour.marks()
assert(mk.aria==nil and mk.adam.feet.X==spot.X and mk.adam.feet.Y==spot.Y,'Adam\'s marker at his spot')
assert(pan.place('lily')==nil,'Lily has no body here')
assert(pan.place('adam').feet.X==spot.X and pan.place('adam').yaw==nil,'the intro\'s camera: Adam\'s spot, no body yet')
local adam_at,aria_at=M.adam.at,M.classes.at
assert(type(aria_at)=='function' and aria_at()==nil,'Aria\'s place is exported, nil while her record is unread')
M.classes.at=function() return {at={X=1,Y=2,Z=3}} end
M.adam.at=function() return {at={X=4,Y=5,Z=6}} end
mk=M.tour.marks()
assert(mk.aria.at.X==1 and mk.adam.at.X==4,'both until their first talk')
-- SB draws them (world.markers): the main target first with the main quest's icon, the other with a side quest's; out
-- while a screen of ours is open. The quest line comes and goes with SB's markers. The kit's own markers draw nothing.
local want=M.markers.want
local wanted,hid,shows,kit_marks=nil,nil,true,nil
M.markers.want=function(list,hide) wanted,hid=list,hide return true,shows end
M.tour.marker={draw=function(list) kit_marks=list end}
M.tour.tick()
assert(#wanted==2 and wanted[1].type==0 and wanted[1].at.X==1 and wanted[2].type==1 and wanted[2].at.X==4)
assert(hid==false and next(kit_marks)==nil and drawn=='Get a discipline from Lieutenant Aria')
shows=false; M.tour.tick(); assert(drawn==nil,'SB hid its markers: the line goes too')
shows=true; M.entry_flow.is_open=function() return true end
M.tour.tick(); assert(#wanted==2 and hid==true and drawn==nil,'a screen of ours: out, not forgotten')
M.entry_flow.is_open=flow_open
engine='engine=on fight=waiting warp=busy me=764\n'
M.tour.tick(); assert(#wanted==0,'the loading screen: forgotten, so SB shows them again after it')
engine='engine=on fight=waiting me=764\n'
M.tour.tick(); assert(#wanted==2 and drawn,'the warp read faulted (no warp=): nothing is hidden for good')
engine=lit
local playing=M.tour_intro.is_open
M.tour_intro.is_open=function() return true end
M.tour.tick(); assert(#wanted==0,'Lily\'s intro: forgotten, so SB shows them again after it')
M.tour_intro.is_open=playing
M.classes.state=function() return nil,'server' end
M.tour.tick(); assert(#wanted==1 and wanted[1].type==1,'no main target known yet: Adam as a side quest')
M.classes.state=function() return nil,nil,'k' end
-- without SB's (the module off, an older DLL): the kit's own markers and the line stay
M.markers.want=function() end
M.tour.tick(); assert(kit_marks.aria and kit_marks.adam and drawn=='Get a discipline from Lieutenant Aria')
M.markers.want,M.tour.marker,M.tour.hud=want,nil,nil
assert(pan.place('aria').at.X==1 and pan.place('eve')==nil,'the intro\'s camera: Aria\'s place')
M.classes.state=function() return 'lancer',nil,'k' end
mk=M.tour.marks()
assert(mk.aria==nil and mk.adam.at.X==4,'Aria talked to: Adam only')
M.adam.at=function() error('no body') end
assert(next(M.tour.marks())==nil,'a raising export: no marker')
M.classes.at,M.adam.at,bt.me=aria_at,adam_at,nil
-- the Online list today: no stops and no social steps yet, Adam's talk while story.adam is on, the optional stops
-- after the first mission (the server's record: not yet)
local listed={}
for _,r in ipairs(M.tour_page.rows(W)) do if r.id:find('^quest_') then listed[#listed+1]=r.id end end
assert(table.concat(listed,',')=='quest_adam',table.concat(listed,','))
for _,r in ipairs(M.tour_page.rows(W)) do if r.id=='start' then r.select() end end
assert(#said==0,'Lily gives Adam\'s quest without a line until hers is approved')
assert(files['sbo-tour-7656-online.txt']=='v2 state=on at=adam done=none social=none\n',files['sbo-tour-7656-online.txt'])
-- Skip the guide keeps Aria and Adam as targets; Resume goes on with Adam
local function pick(id) for _,r in ipairs(M.tour_page.rows(W)) do if r.id==id then return r.select() end end error(id) end
pick('skip'); pick('confirm_yes')
assert(select(2,M.commands.tour()):find('state=skipped',1,true))
assert(M.tour.target()=='adam',tostring(M.tour.target()))
M.classes.state=function() return nil,nil,'k' end
assert(M.tour.target()=='aria',tostring(M.tour.target()))
M.classes.state=function() return 'lancer',nil,'k' end
pick('start')
assert(files['sbo-tour-7656-online.txt']=='v2 state=on at=adam done=none social=none\n',files['sbo-tour-7656-online.txt'])
-- Adam's framing line heard (story.adam's file): done. The optional stops wait for the first mission (the server's
-- record: not yet), so the guide waits with no line and no pay.
files['sbo-adam-7656-online.txt']='framing=1\n'; M.tour.tick()
assert(files['sbo-tour-7656-online.txt']=='v2 state=wait at=none done=adam social=none\n',files['sbo-tour-7656-online.txt'])
assert(#said==0,tostring(said[1]))
assert(M.tour.target()==nil)
M.classes.state=state
-- Lily's intro: one file a character slot, keyed by the slot's character the entry flow loaded
local intro=M.tour.intro
local played=nil
assert(type(M.entry_flow.played)=='function','the real entry screen gives played()')
assert(M.entry_flow.played()==nil,'no Play since the load')
M.entry_flow.played=function() return played end
assert(intro.seen()==nil and intro.mark()==false,'no Play since the load: no slot')
played='c1'; assert(intro.seen()==false and intro.mark() and intro.seen())
assert(files['sbo-tour-intro-c1.txt']=='v1 seen\n')
played='c2'; M.tour.tick(); assert(intro.seen()==false,'the second slot gets its own intro')
assert(select(2,M.commands.tour()):find('done=adam',1,true),'the second slot shares the account\'s tour')
played='../x'; assert(intro.seen()==nil,'an id unfit for a file name')
-- the intro plays at the arrival in SBO Xion, once a slot: the keys go to it (open_screen), the guide starts on Show
-- me around, the slot's file marks it seen; the next arrival plays nothing
played='c3'; kit_ready=true
bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
for _=1,39 do M.tour.tick() end
assert(not M.tour_intro.is_open(),'Lily has no body yet: it waits for her, up to 10 s')
kit_paused=true; M.tour.tick(); assert(not M.tour_intro.is_open(),'never over the game\'s own menu')
kit_paused,kit_held=false,true; M.tour.tick(); assert(not M.tour_intro.is_open(),'nor one that does not pause')
kit_held=false
M.tour.tick(); assert(M.tour_intro.is_open() and M.open_screen()==M.tour_intro,'the intro holds the keys')
panning=true; M.tour_intro.nav('select'); assert(#looks==1,'a pan plays in full'); panning=false
for _=1,5 do M.tour_intro.nav('select') end
assert(table.concat(looks,' ')=='lily lily adam aria aria lily',table.concat(looks,' '))
assert(#cuts==1 and cuts[1]==1,'only the arrival\'s first shot is a cut')
M.tour_intro.nav('back'); assert(M.tour_intro.is_open(),'Back never skips it')
M.tour_intro.nav('select'); M.tour_intro.nav('select')
assert(not M.tour_intro.is_open() and files['sbo-tour-intro-c3.txt']=='v1 seen\n','closed and marked seen')
bt.me=nil; M.tour.tick(); bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
said={}
M.classes.state=function() return nil,nil,'k' end
engine='engine=on fight=waiting warp=busy me=764\n'
for _=1,8 do M.tour.tick() end
assert(#said==0,'the loading screen still covers the map: Lily says nothing yet')
engine=lit
M.tour.tick()
assert(not M.tour_intro.is_open(),'seen: no intro at the next arrival')
assert(#said==1 and said[1]==W.tour.says:format(W.tour.lily,W.tour.reminders.aria),'one reminder: Aria waits')
M.classes.state=state
bt.me=nil
-- Q10: Play the intro again on her page closes the SBO menu and plays it; seen stays seen
local closed=0
local close=M.menu.close
M.menu.close=function() closed=closed+1 end
pick('intro'); M.tour.tick()
assert(closed==1 and M.tour_intro.is_open() and M.open_screen()==M.tour_intro,'the intro plays again')
for _=1,7 do M.tour_intro.nav('select') end
assert(not M.tour_intro.is_open() and intro.seen())
assert(#cuts==1,'played again: the camera blends')
M.menu.close=close
-- the tour with Survival Protocol installed: listed, played again from the page; the marker on the next stop, Lily's
-- radio line at each stop, her end line after the last, then the quest's end
local installed=M.sp_tour.installed
M.sp_tour.installed=function() return true end
local Stops=require('online.tour.stops.stops')
said={}
pick('quest_tour'); M.tour.tick()
bt.me={map='/game/x_mission',at={X=0,Y=0,Z=0}}
assert(M.tour.target()=='tour' and next(M.tour.marks())==nil,'on another map: no stop')
bt.me.map=Stops.MAP
assert(M.tour.target()=='tour' and M.tour.marks().stop.feet.X==Stops.LIST[1].at.X,'the marker on the kiosk')
for _,s in ipairs(Stops.LIST) do
    bt.me={map=Stops.MAP,at={X=s.at.X,Y=s.at.Y,Z=s.at.Z}}; M.tour.tick()
end
local function says(x) return W.tour.says:format(W.tour.lily,x) end
assert(said[1]==says(W.tour.stops.vending) and said[2]==says(W.tour.stops.cabinet),tostring(said[1]))
assert(said[3]==says(W.tour.stops.finished),tostring(said[3]))
M.tour.tick(); assert(said[4]==says(W.tour.again) and M.tour.target()~='tour','the quest ends')
M.sp_tour.installed,bt.me=installed,nil
status='slot=coop index=2 marker=none saves=coop\n'; played='c1'; M.tour.tick(); assert(intro.seen()==nil)
assert(M.tour.target()==nil,'no objective off the Online save')
assert(next(M.tour.marks())==nil,'no marker off the Online save')
assert(select(2,M.commands.tour()):find('the Online save is not loaded',1,true))
local before=pan_ticks
M.off=true; M.tour.tick(); assert(M.tour_page.title(W)==nil and pan_ticks==before+1,'after sbo off too: its cameras go')
io.stdout:write('tour_wiring_test ok\n')
