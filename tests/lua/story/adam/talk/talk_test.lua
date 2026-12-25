-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/talk/talk.lua: without a class the none line, then End Conversation alone (no Missions); the first talk
-- with a class plays the framing line and marks it heard, the second opens the list at once; Missions leaves the talk
-- (closed) after on_leave, a refusal keeps the list and is said; Squad says its refusal; Back ends the talk; a line
-- gives way to the next list on its time.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Talk=require('story.adam.talk.talk')
local W=require('ui.text').en
local T=W.adam.talk
local t,class,heard,marks,said,left=0,nil,false,0,{},0
local missions_ok,raids_ok=true,true
local talk=Talk.new({words=function() return W end,class=function() return class end,
    seen=function() return heard end,mark=function() heard=true marks=marks+1 end,
    missions=function() if missions_ok then return true end return false,'no page' end,
    raids=function() if raids_ok then return true end return false,'no raids' end,
    squad=function() return false,T.squad_off end,
    say=function(f) said[#said+1]=f() end,now=function() return t end})
talk.on_leave(function() left=left+1 end)
-- no class: the none line, then End only
assert(talk.start() and talk.view().text==T.none[1],'no class: the none line')
assert(not talk.start(),'open already')
talk.nav('select')
local v=talk.view()
assert(#v.rows==1 and v.rows[1]==T.rows.close,'no class: End Conversation alone, no Missions')
assert(marks==0,'no class: the framing line is not marked')
talk.nav('select'); assert(not talk.is_open(),'End closes')
-- first talk with a class: the framing line, marked
class='blade'
talk.start(); assert(talk.view().text==T.first[1] and marks==1,'first talk: framing, marked')
assert(#T.first==2,'the framing is two lines (Schizo, 21 December 2026)')
t=t+60; talk.tick(); assert(talk.view().text==T.first[2] and not talk.view().rows and marks==1,'the second line follows')
t=t+60; talk.tick()
v=talk.view(); assert(v.rows and v.rows[1]==T.rows.missions and v.rows[2]==W.raids.title and v.rows[3]==T.rows.squad
    and v.rows[4]==T.rows.close,
    'the line gives way to the list on its time')
talk.nav('back'); assert(not talk.is_open(),'Back on the list ends the talk')
-- second talk: no framing, the list at once
talk.start(); v=talk.view(); assert(v.rows and v.rows[1]==T.rows.missions and marks==1,'second talk: the list at once')
talk.nav('down'); talk.nav('down'); talk.nav('select'); assert(said[1]==T.squad_off and talk.view().rows,'Squad: refused, the list stays')
talk.nav('up'); talk.nav('up'); missions_ok=false; talk.nav('select')
assert(left==1 and said[2]=='no page' and talk.view().rows,'Missions refused: said, the list stays')
missions_ok=true; talk.nav('select'); assert(left==2 and not talk.is_open(),'Missions: the talk leaves for the page')
talk.start(); talk.nav('down'); raids_ok=false; talk.nav('select')
assert(left==3 and said[3]=='no raids' and talk.view().rows,'Raid bosses refused: said, the list stays')
talk.nav('down'); raids_ok=true; talk.nav('select'); assert(left==4 and not talk.is_open(),'Raid bosses: the talk leaves for the page')
talk.start(); talk.nav('point',4); talk.nav('select'); assert(not talk.is_open(),'the mouse points at End')
-- speak: each line's key, text and seconds, nil once the list shows and when the talk stops
local spoke={}
local loud=Talk.new({words=function() return W end,class=function() return 'x' end,seen=function() return false end,
    mark=function() end,now=function() return 0 end,speak=function(k,text,secs)
        spoke[#spoke+1]=k or 'none'
        if k then assert(text==T.first[tonumber(k:sub(-2))] and secs>=Talk.MIN) end
    end})
loud.start() loud.nav('select') loud.nav('select') loud.stop()
assert(table.concat(spoke,' ')=='first_01 first_02 none none',table.concat(spoke,' '))
-- a voiced line shows for its wave's length and a little more, then the next one
t=0
local voiced=Talk.new({words=function() return W end,class=function() return 'x' end,seen=function() return false end,
    mark=function() end,now=function() return t end,speak=function(k) return k=='first_01' and 9 or nil end})
voiced.start() t=9 voiced.tick() assert(voiced.view().text==T.first[1],'the wave still plays')
t=9+Talk.GAP voiced.tick() assert(voiced.view().text==T.first[2],'the next line')
t=t+Talk.LINE+#T.first[2]*Talk.PER voiced.tick() assert(voiced.view().rows,'no wave: the time of its text')
print('adam_talk_test ok')
