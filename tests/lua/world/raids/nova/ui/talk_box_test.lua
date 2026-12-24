-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/nova/ui/talk_box.lua over a fake kit: open, it shows Nova's name and line and holds the input; the rows
-- follow the talk; pad, keys and a click on a row pick; a fight closes it; the input comes back BACK s later.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Talk=require('world.raids.nova.talk')
local Box=require('world.raids.nova.ui.talk_box')
local W=require('ui.text').en
local T=W.nova.talk
local t,fight=0,false
local function widget() local w={v='',hover=false}
    w.set=function(a,_,state) w.v=a w.state=state end w.hovered=function() return w.hover end return w end
local view,shown,input,shade={rows={}},false,nil,nil
local kit={add=function(_,_,build) view=build({image=function(_,_,_,_,name) shade=name end,
        text=function() return widget() end,row=function() return widget() end})
    end,view=function() return view end,show=function(_,on) shown=on end,input=function(on) input=on end,
    sound=function() end,off=function() return false end}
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
local talk=Talk.new({words=function() return W end,met=function() return false end,mark=function() end,
    party=function() return false,T.party_off end,say=function() end,now=function() return t end,
    random=function() return 1 end})
local box=Box.new({kit=kit,talk=talk,words=function() return W end,now=function() return t end,
    fighting=function() return fight end,away=function() return false end})
assert(#view.rows==2 and shade=='shade_bottom','two rows, the shade behind the line')
talk.start(); box.tick()
assert(shown and input==true and view.who.v==T.who and view.line.v==T.first[1],'open: Nova and her first line')
assert(hints()=='Select Positive | Back Negative','over the lines: Select and Back')
box.nav('select'); box.nav('select'); box.nav('select')
assert(view.line.v=='' and view.rows[1].v==T.rows.party and view.rows[1].state=='focus',
    'the rows, Find a party focused')
assert(hints()=='Move UI_DPad_Up UI_DPad_Down | Select Positive | Back Negative','over the rows: Move too')
view.rows[2].hover=true; box.nav('click'); assert(view.line.v==T.later[1],'a click on Not now')
fight=true; box.tick(); assert(not shown and not talk.is_open(),'a fight closes it')
assert(hints()=='','no hint left')
assert(input==true,'the input waits BACK s'); t=t+1; box.tick(); assert(input==false,'then comes back')
-- no player controller at the one give-back tick (a map change): asked again until the kit gives the input back
fight=false; talk.start(); box.tick(); assert(input==true)
kit.input=function() end
talk.stop(); box.tick(); t=t+1; box.tick(); assert(input==true,'no controller: still held')
kit.input=function(on) input=on end
box.tick(); assert(input==false,'the controller is there: the input back')
print('nova_talk_box_test ok')
