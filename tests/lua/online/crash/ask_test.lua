-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The crash reports' question (online/crash/ask.lua) on a fake kit and a fake link: when it shows, both answers by keys
-- or pad words and by the mouse, the one line each writes, every way out that writes nothing, a write that fails, and
-- front(), which puts it before the coop saves' question.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local Ask=require('online.crash.ask')
local clock=0
os.clock=function() return clock end
local calls,state,view,panel={},{},nil,nil
local kit={}
function kit.add(name,place,build)
    assert(name=='crash' and place.hit and not place.shown,'Hidden, and it takes the mouse')
    local b={}
    function b.panel(_,y,_,h) panel=y+h end
    function b.shade(x,y,w,h) assert(x<=-1920 and y<=-1080 and x+w>=5760 and y+h>=3240,'No click goes through') end
    function b.text(_,_,s) local t={s=s}; t.set=function(v) t.s=v end; return t end
    function b.row()
        local r={}
        r.set=function(l,_,st) r.l,r.st=l,st end
        r.hovered=function() return r.hover==true end
        return r
    end
    function b.hints(_,y,_,list)
        assert(y+66<=panel,'The key icons stay inside the panel')
        local out={}
        for i in ipairs(list) do out[i]=b.text() end
        return out
    end
    view=build(b)
end
function kit.off() return state.off==true end
function kit.whole() return state.whole~=false and not state.off end
function kit.view() return not state.off and view or nil end
function kit.show(_,on) calls[#calls+1]='show '..tostring(on) end
function kit.sound() end
function kit.input(on,who)
    assert(who=='crash')
    if state.input~=on then state.input=on; calls[#calls+1]='input '..tostring(on) end
end
local FILE='\239\187\191# mine\r\ncrash_reports=ask\r\nchat=off\r\n'
local file,writes,refuse,said,logs,settings,ask,guide,screen
local link={settings_text=function() return file end,
    write_settings=function(text) if refuse then return false,refuse end; writes=writes+1; file=text; return true end}
local function new(value)
    calls,state,said,logs={},{input=false},{},{}
    file,writes,refuse,guide,screen=FILE,0,nil,false,false
    settings={crash_reports=value or 'ask'}
    ask=Ask.new({kit=kit,link=link,settings=settings,theme={shade='shade'},words=function() return T.en end,
        say=function(text,en) said[#said+1]={text,en} end,log=function(line) logs[#logs+1]=line end,
        wait=function() return guide end,busy=function() return screen end})
end
local function quarter(world,title) clock=clock+0.25; ask.slow(world,title) end
local function shown() new(); quarter(false,true); assert(ask.is_open()) end
local function focus() for i,r in ipairs(view.rows) do if r.st=='focus' then return i end end end

-- When it shows: at the title only, once the kit has its whole look, not while the guide or another screen is open.
new()
assert(ask.waiting(),'Still to open: the coop saves\' question waits')
quarter(false,false); quarter(true,false); quarter(true,true); assert(not ask.is_open(),'Not off the title')
guide=true; quarter(false,true); assert(not ask.is_open(),'The guide first')
guide,screen=false,true; quarter(false,true); assert(not ask.is_open(),'Not over another screen')
screen,state.whole=false,false; quarter(false,true); assert(not ask.is_open() and #calls==0,'Not before the whole look')
state.whole=true; quarter(false,true)
assert(ask.is_open() and ask.waiting() and table.concat(calls,'|')=='show true|input true',table.concat(calls,'|'))
assert(view.title.s=='CRASH REPORTS' and view.body[1].s==T.en.crash.lines[1])
assert(view.rows[1].l=="Don't send" and view.rows[2].l=='Send crash reports' and focus()==1,'The cursor starts on No')
assert(view.hints[1].s=='Move' and view.hints[2].s=='Select' and view.hints[3].s=="Don't send")
for _,value in ipairs({'on','off'}) do
    new(value); quarter(false,true)
    assert(not ask.is_open() and not ask.waiting() and #calls==0,value..': answered, no question')
end

-- The answers by the words the keys and the pad send; select counts from 1 s, the arrows and back at once.
shown()
ask.nav('select'); clock=clock+0.9; ask.nav('select'); assert(ask.is_open() and writes==0,'Not in its first second')
ask.nav('down'); assert(focus()==2); ask.nav('down'); assert(focus()==1,'It wraps'); ask.nav('up'); assert(focus()==2)
clock=clock+0.2; ask.nav('select')
assert(file==FILE:gsub('=ask','=on') and writes==1 and settings.crash_reports=='on','Only its own line changes')
assert(not ask.is_open() and not ask.waiting() and #said==0)
assert(logs[1]=='crash reports: crash_reports=on saved in sbo-settings.txt',logs[1])
ask.tick(clock+0.1); assert(state.input,'Not yet'); ask.tick(clock+0.2); assert(not state.input,'The input is back')
quarter(false,true); assert(not ask.is_open())
shown(); clock=clock+1; ask.nav('select')
assert(file==FILE:gsub('=ask','=off') and settings.crash_reports=='off','The first row: off')
shown(); ask.nav('down'); ask.nav('back')
assert(file==FILE:gsub('=ask','=off') and settings.crash_reports=='off' and not ask.is_open(),'Back: Don\'t send')
-- The mouse: a click on a row, from 1 s; a click on none does nothing.
for i,value in ipairs({'off','on'}) do
    shown(); view.rows[i].hover=true
    ask.nav('click'); assert(ask.is_open(),'Not in its first second')
    clock=clock+1; view.rows[i].hover=nil; ask.nav('click'); assert(ask.is_open() and writes==0,'On no row')
    view.rows[i].hover=true; ask.nav('click'); view.rows[i].hover=nil
    assert(not ask.is_open() and settings.crash_reports==value and file==FILE:gsub('=ask','='..value),value)
end

-- Every other end writes nothing, stays ask and does not ask again in this Lua load.
local function unanswered(what)
    assert(not ask.is_open() and writes==0 and settings.crash_reports=='ask' and not ask.waiting(),what)
    quarter(false,false); quarter(false,true); assert(not ask.is_open(),what..': once a Lua load')
end
shown(); ask.nav('down')
for _=1,239 do quarter(false,true) end
assert(ask.is_open()); quarter(false,true); unanswered('60 s with no key, the cursor on Send')
shown(); quarter(false,false); unanswered('the title left')
shown(); quarter(true,true); unanswered('a save loaded')
shown(); ask.nav('down'); ask.close(); unanswered('sbo ui reset')

-- SB's title menu comes up after its map and takes the focus: the watchdog closes the question before she saw it. With
-- no key pressed it shows again 5 s later, three times in all. The coop saves' question waits meanwhile.
shown()
for n=1,2 do
    ask.close()
    assert(not ask.is_open() and ask.waiting(),n..': still to answer')
    quarter(false,true); assert(not ask.is_open(),n..': not at once')
    clock=clock+5; quarter(false,true); assert(ask.is_open(),n..': shown again')
end
ask.close(); unanswered('closed three times')
clock=clock+10; quarter(false,true); assert(not ask.is_open(),'Not a fourth time')
shown(); state.off=true; ask.nav('back'); assert(ask.is_open() and writes==0,'Unseen: no key counts')
quarter(false,true); state.off=false; unanswered('the UI off')
shown(); ask.stop(); ask.nav('back'); unanswered('sbo off')

-- A write that fails, or a file that cannot be read: said, and the setting stays ask.
for _,case in ipairs({{'disk full',FILE,'disk full'},{nil,nil,'sbo-settings.txt cannot be read'}}) do
    shown(); refuse,file=case[1],case[2]
    ask.nav('down'); clock=clock+1; ask.nav('select')
    assert(said[1][1]=='Not saved: '..case[3] and said[1][2]==said[1][1],said[1][1])
    unanswered(case[3])
end

-- front(): one object for main.lua. Each key goes here while this question is open, else to the next one.
new()
local got={}
local next_open=false
local pair=ask.front({is_open=function() return next_open end,nav=function(what) got[#got+1]='nav '..what end,
    tick=function() got[#got+1]='tick' end,close=function(keep) got[#got+1]='close '..tostring(keep) end,
    slow=function() got[#got+1]='slow waiting='..tostring(ask.waiting()) end,stop=function() got[#got+1]='stop' end})
pair.slow(false,true)
assert(pair.is_open() and ask.is_open() and got[1]=='slow waiting=true','Open before the next one looks')
pair.nav('down'); assert(#got==1 and focus()==2)
pair.nav('back'); assert(not pair.is_open()); pair.slow(false,true)
assert(got[2]=='slow waiting=false','Answered: the next question may open')
next_open=true; assert(pair.is_open())
pair.nav('down'); pair.tick(clock+1); pair.close(true); pair.stop()
assert(table.concat(got,'|',3)=='nav down|tick|close true|stop' and not state.input,table.concat(got,'|'))
io.stdout:write('ask_test ok\n')
