-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Nano Suit search box (closet/equip/search.lua) over a fake text box and pause menu.
local run = dofile('tests/lua/closet/run.lua')

local box
package.loaded['core.unreal'] = {
    valid = function(o) return o end, value_of = function(o) return o end, text = function(t) return t end,
    address = function(o) return o.at end, find = function(p) return p end,
}
_G.FText = function(s) return s end
_G.StaticConstructObject = function()
    box = {t = '', vis = nil, focused = false, focuses = 0, WidgetStyle = {}}
    function box:SetText(s) self.t = s end
    function box:GetText() return self.t end
    function box:SetVisibility(v) self.vis = v end
    function box:SetKeyboardFocus() self.focused = true; self.focuses = self.focuses + 1 end
    function box:HasKeyboardFocus() return self.focused end
    function box:SetHintText() end
    function box:RemoveFromParent() end
    return box
end
local Search = require('closet.equip.search')
local function menu()
    local slot = {SetPosition = function() end, SetSize = function() end}
    return {at = 1, WidgetTree = {RootWidget = {AddChildToCanvas = function() return slot end}}}
end

return run('search', {
    -- Game check of 4f1c45b15: the Custom list's refill took the focus as the box opened; the letters went nowhere.
    the_box_takes_its_focus_back_while_it_types = function()
        local s = Search.new({})
        eq(s.open(menu()), true) eq(s.typing(), true)
        box.focused = false -- The list's fill took it.
        s.tick(0)
        eq(box.focused, true, 'focus taken back')
        local n = box.focuses
        box.focused = false; s.tick(0.05)
        eq(box.focuses, n, 'checked once each REFOCUS s')
        s.tick(0.2) eq(box.focuses, n + 1)
        s.commit()
        box.focused = false; s.tick(1) eq(box.focused, false, 'not once Enter gave the keys back')
    end,
    the_query_waits_for_the_text_to_settle = function()
        local s = Search.new({})
        s.open(menu())
        box.t = 'oce'; eq(s.tick(0), nil)
        box.t = 'ocean'; eq(s.tick(0.1), nil)
        eq(s.tick(0.11 + Search.WAIT), 'ocean') eq(s.tick(1), nil, 'once')
        eq(s.commit(), 'ocean') eq(s.query(), 'ocean')
        s.clear() eq(s.query(), '') eq(box.t, '')
    end,
})
