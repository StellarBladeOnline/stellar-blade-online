-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/talk_box.lua with a fake kit and trainer/talk.lua: shown with the input held once the talk opens,
-- the speaker and the line drawn, the list's rows with the focus, a click on a row picks it, the mouse points, hidden
-- and the input given back BACK s after the talk went to a page or ended, closed in a fight, stop() gives the input
-- back at once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Box=require('fight.classes.ui.talk_box')
local Talk=require('fight.classes.trainer.talk')
local W=require('ui.text').en
local T=W.classes.trainer.talk
local t,fight,kept,pages=0,false,'lancer',0
local function txt() local s='' return {set=function(v) s=v end,get=function() return s end} end
local function row()
    local r={label='',state='normal',hover=false}
    function r.set(l,_,st) r.label,r.state=l,st end
    function r.hovered() return r.hover end
    return r
end
local kit={shown=false,inputs={},sounds={}}
local view
function kit.add(name,_,build)
    assert(name==Box.GROUP)
    view=build({text=function() return txt() end,row=function() return row() end})
end
function kit.view() return view end
function kit.off() return false end
function kit.show(_,on) kit.shown=on end
function kit.input(on) kit.inputs[#kit.inputs+1]=on end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
local talk=Talk.new({words=function() return W end,state=function() return 'lancer' end,price=function() end,
    respec=function() return true end,page=function() pages=pages+1 return true end,tree=function() return true end,
    store={load=function() return kept end,save=function(s) kept=s end},say=function() end,
    now=function() return t end,rand=function() return 1 end})
local box=Box.new({kit=kit,talk=talk,words=function() return W end,now=function() return t end,
    fighting=function() return fight end,away=function() return false end})
box.tick()
assert(not box.is_open() and not kit.shown and #kit.inputs==0,'closed: nothing shown, no input taken')
talk.start(); box.tick()
assert(box.is_open() and kit.shown and kit.inputs[1]==true,'open: shown, the input held')
assert(view.who.get()==T.who.aria and view.line.get()==T.common[1][1][2],'the speaker and the line')
assert(view.rows[1].label=='','no rows while lines play')
box.nav('select'); assert(view.who.get()==T.who.eve,'Select: the next line')
box.nav('click'); box.nav('select')
assert(view.line.get()=='' and view.rows[1].label==T.rows.class and view.rows[1].state=='focus','the list, focus on the first')
assert(view.rows[4].label==T.rows.close and view.rows[4].state=='normal')
box.nav('down'); assert(view.rows[2].state=='focus' and view.rows[1].state=='normal','down moves the focus')
-- the mouse: a hovered row takes the focus each HOVER s
view.rows[3].hover=true; t=t+1; box.frame(); assert(view.rows[3].state=='focus','the mouse points')
view.rows[3].hover=false
-- a click on Change class: her page, the box hidden, the input given back BACK s later
view.rows[1].hover=true; box.nav('click'); view.rows[1].hover=false
assert(pages==1 and not box.is_open() and not kit.shown,'a click picks: the page, the box hidden')
assert(#kit.inputs==1,'the input not given back at once')
t=t+Box.BACK; box.tick(); assert(kit.inputs[2]==false,'given back BACK s later')
-- back from the page: the closing talk shows again with the input
talk.back(); box.tick()
assert(box.is_open() and kit.inputs[3]==true and view.line.get()==T.kept[1][1][2],'the closing talk, the input held')
-- a fight closes it
fight=true; box.tick(); assert(not box.is_open() and not talk.is_open(),'a fight closes it')
fight=false
-- stop: the input back at once
talk.start(); box.tick(); local n=#kit.inputs
box.stop(); assert(not box.is_open() and kit.inputs[n+1]==false,'stop: the input back at once')
print('talk_box_test: ok')
