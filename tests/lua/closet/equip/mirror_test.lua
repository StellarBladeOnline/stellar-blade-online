-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- closet/equip/mirror.lua over fake studio and pawn components: an uncovered part gets the pawn's mesh, materials,
-- hair rig and lighting; a covered one, or give_back, puts the studio's own state back; a mesh SB put on meanwhile
-- stays; a raise is said once and skips that part.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end}
local Mirror = require('closet.equip.mirror')

-- Every object lives in memory at /Engine/Transient.<name> (StaticFindObject finds it) until freed.
local n, live = 0, {}
StaticFindObject = function(p) return live[p] end
local function free(o) live['/Engine/Transient.' .. o.name] = nil end
local function obj(name, fields)
    local o = fields or {}
    n = n + 1
    local at = n
    o.name = name
    live['/Engine/Transient.' .. name] = o
    function o:IsValid() return true end
    function o:GetAddress() return at end
    function o:GetFullName() return 'Class /Engine/Transient.' .. self.name end
    o.type = function() return 'UObject' end
    return o
end
-- A mesh with k slots, each its own material.
local function mesh(name, k)
    local m = obj(name)
    m.mats = {}
    for i = 0, k - 1 do m.mats[i] = obj(name .. ':M' .. i) end
    m.k = k
    return m
end
-- A skeletal component: every change logged in c.calls.
local function comp(name, m, fields)
    local c = obj(name, fields)
    c.SkeletalMesh, c.over, c.calls, c.vis = m, {}, {}, true
    c.LightingChannels = {bChannel0 = true, bChannel1 = false, bChannel2 = false}
    c.phys, c.AnimClass = obj(name .. ':phys'), obj(name .. ':anim')
    local function log(s) c.calls[#c.calls + 1] = s end
    function c:SetSkeletalMesh(x) log('mesh ' .. (x and x.name or 'nil')); self.SkeletalMesh = x end
    function c:GetNumMaterials() return self.SkeletalMesh and self.SkeletalMesh.k or 0 end
    function c:GetMaterial(i)
        if self.over[i] then return self.over[i] end -- A null override (false) shows the mesh's own.
        return self.SkeletalMesh and self.SkeletalMesh.mats[i]
    end
    function c:SetMaterial(i, x) log('mat ' .. i .. ' ' .. (x and x.name or 'nil')); self.over[i] = x or false end
    c.OverrideMaterials = {ForEach = function(_, f)
        local top = -1
        for i in pairs(c.over) do top = math.max(top, i) end
        for i = 0, top do f(i + 1, {get = function() return c.over[i] or nil end}) end
    end}
    function c:IsVisible() return self.vis end
    function c:SetVisibility(b) log('vis ' .. tostring(b)); self.vis = b end
    -- The mesh's own physics asset (phys) unless an override is set (nil clears it).
    function c:GetPhysicsAsset() return self.PhysicsAssetOverride or self.phys end
    function c:SetPhysicsAsset(p) log('phys ' .. (p and p.name or 'nil')); self.PhysicsAssetOverride = p end
    function c:SetAnimClass(x) log('anim ' .. (x and x.name or 'nil')); self.AnimClass = x end
    function c:SetLightingChannels(a, b, d)
        log(('light %s %s %s'):format(tostring(a), tostring(b), tostring(d)))
        self.LightingChannels = {bChannel0 = a, bChannel1 = b, bChannel2 = d}
    end
    return c
end

local function world()
    local w = {now = 0, logs = {}}
    w.own = {body = mesh('own_body', 3), face = mesh('own_face', 2), hair = mesh('own_hair', 1), pony = mesh('own_pony', 1)}
    w.a = obj('studio')
    w.a.MeshBody = comp('MeshBody', w.own.body)
    w.a.Mesh_Face_Jali = comp('Face', w.own.face)
    w.a.Mesh_Frindge = comp('Frindge', w.own.hair)
    w.a.Mesh_Ponytail = comp('Ponytail', w.own.pony)
    w.cns = {body = mesh('cns_body', 4), face = mesh('cns_face', 2), hair = mesh('cns_hair', 2)}
    w.eve = obj('eve')
    w.eve.Mesh = comp('eveMesh', w.cns.body)
    w.eve.Mesh.over[1] = obj('world_tint') -- A material another mod set on EVE's body.
    w.eve.Mesh_Face = comp('eveFace', w.cns.face)
    w.eve.SBHair = comp('eveHair', w.cns.hair)
    w.eve.SBPonytail = comp('evePony', mesh('cns_pony', 1))
    w.eve.SBPonytail.vis = false
    w.eve.SBPonytailShort = comp('eveShort', nil)
    w.m = Mirror.new({log = function(s) w.logs[#w.logs + 1] = s end, clock = function() return w.now end,
        eve = function() return w.eve end})
    return w
end
local function has(list, s) for _, x in ipairs(list) do if x == s then return true end end return false end

run('mirror_test', {
    an_uncovered_part_gets_the_pawns_look = function()
        local w = world()
        w.m.tick(w.a, {})
        local b = w.a.MeshBody
        eq(b.SkeletalMesh, w.cns.body, 'the pawn body mesh')
        eq(b:GetMaterial(1).name, 'world_tint', "the pawn's material on its slot")
        eq(b:GetMaterial(0), w.cns.body.mats[0], 'a slot that matches: nothing set')
        eq(has(b.calls, 'mat 0 cns_body:M0'), false)
        eq(w.a.Mesh_Face_Jali.SkeletalMesh, w.cns.face)
        local h = w.a.Mesh_Frindge
        eq(h.SkeletalMesh, w.cns.hair) eq(h:GetPhysicsAsset(), w.eve.SBHair.phys, 'its physics asset')
        eq(h.AnimClass, w.eve.SBHair.AnimClass, 'its AnimClass') eq(h.vis, true)
        same(h.LightingChannels, {bChannel0 = true, bChannel1 = true, bChannel2 = true}, 'all channels lit')
        eq(w.a.Mesh_Ponytail.vis, false, 'no pawn ponytail shown: the studio one hidden')
        eq(w.m.holds('MeshBody'), true) eq(w.m.holds('Mesh_Ponytail'), true)
    end,
    a_shown_short_ponytail_is_copied = function()
        local w = world()
        w.eve.SBPonytailShort.SkeletalMesh = mesh('short', 1)
        w.m.tick(w.a, {})
        eq(w.a.Mesh_Ponytail.SkeletalMesh.name, 'short') eq(w.a.Mesh_Ponytail.vis, true)
    end,
    a_hidden_pawn_hair_hides_the_studio_hair = function()
        local w = world()
        w.eve.SBHair.vis = false
        w.m.tick(w.a, {})
        eq(w.a.Mesh_Frindge.vis, false) eq(w.a.Mesh_Frindge.SkeletalMesh, w.own.hair, 'its mesh kept')
    end,
    materials_are_compared_on_a_mesh_change_and_every_mats_s = function()
        local w = world()
        w.m.tick(w.a, {})
        local b = w.a.MeshBody
        w.eve.Mesh.over[2] = obj('later')
        w.now = Mirror.MATS / 2
        w.m.tick(w.a, {})
        eq(b:GetMaterial(2), w.cns.body.mats[2], 'not compared yet')
        w.now = Mirror.MATS
        w.m.tick(w.a, {})
        eq(b:GetMaterial(2).name, 'later', 'compared')
    end,
    -- A part covered by slots only (an eyes look on the face): the mesh and every other slot mirrored, those slots
    -- left to the look's paint; give_back(a, covered) keeps it held.
    covered_slots_keep_the_looks_paint = function()
        local w = world()
        local eyes = obj('eyes_paint')
        w.a.Mesh_Face_Jali.over[1] = eyes
        w.eve.Mesh_Face.over[0] = obj('world_skin')
        w.m.tick(w.a, {Mesh_Face_Jali = {[1] = true}})
        local f = w.a.Mesh_Face_Jali
        eq(f.SkeletalMesh, w.cns.face, "the pawn's face") eq(f:GetMaterial(0).name, 'world_skin', 'its skin slot')
        eq(f:GetMaterial(1), eyes, 'the eye slot kept')
        w.m.give_back(w.a, {Mesh_Face_Jali = {[1] = true}})
        eq(w.m.holds('Mesh_Face_Jali'), true, 'still held') eq(f.SkeletalMesh, w.cns.face)
    end,
    -- Review of 766834ad: the eyes look's paint on its kept slots is never saved as the studio's own, so after the
    -- look came off the give-back never puts its colour back on the face.
    a_kept_slots_paint_is_never_given_back = function()
        local w = world()
        local eyes = obj('eyes_paint')
        local f = w.a.Mesh_Face_Jali
        f.over[1] = eyes
        w.m.tick(w.a, {Mesh_Face_Jali = {[1] = true}})
        f.over[1] = nil -- The eyes look off: the head gave the slot back.
        w.m.tick(w.a, {})
        w.m.give_back(w.a)
        ok(f:GetMaterial(1) ~= eyes, 'no eyes paint given back')
    end,
    -- The studio's own paint is saved by path: one freed while the mirror held the part (garbage-collected, its pointer
    -- dead) gives the slot its mesh's own material, never the dead object; one still in memory goes back.
    a_freed_own_paint_is_never_given_back = function()
        local w = world()
        local kept, gone = obj('kept_paint'), obj('gone_paint')
        w.a.MeshBody.over[0], w.a.MeshBody.over[2] = kept, gone
        w.m.tick(w.a, {})
        free(gone)
        w.m.give_back(w.a)
        local b = w.a.MeshBody
        eq(b.SkeletalMesh, w.own.body, 'its own mesh') eq(b:GetMaterial(0), kept, 'the live paint back')
        eq(b:GetMaterial(2), w.own.body.mats[2], "the freed one: the mesh's own")
    end,
    -- A dynamic instance named under its component (a subobject path) is looked for in memory, never loaded.
    a_subobject_paint_is_never_loaded = function()
        local w = world()
        local paint = obj('MID_1')
        local at = '/Game/Map.Map:PersistentLevel.Studio.Mesh_Body.MID_1'
        live[at] = paint
        function paint:GetFullName() return 'MaterialInstanceDynamic ' .. at end
        w.a.MeshBody.over[0] = paint
        local Dress = require('closet.dress')
        local resolve = Dress.resolve
        local asked = {}
        Dress.resolve = function(p) asked[#asked + 1] = p; return resolve(p) end
        w.m.tick(w.a, {})
        w.m.give_back(w.a)
        Dress.resolve = resolve
        eq(w.a.MeshBody:GetMaterial(0), paint, 'found in memory')
        for _, p in ipairs(asked) do ok(not p:find(':', 1, true), 'never a load try: ' .. p) end
    end,
    -- The studio face is lit by channel 1 only, the body by 0 and 1 (game check of 9c2aa929): the face takes the
    -- body's channels whatever wears it (covered too), and its own come back with give_back.
    the_face_is_lit_as_the_body = function()
        local w = world()
        local f = w.a.Mesh_Face_Jali
        f.LightingChannels = {bChannel0 = false, bChannel1 = true, bChannel2 = false}
        w.a.MeshBody.LightingChannels = {bChannel0 = true, bChannel1 = true, bChannel2 = false}
        w.m.tick(w.a, {Mesh_Face_Jali = true, MeshBody = true})
        same(f.LightingChannels, {bChannel0 = true, bChannel1 = true, bChannel2 = false}, 'lit as the body')
        w.m.give_back(w.a)
        same(f.LightingChannels, {bChannel0 = false, bChannel1 = true, bChannel2 = false}, 'its own back')
    end,
    a_covered_part_is_given_back = function()
        local w = world()
        local b = w.a.MeshBody
        local own_over = obj('own_over')
        b.over[0] = own_over
        w.m.tick(w.a, {})
        eq(b.SkeletalMesh, w.cns.body)
        w.m.tick(w.a, {MeshBody = true})
        eq(b.SkeletalMesh, w.own.body, 'its own mesh back')
        eq(b:GetMaterial(0), own_over, 'its override back') eq(b:GetMaterial(1), w.own.body.mats[1], 'touched slot cleared')
        eq(w.m.holds('MeshBody'), false)
        local h = w.a.Mesh_Frindge
        w.m.tick(w.a, {Mesh_Frindge = true})
        eq(h.SkeletalMesh, w.own.hair) eq(h.PhysicsAssetOverride, nil, 'no override, as before')
        eq(h:GetPhysicsAsset().name, 'Frindge:phys') eq(h.AnimClass.name, 'Frindge:anim')
        same(h.LightingChannels, {bChannel0 = true, bChannel1 = false, bChannel2 = false}, 'its lighting back')
        local p = w.a.Mesh_Ponytail
        w.m.give_back(w.a)
        eq(p.vis, true, 'the ponytail shown again')
        eq(w.m.holds('Mesh_Ponytail'), false) eq(w.m.holds('Mesh_Face_Jali'), false)
    end,
    a_mesh_sb_put_on_meanwhile_stays = function()
        local w = world()
        local b = w.a.MeshBody
        w.m.tick(w.a, {})
        local sb = mesh('sb_suit', 4)
        b.SkeletalMesh = sb -- SB's re-dress.
        b.calls = {}
        w.m.give_back(w.a)
        eq(b.SkeletalMesh, sb, 'not touched')
        eq(has(b.calls, 'mat 1 nil'), true, 'the slot the mirror set cleared') eq(#b.calls, 1)
    end,
    -- SB put its own hair on meanwhile: only the slots the mirror set get theirs back; the old hair's physics,
    -- AnimClass and visibility never land on the new one; the lighting is given back.
    a_new_hair_keeps_its_own_rig = function()
        local w = world()
        local h = w.a.Mesh_Frindge
        h.PhysicsAssetOverride = obj('own_override')
        w.m.tick(w.a, {})
        local sb = mesh('sb_hair', 2)
        h.SkeletalMesh, h.PhysicsAssetOverride, h.AnimClass = sb, nil, obj('sb_anim') -- SB's preview.
        h.calls = {}
        w.m.tick(w.a, {Mesh_Frindge = true})
        eq(h.SkeletalMesh, sb) eq(h.PhysicsAssetOverride, nil, 'no physics asset set') eq(h.AnimClass.name, 'sb_anim')
        eq(has(h.calls, 'vis true'), false, 'no visibility set')
        same(h.LightingChannels, {bChannel0 = true, bChannel1 = false, bChannel2 = false}, 'its lighting back')
    end,
    -- The mirror hid the studio ponytail (none shown on the pawn); SB puts its own on: shown again, as it was.
    a_ponytail_the_mirror_hid_is_shown_under_a_new_mesh = function()
        local w = world()
        local p = w.a.Mesh_Ponytail
        w.m.tick(w.a, {})
        eq(p.vis, false)
        p.SkeletalMesh = mesh('sb_pony', 1) -- SB's salon preview.
        w.m.tick(w.a, {Mesh_Ponytail = true})
        eq(p.vis, true)
    end,
    -- The saved physics is the override (none here), not the mesh's own asset: no fixed override left after.
    the_saved_physics_is_the_override = function()
        local w = world()
        w.m.tick(w.a, {})
        w.m.give_back(w.a)
        eq(w.a.Mesh_Frindge.PhysicsAssetOverride, nil)
    end,
    -- SB's preview landed between two page reads (the part not covered yet): the mirror never copies over it; the
    -- part is released at once (its slots given back) and left alone for Mirror.WAIT; the next page read covers it.
    a_mesh_sb_put_on_before_the_page_read_is_not_overwritten = function()
        local w = world()
        local b = w.a.MeshBody
        w.m.tick(w.a, {})
        local sb = mesh('sb_suit', 4)
        b.SkeletalMesh = sb -- SB's hover preview.
        w.m.tick(w.a, {})
        eq(b.SkeletalMesh, sb, "SB's preview stays") eq(w.m.holds('MeshBody'), false, 'released')
        eq(b:GetMaterial(1), sb.mats[1], 'the slot the mirror set given back')
        w.now = Mirror.WAIT / 2
        w.m.tick(w.a, {})
        eq(b.SkeletalMesh, sb, 'left alone within WAIT')
        w.now = Mirror.WAIT
        w.m.tick(w.a, {MeshBody = true}) -- The page read: SB's row covers it.
        eq(b.SkeletalMesh, sb)
        w.m.tick(w.a, {}) -- Off SB's row: taken again, and given back to the mesh on now.
        eq(b.SkeletalMesh, w.cns.body)
        w.m.give_back(w.a)
        eq(b.SkeletalMesh, sb, 'the own state saved again from the new mesh')
    end,
    give_back_with_covered_only_gives_those = function()
        local w = world()
        w.m.tick(w.a, {})
        w.m.give_back(w.a, {Mesh_Frindge = true})
        eq(w.m.holds('Mesh_Frindge'), false) eq(w.m.holds('MeshBody'), true)
    end,
    forget_drops_the_state_with_no_engine_call = function()
        local w = world()
        w.m.tick(w.a, {})
        local b = w.a.MeshBody
        b.calls = {}
        w.m.forget()
        eq(w.m.holds('MeshBody'), false)
        w.m.give_back(w.a)
        eq(#b.calls, 0)
    end,
    the_own_state_is_saved_once_a_studio = function()
        local w = world()
        w.m.tick(w.a, {})
        w.m.tick(w.a, {MeshBody = true})
        w.m.tick(w.a, {}) -- Taken again: the saved own state is the first one, not the pawn's.
        w.m.give_back(w.a)
        eq(w.a.MeshBody.SkeletalMesh, w.own.body)
    end,
    a_raise_is_said_once_and_skips_the_part = function()
        local w = world()
        w.a.MeshBody.SetSkeletalMesh = function() error('boom', 0) end
        w.m.tick(w.a, {}) w.m.tick(w.a, {})
        local k = 0
        for _, l in ipairs(w.logs) do if l:find('mesh failed: boom', 1, true) then k = k + 1 end end
        eq(k, 1, 'one line')
        eq(#w.a.MeshBody.calls, 0, 'no material set under the old mesh')
        eq(w.a.Mesh_Frindge.SkeletalMesh, w.cns.hair, 'the other parts go on')
        eq(w.m.holds('MeshBody'), false, 'a failed mesh set holds nothing (sb_body stays free)')
    end,
    a_pawn_material_that_raises_is_no_material = function()
        local w = world()
        w.eve.Mesh.GetMaterial = function(_, i) if i == 2 then error('gone', 0) end return w.cns.body.mats[i] end
        w.m.tick(w.a, {})
        eq(w.a.MeshBody.over[2], false, 'a null override, never the error text')
    end,
    components_are_read_once_a_studio_and_pawn = function()
        local w = world()
        local reads = 0
        local real = w.eve
        w.eve = setmetatable({}, {__index = function(_, k)
            if k == 'GetAddress' or k == 'IsValid' or k == 'type' then return real[k] end
            reads = reads + 1
            return real[k]
        end})
        w.m.tick(w.a, {})
        local first = reads
        w.now = w.now + Mirror.HOT
        w.m.tick(w.a, {})
        ok(first > 0, 'read at the first step')
        eq(reads, first, 'no pawn field read again while the pawn keeps its address')
    end,
    no_pawn_changes_nothing = function()
        local w = world()
        w.eve = nil
        w.m.tick(w.a, {})
        eq(w.m.holds('MeshBody'), false) eq(#w.a.MeshBody.calls, 0)
    end,
})
