-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- ui/kit/hub.lua on a fake kit, a fake ui/kit/hub_view.lua and fake tabs: the refusals in their order, the open (shown,
-- the input taken, the first tab entered and drawn), the tab switch with its wrap, a tab that refuses, a tab's own hints
-- and body, the close and the input back 150 ms after, the last tab kept, a leave that waits and one cancelled, the
-- forced closes (combat, a map change, a kit rebuild), a tab that leaves the list, the booth, toggle, a page and row
-- handed to the tab asked for, the click on a strip tab, a key capture that takes every word, the forwarded actions,
-- the booth hint, a module's spot's hint, sbo off and no tab at all.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local clock=0
os.clock=function() return clock end
local drawn,hovered,view_alive=nil,nil,true
package.loaded['ui.kit.hub_view']={GROUP='sbo_menu',BODY='sbo_menu_body',new=function()
    return {draw=function(s) drawn=s end,drop_all=function() end,tab_hovered=function() return hovered end,
        alive=function() return view_alive end}
end}
local Hub=require('ui.kit.hub')
local T=require('ui.text')

assert(Hub.BACK==0.15 and Hub.COMBAT==1 and Hub.HINT_W==700 and Hub.HINT_Y==1830)

-- A fake kit: its calls in order ('show NAME on', 'input on who', 'sound name').
local calls,views={},{}
local kit_ready,kit_off,kit_paused,holder=true,false,false,nil
local kit_held=false -- A game menu held while the world runs (no_pause: kit.menu_held).
local function widget() local w={}; w.set=function(s) w.s=s end; w.move=function(x,y) w.x,w.y=x,y end; return w end
local b={panel=function(_,_,width) local p={w=width}; p.size=function(n) p.w=n end; return p end,
    text=function() return widget() end,image=function()
    local w=widget(); w.show=function(on) w.on=on end; w.texture=function(t) w.t=t; return t~='refused' end; return w
end}
local kit={add=function(name,_,build) views[name]=build(b) end,
    view=function(name) return kit_ready and views[name] or nil end,
    show=function(name,on) calls[#calls+1]='show '..name..' '..tostring(on) end,
    -- again (the input taken back each time the game takes it) is the closet holder's only, never the SBO menu's.
    input=function(on,who,_,again)
        calls[#calls+1]='input '..tostring(on)..' '..tostring(who)..(again and ' again' or '')
    end,
    sound=function(s) calls[#calls+1]='sound '..s end,
    ready=function() return kit_ready end,off=function() return kit_off end,paused=function() return kit_paused end,
    menu_held=function() return kit_held end,holding=function(who) if who then return holder==who end return holder~=nil end}
local function said(s) for _,c in ipairs(calls) do if c==s then return true end end return false end
local function last_of(p) for i=#calls,1,-1 do if calls[i]:sub(1,#p)==p then return calls[i] end end end
local logs={}
local function log(s) logs[#logs+1]=s end
local function logged(s) for _,l in ipairs(logs) do if l==s then return true end end return false end
local actions={}
function actions.set(k,v) actions.last='set '..k..' '..v end

-- A fake tab: what the frame asked of it.
local function tab(id,label)
    local t={id=id,entered=0,left=0,dropped=0,drawn=0,words={}}
    function t.title() if t.gone then return nil end return label end
    function t.enter(p,pick) t.entered,t.p,t.pick=t.entered+1,p,pick; return t.refuse end
    function t.leave(done,forced)
        t.forced=forced
        t.left=t.left+1
        if t.hold then t.done=done else done(true) end
    end
    function t.nav(w) t.words[#t.words+1]=w; if w=='back' then return t.answer end end
    function t.hints() return t.hint_list end
    function t.tick(dt) t.dt=dt end
    function t.draw() t.drawn=t.drawn+1 end
    function t.drop() t.dropped=t.dropped+1 end
    return t
end
local online,closet_hidden,settings,help=tab('online','Online'),tab('closet',nil),tab('settings','Settings'),
    tab('help','Help')
local flag={fight=false,scene=false,photo=false}
local booth=nil

local keys={menu_key={name='F5'},closet_key={name='F1'}}
local glyph_tex,glyph_key,glyph_asked='tex F','F',nil -- SB's interact glyph (main/interact.lua's glyph).
local sb_has=false -- SB's gate (main/interact.lua's sb_has): an interactable of SB's in reach.
local dev=nil -- SB's input device (core/link.lua's uidev): 1 or 2 a keyboard, 3 to 6 a pad, 5 a DualSense.
local menu=Hub.new{kit=kit,words=function() return T.en end,settings=keys,actions=actions,
  uidev=function() return dev end,
  glyph=function(pad) glyph_asked=pad; return glyph_tex,glyph_key end,
  sb_has=function() return sb_has end,
  tabs=function() return {online,closet_hidden,settings,help} end,combat=function() return flag.fight end,
  cutscene=function() return flag.scene end,photo=function() return flag.photo end,loading=function() return flag.loading end,
  booth=function() return booth end,log=log}
assert(select(3,menu.open())==T.en.refused.world,'before slow(true)')
menu.slow(true); kit_paused=true; assert(select(3,menu.open())==T.en.refused.paused); kit_paused=false
kit_held=true; assert(select(3,menu.open())==T.en.refused.paused,'a game menu held'); kit_held=false
flag.loading=true; assert(select(3,menu.open())==T.en.refused.world,'a map loads'); flag.loading=false
kit_off=true; assert(select(3,menu.open())==T.en.refused.off and select(4,menu.open())==T.en.refused.off); kit_off=false
for _,c in ipairs({{'fight',T.en.hub.refused.combat},{'scene',T.en.hub.refused.cutscene},{'photo',T.en.hub.refused.photo}}) do
  flag[c[1]]=true; assert(menu.open()==false and select(3,menu.open())==c[2]); flag[c[1]]=false end
holder='chat'; assert(select(3,menu.open())==T.en.hub.refused.busy); holder=nil
assert(not menu.is_open() and menu.tab()==nil)
assert(select('#',menu.open())==1 and menu.tab()=='online' and said('show sbo_menu true') and said('show sbo_menu_body true')
  and said('input true sbo_menu'),'success is true alone')
assert(online.entered==1 and drawn.active==1 and table.concat(drawn.labels,'|')=='Online|Settings|Help' and #drawn.hints==3)
assert(drawn.hints[1][1]==T.en.hint.move and drawn.hints[2][2]=='Positive' and drawn.title==T.en.title)
menu.nav('tab_right'); assert(online.left==1 and online.dropped==1 and menu.tab()=='settings' and settings.entered==1)
-- M2: a tab that refuses shows why itself: its draw still runs
settings.refuse='why'; menu.nav('tab_left'); menu.nav('tab_right')
assert(menu.tab()=='settings' and settings.drawn>=settings.entered,'draw after every enter'); settings.refuse=nil
menu.nav('tab_left'); menu.nav('tab_left'); assert(menu.tab()=='help','wraps')
-- M5: {} hints: the tab draws its own hints and body
help.hint_list={}; menu.nav('up'); assert(#drawn.hints==0 and last_of('show sbo_menu_body')=='show sbo_menu_body false')
help.hint_list=nil; menu.nav('up'); assert(last_of('show sbo_menu_body')=='show sbo_menu_body true')
assert(help.words[#help.words]=='up','other words go to the tab')
help.answer='held'; menu.nav('back'); assert(menu.is_open())
help.answer='close'; menu.nav('back'); assert(not menu.is_open() and help.left==1 and said('show sbo_menu false') and said('show sbo_menu_body false'))
assert(last_of('input')=='input true sbo_menu','input not back yet')
clock=clock+0.15; menu.tick(clock); assert(last_of('input')=='input false sbo_menu')
assert(menu.open() and menu.tab()=='help','last tab kept')
-- M3: leave blocks until done(true); done(false) cancels and the frame accepts words and switches again
help.hold=true; menu.nav('tab_right'); assert(menu.tab()=='help'); menu.close(); assert(menu.is_open(),'leave blocks')
menu.nav('select'); assert(help.words[#help.words]=='select','words reach the asking tab')
help.done(false); assert(menu.tab()=='help' and menu.is_open(),'cancelled: the frame stays on the tab')
menu.nav('down'); assert(help.words[#help.words]=='down','words reach it after the cancel')
menu.nav('tab_right'); help.done(true); assert(menu.tab()=='online','a new switch after the cancel runs'); help.hold=false
flag.fight=true; clock=clock+1; menu.slow(true); assert(not menu.is_open() and online.forced==true,'combat closes, forced'); flag.fight=false
-- Review 1: a map change or a kit rebuild closes from any tab, forced. The input comes back
for _,c in ipairs({{settings,function() menu.slow(false) end},{help,function() kit_ready=false; menu.slow(true) end},
    {online,function() kit_off=true; menu.slow(true) end},{help,function() view_alive=false; menu.slow(true) end},
    {settings,function() kit_held=true; menu.slow(true) end}}) do
  kit_ready,kit_off,view_alive,kit_held=true,false,true,false; clock=clock+0.15; menu.tick(clock); menu.slow(true)
  c[1].forced=nil; assert(menu.open(c[1].id) and menu.tab()==c[1].id)
  c[2](); assert(not menu.is_open() and c[1].forced==true and last_of('show sbo_menu ')=='show sbo_menu false',c[1].id)
  clock=clock+0.15; menu.tick(clock); assert(last_of('input')=='input false sbo_menu',c[1].id..': input back')
end
kit_ready,kit_off,view_alive,kit_held=true,false,true,false; menu.slow(true)
-- Review 2: the active tab leaves the list (its module stopped): the frame moves to the first tab, input kept
assert(menu.open('settings'))
settings.gone=true; menu.slow(true)
assert(menu.is_open() and menu.tab()=='online' and settings.dropped>0 and last_of('input')=='input true sbo_menu'); settings.gone=nil
menu.close(); clock=clock+0.15; menu.tick(clock)
-- M7: an explicit id beats the booth; open(nil) near a booth goes to Online and logs the line
booth={id='B',class='C',d=2.5}
menu.open('help'); assert(menu.tab()=='help','an explicit id beats the booth'); menu.close(); clock=clock+0.15; menu.tick(clock)
menu.open(); assert(menu.tab()=='online' and logged('line: booth B (C) at 2.5 m'),'no id near a booth: Online')
menu.close(); clock=clock+0.15; menu.tick(clock)
menu.open('nope'); assert(menu.tab()=='online','an id no tab has counts as none'); menu.close(); clock=clock+0.15; menu.tick(clock)
booth=nil
-- M6: toggle answers as open
flag.fight=true; assert(select(3,menu.toggle())==T.en.hub.refused.combat,'toggle refuses as open'); flag.fight=false
assert(menu.toggle()==true and menu.is_open()); assert(menu.toggle()==true and not menu.is_open())
clock=clock+0.15; menu.tick(clock)
-- open(id, p, pick) and toggle(id, p, pick): p and pick go to the enter of the tab asked for, never to another tab; an
-- open while open switches with no page.
local P,F={},function() return true end
assert(menu.open('help',P,F) and menu.tab()=='help' and help.p==P and help.pick==F,'the page and row go to help')
menu.open('online',P,F); assert(menu.tab()=='online' and online.p==nil and online.pick==nil,'open while open: no page')
menu.close(); clock=clock+0.15; menu.tick(clock)
menu.open('nope',P,F); assert(menu.tab()=='online' and online.p==nil and online.pick==nil,'not the tab asked: no page')
menu.close(); clock=clock+0.15; menu.tick(clock)
assert(menu.toggle('help',P,F) and menu.tab()=='help' and help.p==P and help.pick==F,'toggle passes them the same')
assert(menu.toggle('help',P,F) and not menu.is_open()); clock=clock+0.15; menu.tick(clock)
menu.toggle('settings'); assert(menu.tab()=='settings')
menu.open('online'); assert(menu.tab()=='online','open while open switches tab')
hovered=3; menu.nav('click'); assert(menu.tab()=='help')
-- Every listed tab ticks with the time since the last tick.
clock=clock+0.5; menu.tick(clock); assert(math.abs(help.dt-0.5)<1e-9 and online.dt==help.dt and closet_hidden.dt==nil)
-- Review 5: a key capture on the active tab takes B, LB, RB and the D-pad
settings.capturing=function() return true end; settings.capture=function(n) settings.got=n; return true end
assert(menu.capturing()==false,'not the active tab')
menu.nav('tab_left'); assert(menu.tab()=='settings' and menu.capturing()==true)
local n=#settings.words
for _,w in ipairs({'back','tab_left','tab_right','up','down','left','right'}) do menu.nav(w) end
assert(menu.tab()=='settings' and menu.is_open() and table.concat(settings.words,' ',n+1)=='back tab_left tab_right up down left right',
  'the capture takes them: no tab change, no close')
assert(menu.capture('F11')==true and settings.got=='F11'); settings.capturing=nil
menu.set('bike','off'); assert(actions.last=='set bike off')
menu.stop(); assert(not menu.is_open() and settings.forced==true,'sbo off: the tab reverts at once')
-- The booth hint (U3), while closed near a booth: menu_key's key and the line's word, closet_key none or not, on a
-- pad too (no pad route opens the booth line): never a glyph.
booth={id='B'}; menu.slow(true,booth)
assert(last_of('show line_hint')=='show line_hint true' and views.line_hint.text.s=='F5  '..T.en.line.prompt)
keys.closet_key={name='none'}; menu.slow(true,booth); assert(views.line_hint.text.s=='F5  '..T.en.line.prompt,'none')
keys.closet_key={name='F1'}
local hv=views.line_hint
assert(hv.icon.on==false and (hv.side.s or '')=='' and menu.interact()==nil,'the booth: no glyph, not SB\'s interact')
-- A hall seat's, the lift's and a module's spot's hint: SB's interact glyph (main/interact.lua) before the word, for
-- the device SB used last (o.uidev 3 to 6 a pad); the press is SB's interact button (main/input.lua).
menu.slow(true,{word='sit'})
assert(glyph_asked==false and hv.icon.on==true and hv.icon.t=='tex F' and hv.side.s==T.en.sit and hv.text.s=='',
  'a hall seat: the glyph and the word')
assert(menu.interact().word=='sit','the interact press goes to it')
menu.slow(true,{say=function(w) return w==T.en and 'Raid kiosk' or '?' end})
assert(hv.side.s=='Raid kiosk' and hv.text.s=='','a module spot: its own word')
glyph_tex,glyph_key='tex RT','Gamepad_RightTrigger'
dev=5; menu.slow(true,{say=function() return 'Raid kiosk' end})
assert(glyph_asked==true and hv.icon.t=='tex RT' and hv.side.s=='Raid kiosk','a DualSense: the pad glyph')
dev=4; menu.slow(true,{word='sit'}); assert(glyph_asked==true,'another pad')
dev=5; menu.slow(true,{id='B'})
assert(hv.text.s=='F5  '..T.en.line.prompt and hv.icon.on==false and hv.side.s=='' and menu.interact()==nil,
  'the booth: menu_key on a pad too')
dev=1; menu.slow(true,{word='sit'}); assert(glyph_asked==false,'the keyboard again')
-- No texture from SB (or a brush that refuses it): the key's name before the word, never a blank hint.
glyph_tex,glyph_key=nil,'F'; dev=nil; menu.slow(true,{word='sit'})
assert(hv.icon.on==false and hv.text.s=='F  '..T.en.sit and hv.side.s=='','no texture: the key\'s name')
glyph_tex='refused'; menu.slow(true,{word='sit'})
assert(hv.icon.on==false and hv.text.s=='F  '..T.en.sit,'a refused brush: the key\'s name')
glyph_tex,glyph_key='tex F','F'
-- The box fits its line in every language (the trainer's hint ran past its right edge): with the glyph 108 units to
-- the word, else 36 to the text, about 23 units a column (Bold 40, as ui/text_test.lua counts them) and 36 at the
-- right; never under HINT_W, on the old box's centre (half a unit to the left for an odd width), the glyph and the word moved along.
local Line=require('core.line')
local function fit(lead,line) return math.max(Hub.HINT_W,lead+Line.columns(line)*23+36) end
local CULTURES=require('ui.text.culture').CULTURES
for name in pairs(CULTURES) do
    local w=T.pick(name)
    for _,word in ipairs({w.classes.trainer.hint,w.tour.lily,w.spmenu.cabinet,w.sit}) do
        menu.slow(true,{say=function() return word end})
        local x0=(Hub.HINT_W-hv.panel.w)//2
        assert(hv.panel.w==fit(108,word) and hv.icon.x==x0+24 and hv.side.x==x0+108,name..': '..word)
        assert(hv.panel.w<=3840-2*96,name..': '..word..' wider than the screen')
    end
end
menu.slow(true,{word='sit'}); assert(hv.panel.w==Hub.HINT_W and hv.icon.x==24 and hv.side.x==108,'a short word: 700')
glyph_tex=nil; menu.slow(true,{say=function() return T.en.classes.trainer.hint end})
assert(hv.panel.w==fit(36,'F  '..T.en.classes.trainer.hint),'no glyph: the key\'s name and the word fit too')
booth={id='B'}; menu.slow(true,booth); assert(hv.panel.w==Hub.HINT_W,'the booth: the old size')
booth=nil; glyph_tex='tex F'
-- While SB's gate reads 1 the interact button is SB's (its own prompt shows): the hint names the route that still
-- reaches the spot, menu_key or View held 1 s (the touchpad on a DualSense), never SB's glyph.
sb_has=true; glyph_asked=nil
dev=1; menu.slow(true,{word='sit'})
assert(glyph_asked==nil and hv.icon.on==false and hv.text.s=='F5  '..T.en.sit and menu.interact().word=='sit',
  'SB\'s interactable in reach: F5 on the keyboard')
dev=5; menu.slow(true,{word='sit'})
assert(hv.text.s==T.en.line.hold_touchpad..'  '..T.en.sit,'SB\'s interactable in reach: the touchpad on a DualSense')
dev=4; menu.slow(true,{word='sit'})
assert(hv.text.s==T.en.line.hold_view..'  '..T.en.sit,'SB\'s interactable in reach: View on another pad')
sb_has,dev=false,nil
-- No hint while a game menu is held as the world runs.
kit_held=true; menu.slow(true,{word='sit'})
assert(last_of('show line_hint')=='show line_hint false' and menu.interact()==nil,'menu held')
-- SB's camp phone screen at a booth (online/session/phone.lua's {phone=true}): the hint over SB's held menu or paused
-- game, R2's glyph on a pad when R2 is SB's interact key, else menu_key's name; never SB's interact press.
glyph_tex,glyph_key,glyph_asked='tex RT','Gamepad_RightTrigger',nil
dev=4; menu.slow(true,{phone=true})
assert(last_of('show line_hint')=='show line_hint true' and glyph_asked==true and hv.icon.on==true
  and hv.icon.t=='tex RT' and hv.side.s==T.en.line.prompt and hv.text.s=='' and menu.interact()==nil,
  'the phone screen held: R2 and the coop line')
kit_held,kit_paused=false,true; menu.slow(true,{phone=true})
assert(last_of('show line_hint')=='show line_hint true' and hv.icon.t=='tex RT','the phone screen in a paused game')
sb_has=true; menu.slow(true,{phone=true}); assert(hv.icon.on==true,'SB\'s gate does not hide R2 at the phone')
sb_has=false
glyph_tex,glyph_key='tex A','Gamepad_FaceButton_Bottom'; menu.slow(true,{phone=true})
assert(hv.icon.on==false and hv.text.s=='F5  '..T.en.line.prompt,'interact rebound off R2: menu_key')
dev=1; glyph_asked=nil; menu.slow(true,{phone=true})
assert(glyph_asked==nil and hv.icon.on==false and hv.text.s=='F5  '..T.en.line.prompt,'the keyboard: menu_key')
kit_off=true; menu.slow(true,{phone=true}); assert(last_of('show line_hint')=='show line_hint false','kit off')
kit_off,kit_paused,dev=false,false,nil
glyph_tex,glyph_key='tex F','F'
kit_held=false
booth=nil
menu.slow(true); assert(last_of('show line_hint')=='show line_hint false')

-- An SBO NPC's spot (npc: its point, fight/classes/trainer/aria.lua and online/tour/lily.lua): SB's prompt on an NPC,
-- SB's interact glyph and Talk at the NPC's point each frame, no line at the bottom; R2's glyph on a pad.
local proj=nil -- The engine's projection of the point, or nil (behind the camera or no camera).
kit.project=function(at)
  return proj and {camera={X=0,Y=0,Z=0},rotation={Pitch=0,Yaw=0},anchor=at,width=3840,height=2160,screen=proj}
end
kit.move=function(name,x,y) calls[#calls+1]=string.format('move %s %g %g',name,x,y) end
local npc={say=function() return T.en.classes.trainer.hint end,npc={X=1000,Y=0,Z=0}}
local nv=views.npc_hint
dev,sb_has,glyph_tex,glyph_key,glyph_asked=nil,false,'tex F','F',nil
menu.slow(true,npc)
assert(last_of('show line_hint')=='show line_hint false' and glyph_asked==false and nv.icon.on==true
  and nv.icon.t=='tex F' and nv.word.s==T.en.line.talk and nv.word.x==Hub.TALK_GAP and menu.interact()==npc,
  'an NPC: the glyph and Talk, no line, the press its own')
proj={x=1920,y=1080}; menu.tick(clock)
assert(last_of('move npc_hint')=='move npc_hint 1888 1048' and last_of('show npc_hint')=='show npc_hint true',
  'the glyph centred on the NPC\'s point')
proj=nil; menu.tick(clock); assert(last_of('show npc_hint')=='show npc_hint false','no point on screen: hidden')
proj={x=1920,y=1080}
dev=4; glyph_tex,glyph_key='tex RT','Gamepad_RightTrigger'; menu.slow(true,npc)
assert(glyph_asked==true and nv.icon.t=='tex RT' and nv.word.s==T.en.line.talk,'a pad: R2\'s glyph')
dev=1; glyph_tex,glyph_key=nil,'F'; menu.slow(true,npc)
assert(glyph_asked==false and nv.icon.on==false and nv.word.s=='F  '..T.en.line.talk and nv.word.x==0,
  'no glyph: the key\'s name before Talk')
sb_has=true; menu.slow(true,npc)
assert(last_of('show line_hint')=='show line_hint true' and last_of('show npc_hint')=='show npc_hint false'
  and views.line_hint.text.s=='F5  '..T.en.classes.trainer.hint,'SB\'s prompt in reach: the line names menu_key')
sb_has,glyph_tex,glyph_key,dev=false,'tex F','F',nil
menu.slow(true,npc); menu.tick(clock); assert(last_of('show npc_hint')=='show npc_hint true')
assert(menu.open()==true); menu.tick(clock); assert(last_of('show npc_hint')=='show npc_hint false','the menu open')
menu.close(); clock=clock+1; menu.tick(clock)
menu.slow(true); assert(last_of('show npc_hint')=='show npc_hint false','left the NPC')
menu.slow(true,npc); menu.stop(); menu.tick(clock)
assert(last_of('show npc_hint')=='show npc_hint false','sbo off')

-- No tab listed: open refuses, nothing raises.
local empty=Hub.new{kit=kit,words=function() return T.en end,settings={menu_key={name='F5'}},actions=actions,
  tabs=function() return {closet_hidden} end,combat=function() return false end,cutscene=function() return false end,
  photo=function() return false end,loading=function() return false end,booth=function() return nil end,log=log}
empty.slow(true)
local ok,why,shown,en=empty.open()
assert(ok==false and type(why)=='string' and shown==T.en.hub.refused.empty and en==T.en.hub.refused.empty)
assert(select(3,empty.toggle('online'))==T.en.hub.refused.empty and not empty.is_open())
empty.nav('tab_right'); empty.close(); empty.tick(clock); empty.slow(true); assert(empty.capture('F1')==false)

-- The kit off between two slow passes (as ui/kit/menu.lua's open and nav did): the kit turning off as it takes the
-- input refuses the open; off while open, the next word closes it forced and reaches no tab.
local off_tab=tab('online','Online')
local offm=Hub.new{kit=kit,words=function() return T.en end,settings={menu_key={name='F5'}},actions=actions,
  tabs=function() return {off_tab} end,combat=function() return false end,cutscene=function() return false end,
  photo=function() return false end,loading=function() return false end,booth=function() return nil end,log=log}
offm.slow(true)
local input=kit.input
kit.input=function(on,who) input(on,who); if on then kit_off=true end end
ok,why,shown,en=offm.open()
kit.input,kit_off=input,false
assert(ok==false and shown==T.en.refused.off and en==T.en.refused.off and not offm.is_open()
  and last_of('show sbo_menu ')=='show sbo_menu false','the kit off as it took the input: refused, closed')
assert(offm.open()==true and offm.is_open())
kit_off=true
local words=#off_tab.words
offm.nav('select')
kit_off=false
assert(not offm.is_open() and #off_tab.words==words and off_tab.forced==true,'off: closed forced, no word to the tab')
print('hub_test: ok')
