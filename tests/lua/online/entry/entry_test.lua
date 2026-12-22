-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The online entry (online/entry/entry.lua) over a fake engine: nothing away from the title; at the title the classes
-- once a visit (waiting for a pawn), the hooks once a Lua load once the classes are in memory (every 4th pass), the
-- menu looked up once a second until found (10 looks at most) and ShortCut shown; RefreshMenuItem shows it again;
-- each event and focus logged with the gamepad answer, an accept on ShortCut opening the Online flow (o.accept) or,
-- without one, logged with the later notice and nothing
-- else; the visit's counts at its end; off() and stop() silence the hooks and the tick; stop collapses ShortCut it
-- showed; the newestsave= line once a stay in SBO Xion, or the older-DLL line after WAIT passes; a raising engine
-- call costs one log line and never raises out. A left click on the shown ShortCut under the mouse accepts it once, a
-- PressAccept less than SAME s from it being the same accept.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Entry=require('online.entry.entry')

local lines,hooks,said={},{},0
local function has(pattern)
    for _,l in ipairs(lines) do if l:find(pattern,1,true) then return true end end
    return false
end
local function count(pattern)
    local n=0
    for _,l in ipairs(lines) do if l:find(pattern,1,true) then n=n+1 end end
    return n
end
local button={vis=1,text=nil,name='WB_Lobby_Menu_Btn_ShortCut'}
local other={vis=0,name='WB_Lobby_Menu_Btn_NewGame'}
local set={name='WB_Lobby_Menu_Set_C_0'}
local env={ready=false,menu=nil,menus=0,pawn=nil,pad=false,raise=nil}
local E={}
function E.ready() env.looks=(env.looks or 0)+1; return env.ready,env.walk==true end
function E.hook(hook,refresh,event,focus)
    if env.raise=='hook' then error('no such function') end
    hook('refresh',refresh); hook('event',event); hook('focus',focus)
end
function E.menu() env.menus=env.menus+1; return env.menu end
function E.object(x) return x end
function E.button(s) return s==set and button or nil end
function E.name(w) return w.name end
function E.text(p) return p end
function E.visibility(w) return w.vis end
function E.shown(w) return w.vis==0 end
function E.show(w,text)
    if env.raise=='show' then error('show failed') end
    w.vis,w.text=0,text
end
function E.hide(w) w.vis=1 end
function E.hovered(w) return w.hovered==true end
function E.gamepad() if env.raise=='pad' then error('no library') end return env.pad end
function E.classes()
    return {pc='SBLobbyPlayerController /Script/SB.X',pawn=env.pawn,mode='SBLobbyGameMode /Script/SB.SBLobbyGameMode',
        sb=false}
end
local st={title=false,map=nil,status='',off=false}
local e=Entry.new({log=function(l) lines[#lines+1]=l end,engine=E,
    hook=function(path,cb) hooks[path]=cb end,title=function() return st.title end,map=function() return st.map end,
    status=function() return st.status end,off=function() return st.off end,text=function() return 'Online' end,
    later=function() said=said+1 end})
local function passes(n) for _=1,n do e.tick() end end

-- Away from the title: nothing.
st.map='/game/art/bg/worldmap/level_p/e04'
passes(8)
assert(#lines==0 and env.menus==0 and next(hooks)==nil,table.concat(lines,'|'))

-- The title: the visit line; the classes wait for a pawn; no hooks while the classes are not in memory.
st.title,st.map=true,nil
passes(3)
assert(lines[1]=='entry: title visit 1' and #lines==1,table.concat(lines,'|'))
env.pawn='SBLobbyPawn /Script/SB.Y'
env.ready=true
passes(1) -- Pass 4: the classes; hooks only at passes 1, 5, 9...
assert(has('entry: title classes: controller SBLobbyPlayerController /Script/SB.X (SBPlayerController: no), pawn '
    ..'SBLobbyPawn /Script/SB.Y, game mode SBLobbyGameMode /Script/SB.SBLobbyGameMode') and next(hooks)==nil)
passes(1) -- Pass 5.
assert(has('entry: hooks on: RefreshMenuItem, EventNotification, EventWidgetFocusActive') and hooks.refresh)
-- The menu looked up every 4th pass, ShortCut shown once found.
passes(3) -- Pass 8: first look, nothing yet.
assert(env.menus==1 and button.vis==1)
env.menu=set
passes(4) -- Pass 12.
assert(env.menus==2 and button.vis==0 and button.text=='Online'
    and has('entry: title menu found: ShortCut shown as "Online" (its visibility was 1)'),table.concat(lines,'|'))
passes(20)
assert(env.menus==2,'No look once found')
assert(count('entry: title classes')==1,'Classes once a visit')

-- SB collapses it again; RefreshMenuItem's hook shows it.
button.vis=1
hooks.refresh(set)
assert(button.vis==0 and has('entry: RefreshMenuItem: ShortCut shown as "Online" (its visibility was 1)'))

-- Events: each logged; an accept on ShortCut says the notice once; an accept elsewhere does nothing more.
env.pad=true
hooks.event(button,'PressAccept')
assert(has('entry: event PressAccept on WB_Lobby_Menu_Btn_ShortCut (the Online entry) (last input gamepad: yes)'))
assert(has('entry: Online accepted; it opens in a later build (no action)') and said==1)
hooks.event(other,'PressAccept')
assert(said==1 and has('entry: event PressAccept on WB_Lobby_Menu_Btn_NewGame (last input gamepad: yes)'))
env.pad=false
hooks.event(button,'Hovered')
assert(said==1 and has('entry: event Hovered on WB_Lobby_Menu_Btn_ShortCut (the Online entry) (last input gamepad: no)'))
env.raise='pad'
hooks.focus(button)
assert(has('entry: focus on WB_Lobby_Menu_Btn_ShortCut (the Online entry) (last input gamepad: ?)'))
env.raise=nil
hooks.focus(other)
assert(has('entry: focus on WB_Lobby_Menu_Btn_NewGame (last input gamepad: no)'))
-- A failing call: one line, nothing raised.
env.raise='show'
hooks.refresh(set)
assert(has('entry: RefreshMenuItem: ') and has('show failed'))
env.raise=nil
assert(e.state():find('hooks on, title visit 1 (shown), menu found, 2 RefreshMenuItem, 3 events, 1 accepts on '
    ..'Online, 2 focus changes (1 on Online)',1,true),e.state())

-- Off: the hooks and the tick do nothing.
st.off=true
local n=#lines
hooks.event(button,'PressAccept'); hooks.refresh(set); hooks.focus(button)
passes(4)
assert(#lines==n and said==1,'Off: silent')
st.off=false

-- Leaving the title: the visit's counts. A second visit asks the classes again, keeps the hooks, looks again.
st.title,st.map=false,'/game/art/bg/worldmap/level_p/e04'
passes(1)
assert(has('entry: title visit 1 left: 2 RefreshMenuItem, 3 events, 1 accepts on Online, 2 focus changes (1 on '
    ..'Online)'),table.concat(lines,'|'))
st.title,st.map=true,nil
button.vis=1
passes(4)
assert(has('entry: title visit 2') and count('entry: title classes')==2 and count('entry: hooks on')==1)
assert(button.vis==0 and env.menus==3,'Shown again at the first look of the visit')

-- No menu at all: ten looks, then one line.
st.title=false; passes(1); st.title=true
env.menu=nil
passes(60)
assert(env.menus==13 and has('entry: ShortCut not shown in 10 looks: no title menu found'),env.menus)
-- A menu without ShortCut, then a failing show: not found, looked up again; then the real menu shows it.
st.title=false; passes(1); st.title=true
button.vis=1
env.menu={name='no ShortCut'}
passes(4)
assert(env.menus==14 and has('entry: title menu found: the menu has no WB_Lobby_Menu_Btn_ShortCut'))
env.menu,env.raise=set,'show'
passes(4)
assert(env.menus==15 and has('entry: title menu: ') and button.vis==1)
env.raise=nil
passes(4)
assert(env.menus==16 and button.vis==0,'Shown at the third look')
passes(40)
assert(env.menus==16,'No look once shown')
-- A menu found that never shows ShortCut: the last line says so.
st.title=false; passes(1); st.title=true
env.menu={name='no ShortCut'}
passes(40)
assert(env.menus==26 and has('entry: ShortCut not shown in 10 looks: the last look found the menu'),env.menus)
env.menu=set

-- SBO Xion: the newestsave= line once a stay, after a map change again.
st.title,st.map=false,Entry.XION
st.status='mod=v\nslot=coop index=1 marker=none saves=coop\nnewestsave=2 count=3 entered=1 list=0@5,1@6,2@9\n'
passes(3)
assert(count('entry: SBO Xion: newestsave=2 count=3 entered=1 list=0@5,1@6,2@9')==1)
st.map='/game/art/bg/worldmap/level_p/e04'; passes(1)
st.map=Entry.XION; passes(1)
assert(count('entry: SBO Xion: newestsave=2')==2)
-- An older DLL: no line, one line after WAIT passes.
st.map=nil; passes(1)
st.status='mod=v\n'
st.map=Entry.XION
passes(Entry.WAIT-1)
assert(not has('no newestsave= line'))
passes(5)
assert(count('entry: SBO Xion: no newestsave= line in the status (the DLL is older than this Lua)')==1)
assert(Entry.newest('newestsave=off')=='newestsave=off' and Entry.newest('a\nnewestsave=? x\r\nb')=='newestsave=? x')

-- No class in memory: cheap looks (no walk) go on; looks that walk give up after TRIES with one line.
for _,walk in ipairs({false,true}) do
    local l3={}
    env.ready,env.walk,env.looks=false,walk,0
    local g=Entry.new({log=function(l) l3[#l3+1]=l end,engine=E,hook=function() error('no hook expected') end,
        title=function() return true end,map=function() end,status=function() return '' end,
        off=function() return false end,text=function() return 'Online' end,later=function() end})
    for _=1,4*(Entry.TRIES+5) do g.tick() end
    local gave=false
    for _,l in ipairs(l3) do gave=gave or l=='entry: hooks not on until the mod reloads: the menu classes were not '
        ..'found in '..Entry.TRIES..' looks' end
    assert(gave==walk and env.looks==(walk and Entry.TRIES or Entry.TRIES+5),tostring(walk)..' '..env.looks)
end
env.walk=false
-- Hooks that fail: one line, never tried again this Lua load.
local lines2,hooks2={},{}
env.raise,env.ready,env.menu='hook',true,set
local f=Entry.new({log=function(l) lines2[#lines2+1]=l end,engine=E,hook=function(p,cb) hooks2[p]=cb end,
    title=function() return true end,map=function() end,status=function() return '' end,off=function() return false end,
    text=function() return 'Online' end,later=function() end})
for _=1,12 do f.tick() end
local tries=0
for _,l in ipairs(lines2) do if l:find('hooks not on',1,true) then tries=tries+1 end end
assert(tries==1 and env.menus==26,'Not retried; no menu look without hooks')
local why=false
for _,l in ipairs(lines2) do why=why or l:find('^entry: hooks not on until the mod reloads: .*no such function')~=nil end
assert(why,table.concat(lines2,'|'))
env.raise=nil

-- With the Online flow (accept): an accept on ShortCut opens it, with its line and no notice; a flow that does not open
-- (no kit, already open) gives the notice's line instead.
do
    local l4,h4,opened,ans,said4={},{},0,true,0
    env.raise,env.ready,env.menu=nil,true,set
    local g=Entry.new({log=function(l) l4[#l4+1]=l end,engine=E,hook=function(p,cb) h4[p]=cb end,
        title=function() return true end,map=function() end,status=function() return '' end,
        off=function() return false end,text=function() return 'Online' end,later=function() said4=said4+1 end,
        accept=function() opened=opened+1; return ans end})
    assert(g.menu()==nil,'no title menu yet')
    for _=1,5 do g.tick() end
    assert(g.menu()==set,'SB\'s live title menu, for the title look')
    h4.event(button,'PressAccept')
    assert(opened==1 and said4==0 and l4[#l4]=='entry: Online accepted: the Online flow opens',l4[#l4])
    assert(l4[#l4-1]=='entry: event PressAccept on WB_Lobby_Menu_Btn_ShortCut (the Online entry) (last input gamepad: no)')
    ans=false
    h4.event(button,'PressAccept')
    assert(opened==2 and said4==1 and l4[#l4]=='entry: Online accepted; it opens in a later build (no action)')
    h4.event(other,'PressAccept')
    assert(opened==2)
end

-- Left clicks (o.clicks, read each title pass): an accept only with ShortCut shown under the mouse, at the title, the
-- flow not open nor closed since the last pass; presses at other times are dropped; a click and a PressAccept less than
-- SAME s apart are one accept (either order); a click elsewhere is said once a visit; no count is said once a load.
do
    local l5,h5,opened,now,busy,title,presses={},{},0,10,false,true,0
    env.raise,env.ready=nil,true
    button.vis,button.hovered=1,true
    local g=Entry.new({log=function(l) l5[#l5+1]=l end,engine=E,hook=function(p,cb) h5[p]=cb end,
        title=function() return title end,map=function() end,status=function() return '' end,
        off=function() return false end,text=function() return 'Online' end,later=function() error('no notice') end,
        accept=function() opened=opened+1; return true end,busy=function() return busy end,
        clicks=function() local n=presses; presses=0; return n end,clock=function() return now end})
    local function click(n) presses=presses+(n or 1); now=now+1; g.tick() end
    env.menu=nil
    presses=2
    for _=1,5 do g.tick() end
    assert(button.vis==1 and opened==0 and presses==0,'Presses before ShortCut shows: dropped')
    env.menu=set
    for _=1,3 do g.tick() end -- Pass 8: shown.
    assert(button.vis==0 and opened==0)
    button.hovered=false
    click(); click()
    assert(opened==0)
    local said=0
    for _,l in ipairs(l5) do if l=='entry: a click at the title, not on Online (said once a visit)' then said=said+1 end end
    assert(said==1,table.concat(l5,'|'))
    button.hovered=true
    click(2)
    assert(opened==1 and l5[#l5]=='entry: Online accepted: the Online flow opens'
        and l5[#l5-1]=='entry: click on WB_Lobby_Menu_Btn_ShortCut (the Online entry)',table.concat(l5,'|'))
    now=now+0.2
    h5.event(button,'PressAccept')
    assert(opened==1 and l5[#l5]=='entry: Online accepted by event 0.20 s after the click: the same accept (dropped)',
        l5[#l5])
    now=now+1
    h5.event(button,'PressAccept')
    assert(opened==2)
    presses=1; now=now+0.1; g.tick()
    assert(opened==2 and l5[#l5]:find('Online accepted by click 0.10 s after the event',1,true),l5[#l5])
    busy=true
    click()
    assert(opened==2 and presses==0,'The flow open: its clicks are dropped')
    busy=false
    click()
    assert(opened==2 and presses==0,'A click made just before the flow closed does not open it again')
    click()
    assert(opened==3)
    button.vis=1
    click()
    assert(opened==3,'ShortCut not shown: no accept')
    button.vis=0
    title=false
    click()
    assert(opened==3 and presses==1,'Away from the title: not read')
    title=true
    button.hovered=false
end
-- No count (the window behind another, the closet module off): said once with each cause, nothing else.
do
    local l6,n6={},0
    local g=Entry.new({log=function(l) l6[#l6+1]=l end,engine=E,hook=function() end,
        title=function() return true end,map=function() end,status=function() return '' end,
        off=function() return false end,text=function() return 'Online' end,later=function() end,
        accept=function() n6=n6+1; return true end,clicks=function() return nil end})
    for _=1,20 do g.tick() end
    local c=0
    for _,l in ipairs(l6) do if l:find('entry: no left click count (the game window is not in front,',1,true) then c=c+1 end end
    assert(c==1 and n6==0,table.concat(l6,'|'))
end

-- sbo off: ShortCut collapsed again; nothing after.
st.title,st.map=true,nil
passes(4)
assert(button.vis==0)
e.stop()
assert(button.vis==1 and has('entry: sbo off: ShortCut collapsed again'))
n=#lines
hooks.event(button,'PressAccept'); hooks.refresh(set); passes(8)
assert(#lines==n and button.vis==1 and said==1,'Stopped: silent')
print('entry_test ok')
