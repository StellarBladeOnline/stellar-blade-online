-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's short message (closet/equip/toast.lua) over fakes of SB's UI definitions and of the engine's widget lookup:
-- only the message's own widget turns invisible, the definitions are walked once, a missing one is said once.
local run = dofile('tests/lua/closet/run.lua')
local F = dofile('tests/lua/closet/equip/fakes.lua')
local Toast = require('closet.equip.toast')

local CLASS, OTHER = F.obj('ToastClass'), F.obj('OtherClass')
local s
F.paths['/Script/Engine.Default__KismetSystemLibrary'] = F.obj('KismetSystemLibrary', {
    Conv_SoftClassReferenceToClass = function(_, soft) return soft.class end})
F.paths['/Script/UMG.Default__WidgetBlueprintLibrary'] = F.obj('WidgetBlueprintLibrary', {
    GetAllWidgetsOfClass = function(_, ctx, out, class, top)
        assert(ctx == s.ctx and top == false, 'the widgets of that world')
        for _, w in ipairs(s.widgets) do if w.class == class then out[#out + 1] = w end end
    end})
local function widget(class)
    return F.obj('Widget', {class = class, SetRenderOpacity = function(w, v) w.opacity = v end})
end
local function make(defs)
    s = {ctx = F.obj('Menu'), logs = {}, walks = 0, widgets = {widget(OTHER), widget(CLASS)}}
    FindAllOf = function(name)
        assert(name == 'SBUIDefinitionData')
        s.walks = s.walks + 1
        return defs
    end
    return Toast.new({log = function(t) s.logs[#s.logs + 1] = t end})
end
local function def(kind, class) return F.obj('Definition', {LogicType = kind, WidgetPath = {class = class}}) end

return run('toast', {
    only_sbs_message_turns_invisible = function()
        local off = make({def(0x14, OTHER), def(0x78, CLASS)})
        eq(off(s.ctx), 1) eq(s.widgets[2].opacity, 0) eq(s.widgets[1].opacity, nil, "SB's other widgets stay")
        s.widgets = {widget(CLASS)}
        eq(off(s.ctx), 1) eq(s.widgets[1].opacity, 0, "SB's next message is a new widget")
        eq(s.walks, 1, 'the definitions are walked once')
        eq(s.logs[1], "equip: SB's short message made invisible on 1 widget(s)")
    end,
    no_message_on_screen_is_no_error = function()
        local off = make({def(0x78, nil)})
        eq(off(s.ctx), 0, 'its class is not in memory')
        same(s.logs, {"equip: SB's short message made invisible on 0 widget(s)"})
    end,
    a_missing_definition_is_said_once = function()
        local off = make({def(0x14, OTHER)})
        eq(off(s.ctx), 0) eq(off(s.ctx), 0)
        eq(s.walks, 1) eq(#s.logs, 1) ok(s.logs[1]:find('no SBUIDefinitionData of type 120', 1, true), s.logs[1])
    end,
})
