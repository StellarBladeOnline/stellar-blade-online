-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/talk_box.lua with a fake kit and trainer/talk.lua: shown with the input held once the talk opens,
-- the speaker and the line drawn, the list's rows with the focus, a click on a row picks it, the mouse points when it
-- moves onto a row, a mouse at rest on a row leaves the D-pad's focus, SB's key hints (Select and Back over the lines,
-- Move too over the list, dropped when the box hides), hidden
-- and the input given back BACK s after the talk went to a page or ended, closed in a fight, stop() gives the input
-- back at once, the input taken again after the host's join question.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Box=require('fight.classes.ui.talk_box')
local Talk=require('fight.classes.trainer.talk')
local W=require('ui.text').en
local T=W.classes.trainer.talk
local t,fight,kept,pages,trees=0,false,'lancer',0,0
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
function kit.holding() return kit.question==true or holds() end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
-- SB's hint parts (ui/kit/parts.lua), as fight/classes/ui/tree/view_test.lua fakes them.
_G.FText=function(x) return x end
_G.FName=function(x) return x end
kit.parts,kit.warmed={},{}
function kit.part(group,class_path,x,y,_,_,fill)
    local w={actions={}}
    function w.SetText(_,x) w.text=x end
    function w.SetResourceAction(_,a) w.actions[1]=a end
    function w.SetResourceAction2(_,a) if a~='None' then w.actions[2]=a end end
    function w.SetButtonClickable(_,on) w.clickable=on end
    local rec={o=w,group=group,class=class_path,x=x,y=y}
    if fill then fill(w) end
    kit.parts[#kit.parts+1]=rec
    return rec
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part(p) kit.warmed[#kit.warmed+1]=p end
-- The live hint parts, left to right: 'text action1 [action2]' each.
local function hints()
    local live={}
    for _,r in ipairs(kit.parts) do if not r.dropped then live[#live+1]=r end end
    table.sort(live,function(a,b) return a.x<b.x end)
    for i,r in ipairs(live) do live[i]=r.o.text..' '..table.concat(r.o.actions,' ') end
    return table.concat(live,' | ')
end
local talk=Talk.new({words=function() return W end,state=function() return 'lancer' end,price=function() end,
    respec=function() return true end,page=function() assert(not holds(),'her page opens with the input given back') pages=pages+1 return true end,
    tree=function() assert(not holds(),'the tree opens with the input given back') trees=trees+1 return true end,
    store={load=function() return kept end,save=function(s) kept=s end},say=function() end,
    now=function() return t end,rand=function() return 1 end})
local box=Box.new({kit=kit,talk=talk,words=function() return W end,now=function() return t end,
    fighting=function() return fight end,away=function() return false end})
assert(shade=='shade_bottom','the shade behind the line')
box.tick()
assert(not box.is_open() and not kit.shown and #kit.inputs==0,'closed: nothing shown, no input taken')
talk.start(); box.tick()
assert(box.is_open() and kit.shown and kit.inputs[1]==true,'open: shown, the input held')
assert(view.who.get()==T.who.aria and view.line.get()==T.common[1][1][2],'the speaker and the line')
assert(view.rows[1].label=='','no rows while lines play')
assert(#kit.warmed==1,'the hint part warmed')
assert(hints()=='Select Positive | Back Negative','over the lines: Select and Back, as SB draws them')
box.nav('select'); assert(view.who.get()==T.who.eve,'Select: the next line')
box.nav('click'); box.nav('select')
assert(view.line.get()=='' and view.rows[1].label==T.rows.class and view.rows[1].state=='focus','the list, focus on the first')
assert(view.rows[4].label==T.rows.close and view.rows[4].state=='normal')
assert(hints()=='Move UI_DPad_Up UI_DPad_Down | Select Positive | Back Negative','over the list: Move too')
box.nav('down'); assert(view.rows[2].state=='focus' and view.rows[1].state=='normal','down moves the focus')
-- the mouse: a row it moves onto takes the focus each HOVER s
t=t+1; box.frame() -- The first look: the mouse on no row.
view.rows[3].hover=true; t=t+1; box.frame(); assert(view.rows[3].state=='focus','the mouse points')
-- the mouse at rest on row 3: the D-pad moves the focus and the next looks leave it there
box.nav('down'); assert(view.rows[4].state=='focus','down from the hovered row')
t=t+1; box.frame(); t=t+1; box.frame()
assert(view.rows[4].state=='focus' and view.rows[3].state=='normal','a mouse at rest keeps the D-pad focus')
box.nav('up'); box.nav('up'); assert(view.rows[2].state=='focus','up twice')
view.rows[3].hover=false
-- a click on Change class: the input given back, then her page; the box hidden
view.rows[1].hover=true; box.nav('click'); view.rows[1].hover=false
assert(pages==1 and not box.is_open() and not kit.shown,'a click picks: the page, the box hidden')
assert(hints()=='','hidden: no hint left')
assert(kit.inputs[2]==false and #kit.inputs==2,'the input given back once, before the page')
t=t+Box.BACK; box.tick(); assert(#kit.inputs==2,'nothing more to give back')
-- back from the page: the closing talk shows again with the input
talk.back(); box.tick()
assert(box.is_open() and kit.inputs[3]==true and view.line.get()==T.kept[1][1][2],'the closing talk, the input held')
-- a fight closes it
fight=true; box.tick(); assert(not box.is_open() and not talk.is_open(),'a fight closes it')
fight=false
-- stop: the input back at once
talk.start(); box.tick(); local n=#kit.inputs
box.stop(); assert(not box.is_open() and kit.inputs[n+1]==false,'stop: the input back at once')
-- no player controller at the one give-back tick (a map change): asked again until the kit gives the input back
talk.start(); box.tick(); assert(holds())
kit.gone=true; talk.stop(); box.tick(); t=t+Box.BACK; box.tick(); assert(holds(),'no controller: still held')
kit.gone=nil; box.tick(); assert(not holds(),'the controller is there: the input back')
-- no player controller when the input is due back (a map change), or at stop(): asked again until it is given
for _,ends in ipairs({box.tick,box.stop}) do
    t=t+Box.BACK; box.tick(); talk.start(); box.tick(); assert(holds()); kit.gone=true; fight=true; box.tick()
    fight=false; t=t+Box.BACK; ends(); assert(holds() and not box.is_open(),'no controller')
    kit.gone=nil; ends(); assert(not holds(),'the controller is there: the input back')
end
-- the host's join question over the box: its input left alone, then taken again once the question gave it to the game
talk.start(); box.tick(); kit.question=true; kit.inputs[#kit.inputs+1]=false
box.tick(); assert(not holds(),"the question's input left alone")
kit.question=nil; box.tick(); assert(holds() and box.is_open(),"the input the box's again")
talk.stop(); box.tick(); t=t+Box.BACK; box.tick(); assert(not holds())
-- Class tree: the input given back before the tree screen opens
t=t+Box.BACK; box.tick()
talk.start(); box.tick()
while view.rows[1].label=='' do box.nav('select') end
box.nav('down'); assert(view.rows[2].label==T.rows.tree)
box.nav('select'); assert(trees==1 and not kit.shown and not holds(),'the tree: the input back, the box hidden')
print('talk_box_test: ok')
