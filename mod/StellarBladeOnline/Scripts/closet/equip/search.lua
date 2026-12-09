-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Nano Suit list's search box (Schizo 8 Dec 2026: with a large catalogue the list is too long to walk): a text box
-- in the pause menu's root canvas, given the keyboard focus only (no input mode change: the pause menu keeps its own,
-- so the game is never left deaf), filtering the Custom list by name (closet/equip/page.lua pace.search_*). Slate turns
-- the keys into characters, so any layout, accents and Backspace work in the box.
-- Search.new(o) -> {open(m), typing(), query(), tick(now), commit(), clear(), focus(), forget(), stop()}
--   o.log, o.hint() (the box's hint text), o.at {x, y, w, h} (its place in the root canvas, Search.AT unless given).
local U=require('core.unreal')
local Search={}
-- s after the last change before the list filters again (a refill rebuilds the closet's whole list).
Search.WAIT=0.25
-- Its place in the pause menu's root canvas (1920 x 1080 units): above SB's list, under its tabs.
Search.AT={x=96,y=150,w=640,h=60}
local VISIBLE,COLLAPSED=0,1 -- ESlateVisibility

function Search.new(o)
    local log=o.log or function() end
    local at=o.at or Search.AT
    local self={}
    local box,master_at=nil,nil -- The text box and the pause menu (its address) it was built in.
    local typing=false -- The box holds the keys.
    local query='' -- The filter the list shows.
    local seen,changed_at='',nil -- The box's text at the last read and when it changed.
    local said={}
    local function say(k,line) if not said[k] then said[k]=true; log(line) end end
    local function alive() return box~=nil and U.valid(box)~=nil end
    local function build(m)
        local here=U.address(m)
        if alive() and master_at==here then return box end
        box=nil
        local tree=assert(U.valid(m.WidgetTree),'the pause menu has no WidgetTree')
        local root=assert(U.valid(tree.RootWidget),'its WidgetTree has no root widget')
        local w=assert(U.valid(StaticConstructObject(U.find('/Script/UMG.EditableTextBox'),tree)),'no text box made')
        pcall(function() w.ClearKeyboardFocusOnCommit=false; w.RevertTextOnEscape=false end)
        pcall(function()
            local style=U.value_of(w.WidgetStyle)
            local font=U.value_of(style.Font)
            font.Size=30
        end)
        pcall(function() w:SetHintText(FText(o.hint and o.hint() or 'Search')) end)
        local slot=assert(U.valid(root:AddChildToCanvas(w)),'the root canvas took no text box')
        slot:SetPosition({X=at.x,Y=at.y})
        slot:SetSize({X=at.w,Y=at.h})
        w:SetVisibility(COLLAPSED)
        box,master_at=w,here
        return w
    end
    local function text()
        local ok,t=pcall(function() return U.text(box:GetText()) end)
        return ok and t or ''
    end
    function self.typing() return typing end
    function self.query() return query end
    -- Opened in the pause menu m: shown with its text (the filter kept from before), the keys its own. true, or false.
    function self.open(m)
        local ok,why=pcall(function()
            build(m)
            box:SetText(FText(query))
            box:SetVisibility(VISIBLE)
            box:SetKeyboardFocus()
        end)
        if not ok then say('open','equip: search box not opened: '..tostring(why)); return false end
        typing,seen,changed_at=true,query,nil
        return true
    end
    function self.focus() if typing and alive() then pcall(function() box:SetKeyboardFocus() end) end end
    -- Each tick while the list shows: the query once its text settled Search.WAIT s after a change, else nil.
    function self.tick(now)
        if not typing or not alive() then return nil end
        local t=text()
        if t~=seen then seen,changed_at=t,now end
        if changed_at and now-changed_at>=Search.WAIT then
            changed_at=nil
            if seen~=query then query=seen; return query end
        end
        return nil
    end
    -- Enter: the keys back to the list, the filter as typed kept (the box shows it). The query to show now.
    function self.commit()
        if typing and alive() then query=text() end
        typing,changed_at=false,nil
        if query=='' and alive() then pcall(function() box:SetVisibility(COLLAPSED) end) end
        return query
    end
    -- Esc, or the list left: no filter, the box hidden.
    function self.clear()
        typing,query,seen,changed_at=false,'','',nil
        if alive() then pcall(function() box:SetText(FText('')); box:SetVisibility(COLLAPSED) end) end
    end
    -- The pause menu closed or rebuilt: its box goes with it.
    function self.forget()
        typing,query,seen,changed_at=false,'','',nil
        box,master_at=nil,nil
    end
    -- sbo off: the box out of the menu.
    function self.stop()
        if alive() then pcall(function() box:RemoveFromParent() end) end
        self.forget()
    end
    return self
end

return Search
