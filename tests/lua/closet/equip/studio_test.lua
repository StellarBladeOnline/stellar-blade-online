-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Equipment page's studio part (closet/equip/studio.lua) over a fake BP_Studio_GameMenu_C (its components named as
-- in the probe log), the real closet/dress.lua and a fake head part (closet/head/wear.lua: its studio mapping has its
-- own tests in tests/lua/closet/head/wear_test.lua). show dresses the studio body, each tick undoes SB's re-dress of a
-- component the plan set, the studio paints with its own three painters, a freed or missing studio is never read.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end}

-- The watched components read in turn, one a tick: Mesh_Body, the four head ones, Comrades.SEEN and the
-- comrades' bodies.
local TURN = 12
local function obj(path, fields)
    local o = fields or {}
    o.path = path
    o.alive = true
    o.type = function() return 'UObject' end
    function o:IsValid() return self.alive end
    function o:GetFullName() return 'Class ' .. self.path end
    function o:IsA() return false end
    return o
end
local function mesh(path, n)
    local m = obj(path)
    m.Skeleton = obj('/Game/Art/EVE/Skeleton.Skeleton')
    m.Materials = {}
    for i = 1, n do m.Materials[i] = {MaterialInterface = obj(path .. ':M' .. (i - 1))} end
    return m
end
-- A material with these vector parameter names (as VectorParameterValues lists them) and a parent.
local function mat(path, vecs, parent)
    local m = obj(path)
    m.VectorParameterValues = {}
    for _, n in ipairs(vecs or {}) do m.VectorParameterValues[#m.VectorParameterValues + 1] = {ParameterInfo = {Name = n}} end
    m.Parent = parent
    return m
end
-- A skeletal mesh component (tests/lua/closet/dress_test.lua's): each SetSkeletalMesh counted in w.sets.
local addresses = 0
local function component(w, path, owner)
    local c = obj(path)
    c.hidden, c.mats, c.owner, c.overrides = {}, {}, owner, 0
    addresses = addresses + 1
    c.addr = addresses
    function c:GetAddress() return self.addr end
    function c:SetSkeletalMesh(m)
        w.sets[#w.sets + 1] = self.path .. ' ' .. (m and m.path or 'nil')
        if m == self.SkeletalMesh then return end
        self.SkeletalMesh = m; self.hidden = {}
    end
    function c:SetMaterial(i, m) self.mats[i] = m; self.overrides = math.max(self.overrides, i + 1) end
    c.OverrideMaterials = {ForEach = function(_, f)
        for i = 0, c.overrides - 1 do f(i + 1, {get = function() return c.mats[i] end}) end
    end}
    function c:GetNumMaterials() return self.SkeletalMesh and #self.SkeletalMesh.Materials or 0 end
    function c:GetMaterial(i)
        return self.mats[i] or (self.SkeletalMesh and self.SkeletalMesh.Materials[i + 1].MaterialInterface)
    end
    function c:GetNumLODs() return 1 end
    function c:ShowMaterialSection(i, _, show, lod) self.hidden[lod .. ':' .. i] = not show or nil end
    function c:ShowAllMaterialSections() self.hidden = {} end
    function c:IsMaterialSectionShown(i, lod) return not self.hidden[lod .. ':' .. i] end
    function c:K2_DestroyComponent() self.alive = false end
    -- The mirror's calls (closet/equip/mirror.lua): visibility, physics asset, AnimClass, lighting channels.
    c.vis, c.LightingChannels = true, {bChannel0 = true, bChannel1 = false, bChannel2 = false}
    function c:IsVisible() return self.vis end
    function c:SetVisibility(b) self.vis = b end
    function c:GetPhysicsAsset() return self.phys end
    function c:SetPhysicsAsset(x) self.phys = x end
    function c:SetAnimClass(x) self.AnimClass = x end
    function c:SetLightingChannels(a, b, d) self.LightingChannels = {bChannel0 = a, bChannel1 = b, bChannel2 = d} end
    return c
end

local LEVEL = '/Game/Art/BG/WorldMap/Level_P/E04.E04:PersistentLevel.'
local OWN = '/Game/Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29.CH_P_EVE_29' -- The studio body's own mesh.
local SB_SUIT = '/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09' -- SB's re-dress.
local SB_HAIR = '/Game/Art/Character/PC/00_HR/EVE_HR_01/EVE_HR_01.EVE_HR_01' -- Mesh_Frindge's own.
local SUIT, HAIR, EAR = '/Game/P/V1.V1', '/Game/H/Hair.Hair', '/Game/E/Ear.Ear'
-- Lily's studio body mesh on her Clothes list [game log 30 Nov 2026 18:36:12]; a Lily pack outfit's mesh.
local LILY_OWN = '/Game/Art/Character/NPC/CH_NPC_Lily_02/CH_NPC_Lily_02_TypeB.CH_NPC_Lily_02_TypeB'
local LSUIT = '/Game/L/Lily.Lily'
-- Her skin's parent [game log 30 Nov 2026: MI_NPC_Lilly_Body_01 parent MA_Skin_EVE].
local SKIN_PARENT = '/Game/Art/Character/Common/MA_Skin_EVE.MA_Skin_EVE'
local MESH = {['h.hair'] = HAIR, ['e.ear'] = EAR, ['m.mask'] = EAR}
local SLOT_PART = {Hair = 'SBHair', EarringL = 'SBAccSlot1', Eyes = 'Mesh_Face'}

local function item(id, slot, path, character)
    return {UniqueFitID = id, DisplayName = id, Slot = slot, File = '~mods\\P\\p.dekcns.json', CharacterID = character,
        Variants = {{Mesh = path, HiddenMats = {}}}, UserConfigs = {MaterialToggles = {}}}
end

-- The fake head part: it wears each choice on the studio component its names map gives (Hair on Mesh_Frindge,
-- EarringL on Mesh_Acc1) and lists them in parts. Eyes is colour only (closet/head/wear.lua): no mesh put on, its
-- part on the face's mesh at the wear with its eye slot 1. Each wear counted in h.wears.
local function fake_head(w)
    -- closet/head/wear.lua's rigged slots (only with w.rigged: the checks of the named physics asset) and the game's
    -- physics asset name for a mesh with none.
    return {rigged = function(slot) return w.rigged == true and (slot == 'Hair' or slot == 'EarringL') end,
        named_physics = function(path)
            local dir, name = (path or ''):match('^(.*)/([^/]+)%.[^/]*$')
            return dir and dir .. '/' .. name .. '_PhysicsAsset.' .. name .. '_PhysicsAsset' or nil
        end,
        -- The ponytail collision the game names from the body's mesh.
        body_collision = function(body)
            local dir, name = (body.SkeletalMesh.path or ''):match('^(.*)/([^/]+)%.[^/]*$')
            return dir and dir .. '/' .. name .. '_PonytailPhysicsAsset.' .. name .. '_PonytailPhysicsAsset' or nil
        end,
        new = function(o)
        local h = {o = o, list = {}, ticks = 0, wears = 0, at = {}}
        w.head = h
        local function target(c) local a = o.her(); return a and a[o.names[SLOT_PART[c.slot]]] end
        function h.wear(list)
            h.list, h.wears = list or {}, h.wears + 1
            for _, c in ipairs(h.list) do
                local comp = target(c)
                if not comp then return nil, 'no studio' end
                if c.slot == 'Eyes' then h.at[c.fit] = comp.SkeletalMesh and comp.SkeletalMesh.path
                else comp:SetSkeletalMesh(w.assets[MESH[c.fit]]) end
            end
            return true
        end
        function h.parts()
            local out = {}
            for _, c in ipairs(h.list) do
                local eyes = c.slot == 'Eyes'
                if eyes and h.no_eyes then goto next end -- Not worn: another face than her own.
                -- h.wrap: a new wrapper at each read, as UE4SS gives (told only by its address).
                local t = target(c)
                if h.wrap and t then t = setmetatable({}, {__index = t}) end
                out[#out + 1] = {c = t, fit = c.fit, mesh = eyes and h.at[c.fit] or MESH[c.fit],
                    slots = eyes and {[1] = 'Eyes'} or {}, head = true}
                ::next::
            end
            return out
        end
        function h.give_back() h.list = {}; return true end
        function h.line() return '' end
        function h.restore() end
        function h.tick() h.ticks = h.ticks + 1 end
        function h.stop() h.list = {} end
        function h.applied() return 0 end
        return h
    end}
end

-- The fake options, colour and shape layers: each painter counted, each paint recorded {layer, parts, again}.
local function layers(w)
    local L = {made = {options = 0, colour = 0, lily = 0, adam = 0, shape = 0}, paints = {}, ticks = 0}
    -- Each paint names its painter: 'colour1' EVE's, 'lily1' Lily's (her own palette), 'options2' Lily's options.
    L.answers = {owns = function() return false end, holds = function() return false end, shaped = function() end}
    local function painter(name)
        return function(given)
            L.made[name] = L.made[name] + 1
            L[name .. '_given'] = L[name .. '_given'] or given
            local id = name .. L.made[name]
            local paint = function(parts, again)
                L.paints[#L.paints + 1] = {layer = name, painter = id, parts = parts, again = again}
                return 0
            end
            if name == 'options' then return paint, L.answers end
            return paint
        end
    end
    local function tick() L.ticks = L.ticks + 1 end
    L.options = {painter = painter('options'), tick = tick, toggles = function() end}
    L.colour = {painter = painter('colour'), tick = tick}
    L.lily = {painter = painter('lily'), tick = tick} -- Lily's own palette (wiring.lua's second closet/colour.lua).
    L.adam = {painter = painter('adam'), tick = tick} -- Adam's own palette.
    L.shape = {painter = painter('shape'), tick = tick}
    return L
end

local function actor(w, name)
    local s = obj(LEVEL .. name)
    s.StudioTag = {ToString = function() return 'GameMenu' end} -- FName.
    s.comps = {}
    local function add(field, cname, mesh_path)
        local c = component(w, s.path .. '.' .. cname, s)
        if mesh_path then c.SkeletalMesh = w.assets[mesh_path] end
        s[field] = c
        s.comps[#s.comps + 1] = c
    end
    add('MeshBody', 'Mesh_Body', OWN) -- [V pass2] MeshBody +0x358, the default subobject Mesh_Body.
    add('Mesh_Frindge', 'Mesh_Frindge', SB_HAIR)
    add('Mesh_Ponytail', 'Mesh_Ponytail')
    add('Mesh_Acc1', 'Mesh_Acc1')
    add('Lily_Mesh_Body', 'Lily_Mesh_Body', LILY_OWN) -- [game log 30 Nov 18:36:12: Lily_Mesh_Body wears it].
    function s:K2_GetComponentsByClass() return {table.unpack(self.comps)} end
    function s:AddComponentByClass() error('the studio adds no mesh (parts=false)') end
    return s
end

-- A world with the studio s1, the pack suit, hair and earring, and a Studio over them. o: overrides for Studio.new.
local function world(o)
    local w = {assets = {}, log = {}, sets = {}, now = 100}
    for _, p in ipairs({OWN, SB_SUIT, SB_HAIR, SUIT, HAIR, EAR, LILY_OWN, LSUIT}) do w.assets[p] = mesh(p, 4) end
    StaticFindObject = function(path)
        if path:find('^/Game/') then return w.assets[path] end
        return obj(path)
    end
    LoadAsset = function() end
    FName = function(s) return s end
    package.loaded['core.unreal'] = nil
    package.loaded['closet.dress'] = nil
    package.loaded['closet.head.wear'] = fake_head(w)
    package.loaded['closet.equip.studio'] = nil
    require('closet.dress').log = function(m) w.gone_said = (w.gone_said or '') .. m .. '\n' end
    local Fits = require('closet.fits')
    Fits.use({['p.suit'] = item('p.suit', 'FullOutfit', SUIT), ['h.hair'] = item('h.hair', 'Hair', HAIR),
        ['e.ear'] = item('e.ear', 'EarringL', EAR), ['l.suit'] = item('l.suit', 'FullOutfit', LSUIT, 'LILY'),
        ['a.suit'] = item('a.suit', 'FullOutfit', LSUIT, 'ADAM'), ['v.suit'] = item('v.suit', 'FullOutfit', SUIT,
            'EVE'), ['hp.suit'] = item('hp.suit', 'FullOutfit', SUIT), ['m.mask'] = item('m.mask', 'EarringL', EAR),
        ['y.eyes'] = item('y.eyes', 'Eyes'),
        ['t.tail'] = item('t.tail', 'Ponytail', HAIR)})
    local F = require('closet.fits')
    F.get('hp.suit').HidePonytail = true -- A suit whose row hides the ponytail (the mirror's Mesh_Ponytail rule).
    F.get('m.mask').Role = 'head' -- A head fit's piece outside Face and Eyes (the mirror's Mesh_Face_Jali rule).
    w.s1 = actor(w, 'BP_Studio_GameMenu_2')
    w.found = w.s1
    w.finds = 0
    w.L = layers(w)
    local args = {log = function(m) w.log[#w.log + 1] = m end, fits = Fits, options = w.L.options,
        colour = w.L.colour, lily_colour = w.L.lily, colours = {adam = w.L.adam}, shape = w.L.shape, toggles = function() end, packs = function() end,
        find = function() w.finds = w.finds + 1; return w.found end, clock = function() return w.now end}
    for k, v in pairs(o or {}) do args[k] = v end
    local Studio = require('closet.equip.studio')
    -- Every painter's first paint in one tick (a_new_looks_painters_run_one_a_tick checks the split).
    Studio.SPLIT = (o and o.split) == true
    w.studio = Studio.new(args)
    return w
end
local function done(f)
    return function()
        local good, why = pcall(f)
        require('closet.fits').use(nil)
        package.loaded['closet.head.wear'] = nil
        ok(good, why)
    end
end
local function path(c) return c.SkeletalMesh and c.SkeletalMesh.path end
local function count(w, needle)
    local n = 0
    for _, l in ipairs(w.log) do if l:find(needle, 1, true) then n = n + 1 end end
    return n
end
-- EVE's painters' paints (not Lily's: options2, lily1).
local function eves(w)
    local out = {}
    for _, p in ipairs(w.L.paints) do if p.painter:sub(-1) == '1' and p.layer ~= 'lily' then out[#out + 1] = p end end
    return out
end
local function by(w, painter)
    local out = {}
    for _, p in ipairs(w.L.paints) do if p.painter == painter then out[#out + 1] = p end end
    return out
end
-- World EVE in another mod's look (CNS): her body, face and hair meshes, none of them a fit's; w.s1 gets a
-- Mesh_Face_Jali. The studio is made with eve= this pawn.
local CNS_BODY, CNS_FACE, CNS_HAIR = '/Game/CNS/Body.Body', '/Game/CNS/Face.Face', '/Game/CNS/Hair.Hair'
local CNS_PONY, CNS_BODY2 = '/Game/CNS/Pony.Pony', '/Game/CNS/Body2.Body2'
local SB_FACE = '/Game/Art/Character/PC/EVE_Face/EVE_Face.EVE_Face'
local function cns_world(o)
    local w
    o = o or {}
    o.eve = function() return w.eve end
    w = world(o)
    for _, x in ipairs({CNS_BODY, CNS_FACE, CNS_HAIR, CNS_PONY, CNS_BODY2, SB_FACE}) do w.assets[x] = mesh(x, 4) end
    w.s1.Mesh_Face_Jali = component(w, w.s1.path .. '.Mesh_Face_Jali', w.s1)
    w.s1.Mesh_Face_Jali.SkeletalMesh = w.assets[SB_FACE]
    w.eve = obj('/Game/EVE.EVE')
    local function part(field, p)
        local c = component(w, 'eve.' .. field, w.eve)
        c.SkeletalMesh = p and w.assets[p]
        w.eve[field] = c
    end
    part('Mesh', CNS_BODY) part('Mesh_Face', CNS_FACE) part('SBHair', CNS_HAIR) part('SBPonytail') part('SBPonytailShort')
    return w
end
-- n studio ticks, each Mirror.HOT s apart.
local function ticks(w, n)
    for _ = 1, n do w.studio.tick(); w.now = w.now + require('closet.equip.mirror').HOT end
end
-- The studio parts' own state after a give-back (cns_world's studio, mirrored before).
local function own_again(w, why)
    eq(path(w.s1.MeshBody), OWN, why .. ': its own body') eq(path(w.s1.Mesh_Frindge), SB_HAIR, why .. ': its own hair')
    eq(path(w.s1.Mesh_Face_Jali), SB_FACE, why .. ': its own face') eq(w.s1.Mesh_Ponytail.vis, true, why .. ': ponytail shown')
    same(w.s1.Mesh_Frindge.LightingChannels, {bChannel0 = true, bChannel1 = false, bChannel2 = false}, why .. ': lighting')
end
local SUIT_LOOK, HAIR_LOOK, EAR_LOOK = {{fit = 'p.suit'}}, {{fit = 'h.hair', slots = {'Hair'}}},
    {{fit = 'e.ear', slots = {'EarringL'}}}

run('studio_test', {
    -- SB's own look (show(nil)) with the page asking for the mirror: world EVE's body, face and hair on the studio.
    -- Before the ask the studio is not even looked for.
    show_nil_with_the_mirror_copies_body_face_and_hair = done(function()
        local w = cns_world()
        ok(w.studio.show(nil))
        ticks(w, 2)
        eq(w.finds, 0, 'no mirror asked: no walk') eq(path(w.s1.MeshBody), OWN)
        w.studio.mirror(true, nil)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), CNS_BODY, "world EVE's body") eq(path(w.s1.Mesh_Face_Jali), CNS_FACE, 'her face')
        eq(path(w.s1.Mesh_Frindge), CNS_HAIR, 'her hair') eq(w.s1.Mesh_Ponytail.vis, false, 'no ponytail shown: hidden')
        same(w.s1.Mesh_Frindge.LightingChannels, {bChannel0 = true, bChannel1 = true, bChannel2 = true}, 'hair lit')
        w.studio.mirror(false)
        eq(path(w.s1.MeshBody), OWN, 'the page down: its own body back') eq(path(w.s1.Mesh_Frindge), SB_HAIR)
        eq(path(w.s1.Mesh_Face_Jali), SB_FACE) eq(w.s1.Mesh_Ponytail.vis, true)
    end),
    -- A hair look: the closet hair stays on Mesh_Frindge (the mirror's copy given back before it goes on), the body
    -- and the face are world EVE's.
    a_hair_look_keeps_the_closet_hair_and_mirrors_the_body = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 1)
        eq(path(w.s1.Mesh_Frindge), CNS_HAIR)
        ok(w.studio.show(HAIR_LOOK))
        ticks(w, 3)
        eq(path(w.s1.Mesh_Frindge), HAIR, 'the closet hair') eq(path(w.s1.MeshBody), CNS_BODY, "world EVE's body")
        eq(path(w.s1.Mesh_Face_Jali), CNS_FACE)
        for _, x in ipairs(by(w, 'colour1')) do
            for _, part in ipairs(x.parts) do ok(part.c ~= w.s1.MeshBody, 'the mirrored body is not stock-painted') end
        end
    end),
    -- A suit look takes MeshBody: the mirror's copy is given back before the dress reads the studio's own body, so
    -- the look's give-back puts SB's own body on, never world EVE's copy; the mirror takes it again after.
    a_suit_look_reads_the_studios_own_body = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 1)
        eq(path(w.s1.MeshBody), CNS_BODY)
        ok(w.studio.show(SUIT_LOOK))
        eq(path(w.s1.MeshBody), SUIT, 'the look on')
        ticks(w, 2)
        eq(path(w.s1.MeshBody), SUIT, 'the mirror leaves it')
        ok(w.studio.show(nil))
        eq(path(w.s1.MeshBody), OWN, "the studio's own body back")
        ticks(w, 1)
        eq(path(w.s1.MeshBody), CNS_BODY, 'mirrored again')
    end),
    -- SB's suit row hovered (slots FullOutfit): MeshBody is SB's, the mirror's copy given back and SB's preview left
    -- alone; off SB's row the mirror takes it again.
    an_sb_suit_preview_leaves_the_body_to_sb = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 1)
        eq(path(w.s1.MeshBody), CNS_BODY)
        w.studio.mirror(true, {'FullOutfit'})
        ticks(w, 1)
        eq(path(w.s1.MeshBody), OWN, 'given back') eq(path(w.s1.Mesh_Frindge), CNS_HAIR, 'the hair still mirrored')
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's preview of the row.
        ticks(w, 3)
        eq(path(w.s1.MeshBody), SB_SUIT, "SB's preview stays")
        w.studio.mirror(true, nil)
        ticks(w, 1)
        eq(path(w.s1.MeshBody), CNS_BODY, 'off the row: mirrored again')
    end),
    -- World EVE wears a fit's mesh (the closet's world look): sb_body never takes the mirror's copy for a fit of ours
    -- left on Mesh_Body, so no SB suit is put back over it.
    sb_body_does_not_fight_the_mirror = done(function()
        local w = cns_world()
        w.eve.Mesh.SkeletalMesh = w.assets[SUIT]
        w.studio.actor() w.studio.tick() -- SB's suit (its own CH_P_EVE_29) read on Mesh_Body.
        w.studio.mirror(true, nil)
        ticks(w, 6)
        eq(path(w.s1.MeshBody), SUIT, "world EVE's fit mesh stays")
        eq(count(w, "SB's own suit back"), 0, 'no SB suit put back')
        local n = 0
        for _, l in ipairs(w.sets) do if l:find('Mesh_Body ', 1, true) then n = n + 1 end end
        eq(n, 1, 'one SetSkeletalMesh: no fight')
    end),
    -- SB's hair row or the salon's SB tile (Rows.SLOTS.hair: PonytailShort is in no slot group): the hair parts are
    -- SB's, the body stays world EVE's.
    an_sb_hair_preview_leaves_the_body_mirrored = done(function()
        local w = cns_world()
        w.studio.mirror(true, require('closet.equip.rows').SLOTS.hair)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), CNS_BODY, 'the body mirrored') eq(path(w.s1.Mesh_Frindge), SB_HAIR, "the hair SB's")
        eq(w.s1.Mesh_Ponytail.vis, true, "the ponytail SB's")
    end),
    -- SB's previewed slots: Glasses takes the face, Hair the hair; the rest mirrored.
    sb_glasses_and_hair_previews_take_their_parts = done(function()
        local w = cns_world()
        w.studio.mirror(true, {'Glasses'})
        ticks(w, 2)
        eq(path(w.s1.Mesh_Face_Jali), SB_FACE, "Glasses: the face SB's") eq(path(w.s1.Mesh_Frindge), CNS_HAIR)
        w.studio.mirror(true, {'Hair'})
        ticks(w, 2)
        eq(path(w.s1.Mesh_Frindge), SB_HAIR, "Hair: the hair SB's") eq(path(w.s1.Mesh_Face_Jali), CNS_FACE)
        eq(path(w.s1.MeshBody), CNS_BODY)
    end),
    -- characters' fit mode owns the body: the mirror never writes on MeshBody.
    the_fit_mode_body_is_not_mirrored = done(function()
        local fol
        local w = cns_world({stage_body = function(a) return fol and a == fol.owner and fol or nil end})
        fol = component(w, w.s1.path .. '.SBOFit_1', w.s1)
        fol.SkeletalMesh = w.assets[LILY_OWN]
        w.studio.mirror(true, nil)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), OWN, 'MeshBody untouched') eq(path(fol), LILY_OWN, 'the follower untouched')
        eq(path(w.s1.Mesh_Frindge), CNS_HAIR, 'the hair mirrored')
    end),
    -- A suit whose row hides the ponytail: world EVE's ponytail is not mirrored onto the studio.
    a_hide_ponytail_suit_keeps_the_ponytail = done(function()
        local w = cns_world()
        w.eve.SBPonytail.SkeletalMesh = w.assets[CNS_PONY] -- Shown on world EVE.
        w.studio.mirror(true, nil)
        ok(w.studio.show({{fit = 'hp.suit'}}))
        ticks(w, 3)
        ok(path(w.s1.Mesh_Ponytail) ~= CNS_PONY, 'not mirrored') eq(path(w.s1.Mesh_Frindge), CNS_HAIR)
    end),
    -- A head fit (Role head) in another head slot: its pieces may go on Mesh_Face, so the face is not mirrored.
    a_head_fit_keeps_the_face = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ok(w.studio.show({{fit = 'm.mask', slots = {'EarringL'}}}))
        ticks(w, 3)
        eq(path(w.s1.Mesh_Face_Jali), SB_FACE, 'the face left to the look') eq(path(w.s1.MeshBody), CNS_BODY)
    end),
    -- An eyes look is colour only: world EVE's face (and its skin tint) mirrored but the eye slot, which keeps the
    -- look's paint; the face's new mesh is no reason to wear the look again.
    an_eyes_look_mirrors_the_face_but_its_eye_slot = done(function()
        local w = cns_world()
        w.eve.Mesh_Face:SetMaterial(0, obj('/Game/World.Tinted')) -- Another mod's skin tint on world EVE's face.
        w.studio.mirror(true, nil)
        ok(w.studio.show({{fit = 'y.eyes', slots = {'Eyes'}}}))
        local paint = obj('/Game/Eyes.Paint')
        w.s1.Mesh_Face_Jali:SetMaterial(1, paint) -- The options layer's eye paint.
        local wears = w.head.wears
        ticks(w, 12)
        local f = w.s1.Mesh_Face_Jali
        eq(path(f), CNS_FACE, "world EVE's face") eq(f:GetMaterial(0).path, '/Game/World.Tinted', 'its tint')
        eq(f:GetMaterial(1), paint, 'the eye slot keeps the paint') eq(w.head.wears, wears, 'not worn again')
    end),
    -- Review of 766834ad: UE4SS gives a new wrapper at each read; the mirrored face is told by its address, so an
    -- eyes look is never worn again each tick.
    an_eyes_look_face_told_by_its_address = done(function()
        local w = cns_world()
        w.head.wrap = true
        w.studio.mirror(true, nil)
        ok(w.studio.show({{fit = 'y.eyes', slots = {'Eyes'}}}))
        ticks(w, 6)
        w.head.at['y.eyes'] = '/Game/Own/Face.Face' -- Worn on her own face; the mirror shows world EVE's.
        local wears = w.head.wears
        ticks(w, 12)
        eq(w.head.wears, wears, 'not worn again')
    end),
    -- The eyes not worn on the studio (its face not her own): no eye slot to keep, the face mirrored whole.
    an_eyes_look_not_worn_mirrors_the_whole_face = done(function()
        local w = cns_world()
        w.head.no_eyes = true
        w.studio.mirror(true, nil)
        ok(w.studio.show({{fit = 'y.eyes', slots = {'Eyes'}}}))
        ticks(w, 12)
        eq(path(w.s1.Mesh_Face_Jali), CNS_FACE, "world EVE's face")
    end),
    -- A look Dress.plan cannot plan: every part it may take is left to it (the mirror's copies given back).
    an_unplanned_look_takes_every_part = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), CNS_BODY)
        w.studio.show({{fit = 'no.such'}})
        own_again(w, 'no plan')
    end),
    -- forget (a tab change) and stop (sbo off) give the mirror's parts back while the studio lives.
    forget_gives_the_mirrors_parts_back = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), CNS_BODY)
        w.studio.forget()
        own_again(w, 'forget')
    end),
    stop_gives_the_mirrors_parts_back = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 2)
        eq(path(w.s1.MeshBody), CNS_BODY)
        w.studio.stop()
        own_again(w, 'stop')
    end),
    -- stop under a look of ours: the mirror's body given back before the dress stops (its give-back reads the studio).
    stop_under_a_look_gives_the_body_back = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ok(w.studio.show(HAIR_LOOK))
        ticks(w, 3)
        eq(path(w.s1.MeshBody), CNS_BODY)
        local at_stop
        local stop = w.head.stop
        w.head.stop = function() at_stop = path(w.s1.MeshBody); return stop() end
        w.studio.stop()
        eq(at_stop, OWN, 'given back before the dress stops')
        eq(path(w.s1.MeshBody), OWN, 'its own body') eq(path(w.s1.Mesh_Face_Jali), SB_FACE, 'its own face')
    end),
    -- The mirror steps at most once a Mirror.HOT s; a change of the covered slots steps at the next tick.
    the_mirror_steps_once_a_hot_and_at_once_on_a_change = done(function()
        local w = cns_world()
        local HOT = require('closet.equip.mirror').HOT
        w.studio.mirror(true, nil)
        w.studio.tick()
        eq(path(w.s1.MeshBody), CNS_BODY)
        w.eve.Mesh.SkeletalMesh = w.assets[CNS_BODY2] -- World EVE changes.
        w.now = w.now + HOT / 2
        w.studio.tick()
        eq(path(w.s1.MeshBody), CNS_BODY, 'within HOT: no step')
        w.now = w.now + HOT / 2
        w.studio.tick()
        eq(path(w.s1.MeshBody), CNS_BODY2, 'after HOT: stepped')
        w.studio.mirror(true, {'FullOutfit'})
        w.studio.tick() -- No clock advance.
        eq(path(w.s1.MeshBody), OWN, 'the covered set changed: given back at once')
    end),
    -- While the mirror holds MeshBody the stock paint stays off (world EVE's materials carry her colours): one empty
    -- paint gives a stock tint back; the page down paints the stock look again.
    the_stock_paint_is_skipped_while_the_mirror_holds_the_body = done(function()
        local w = cns_world()
        w.studio.mirror(true, nil)
        ticks(w, 4)
        local p = by(w, 'colour1')
        eq(#p, 1, 'one paint') eq(#p[1].parts, 0, 'the empty paint') eq(p[1].again, true)
        w.studio.mirror(false)
        ticks(w, TURN + 1) -- Its own body back, seen within one turn of the watched meshes.
        p = by(w, 'colour1')
        ok(#p[#p].parts > 0, 'the stock look painted again')
    end),
    -- Warm loads a fit's assets one a call; true once all are in and it loaded none.
    warm_loads_one_asset_a_call = done(function()
        local w = world()
        local loads = {}
        local f = require('closet.fits').get('h.hair')
        f.PhysicsAsset = '/Game/P/Hair_Phys.Hair_Phys'
        f.AnimationBP = '/Game/P/Hair_AnimBP.Hair_AnimBP_C'
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        LoadAsset = function(p)
            loads[#loads + 1] = p
            w.assets[p] = p == HAIR and kept or mesh(p, 1)
        end
        f.Materials = {'/Game/P/Hair_M0.Hair_M0'}
        -- Measured in game (warm 175-192 ms in one frame): the materials first, the mesh last, each missing one
        -- looked up once (no second find before its load).
        local finds = 0
        local find = StaticFindObject
        StaticFindObject = function(p) finds = finds + 1; return find(p) end
        eq(w.studio.warmed('h.hair'), false)
        eq(w.studio.warm('h.hair'), false) same(loads, {'/Game/P/Hair_M0.Hair_M0'}, 'a material first, alone')
        eq(finds, 2, 'one find before the load, one after it')
        eq(w.studio.warm('h.hair'), false) eq(loads[2], '/Game/P/Hair_Phys.Hair_Phys', 'the physics asset')
        eq(w.studio.warm('h.hair'), false) eq(loads[3], '/Game/P/Hair_AnimBP.Hair_AnimBP', "the AnimBP's package")
        eq(w.studio.warm('h.hair'), false) eq(loads[4], HAIR, 'the mesh last')
        eq(w.studio.warmed('h.hair'), true, 'the last one loaded: all in')
        eq(w.studio.warm('h.hair'), true) eq(#loads, 4, 'all in: no load')
        eq(w.studio.warm('p.suit'), true) eq(#loads, 4, 'a fit already in memory: true at once')
        StaticFindObject = find
    end),
    -- Measured in game (warm 69-70 ms, one synchronous LoadAsset): with a studio the rested fit's missing assets
    -- are asked through the async LoadAsset in one call, no synchronous load; the fit is warmed once each path is in
    -- with its AsyncLoading flag gone. A call that raises, or paths not in after ASYNC_WAIT s, fall back to one load a
    -- frame; each route is logged.
    warm_asks_async_loads_and_waits_for_them = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local f = require('closet.fits').get('h.hair')
        f.Materials = {'/Game/P/Hair_M0.Hair_M0'}
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        local sync, asked, loading = {}, {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p, a, uuid)
            asked[#asked + 1] = {p = p, a = a, uuid = uuid}
            w.assets[p] = p == HAIR and kept or mesh(p, 1) -- In memory at once, still loading.
            loading[p] = true
        end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false)
        eq(#sync, 0, 'no synchronous load') eq(#asked, 2, 'the material and the mesh asked')
        eq(asked[1].a, w.s1, 'the studio as world context and target') ok(asked[2].uuid ~= asked[1].uuid, 'unique UUIDs')
        eq(count(w, 'studio: warm async: 2 of 2 paths asked for h.hair'), 1)
        eq(w.studio.warm('h.hair'), false, 'still loading: no wear') eq(w.studio.warmed('h.hair'), false)
        loading['/Game/P/Hair_M0.Hair_M0'] = nil
        eq(w.studio.warm('h.hair'), false, 'the mesh still loading')
        loading[HAIR] = nil
        eq(w.studio.warm('h.hair'), true, 'all in') eq(w.studio.warmed('h.hair'), true)
        eq(count(w, 'studio: warm async done in'), 1) eq(#sync, 0, 'never a synchronous load')
        f.Materials = nil
        -- A weapon is no fit: its record is handed in (closet/equip/page.lua's Weapons page).
        eq(w.studio.warm('weapon:x:1', {Mesh = '/Game/W/X.X'}), false)
        eq(asked[#asked].p, '/Game/W/X.X', "the weapon's mesh asked") eq(#sync, 0)
        loading['/Game/W/X.X'] = nil
        eq(w.studio.warm('weapon:x:1', {Mesh = '/Game/W/X.X'}), true) eq(w.studio.warmed('weapon:x:1'), true)
    end),
    -- Measured in game (10 frames of 104 to 290 ms, each the first rest on a preview only row as Lily): characters put
    -- her neck band and her skin materials on the look in the frame after its wear, loaded there. The warm asks
    -- characters for them once the mesh is in (o.stage_beside), then asks them async too. The look waits for them.
    warm_waits_for_what_characters_put_beside_the_look = done(function()
        local SKIN, BAND, given = '/Game/S/Skin.Skin', '/Game/S/Band.Band', {}
        local w = world({stage_beside = function(a, m, mats)
            given[#given + 1] = {a = a, mesh = m, mats = mats}
            return {BAND, SKIN}
        end})
        local Studio = require('closet.equip.studio')
        local f = require('closet.fits').get('h.hair')
        f.Materials = {'/Game/P/Hair_M0.Hair_M0'}
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        local sync, asked, loading = {}, {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p)
            asked[#asked + 1] = p
            w.assets[p] = p == HAIR and kept or mesh(p, 1)
            loading[p] = true
        end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false) eq(#given, 0, 'not before the mesh is in')
        loading = {}
        eq(w.studio.warm('h.hair'), false, 'its own assets in: the others asked') eq(w.studio.warmed('h.hair'), false)
        eq(#given, 1) eq(given[1].a, w.s1) eq(given[1].mesh, HAIR) eq(given[1].mats, f.Materials)
        same(asked, {'/Game/P/Hair_M0.Hair_M0', HAIR, BAND, SKIN})
        eq(w.studio.warm('h.hair'), false, 'still loading')
        loading = {}
        eq(w.studio.warm('h.hair'), true) eq(w.studio.warmed('h.hair'), true) eq(w.studio.warm('h.hair'), true)
        eq(#given, 1, 'asked once a fit') eq(#sync, 0, 'never a synchronous load')
        -- A fit already in memory waits for them too.
        w.assets[SKIN] = nil
        eq(w.studio.warm('p.suit'), false) eq(#given, 2) eq(asked[#asked], SKIN)
        loading = {}
        eq(w.studio.warm('p.suit'), true)
        -- characters off (its stub answers nil), a raise: the closet's own assets alone.
        for _, answer in ipairs({function() return nil end, function() error('off') end}) do
            w = world({stage_beside = answer})
            w.studio.actor()
            eq(w.studio.warm('p.suit'), true)
        end
        f.Materials = nil
    end),
    -- Game test of 8d4f40acc (19:50:46-48, SB.Earring_010): the rested row's warm found every path in memory (nothing
    -- asked), the collector freed them before Enter and the head wear loaded them on the game thread. warmed(fit)
    -- stays the rest's cheap check; warmed(fit, true) reads each path again: one freed drops the warm (one line), so
    -- the next warm asks it async. A path in Dress.LATE is not asked for.
    warmed_now_asks_again_for_an_asset_freed_since_its_warm = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local MAT = '/Game/P/Hair_M0.Hair_M0'
        require('closet.fits').get('h.hair').Materials = {MAT}
        w.assets[MAT] = mesh(MAT, 1)
        local sync, asked = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        Studio.done_loading = function() return true end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), true, 'all in memory: nothing asked') eq(#asked, 0)
        eq(w.studio.warmed('h.hair', true), true, 'still in')
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil -- The collector freed the mesh.
        eq(w.studio.warmed('h.hair'), true, "the rest's check reads no path")
        eq(w.studio.warmed('h.hair', true), false, "the wear's check: freed")
        eq(count(w, 'studio: ' .. HAIR .. ' of h.hair was freed since its warm: asked again before the wear'), 1)
        eq(w.studio.warmed('h.hair'), false, 'the warm dropped')
        eq(w.studio.warm('h.hair'), false) same(asked, {HAIR}, 'asked async again, alone')
        w.assets[HAIR] = kept
        eq(w.studio.warm('h.hair'), true) eq(w.studio.warmed('h.hair', true), true)
        w.assets[MAT] = nil
        require('closet.dress').LATE[MAT] = true -- Not in after its async wait.
        eq(w.studio.warmed('h.hair', true), true, 'a path in Dress.LATE: not asked for')
        eq(#sync, 0, 'never a synchronous load')
        -- A named physics asset whose mesh has its own: the wear never resolves it, so it is not asked for.
        local NAMED = '/Game/E/Ear_PhysicsAsset.Ear_PhysicsAsset'
        w.rigged = true
        w.assets[EAR].PhysicsAsset = obj('/Game/E/Own_Phys.Own_Phys')
        Studio.load_async = function(p) asked[#asked + 1] = p end
        eq(w.studio.warm('e.ear'), true, 'the mesh in with its own: not waited for')
        eq(asked[#asked], NAMED, 'the named one asked')
        eq(w.studio.warmed('e.ear', true), true, 'its mesh has its own: the named one not asked for')
        w.assets[EAR].PhysicsAsset = nil
        eq(w.studio.warmed('e.ear', true), false, 'its mesh has none: the named one asked again')
        eq(#sync, 0)
    end),
    -- Game test of 86a9b4bcb (wear 100 ms with 'Asset loaded' twice after 'studio: warm async done' for a stock
    -- earring): the head wear resolves a rigged slot's physics asset by the game's name when its mesh has none. The
    -- warm asks it too. It waits for it only until the mesh is in with a physics asset of its own.
    warm_asks_a_rigged_slots_named_physics_asset = done(function()
        local w = world()
        w.rigged = true
        local Studio = require('closet.equip.studio')
        local NAMED = '/Game/E/Ear_PhysicsAsset.Ear_PhysicsAsset'
        local kept = w.assets[EAR]
        w.assets[EAR] = nil
        local sync, asked, loading = {}, {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p)
            asked[#asked + 1] = p
            if p == EAR then w.assets[p], loading[p] = kept, true end -- The named one is not in this game.
        end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        w.studio.actor()
        eq(w.studio.warm('e.ear'), false) same(asked, {NAMED, EAR}, 'the named physics asset asked with the mesh')
        eq(w.studio.warm('e.ear'), false, 'the mesh still loading')
        loading[EAR] = nil
        w.assets['/Game/E/Ear_PhysicsAsset'] = obj('/Game/E/Ear_PhysicsAsset') -- Its package in: still loading.
        eq(w.studio.warm('e.ear'), false, 'the mesh in with no physics asset: the named one waited for')
        kept.PhysicsAsset = obj('/Game/E/Own_Phys.Own_Phys')
        eq(w.studio.warm('e.ear'), true, 'the mesh has its own: not waited for') eq(#sync, 0, 'no synchronous load')
        kept.PhysicsAsset = nil
        w.rigged = false
        eq(w.studio.warm('h.hair'), true) eq(w.studio.warm('e.ear'), true, 'not rigged: nothing named asked')
        eq(#asked, 2)
    end),
    -- Game test of c41225318 (three stock earrings wore 1.0 s after the click, each named physics asset 'not in
    -- after 1.0 s'): a named physics asset with no package once the mesh this warm asked is in with none of its own
    -- goes to Dress.LATE at once (with Studio.NAMED_NO_WAIT). No later warm waits for it. Never a load on the game
    -- thread. Review of OL7i: off (the default), it waits ASYNC_WAIT as before.
    warm_ends_once_a_named_physics_asset_has_no_package_after_its_mesh = done(function()
        local NAMED = '/Game/E/Ear_PhysicsAsset.Ear_PhysicsAsset'
        local w = world()
        w.rigged = true
        local Studio = require('closet.equip.studio')
        eq(Studio.NAMED_NO_WAIT, false, 'off by default')
        local kept, loading = w.assets[EAR], {}
        w.assets[EAR] = nil
        Studio.load_async = function(p) if p == EAR then w.assets[p], loading[p] = kept, true end end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        w.studio.actor()
        eq(w.studio.warm('e.ear'), false)
        loading[EAR] = nil
        eq(w.studio.warm('e.ear'), false, 'off: the named one with no package waited for')
        eq(require('closet.dress').LATE[NAMED], nil)
        eq(count(w, 'has no package once its mesh is in'), 0)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(w.studio.warm('e.ear'), true, 'off: after its wait')
        w = world()
        w.rigged = true
        local Dress
        Studio, Dress = require('closet.equip.studio'), require('closet.dress')
        Studio.NAMED_NO_WAIT = true
        kept = w.assets[EAR]
        w.assets[EAR] = nil
        local sync, asked = {}, {}
        loading = {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p)
            asked[#asked + 1] = p
            if p == EAR then w.assets[p], loading[p] = kept, true end -- The named one is not in this game.
        end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        w.studio.actor()
        eq(w.studio.warm('e.ear'), false) same(asked, {NAMED, EAR})
        eq(w.studio.warm('e.ear'), false, 'the mesh still loading') eq(Dress.LATE[NAMED], nil)
        loading[EAR] = nil
        eq(w.studio.warm('e.ear'), true, 'the mesh in with none of its own, no package of the named one: no wait')
        eq(Dress.LATE[NAMED], true, 'kept in Dress.LATE') eq(Dress.GONE[NAMED], nil, 'never kept as not in this game')
        eq(count(w, ('studio: the named physics asset %s has no package once its mesh is in: Dress.LATE'):format(NAMED)),
            1)
        eq(#sync, 0, 'no load on the game thread')
        -- Another fit with that mesh: its mesh in memory, not asked; the named one in Dress.LATE is not waited for.
        eq(w.studio.warm('m.mask'), true, 'a later warm: no wait') same(asked, {NAMED, EAR, NAMED})
        eq(#sync, 0)
    end),
    -- A mesh this warm did not ask (in memory already): the named one with no package waits for ASYNC_WAIT as before,
    -- Studio.NAMED_NO_WAIT on.
    warm_waits_for_a_named_physics_asset_when_its_mesh_was_not_asked = done(function()
        local w = world()
        w.rigged = true
        local Studio, Dress = require('closet.equip.studio'), require('closet.dress')
        Studio.NAMED_NO_WAIT = true
        local NAMED = '/Game/E/Ear_PhysicsAsset.Ear_PhysicsAsset'
        local asked = {}
        Studio.load_async = function(p) asked[#asked + 1] = p end
        Studio.done_loading = function() return true end
        w.studio.actor()
        eq(w.studio.warm('e.ear'), false) same(asked, {NAMED}, 'the mesh in: only the named one asked')
        eq(w.studio.warm('e.ear'), false, 'its mesh not asked: waited for') eq(Dress.LATE[NAMED], nil)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(w.studio.warm('e.ear'), true, 'after its wait: late') eq(Dress.LATE[NAMED], true)
    end),
    -- Game test of 1c86d0cc4 (Face Decorations' open 55 ms: the body's ponytail collision loaded on the game thread):
    -- the warm of a ponytail fit asks the collision the game names from the studio body's mesh; a pack hair's warm
    -- does not (its wear hides the ponytail).
    warm_asks_the_bodys_ponytail_collision = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local COLLISION = '/Game/Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_PonytailPhysicsAsset.'
            .. 'CH_P_EVE_29_PonytailPhysicsAsset'
        local asked, sync = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        Studio.done_loading = function() return true end
        w.studio.actor()
        eq(w.studio.warm('t.tail'), false) same(asked, {COLLISION}, 'the body collision asked, the mesh in')
        w.assets[COLLISION] = obj(COLLISION)
        eq(w.studio.warm('t.tail'), true, 'in: the warm ends') eq(#sync, 0, 'no synchronous load')
        eq(w.studio.warm('h.hair'), true) eq(#asked, 1, 'a pack hair: no collision asked')
    end),
    warm_falls_back_when_the_async_load_raises = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local f = require('closet.fits').get('h.hair')
        w.assets[HAIR] = nil
        local sync = {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function() error('unsupported param type', 0) end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false)
        eq(#sync, 1, 'the one-load-a-frame warm at once')
        eq(count(w, 'studio: warm fallback: LoadAsset raised: unsupported param type (async loads off this Lua load)'), 1)
        ok(f, 'the hair fit')
    end),
    -- Measured in game ('warm fallback: 2 paths not in after 1.0 s: one load a frame', then passes of 59 and
    -- 54 ms): a path not in memory after ASYNC_WAIT s with no package in memory goes to Dress.LATE with no load on the
    -- game thread; the warm ends. review: that is no proof the game lacks it (a package still queued looks
    -- the same). A later warm asks it again with no wait for it; once it is in, Dress.resolve finds it with no load.
    -- characters is not asked what it puts beside a mesh that is not in (her Ocean Maid row, CH27_NRS): its answer
    -- reads the mesh, which loaded it on the game thread at each rest on the row.
    warm_keeps_a_path_not_in_after_its_wait_in_late = done(function()
        local beside = 0
        local w = world({stage_beside = function(_, m)
            beside = beside + 1
            if not StaticFindObject(m) then LoadAsset(m) end
        end})
        local Studio = require('closet.equip.studio')
        local Dress = require('closet.dress')
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        local sync, asked = {}, 0
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function() asked = asked + 1 end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false) eq(asked, 1, 'asked async')
        w.now = w.now + Studio.ASYNC_WAIT / 2
        eq(w.studio.warm('h.hair'), false) eq(#sync, 0, 'waiting')
        w.now = w.now + Studio.ASYNC_WAIT
        eq(w.studio.warm('h.hair'), true, 'not in after its wait: the warm ends')
        eq(#sync, 0, 'no load on the game thread') eq(Dress.LATE[HAIR], true, 'kept in Dress.LATE')
        eq(Dress.GONE[HAIR], nil, 'never kept as not in this game')
        eq(count(w, 'studio: a path not in after its async wait goes to Dress.LATE: found once it is in, never loaded '
            .. 'on the game thread'), 1)
        ok(w.gone_said:find(HAIR .. ' not in after 1.5 s: found once it is in, never loaded on the game thread', 1,
            true), 'its line')
        eq(Dress.resolve(HAIR), nil, 'not in: no load') eq(#sync, 0)
        eq(beside, 0, 'nothing beside a mesh that is not in')
        eq(w.studio.warm('p.suit'), true) eq(beside, 1, 'a mesh in memory')
        eq(w.studio.warm('h.hair'), true, 'asked again, not waited for')
        eq(asked, 2, 'asked again') eq(#sync, 0) eq(beside, 1)
        w.assets[HAIR] = kept -- The slow load comes in.
        eq(Dress.resolve(HAIR), kept, 'a later find brings it back') eq(Dress.LATE[HAIR], nil, 'out of Dress.LATE')
        eq(#sync, 0, 'never a load')
    end),
    -- A path whose package is in memory with no object in it yet waits SLOW_WAIT s before it goes to
    -- Dress.LATE (an empty package another load left); never a load.
    warm_waits_longer_for_a_path_whose_package_is_in = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local Dress = require('closet.dress')
        w.assets[HAIR] = nil
        w.assets['/Game/H/Hair'] = obj('/Game/H/Hair')
        local sync = {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function() end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(w.studio.warm('h.hair'), false, 'its package in: waits on') eq(Dress.LATE[HAIR], nil)
        w.now = w.now + Studio.SLOW_WAIT
        eq(w.studio.warm('h.hair'), true, 'after SLOW_WAIT s: late') eq(Dress.LATE[HAIR], true) eq(#sync, 0, 'no load')
    end),
    -- Measured in game (every BG3Hair warm waited ASYNC_WAIT s, then a 49 ms sync load): a pack names its AnimBP
    -- by the Blueprint's path, which a cooked package never holds; only its class '<path>_C' comes in. The warm asks
    -- and polls the class and the hair's PonyPhysics, and ends async with no synchronous load.
    warm_asks_a_hair_anim_class_and_its_collision = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local f = require('closet.fits').get('h.hair')
        local BP = '/Game/H/Hair_AnimBP.Hair_AnimBP'
        f.AnimationBP, f.PonyPhysics = BP, '/Game/H/Hair_PhysicsAsset.Hair_PhysicsAsset'
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        local sync, asked = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function(p)
            asked[#asked + 1] = p
            if p ~= BP then w.assets[p] = p == HAIR and kept or mesh(p, 1) end -- Never an object at the Blueprint's path.
        end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), true, 'every path in at once')
        same(asked, {f.PonyPhysics, BP .. '_C', HAIR}, 'the collision, the anim class and the mesh asked')
        eq(#sync, 0, 'no synchronous load') eq(count(w, 'studio: warm async done in'), 1)
        eq(count(w, 'warm fallback'), 0, 'no fallback')
        f.AnimationBP, f.PonyPhysics = nil, nil
    end),
    -- An anim class not in after its wait is kept in Dress.LATE by its class path (closet/head/wear.lua's
    -- class_of then finds it, never loads it); nothing is loaded.
    warm_keeps_a_late_anim_class_by_its_class_path = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local Dress = require('closet.dress')
        local f = require('closet.fits').get('h.hair')
        f.AnimationBP = '/Game/H/Hair_AnimBP.Hair_AnimBP_C'
        w.assets[HAIR] = nil
        local sync = {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function() end
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(w.studio.warm('h.hair'), true)
        same(sync, {}, 'no load')
        eq(Dress.LATE['/Game/H/Hair_AnimBP.Hair_AnimBP_C'], true, 'the class path kept')
        eq(Dress.LATE['/Game/H/Hair_AnimBP.Hair_AnimBP'], nil) eq(Dress.LATE[HAIR], true)
        eq(next(Dress.GONE), nil, 'nothing kept as not in this game')
        f.AnimationBP = nil
    end),
    -- Review of 26e4967e: SetSkeletalMesh never gets a mesh still loading.: a path in memory and still loading
    -- at the timeout waits until it is loaded through (the loader ends a package it took): no load on the game thread
    -- and never gone.
    warm_waits_for_a_path_still_loading_at_the_timeout = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local kept = w.assets[HAIR]
        w.assets[HAIR] = nil
        local sync, loading = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p; loading[p] = nil end
        Studio.done_loading = function(obj) return not loading[obj.path] end
        Studio.load_async = function(p) w.assets[p] = kept; loading[p] = true end -- Found at once, not done.
        w.studio.actor()
        eq(w.studio.warm('h.hair'), false) eq(#sync, 0, 'asked async')
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(w.studio.warm('h.hair'), false, 'still loading at the timeout: no wear')
        w.now = w.now + Studio.SLOW_WAIT * 2
        eq(w.studio.warm('h.hair'), false, 'still loading: waits on') eq(require('closet.dress').LATE[HAIR], nil)
        same(sync, {}, 'no load on the game thread')
        loading[HAIR] = nil
        eq(w.studio.warm('h.hair'), true) eq(w.studio.warmed('h.hair'), true)
    end),
    actor_gives_the_studio = done(function()
        local w = world()
        eq(w.studio.actor(), w.s1, 'the studio found')
        eq(w.studio.actor(), w.s1) eq(w.finds, 1, 'kept: one walk')
        w.s1.alive, w.found = false, nil
        eq(w.studio.actor(), nil, 'a freed studio: nil')
    end),
    show_dresses_the_studio_body = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        eq(path(w.s1.MeshBody), SUIT, 'the suit on Mesh_Body')
        same(w.studio.showing(), SUIT_LOOK, 'showing gives the choices')
        same(w.head.o.names, {SBHair = 'Mesh_Frindge', SBPonytail = 'Mesh_Ponytail', Mesh_Face = 'Mesh_Face_Jali',
            SBAccSlot1 = 'Mesh_Acc1'}, 'the head part takes the studio names')
    end),
    a_redress_is_undone_on_the_next_tick = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick()
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's re-dress on a list move.
        w.L.paints = {}
        w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'the suit back')
        eq(eves(w)[1].layer, 'options', 'the options painter first')
        eq(eves(w)[1].parts[1].c, w.s1.MeshBody, 'with the studio parts')
    end),
    -- A tick with nothing changed (same studio, meshes, look, layers' values) makes no paint and reads no
    -- material; SB's re-dress, a value change or RECHECK s later run a full tick again.
    a_quiet_tick_does_nothing = done(function()
        local w = world()
        local changes, words = 0, 'a'
        w.L.options.changes = function() return changes end
        w.L.colour.wanted = function() return words end
        ok(w.studio.show(SUIT_LOOK))
        -- A full tick takes one comrade on SB's look: quiet once each had its tick.
        for _ = 1, 3 do w.studio.tick() end
        local reads = 0
        local get = w.s1.MeshBody.GetMaterial
        w.s1.MeshBody.GetMaterial = function(...) reads = reads + 1; return get(...) end
        w.L.paints = {}
        for _ = 1, 5 do w.studio.tick() end
        eq(#w.L.paints, 0, 'no paint while nothing changed') eq(reads, 0, 'no material read')
        changes = 1
        w.studio.tick()
        ok(#w.L.paints > 0, 'an options value change paints')
        w.studio.tick() w.L.paints = {} -- The other comrade on SB's look at the next tick.
        w.studio.tick()
        eq(#w.L.paints, 0, 'then quiet again')
        words = 'b'
        w.studio.tick()
        ok(#w.L.paints > 0, 'a palette change paints')
        w.studio.tick() w.L.paints = {}
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's re-dress.
        w.now = w.now + require('closet.equip.studio').HOT
        w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'the re-dress undone at the next mesh read (Studio.HOT)')
        w.studio.tick() w.L.paints = {}
        w.studio.tick()
        eq(#w.L.paints, 0, 'quiet after the re-dress')
        w.now = w.now + require('closet.equip.studio').RECHECK
        w.studio.tick()
        ok(#w.L.paints > 0, 'a full tick every RECHECK s')
    end),
    the_studio_paints_with_its_own_painters = done(function()
        local w = world()
        same(w.L.made, {options = 3, colour = 1, lily = 1, adam = 1, shape = 1},
            "each painter made once in new, each comrade's options and colour (its own palette) too")
        eq(w.L.colour_given, w.L.answers, 'the colour painter asks the studio options answers')
        eq(w.L.shape_given, w.L.answers, 'the shape painter too')
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick() w.studio.tick()
        same(w.L.made, {options = 3, colour = 1, lily = 1, adam = 1, shape = 1}, 'no other painter made')
        eq(w.L.ticks, 0, "the layers' own ticks are never called")
        local layers_seen = {}
        for i = 1, 3 do layers_seen[i] = eves(w)[i].layer end
        same(layers_seen, {'options', 'colour', 'shape'}, 'the three painters in order')
    end),
    -- Measured in game (studio 30-60 ms on a new look): its painters' first paints come one a tick, options,
    -- colour, then shape; the studio is not quiet before the last; the ones started go on painting each tick.
    a_new_looks_painters_run_one_a_tick = done(function()
        local w = world({split = true})
        ok(w.studio.show(SUIT_LOOK))
        local function layers_of()
            local out = {}
            for _, p in ipairs(eves(w)) do out[#out + 1] = p.layer .. (p.again and '!' or '') end
            w.L.paints = {}
            return table.concat(out, ' ')
        end
        -- A first look on the studio goes on in a tick of its own.
        eq(path(w.s1.MeshBody), OWN, 'the show wears nothing')
        w.studio.tick() eq(layers_of(), '', 'tick 0: the wear, no paint') eq(path(w.s1.MeshBody), SUIT)
        w.studio.tick() eq(layers_of(), 'options!', 'tick 1: options from scratch')
        w.studio.tick() eq(layers_of(), 'options colour!', 'tick 2: colour from scratch')
        w.studio.tick() eq(layers_of(), 'options colour shape!', 'tick 3: shape from scratch')
        w.studio.tick() eq(layers_of(), '', 'quiet after the last')
    end),
    -- Measured in game ('tick took 1747.0 ms ... eve paint 1747.0'): a new look's first paint runs as a paced job.
    -- An options painter of 20 slots at 3 ms each is split over ticks, none over the budget by more than one slot;
    -- the colour painter starts only after its last slot.
    a_first_paint_is_split_over_ticks_under_the_budget = done(function()
        local Pace = require('closet.pace')
        local slow = {slots = 0, tick = function() end, toggles = function() end}
        local answers = {owns = function() return false end, holds = function() return false end, shaped = function() end}
        -- A painter of 20 slots at 3 ms each that keeps its place as closet/options.lua's does.
        function slow.painter()
            local done = 20
            return function(_, again, go_on)
                if again and not go_on then done = 0 end
                local worked = false
                while done < 20 do
                    if worked and Pace.over() then return 1, 'budget' end
                    worked, done = true, done + 1
                    slow.w.now, slow.slots = slow.w.now + 0.003, slow.slots + 1
                end
                return 1, false
            end, answers
        end
        local w = world({split = true, options = slow})
        slow.w = w
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick() -- The first look's wear has its tick.
        eq(path(w.s1.MeshBody), SUIT, 'worn in its tick') eq(slow.slots, 0, 'no paint in it')
        local ticks, most = 0, 0
        while slow.slots < 20 and ticks < 50 do
            local t0 = w.now
            w.studio.tick()
            ticks = ticks + 1
            most = math.max(most, w.now - t0)
            if slow.slots < 20 then eq(#by(w, 'colour1'), 0, 'no colour paint before the last options slot') end
        end
        eq(slow.slots, 20, 'every slot painted') eq(ticks, 10, 'two slots a tick')
        ok(most <= Pace.BUDGET + 0.003 + 1e-9, 'no tick over the budget by more than one slot')
        w.studio.tick()
        local colour = by(w, 'colour1')
        eq(#colour, 1, 'the colour painter next') eq(colour[1].again, true, 'its first paint')
        eq(slow.slots, 20, 'the options painter not again')
        eq(count(w, 'studio: eve steps'), 0, 'no tick slow')
    end),
    -- Measured in game ('dress: wear took 15.0 ms: loads 0.0, head 12.0, sweep 0.0, set 3.0' in the
    -- hover's pass of the menu open): with SPLIT a look shown on a studio dress with no plan goes on in the studio's
    -- ticks, none in the pass of its show: its head pieces in one tick, its body in the next, then its paint. A look
    -- shown over one worn is worn in its show, as before.
    a_first_look_goes_on_over_ticks = done(function()
        local pass = 1
        local w = world({split = true, pass = function() return pass end})
        ok(w.studio.show({{fit = 'p.suit'}, {fit = 'h.hair', slots = {'Hair'}}}))
        eq(#w.sets, 0, 'the show wears nothing')
        w.studio.tick()
        eq(#w.sets, 0, 'the tick in the pass of the show: nothing') eq(#eves(w), 0)
        pass = pass + 1; w.studio.tick()
        eq(path(w.s1.Mesh_Frindge), HAIR, 'the next pass: the head pieces')
        eq(path(w.s1.MeshBody), OWN, 'not the body') eq(#eves(w), 0, 'no paint')
        pass = pass + 1; w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'then the body') eq(#eves(w), 0, 'no paint in its tick')
        pass = pass + 1; w.studio.tick()
        ok(#eves(w) > 0, 'then the paint')
        eq(count(w, "studio: a first look goes on in the studio's ticks: its head pieces, then its body"), 1)
        local sets = #w.sets
        ok(w.studio.show({{fit = 'p.suit'}, {fit = 'e.ear', slots = {'EarringL'}}}))
        ok(#w.sets > sets, 'a look over one worn: worn in its show')
        eq(path(w.s1.Mesh_Acc1), EAR)
    end),
    -- A first wear that fails in a tick is tried again after Studio.FIND s, not each tick (the page
    -- asked a failed show again each EquipPage.RETRY s).
    a_failed_first_wear_waits = done(function()
        local w = world({split = true})
        local Studio = require('closet.equip.studio')
        local Fits = require('closet.fits')
        local kept = Fits.get('p.suit')
        Fits.PACKS['p.suit'] = nil -- Its pack gone: no fit map.
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick()
        eq(count(w, 'studio: not dressed again: no fit map for p.suit'), 1, 'tried and said')
        local plan = Fits.get
        local plans = 0
        Fits.get = function(id) if id == 'p.suit' then plans = plans + 1 end; return plan(id) end
        for _ = 1, 5 do w.studio.tick() end
        eq(plans, 0, 'not tried again within Studio.FIND s')
        Fits.PACKS['p.suit'] = kept
        w.now = w.now + Studio.FIND
        w.studio.tick()
        Fits.get = plan
        eq(path(w.s1.MeshBody), SUIT, 'tried again after it: worn')
    end),
    -- Review of b7c0530e: show(nil) between the head tick and the body tick gives the head pieces back. The studio
    -- dress has no state then, so its off gives nothing back.
    show_nil_after_the_head_tick_gives_the_head_back = done(function()
        local pass = 1
        local w = world({split = true, pass = function() return pass end})
        ok(w.studio.show({{fit = 'p.suit'}, {fit = 'h.hair', slots = {'Hair'}}}))
        w.studio.tick()
        pass = pass + 1; w.studio.tick()
        eq(#w.head.list, 1, 'the head tick: the hair on') eq(path(w.s1.MeshBody), OWN, 'no body yet')
        ok(w.studio.show(nil))
        eq(#w.head.list, 0, 'show(nil): the hair given back')
        eq(count(w, 'studio: the head pieces of a first look with no body on given back'), 1)
    end),
    -- Review of b7c0530e: a body wear that fails after the head tick gives the head pieces back. The retry after
    -- Studio.FIND s wears the head pieces and the body in one tick.
    a_failed_body_after_the_head_tick_gives_the_head_back = done(function()
        local pass = 1
        local w = world({split = true, pass = function() return pass end})
        local Studio = require('closet.equip.studio')
        local kept = w.assets[SUIT].Skeleton
        ok(w.studio.show({{fit = 'p.suit'}, {fit = 'h.hair', slots = {'Hair'}}}))
        w.studio.tick()
        w.assets[SUIT].Skeleton = nil -- The suit's mesh has no skeleton yet: the body wear fails.
        pass = pass + 1; w.studio.tick()
        eq(#w.head.list, 1, 'the head tick: the hair on')
        pass = pass + 1; w.studio.tick()
        eq(path(w.s1.MeshBody), OWN, 'the body wear failed')
        eq(#w.head.list, 0, 'its head pieces given back')
        w.assets[SUIT].Skeleton = kept
        w.now = w.now + Studio.FIND
        pass = pass + 1; w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'the retry: the body') eq(#w.head.list, 1, 'the hair in the same tick')
        eq(path(w.s1.Mesh_Frindge), HAIR)
    end),
    -- A slow step names itself: an EVE tick of Studio.SLOW s or more logs the time of each step it ran.
    a_slow_eve_tick_names_its_steps = done(function()
        local slow = {}
        function slow.painter() return function() slow.w.now = slow.w.now + 0.020; return 0 end end
        slow.tick = function() end
        local w = world({colour = slow})
        slow.w = w
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick()
        eq(count(w, 'studio: eve steps (ms): colour 20.0'), 1)
    end),
    -- Measured in game (the async warm asked TK_REKU251226A's mesh alone): the finish textures of the current values
    -- (the options layer's assets) and the variant's Parameters textures are asked with the mesh, before it.
    warm_asks_the_finish_and_parameter_textures = done(function()
        local L = {tick = function() end, toggles = function() end}
        function L.painter() return function() return 0, false end, {} end
        function L.assets(fit) return fit == 'p.suit' and {'/Game/P/T0.T0', '/Game/P/T1.T1'} or {} end
        local w = world({options = L})
        local Studio = require('closet.equip.studio')
        local f = require('closet.fits').get('p.suit')
        f.Parameters = {{ParamType = 'Texture', ParamName = 'Base', MaterialIndex = 0, Value = '/Game/P/T9.T9'},
            {ParamType = 'Scalar', ParamName = 'Shine', MaterialIndex = 0, Value = 0.5}, {ParamType = 'Texture',
                ParamName = 'Again', MaterialIndex = 1, Value = '/Game/P/T1.T1'}}
        local kept = w.assets[SUIT]
        w.assets[SUIT] = nil
        local asked, sync = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function(p) asked[#asked + 1] = p; w.assets[p] = p == SUIT and kept or mesh(p, 1) end
        w.studio.actor()
        eq(w.studio.warm('p.suit'), true)
        same(asked, {'/Game/P/T0.T0', '/Game/P/T1.T1', '/Game/P/T9.T9', SUIT}, 'the textures once each, the mesh last')
        eq(#sync, 0, 'no synchronous load')
        f.Parameters = nil
    end),
    -- The options painter's route on the studio: a finish in memory is found with no load; a missing one is asked
    -- async once and waited for.: past ASYNC_WAIT s with nothing in memory it answers 'late'.
    the_studio_route_asks_a_finish_async_then_stops_waiting = done(function()
        local L = {tick = function() end, toggles = function() end}
        function L.painter(route) L.route = L.route or route; return function() return 0, false end, {} end
        local w = world({options = L})
        local Studio = require('closet.equip.studio')
        local asked = {}
        Studio.done_loading = function() return true end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        local T = '/Game/P/T5.T5'
        eq(L.route.find(T), nil, 'not in memory')
        eq(L.route.ask(T), false, 'no studio yet: not waited for')
        w.studio.actor()
        eq(L.route.ask(T), true, 'asked') eq(L.route.ask(T), true, 'waiting') same(asked, {T}, 'asked once')
        w.assets[T] = mesh(T, 1)
        eq(L.route.find(T), w.assets[T], 'in: found')
        local T6 = '/Game/P/T6.T6'
        eq(L.route.ask(T6), true)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        -- Measured in game (the options tick's load of a texture the game does not have, 112 ms): past its
        -- wait with no object and no package in memory it is not in after its wait: 'late', kept in Dress.LATE.
        same({L.route.ask(T6)}, {false, 'late'}, 'after the wait: late, never loaded in the paint')
        eq(require('closet.dress').LATE[T6], true, 'kept in Dress.LATE') eq(require('closet.dress').GONE[T6], nil)
        -- SB's own mesh put back (own). review (92 and 142 ms ticks, a synchronous load of SB's
        -- suit): past its wait it is asked async again, never handed to the caller's load while the route works.
        local OWN6 = '/Game/P/Own6.Own6'
        eq(L.route.ask(OWN6, true), true)
        w.now = w.now + Studio.ASYNC_WAIT * 2
        eq(L.route.ask(OWN6, true), true, 'own: asked again, still waited for')
        eq(count(w, "studio: SB's own mesh not in after 2.0 s: asked async again, no load on the game thread"), 1)
        eq(L.route.ask(OWN6, true), true, 'waits on')
        eq(require('closet.dress').LATE[OWN6], nil, 'own: never late')
        w.assets[OWN6] = mesh(OWN6, 1)
        eq(L.route.find(OWN6), w.assets[OWN6], 'own: found once in')
        -- Review of 1cd3c7b4: an ask found in, or past its wait, is dropped: a later unload is asked async again.
        w.assets[T] = nil
        eq(L.route.ask(T), true, 'found, then unloaded: asked again')
        same(asked, {T, T6, OWN6, OWN6, T}, 'T asked twice, OWN6 again past its wait')
    end),
    -- A finish in memory and still loading at the timeout is waited for, never answered gone.
    the_studio_route_waits_for_a_finish_still_loading = done(function()
        local L = {tick = function() end, toggles = function() end}
        function L.painter(route) L.route = L.route or route; return function() return 0, false end, {} end
        local w = world({options = L})
        local Studio = require('closet.equip.studio')
        local loading = {}
        Studio.done_loading = function(x) return not loading[x.path] end
        Studio.load_async = function(p) w.assets[p] = mesh(p, 1); loading[p] = true end
        w.studio.actor()
        local T = '/Game/P/T7.T7'
        eq(L.route.ask(T), true, 'asked')
        w.now = w.now + Studio.SLOW_WAIT * 2
        eq(L.route.find(T), nil, 'still loading: not found') eq(L.route.ask(T), true, 'waits on')
        eq(require('closet.dress').LATE[T], nil, 'never late')
        loading[T] = nil
        eq(L.route.find(T), w.assets[T], 'in')
    end),
    -- (per-frame garbage): a quiet tick reads the studio's values into a kept array, no string or table.
    a_quiet_tick_allocates_almost_nothing = done(function()
        local w = world()
        w.s1.GetAddress = function() return 4242 end
        local n = 5000
        for _, m in pairs(w.assets) do n = n + 1; local at = n; m.GetAddress = function() return at end end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 3 do w.studio.tick() end
        w.L.paints = {}
        collectgarbage('collect')
        collectgarbage('stop')
        local before = collectgarbage('count')
        for _ = 1, 100 do w.studio.tick() end
        local kb = collectgarbage('count') - before
        collectgarbage('restart')
        eq(#w.L.paints, 0, 'quiet: no paint')
        ok(kb < 20, ('100 quiet ticks allocated %.1f KB'):format(kb))
    end),
    -- Measured in game (studio 2.4 KB of garbage a pass idle, nine SkeletalMesh reads a tick): over an engine-like
    -- studio (tests/lua/closet/equip/fakes.lua F.engine: a new proxy each property read, a new string each full name),
    -- 100 quiet passes of a look of ours read Mesh_Body and one watched component a tick: under 30 KB.
    a_quiet_engine_tick_reads_two_meshes = done(function()
        local saved = {StaticFindObject, StaticConstructObject, FName, FText}
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        StaticFindObject, StaticConstructObject, FName, FText = table.unpack(saved)
        local pass = 1
        local w = world({pass = function() return pass end})
        w.found = F.engine(w.s1)
        local n = 5000
        for _, m in pairs(w.assets) do n = n + 1; local at = n; m.GetAddress = function() return at end end
        w.s1.GetAddress = function() return 4242 end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 20 do pass = pass + 1; w.studio.tick() end
        w.L.paints = {}
        local names, full = 0, w.s1.GetFullName
        w.s1.GetFullName = function(...) names = names + 1; return full(...) end
        w.now = w.now + 0.3 -- Past Studio.NAMED, before the RECHECK.
        collectgarbage('collect')
        collectgarbage('stop')
        local before = collectgarbage('count')
        for _ = 1, 100 do pass = pass + 1; w.studio.tick() end
        local kb = collectgarbage('count') - before
        collectgarbage('restart')
        eq(#w.L.paints, 0, 'quiet: no paint')
        ok(kb < 30, ('100 quiet passes allocated %.1f KB'):format(kb))
        eq(names, 1, 'the studio by its address: one full name in Studio.NAMED s')
        w.now = w.now + require('closet.equip.studio').NAMED
        pass = pass + 1; w.studio.tick()
        eq(names, 2, 'checked again after Studio.NAMED s')
    end),
    -- Measured in game (studio 0.6 KB a pass idle): over the engine-like studio at about 110 passes a second, the
    -- watched meshes are read once a Studio.HOT s, not each pass; SB's re-dress is still seen within it.
    a_quiet_engine_pass_reads_the_meshes_once_a_hot_span = done(function()
        local saved = {StaticFindObject, StaticConstructObject, FName, FText}
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        StaticFindObject, StaticConstructObject, FName, FText = table.unpack(saved)
        local pass = 1
        local w = world({pass = function() return pass end})
        w.found = F.engine(w.s1)
        local n = 5000
        for _, m in pairs(w.assets) do n = n + 1; local at = n; m.GetAddress = function() return at end end
        w.s1.GetAddress = function() return 4242 end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 20 do pass = pass + 1; w.now = w.now + 0.009; w.studio.tick() end
        w.L.paints = {}
        local reads = 0
        local body = w.s1.MeshBody
        setmetatable(body, {__index = function(t, k) if k == 'SkeletalMesh' then reads = reads + 1 end end})
        local mesh = rawget(body, 'SkeletalMesh')
        body.SkeletalMesh = nil
        local get = getmetatable(body).__index
        getmetatable(body).__index = function(t, k) get(t, k); if k == 'SkeletalMesh' then return mesh end end
        getmetatable(body).__newindex = function(t, k, v) if k == 'SkeletalMesh' then mesh = v else rawset(t, k, v) end end
        local Studio = require('closet.equip.studio')
        collectgarbage('collect') collectgarbage('stop')
        local before = collectgarbage('count')
        for _ = 1, 60 do pass = pass + 1; w.now = w.now + 0.009; w.studio.tick() end -- Inside the RECHECK s.
        local kb = collectgarbage('count') - before
        collectgarbage('restart')
        eq(#w.L.paints, 0, 'quiet: no paint')
        ok(reads <= math.ceil(0.54 / Studio.HOT) + 1, reads .. ' Mesh_Body reads in 60 passes of 9 ms')
        ok(kb < 7, ('60 quiet passes allocated %.1f KB'):format(kb))
        body.SkeletalMesh = w.assets[SB_SUIT] -- SB's re-dress.
        w.now = w.now + Studio.HOT; pass = pass + 1; w.studio.tick()
        eq(path(body), SUIT, 'undone within Studio.HOT s')
    end),
    -- Measured in game (studio 12.4 KB a pass and 0.4 ms idle on the grid): Lily's worn closet outfit waits while
    -- SB shows no mesh on Lily_Mesh_Body (off her list). That wait kept every tick a full tick. With Lily and Adam
    -- coloured too, idle passes over the engine-like studio now run no full tick and allocate almost nothing. A mesh
    -- SB gives her later still puts the outfit on.
    a_hidden_comrade_wear_lets_the_studio_rest = done(function()
        local saved = {StaticFindObject, StaticConstructObject, FName, FText}
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        StaticFindObject, StaticConstructObject, FName, FText = table.unpack(saved)
        local file = {line = 'l.suit'}
        local store = {save = function(l) file.line = l; return true end, load = function() return file.line end,
            clear = function() file.line = nil end}
        local pass = 1
        local w = world({pass = function() return pass end, lily_store = store})
        w.L.lily.wanted = function() return 'Primary 1 0 0' end
        w.L.adam.wanted = function() return 'Primary 0 1 0' end
        local lily = w.s1.Lily_Mesh_Body
        lily.SkeletalMesh = nil -- Off her list: SB shows no mesh on her body.
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        w.s1.Adam_Mesh_Body = adam
        w.found = F.engine(w.s1)
        local n = 5000
        for _, m in pairs(w.assets) do n = n + 1; local at = n; m.GetAddress = function() return at end end
        w.s1.GetAddress = function() return 4242 end
        w.studio.actor()
        for _ = 1, 20 do pass = pass + 1; w.now = w.now + 0.009; w.studio.tick() end
        w.L.paints = {}
        collectgarbage('collect') collectgarbage('stop')
        local before = collectgarbage('count')
        for _ = 1, 60 do pass = pass + 1; w.now = w.now + 0.009; w.studio.tick() end -- Inside the RECHECK s.
        local kb = collectgarbage('count') - before
        collectgarbage('restart')
        eq(#w.L.paints, 0, 'idle: no full tick, no paint')
        ok(kb < 7, ('60 idle passes allocated %.1f KB'):format(kb))
        eq(count(w, 'studio: lily waits for a mesh on Lily_Mesh_Body'), 1, 'said once')
        lily.SkeletalMesh = w.assets[LILY_OWN] -- Her list shows: SB gives her body a mesh.
        for _ = 1, 2 * TURN do pass = pass + 1; w.now = w.now + require('closet.equip.studio').HOT; w.studio.tick() end
        eq(path(lily), LSUIT, 'her worn outfit put on once she shows')
    end),
    -- The RECHECK of SB's own look on a body whose component and mesh stayed reads no slot again (its
    -- stock parts and key kept by address); a new mesh reads them again.
    a_recheck_of_a_stock_look_keeps_its_parts = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK)) -- The studio found, then SB's own look on it.
        ok(w.studio.show(nil))
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT]
        for _ = 1, TURN do w.studio.tick() end
        local body = w.s1.MeshBody
        local reads, count = 0, body.GetNumMaterials
        body.GetNumMaterials = function(...) reads = reads + 1; return count(...) end
        local n = 7000
        for _, m in pairs(w.assets) do n = n + 1; local at = n; m.GetAddress = function() return at end end
        local R = require('closet.equip.studio').RECHECK
        for _ = 1, 2 do w.now = w.now + R; for _ = 1, 4 do w.studio.tick() end end
        reads = 0
        for _ = 1, 3 do w.now = w.now + R; for _ = 1, 4 do w.studio.tick() end end
        eq(reads, 0, 'the same body and mesh: no slot read')
        ok(#w.L.paints > 0, "the RECHECK still paints SB's look")
        body.SkeletalMesh = w.assets[OWN]
        for _ = 1, TURN do w.studio.tick() end
        w.now = w.now + R; for _ = 1, 4 do w.studio.tick() end
        ok(reads > 0, 'a new mesh: read again')
    end),
    -- Measured in game (studio 27-36 ms on the first show): a new studio's full tick reads one comrade on SB's look
    -- a tick (its stock read), EVE each tick; quiet once each had its tick.
    a_first_show_reads_one_stock_comrade_a_tick = done(function()
        local w = world()
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        adam.SkeletalMesh = w.assets[LILY_OWN]
        w.s1.Adam_Mesh_Body = adam
        ok(w.studio.show(SUIT_LOOK))
        w.L.paints = {}
        w.studio.tick()
        ok(#by(w, 'lily1') + #by(w, 'adam1') == 1, 'one comrade on the first tick')
        w.L.paints = {}
        w.studio.tick()
        local names = {} for _, p in ipairs(w.L.paints) do names[#names + 1] = p.painter end
        ok(#by(w, 'lily1') + #by(w, 'adam1') == 1, 'the other on the next: ' .. table.concat(names, ' '))
        w.L.paints = {}
        w.studio.tick()
        eq(#w.L.paints, 0, 'then quiet')
    end),
    -- A studio found once gives its class; a later find asks the engine's class hash for that class's
    -- actors (core/unreal.lua U.actors_of) with no FindAllOf walk.
    a_later_find_uses_the_class_hash = done(function()
        local w = world()
        local cls = obj('/Game/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C')
        w.s1.StudioTag = 'GameMenu'
        w.s1.GetClass = function() return cls end
        local walks, hashed = 0, 0
        local U = require('core.unreal')
        local actors_of, controller = U.actors_of, U.controller
        U.controller = function() return obj('PC') end
        U.actors_of = function(c, name) hashed = hashed + 1; eq(c, cls); eq(name, 'BP_Studio_GameMenu_C'); return {w.s1}, 'class hash' end
        FindAllOf = function() walks = walks + 1; return {w.s1} end
        local good, why = pcall(function()
            local Studio = require('closet.equip.studio')
            local s = Studio.new({log = function() end, fits = require('closet.fits'), options = w.L.options,
                colour = w.L.colour, shape = w.L.shape, toggles = function() end, packs = function() end,
                clock = function() return w.now end})
            ok(s.show(SUIT_LOOK)) eq(walks, 1, 'the first find walks')
            s.forget()
            ok(s.show(SUIT_LOOK)) eq(walks, 1, 'no walk again') eq(hashed, 1, 'the class hash')
        end)
        U.actors_of, U.controller, FindAllOf = actors_of, controller, nil
        ok(good, why)
    end),
    -- Measured in game (studio 19-22 ms once a second): the RECHECK of a quiet studio takes one target a tick (each
    -- comrade, then EVE); the fits' meshes are walked again only when the catalogue changed; the studio's full name is
    -- read once a closet pass.
    a_recheck_takes_one_target_a_tick = done(function()
        local pass = 1
        local w = world({pass = function() return pass end})
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 4 do pass = pass + 1; w.studio.tick() end
        local Fits = require('closet.fits')
        local all, walks = Fits.all, 0
        Fits.all = function(...) walks = walks + 1; return all(...) end
        local names = 0
        local full = w.s1.GetFullName
        w.s1.GetFullName = function(...) names = names + 1; return full(...) end
        w.L.paints = {}
        w.now = w.now + require('closet.equip.studio').RECHECK
        local seen = {}
        for _ = 1, 4 do
            pass = pass + 1
            w.studio.tick() w.studio.tick() -- Twice in one pass: one full name read.
            local targets = {}
            for _, p in ipairs(w.L.paints) do
                local t = p.layer == 'lily' and 'lily' or p.layer == 'adam' and 'adam' or 'eve'
                if not targets[t] then targets[t] = true; targets[#targets + 1] = t; seen[t] = true end
            end
            ok(#targets <= 1, 'one target a tick: ' .. table.concat(targets, ' '))
            w.L.paints = {}
        end
        Fits.all = all
        ok(seen.lily and seen.eve, 'Lily and EVE each rechecked')
        eq(walks, 0, 'the fits not walked again')
        eq(names, 4, 'one full name a pass')
    end),
    -- Measured in game (studio 0.2 KB a pass idle on the top screen, 0.3-0.4 on an idle list; each RECHECK paints
    -- EVE and each comrade, about 2 KB over these fakes): a RECHECK that found the studio as it was doubles the span to
    -- the next one, up to Studio.RECHECK_MAX s. A change starts again at Studio.RECHECK.
    a_still_studio_rechecks_less_and_less_often = done(function()
        local Studio = require('closet.equip.studio')
        local w = world()
        local words = 'a'
        w.L.colour.wanted = function() return words end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 4 do w.studio.tick() end
        local function rechecks(secs)
            w.L.paints = {}
            for _ = 1, math.floor(secs / 0.01) do w.now = w.now + 0.01; w.studio.tick() end
            return #by(w, 'options1')
        end
        local n = rechecks(30)
        ok(n >= 4 and n <= 6, n .. " EVE rechecks in 30 s still (one a second before)")
        words = 'b' -- A palette change: a full tick, then the RECHECK s again.
        w.now = w.now + 0.01; w.studio.tick()
        w.now = w.now + 0.01; w.studio.tick()
        w.L.paints = {}
        for _ = 1, math.floor((Studio.RECHECK + 0.1) / 0.01) do w.now = w.now + 0.01; w.studio.tick() end
        eq(#by(w, 'options1'), 1, 'one recheck within RECHECK s after a change')
        eq(count(w, 'studio: a recheck that found nothing changed waits twice as long, up to'), 1, 'said once')
    end),
    -- A new look on the studio (a show, a re-apply) paints from scratch: its materials and curves are new.
    a_new_look_paints_again = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick()
        for _, p in ipairs(eves(w)) do eq(p.again, true, p.layer .. ': the first paint of a look') end
        w.L.paints = {}
        w.studio.tick()
        for _, p in ipairs(eves(w)) do eq(p.again, false, p.layer .. ': the same look') end
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT]
        w.L.paints = {}
        w.studio.tick()
        for _, p in ipairs(eves(w)) do eq(p.again, true, p.layer .. ': after a re-apply') end
    end),
    a_late_sb_redress_is_undone = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        w.now = w.now + 0.1; w.studio.tick()
        w.now = w.now + 0.1; w.studio.tick()
        local sets = #w.sets
        eq(path(w.s1.MeshBody), SUIT)
        w.now = w.now + 0.3
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT]
        eq(#w.sets, sets, 'two clean ticks set nothing')
        w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'the suit back')
    end),
    a_hair_redress_is_undone = done(function()
        local w = world()
        ok(w.studio.show(HAIR_LOOK))
        eq(path(w.s1.Mesh_Frindge), HAIR)
        w.studio.tick()
        w.s1.Mesh_Frindge.SkeletalMesh = w.assets[SB_HAIR]
        -- A head component's mesh is read one field a tick in turn: back within one turn.
        for _ = 1, TURN do w.studio.tick() end
        eq(path(w.s1.Mesh_Frindge), HAIR, 'our hair back')
    end),
    an_earring_redress_is_undone = done(function()
        local w = world()
        ok(w.studio.show(EAR_LOOK))
        w.studio.tick()
        w.s1.Mesh_Acc1.SkeletalMesh = nil -- SB's own: none.
        for _ = 1, TURN do w.studio.tick() end
        eq(path(w.s1.Mesh_Acc1), EAR, 'our earring back')
    end),
    nil_shows_sbs_look = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        ok(w.studio.show(nil))
        eq(path(w.s1.MeshBody), OWN, "SB's own body mesh back")
        eq(w.studio.showing(), nil)
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT]
        w.s1.MeshBody.mats[1] = mat('/Game/S/MI_Suit.MI_Suit', {'BaseTint'})
        local sets = #w.sets
        w.L.paints = {}
        w.studio.tick()
        eq(#w.sets, sets, 'no SetSkeletalMesh') eq(path(w.s1.MeshBody), SB_SUIT, "SB's re-dress stays")
        local p = by(w, 'colour1')
        eq(#p, 1, "Global colours paint SB's own look")
        eq(p[1].parts[1].c, w.s1.MeshBody)
        same(p[1].parts[1].slots, {[1] = 'FullOutfit'}, 'only the slot with a tint parameter')
        same(p[1].parts[1].tints, {[1] = 'BaseTint'})
    end),
    a_freed_studio_is_not_read = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        w.studio.tick()
        local old = w.s1
        old.GetFullName = function() return 'BP_Studio_GameMenu_C ' .. LEVEL .. 'BP_Studio_GameMenu_3' end
        local body = old.MeshBody
        body.SetSkeletalMesh = function() error('the old studio body was called') end
        w.s2 = actor(w, 'BP_Studio_GameMenu_3')
        w.found = w.s2
        w.studio.tick()
        eq(path(w.s2.MeshBody), SUIT, 'the new studio dressed')
        eq(path(body), SUIT, 'the old one left as it was')
    end),
    no_studio_is_quiet = done(function()
        local w = world()
        w.found = nil
        local good, why = w.studio.show(SUIT_LOOK)
        eq(good, false) eq(why, 'no studio')
        eq(select(2, w.studio.show(SUIT_LOOK)), 'no studio')
        eq(count(w, 'no studio'), 1, 'logged once over two calls')
        eq(#w.sets, 0)
    end),
    -- The default find: FindAllOf('BP_Studio_GameMenu_C') filtered on StudioTag GameMenu; at most once a second while
    -- it finds none.
    the_default_find_takes_the_gamemenu_studio = done(function()
        local w = world({find = false})
        local other = actor(w, 'BP_Studio_Other')
        other.StudioTag = {ToString = function() return 'Photo' end}
        local walks = 0
        FindAllOf = function(class)
            walks = walks + 1
            eq(class, 'BP_Studio_GameMenu_C')
            return w.listed
        end
        w.listed = nil
        eq(select(2, w.studio.show(SUIT_LOOK)), 'no studio')
        w.studio.show(SUIT_LOOK)
        eq(walks, 1, 'no second walk within a second')
        w.now = w.now + 1.1
        w.listed = {other, w.s1}
        ok(w.studio.show(SUIT_LOOK))
        eq(path(w.s1.MeshBody), SUIT, 'the GameMenu studio') eq(path(other.MeshBody), OWN, 'not the other')
        FindAllOf = nil
    end),
    stop_gives_sbs_look_back = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        w.studio.stop()
        eq(path(w.s1.MeshBody), OWN, "SB's own body mesh back") eq(w.studio.showing(), nil)
    end),
    forget_makes_no_engine_call = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK))
        local sets, finds = #w.sets, w.finds
        w.studio.forget()
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT]
        w.studio.tick()
        eq(#w.sets, sets, 'no SetSkeletalMesh') eq(w.finds, finds, 'no find') eq(w.studio.showing(), nil)
        ok(w.studio.show(SUIT_LOOK))
        eq(path(w.s1.MeshBody), SUIT, 'a new show dresses it again')
    end),
    -- Lily's CNS outfit: a hover previews it on the studio's Lily_Mesh_Body, never on EVE's Mesh_Body; SB's re-dress
    -- of Lily is undone; SB's row (false) gives SB's Lily back.
    a_lily_hover_previews_on_lily_mesh_body = done(function()
        local w = world()
        local lily = w.s1.Lily_Mesh_Body
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        eq(path(lily), LSUIT, 'the outfit on Lily_Mesh_Body') eq(path(w.s1.MeshBody), OWN, 'EVE untouched')
        eq(count(w, 'lily: preview l.suit on Lily_Mesh_Body'), 1)
        w.studio.tick()
        eq(count(w, 'lily: preview l.suit on Lily_Mesh_Body'), 1, 'put on once')
        lily.SkeletalMesh = w.assets[LILY_OWN]
        w.now = w.now + require('closet.equip.studio').HOT
        w.studio.tick()
        eq(path(lily), LSUIT, "SB's re-dress undone")
        w.studio.lily(false)
        w.studio.tick()
        eq(path(lily), LILY_OWN, "SB's row: SB's own Lily back")
        eq(path(w.s1.MeshBody), OWN, 'EVE still untouched')
    end),
    -- Measured in game ('studio: tick took 85.0 ms ... then eve paint 85.0' as the Drone's list closed):
    -- with SPLIT a comrade's own look given back has its tick (the slow line names it); EVE's tick comes at the next.
    a_comrade_back_has_its_own_tick = done(function()
        local w = world({split = true})
        local lily = w.s1.Lily_Mesh_Body
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 8 do w.studio.tick() end
        w.studio.lily('l.suit')
        for _ = 1, 4 do w.studio.tick() end
        eq(path(lily), LSUIT, 'the preview on')
        local set = lily.SetSkeletalMesh
        lily.SetSkeletalMesh = function(self, m) w.now = w.now + 0.05; return set(self, m) end -- SB's own: 50 ms.
        w.studio.lily(nil)
        w.studio.tick()
        lily.SetSkeletalMesh = set
        eq(path(lily), LILY_OWN, "SB's own Lily back")
        local named = 0
        for _, l in ipairs(w.log) do
            if l:find('^studio: tick took [%d.]+ ms: studio [%d.]+, values [%d.]+, then comrade back lily [%d.]+$') then
                named = named + 1
            end
        end
        eq(named, 1, 'the slow tick names the look given back')
        eq(count(w, "studio: a comrade's wear or its own look back has its tick, EVE's at the next"), 1)
        w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, "EVE's look kept")
    end),
    -- ('Asset loaded' 83 ms into the pass, then 'drone: SB's own
    -- Drone back'): a comrade's own mesh out of memory was loaded synchronously by its put-back. It is asked async:
    -- our mesh stays on the comrade until SB's own is in, then it goes back with no synchronous load.
    a_comrades_own_mesh_out_of_memory_comes_back_async = done(function()
        local w = world({split = true})
        local Studio = require('closet.equip.studio')
        local sync, asked = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        local lily = w.s1.Lily_Mesh_Body
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 8 do w.studio.tick() end
        w.studio.lily('l.suit')
        for _ = 1, 4 do w.studio.tick() end
        eq(path(lily), LSUIT, 'the preview on')
        local kept = w.assets[LILY_OWN]
        w.assets[LILY_OWN] = nil -- SB's own Lily out of memory while ours showed.
        w.studio.lily(nil)
        w.studio.tick()
        eq(#sync, 0, 'no synchronous load in the tick') same(asked, {LILY_OWN}, "SB's own Lily asked async")
        eq(path(lily), LSUIT, 'our mesh stays until it is in')
        w.studio.tick() eq(#asked, 1, 'asked once')
        -- Review: past ASYNC_WAIT it is asked again, never loaded in the tick.
        w.now = w.now + Studio.ASYNC_WAIT * 2
        w.studio.tick()
        eq(#sync, 0, 'past its wait: no synchronous load') eq(#asked, 2, 'asked again') eq(path(lily), LSUIT)
        w.assets[LILY_OWN] = kept
        w.studio.tick()
        eq(path(lily), LILY_OWN, "SB's own Lily back once in memory") eq(#sync, 0, 'still no synchronous load')
        eq(count(w, "studio: a comrade's own mesh asked async before it is put back"), 1)
        w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, "EVE's look kept")
    end),
    -- Wear keeps the outfit as Lily's closet choice in its own file; it shows whenever Lily shows; Unequip gives SB's
    -- Lily back and clears the file; a new Lua load wears the kept choice.
    a_lily_wear_is_kept = done(function()
        local file = {}
        local store = {save = function(l) file.line = l; return true end, load = function() return file.line end,
            clear = function() file.line = nil end}
        local w = world({lily_store = store})
        local lily = w.s1.Lily_Mesh_Body
        ok(w.studio.comrade_wear('lily', 'l.suit'))
        eq(file.line, 'l.suit', 'kept in its file') eq(w.studio.comrade_worn('lily'), 'l.suit')
        eq(count(w, 'lily: worn l.suit'), 1)
        eq(count(w, 'lily: only the studio'), 0, 'the world Lily is closet/comrade_world.lua\'s')
        w.studio.lily(nil)
        w.studio.actor() w.studio.tick()
        eq(path(lily), LSUIT, 'off her list: her worn choice shows')
        w.studio.lily(false) w.studio.tick()
        eq(path(lily), LILY_OWN, "SB's row hovered: SB's Lily")
        w.studio.lily(nil) w.studio.tick()
        eq(path(lily), LSUIT)
        ok(w.studio.comrade_wear('lily', nil))
        w.studio.tick()
        eq(path(lily), LILY_OWN, "Unequip: SB's Lily back") eq(file.line, nil, 'the file cleared')
        file.line = 'l.suit'
        local w2 = world({lily_store = store})
        eq(w2.studio.comrade_worn('lily'), 'l.suit', 'read at new')
        w2.studio.actor() w2.studio.tick()
        eq(path(w2.s1.Lily_Mesh_Body), LSUIT, 'the kept choice on a new studio')
        -- Seen in game 13 Dec 2026: 'Repacked DVa Hair 22' came back as 'Repacked' at the next start.
        file.line = 'Repacked DVa Hair 22'
        eq(world({lily_store = store}).studio.comrade_worn('lily'), 'Repacked DVa Hair 22', 'a name with spaces, whole')
        file.line = ' '
        eq(world({lily_store = store}).studio.comrade_worn('lily'), nil, 'a blank line: no choice')
    end),
    -- SB's own costume on a comrade's body is told once (closet/comrade_world.lua learns it; the world Lily
    -- ignores it); EVE's never, nor a pack outfit of ours.
    sbs_comrade_costume_is_told_to_the_world = done(function()
        local told = {}
        local w = world({sb_mesh = function(k, m) if k ~= 'lily' then told[#told + 1] = k .. '=' .. m end end})
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        adam.SkeletalMesh = w.assets[LILY_OWN]
        w.s1.Adam_Mesh_Body = adam
        w.studio.comrade('adam', false)
        w.studio.actor() w.studio.tick() w.studio.tick()
        same(told, {'adam=' .. LILY_OWN}, "SB's costume on Adam_Mesh_Body, once")
        w.studio.comrade('adam', 'a.suit') w.studio.tick() w.studio.tick()
        same(told, {'adam=' .. LILY_OWN}, 'our outfit is never told')
    end),
    -- A comrade's dress is its own character's (Dress.plan's character): Adam wears an ADAM pack fit, never EVE's.
    a_comrade_refuses_an_eve_pack_fit = done(function()
        local w = world()
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        adam.SkeletalMesh = w.assets[LILY_OWN]
        w.s1.Adam_Mesh_Body = adam
        w.studio.comrade('adam', 'v.suit')
        w.studio.actor() w.studio.tick() w.studio.tick()
        eq(path(adam), LILY_OWN, "EVE's fit refused on Adam_Mesh_Body")
        ok(count(w, 'v.suit is for EVE') > 0, 'the refusal is said')
    end),
    -- Adam (closet/equip/comrades.lua): his outfit previews and is worn on Adam_Mesh_Body only, painted by his own
    -- painters; Lily and EVE stay untouched. The Drone has no palette given: left out, no error.
    adam_previews_wears_and_paints_on_his_body_only = done(function()
        local file = {}
        local store = {save = function(l) file.line = l; return true end, load = function() return file.line end,
            clear = function() file.line = nil end}
        local w = world({stores = {adam = store}})
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        adam.SkeletalMesh = w.assets[LILY_OWN]
        adam.mats[1] = mat('/Game/A/MI_Adam.MI_Adam', {'BaseTint'})
        w.s1.Adam_Mesh_Body = adam
        w.studio.comrade('drone', 'l.suit')
        w.studio.comrade('adam', false)
        w.studio.actor() w.studio.tick()
        local p = by(w, 'adam1')
        eq(p[#p].parts[1].c, adam, "SB's row: his stock look on his own painter")
        eq(w.studio.stock_tints(), 1, "Adam's side: his stock tint slots")
        w.studio.comrade('adam', 'a.suit') w.studio.tick()
        eq(path(adam), LSUIT, 'the outfit on Adam_Mesh_Body')
        eq(path(w.s1.Lily_Mesh_Body), LILY_OWN, 'Lily untouched') eq(path(w.s1.MeshBody), OWN, 'EVE untouched')
        eq(count(w, 'adam: preview a.suit on Adam_Mesh_Body'), 1)
        for _, x in ipairs(by(w, 'lily1')) do
            for _, part in ipairs(x.parts) do ok(part.c ~= adam, "Lily's painter never paints Adam") end
        end
        ok(w.studio.comrade_wear('adam', 'a.suit'))
        eq(file.line, 'a.suit', 'kept in his file') eq(w.studio.comrade_worn('adam'), 'a.suit')
        eq(w.studio.comrade_worn('lily'), nil, "Lily's choice unchanged")
        w.studio.comrade('adam', nil) w.studio.tick()
        eq(path(adam), LSUIT, 'off his list: his worn choice shows')
        ok(w.studio.comrade_wear('adam', nil))
        w.studio.tick()
        eq(path(adam), LILY_OWN, "Unequip: SB's own Adam back") eq(file.line, nil)
        eq(w.studio.comrade_wear('drone', 'l.suit'), false, 'no Drone palette: no Drone')
    end),
    -- Measured in game (studio 111 ms in the pass after the Hair Salon closed): on a new studio with SPLIT, EVE's
    -- wear has a tick of its own with no paint, then each comrade's wear a tick of its own; a slow tick says its parts.
    a_new_studio_wears_one_a_tick = done(function()
        local w = world({split = true})
        local adam = component(w, w.s1.path .. '.Adam_Mesh_Body', w.s1)
        adam.SkeletalMesh = w.assets[LILY_OWN]
        w.s1.Adam_Mesh_Body = adam
        ok(w.studio.comrade_wear('lily', 'l.suit')) ok(w.studio.comrade_wear('adam', 'a.suit'))
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 8 do w.studio.tick() end
        eq(path(w.s1.Lily_Mesh_Body), LSUIT) eq(path(adam), LSUIT)
        -- SB builds the menu again: a new studio.
        w.s1.alive = false
        local s2 = actor(w, 'BP_Studio_GameMenu_3')
        local adam2 = component(w, s2.path .. '.Adam_Mesh_Body', s2)
        adam2.SkeletalMesh = w.assets[LILY_OWN]
        s2.Adam_Mesh_Body = adam2
        w.found = s2
        w.L.paints = {}
        local function step()
            local sets = #w.sets
            w.studio.tick()
            local p = #w.L.paints
            w.L.paints = {}
            return #w.sets - sets, p
        end
        -- Each engine find of the wear takes 20 ms: the tick of EVE's wear is slow and says its parts.
        local find = StaticFindObject
        StaticFindObject = function(p) w.now = w.now + 0.02; return find(p) end
        local sets, paints = step()
        StaticFindObject = find
        eq(path(s2.MeshBody), SUIT, "tick 1: EVE's suit on the new studio")
        eq(paints, 0, "tick 1: no paint with EVE's wear")
        eq(path(s2.Lily_Mesh_Body), LILY_OWN, 'tick 1: no comrade wear') eq(path(adam2), LILY_OWN)
        ok(sets > 0, 'tick 1: a mesh set')
        local said = 0
        for _, l in ipairs(w.log) do
            if l:find('^studio: tick took [%d.]+ ms: studio [%d.]+, values [%d.]+, then eve wear [%d.]+$') then
                said = said + 1
            end
        end
        eq(said, 1, 'the slow tick said once with its parts')
        step()
        local lily_on, adam_on = path(s2.Lily_Mesh_Body) == LSUIT, path(adam2) == LSUIT
        ok(lily_on ~= adam_on, 'tick 2: one comrade wear')
        local _, p2 = step()
        eq(path(s2.Lily_Mesh_Body), LSUIT, 'tick 3: the other') eq(path(adam2), LSUIT)
        ok(p2 > 0, "EVE's painters went on meanwhile")
    end),
    -- Measured in game ('eve steps (ms): again 84.0, options 4.0' named 'then eve paint 88.0'): with SPLIT, EVE's
    -- dress made again has a tick of its own as her first wear does; its paint goes at the next tick, and a slow tick
    -- names the again.
    a_dress_made_again_has_a_tick_of_its_own = done(function()
        local w = world({split = true})
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 8 do w.studio.tick() end
        eq(path(w.s1.MeshBody), SUIT)
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB dressed the studio again.
        w.L.paints = {}
        w.now = w.now + require('closet.equip.studio').HOT -- The meshes read once a HOT s.
        local find = StaticFindObject
        StaticFindObject = function(p) w.now = w.now + 0.02; return find(p) end
        w.studio.tick()
        StaticFindObject = find
        eq(path(w.s1.MeshBody), SUIT, 'our suit on again')
        eq(#w.L.paints, 0, 'no paint in the tick of the again')
        local said = 0
        for _, l in ipairs(w.log) do if l:find('then eve again [%d.]+$') then said = said + 1 end end
        eq(said, 1, 'the slow tick names the again')
        w.studio.tick()
        ok(#w.L.paints > 0, 'the paint at the next tick')
    end),
    -- Review of 9c785353: EVE's wear failing on a new studio (her fit's pack gone: no fit map) keeps no comrade's tick
    -- waiting: Lily's wear still goes on.
    a_failed_eve_wear_keeps_the_comrades_going = done(function()
        local w = world({split = true})
        ok(w.studio.comrade_wear('lily', 'l.suit'))
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 8 do w.studio.tick() end
        eq(path(w.s1.Lily_Mesh_Body), LSUIT)
        local Fits = require('closet.fits')
        Fits.use({['l.suit'] = item('l.suit', 'FullOutfit', LSUIT, 'LILY')}) -- The suit's pack removed.
        w.s1.alive = false
        local s2 = actor(w, 'BP_Studio_GameMenu_3')
        w.found = s2
        for _ = 1, 4 do w.studio.tick() end
        eq(path(s2.Lily_Mesh_Body), LSUIT, "Lily's wear on the new studio though EVE's fails")
        ok(path(s2.MeshBody) ~= SUIT, "EVE's suit not on")
    end),
    -- Lily with no mesh (not shown): nothing is put on until SB gives her one.
    a_lily_with_no_mesh_waits = done(function()
        local w = world()
        local lily = w.s1.Lily_Mesh_Body
        lily.SkeletalMesh = nil
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        eq(path(lily), nil, 'nothing put on') eq(#w.sets, 0)
        lily.SkeletalMesh = w.assets[LILY_OWN]
        w.studio.tick()
        eq(path(lily), LSUIT, 'put on once she shows')
    end),
    -- Lily's look is painted by her own options and colour painters, with her parts only.
    lily_paints_with_her_own_painters = done(function()
        local w = world()
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        local lc, lo = by(w, 'lily1'), by(w, 'options2')
        ok(#lc > 0 and #lo > 0, "Lily's painters ran")
        eq(lc[#lc].parts[1].c, w.s1.Lily_Mesh_Body, 'her colour paint on Lily_Mesh_Body')
        for _, p in ipairs(by(w, 'colour1')) do
            for _, part in ipairs(p.parts) do ok(part.c ~= w.s1.Lily_Mesh_Body, "EVE's painter never paints Lily") end
        end
    end),
    -- A stock look: the slots whose material (or a parent) has a tint parameter, named per slot; her skin (parent
    -- MA_Skin_EVE) and a slot with none are left out; one line per component and mesh.
    stock_tints_follow_the_material = done(function()
        local w = world()
        local body = w.s1.MeshBody
        body.mats[0] = mat('/Game/S/MI_Skin.MI_Skin', {'BaseTint'}, mat(SKIN_PARENT))
        body.mats[1] = mat('/Game/S/MI_Suit.MI_Suit', {'BaseTint'})
        body.mats[2] = mat('/Game/S/MI_Plain.MI_Plain', {})
        body.mats[3] = mat('/Game/S/MI_Cloth.MI_Cloth', {}, mat('/Game/S/MA_Cloth.MA_Cloth', {'Base Color Tint'}))
        w.studio.actor() w.studio.tick() w.studio.tick()
        local p = by(w, 'colour1')
        same(p[#p].parts[1].slots, {[1] = 'FullOutfit', [3] = 'FullOutfit'})
        same(p[#p].parts[1].tints, {[1] = 'BaseTint', [3] = 'Base Color Tint'})
        eq(count(w, 'colour: stock ' .. OWN .. ' on Class ' .. LEVEL .. 'BP_Studio_GameMenu_2.Mesh_Body: 2 param(s) '
            .. 'BaseTint, Base Color Tint'), 1, 'said once')
        eq(w.studio.stock_tints(), 2, "EVE's stock tint slots")
    end),
    -- Game log 30 Nov 2026 19:14: CH_P_EVE_Bayonetta_01's body instance names no tint, its master MA_CH_Standard_Ver03
    -- has 'Base Color Tint' (other instances override it there): that slot is tinted through the master.
    stock_tint_through_the_master = done(function()
        local w = world()
        local body = w.s1.MeshBody
        body.mats[0] = mat('/Game/B/MI_Body.MI_Body', {'ClearCoatColor'},
            mat('/Game/Art/Character/Generic/GlobalMasterMaterials/MA_CH_Standard_Ver03.MA_CH_Standard_Ver03', {}))
        w.studio.actor() w.studio.tick() w.studio.tick()
        local p = by(w, 'colour1')
        same(p[#p].parts[1].tints, {[0] = 'Base Color Tint'})
        eq(w.studio.stock_tints(), 1)
    end),
    stock_with_no_tint_parameter_is_said = done(function()
        local w = world()
        w.studio.actor() w.studio.tick()
        eq(w.studio.stock_tints(), 0)
        eq(count(w, 'colour: stock ' .. OWN .. ' on Class ' .. LEVEL .. 'BP_Studio_GameMenu_2.Mesh_Body: 0 param(s)'), 1)
    end),
    -- Game log 30 Nov 2026 19:17: a closet look with no body (hair, face, eyes) worn, an SB suit row hovered: SB's
    -- suit on Mesh_Body (empty at page open, then CH_P_EVE_29_TypeB) is tinted as a stock look, said once per mesh,
    -- counted for the Colour and options page. Our row again: the closet suit on Mesh_Body, painted as ours.
    a_head_only_look_tints_sbs_suit = done(function()
        local w = world()
        local body = w.s1.MeshBody
        body.SkeletalMesh = nil -- SB's clear between two cursor applies.
        ok(w.studio.show(HAIR_LOOK))
        w.studio.tick()
        body.SkeletalMesh = w.assets[SB_SUIT]
        body.mats[0] = mat('/Game/S/MI_Cloth.MI_Cloth', {}, mat('/Game/S/MA_CH_Standard_Cloth_Ver02.MA', {'Base Color Tint'}))
        body.mats[1] = mat('/Game/S/MI_BB.MI_BB', {'BaseTint'})
        w.studio.tick() w.studio.tick()
        eq(count(w, 'colour: stock ' .. SB_SUIT .. ' on Class ' .. LEVEL .. 'BP_Studio_GameMenu_2.Mesh_Body: 2 param(s) '
            .. 'Base Color Tint, BaseTint'), 1, "SB's suit said once")
        eq(count(w, 'colour: stock  on'), 0, 'no line for an empty mesh')
        eq(w.studio.stock_tints(), 2, "the Colour and options page sees SB's suit tints")
        local p = by(w, 'colour1')
        local part = p[#p].parts[1]
        eq(part.c, body) same(part.tints, {[0] = 'Base Color Tint', [1] = 'BaseTint'})
        local heads = 0
        for _, x in ipairs(p[#p].parts) do if x.head then heads = heads + 1 end end
        eq(heads, 1, 'the closet hair painted too')
        ok(w.studio.show({{fit = 'p.suit'}, HAIR_LOOK[1]}))
        w.studio.tick()
        eq(path(body), SUIT, 'our row: the closet suit back')
        p = by(w, 'colour1')
        eq(p[#p].parts[1].fit, 'p.suit', 'painted as our look') eq(p[#p].again, true, 'from scratch')
    end),
    -- Lily's stock outfit (SB's row on her list): her own painter tints her body slots, never her skin.
    lily_stock_tints = done(function()
        local w = world()
        local lily = w.s1.Lily_Mesh_Body
        lily.mats[0] = mat('/Game/L/MI_NPC_Lilly_Body_01.MI_NPC_Lilly_Body_01', {'BaseTint'}, mat(SKIN_PARENT))
        lily.mats[1] = mat('/Game/L/MI_Upper.MI_Upper', {'BaseTint'})
        w.studio.lily(false)
        w.studio.actor() w.studio.tick()
        local p = by(w, 'lily1')
        eq(p[#p].parts[1].c, lily) same(p[#p].parts[1].slots, {[1] = 'FullOutfit'})
        eq(w.studio.stock_tints(), 1, "Lily's side: her stock tint slots")
    end),
    -- sbo off: each colour painter gives its slots back (an empty paint) before SB's look comes back.
    stop_gives_the_stock_tints_back = done(function()
        local w = world()
        w.s1.MeshBody.mats[1] = mat('/Game/S/MI_Suit.MI_Suit', {'BaseTint'})
        w.studio.actor() w.studio.tick()
        w.studio.stop()
        local p, l = by(w, 'colour1'), by(w, 'lily1')
        same(p[#p].parts, {}, "EVE's painter gives back") same(l[#l].parts, {}, "Lily's painter gives back")
    end),
    -- Mesh_Body with no mesh or no slot (SB's clear between two cursor applies): nothing else of the studio is
    -- tinted (the weapon, an unnamed slot component).
    a_bare_mesh_body_tints_nothing_else = done(function()
        local w = world()
        w.s1.MeshBody.SkeletalMesh = nil
        local weapon = component(w, w.s1.path .. '.Mesh_Weapon', w.s1)
        weapon.SkeletalMesh = w.assets[SB_SUIT]
        weapon.mats[0] = mat('/Game/W/MI_Weapon.MI_Weapon', {'BaseTint'})
        w.s1.comps[#w.s1.comps + 1] = weapon
        w.studio.actor() w.studio.tick() w.studio.tick()
        for _, p in ipairs(by(w, 'colour1')) do
            for _, part in ipairs(p.parts) do ok(part.c ~= weapon, 'the weapon is never painted') end
        end
    end),
    -- A saved Lily choice with no studio (the menu closed): the tick never walks for one (FindAllOf walks every object).
    a_saved_lily_choice_walks_for_no_studio = done(function()
        local store = {save = function() return true end, load = function() return 'l.suit' end, clear = function() end}
        local w = world({lily_store = store})
        w.found = nil
        for _ = 1, 10 do w.now = w.now + 1.5; w.studio.tick() end
        eq(w.finds, 0, 'no walk with no page up')
        w.found = w.s1
        w.studio.lily(nil) w.studio.actor() w.studio.tick()
        eq(path(w.s1.Lily_Mesh_Body), LSUIT, 'the studio found by the page: her choice shows')
    end),
    -- From our Lily row to SB's: SB put the newly hovered costume on her first, ours is not given back over it.
    sbs_new_lily_costume_is_kept = done(function()
        local w = world()
        local lily = w.s1.Lily_Mesh_Body
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        eq(path(lily), LSUIT)
        lily.SkeletalMesh = w.assets[SB_SUIT] -- SB's apply of the SB row now hovered.
        w.studio.lily(false)
        w.studio.tick()
        eq(path(lily), SB_SUIT, "SB's new costume stays")
        w.studio.lily('l.suit') w.studio.tick()
        eq(path(lily), LSUIT, 'our row again: put on')
        w.studio.lily(false) w.studio.tick()
        eq(path(lily), SB_SUIT, "our mesh still on: SB's costume from before ours given back")
    end),
    -- Each shown look change dumps every skeletal component of the studio (K2_GetComponentsByClass) once per mesh:
    -- its name, mesh, each slot's material, parent and parameter names, the parent chain's too.
    -- Only with sbo closet debug on (closet/debug.lua); off, no dump and no line.
    a_look_change_dumps_the_studio_components = done(function()
        local w = world()
        w.s1.Lily_Mesh_Body.mats[1] = mat('/Game/L/MI_Upper.MI_Upper', {}, mat('/Game/L/MA_Up.MA_Up', {'BaseTint'}))
        local Debug = require('closet.debug')
        w.studio.actor() w.studio.tick()
        eq(count(w, 'studio: material dump'), 0, 'debug off: no dump')
        w = world()
        w.s1.Lily_Mesh_Body.mats[1] = mat('/Game/L/MI_Upper.MI_Upper', {}, mat('/Game/L/MA_Up.MA_Up', {'BaseTint'}))
        Debug.on = true
        w.studio.actor() w.studio.tick()
        eq(count(w, 'studio: material dump look mesh ' .. LILY_OWN), 1, 'Lily_Mesh_Body dumped by the walk')
        eq(count(w, 'slot 1 /Game/L/MI_Upper.MI_Upper parent /Game/L/MA_Up.MA_Up params vec:BaseTint'), 1,
            "the parent's parameter names")
        w.studio.tick()
        eq(count(w, 'studio: material dump look mesh ' .. LILY_OWN), 1, 'once per mesh')
        Debug.on = false
    end),
    -- S4 (sweep of c972e17c): after the custom outfit came off (closet body none) Mesh_Body kept drawing it while SB's
    -- rows were hovered: the studio dress had read our pack mesh as SB's own (a dress made again over a studio that
    -- still wore it), and SB dresses the studio again only on its own moves. With no body of ours a pack mesh on
    -- Mesh_Body is taken off: SB's own suit back (the last one SB put there, its overrides off).
    no_body_of_ours_gives_sbs_suit_back = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's preview of its hovered row.
        w.studio.tick() eq(path(w.s1.MeshBody), SUIT, 'our suit put on again')
        w.studio.forget() -- A tab change: the dress made again, the studio still wears our suit.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.s1.MeshBody:SetMaterial(0, mat('/Game/P/MI_Pack.MI_Pack'))
        ok(w.studio.show(HAIR_LOOK)) -- The suit off: a look with no body.
        w.studio.tick()
        eq(path(w.s1.MeshBody), SB_SUIT, "SB's own suit back on Mesh_Body")
        eq(w.s1.MeshBody.mats[0], nil, 'the pack override off')
        eq(count(w, "studio: SB's own suit back on Mesh_Body"), 1, 'one line')
        local sets = #w.sets
        w.studio.tick() eq(#w.sets, sets, 'once')
        -- SB's next preview stays.
        w.s1.MeshBody.SkeletalMesh = w.assets[OWN]
        w.studio.tick() eq(path(w.s1.MeshBody), OWN, "SB's own move stays")
        -- show(nil): the same.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.studio.forget()
        ok(w.studio.show(SUIT_LOOK)) ok(w.studio.show(nil))
        w.studio.tick()
        eq(path(w.s1.MeshBody), OWN, "SB's own suit back with no look of ours")
    end),
    -- characters' fit mode (o.stage_body answers its follower while a worn row shows): the look goes on the follower;
    -- SB's writes on Mesh_Body are characters' (no re-wear there, no SB suit given back by the closet); the quiet read
    -- watches the follower; off leaves a suit characters put on the follower since.
    a_worn_rows_follower_is_dressed = done(function()
        local fol
        local w = world({stage_body = function(a) return fol and a == fol.owner and fol or nil end})
        fol = component(w, w.s1.path .. '.SBOFit_1', w.s1)
        fol.SkeletalMesh = w.assets[LILY_OWN] -- The worn row's body.
        local HOT = require('closet.equip.studio').HOT
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 3 do w.studio.tick() end
        eq(path(fol), SUIT, 'the look on the follower') eq(path(w.s1.MeshBody), OWN, 'Mesh_Body untouched')
        fol.SkeletalMesh = w.assets[SB_SUIT] -- Another writer on the follower.
        w.now = w.now + HOT
        w.studio.tick()
        eq(path(fol), SUIT, 'seen within Studio.HOT: the look on again')
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's write on Mesh_Body (characters moves it).
        w.now = w.now + require('closet.equip.studio').RECHECK
        w.studio.tick()
        eq(path(w.s1.MeshBody), SB_SUIT, "Mesh_Body is characters' under a worn row")
        w.studio.forget() -- A tab change: the dress made again, the follower still wears our suit.
        ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
        eq(count(w, "SB's own suit back"), 0, "characters owns SB's suits there")
        eq(path(fol), SUIT, 'no suit of SB given back by the closet')
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        fol.SkeletalMesh = w.assets[SB_SUIT] -- characters puts SB's previewed suit on the follower.
        ok(w.studio.show(nil))
        eq(path(fol), SB_SUIT, "off leaves the suit characters put since")
    end),
    -- The look off a follower: characters (o.stage_off) puts on what shows without it inside that call, so no frame
    -- draws the head alone. The closet gives its own value back only when characters answers false or nothing (off).
    characters_show_what_a_look_leaves = done(function()
        for _, answer in ipairs({true, false, 'none'}) do
            local fol, asked
            local w = world({stage_body = function(a) return a == fol.owner and fol or nil end,
                stage_off = function(a, empty)
                    asked = a
                    eq(empty, false, 'the follower wore a mesh before')
                    if answer == true then fol:SetSkeletalMesh(nil) end
                    if answer ~= 'none' then return answer end
                end})
            fol = component(w, w.s1.path .. '.SBOFit_1', w.s1)
            fol.SkeletalMesh = w.assets[LILY_OWN]
            ok(w.studio.show(SUIT_LOOK))
            eq(path(fol), SUIT, 'the look on the follower') ok(asked == nil)
            ok(w.studio.show(nil))
            ok(asked == w.s1, 'asked with the studio')
            eq(path(fol), answer ~= true and LILY_OWN or nil, 'the off, characters answer ' .. tostring(answer))
        end
    end),
    -- No worn row (the export answers nil): off after SB's write on Mesh_Body gives her own mesh back, as before.
    no_worn_row_off_gives_her_own_back = done(function()
        local w = world({stage_body = function() return nil end})
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 3 do w.studio.tick() end
        eq(path(w.s1.MeshBody), SUIT, 'the look on Mesh_Body')
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's write.
        ok(w.studio.show(nil))
        eq(path(w.s1.MeshBody), OWN, 'her own mesh back')
    end),
    -- A worn row whose head is in her body (characters answers false): the closet dresses nothing on Mesh_Body and
    -- gives no SB suit back there; its quiet read sees no body.
    a_hide_face_row_gets_nothing = done(function()
        local w
        w = world({stage_body = function(a) if a == w.s1 then return false end end})
        local shown, why = w.studio.show(SUIT_LOOK)
        eq(shown, false) eq(why, 'EVE has no body mesh')
        for _ = 1, 3 do w.studio.tick() end
        eq(path(w.s1.MeshBody), OWN, 'Mesh_Body untouched')
        w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's write (characters takes it off her).
        w.now = w.now + require('closet.equip.studio').RECHECK
        for _ = 1, 3 do w.studio.tick() end
        eq(path(w.s1.MeshBody), SB_SUIT, 'nothing written on Mesh_Body')
        eq(count(w, "SB's own suit back"), 0, 'no SB suit given back')
        -- Its quiet read watches no body there: SB's writes on Mesh_Body (characters takes them off) are never read.
        ok(w.studio.show(nil))
        for _ = 1, 3 do w.studio.tick() end
        local body, reads = w.s1.MeshBody, 0
        rawset(body, '_mesh', rawget(body, 'SkeletalMesh'))
        rawset(body, 'SkeletalMesh', nil)
        setmetatable(body, {
            __index = function(t, k) if k == 'SkeletalMesh' then reads = reads + 1; return rawget(t, '_mesh') end end,
            __newindex = function(t, k, v)
                if k == 'SkeletalMesh' then rawset(t, '_mesh', v) else rawset(t, k, v) end
            end})
        w.L.paints = {}
        for i = 1, 40 do -- Every watched field has its turn.
            body.SkeletalMesh = w.assets[i % 2 == 0 and OWN or SB_SUIT]
            w.now = w.now + require('closet.equip.studio').HOT
            w.studio.tick()
        end
        eq(reads, 0, 'Mesh_Body never read')
    end),
    -- Measured in game (the studio's full tick 92 and 142 ms on the new studio after the Hair Salon): SB's suit was
    -- out of memory, so its give-back was one synchronous LoadAsset in the tick. It is asked async: our suit stays on
    -- until SB's is in, then SB's goes on with no synchronous load.
    sbs_suit_out_of_memory_comes_back_async = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local sync, asked = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        local kept = w.assets[SB_SUIT]
        w.s1.MeshBody.SkeletalMesh = kept -- SB's preview: its suit learned.
        w.studio.tick() eq(path(w.s1.MeshBody), SUIT, 'our suit put on again')
        w.studio.forget() -- The new studio after the Salon: the dress made again over our suit.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.assets[SB_SUIT] = nil -- Unloaded while the Salon showed.
        ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
        eq(#sync, 0, 'no synchronous load in the tick') same(asked, {SB_SUIT}, "SB's suit asked async")
        eq(path(w.s1.MeshBody), SUIT, 'our suit stays until it is in')
        w.studio.tick() eq(#asked, 1, 'asked once')
        -- Review (92 and 142 ms ticks): past ASYNC_WAIT it is asked again, never loaded in the tick.
        w.now = w.now + Studio.ASYNC_WAIT * 2
        w.studio.tick()
        eq(#sync, 0, 'past its wait: no synchronous load') eq(#asked, 2, 'asked again')
        eq(path(w.s1.MeshBody), SUIT, 'our suit stays')
        w.assets[SB_SUIT] = kept
        w.studio.tick()
        eq(path(w.s1.MeshBody), SB_SUIT, "SB's own suit back once in memory") eq(#sync, 0, 'still no synchronous load')
        -- Review of 1cd3c7b4: a second Salon trip of the same Lua load asks async again (the first ask was kept by
        -- path for good, so the second fell back to the synchronous load).
        w.now = w.now + Studio.ASYNC_WAIT * 5
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick() -- Our suit on, as before the first trip.
        w.studio.forget()
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.assets[SB_SUIT] = nil
        ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
        eq(#sync, 0, 'second trip: no synchronous load')
        same(asked, {SB_SUIT, SB_SUIT, SB_SUIT}, 'second trip: asked async (the first trip asked twice)')
        eq(path(w.s1.MeshBody), SUIT, 'second trip: our suit stays until it is in')
        w.assets[SB_SUIT] = kept
        w.studio.tick()
        eq(path(w.s1.MeshBody), SB_SUIT, "second trip: SB's suit back") eq(#sync, 0, 'second trip: still no sync load')
    end),
    -- Review of 1cd3c7b4: a later unload asks again. review (ticks of 92 and 142 ms, a synchronous
    -- load of SB's suit): an ask past ASYNC_WAIT is asked async again, never loaded on the game thread.
    an_expired_ask_is_asked_again_never_loaded = done(function()
        local w = world()
        local Studio = require('closet.equip.studio')
        local sync, asked = {}, {}
        LoadAsset = function(p) sync[#sync + 1] = p end
        Studio.done_loading = function() return true end
        Studio.load_async = function(p) asked[#asked + 1] = p end
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        local kept = w.assets[SB_SUIT]
        w.s1.MeshBody.SkeletalMesh = kept
        w.studio.tick()
        for trip = 1, 2 do
            ok(w.studio.show(SUIT_LOOK)) w.studio.tick() -- Our suit on, as before the Salon.
            w.studio.forget()
            ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
            w.assets[SB_SUIT] = nil
            ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
            eq(#asked, 2 * trip - 1, 'trip ' .. trip .. ': asked async') eq(#sync, 0, 'trip ' .. trip .. ': no sync load')
            w.now = w.now + Studio.ASYNC_WAIT * 2 -- Not in after its wait.
            w.studio.tick()
            eq(#sync, 0, 'trip ' .. trip .. ': no synchronous load past the wait')
            eq(#asked, 2 * trip, 'trip ' .. trip .. ': asked again') eq(path(w.s1.MeshBody), SUIT, 'our suit stays')
            w.assets[SB_SUIT] = kept -- The second ask brought it.
            w.studio.tick()
            eq(path(w.s1.MeshBody), SB_SUIT, 'trip ' .. trip .. ": SB's suit back") eq(#sync, 0)
            w.now = w.now + Studio.ASYNC_WAIT * 5
        end
    end),
    -- Review of 539aa70e: a variant pick (Fits.choose, options.lua) puts a new fit into Fits.PACKS in place. Its mesh
    -- is ours from then on, so S4 still gives SB's suit back when the look drops it.
    variant_mesh_counts_as_ours = done(function()
        local V2 = '/Game/P/V2.V2'
        local w = world()
        w.assets[V2] = mesh(V2, 4)
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        local Fits = require('closet.fits')
        local v2 = {}
        for k, v in pairs(Fits.PACKS['p.suit']) do v2[k] = v end
        v2.Mesh = V2
        Fits.PACKS['p.suit'] = v2 -- The same table: only the entry changes.
        Fits.REV = Fits.REV + 1 -- As Fits.choose and options.lua's fallback count it.
        w.studio.forget()
        w.s1.MeshBody.SkeletalMesh = w.assets[V2] -- Variant 2 on Mesh_Body.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
        eq(path(w.s1.MeshBody), OWN, "SB's own suit back after a variant pick")
    end),
    -- In game on 7 Dec 2026: PsylockeSwimsuit_P is worn as a base body in its sidecar's pinned variant 2 (Fits.pinned),
    -- whose mesh is not the chosen variant's in Fits.PACKS. The studio read that mesh as SB's own suit and put it back
    -- on No base body, while SB said Keyhole Suit. Every variant's mesh of a fit is ours.
    pinned_variant_mesh_counts_as_ours = done(function()
        local V2 = '/Game/P/V2.V2'
        local w = world()
        w.assets[V2] = mesh(V2, 4)
        local Fits = require('closet.fits')
        Fits.PACKS['p.suit'].Variants = {{Mesh = Fits.PACKS['p.suit'].Mesh}, {Mesh = V2}} -- As Fits.pack makes it.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        w.studio.forget()
        w.s1.MeshBody.SkeletalMesh = w.assets[V2] -- The pinned variant 2 on Mesh_Body.
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        ok(w.studio.show(HAIR_LOOK)) w.studio.tick()
        eq(path(w.s1.MeshBody), OWN, "SB's own suit back, not the pinned variant's mesh")
    end),
    -- Rank 1 of the hide-option map (UE4SS-user39.log: each Equipment page option press logged 'closet: N pieces of',
    -- the whole look worn again, the body shown a frame without its options, colours and shape): the same look shown
    -- again wears nothing. A toggle change shows the sections again on the mesh worn, applied() kept: the painters go
    -- on with no paint from scratch.
    the_same_look_with_a_toggle_change_wears_nothing = done(function()
        local map, changes = {}, 0
        local w = world({toggles = function() return map end})
        w.L.options.changes = function() return changes end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 3 do w.studio.tick() end
        eq(count(w, 'pieces of p.suit'), 1, 'the look worn once')
        local sets = #w.sets
        w.L.paints = {}
        map, changes = {['p.suit'] = {[1] = false}}, 1
        ok(w.studio.show({{fit = 'p.suit'}})) -- The page's look: the same words in another table.
        eq(count(w, 'pieces of p.suit'), 1, 'not worn again')
        eq(#w.sets, sets, 'no SetSkeletalMesh')
        eq(w.s1.MeshBody.hidden['0:1'], true, 'the section turned off hidden')
        w.studio.tick()
        ok(#eves(w) > 0, 'painted at the next tick')
        for _, p in ipairs(eves(w)) do eq(p.again, false, p.layer .. ' goes on: applied() kept') end
        map, changes = {}, 2
        ok(w.studio.show(SUIT_LOOK))
        eq(w.s1.MeshBody.hidden['0:1'], nil, 'shown again')
        eq(count(w, 'pieces of p.suit'), 1, 'still not worn again')
        changes = 3 -- A colour or number step: the painters repaint, nothing is shown again.
        ok(w.studio.show(SUIT_LOOK))
        eq(count(w, 'pieces of p.suit'), 1) eq(#w.sets, sets)
    end),
    -- Game check of ca0b5a4d: 'sbo closet option <fit> toggle 3 off' typed while the Equipment page showed hid the
    -- jacket on EVE in the world. The studio body kept it until the next page press (no show call). A toggle change
    -- now shows at the studio's next tick (options.changes() wakes a full tick), with no wear.
    a_toggle_change_with_no_show_shows_at_the_next_tick = done(function()
        local map, changes = {}, 0
        local w = world({toggles = function() return map end})
        w.L.options.changes = function() return changes end
        ok(w.studio.show(SUIT_LOOK))
        for _ = 1, 3 do w.studio.tick() end
        local sets = #w.sets
        map, changes = {['p.suit'] = {[1] = false}}, 1
        w.studio.tick()
        eq(w.s1.MeshBody.hidden['0:1'], true, 'the section turned off hidden with no show')
        eq(count(w, 'pieces of p.suit'), 1, 'not worn again')
        eq(#w.sets, sets, 'no SetSkeletalMesh')
        map, changes = {}, 2
        w.studio.tick()
        eq(w.s1.MeshBody.hidden['0:1'], nil, 'shown again')
        ok(w.studio.show(SUIT_LOOK)) -- The page's show after the tick finds nothing to show again.
        eq(count(w, 'pieces of p.suit'), 1)
    end),
    -- A variant pick of the look shown puts the look on again (dress.again): no wear, the variant's mesh on.
    the_same_look_with_a_variant_change_puts_it_on_again = done(function()
        local V2 = '/Game/P/V2.V2'
        local w = world()
        w.assets[V2] = mesh(V2, 4)
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        local Fits = require('closet.fits')
        local v2 = {}
        for k, v in pairs(Fits.PACKS['p.suit']) do v2[k] = v end
        v2.Mesh = V2
        Fits.PACKS['p.suit'] = v2 -- As Fits.choose puts a variant's fit.
        Fits.REV = Fits.REV + 1
        ok(w.studio.show(SUIT_LOOK))
        eq(path(w.s1.MeshBody), V2, 'the variant on')
        eq(count(w, 'pieces of p.suit'), 1, 'put on again, not worn')
    end),
    -- Another look still wears. The same look after SB's own look (show(nil)) wears again too.
    a_new_look_still_wears = done(function()
        local w = world()
        ok(w.studio.show(SUIT_LOOK)) w.studio.tick()
        ok(w.studio.show({{fit = 'p.suit'}, {fit = 'h.hair', slots = {'Hair'}}}))
        eq(count(w, 'pieces of p.suit + h.hair'), 1, 'another look worn')
        eq(path(w.s1.Mesh_Frindge), HAIR, 'its hair on')
        ok(w.studio.show(nil))
        ok(w.studio.show(SUIT_LOOK))
        eq(count(w, 'pieces of p.suit;'), 2, "the same look after SB's own look worn again")
        eq(path(w.s1.MeshBody), SUIT)
    end),
    -- Rank 6 of the hide-option map: a toggle change of a comrade's worn outfit shows its sections again on its body
    -- (its dress's reshow), with no wear. Before, it took effect only at its next wear.
    a_comrade_toggle_change_shows_its_sections_again = done(function()
        local map, changes = {}, 0
        local w = world({toggles = function() return map end})
        w.L.options.changes = function() return changes end
        local lily = w.s1.Lily_Mesh_Body
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        eq(path(lily), LSUIT, 'her outfit on')
        local sets = #w.sets
        map, changes = {['l.suit'] = {[2] = false}}, 1
        w.studio.tick()
        eq(lily.hidden['0:2'], true, 'the section turned off hidden')
        eq(#w.sets, sets, 'not worn again')
        map, changes = {}, 2
        w.studio.tick()
        eq(lily.hidden['0:2'], nil, 'shown again')
    end),
    -- Game log 7 Dec 2026 ('options: EveforLily variant 2..5', no new 'lily: preview'): a variant pick of the outfit
    -- previewed on a comrade puts it on again with the variant's mesh.
    a_comrade_variant_change_puts_it_on_again = done(function()
        local V2, changes = '/Game/L/LilyV2.LilyV2', 0
        local w = world()
        w.L.options.changes = function() return changes end
        w.assets[V2] = mesh(V2, 4)
        local lily = w.s1.Lily_Mesh_Body
        w.studio.lily('l.suit')
        w.studio.actor() w.studio.tick()
        eq(path(lily), LSUIT, 'her outfit on')
        local Fits = require('closet.fits')
        local v2 = {}
        for k, v in pairs(Fits.PACKS['l.suit']) do v2[k] = v end
        v2.Mesh = V2
        Fits.PACKS['l.suit'] = v2 -- As Fits.choose puts a variant's fit.
        Fits.REV, changes = Fits.REV + 1, 1
        w.studio.tick()
        eq(path(lily), V2, 'the variant on Lily')
    end),
    sb_previews_follow_past_a_mesh_no_stock_row_names = done(function()
        -- Nexus report (8 Dec 2026): after Stargazer Suit the studio stayed on it for every later stock row.
        local STOCK1 = '/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01.CH_P_EVE_01'
        local STAR = '/Game/Art/Character/PC/CH_P_EVE_77/CH_P_EVE_77_LongHair.CH_P_EVE_77_LongHair'
        local w = world()
        w.assets[STOCK1] = mesh(STOCK1, 4) w.assets[STAR] = mesh(STAR, 4)
        local Fits = require('closet.fits')
        local s = {} for k, v in pairs(Fits.PACKS['p.suit']) do s[k] = v end
        s.Mesh, s.UniqueFitID, s.Origin = STOCK1, 'SB.BS_01', 'original'
        Fits.PACKS['SB.BS_01'] = s; Fits.REV = Fits.REV + 1
        ok(w.studio.show(nil)) w.studio.actor()
        local function sb(p) w.s1.MeshBody.SkeletalMesh = w.assets[p]; for _ = 1, 30 do w.studio.tick(); w.now = w.now + 0.3 end end
        sb(STOCK1) sb(STAR) sb(STOCK1)
        eq(path(w.s1.MeshBody), STOCK1)
        Fits.PACKS['SB.BS_01'] = nil; Fits.REV = Fits.REV + 1
    end),
    -- Game test of 5f30b9edc (UE4SS-ol8e.log 22:50:55.080 and 22:55:32.856): Black Kunoichi (a stock suit SB does not
    -- own, worn by the closet) was read as SB's own suit while our dress wore it. A pack's outfit made on Planet Diving's
    -- mesh made SB's real suit count as ours. On SB's row EVE then showed Black Kunoichi, which nobody had picked.
    a_stock_suit_we_wore_is_never_sbs_own = done(function()
        local KUNOICHI = '/Game/Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16.CH_P_EVE_16'
        local PEARL = '/Game/Art/Character/PC/CH_P_EVE_35/CH_P_EVE_35.CH_P_EVE_35'
        local Fits
        local function shop(on_sbs_mesh)
            local w = world()
            Fits = require('closet.fits')
            local function stock(id, p)
                w.assets[p] = mesh(p, 4)
                local s = {} for k, v in pairs(Fits.PACKS['p.suit']) do s[k] = v end
                s.Mesh, s.UniqueFitID, s.Origin = p, id, 'original'
                Fits.PACKS[id] = s
            end
            stock('SB.BS_08', KUNOICHI) stock('SB.BS_19', PEARL) stock('SB.BS_03', SB_SUIT)
            if on_sbs_mesh then Fits.PACKS['p.suit'].Mesh = SB_SUIT end -- A pack's outfit on Planet Diving's mesh.
            Fits.REV = Fits.REV + 1
            w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] -- SB's own suit.
            return w
        end
        local function wear(w, fit) ok(w.studio.show(fit and {{fit = fit}} or nil)) w.studio.tick() w.studio.tick() end
        for _, on_sbs_mesh in ipairs({false, true}) do
            local tag = on_sbs_mesh and "a pack outfit on SB's mesh: " or 'no pack: '
            local w = shop(on_sbs_mesh)
            wear(w, 'SB.BS_08') eq(path(w.s1.MeshBody), KUNOICHI, tag .. 'Black Kunoichi worn')
            wear(w) eq(path(w.s1.MeshBody), SB_SUIT, tag .. "off: SB's own suit")
            wear(w, 'SB.BS_19') eq(path(w.s1.MeshBody), PEARL, tag .. 'Black Pearl worn')
            -- The menu closed and opened: the dress made again over a studio that still wears Black Pearl.
            w.studio.forget()
            wear(w, 'SB.BS_19') wear(w)
            eq(path(w.s1.MeshBody), SB_SUIT, tag .. "after a reopen SB's row shows SB's own suit")
            -- SB's own preview of a suit we wore before is SB's.
            w.s1.MeshBody.SkeletalMesh = w.assets[KUNOICHI]
            w.studio.tick() eq(path(w.s1.MeshBody), KUNOICHI, tag .. "SB's own move stays")
            -- Task OL8h: the closet left Black Pearl on the studio, the next menu's studio is a new one and SB put
            -- Black Pearl on it itself: SB's own suit, never swapped for the one SB wore before. We wear our
            -- hair over it.
            wear(w, 'SB.BS_19') w.studio.forget()
            local s2 = actor(w, 'BP_Studio_GameMenu_9')
            s2.MeshBody.SkeletalMesh = w.assets[PEARL]
            w.found = s2
            wear(w, 'h.hair')
            eq(path(s2.MeshBody), PEARL, tag .. "SB's own Black Pearl on a new studio stays")
            w.found = w.s1
            w.studio.forget() w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] wear(w)
            -- A pack outfit on SB's mesh taken off: SB's suit, no write a tick.
            if on_sbs_mesh then
                w.s1.MeshBody.SkeletalMesh = w.assets[SB_SUIT] w.studio.tick()
                wear(w, 'p.suit') wear(w)
                eq(path(w.s1.MeshBody), SB_SUIT, tag .. 'its own look off')
                local sets = #w.sets
                w.studio.tick() eq(#w.sets, sets, tag .. 'no write a tick')
            end
        end
    end),
    -- Task OL6: an Online look shown here with a suit's variant ({fit, variant}: closet_studio_look's) wears that
    -- variant on the studio alone. It is never chosen in Fits: world EVE's own variant stays (the options file too).
    a_previewed_variant_never_changes_eves_own = done(function()
        local V2 = '/Game/P/V2.V2'
        local w = world()
        w.assets[V2] = mesh(V2, 4)
        local Fits = require('closet.fits')
        local two = item('p.two', 'FullOutfit', SUIT)
        two.Variants[2] = {Mesh = V2, HiddenMats = {}}
        Fits.ITEMS['p.two'] = two
        Fits.PACKS['p.two'] = Fits.pack(two, 1)
        local eves = Fits.PACKS['p.two']
        ok(w.studio.show({{fit = 'p.two', variant = 2}})) w.studio.tick()
        eq(path(w.s1.MeshBody), V2, 'the preview in its variant')
        ok(rawequal(Fits.PACKS['p.two'], eves), "EVE's own fit stays") eq(Fits.PACKS['p.two'].Variant, 1)
        eq(Fits.CHOSEN['p.two'], nil, 'no variant chosen')
        w.studio.tick()
        eq(count(w, 'pieces of p.two'), 1, 'worn once: the preview fit is one table')
        ok(w.studio.show({{fit = 'p.two', variant = 1}})) w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, 'variant 1 asked: worn')
        ok(w.studio.show({{fit = 'p.two', variant = 2}})) w.studio.tick()
        ok(w.studio.show({{fit = 'p.two'}})) w.studio.tick()
        eq(path(w.s1.MeshBody), SUIT, "no variant named: EVE's own")
    end),
})
