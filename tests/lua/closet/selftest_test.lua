-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo closet selftest (closet/selftest.lua) over a fake dress and engine.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end}
_G.FName = function(s) return s end
local Fits = require('closet.fits')
local Selftest = require('closet.selftest')

local function obj(path)
    return {type = function() return 'UObject' end, IsValid = function() return true end,
        GetFullName = function() return 'X ' .. path end}
end
local function material(path, bad)
    local m = obj(bad and '/Engine/EngineMaterials/WorldGridMaterial.WorldGridMaterial' or path)
    m.VectorParameterValues = {{ParameterInfo = {Name = 'Base Color Tint'}}}
    m.tint = {R = 0, G = 0, B = 0, A = 1}
    function m:K2_GetVectorParameterValue() return self.tint end
    return m
end
-- A component showing mesh with n slots (show: the shown ones).
local function comp(mesh, n, o)
    o = o or {}
    local c = {SkeletalMesh = obj(mesh), mats = {}, hidden = o.hidden or {}, morph = {}, type = function() return 'UObject' end}
    for i = 0, n - 1 do c.mats[i] = material('/Game/M' .. i .. '.M' .. i, o.bad == i) end
    function c:IsValid() return true end
    function c:IsVisible() return true end
    function c:GetNumMaterials() return n end
    function c:GetMaterial(i) return self.mats[i] end
    function c:IsMaterialSectionShown(i) return not self.hidden[i] end
    function c:GetMorphTarget(nm) return self.morph[nm] or 0 end
    return c
end
local function suit(name, mesh, toggles)
    return {Outfit = name, Pack = 'p', Origin = 'custom', Slot = 'FullOutfit', Mesh = mesh, Whole = true, Pieces = {},
        Controls = {MaterialToggles = toggles}}
end

-- A world: suits a and b; o.bad: the slot drawn with WorldGrid; o.lost: the body shows another mesh.
local function world(o)
    o = o or {}
    Fits.BY_ID, Fits.PACKS = {}, {['c.a'] = suit('Alpha', '/Game/A.A', {{MaterialIndex = 1}}),
        ['c.b'] = suit(o.raw and 'Item_B_Name' or 'Beta', '/Game/B.B')}
    local s = {logs = {}, now = 0, applied = 0, choices = {}, values = {}, colour = {on = false},
        toggles = {}, shape = {}}
    local body = comp('/Game/A.A', 3, {bad = o.bad})
    s.body = body
    local dress = {}
    function dress.installed() return true end
    function dress.wear(choices)
        s.choices = choices
        local f = Fits.PACKS[choices[1].fit]
        body.SkeletalMesh = obj(o.lost and '/Game/Other.Other' or f.Mesh)
        s.plan = {body = {fit = choices[1].fit, mesh = f.Mesh, whole = true, show = {[0] = true, [1] = true, [2] = true}}, added = {}}
        for k, v in pairs(s.toggles) do s.plan.body.show[k] = v; body.hidden[k] = not v end
        for i = 0, 2 do body.mats[i].tint = s.colour.on and s.colour.c or body.mats[i].tint end
        s.applied = s.applied + 1
        return true, 'closet: worn ' .. choices[1].fit
    end
    function dress.off() s.choices = {}; return true, 'closet: off' end
    function dress.choices() return s.choices end
    function dress.plan() return s.plan end
    function dress.parts()
        if not s.plan then return {} end
        return {{c = body, fit = s.plan.body.fit, mesh = s.plan.body.mesh, slots = {[0] = 'FullOutfit', [1] = 'Legs', [2] = 'Collar'}}}
    end
    function dress.held() return false end
    function dress.applied() return s.applied end
    function dress.status() return 'closet: fine' end
    local options = {}
    function options.variant() return 1 end
    function options.get(fit, v, key) local i = tonumber(key:match('%d+')); local x = s.toggles[i]; if x == nil then return true end return x end
    function options.set(fit, v, key, value) s.toggles[tonumber(key:match('%d+'))] = value; return true, 'closet: set' end
    function options.owns() return false end
    local colour = {}
    function colour.set(role, sw) s.colour = {on = true, role = role, c = {R = 0.5, G = 0.25, B = 0.75}}; return true end
    function colour.get() return s.colour.on, s.colour.c or {R = 0, G = 0, B = 0} end
    function colour.words() return s.colour.on and 'x' or '' end
    function colour.take(t) if t == '' then s.colour = {on = false} end end
    local shape = {}
    function shape.rows() return {'Bust'} end
    function shape.set(n, v) s.shape[n] = v; body.morph[n] = v / 100; return true end
    function shape.words() return '' end
    function shape.take() s.shape = {} end
    local presets = {}
    function presets.save() s.preset = Fits.PACKS and {choices = s.choices}; return 1, 'saved' end
    function presets.worn() return s.preset and s.choices == s.preset.choices and {[1] = true} or nil end
    function presets.wear() s.choices = s.preset.choices; s.applied = s.applied + 1; return true end
    function presets.delete() s.preset = nil end
    local t = Selftest.new({dress = dress, options = options, colour = colour, shape = shape, presets = presets,
        head = {worn = function() return {} end}, log = function(m) s.logs[#s.logs + 1] = m end,
        world = function() return true end, paused = function() return false end, clock = function() return s.now end,
        store = o.store})
    return t, s
end
local function drive(t, s)
    for _ = 1, 400 do
        if not t.running() then return end
        t.tick(); s.now = s.now + 0.25
    end
    error('the run never ended')
end
local function count(s, kind, check)
    local n = 0
    for _, l in ipairs(s.logs) do
        if l:find('closet selftest: ' .. kind .. ' ' .. check .. ' ', 1, true) then n = n + 1 end
    end
    return n
end

return run('selftest', {
    -- Game check of 9 Dec 2026: with SB's own suit on and no closet look, dress.choices() is nil and reload raised
    -- in Dress.words (UE4SS's ipairs on nil: 'attempt to index a nil value'). It writes an empty look instead.
    reload_with_no_closet_look_writes_and_checks = function()
        local file
        local store = {save = function(t) file = t; return true end, load = function() return file end,
            clear = function() file = nil end}
        local t, s = world({store = store})
        s.choices = nil
        local done, line = t.run('reload')
        ok(done, line)
        eq(file, '		')
        local checked, said = t.run('check')
        -- With no closet look there are no parts to read: no mesh check, so no fail.
        ok(checked and said:find('reload 3 pass, 0 fail', 1, true), said)
    end,
    lists_hold_eves_outfits_only = function()
        local adam = suit('Adam', '/Game/D.D'); adam.CharacterID = 'ADAM'
        local suits = Selftest.lists({a = suit('A', '/Game/A.A'), d = adam, h = {Slot = 'Hair', Outfit = 'H'}})
        same(suits, {'a'})
    end,
    raw_names_are_told = function()
        eq(Selftest.raw_name('Item_EVE_Suit_Name', 'x'), 'raw key')
        eq(Selftest.raw_name('', 'x'), 'empty') eq(Selftest.raw_name('Godfather', 'Godfather'), nil)
        eq(Selftest.raw_name('Planet Diving Suit', 'x'), nil)
    end,
    all_from_skips_the_first_cases = function()
        local t, s = world()
        local _, line = t.run('all', 'from', '2')
        ok(line:find('1 case', 1, true), line)
        t.stop()
    end,
    a_clean_run_passes_every_check = function()
        local t, s = world()
        local ok = t.run('c.a')
        eq(ok, true) drive(t, s)
        for _, c in ipairs({'wear', 'name', 'mesh', 'body', 'sections', 'material', 'colour', 'shape', 'steady'}) do
            eq(count(s, 'PASS', c), 1, c)
        end
        has(s.logs, 'closet selftest: END') has(s.logs, '0 fail')
        eq(s.colour.on, false, 'the colour put back')
    end,
    an_untextured_slot_or_a_lost_mesh_fails = function()
        local t, s = world({bad = 2})
        t.run('c.a') drive(t, s)
        eq(count(s, 'FAIL', 'material'), 1)
        t, s = world({lost = true})
        t.run('c.b') drive(t, s)
        eq(count(s, 'FAIL', 'mesh'), 1) eq(count(s, 'FAIL', 'body'), 1)
    end,
    a_raw_name_fails = function()
        local t, s = world({raw = true})
        t.run('c.b') drive(t, s)
        eq(count(s, 'FAIL', 'name'), 1)
    end,
    presets_come_back = function()
        local t, s = world()
        eq(t.run('presets'), true) drive(t, s)
        eq(count(s, 'PASS', 'preset worn after save'), 1) eq(count(s, 'PASS', 'preset look'), 1)
        eq(count(s, 'PASS', 'preset marked'), 1)
    end,
    -- Review of PR 65: a run used math.randomseed, which reseeds the generator every module shares (lobby pick, fishing
    -- asks). It has a generator of its own: the shared one goes on as before, the same seed gives the same run.
    a_run_leaves_the_shared_generator_alone = function()
        math.randomseed(7)
        local want = {math.random(1000000), math.random(1000000)}
        math.randomseed(7)
        math.random(1000000)
        local t, s = world()
        t.run('all', 'seed', '5') drive(t, s)
        eq(math.random(1000000), want[2], 'the shared sequence goes on')
        local t2, s2 = world()
        t2.run('all', 'seed', '5') drive(t2, s2)
        same(s2.logs, s.logs, 'the same seed, the same run')
    end,
    off_puts_the_look_back = function()
        local t, s = world()
        t.run('c.a') t.tick() t.tick() t.tick() t.tick()
        eq(t.stop(), true) eq(t.running(), false)
        has(s.logs, 'your look back')
    end,
})
