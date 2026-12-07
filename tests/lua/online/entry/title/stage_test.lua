-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title stage (online/entry/title/stage.lua) over a fake engine, native part and creator: the loading screen's
-- lines (two lines in one rich text, put on again until a widget took them), its tips stopped and lifted; the stage
-- package asked once, ready once both are loaded through (asked again once freed), its time and memory said; the
-- creator refused before the load and off the title, then opened on a spawned stage with its volume and the title's
-- widgets collapsed, its native asks routed to sbo_title_studio_*; the stage removed once the native part answers idle
-- after the creator closed, or when the title is left, or at sbo off (kept while the native part still holds it); the
-- release handed back each time; the title menu collapsed and given back;
-- while the creator is open the title widgets SB shows again collapsed again (said once a class) and given back at the
-- close, one set of probe lines PROBE s after the open (a probe that does not read says why).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Title=require('online.entry.title.stage')

local function world()
    local w={log={},calls={},native_calls={},answer={},tips=0,black=true,loaded={},at_title=true,t=0}
    local function rec(s) w.calls[#w.calls+1]=s end
    w.game={
        black=function(hold,fade) rec('black '..hold..' '..fade); return w.black end,
        tip=function(text) w.tip_text=text; return w.tips end,
        hide_lobby=function() rec('hide lobby'); return {'kept'} end,
        hide_menu=function() rec('hide menu'); return {'menu','logo'} end,
        show_lobby=function(k) rec('show lobby '..tostring(k[1])) end,
        load_async=function(path) rec('load '..path:match('[^/.]+$')) end,
        loaded=function(path) return w.loaded[path] and {path=path} or nil end,
        spawn=function(class,at) rec('spawn '..class.path:match('[^/.]+$')..' '..at.Z); return 'studio','S' end,
        env=function(env,at,scale,priority,radius)
            rec(('env %s %.1f %.1f %d %d'):format(env.path:match('[^/.]+$'),at.Z,scale,priority,radius))
            return 'volume','V'
        end,
        hold_lobby=function(kept)
            rec('hold lobby')
            local again=w.again or {}
            for _,class in ipairs(again) do kept[#kept+1]=class end
            return again
        end,
        probe_widgets=function() return 'W' end,probe_view=function() return 'V' end,
        probe_world=function() error('no player controller') end,probe_studio=function(a) return 'S '..a end,
        probe_light=function() return 'L' end,
        destroy=function(_,full) rec('destroy '..full) end}
    w.creator={
        open=function(o)
            rec('creator open '..o.slot..' '..tostring(o.first_time))
            w.opened=o
            if w.refuse then return false,w.refuse end
            o.ask('enter')
            return true
        end,
        close=function() rec('creator close'); local o=w.opened; w.opened=nil; if o then o.done(nil) end end,
        release=function() rec('release') end}
    w.title=Title.new({game=w.game,log=function(m) w.log[#w.log+1]=m end,clock=function() return w.t end,
        title=function() return w.at_title end,creator=function() return w.creator end,
        native=function(name)
            local which=name:match('^sbo_title_(.+)$')
            return function(...)
                assert(select('#',...)==8,name)
                w.native_calls[#w.native_calls+1]=which
                return table.unpack({...},1,w.answer[which] or 1)
            end
        end})
    return w
end
local function joined(t) return table.concat(t,', ') end
local function said(w,text)
    for _,l in ipairs(w.log) do if l:find(text,1,true) then return true end end
    return false
end

assert(Title.text('A','B')=='A\n<Test_Gray>B</>' and Title.text('A')=='A' and Title.text('A','')=='A')

-- The loading screen: SB's black, the tips stopped, the two lines put on at each tick until a widget took them.
local w=world()
assert(w.title.loading.show('Connexion au serveur SBO...','Lecture de tes personnages'))
assert(joined(w.calls)=='black 120 0.5' and joined(w.native_calls)=='loading_quiet',joined(w.native_calls))
assert(w.tip_text=='Connexion au serveur SBO...\n<Test_Gray>Lecture de tes personnages</>')
w.tip_text=nil
w.title.tick()
assert(w.tip_text,'No widget took the lines: put on again at the tick')
w.tips,w.tip_text=1,nil
w.title.tick()
assert(w.tip_text,'Taken now')
w.tip_text=nil
w.title.tick()
assert(w.tip_text==nil,'Not again once taken')
w.native_calls={}
assert(w.title.loading.hide() and joined(w.native_calls)=='loading_lift')
assert(w.title.loading.hide() and #w.native_calls==1,'Lifted once')
w.black=false
local ok,why=w.title.loading.show('x')
assert(not ok and why=='SB made no loading screen (no UI manager)')

-- The package: asked once, ready once both are in, its time and memory in the log.
w=world()
assert(not w.title.stage.ready())
ok,why=w.title.stage.open_creator(1,true,function() end)
assert(not ok and why=='the stage package is not loaded yet')
ok,why=w.title.stage.load()
assert(ok and why=='loading' and joined(w.calls)=='load BP_Studio_GameMenu_C, load UIStudio_NEW_ENV',joined(w.calls))
assert(w.title.stage.load() and #w.calls==2,'Asked once')
assert(joined(w.native_calls)=='memory' and said(w,'stage package asked'))
w.loaded[Title.STUDIO]=true
w.t=61
w.title.tick()
assert(not w.title.stage.ready() and said(w,'stage package not in after 60 s'))
w.loaded[Title.ENV]=true
w.t=64.25
w.title.tick()
assert(w.title.stage.ready() and said(w,'stage package loaded in 64.2 s'),w.log[#w.log])
assert(joined(w.native_calls)=='memory, memory')
-- Freed by the collector after the load: not ready, asked again, ready once back in.
w.loaded[Title.ENV]=nil
w.calls={}
assert(not w.title.stage.ready() and said(w,'the stage package was freed: asked again'))
assert(joined(w.calls)=='load BP_Studio_GameMenu_C, load UIStudio_NEW_ENV',joined(w.calls))
ok,why=w.title.stage.open_creator(1,true,function() end)
assert(not ok and why=='the stage package is not loaded yet')
w.loaded[Title.ENV]=true
w.title.tick()
assert(w.title.stage.ready())
w.native_calls={}
-- Already in memory: ready at once, no ask.
local v=world()
v.loaded[Title.STUDIO],v.loaded[Title.ENV]=true,true
assert(select(2,v.title.stage.load())=='ready' and #v.calls==0)

-- The creator: off the title, then open on the spawned stage, the title's widgets collapsed, its asks the title's.
w.at_title=false
ok,why=w.title.stage.open_creator(1,true,function() end)
assert(not ok and why=='the title is not shown')
w.at_title=true
w.calls,w.native_calls={},{}
local result='none'
ok=w.title.stage.open_creator(2,true,function(r) result=r end)
assert(ok)
assert(joined(w.calls)=='spawn BP_Studio_GameMenu_C 0, env UIStudio_NEW_ENV 245.1 15.7 1000 5000, hide lobby, '
    ..'creator open 2 true',joined(w.calls))
assert(joined(w.native_calls)=='memory, studio_enter',joined(w.native_calls))
ok,why=w.title.stage.open_creator(3,false,function() end)
assert(not ok and why=='the creator is open')
-- The creator hands its result: the stage stays until the native part answers idle.
w.calls,w.native_calls={},{}
w.opened.done({id='kaya',slot=2,name='Lin'})
assert(result.id=='kaya')
w.answer.studio_state=6 -- leaving
w.title.tick()
assert(#w.calls==0 and joined(w.native_calls)=='studio_state')
w.answer.studio_state=8 -- idle
w.title.tick()
assert(joined(w.calls)=='destroy S, destroy V, show lobby kept, release',joined(w.calls))
w.calls={}
w.title.tick()
assert(#w.calls==0,'Removed once')

-- A refused creator open: the stage removed at once, the why given back.
w.refuse='the character creator is open'
w.calls={}
ok,why=w.title.stage.open_creator(1,false,function() end)
assert(not ok and why=='the character creator is open')
assert(joined(w.calls):find('destroy S, destroy V, show lobby kept, release',1,true),joined(w.calls))
w.refuse=nil

-- The title left with the creator open: the creator closed (nil to done), nothing destroyed (the map took it).
-- Released.
w.calls={}
result='none'
assert(w.title.stage.open_creator(1,false,function(r) result=r end))
w.calls={}
w.at_title=false
w.title.tick()
assert(result==nil and joined(w.calls)=='creator close, release',joined(w.calls))
w.at_title=true

-- sbo off with the creator open and the native part idle: closed, lifted, removed.
w.calls,w.native_calls={},{}
assert(w.title.stage.open_creator(1,false,function() end))
assert(w.title.loading.show('a','b'))
w.calls,w.native_calls={},{}
w.title.stop()
assert(joined(w.calls)=='creator close, destroy S, destroy V, show lobby kept, release',joined(w.calls))
assert(joined(w.native_calls)=='loading_lift, studio_state',joined(w.native_calls))
-- sbo off while the native part still holds the stage (entering, on, leaving): the title's widgets back, the studio
-- kept for SB's exit and its finalizer; dropped at the first tick that reads idle (after the next coop on).
for _,held in ipairs({2,1,6}) do
    w.calls={}
    assert(w.title.stage.open_creator(1,false,function() end))
    w.answer.studio_state=held
    w.calls={}
    w.title.stop()
    assert(joined(w.calls)=='creator close, show lobby kept',held..': '..joined(w.calls))
    assert(said(w,"stage kept until SB's exit ran"))
    w.calls={}
    w.title.stop()
    assert(#w.calls==0,'Kept at a second stop')
    w.title.tick()
    assert(#w.calls==0,'Kept while the native part holds it')
    ok,why=w.title.stage.open_creator(1,false,function() end)
    assert(not ok and why=='the creator is open',why)
    w.answer.studio_state=8
    w.title.tick()
    assert(joined(w.calls)=='destroy S, destroy V, release',joined(w.calls))
end
-- Kept at sbo off, then the title left: nothing destroyed (the map took it), released.
assert(w.title.stage.open_creator(1,false,function() end))
w.answer.studio_state=1
w.title.stop()
w.calls={}
w.at_title=false
w.title.tick()
assert(joined(w.calls)=='release',joined(w.calls))
w.at_title,w.answer.studio_state=true,8
-- stage.close() with the creator open: the creator closes; the stage goes at the native idle.
w.calls={}
assert(w.title.stage.open_creator(1,false,function() end))
w.calls={}
w.answer.studio_state=8
assert(w.title.stage.close())
w.title.tick()
assert(joined(w.calls)=='creator close, destroy S, destroy V, show lobby kept, release',joined(w.calls))

-- The title menu: collapsed once while the list shows, given back once; off the title nothing; given back at sbo
-- off; forgotten when the title is left (the widgets went with the map).
w.calls,w.log={},{}
w.title.menu(true)
w.title.menu(true)
assert(joined(w.calls)=='hide menu' and said(w,'title menu hidden (2 widgets)'),joined(w.calls))
w.title.menu(false)
w.title.menu(false)
assert(joined(w.calls)=='hide menu, show lobby menu' and said(w,'title menu back'),joined(w.calls))
w.calls,w.at_title={},false
w.title.menu(true)
assert(#w.calls==0,'Not off the title')
w.at_title=true
w.title.menu(true)
w.calls={}
w.title.stop()
assert(joined(w.calls)=='show lobby menu',joined(w.calls))
w.title.menu(true)
w.at_title=false
w.title.tick()
w.at_title=true
w.calls={}
w.title.menu(false)
assert(#w.calls==0,'Forgotten with the map')
-- The characters module off: its stub answers nothing.
w.creator={}
ok,why=w.title.stage.open_creator(1,false,function() end)
assert(not ok and why=='the characters module is off')
-- No native part: logged once, the loading screen still shows.
local n=world()
n.title=Title.new({game=n.game,log=function(m) n.log[#n.log+1]=m end,title=function() return true end,
    creator=function() return n.creator end})
assert(n.title.loading.show('a') and n.title.loading.show('b'))
local count=0
for _,l in ipairs(n.log) do if l:find('has no sbo_title_loading_quiet',1,true) then count=count+1 end end
assert(count==1,count)

-- The creator open: the widgets hidden said; SB's re-shown widgets collapsed again each KEEP s, said once a class,
-- given back with the rest at the close; one set of probes PROBE s after the open.
local h=world()
h.loaded[Title.STUDIO],h.loaded[Title.ENV]=true,true
h.title.stage.load()
assert(h.title.stage.open_creator(1,true,function() end))
assert(said(h,'title: title widgets hidden: 1 (nil nil)'),h.log[#h.log])
h.calls,h.native_calls={},{}
h.title.tick()
assert(#h.calls==0 and #h.native_calls==0,'Nothing before KEEP s')
h.again={'WB_Lobby_Background_C'}
h.t=Title.KEEP
h.title.tick()
h.t=2*Title.KEEP
h.title.tick()
assert(joined(h.calls)=='hold lobby, hold lobby',joined(h.calls))
local count=0
for _,l in ipairs(h.log) do
    if l=='title: SB showed WB_Lobby_Background_C again: collapsed again' then count=count+1 end
end
assert(count==1,'Said once a class: '..count)
assert(#h.native_calls==0,'No probe before PROBE s')
h.t=Title.PROBE
h.title.tick()
assert(said(h,'title: probe widgets: W') and said(h,'title: probe view: V') and said(h,'title: probe stage: S studio'))
assert(said(h,'title: probe world: not read: '))
assert(said(h,'title: probe light: L'),'SB\'s lighting collection read with the probes')
assert(said(h,'title: probe fade: read in the next "title stage: fade read"'))
assert(joined(h.native_calls)=='fade',joined(h.native_calls))
h.t,h.native_calls=Title.PROBE+10,{}
h.title.tick()
assert(not joined(h.native_calls):find('fade',1,true),'Probed once an open')
-- The close: the kept list (with the widget SB showed again) given back; no hold once the creator closed.
h.shown=nil
h.game.show_lobby=function(k) h.shown=k end
h.answer.studio_state=8
h.calls={}
assert(h.title.stage.close())
h.title.tick()
assert(h.shown and h.shown[#h.shown]=='WB_Lobby_Background_C','Given back at the close')
assert(not joined(h.calls):find('hold',1,true),joined(h.calls))
assert(said(h,'title: probe step 1 (none): nothing changed'),'The first open changes nothing')

-- One probe step a creator open, in Title.STEPS's order; each undone at the close.
h.game.view=function() return 'cam',{X=-304,Y=18,Z=541} end
h.game.place=function(a,at) h.calls[#h.calls+1]=('place %s %.0f %.0f %.0f'):format(a,at.X,at.Y,at.Z) end
h.game.hide_meshes=function(a) h.calls[#h.calls+1]='hide meshes '..a; return {'m1','m2'} end
h.game.unhide=function(hid) h.calls[#h.calls+1]='unhide '..#hid end
h.game.exposure=function(on,bias) h.calls[#h.calls+1]='exposure '..tostring(on)..' '..bias; return 'read back' end
h.game.lamp=function(at,i,r) h.calls[#h.calls+1]=('lamp %.0f %d %d'):format(at.X,i,r); return 'lamp','L' end
h.game.apply_env=function(env) h.calls[#h.calls+1]='apply '..env.path:match('[^/.]+$') end
h.game.unapply_env=function() h.calls[#h.calls+1]='unapply' end
local function cycle(n,want_step,want_undo)
    h.answer.studio_state=nil
    h.t=100*n
    assert(h.title.stage.open_creator(1,false,function() end),'open '..n)
    h.calls={}
    h.t=100*n+Title.PROBE
    h.title.tick()
    local name=Title.STEPS[(n-1)%#Title.STEPS+1]
    local line
    for _,l in ipairs(h.log) do if l:find('title: probe step '..n..' ('..name..')',1,true) then line=l end end
    assert(line,'step '..n..' said')
    assert(joined(h.calls):find(want_step,1,true),n..': '..joined(h.calls))
    h.calls={}
    h.answer.studio_state=8
    assert(h.title.stage.close())
    h.title.tick()
    assert(joined(h.calls):find(want_undo,1,true),n..' undo: '..joined(h.calls))
    return line
end
assert(cycle(2,'place cam -1104 18 741','place cam -304 18 541'):find('to -1104 18 741',1,true))
assert(cycle(3,'hide meshes studio','unhide 2'):find('2 meshes hidden',1,true))
assert(cycle(4,'exposure true 3','exposure false 0'):find('read back',1,true))
assert(cycle(5,'lamp -4 50000 3000','destroy L'))
assert(cycle(6,'apply UIStudio_NEW_ENV','unapply'))
assert(cycle(7,'','')=='title: probe step 7 (none): nothing changed','The cycle starts over')
print('online_entry_title_stage_test ok')
