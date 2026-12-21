-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The bug report form drawn on the SBO menu's Help page (ui/kit/hub_help.lua), as the approved mock and the pause
-- menu's Online page draw it, in the place of the menu's main rows (main/ui.lua's layout: x 160, y 300, 130 a row).
-- Three kit groups over the menu's: FORM holds the header Report a problem, Reason, Description (two rows high), the header What
-- will be sent and one compact line a log and one for the versions (ui/kit/rows.lua's SB parts, the lines the kit's
-- texts). SEND, moved under the last line, holds Send to staff, the answer line under it and the mock's words on what a
-- report holds (the pause menu page has them in its pane). GROUP holds the description's text box over its row's value
-- part (ui/kit/kit.lua's field of several lines) with the counter right-aligned under it. GROUP is a group of its own
-- so the rows' SB parts, made later, never cover the box.
-- draw(id) shows the form as it is now, its row id lit. hovered() is the id of the row under the mouse, the box being
-- Description's, or nil. type() gives the box the game's input (its keyboard focus). tick() hands its text to the form
-- (cut at the form's length, written back when cut) and answers true when it changed. stop() makes it read-only and
-- gives the input back to the SBO menu (ui/kit/hub.lua's holder 'sbo_menu'), or to the game when the kit is not up.
-- hide() ends the typing and hides the groups. typing() is true between type and stop.
-- tests/lua/online/bugreport/ui/hub_box_test.lua.
local Form=require('online.bugreport.ui.form')
local Report=require('online.bugreport.report')
local Parts=require('ui.kit.parts')
local Rows=require('ui.kit.rows')
local HubBox={FORM='bugreport_form',SEND='bugreport_send',GROUP='bugreport_box',MENU='sbo_menu'}
-- Kit units: the menu's rows column; the slots before the lines; the most lines; a line's height, as the page's.
HubBox.X,HubBox.Y,HubBox.W=160,300,1640
HubBox.SLOTS,HubBox.LINES,HubBox.LINE_H=5,#Report.LOGS+1,64
-- The box: SB's value part (ui/kit/online_page.lua's Page.AT: 60 + 610 right of the row's x, 960 wide), 10 under the
-- description row's top; its counter 202 under the box's top.
HubBox.BOX={x=830,y=570,w=960,h=196,count=202}
local GROUPS={HubBox.FORM,HubBox.SEND,HubBox.GROUP}
local ROW,TEXT=Rows.ROW_H,96 -- TEXT: where a row's words start (SB draws its rows 60 right of their x).
-- o: {kit=ui/kit/kit.lua's, form=online/bugreport/ui/form.lua's, words=function() the menu's language table, theme=the
-- kit's THEME, log=}.
function HubBox.new(o)
    local kit,form,theme=o.kit,o.form,o.theme
    kit.add(HubBox.FORM,{x=HubBox.X,y=HubBox.Y,w=HubBox.W+60,h=HubBox.SLOTS*ROW+HubBox.LINES*HubBox.LINE_H,hit=true,
        fixed=true},function(b)
        local rows,lines={},{}
        for i=1,HubBox.SLOTS do rows[i]=b.row(0,(i-1)*ROW+Rows.ZONE_DY,HubBox.W) end
        for i=1,HubBox.LINES do
            local y=HubBox.SLOTS*ROW+(i-1)*HubBox.LINE_H+12
            lines[i]={name=b.text(TEXT,y,'','hint',theme.grey),size=b.text(HubBox.W+24,y,'','hint',nil,{X=1,Y=0})}
        end
        return {rows=rows,lines=lines}
    end)
    kit.add(HubBox.SEND,{x=HubBox.X,y=HubBox.Y,w=HubBox.W+60,h=600,hit=true,fixed=true},function(b)
        local wrap={wrap=HubBox.W-72}
        return {rows={b.row(0,Rows.ZONE_DY,HubBox.W)},note=b.text(TEXT,ROW+8,'','hint',nil,nil,wrap),
            status=b.text(TEXT,ROW+112,'','hint',theme.grey,nil,wrap)}
    end)
    local B=HubBox.BOX
    kit.add(HubBox.GROUP,{x=B.x,y=B.y,w=B.w,h=2*ROW,hit=true,fixed=true},function(b)
        return {field=b.field(0,0,B.w,B.h,'',true),count=b.text(B.w,B.count,'','hint',theme.grey,{X=1,Y=0})}
    end)
    local parts=Parts.new(kit,o.log,'bug report')
    local function rows(group,count)
        return Rows.new{kit=kit,parts=parts,group=group,slots='rows',layout={x=0,y=0,w=HubBox.W,count=count}}
    end
    local top,send=rows(HubBox.FORM,HubBox.SLOTS),rows(HubBox.SEND,1)
    -- ids: the row at each slot of FORM; shown, hint: the box's text and hint as last read or written.
    local self,ids,typing,shown,hint={},{},false,nil,nil
    function self.draw(id)
        local f,s,b=kit.view(HubBox.FORM),kit.view(HubBox.SEND),kit.view(HubBox.GROUP)
        if not (f and s and b) then return end
        local w=o.words()
        local specs,lines,lit,last={},0,0,nil
        ids={}
        for _,sec in ipairs(form.sections(w)) do
            specs[#specs+1]={kind='header',label=sec.label}
            for _,r in ipairs(sec.rows) do
                if r.kind=='line' then
                    lines=lines+1
                    f.lines[lines].name.set(r.text)
                    f.lines[lines].size.set(r.shown)
                elseif r.id=='send' then last=r
                else
                    specs[#specs+1]={kind=r.kind,label=r.text,value=r.shown,info=r.info}
                    ids[#specs]=r.id
                    if r.id==id then lit=#specs end
                    if r.box then
                        b.count.set(r.box.count)
                        if hint~=r.box.hint then hint=r.box.hint; b.field.hint(hint) end
                        if shown~=r.box.text then shown=r.box.text; b.field.set(shown) end
                        specs[#specs+1]=false -- Two rows high.
                    end
                end
            end
        end
        for i=lines+1,HubBox.LINES do f.lines[i].name.set(''); f.lines[i].size.set('') end
        top.draw(specs,lit)
        local said=last.said or {text=''}
        s.note.color(said.tone=='good' and theme.teal or said.tone=='bad' and theme.error or theme.text)
        send.draw({{kind=last.kind,label=last.text,value=last.shown}},id=='send' and 1 or 0,said.text,last.desc)
        kit.move(HubBox.SEND,HubBox.X,HubBox.Y+HubBox.SLOTS*ROW+lines*HubBox.LINE_H)
        for _,g in ipairs(GROUPS) do kit.show(g,true) end
    end
    function self.hovered()
        local b=kit.view(HubBox.GROUP)
        if b and b.field.hovered() then return 'description' end
        return ids[top.hovered()] or send.hovered() and 'send' or nil
    end
    function self.type()
        local b=kit.view(HubBox.GROUP)
        if not b then return false end
        b.field.edit(true)
        kit.input(true,HubBox.GROUP,true)
        typing=true
        return true
    end
    function self.tick()
        local b=typing and kit.view(HubBox.GROUP)
        local now=b and b.field.text()
        if not b or now==shown then return false end
        shown=form.text(now)
        if shown~=now then b.field.set(shown) end
        return true
    end
    function self.stop()
        if not typing then return end
        typing=false
        local b=kit.view(HubBox.GROUP)
        if b then b.field.edit(false) end
        if kit.ready() then kit.input(true,HubBox.MENU,true) else kit.input(false,HubBox.GROUP) end
    end
    function self.hide()
        self.stop()
        shown,hint=nil,nil -- The root may be built again meanwhile: the next draw writes both.
        for _,g in ipairs(GROUPS) do kit.show(g,false) end
    end
    function self.typing() return typing end
    return self
end
return HubBox
