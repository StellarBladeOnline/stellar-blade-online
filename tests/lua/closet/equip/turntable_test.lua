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
        drop = function(ours) r.dropped = r.dropped + 1 end,
        key = function(c) return r.key end,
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
    no_sword_or_camera_does_nothing = function()
        local r = rig()
        r.c = nil
        r.t.tick(true)
        eq(#r.log, 0)
    end,
})
