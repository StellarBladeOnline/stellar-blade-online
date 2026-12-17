-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/ui/card.lua over a fake kit and a fake WB_Common_Popup: the hold's card on SB's popup with one button
-- (ButtonType 1), its title, lines and signature, Return to title after RefreshAll, the dim made once with its FGuid
-- sent, the game's input held with the mouse (taken again); every press dead for ARM s, then select, back or a click on
-- the button asks the return and plays Accept; the popup removed and the input given back after; a refused sign-in's
-- card with Close, no dim, no return asked; a click off the button does nothing; a popup a root build took made again;
-- the kit's panel when SB's popup cannot be made; nothing while the kit is down; sbo off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FText=function(s) return {text=s} end
local View=require('online.notices.ui.card')
local Card=require('online.notices.card')
local T=require('ui.text')
local w=T.en.card

local now=0
local log,requests,sounds,inputs,shows,parts={},{},{},{},{},{}
local dims,quiet,dim_answer=0,0,{11,22,33,4294967295}
local broken,up,alive_all=false,true,true
local views={}
local function widget()
    local x={anims={},events={}}
    x.ButtonTextBlock_1={SetText=function(_,t) x.button=t.text end}
    x.Button_Positive={IsHovered=function() return x.hover==true end}
    x.Accept,x.close='Accept','close'
    function x:EventNotification(e) self.events[#self.events+1]=e end
    function x:PlayAnimation(a) self.anims[#self.anims+1]=a end
    return x
end
local function row()
    local r={}
    r.set=function(text,_,look) r.text,r.look=text,look end
    r.hovered=function() return r.hover==true end
    return r
end
local b={panel=function() end,text=function() local t={}; t.set=function(s) t.s=s end; return t end,row=row}
local kit={
    warm_part=function() end,
    add=function(name,place,build) views[name]=build(b); views[name].place=place end,
    view=function(name) return up and views[name] or nil end,
    show=function(name,on) shows[#shows+1]={name,on} end,
    off=function() return false end,
    ready=function() return up end,
    part=function(group,class,x,y,wd,h,fill,hit)
        if broken then return nil,'WB_Common_Popup_C did not load' end
        local o=widget()
        fill(o)
        local rec={o=o,group=group,class=class,hit=hit}
        parts[#parts+1]=rec
        return rec
    end,
    alive=function(rec) return rec and alive_all and not rec.dropped and rec.o or nil end,
    drop=function(rec) rec.dropped=true end,
    input=function(on,who,mouse,again) inputs[#inputs+1]={on,who,mouse,again} end,
    refocus=function() end,
    sound=function(name) sounds[#sounds+1]=name end,
}
local view=View.new({kit=kit,words=function() return T.en end,clock=function() return now end,
    request=function(line) requests[#requests+1]=line; return true end,
    dim=function() dims=dims+1; if dim_answer then return dim_answer end; return nil,'SB made no loading screen' end,
    quiet=function() quiet=quiet+1 end,log=function(line) log[#log+1]=line end})
assert(views.sanction and views.sanction_popup and views.sanction_popup.place.hit and views.sanction_popup.place.fixed)
assert(not view.is_open() and view.shown()==nil)

-- The hold's card: SB's popup, one button, its words.
local ban=Card.read('rcard=1 ban 1 1764724800000 12 342e32 5370616d','rcard')
assert(view.show(ban,true,'kick 1'))
local pop=parts[#parts].o
local t=Card.texts(w,ban)
assert(parts[#parts].class:find('WB_Common_Popup_C',1,true) and parts[#parts].hit==true)
assert(pop.ButtonType==1 and pop.TitleText.text==w.title_ban and pop.DescText.text==t.desc and
    pop.MessageText.text==w.signed_case:format(12))
assert(pop.events[1]=='RefreshAll' and pop.button==w.button)
assert(dims==1 and requests[1]=='saves online dim 11 22 33 4294967295','the dim once, its FGuid sent')
local i=inputs[#inputs]
assert(i[1]==true and i[2]=='sanction_popup' and i[3]==true and i[4]==true)
assert(sounds[#sounds]=='popup_open' and view.is_open() and view.shown()=='kick 1')
-- Shown again after a lost view (a root build): no second dim.
alive_all=false
view.slow()
alive_all=true
assert(view.shown()=='kick 1' and dims==1 and #parts==2 and quiet>=1)
pop=parts[#parts].o
-- Dead for ARM s: nothing, then every other word nothing, then select asks the return.
view.nav('select')
assert(#requests==1 and view.is_open())
now=now+View.ARM
view.nav('up'); view.nav('left'); view.nav('tab_right')
assert(#requests==1 and view.is_open())
view.nav('click') -- Off the button: nothing.
assert(#requests==1 and view.is_open())
view.nav('select')
assert(requests[2]=='saves online kick' and not view.is_open() and pop.anims[1]=='Accept')
assert(view.pressed()=='kick 1','the pressed hold is kept for the watch')
assert(sounds[#sounds]=='popup_confirm')
-- The popup goes 0.25 s later, the input 0.15 s after the press.
local was=#inputs
now=now+0.2
view.slow()
assert(inputs[#inputs][1]==false and inputs[#inputs][2]=='sanction_popup' and #inputs==was+1)
assert(not parts[#parts].dropped)
now=now+0.1
view.slow()
assert(parts[#parts].dropped)

-- A refused sign-in's card: Close, no dim, no return asked; back closes it; a click on the button too.
local owner=Card.read('acard=1 ban_owner 0 -1 0 - 78','acard')
assert(view.show(owner,false,'signin 1'))
pop=parts[#parts].o
assert(pop.button==T.en.ask.close and dims==1 and #requests==2)
now=now+View.ARM
view.nav('back')
assert(not view.is_open() and #requests==2 and pop.anims[1]=='close')
assert(view.show(owner,false,'signin 2'))
pop=parts[#parts].o
now=now+View.ARM
pop.hover=true
view.nav('click')
assert(not view.is_open() and #requests==2)

-- A hold whose dim an earlier Lua load made: no second dim.
assert(view.show(ban,true,'kick 9',true) and dims==1 and #requests==2)
now=now+View.ARM
view.nav('select')
assert(requests[3]=='saves online kick')
table.remove(requests)
-- A new hold dims again; a dim SB did not make is logged and the card still shows.
dim_answer=nil
assert(view.show(ban,true,'kick 2') and dims==2 and #requests==2 and view.is_open())
local said=false
for _,l in ipairs(log) do if l:find('no dim: SB made no loading screen',1,true) then said=true end end
assert(said)
now=now+View.ARM
view.nav('back')
assert(requests[3]=='saves online kick')

-- The dim raises (SB's library not found): logged, the card still shows and its button still works.
local D=View.new({kit=kit,words=function() return T.en end,clock=function() return now end,
    request=function(line) requests[#requests+1]=line; return true end,dim=function() error('no library') end,
    quiet=function() end,log=function(line) log[#log+1]=line end})
assert(D.show(ban,true,'kick 7') and D.shown()=='kick 7')
said=false
for _,l in ipairs(log) do if l:find('no dim: .*no library') then said=true end end
assert(said)
now=now+View.ARM
D.nav('select')
assert(requests[#requests]=='saves online kick' and not D.is_open() and D.pressed()=='kick 7')
-- A sign-in's card pressed is no hold: nothing kept.
assert(view.show(owner,false,'signin 6'))
now=now+View.ARM
view.nav('back')
assert(view.pressed()=='kick 2')

-- SB's popup cannot be made: the kit's panel with the same words; a click on its row presses it.
broken=true
local P=View.new({kit=kit,words=function() return T.en end,clock=function() return now end,
    request=function(line) requests[#requests+1]=line; return true end,dim=function() return {1,2,3,4} end,
    quiet=function() end,log=function(line) log[#log+1]=line end})
assert(P.show(ban,true,'kick 3'))
local v=views.sanction
assert(v.title.s==w.title_ban and v.about.s==t.desc and v.sign.s==w.signed_case:format(12) and v.rows[1].text==w.button)
now=now+View.ARM
v.rows[1].hover=true
P.nav('click')
assert(not P.is_open() and requests[#requests]=='saves online kick')
-- The kit down: nothing shows.
up=false
assert(P.show(ban,true,'kick 4')==false and not P.is_open())
up=true
-- sbo off: nothing more.
assert(P.show(ban,true,'kick 5'))
P.stop()
assert(not P.is_open())
print('notices_card_view_test ok')
