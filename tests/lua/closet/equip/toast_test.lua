-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's short message (closet/equip/toast.lua) over fakes of SB's UI definitions and of the engine's lookups. The class
-- answers to its '_C' path alone, as in the game (a fake that answered to the definition's own path hid the fault of
-- Task OL8n). Only the message on top turns invisible. look alone walks the definitions, once a press and with a limit.
local run = dofile('tests/lua/closet/run.lua')
local F = dofile('tests/lua/closet/equip/fakes.lua')
local U = require('core.unreal')

local CLASS, OTHER = F.obj('ToastClass'), F.obj('OtherClass')
local PATH = '/Game/UI/WB_Toast.WB_Toast'
local s
F.paths['/Script/Engine.Default__KismetSystemLibrary'] = F.obj('KismetSystemLibrary', {
    Conv_SoftClassReferenceToClass = function() end, -- Null for a soft object with no '_C' (0x14482c370).
    Conv_SoftObjectReferenceToString = function(_, soft) return soft.path end})
F.paths['/Script/UMG.Default__WidgetBlueprintLibrary'] = F.obj('WidgetBlueprintLibrary', {
    GetAllWidgetsOfClass = function(_, ctx, out, class, top)
        assert(ctx == s.ctx and class == CLASS, 'the widgets of that world, with a class')
        s.asked[#s.asked + 1] = top
        for _, w in ipairs(s.widgets) do
            if w.class == class and (not top or w.top) then out[#out + 1] = w end
        end
    end})
local Toast = require('closet.equip.toast')
-- core/unreal.lua's class_at: the '_C' path alone names a class, while it is in memory (s.loaded).
U.controller = function() return s.pc end
U.class_at = function(path, ctx)
    assert(ctx == s.pc, 'a controller, not the menu')
    s.classes = s.classes + 1
    s.now = s.now + s.cost
    return s.loaded and path == PATH .. '_C' and CLASS or nil, s.route
end
local function widget(class, nested)
    return F.obj('Widget', {class = class, top = not nested, opacity = 1,
        SetRenderOpacity = function(w, v) w.opacity = v end, GetRenderOpacity = function(w) return w.opacity end})
end
local function def(kind, path) return F.obj('Definition', {LogicType = kind, WidgetPath = {path = path}}) end
local function make(defs)
    s = {ctx = F.obj('Menu'), pc = F.obj('Controller'), logs = {}, walks = 0, classes = 0, asked = {}, now = 1,
        cost = 0, loaded = true, route = 'soft path', widgets = {widget(OTHER), widget(CLASS)}}
    FindAllOf = function(name)
        assert(name == 'SBUIDefinitionData')
        s.walks = s.walks + 1
        return defs
    end
    return Toast.new({log = function(t) s.logs[#s.logs + 1] = t end, clock = function() return s.now end})
end
local function press() return {at = s.now} end
local function said(line) local n = 0; for _, l in ipairs(s.logs) do if l == line then n = n + 1 end end; return n end
local LINE = "equip: SB's short message: "

return run('toast', {
    sbs_message_on_top_turns_invisible = function()
        local off, look = make({def(0x14, 'x'), def(0x78, PATH)})
        local p = press()
        eq(off(s.ctx, p), nil, 'a look is due') eq(s.walks, 0, 'off never walks') eq(#s.logs, 0)
        eq(look(p), true) eq(s.widgets[2].opacity, 1, 'the look alone takes nothing off')
        eq(said(LINE .. 'widget path ' .. PATH .. ', 1 definition(s) of type 120'), 1)
        s.now = 1.02
        local n, new = off(s.ctx, p)
        eq(n, 1) eq(new, true) eq(s.widgets[2].opacity, 0) eq(s.widgets[1].opacity, 1, "SB's other widgets stay")
        same(s.asked, {true}, 'widgets on top only')
        eq(said(LINE .. '1 widget(s) hidden 20 ms after the press'), 1)
        -- SB's animation wrote the opacity again: the log says so, once.
        s.now = 1.1; off(s.ctx, p) eq(p.done, nil) same(s.asked, {true}, 'no more lookups')
        s.widgets[2].opacity = 0.75
        s.now = 1.33; off(s.ctx, p) eq(p.done, true)
        eq(#s.logs, 3)
        ok(s.logs[3]:find('opacity 0.75 0.3 s later; the longest lookup took 0.0 ms', 1, true), s.logs[3])
        eq(s.widgets[2].opacity, 0.75, 'read, not fought')
    end,
    a_path_that_has_its_c_already_is_taken_as_it_is = function()
        local off, look = make({def(0x78, PATH .. '_C')})
        local p = press()
        look(p) eq(off(s.ctx, p), 1)
    end,
    -- The same widget at a later press proves nothing. A new one does, the definitions walked once.
    a_message_hidden_for_an_earlier_press_is_not_new = function()
        local off, look = make({def(0x78, PATH)})
        local p = press()
        look(p) off(s.ctx, p)
        p = press()
        local n, new = off(s.ctx, p)
        eq(n, 1, 'known now: no look due') eq(new, false) eq(p.done, nil)
        p.last = true; off(s.ctx, p) eq(p.done, true)
        ok(s.logs[#s.logs]:find('1 widget(s) on top, hidden for an earlier press', 1, true), s.logs[#s.logs])
        s.widgets = {widget(CLASS)}
        p = press()
        n, new = off(s.ctx, p)
        eq(n, 1) eq(new, true) eq(s.widgets[1].opacity, 0) eq(s.walks, 1)
    end,
    -- A nested or closed one is counted for the log at the press's last look and never touched.
    a_nested_message_is_untouched = function()
        local off, look = make({def(0x78, PATH)})
        s.widgets = {widget(CLASS, true)}
        local p = press()
        look(p)
        local n, new = off(s.ctx, p)
        eq(n, 0) eq(new, false) eq(p.done, nil) same(s.asked, {true}) eq(#s.logs, 1)
        p.last = true; off(s.ctx, p)
        eq(p.done, true) same(s.asked, {true, true, false}) eq(s.widgets[1].opacity, 1)
        eq(said(LINE .. 'no widget on top (1 nested); the longest lookup took 0.0 ms'), 1)
    end,
    -- The class not in memory says so, apart from no widget. The soft path costs little: asked at each call.
    a_class_not_in_memory_is_said_apart = function()
        local off, look = make({def(0x78, PATH)})
        s.loaded = false
        local p = press()
        eq(look(p), false) eq(off(s.ctx, p), 0) eq(p.done, nil) eq(s.classes, 2)
        p.last = true; off(s.ctx, p) eq(p.done, true)
        eq(said(LINE .. 'class not in memory: ' .. PATH .. '_C; the longest lookup took 0.0 ms'), 1)
        s.loaded = true
        p = press()
        eq(off(s.ctx, p), 1, 'there at the next press, with no look')
    end,
    -- The walk route (core/unreal.lua, no proof of the soft path) costs 25 to 35 ms: in the look alone, once a press.
    the_walk_route_is_asked_once_a_press = function()
        local off, look = make({def(0x78, PATH)})
        s.loaded, s.route, s.cost = false, 'walk', 0.03
        for i = 1, 2 do
            local p = press()
            eq(off(s.ctx, p), nil, 'a look is due') look(p) eq(s.classes, i)
            eq(off(s.ctx, p), 0) eq(p.done, true) eq(s.classes, i, 'not asked again')
        end
        eq(said(LINE .. 'class not in memory: ' .. PATH .. '_C; the longest lookup took 30.0 ms'), 2)
        s.loaded = true
        local p = press()
        look(p) eq(off(s.ctx, p), 1) p = press() eq(off(s.ctx, p), 1, 'the class found is kept') eq(s.classes, 3)
    end,
    -- A miss is looked up again at the next presses, Toast.TRIES walks at most in a row, and said once.
    a_missing_definition_is_looked_up_again_with_a_limit = function()
        local defs = {def(0x14, 'x')}
        local off, look = make(defs)
        for _ = 1, Toast.TRIES + 2 do
            local p = press()
            eq(off(s.ctx, p), nil) eq(look(p), false) eq(off(s.ctx, p), 0) eq(p.done, true)
        end
        eq(s.walks, Toast.TRIES, 'no more walks') eq(#s.logs, 1)
        ok(s.logs[1]:find('no SBUIDefinitionData of type 120', 1, true), s.logs[1])
        off, look = make(defs)
        look(press()) defs[2] = def(0x78, PATH)
        local p = press()
        eq(look(p), true, 'there at the second look') eq(off(s.ctx, p), 1)
    end,
    -- FindAllOf raising is a miss as any: counted, never raised into the page. So is a lookup that raises.
    a_raise_never_reaches_the_page = function()
        local off, look = make({})
        FindAllOf = function() s.walks = s.walks + 1; error('no walk') end
        for _ = 1, Toast.TRIES + 2 do eq(look(press()), false) end
        eq(s.walks, Toast.TRIES)
        off, look = make({def(0x78, PATH)})
        s.widgets[2].SetRenderOpacity = function() error('gone') end
        for _ = 1, 2 do
            local p = press()
            look(p) eq(off(s.ctx, p), 0) eq(p.done, true)
        end
        eq(#s.logs, 2, 'the path, then the raise once')
    end,
})
