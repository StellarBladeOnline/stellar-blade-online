-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons page's turntable (closet/equip/turntable.lua) over fakes: the studio sword stands between the camera and
-- EVE, its longest side upright and sized to her height whatever its pivot or size, turning with the clock; off the page
-- its place on her back goes back as it was.
local run = dofile('tests/lua/closet/run.lua')
local Turntable = require('closet.equip.turntable')

local function near(a, b, what) assert(math.abs(a - b) < 1e-6, ('%s: %s ~= %s'):format(what, tostring(a), tostring(b))) end
local function vec_near(a, b, what) near(a.X, b.X, what .. ' X'); near(a.Y, b.Y, what .. ' Y'); near(a.Z, b.Z, what .. ' Z') end

local function rig(opts)
    opts = opts or {}
    local r = {log = {}, now = 0}
    r.mesh = {bounds = opts.bounds or {Origin = {X = 0, Y = 0, Z = 50}, BoxExtent = {X = 5, Y = 10, Z = 50}}}
    local c = {RelativeLocation = {X = 1, Y = 2, Z = 3}, RelativeRotation = {Pitch = 4, Yaw = 5, Roll = 6},
        RelativeScale3D = {X = 1, Y = 1, Z = 1}, SkeletalMesh = r.mesh, calls = {}}
    function c:K2_SetWorldLocationAndRotation(l, rot) self.world = {l = l, rot = rot} end
    function c:SetWorldScale3D(s) self.scale = s end
    function c:K2_SetRelativeLocationAndRotation(l, rot)
        self.calls[#self.calls + 1] = 'relative'; self.RelativeLocation, self.RelativeRotation = l, rot
    end
    function c:SetRelativeScale3D(s) self.calls[#self.calls + 1] = 'scale'; self.RelativeScale3D = s end
    r.c = c
    r.t = Turntable.new({
        sword = function() return r.c end,
        shot = function() return {at = {X = 0, Y = 0, Z = 100}, rot = {Pitch = 0, Yaw = 0, Roll = 0}} end,
        body = function() return {X = 400, Y = 0, Z = 0} end,
        bounds = function(m) return m.bounds end,
        clock = function() return r.now end,
        log = function(m) r.log[#r.log + 1] = m end,
    })
    return r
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
        local p = r.c.world
        local s = r.c.scale.X
        local centre = Turntable.rotate({X = 0, Y = 0, Z = 50 * s}, p.rot)
        local mid = {X = 400 * Turntable.FRAC, Y = 0, Z = 100 + (Turntable.MID - 100) * Turntable.FRAC}
        vec_near({X = p.l.X + centre.X, Y = p.l.Y + centre.Y, Z = p.l.Z + centre.Z}, mid, 'centre')
        near(s, Turntable.FILL * Turntable.HEIGHT * Turntable.FRAC / 100, 'its longest side sized to her height')
        eq(r.c.scale.X, r.c.scale.Y) eq(r.c.scale.Y, r.c.scale.Z)
    end,
    -- In game (8 Dec 2026): SB's studio sword AnimBP drew the blade at her thigh. On the page: its reference pose; off
    -- it: its own mode again.
    the_sword_draws_its_reference_pose_on_the_page = function()
        local r = rig()
        r.c.AnimationMode = 0
        function r.c:SetAnimationMode(m) self.calls[#self.calls + 1] = 'mode ' .. m; self.AnimationMode = m end
        r.t.tick(true) r.t.tick(true)
        same(r.c.calls, {'mode 1'}, 'once on the page')
        r.t.tick(false)
        eq(r.c.calls[2], 'mode 0', 'its mode back first')
    end,
    -- In game (8 Dec 2026): the world setters left a static studio sword in place. Movable on the page, as it was off it.
    a_static_sword_is_made_movable_on_the_page = function()
        local r = rig()
        r.c.Mobility = 0
        function r.c:SetMobility(m) self.calls[#self.calls + 1] = 'mobility ' .. m; self.Mobility = m end
        r.t.tick(true)
        same(r.c.calls, {'mobility 2'})
        r.t.tick(false)
        eq(r.c.calls[2], 'mobility 0')
    end,
    -- In game (8 Dec 2026): on its socket the world setters left it there. Off its parent on the page, back on the same
    -- socket off it.
    the_sword_leaves_its_socket_for_the_page = function()
        local r = rig()
        local parent = {IsValid = function() return true end, GetFullName = function() return 'Body' end}
        function r.c:GetAttachParent() return parent end
        function r.c:GetAttachSocketName() return 'weapon' end
        function r.c:K2_DetachFromComponent(a) self.calls[#self.calls + 1] = 'detach ' .. a end
        function r.c:K2_AttachToComponent(p, s, a) self.calls[#self.calls + 1] = 'attach ' .. s .. ' ' .. a end
        r.t.tick(true) r.t.tick(true)
        same(r.c.calls, {'detach 1'})
        r.t.tick(false)
        same(r.c.calls, {'detach 1', 'attach weapon 0', 'relative', 'scale'})
    end,
    -- A blade modelled along X or Y stands upright too.
    the_longest_side_stands_upright = function()
        for _, case in ipairs({{X = 60, Y = 4, Z = 2}, {X = 3, Y = 70, Z = 2}, {X = 3, Y = 2, Z = 80}}) do
            local r = rig({bounds = {Origin = {X = 0, Y = 0, Z = 0}, BoxExtent = case}})
            r.t.tick(true)
            local long = case.X > case.Y and case.X > case.Z and {X = 1, Y = 0, Z = 0}
                or case.Y > case.Z and {X = 0, Y = 1, Z = 0} or {X = 0, Y = 0, Z = 1}
            local up = Turntable.rotate(long, r.c.world.rot)
            near(math.abs(up.Z), 1, 'upright')
        end
    end,
    it_turns_with_the_clock = function()
        local r = rig()
        r.t.tick(true)
        local y0 = r.c.world.rot.Yaw
        r.now = 2
        r.t.tick(true)
        near(r.c.world.rot.Yaw - y0, 2 * Turntable.SPEED, 'turned')
    end,
    off_the_page_its_place_goes_back_once = function()
        local r = rig()
        r.t.tick(false)
        same(r.c.calls, {}, 'nothing to put back before it turned')
        r.t.tick(true)
        r.t.tick(false)
        r.t.tick(false)
        same(r.c.calls, {'relative', 'scale'}, 'put back once')
        same(r.c.RelativeLocation, {X = 1, Y = 2, Z = 3}) same(r.c.RelativeRotation, {Pitch = 4, Yaw = 5, Roll = 6})
    end,
    an_engine_error_is_said_once = function()
        local r = rig()
        function r.c:K2_SetWorldLocationAndRotation() error('boom') end
        r.t.tick(true); r.t.tick(true)
        eq(#r.log, 1, 'one line') assert(r.log[1]:find('boom'), r.log[1])
    end,
    no_sword_or_camera_does_nothing = function()
        local r = rig()
        r.c = nil
        r.t.tick(true)
        eq(#r.log, 0)
    end,
})
