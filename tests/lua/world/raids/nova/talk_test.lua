-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/nova/talk.lua: the first talk plays Nova's three lines and marks her met, then the rows Find a party and
-- Not now; Find a party's refusal is said and the list stays; Not now plays her answer, then the talk ends; a return
-- visit plays one return line picked by o.random, then the same rows; Back ends the talk; a line gives way on its time.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Talk=require('world.raids.nova.talk')
local W=require('ui.text').en
local T=W.nova.talk
local t,met,marks,said,left,pick=0,false,0,{},0,2
local talk=Talk.new({words=function() return W end,met=function() return met end,
    mark=function() met=true marks=marks+1 end,
    party=function() return false,T.party_off end,
    say=function(f) said[#said+1]=f() end,now=function() return t end,
    random=function(n) assert(n==#T.back) return pick end})
talk.on_leave(function() left=left+1 end)
assert(#T.first==3 and #T.back==3 and #T.later==1,'three first lines, three return lines, one Not now line')
-- first talk: three lines, marked met at once
assert(talk.start() and talk.view().text==T.first[1] and marks==1,'first talk: line 1, Nova met')
assert(not talk.start(),'open already')
talk.nav('select'); assert(talk.view().text==T.first[2],'Select: line 2')
t=t+60; talk.tick(); assert(talk.view().text==T.first[3],'on its time: line 3')
talk.nav('select')
local v=talk.view()
assert(v.rows and #v.rows==2 and v.rows[1]==T.rows.party and v.rows[2]==T.rows.later,'the rows after the lines')
talk.nav('select')
assert(said[1]==T.party_off and talk.view().rows and left==1,'Find a party: refused, said, the list stays')
talk.nav('down'); talk.nav('select'); assert(talk.view().text==T.later[1],'Not now: her answer')
talk.nav('select'); assert(not talk.is_open(),'after her answer the talk ends')
-- return visit: one return line at random, no new mark
talk.start(); assert(talk.view().text==T.back[2] and marks==1,'return: the line random picked, no mark')
talk.nav('select'); v=talk.view(); assert(v.rows and v.rows[1]==T.rows.party,'return: then the same rows')
talk.nav('back'); assert(not talk.is_open(),'Back on the list ends the talk')
pick=3; talk.start(); assert(talk.view().text==T.back[3],'another pick, another line')
talk.nav('back'); talk.nav('point',2); talk.nav('select')
assert(talk.view().text==T.later[1],'the mouse picks Not now')
talk.stop(); assert(not talk.is_open() and talk.view()==nil,'stop closes')
-- a party screen that opens: the talk leaves for it
local talk2=Talk.new({words=function() return W end,met=function() return true end,mark=function() end,
    party=function() return true end,say=function() end,now=function() return t end,random=function() return 1 end})
local gone=0
talk2.on_leave(function() gone=gone+1 end)
talk2.start(); talk2.nav('select'); talk2.nav('select')
assert(gone==1 and not talk2.is_open(),'Find a party opened: the talk leaves')
print('nova_talk_test ok')
