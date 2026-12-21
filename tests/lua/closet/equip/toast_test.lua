-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's short message (closet/equip/toast.lua) over fakes of SB's UI definitions and of the engine's widget lookup:
-- only the message's own widget turns invisible, look alone walks the definitions, once while the one found lives, again
-- with a limit when it was not found or died. A missing one is said once.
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
        local off, look = make({def(0x14, OTHER), def(0x78, CLASS)})
        eq(look(), true) eq(s.widgets[2].opacity, nil, 'the look alone takes nothing off')
        eq(off(s.ctx), 1) eq(s.widgets[2].opacity, 0) eq(s.widgets[1].opacity, nil, "SB's other widgets stay")
        s.widgets = {widget(CLASS)}
        eq(off(s.ctx), 1) eq(s.widgets[1].opacity, 0, "SB's next message is a new widget")
        eq(look(), true) eq(s.walks, 1, 'the definitions are walked once')
        eq(s.logs[1], "equip: SB's short message made invisible on 1 widget(s)")
    end,
    no_message_on_screen_is_no_error = function()
        local off, look = make({def(0x78, nil)})
        look()
        eq(off(s.ctx), 0, 'its class is not in memory')
        same(s.logs, {"equip: SB's short message made invisible on 0 widget(s)"})
    end,
    a_missing_definition_is_said_once = function()
        local off, look = make({def(0x14, OTHER)})
        eq(look(), false)
        eq(off(s.ctx), 0) eq(off(s.ctx), 0)
        eq(s.walks, 1) eq(#s.logs, 1) ok(s.logs[1]:find('no SBUIDefinitionData of type 120', 1, true), s.logs[1])
    end,
    -- Task OL8m: the walk took 25 to 80 ms in the pass that opened the Head page. off never walks: nil asks for a look.
    off_never_walks = function()
        local off, look = make({def(0x78, CLASS)})
        eq(off(s.ctx), nil, 'not looked up yet') eq(s.walks, 0) eq(#s.logs, 0)
        eq(look(), true) eq(s.walks, 1) eq(off(s.ctx), 1) eq(s.walks, 1)
    end,
    -- Task OL8m: one early miss left the message on for the whole Lua load. The look is made again, Toast.TRIES times at
    -- most in a row. A definition found that died (its object invalid) is looked up again too.
    a_miss_or_a_dead_definition_is_looked_up_again_with_a_limit = function()
        local defs = {def(0x14, OTHER)}
        local off, look = make(defs)
        eq(look(), false) eq(off(s.ctx), 0)
        defs[2] = def(0x78, CLASS)
        eq(look(), true, 'there at the second look') eq(s.walks, 2) eq(off(s.ctx), 1)
        F.free(defs[2])
        eq(off(s.ctx), nil, 'it died: a look is due') eq(s.walks, 2)
        for _ = 1, Toast.TRIES + 3 do eq(look(), false) end
        eq(s.walks, 2 + Toast.TRIES, 'no more walks') eq(off(s.ctx), 0)
        eq(#s.logs, 2, 'a miss said once')
    end,
    -- FindAllOf raising is a miss as any: said, counted, never raised into the page.
    a_look_that_raises_is_a_miss = function()
        local off, look = make({})
        FindAllOf = function() s.walks = s.walks + 1; error('no walk') end
        for _ = 1, Toast.TRIES + 2 do eq(look(), false) end
        eq(s.walks, Toast.TRIES) eq(off(s.ctx), 0) eq(#s.logs, 1)
    end,
})
