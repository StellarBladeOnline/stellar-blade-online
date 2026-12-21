-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/bugreport/ui/hub_box.lua over a fake kit and form: one hit group with a text box and a counter right-aligned
-- under its end; type moves it over the slot's row, shows it with the form's words and the hint, then gives it the
-- game's input (shown first); tick hands a changed text to the form, writes a cut one back and answers true, an
-- unchanged one answers false; stop hides it and gives the input back to the SBO menu, or to the game with the kit
-- down; a kit that is not up refuses the typing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local HubBox=require('online.bugreport.ui.hub_box')
local w=T.en

local calls,views,ready={},nil,true
local place,built=nil,nil
local kit={add=function(name,p,build) assert(name==HubBox.GROUP); place,built=p,build end,
    view=function() return ready and views or nil end,ready=function() return ready end,
    move=function(_,x,y) calls[#calls+1]='move '..x..' '..y end,
    show=function(_,on) calls[#calls+1]='show '..tostring(on) end,
    input=function(on,who,mouse) calls[#calls+1]='input '..tostring(on)..' '..who..' '..tostring(mouse) end}
local text,typed,box_text,count_text='',{},'',''
local form={value=function() return text end,
    text=function(s) typed[#typed+1]=s; text=s:sub(1,5); return text end}
local box=HubBox.new({kit=kit,form=form,words=function() return w end})
assert(place.hit and place.x==830 and place.w==960,'A hit group over the value part')
local b={field=function(x,y,width,height) assert(x==0 and width==960 and height==90)
        return {set=function(s) box_text=s end,text=function() return box_text end,
            hint=function(s) calls[#calls+1]='hint '..s end}
    end,
    text=function(x,y,_,_,_,align) assert(x==960 and align.X==1,'Right-aligned under the box\'s end')
        return {set=function(s) count_text=s end}
    end}
views=built(b)

-- Typed over slot 3: moved there, shown, filled, then the input.
text='Hi'
assert(box.type(3)==true and box.typing())
assert(table.concat(calls,'|')=='move 830 560|show true|hint '..w.bugreport.form.hint..'|input true bugreport_box true',
    table.concat(calls,'|'))
assert(box_text=='Hi' and count_text=='2/2000')
-- Each frame: a changed text to the form, written back cut; the same text: nothing.
assert(box.tick()==false and #typed==0)
box_text='Hello world'
assert(box.tick()==true and typed[1]=='Hello world' and box_text=='Hello' and count_text=='5/2000')
assert(box.tick()==false and #typed==1)
-- Stop: hidden, the input back to the SBO menu.
calls={}
box.stop()
assert(not box.typing() and table.concat(calls,'|')=='show false|input true sbo_menu true',table.concat(calls,'|'))
box.stop(); assert(#calls==2,'Once')
-- The kit down at the stop: the input back to the game.
box.type(1); ready=false; calls={}
box.stop()
assert(table.concat(calls,'|')=='show false|input false bugreport_box nil',table.concat(calls,'|'))
-- No view (the kit not up): no typing.
assert(box.type(2)==false and not box.typing())
print('bugreport_hub_box_test ok')
