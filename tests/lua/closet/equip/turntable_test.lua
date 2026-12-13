-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons page's turntable (closet/equip/turntable.lua) over fakes: the studio sword stands between the camera and
-- EVE, its longest side upright and sized to her height whatever its pivot or size, turning with the clock; off the page
-- its place on her back goes back as it was.
local run = dofile('tests/lua/closet/run.lua')
local Turntable = require('closet.equip.turntable')
-- The tests below stand the weapon at the first tick; it_waits_for_a_still_view on the real wait.
local WAIT = Turntable.WAIT
Turntable.WAIT = 0

local function near(a, b, what) assert(math.abs(a - b) < 1e-6, ('%s: %s ~= %s'):format(what, tostring(a), tostring(b))) end
local function vec_near(a, b, what) near(a.X, b.X, what .. ' X'); near(a.Y, b.Y, what .. ' Y'); near(a.Z, b.Z, what .. ' Z') end

-- A UObject fake named name: core/unreal.lua's valid takes it.
local function obj(name, fields)
    local x = fields or {}
    x.type, x.IsValid = function() return 'UObject' end, function() return true end
    x.GetFName = function() return name end
    x.GetFullName = function() return 'Class ' .. name end
    return x
end
FName = function(s) return s end

local function rig(opts)
    opts = opts or {}
    local r = {log = {}, now = 0, made = 0, dropped = 0, dressed = 0, key = 'A'}
    r.mesh = {bounds = opts.bounds or {Origin = {X = 0, Y = 0, Z = 50}, BoxExtent = {X = 5, Y = 10, Z = 50}}}
    -- SB's studio sword: only hidden and shown again.
    r.c = {SkeletalMesh = r.mesh, calls = {}}
    function r.c:SetHiddenInGame(h) self.calls[#self.calls + 1] = h and 'hide' or 'show' end
    -- Ours: placed each tick.
    local o = {}
    function o:K2_SetWorldLocationAndRotation(l, rot) self.world = {l = l, rot = rot} end
    function o:SetWorldScale3D(s) self.scale = s end
    r.o = o
    r.t = Turntable.new({
        sword = function() return r.c end,
        stand = function(c) r.made = r.made + 1; return r.o end,
        dress = function(c, ours) r.dressed = r.dressed + 1 end,
        drop = function(ours)
            if ours ~= r.o then ours.drops = (ours.drops or 0) + 1 else r.dropped = r.dropped + 1 end
        end,
        key = function(c) return r.key end,
        shot = function() return {at = r.cam or {X = 0, Y = 0, Z = 100}, rot = {Pitch = 0, Yaw = r.yaw or 0, Roll = 0}} end,
        body = function() return r.her or {X = 400, Y = 0, Z = 0} end,
        light = opts.light and function(c, def) return opts.light(r, c, def) end,
        bounds = function(m) return m.bounds end,
        clock = function() return r.now end,
        log = function(m) r.log[#r.log + 1] = m end,
        where = opts.where,
        -- A freed component: freed set; another object in its place: another full name.
        valid = function(x) return x and not x.freed and x or nil end,
        full = function(x) return x.full end,
    })
    return r
end

-- A rig whose lights are fakes: each place counted and kept, each drop counted.
local function lit()
    local lights = {}
    local r = rig({light = function()
        local l = {full = 'light ' .. #lights + 1, places = 0}
        function l:K2_SetWorldLocationAndRotation(at) self.at, self.places = at, self.places + 1 end
        lights[#lights + 1] = l
        return l
    end})
    return r, lights
end

run('turntable', {
    rotate_follows_unreal_rotators = function()
        vec_near(Turntable.rotate({X = 1, Y = 0, Z = 0}, {Pitch = 0, Yaw = 90, Roll = 0}), {X = 0, Y = 1, Z = 0}, 'yaw')
        vec_near(Turntable.rotate({X = 1, Y = 0, Z = 0}, {Pitch = 90, Yaw = 0, Roll = 0}), {X = 0, Y = 0, Z = 1}, 'pitch')
        vec_near(Turntable.rotate({X = 0, Y = 1, Z = 0}, {Pitch = 0, Yaw = 0, Roll = 90}), {X = 0, Y = 0, Z = -1}, 'roll')
    end,
    -- The bounds' centre lands on the spot between the camera and her middle, whatever the mesh's pivot.
    the_weapon_stands_centred_between_camera_and_her = function()
        local r = rig()
        r.t.tick(true)
        local p = r.o.world
        local s = r.o.scale.X
        local centre = Turntable.rotate({X = 0, Y = 0, Z = 50 * s}, p.rot)
        local mid = {X = 400 * Turntable.FRAC, Y = 0, Z = 100 + (Turntable.MID - 100) * Turntable.FRAC}
        vec_near({X = p.l.X + centre.X, Y = p.l.Y + centre.Y, Z = p.l.Z + centre.Z}, mid, 'centre')
        near(s, Turntable.FILL * Turntable.HEIGHT * Turntable.FRAC / 100, 'its longest side sized to her height')
        eq(r.o.scale.X, r.o.scale.Y) eq(r.o.scale.Y, r.o.scale.Z)
    end,
    -- In game (8 Dec 2026): something wrote SB's studio sword's place each frame (at her thigh a second later). Ours
    -- turns, made once; SB's hidden; another weapon re-dresses ours.
    ours_turns_and_sbs_is_hidden = function()
        local r = rig()
        r.t.tick(true) r.t.tick(true)
        eq(r.made, 1, 'made once') same(r.c.calls, {'hide'}) eq(r.dressed, 0)
        r.key = 'B'
        r.t.tick(true)
        eq(r.dressed, 1, 'another weapon: ours dressed again') eq(r.made, 1)
    end,
    -- A blade modelled along X or Y stands upright too.
    the_longest_side_stands_upright = function()
        for _, case in ipairs({{X = 60, Y = 4, Z = 2}, {X = 3, Y = 70, Z = 2}, {X = 3, Y = 2, Z = 80}}) do
            local r = rig({bounds = {Origin = {X = 0, Y = 0, Z = 0}, BoxExtent = case}})
            r.t.tick(true)
            local long = case.X > case.Y and case.X > case.Z and {X = 1, Y = 0, Z = 0}
                or case.Y > case.Z and {X = 0, Y = 1, Z = 0} or {X = 0, Y = 0, Z = 1}
            local up = Turntable.rotate(long, r.o.world.rot)
            near(math.abs(up.Z), 1, 'upright')
        end
    end,
    it_turns_with_the_clock = function()
        local r = rig()
        r.t.tick(true)
        local y0 = r.o.world.rot.Yaw
        r.now = 2
        r.t.tick(true)
        near(r.o.world.rot.Yaw - y0, 2 * Turntable.SPEED, 'turned')
    end,
    off_the_page_ours_goes_once = function()
        local r = rig()
        r.t.tick(false)
        eq(r.dropped, 0, 'nothing before it turned')
        r.t.tick(true)
        r.t.tick(false)
        r.t.tick(false)
        eq(r.dropped, 1, 'ours gone once') same(r.c.calls, {'hide', 'show'})
        r.t.tick(true)
        eq(r.made, 2, 'made again on the next open')
    end,
    an_engine_error_is_said_once = function()
        local r = rig()
        function r.o:K2_SetWorldLocationAndRotation() error('boom') end
        r.t.tick(true); r.t.tick(true)
        eq(#r.log, 1, 'one line') assert(r.log[1]:find('boom'), r.log[1])
    end,
    -- Schizo's recording of 13 Dec 2026: the weapon was placed from a camera that moved in the same frame, far to her left
    -- or out of frame. Ours stands once the camera reads the same in two ticks, after WAIT s at most. SB's sword stays
    -- hidden meanwhile (turning).
    it_waits_for_a_still_view = function()
        Turntable.WAIT = WAIT
        local ran, err = pcall(function()
            local r = rig()
            r.cam = {X = 240, Y = 0, Z = 100} r.t.tick(true)
            eq(r.made, 0, 'the first tick: not yet') eq(r.t.turning(), true, "SB's sword kept hidden")
            r.cam = {X = 0, Y = 0, Z = 100} r.now = 0.02 r.t.tick(true) eq(r.made, 0, 'moved: not yet')
            r.now = 0.04 r.t.tick(true) eq(r.made, 1, 'still: it stands')
            r.cam = {X = 50, Y = 0, Z = 100} r.now = 0.06 r.t.tick(true)
            eq(r.made, 1) near(r.o.world.l.X + 0, 50 + 350 * Turntable.FRAC, 'a turned view: it follows at once')
            r.t.tick(false) eq(r.t.turning(), false, 'off the page')
            r.now = 5 r.t.tick(true) eq(r.made, 1, 'opened again: it waits again')
            r.t.tick(false) eq(r.t.turning(), false, 'left while it waited')
            -- A view that never rests (a held stick): it stands after WAIT.
            for i = 1, 3 do r.cam = {X = 10 * i, Y = 0, Z = 100} r.now = 10 + i * 0.1 r.t.tick(true) end
            eq(r.made, 1) r.cam = {X = 90, Y = 0, Z = 100} r.now = 10.2 + WAIT r.t.tick(true) eq(r.made, 2, 'after WAIT')
        end)
        Turntable.WAIT = 0
        if not ran then error(err, 0) end
    end,
    -- closet/equip/page.lua shows SB's sword only while turning() is false.
    turning_while_ours_stands = function()
        local r = rig()
        eq(r.t.turning(), false, 'before')
        r.t.tick(true)
        eq(r.t.turning(), true, 'ours stands')
        r.t.tick(false)
        eq(r.t.turning(), false, 'off the page')
    end,
    -- Test-all, 9 Dec 2026 (a second copy fell on some weapons): a second after each weapon stood, one line on ours and
    -- SB's sword, read once a weapon, not each tick.
    each_weapon_says_where_its_copies_are_once = function()
        local reads = 0
        local r = rig({where = function(c) reads = reads + 1; return c.name or 'sb' end})
        r.o.name = 'ours'
        local function lines()
            local n = 0
            for _, l in ipairs(r.log) do if l:find('a second after', 1, true) then n = n + 1 end end
            return n
        end
        r.t.tick(true)
        eq(lines(), 0, 'not before a second')
        r.now = 1.5
        r.t.tick(true); r.t.tick(true)
        eq(lines(), 1, 'once') eq(reads, 2, 'read once each')
        assert(r.log[#r.log]:find("A stood: ours ours; SB's sword sb", 1, true), r.log[#r.log])
        r.key = 'B'
        r.t.tick(true)
        r.now = 3
        r.t.tick(true)
        eq(lines(), 2, 'again for another weapon')
    end,
    -- Review of PR 65 (F5): the menu closed on the Weapons page, then a map change freed the studio. The next tick
    -- off the page (or a new studio's sword on it) calls nothing on the old studio's sword or on ours.
    a_freed_studio_is_never_called = function()
        local r = rig()
        r.c.full, r.o.full = 'SB sword', 'ours'
        r.t.tick(true)
        r.c.freed, r.o.freed = true, true
        r.t.tick(false)
        same(r.c.calls, {'hide'}, "no call on SB's freed sword") eq(r.dropped, 0, 'no drop of a freed copy')
        eq(r.t.turning(), false, 'kept dropped')
        -- Another object in the old sword's place: another full name, no call either.
        local r2 = rig()
        r2.c.full, r2.o.full = 'SB sword', 'ours'
        r2.t.tick(true)
        r2.c.full, r2.o.full = 'something else', 'something else'
        r2.t.tick(false)
        same(r2.c.calls, {'hide'}) eq(r2.dropped, 0)
        -- A new studio's sword while the old one is freed: ours made again on it, the old one left alone.
        local r3 = rig()
        r3.t.tick(true)
        local old = r3.c
        old.freed, r3.o.freed = true, true
        r3.c = {SkeletalMesh = r3.mesh, calls = {}}
        function r3.c:SetHiddenInGame(h) self.calls[#self.calls + 1] = h and 'hide' or 'show' end
        r3.o = {K2_SetWorldLocationAndRotation = r3.o.K2_SetWorldLocationAndRotation, SetWorldScale3D = r3.o.SetWorldScale3D}
        r3.t.tick(true)
        same(old.calls, {'hide'}, 'the old sword not called') eq(r3.dropped, 0) eq(r3.made, 2)
        same(r3.c.calls, {'hide'}, 'the new sword hidden')
    end,
    -- Playtest of 11 Dec 2026: Red Queen, Yamato and Cybernetic Sword draw their whole sword with a copy of SB's blade
    -- edge material, whose Opacity is 0: they stood and showed nothing. Our copy gets an instance with Opacity 1.
    a_blade_edge_is_opaque_on_our_copy = function()
        local body, edge = obj('CH_W_Sword_02_Blade_Body'), obj('CH_W_Sword_02_Blade_Edge')
        local c = {slots = {[0] = body, [1] = edge}}
        function c:GetNumMaterials() return #self.slots + 1 end
        function c:GetMaterial(i) return self.slots[i] end
        local ours = {slots = {}, made = {}}
        function ours:SetMaterial(i, m) self.slots[i] = m end
        function ours:CreateDynamicMaterialInstance(i, m)
            local d = obj('MID_' .. i, {parent = m, scalars = {}})
            function d:SetScalarParameterValue(n, v) self.scalars[n] = v end
            self.made[#self.made + 1], self.slots[i] = i, d
            return d
        end
        local logs = {}
        local function say(m) logs[#logs + 1] = m end
        Turntable.materials(c, ours, false, say)
        eq(ours.slots[0], body, 'another material as it is') same(ours.made, {1}, 'one instance, on the edge')
        eq(ours.slots[1].parent, edge) same(ours.slots[1].scalars, {Opacity = 1})
        eq(edge.scalars, nil, "SB's material not written")
        c.slots = {[0] = obj('CH_W_Sword_Fusion_1')} -- Another weapon, then the first again.
        Turntable.materials(c, ours, false, say)
        eq(ours.slots[0], c.slots[0]) eq(#ours.made, 1)
        c.slots = {[0] = body, [1] = edge}
        Turntable.materials(c, ours, false, say)
        same(ours.made, {1, 1}, 'made again') same(ours.slots[1].scalars, {Opacity = 1})
        -- Blood Edge keeps its look.
        Turntable.materials(c, ours, true, say)
        eq(ours.slots[1], edge, "SB's own sword: its materials as they are") eq(#ours.made, 2)
        -- An instance that cannot be made leaves the material and says why: the weapon stands.
        function ours:CreateDynamicMaterialInstance() error('no instance') end
        Turntable.materials(c, ours, false, say)
        eq(ours.slots[1], edge) eq(#logs, 1) assert(logs[1]:find('no instance'), logs[1])
    end,
    -- Playtest of 11 Dec 2026: weapons black or lit from one side. SB's channel-0 studio lights stay where they are and
    -- miss the turntable once the view turns. Two lights of ours stay on the camera's side of the weapon.
    two_lights_stay_on_the_cameras_side = function()
        local r, lights = lit()
        r.t.tick(true); r.t.tick(true)
        eq(#lights, 2, 'made once') eq(#lights, #Turntable.LIGHTS)
        local F = Turntable.FRAC
        local spot = {X = 400 * F, Y = 0, Z = 100 + (Turntable.MID - 100) * F}
        for i, l in ipairs(lights) do
            local a = Turntable.LIGHTS[i].at
            vec_near(l.at, {X = spot.X - a[1], Y = a[2], Z = spot.Z + a[3]}, 'yaw 0, light ' .. i)
            assert(l.at.X < spot.X, 'nearer the camera than the weapon')
        end
        r.yaw, r.her = 90, {X = 0, Y = 400, Z = 0} -- The view turned a quarter: she is along +Y, right is -X.
        r.t.tick(true)
        for i, l in ipairs(lights) do
            local a = Turntable.LIGHTS[i].at
            vec_near(l.at, {X = -a[2], Y = spot.X - a[1], Z = spot.Z + a[3]}, 'yaw 90, light ' .. i)
        end
        eq(#lights, 2, 'the same two')
    end,
    the_lights_go_with_ours = function()
        for _, how in ipairs({'off', 'stop', 'studio'}) do
            local r, lights = lit()
            r.t.tick(true)
            if how == 'off' then r.t.tick(false); r.t.tick(false)
            elseif how == 'stop' then r.t.stop(); r.t.stop()
            else
                local old = r.c
                r.c = {SkeletalMesh = r.mesh, calls = {}, SetHiddenInGame = old.SetHiddenInGame}
                r.t.tick(true)
                eq(#lights, 4, 'made again on the new studio') eq(lights[3].drops, nil)
            end
            eq(lights[1].drops, 1, how) eq(lights[2].drops, 1, how)
        end
        -- The studio freed with its level: no call on a freed light.
        local r, lights = lit()
        r.t.tick(true)
        local placed = lights[1].places
        lights[1].freed = true
        r.t.tick(true)
        eq(lights[1].places, placed, 'a freed light is not placed')
        r.t.tick(false)
        eq(lights[1].drops, nil) eq(lights[2].drops, 1)
    end,
    the_weapon_turns_without_its_lights = function()
        for _, light in ipairs({function() return nil end, function() error('no light') end}) do
            local r = rig({light = light})
            r.t.tick(true); r.t.tick(true)
            eq(r.made, 1, 'stands once') eq(r.t.turning(), true) assert(r.o.world, 'placed')
            local n = 0
            for _, l in ipairs(r.log) do if l:find('light', 1, true) then n = n + 1 end end
            eq(n, 1, 'said once: ' .. table.concat(r.log, ' | '))
            r.t.tick(false)
            eq(r.dropped, 1)
        end
    end,
    -- The light itself over a fake studio actor: a PointLightComponent set up as closet/equip/camera.lua's, its radius
    -- too short for her. One that fails half made is taken off.
    a_light_is_made_on_the_studio_actor = function()
        local U = require('core.unreal')
        local find = U.find
        U.find = function(p) return p:find('KismetMath') and {MakeTransform = function() return 'id' end} or p end
        local calls, l = {}, obj('PointLight')
        for _, n in ipairs({'SetMobility', 'SetIntensityUnits', 'SetIntensity', 'SetSourceRadius', 'SetCastShadows',
            'SetAttenuationRadius'}) do
            l[n] = function(_, v) calls[#calls + 1] = n .. ' ' .. tostring(v) end
        end
        function l:K2_DestroyComponent() calls[#calls + 1] = 'destroyed' end
        local actor = obj('Studio')
        function actor:AddComponentByClass(c) calls[#calls + 1] = c; return l end
        function actor:FinishAddComponent() calls[#calls + 1] = 'finish' end
        local sword = {GetOwner = function() return actor end}
        local ran, why = pcall(function()
            eq(Turntable.light(sword, {cd = 40}), l)
            same(calls, {'/Script/Engine.PointLightComponent', 'SetMobility 2', 'SetIntensityUnits 1',
                'SetIntensity 40', 'SetSourceRadius 20', 'SetCastShadows false', 'finish', 'SetAttenuationRadius 250'})
            calls = {}
            function l:SetIntensity() error('no setter') end
            local good, e = pcall(Turntable.light, sword, {cd = 40})
            eq(good, false) assert(tostring(e):find('no setter'), e)
            eq(calls[#calls], 'destroyed', 'nothing left on the studio')
            eq(Turntable.light({GetOwner = function() end}, {cd = 40}), nil, 'no studio actor')
        end)
        U.find = find
        assert(ran, why)
    end,
    no_sword_or_camera_does_nothing = function()
        local r = rig()
        r.c = nil
        r.t.tick(true)
        eq(#r.log, 0)
    end,
})
