-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons tab's core (closet/weapon.lua) over fakes: rows (Blood Edge, then EVE's CNS weapons by name, variants in
-- pack order), a pick saved and worn on the component whose mesh is Blood Edge's, worn again on a new component after
-- SB replaces it, a pack gone at load (Blood Edge, one line, line cleared), a pick not found while a pack is unread
-- (Blood Edge, line kept), a mesh that fails usable (nothing set, one line per path), Blood Edge given back as SB's own
-- mesh object.
local run = dofile('tests/lua/closet/run.lua')
local BLOOD = '/Game/Art/Character/Weapon/Sword/CH_W_Sword_01/CH_W_Sword_01.CH_W_Sword_01'
local SPEAR_CL, SPEAR_OP = '/Game/Mods/Dia/DIA_SPEAR_CL.DIA_SPEAR_CL', '/Game/Mods/Dia/DIA_SPEAR_OP.DIA_SPEAR_OP'
local AXE = '/Game/Mods/Axe/AXE.AXE'

local function mesh(path) return {path = path, Skeleton = {}} end
local function component(path)
    local c = {SkeletalMesh = mesh(path), sets = {}, alive = true}
    function c:SetSkeletalMesh(m, reinit) self.sets[#self.sets + 1] = m; self.SkeletalMesh = m end
    return c
end
local CATALOGUE = {
    spear = {UniqueFitID = 'spear', Slot = 'Weapon', CharacterID = 'EVE', DisplayName = 'Spear - Dia Elias',
        Image = '/Game/Mods/Dia/T_Spear', Variants = {{Mesh = SPEAR_CL, Name = 'Closed'}, {Mesh = SPEAR_OP,
        Name = 'Open'}}},
    axe = {UniqueFitID = 'axe', Slot = 'Weapon', DisplayName = 'Axe', Variants = {{Mesh = AXE, Name = 'Axe'}}},
    lily_gun = {UniqueFitID = 'lily_gun', Slot = 'Weapon', CharacterID = 'LILY', DisplayName = 'Gun',
        Variants = {{Mesh = '/Game/Gun.Gun'}}},
    suit = {UniqueFitID = 'suit', Slot = 'FullOutfit', CharacterID = 'EVE', DisplayName = 'Suit',
        Variants = {{Mesh = '/Game/Suit.Suit'}}},
}

local function rig(opts)
    opts = opts or {}
    local r = {log = {}, saved = {}, line = opts.line, bad = opts.bad or {}, loads = {}, now = 0, scans = 0, reads = 0}
    r.sword = component(BLOOD)
    r.sword.name = 'Sword'
    r.comps = {component('/Game/Other.Other'), r.sword}
    r.catalogue = opts.catalogue or CATALOGUE
    r.pawn = {}
    package.loaded['closet.weapon'] = nil
    r.Weapon = require('closet.weapon')
    r.w = r.Weapon.new({
        items = function() return r.catalogue end,
        usable = function(path)
            r.loads[#r.loads + 1] = path
            if r.bad[path] then return nil, path .. ' not found' end
            return mesh(path)
        end,
        pawn = function() return r.pawn end,
        components = function() r.scans = r.scans + 1; return r.comps end,
        mesh_path = function(c) return c.SkeletalMesh and c.SkeletalMesh.path end,
        valid = function(x) return x ~= nil and x.alive ~= false end,
        store = function() r.reads = r.reads + 1; return r.line end,
        ready = opts.ready, clock = function() return r.now end, unread = opts.unread, loading = opts.loading,
        save = function(line) r.saved[#r.saved + 1] = line or 'nil'; r.line = line end,
        log = function(m) r.log[#r.log + 1] = m end,
        name = function(x) return x.name or '?' end, quiet = opts.quiet, missed = opts.missed,
        words = function() return {closet = {equip = {blood_edge = 'Blood Edge'}}} end,
    })
    return r
end
local function ids(rows)
    local out = {}
    for i, row in ipairs(rows) do out[i] = row.id end
    return out
end

local tests = {
    rows_are_blood_edge_then_eves_weapons_by_name = function()
        local r = rig()
        local rows = r.w.rows()
        same(ids(rows), {'weapon:stock', 'weapon:axe:1', 'weapon:spear:1', 'weapon:spear:2'}, 'order')
        same(rows[1], {id = 'weapon:stock', text = 'Blood Edge', stock = true}, 'stock row')
        same(rows[3], {id = 'weapon:spear:1', fit = 'spear', v = 1, text = 'Spear - Dia Elias · Closed',
            icon = '/Game/Mods/Dia/T_Spear'}, 'variant row')
        eq(r.w.worn(), 'weapon:stock', 'Blood Edge worn at first')
    end,
    -- Issue 115: the kept Red Queen loaded on the game thread at the world's start held a pass for 1170 ms. While the
    -- pick's mesh loads async (o.loading) nothing is set or loaded, also in the tick the kept line settles in.
    a_kept_pick_waits_for_its_async_load = function()
        local busy, asked, settled = true, {}, false
        local r = rig({line = 'weapon spear 2', ready = function() return settled end,
            loading = function(path) asked[#asked + 1] = path; return busy end})
        r.w.restore()
        settled = true -- The catalogue's read ends: this tick settles the line, then applies it.
        r.w.tick()
        eq(r.w.worn(), 'weapon:spear:2', 'the pick settled')
        same(asked, {SPEAR_OP}, 'its mesh asked')
        same(r.loads, {}, 'no load on the game thread')
        eq(r.sword.SkeletalMesh.path, BLOOD, 'Blood Edge stays on')
        busy = false
        r.w.tick()
        eq(r.sword.SkeletalMesh.path, SPEAR_OP, 'worn once it is in')
    end,
    a_rows_mesh_is_told_without_a_load = function()
        local r = rig()
        eq(r.w.mesh('weapon:spear:2'), SPEAR_OP) eq(r.w.mesh('weapon:stock'), BLOOD)
        eq(r.w.mesh('weapon:gone:1'), nil) eq(r.w.mesh('weapon:spear:9'), nil)
        eq(#r.loads, 0)
    end,
    pick_saves_the_line_and_wears_it_on_the_sword = function()
        local r = rig()
        ok(r.w.pick('weapon:spear:2'))
        same(r.saved, {'weapon spear 2'}, 'saved')
        eq(r.w.worn(), 'weapon:spear:2')
        eq(r.sword.SkeletalMesh.path, SPEAR_OP, 'worn now')
        same(r.comps[1].sets, {}, 'the other component untouched')
        r.w.tick()
        eq(#r.sword.sets, 1, 'a tick with the pick on sets nothing more')
    end,
    tick_puts_the_pick_back_when_sb_resets_the_mesh = function()
        local r = rig()
        r.w.pick('weapon:axe:1')
        r.sword.SkeletalMesh = mesh(BLOOD) -- An equip change.
        r.w.tick()
        eq(r.sword.SkeletalMesh.path, AXE)
        eq(#r.sword.sets, 2)
    end,
    a_replaced_component_is_dropped_and_the_new_one_worn = function()
        local r = rig()
        r.w.pick('weapon:axe:1')
        local old = r.sword
        old.alive = false -- A world load: SB's new pawn has a new sword component.
        local new = component(BLOOD)
        r.comps = {new}
        r.w.tick()
        eq(new.SkeletalMesh.path, AXE, 'the new one worn')
        eq(#old.sets, 1, 'never the stale one')
    end,
    the_sword_found_by_the_mesh_we_put_on = function()
        local r = rig()
        r.w.pick('weapon:axe:1')
        r.sword.alive = false
        local again = component(AXE) -- Still ours, on a component the cache lost.
        r.comps = {component('/Game/Other.Other'), again}
        r.w.pick('weapon:spear:1')
        eq(again.SkeletalMesh.path, SPEAR_CL)
    end,
    blood_edge_puts_back_sbs_own_mesh_object = function()
        local r = rig()
        local own = r.sword.SkeletalMesh
        r.w.pick('weapon:spear:1')
        r.loads = {}
        ok(r.w.pick('weapon:stock'))
        ok(r.sword.SkeletalMesh == own, 'the object read before the first swap')
        same(r.loads, {}, 'no load of a guessed path')
        same(r.saved, {'weapon spear 1', 'nil'}, 'the line cleared')
        eq(r.w.worn(), 'weapon:stock')
    end,
    blood_edge_loaded_only_when_no_original_was_read = function()
        local r = rig()
        r.w.pick('weapon:spear:1')
        r.sword.alive = false
        r.comps = {component(SPEAR_CL)}
        package.loaded['closet.weapon'] = nil
        -- A fresh module (a Lua reload) with the spear still on: the sword is found by the restored pick's mesh.
        r.line = 'weapon spear 1'
        local w = require('closet.weapon').new({
            items = function() return r.catalogue end,
            usable = function(path) r.loads[#r.loads + 1] = path; return mesh(path) end,
            pawn = function() return {} end, components = function() return r.comps end,
            mesh_path = function(c) return c.SkeletalMesh.path end, valid = function(x) return x ~= nil and x.alive ~= false end,
            store = function() return r.line end, save = function(l) r.line = l end, log = function() end,
            words = function() return {closet = {equip = {blood_edge = 'Blood Edge'}}} end,
        })
        w.restore()
        w.tick()
        r.loads = {}
        w.pick('weapon:stock')
        same(r.loads, {BLOOD}, 'Blood Edge through usable')
        eq(r.comps[1].SkeletalMesh.path, BLOOD)
    end,
    restore_wears_the_kept_pick = function()
        local r = rig({line = 'weapon spear 2'})
        r.w.restore()
        eq(r.w.worn(), 'weapon:spear:2')
        r.w.tick()
        eq(r.sword.SkeletalMesh.path, SPEAR_OP)
    end,
    a_pack_gone_at_load_is_blood_edge_with_one_line = function()
        local r = rig({line = 'weapon gone 1'})
        r.w.restore()
        eq(r.w.worn(), 'weapon:stock')
        same(r.saved, {'nil'}, 'the line cleared')
        eq(#r.log, 1)
        ok(r.log[1]:find('gone', 1, true), r.log[1])
        r.w.tick()
        same(r.sword.sets, {}, 'nothing worn')
    end,
    -- Review of PR 65: a pack the read could not open may hold the pick. Blood Edge is worn, the line is kept for the
    -- next load (as the dress restore keeps its file).
    a_pick_not_found_while_a_pack_is_unread_keeps_its_line = function()
        local r = rig({line = 'weapon locked 1', unread = function() return 1 end})
        r.w.restore()
        eq(r.w.worn(), 'weapon:stock')
        same(r.saved, {}, 'the line kept')
        eq(r.line, 'weapon locked 1')
        eq(#r.log, 1)
        ok(r.log[1]:find('the line kept', 1, true), r.log[1])
    end,
    a_mesh_that_fails_usable_sets_nothing_and_says_it_once = function()
        local r = rig({bad = {[AXE] = true}})
        local done, why = r.w.pick('weapon:axe:1')
        eq(done, false)
        ok(why and why:find(AXE, 1, true), why)
        eq(r.w.worn(), 'weapon:stock', 'not taken')
        same(r.saved, {}, 'not saved')
        r.w.tick(); r.w.tick()
        same(r.sword.sets, {}, 'nothing set')
        local n = 0
        for _, l in ipairs(r.log) do if l:find(AXE, 1, true) then n = n + 1 end end
        eq(n, 1, 'one line per path')
        ok(r.w.pick('weapon:stock'), 'Blood Edge still selectable')
        eq(r.w.worn(), 'weapon:stock')
    end,
    a_kept_pick_that_fails_usable_says_it_once_a_path = function()
        local r = rig({bad = {[AXE] = true}, line = 'weapon axe 1'})
        r.w.restore()
        r.w.tick(); r.w.tick()
        same(r.sword.sets, {}, 'nothing set')
        eq(#r.log, 1, 'one line')
        ok(r.w.pick('weapon:stock'), 'Blood Edge still selectable')
    end,
    no_sword_says_it_once = function()
        local r = rig()
        r.comps = {component('/Game/Other.Other')}
        ok(r.w.pick('weapon:axe:1'), 'kept for when the sword shows')
        r.w.tick(); r.w.tick()
        eq(#r.log, 1, 'one line')
        r.comps = {r.sword}
        r.now = r.now + 1 -- A missed sword is looked for again a second later.
        r.w.tick()
        eq(r.sword.SkeletalMesh.path, AXE, 'worn once it shows')
    end,
    restore_waits_for_the_catalogue = function()
        local r = rig({line = 'weapon spear 2', catalogue = {}})
        r.w.restore()
        same(r.saved, {}, 'the line kept')
        same(r.log, {}, 'not called gone')
        r.w.tick()
        same(r.saved, {}, 'still kept while the catalogue is empty')
        r.catalogue = CATALOGUE -- The first read ends.
        r.w.tick()
        eq(r.w.worn(), 'weapon:spear:2', 'restored on a later tick')
        eq(r.sword.SkeletalMesh.path, SPEAR_OP, 'and worn')
        same(r.saved, {}, 'never cleared')
    end,
    a_pick_before_the_catalogue_is_read_wins = function()
        local r = rig({line = 'weapon spear 2', catalogue = {}})
        r.w.restore()
        r.catalogue = CATALOGUE
        r.w.pick('weapon:axe:1')
        r.w.tick()
        eq(r.w.worn(), 'weapon:axe:1')
    end,
    another_writers_mesh_is_left_alone = function()
        local r = rig()
        r.sword.SkeletalMesh = mesh(BLOOD)
        r.w.tick() -- Found and cached with Blood Edge on.
        r.sword.SkeletalMesh = mesh('/Game/OtherMod/Katana.Katana')
        r.w.tick(); r.w.tick()
        same(r.sword.sets, {}, 'no pick, nothing of ours on: untouched')
        r.w.pick('weapon:stock')
        same(r.sword.sets, {}, 'Blood Edge picked: still untouched')
    end,
    a_reload_with_our_mesh_on_takes_it_as_ours = function()
        local r = rig({line = 'weapon spear 1'})
        r.sword.SkeletalMesh = mesh(SPEAR_CL) -- An earlier Lua load put it on.
        r.w.restore()
        r.w.tick()
        same(r.sword.sets, {}, 'already on')
        r.w.pick('weapon:stock')
        eq(r.sword.SkeletalMesh.path, BLOOD, 'taken off: it was ours')
    end,
    a_new_pawn_finds_the_sword_again = function()
        local r = rig()
        r.w.pick('weapon:axe:1')
        local old = r.sword -- Still valid until GC.
        r.pawn = {} -- A world load: a new EVE.
        local new = component(BLOOD)
        r.comps = {new}
        r.w.tick()
        eq(new.SkeletalMesh.path, AXE, 'the new pawn sword worn')
        eq(#old.sets, 1, 'not the old pawn sword')
    end,
    an_id_with_spaces_round_trips_through_the_store = function()
        local id = 'AiK  Weapon_CyberSwordX_12018' -- A real pack's UniqueFitID, two spaces.
        local cat = {[id] = {UniqueFitID = id, Slot = 'Weapon', CharacterID = 'EVE', DisplayName = 'Cyber Sword',
            Variants = {{Mesh = AXE}, {Mesh = SPEAR_CL}}}}
        local r = rig({catalogue = cat})
        ok(r.w.pick('weapon:' .. id .. ':2'))
        same(r.saved, {'weapon ' .. id .. ' 2'})
        local again = rig({catalogue = cat, line = r.line})
        again.w.restore()
        eq(again.w.worn(), 'weapon:' .. id .. ':2', 'restored')
        same(again.saved, {}, 'not called gone')
    end,
    an_empty_outfit_name_is_the_display_name_alone = function()
        local r = rig({catalogue = {x = {UniqueFitID = 'x', Slot = 'Weapon', DisplayName = 'Cyber Sword',
            Variants = {{Mesh = AXE, Name = ''}}}}})
        eq(r.w.rows()[2].text, 'Cyber Sword')
    end,
    an_unknown_row_is_refused = function()
        local r = rig()
        local done = r.w.pick('weapon:nope:1')
        eq(done, false)
        same(r.saved, {}, 'nothing saved')
    end,
    -- Review of 7328b86d (a full component scan each pass while no sword is found): with no pick and nothing of ours
    -- on there is no look at all; a miss is looked for again a second later, or at once on a new pawn.
    no_pick_never_looks_for_the_sword = function()
        local r = rig()
        r.comps = {component('/Game/OtherMod/Katana.Katana')}
        r.w.tick(); r.w.tick(); r.w.tick()
        eq(r.scans, 0, 'no scan') same(r.log, {}, 'no line')
    end,
    a_missing_sword_is_looked_for_once_a_second = function()
        local r = rig()
        r.comps = {component('/Game/Other.Other')}
        r.w.pick('weapon:axe:1')
        r.w.tick(); r.w.tick(); r.w.tick()
        eq(r.scans, 1, 'one scan in the second')
        r.now = r.now + 1
        r.w.tick()
        eq(r.scans, 2, 'again a second later')
        r.pawn = {}
        r.w.tick()
        eq(r.scans, 3, 'at once on a new pawn')
    end,
    components_not_readable_yet_say_nothing = function()
        local r = rig()
        r.comps = nil
        r.w.pick('weapon:axe:1')
        r.now = r.now + 1
        r.w.tick()
        same(r.log, {}, 'no "no sword" line')
    end,
    -- Review of 7328b86d (the store read from disk each frame while the restore waited): the line is read once; a
    -- catalogue not read keeps it, a read one without its pack is Blood Edge with one line.
    the_kept_line_is_read_once_while_the_catalogue_is_unread = function()
        local read = false
        local r = rig({line = 'weapon spear 2', catalogue = {}, ready = function() return read end})
        r.w.restore()
        for _ = 1, 5 do r.w.tick() end
        eq(r.reads, 1, 'one read') same(r.saved, {}, 'kept while unread') same(r.log, {}, 'no line')
        read = true -- The read ended with no pack.
        r.w.tick(); r.w.tick()
        eq(r.reads, 1, 'still one read') same(r.saved, {'nil'}, 'gone: the line cleared')
        eq(#r.log, 1, 'one line') eq(r.w.worn(), 'weapon:stock')
    end,
    blood_edge_picked_before_the_catalogue_is_read_wins = function()
        local r = rig({line = 'weapon spear 2', catalogue = {}})
        r.w.restore()
        r.w.pick('weapon:stock')
        r.catalogue = CATALOGUE
        r.w.tick()
        eq(r.w.worn(), 'weapon:stock', 'the kept line not settled over the pick')
    end,
    -- Review of 7328b86d: sbo off gives SB's own sword back; the line stays, so sbo on wears the pick again.
    stop_gives_the_sword_back_and_keeps_the_line = function()
        local r = rig()
        local own = r.sword.SkeletalMesh
        r.w.pick('weapon:spear:1')
        eq(r.sword.SkeletalMesh.path, SPEAR_CL)
        ok(r.w.stop())
        ok(r.sword.SkeletalMesh == own, "SB's own mesh object back")
        same(r.saved, {'weapon spear 1'}, 'the line kept')
        eq(r.w.worn(), 'weapon:spear:1', 'the pick kept')
        r.w.tick() -- sbo on.
        eq(r.sword.SkeletalMesh.path, SPEAR_CL, 'worn again')
    end,
    stop_with_nothing_of_ours_on_touches_nothing = function()
        local r = rig()
        ok(r.w.stop())
        same(r.sword.sets, {}, 'untouched') eq(r.scans, 0, 'no scan')
    end,
    -- Task 4 diagnostics: each mesh put on a component says so once (a new pick, a new component after SB replaced it),
    -- never at a repeat tick, nor when SB resets the mesh and the same pick goes back on the same component.
    a_wear_says_what_it_put_on_once_a_change = function()
        local r = rig()
        ok(r.w.pick('weapon:spear:2'))
        same(r.log, {'weapon: weapon:spear:2 worn: ' .. SPEAR_OP .. ' on Sword'}, 'the wear said')
        r.w.tick(); r.w.tick()
        eq(#r.log, 1, 'not at a repeat tick')
        r.sword.SkeletalMesh = mesh(BLOOD) -- SB reset it.
        r.w.tick()
        eq(#r.sword.sets, 2, 'worn again') eq(#r.log, 1, 'the same wear on the same component: no new line')
        local new = component(BLOOD)
        new.name = 'Sword2'
        r.sword.alive = false
        r.comps = {new}
        r.w.tick()
        eq(r.log[2], 'weapon: weapon:spear:2 worn: ' .. SPEAR_OP .. ' on Sword2', 'a new component said')
        ok(r.w.pick('weapon:stock'))
        eq(r.log[3], 'weapon: Blood Edge given back on Sword2') eq(#r.log, 3)
        r.w.tick()
        eq(#r.log, 3, 'once')
    end,
    -- Task 4 diagnostics: a sword not found hands the pawn and its components to o.missed at each look; o.quiet (no world
    -- yet: the title screen) keeps the 'no sword' line back, said once a world shows.
    a_missed_sword_is_described_and_quiet_holds_the_line = function()
        local seen, quiet = {}, true
        local r = rig({quiet = function() return quiet end,
            missed = function(pawn, list) seen[#seen + 1] = #list end})
        r.comps = {component('/Game/Other.Other')}
        ok(r.w.pick('weapon:axe:1'))
        same(r.log, {}, 'no line before a world')
        same(seen, {1}, 'missed told what was read')
        quiet = false
        r.now = r.now + 1
        r.w.tick()
        eq(#r.log, 1, 'said in a world') ok(r.log[1]:find('no sword', 1, true), r.log[1])
    end,
}
run('closet/weapon', tests)
