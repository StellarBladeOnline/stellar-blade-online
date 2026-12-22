-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/intro/intro.lua: Lily's six lines one Select each, Back never skips, the last line with the two rows
-- under it, up and down move the focus, the mouse points, Show me around plays its answer and then starts the guide
-- with the intro marked seen, Later plays its answer and marks it without the guide; stop() closes it unmarked.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Intro=require('online.tour.intro.intro')
local W=require('ui.text').en
local I=W.tour.intro
local tours,dones=0,0
local intro=Intro.new({words=function() return W end,tour=function() tours=tours+1 end,
    done=function() dones=dones+1 end})
assert(#I.lines==6,'six lines in four beats')
assert(intro.view()==nil and intro.start() and not intro.start(),'opens once')
for i=1,5 do
    assert(intro.view().text==I.lines[i] and intro.view().rows==nil,'line '..i)
    intro.nav('back'); assert(intro.view().text==I.lines[i],'Back does not skip line '..i)
    intro.nav(i%2==0 and 'next' or 'select')
end
local v=intro.view()
assert(v.text==I.lines[6] and v.rows[1]==I.rows.tour and v.rows[2]==I.rows.later and v.focus==1,'the choice')
intro.nav('next'); intro.nav('back'); assert(intro.view().rows,'a click outside the rows or Back picks nothing')
intro.nav('down'); assert(intro.view().focus==2); intro.nav('down'); assert(intro.view().focus==1,'down wraps')
intro.nav('point',2); assert(intro.view().focus==2); intro.nav('point',3); assert(intro.view().focus==2)
intro.nav('up'); intro.nav('select')
assert(intro.view().text==I.answers.tour and tours==0 and dones==0,'Show me around: its answer first')
intro.nav('select')
assert(not intro.is_open() and tours==1 and dones==1,'then the guide starts, the intro marked seen')
-- Later
intro.start(); for _=1,5 do intro.nav('select') end
intro.nav('down'); intro.nav('select'); assert(intro.view().text==I.answers.later)
intro.nav('select'); assert(not intro.is_open() and tours==1 and dones==2,'Later: marked, no guide')
-- stop: closed, not marked
intro.start(); intro.nav('select'); intro.stop()
assert(not intro.is_open() and dones==2,'stop: not marked seen')
-- Her voice (o.voice, voice/voice.lua's keys): each line's wave as it shows, the answer's, nil (stop) when it closes.
local said={}
local spoken=Intro.new({words=function() return W end,tour=function() end,done=function() end,
    voice=function(k) said[#said+1]=k or 'stop' end})
spoken.start(); for _=1,5 do spoken.nav('select') end
spoken.nav('next'); spoken.nav('select'); spoken.nav('select')
assert(table.concat(said,' ')=='intro_01 intro_02 intro_03 intro_04 intro_05 intro_06 answer_tour stop',table.concat(said,' '))
said={}; spoken.start(); spoken.stop()
assert(table.concat(said,' ')=='intro_01 stop','stop cuts her voice')
-- The camera (o.look, intro/pan.lua's): on Lily, on Adam with his line, on Aria with her two, on Lily with the last
-- line and her answer, back on EVE when the intro closes.
local seen={}
local shot=Intro.new({words=function() return W end,tour=function() end,done=function() end,
    look=function(id) seen[#seen+1]=id or 'eve' end})
shot.start(); for _=1,5 do shot.nav('select') end
assert(table.concat(seen,' ')=='lily lily adam aria aria lily',table.concat(seen,' '))
shot.stop(); assert(#seen==7 and seen[7]=='eve','stop gives the view back')
seen={}; shot.start(); for _=1,7 do shot.nav('select') end
assert(not shot.is_open() and seen[#seen]=='eve')
-- Her answer ends by itself GAP s after her voice; Select ends it sooner; without a wave it waits for Select.
local t,secs,ended=0,2,0
local timed=Intro.new({words=function() return W end,tour=function() end,done=function() ended=ended+1 end,
    voice=function() return secs end,now=function() return t end})
local function answer() timed.start(); for _=1,5 do timed.nav('select') end timed.nav('down'); timed.nav('select') end
timed.start(); t=t+60; timed.tick(); assert(timed.view().text==I.lines[1],'a line before the answer waits for Select')
timed.stop()
answer(); t=t+secs+Intro.GAP-0.01; timed.tick(); assert(timed.is_open(),'she still speaks')
t=t+0.02; timed.tick(); assert(not timed.is_open() and ended==1,'spoken: closed, marked')
answer(); timed.nav('select'); assert(not timed.is_open() and ended==2)
secs=nil; answer(); t=t+60; timed.tick(); assert(timed.is_open(),'no wave: the text stays'); timed.nav('select')
print('tour_intro_test ok')
