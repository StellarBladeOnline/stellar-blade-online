-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/talk_box.lua with a fake kit and talk/talk.lua: shown with the input held once the talk opens, his
-- name and the line drawn, the list's rows with the focus, a click on a row picks it, hidden and the input given back
-- before Missions opens the page, closed in a fight, stop() gives the input back at once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Box=require('story.adam.ui.talk_box')
local Talk=require('story.adam.talk.talk')
local W=require('ui.text').en
local T=W.adam.talk
local t,fight,pages=0,false,0
local function txt() local s='' return {set=function(v) s=v end,get=function() return s end} end
local function row()
    local r={label='',state='normal',hover=false}
    function r.set(l,_,st) r.label,r.state=l,st end
    function r.hovered() return r.hover end
    return r
end
local kit={shown=false,inputs={},sounds={}}
local view,shade
function kit.add(name,_,build)
    assert(name==Box.GROUP)
    view=build({image=function(_,_,_,_,name) shade=name end,
        text=function() return txt() end,row=function() return row() end})
end
function kit.view() return view end
function kit.off() return false end
function kit.show(_,on) kit.shown=on end
local function holds() return kit.inputs[#kit.inputs]==true end
-- As the kit: a change only, none with no player controller (kit.gone).
function kit.input(on) if on~=holds() and not kit.gone then kit.inputs[#kit.inputs+1]=on end end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
-- SB's hint parts (ui/kit/parts.lua): the live ones left to right, 'text action1 [action2]' each.
_G.FText=function(x) return x end
_G.FName=function(x) return x end
local parts={}
function kit.warm_part() end
function kit.part(_,_,x,_,_,_,fill)
    local w={actions={},SetButtonClickable=function() end}
    function w.SetText(_,s) w.text=s end
    function w.SetResourceAction(_,a) w.actions[1]=a end
    function w.SetResourceAction2(_,a) if a~='None' then w.actions[2]=a end end
    fill(w)
    parts[#parts+1]={o=w,x=x}
    return parts[#parts]
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) rec.dropped=true end
local function hints()
    local live={}
    for _,p in ipairs(parts) do if not p.dropped then live[#live+1]=p end end
    table.sort(live,function(a,b) return a.x<b.x end)
    for i,p in ipairs(live) do live[i]=p.o.text..' '..table.concat(p.o.actions,' ') end
    return table.concat(live,' | ')
end
local talk=Talk.new({words=function() return W end,class=function() return 'blade' end,seen=function() return false end,
    mark=function() end,missions=function() assert(not holds(),'the page opens with the input given back') pages=pages+1 return true end,
    squad=function() return false,'no' end,say=function() end,now=function() return t end})
local box=Box.new({kit=kit,talk=talk,words=function() return W end,now=function() return t end,
    fighting=function() return fight end,away=function() return false end})
assert(shade=='shade_bottom','the shade behind the line')
box.tick()
assert(not box.is_open() and not kit.shown and #kit.inputs==0,'closed: nothing shown, no input taken')
talk.start(); box.tick()
assert(box.is_open() and kit.shown and kit.inputs[1]==true,'open: shown, the input held')
assert(view.who.get()==T.who and view.line.get()==T.first[1],'his name and the line')
assert(view.rows[1].label=='','no rows while lines play')
assert(hints()=='Select Positive | Back Negative','over the lines: Select and Back')
box.nav('click')
assert(view.line.get()==T.first[2] and view.rows[1].label=='','a click goes on to his second line')
box.nav('click')
assert(view.who.get()=='' and view.rows[1].label==T.rows.missions and view.rows[1].state=='focus','the list, focus on the first')
assert(hints()=='Move UI_DPad_Up UI_DPad_Down | Select Positive | Back Negative','over the list: Move too')
assert(view.rows[2].label==W.raids.title and view.rows[4].label==T.rows.close and view.rows[4].state=='normal')
box.nav('down'); assert(view.rows[2].state=='focus' and view.rows[1].state=='normal','down moves the focus')
local heard=#kit.sounds
for _,w in ipairs({'left','right','tab_left','tab_right','refresh'}) do box.nav(w) end
assert(view.rows[2].state=='focus' and #kit.sounds==heard,'the other keys do nothing')
view.rows[1].hover=true; box.nav('click'); view.rows[1].hover=false
assert(pages==1 and not box.is_open() and not kit.shown,'a click on Missions: the page, the box hidden')
assert(hints()=='','no hint left')
assert(kit.inputs[2]==false and #kit.inputs==2,'the input given back once, before the page')
t=t+Box.BACK; box.tick(); assert(#kit.inputs==2,'nothing more to give back')
-- a fight closes it
talk.start(); box.tick(); assert(box.is_open())
fight=true; box.tick(); assert(not box.is_open() and not talk.is_open(),'a fight closes it')
fight=false
t=t+Box.BACK; box.tick(); assert(not holds(),'the input back BACK s after the close')
-- stop: the input back at once
talk.start(); box.tick(); local n=#kit.inputs
box.stop(); assert(not box.is_open() and kit.inputs[n+1]==false,'stop: the input back at once')
-- no player controller at the one give-back tick (a map change): asked again until the kit gives the input back
talk.start(); box.tick(); assert(holds())
kit.gone=true; talk.stop(); box.tick(); t=t+Box.BACK; box.tick(); assert(holds(),'no controller: still held')
kit.gone=nil; box.tick(); assert(not holds(),'the controller is there: the input back')
print('adam_talk_box_test ok')
