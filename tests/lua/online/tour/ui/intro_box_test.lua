-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/intro_box.lua with a fake kit and intro/intro.lua: shown with the input held (EVE and the camera
-- still) once the intro opens, Lily's name and the line drawn, Back skips nothing, a click outside the rows gives the
-- next line, the two rows with the focus, a click on a row picks it, the input back BACK s after the close, stop()
-- gives it back at once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Box=require('online.tour.ui.intro_box')
local Intro=require('online.tour.intro.intro')
local W=require('ui.text').en
local I=W.tour.intro
local t,tours=0,0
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
local function holds() return kit.inputs[#kit.inputs]==true end
-- As the kit: a change only, none with no player controller (kit.gone).
function kit.input(on) if on~=holds() and not kit.gone then kit.inputs[#kit.inputs+1]=on end end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
local intro=Intro.new({words=function() return W end,tour=function() tours=tours+1 end,done=function() end})
local box=Box.new({kit=kit,intro=intro,words=function() return W end,now=function() return t end})
box.tick()
assert(not box.is_open() and not kit.shown and #kit.inputs==0,'closed: nothing shown, no input taken')
intro.start(); box.tick()
assert(box.is_open() and kit.shown and holds(),'open: shown, the input held')
assert(view.who.get()==W.tour.lily and view.line.get()==I.lines[1] and view.rows[1].label=='','her name and the line')
box.nav('back'); assert(view.line.get()==I.lines[1],'Back skips nothing')
box.nav('click'); assert(view.line.get()==I.lines[2],'a click outside the rows: the next line')
for _=2,5 do box.nav('select') end
assert(view.line.get()==I.lines[6] and view.rows[1].label==I.rows.tour and view.rows[1].state=='focus')
assert(view.rows[2].label==I.rows.later and view.rows[2].state=='normal')
box.nav('click'); assert(view.rows[1].label==I.rows.tour,'a click outside the rows picks no row')
view.rows[1].hover=true; box.nav('click'); view.rows[1].hover=false
assert(view.line.get()==I.answers.tour and view.rows[1].label=='','a click on Show me around: its answer')
box.nav('select'); assert(not box.is_open() and not kit.shown and tours==1,'closed, the guide started')
assert(holds(),'the input stays held BACK s')
t=t+Box.BACK; box.tick(); assert(not holds(),'the input back BACK s after the close')
intro.start(); box.tick(); local n=#kit.inputs
box.stop(); assert(not box.is_open() and kit.inputs[n+1]==false,'stop: the input back at once')
-- a camera pan plays in full (Q13): while busy() nothing advances and no sound plays, then the next press does
local busy=true
local held=Box.new({kit=kit,intro=intro,words=function() return W end,now=function() return t end,
    busy=function() return busy end})
intro.start(); held.tick(); n=#kit.sounds
held.nav('select'); held.nav('click')
assert(view.line.get()==I.lines[1] and #kit.sounds==n,'the pan plays in full')
held.close(); assert(held.is_open(),'nor does the menu key or View held close it')
busy=false; held.nav('select'); assert(view.line.get()==I.lines[2],'then the line advances')
held.close(); assert(not held.is_open(),'after the pan the menu key closes it')
busy=true; t=t+1; held.tick(); assert(holds(),'the input waits for the view to be back on EVE')
busy=false; held.tick(); assert(not holds(),'then it comes back')
-- her answer spoken to its end closes the box with no press (intro.lua's tick, from the box's)
local spoken=Intro.new({words=function() return W end,tour=function() end,done=function() end,
    now=function() return t end,voice=function(k) return k=='answer_later' and 2 or nil end})
local own=Box.new({kit=kit,intro=spoken,words=function() return W end,now=function() return t end})
spoken.start(); own.tick(); for _=1,5 do own.nav('select') end
own.nav('down'); own.nav('select'); t=t+2; own.tick(); assert(own.is_open() and view.line.get()==I.answers.later)
t=t+Intro.GAP; own.tick(); assert(not own.is_open(),'closed by itself')
busy=true; intro.start(); held.tick(); held.stop(); assert(not held.is_open(),'sbo off closes it during a pan too')
-- no player controller at the one give-back tick (a map change): asked again until the kit gives the input back
busy=false; intro.start(); held.tick(); assert(holds())
kit.gone=true; intro.stop(); held.tick(); t=t+Box.BACK; held.tick(); assert(holds(),'no controller: still held')
kit.gone=nil; held.tick(); assert(not holds(),'the controller is there: the input back')
print('tour_intro_box_test ok')
