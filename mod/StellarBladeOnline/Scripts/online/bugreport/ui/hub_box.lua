-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The bug report form's text box on the SBO menu's Help page (ui/kit/hub_help.lua): kit group GROUP, the kit's text
-- box (ui/kit/kit.lua's field: one line, Slate turns the keys into characters) over the value part of a row of the
-- menu's main rows (main/ui.lua's layout: x 160, y 300, 130 a row; the value part 60 + 610 right of the row's x, as
-- ui/kit/online_page.lua's Page.AT.value), with the form's counter right-aligned under its end. type(slot) shows it
-- over that slot with the form's words and gives it the game's input (the box's keyboard focus); tick() hands its text
-- to the form (cut at the form's length, written back when cut) and answers true when it changed; stop() hides it and
-- gives the input back to the SBO menu (ui/kit/hub.lua's holder 'sbo_menu'), or to the game when the kit is not up.
-- typing() is true between type and stop. tests/lua/online/bugreport/ui/hub_box_test.lua.
local Form=require('online.bugreport.ui.form')
local HubBox={GROUP='bugreport_box',MENU='sbo_menu'}
HubBox.X,HubBox.Y,HubBox.PITCH,HubBox.W,HubBox.H=830,300,130,960,90 -- Kit units.
-- o: {kit=ui/kit/kit.lua's, form=online/bugreport/ui/form.lua's, words=function() the menu's language table}.
function HubBox.new(o)
    local kit,form=o.kit,o.form
    kit.add(HubBox.GROUP,{x=HubBox.X,y=HubBox.Y,w=HubBox.W,h=HubBox.PITCH,hit=true,fixed=true},function(b)
        return {field=b.field(0,8,HubBox.W,HubBox.H,''),count=b.text(HubBox.W,HubBox.H+12,'','hint',nil,{X=1,Y=0})}
    end)
    local self,typing,shown={},false,nil -- shown: the box's text as last read or written.
    local function count()
        local t=form.value()
        return (utf8.len(t) or #t)..'/'..Form.MAX
    end
    function self.type(slot)
        kit.move(HubBox.GROUP,HubBox.X,HubBox.Y+(slot-1)*HubBox.PITCH)
        kit.show(HubBox.GROUP,true) -- Shown first: the input gives the box its keyboard focus.
        local v=kit.view(HubBox.GROUP)
        if not v then kit.show(HubBox.GROUP,false); return false end
        shown=form.value()
        v.field.set(shown)
        v.field.hint(o.words().bugreport.form.hint)
        v.count.set(count())
        kit.input(true,HubBox.GROUP,true)
        typing=true
        return true
    end
    function self.tick()
        local v=typing and kit.view(HubBox.GROUP)
        if not v then return false end
        local now=v.field.text()
        if now==shown then return false end
        local kept=form.text(now)
        if kept~=now then v.field.set(kept) end
        shown=kept
        v.count.set(count())
        return true
    end
    function self.stop()
        if not typing then return end
        typing=false
        kit.show(HubBox.GROUP,false)
        if kit.ready() then kit.input(true,HubBox.MENU,true) else kit.input(false,HubBox.GROUP) end
    end
    function self.typing() return typing end
    return self
end
return HubBox
