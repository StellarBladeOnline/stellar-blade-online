-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The fit maps (closet/fits.lua): each names every material slot of its mesh exactly once (skin, a piece or unknown),
-- in known slots and regions, one piece a slot; and the lookups.
local run = dofile('tests/lua/closet/run.lua')
local Fits = require('closet.fits')
local Slots = require('closet.slots')

-- Material slot counts of the two meshes, read in game on 25 Nov 2026 (sbo closet skin <fit> <n> on refuses an n
-- past the mesh's last slot).
local SLOT_COUNT = {AiK_CH27_14595 = 48, AiK_CH46_xSH_14462 = 44}

-- A pack item as closet/cns_import.lua makes it (only the fields Fits.pack reads), with two variants.
local function item(id, extra)
    local it = {UniqueFitID = id, DisplayName = 'Pack ' .. id, Slot = 'FullOutfit', Image = '/Game/I/P.P',
        File = '~mods\\P\\Some Pack.dekcns.json',
        Variants = {{Mesh = '/Game/P/V1.V1', HiddenMats = {7}}, {Mesh = '/Game/P/V2.V2', HiddenMats = {}}},
        UserConfigs = {MaterialToggles = {{MaterialIndex = 3, Value = false}, {MaterialIndex = 4, Value = true},
            {MaterialIndex = 5, Value = true}, {MaterialIndex = 5, Value = false}}, ShapeKeys = {},
            ScalarControls = {}, VectorControls = {}, TextureOptions = {}}}
    for k, v in pairs(extra or {}) do it[k] = v end
    return it
end

local tests = {
    a_pack_item_becomes_a_whole_fit = function()
        local it = item('p.suit')
        local fit = Fits.pack(it, 1)
        same({fit.Outfit, fit.Pack, fit.Origin, fit.Mesh, fit.Image, fit.Variant, fit.Whole},
            {'Pack p.suit', 'Some Pack', 'custom', '/Game/P/V1.V1', '/Game/I/P.P', 1, true}, 'the fields')
        same(fit.Hidden, {7}, 'the variant\'s HiddenMats') eq(fit.Controls, it.UserConfigs, 'the controls')
        same(fit.Toggles, {[3] = false, [4] = true, [5] = false}, 'each toggle\'s default; an off one wins a slot')
        same(fit.Pieces, {}, 'no piece map') eq(Fits.pack(it, 3), nil, 'no third variant')
        eq(Fits.pack(item('q', {File = '~mods\\Q\\QDekcns.json'}), 1).Pack, 'Q', 'a name without the dot')
    end,
    -- Hair parts (Schizo 1 Dec 2026): a hair with no part toggles of its own gets one per material slot of its mesh,
    -- named by its slot, on by default, once closet/head/parts.lua read the slot names. A pack's own toggles win.
    a_hair_without_toggles_gets_one_per_mesh_slot = function()
        local it = item('h.hair', {Slot = 'Hair'})
        it.UserConfigs.MaterialToggles = {}
        same(Fits.pack(it, 1).Controls.MaterialToggles, {}, 'no slot names read: no parts')
        Fits.SLOT_NAMES['/Game/P/V1.V1'] = {[0] = 'Hair', [1] = 'Headphones', [2] = ''}
        local fit = Fits.pack(it, 1)
        same(fit.Controls.MaterialToggles, {{MaterialIndex = 0, DisplayName = 'Hair', Part = 1, Value = true},
            {MaterialIndex = 1, DisplayName = 'Headphones', Part = 2, Value = true},
            {MaterialIndex = 2, DisplayName = '', Part = 3, Value = true}},
            'one toggle a slot, named by the slot, Part its place')
        same(fit.Toggles, {[0] = true, [1] = true, [2] = true}, 'all on')
        same(it.UserConfigs.MaterialToggles, {}, "the item's own list untouched")
        same(Fits.pack(it, 2).Controls.MaterialToggles, {}, 'variant 2 has another mesh: no names read')
        local own = item('k.hair', {Slot = 'Hair'})
        own.Variants[1].Mesh = '/Game/P/V1.V1'
        same(Fits.pack(own, 1).Toggles, {[3] = false, [4] = true, [5] = false}, "the pack's own toggles win")
        local suit = item('s.suit')
        suit.UserConfigs.MaterialToggles = {}
        same(Fits.pack(suit, 1).Controls.MaterialToggles, {}, 'a suit gets no parts')
        Fits.SLOT_NAMES['/Game/P/V1.V1'] = nil
    end,
    a_whole_fit_shows_all_but_hidden_and_off_toggles = function()
        same(Fits.shows(Fits.pack(item('p.suit'), 1), 9), {[0] = true, [1] = true, [2] = true, [4] = true,
            [6] = true, [8] = true}, '3 and 5 off, 7 hidden')
        same(Fits.shows(Fits.pack(item('p.suit'), 2), 4), {[0] = true, [1] = true, [2] = true}, 'variant 2')
    end,
    a_hand_fit_keeps_its_piece_map = function()
        local hand = Fits.BY_ID.AiK_CH27_14595
        local fit = Fits.pack(item('AiK_CH27_14595'), 1)
        eq(fit.Pieces, hand.Pieces, 'pieces') eq(fit.Skin, hand.Skin, 'skin') eq(fit.Unknown, hand.Unknown)
        eq(fit.Pack, 'AiK', 'the hand fit\'s pack name') eq(fit.Whole, true, 'worn whole from Full outfit')
        local all = Fits.all({AiK_CH27_14595 = item('AiK_CH27_14595'), ['p.suit'] = item('p.suit'),
            hair = item('hair', {Slot = 'Hair'})})
        eq(all.AiK_CH27_14595.Mesh, '/Game/P/V1.V1', 'the pack fit wins the id')
        eq(all.AiK_CH46_xSH_14462, Fits.BY_ID.AiK_CH46_xSH_14462, 'a hand fit with no pack stays')
        ok(all['p.suit'] and not all.hair, 'suits only')
        Fits.use({AiK_CH27_14595 = item('AiK_CH27_14595')})
        local good, why = pcall(function()
            eq(Fits.piece('AiK_CH27_14595', 'Chest'), hand.Pieces[2], 'the fitting tabs keep the hand pieces')
            eq(Fits.get('AiK_CH27_14595').Whole, true, 'the pack fit through Fits.get')
        end)
        Fits.use(nil)
        ok(good, why)
        eq(Fits.get('AiK_CH27_14595'), hand, 'no catalogue: the hand fit')
    end,
    -- Review of 7f402f0f7: in Online (Fits.only_curated) the hand fits are neither listed nor found.
    online_leaves_the_hand_fits_out = function()
        Fits.use(nil)
        Fits.only_curated = true
        local good, why = pcall(function()
            eq(Fits.all().AiK_CH27_14595, nil, 'not listed')
            eq(Fits.get('AiK_CH27_14595'), nil, 'not found')
            Fits.only_curated = false
            ok(Fits.all().AiK_CH27_14595 and Fits.get('AiK_CH27_14595'), 'offline: both')
        end)
        Fits.only_curated = nil
        ok(good, why)
    end,
    a_head_item_becomes_a_head_fit = function()
        local it = item('h', {Slot = 'Hair', AnimationBP = '/Game/A.A_C', PhysicsAsset = '/Game/Q.Q'})
        it.Variants[1].PonyPhysics = '/Game/P.P'
        local fit = Fits.pack(it, 1)
        same({fit.Slot, fit.Origin, fit.AnimationBP, fit.PonyPhysics, fit.PhysicsAsset},
            {'Hair', 'custom', '/Game/A.A_C', '/Game/P.P', '/Game/Q.Q'}, 'the head fields')
        same(fit.Pieces, {{Slot = 'Hair', Name = 'Pack h'}}, 'one piece in its slot')
    end,
    -- A pack's sidecar (closet/cns_import.lua's item.Closet) gives the fit its skin, pieces and body family.
    a_sidecar_gives_skin_pieces_and_family = function()
        local closet = {Body = 'peakform', Role = 'parts', Hide = {6, 8}, Skin = {[0] = {'TorsoUpper'}},
            Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {37, 6, 32, 8}}, {Slot = 'Cape', Key = 'cloth',
                Name = 'Cape (cloth)', Materials = {9}}}}
        local fit = Fits.pack(item('bq', {Closet = closet}), 1)
        same({fit.Body, fit.Role}, {'peakform', 'parts'}) same(fit.Hide, {6, 8}) eq(fit.Skin, closet.Skin)
        same(fit.Pieces[1].Materials, {37, 32}, 'Hide indexes dropped from pieces')
        same(fit.Pieces[2], closet.Pieces[2]) same(closet.Pieces[1].Materials, {37, 6, 32, 8}, 'the item untouched')
        local head = Fits.pack(item('face', {Slot = 'Face', Closet = {Body = 'peakform', Role = 'head',
            Pieces = {{Slot = 'BrowPiercing', Name = 'Brow', Materials = {13}}}}}), 1)
        same(head.Pieces, {{Slot = 'Face', Name = 'Pack face'}, {Slot = 'BrowPiercing', Name = 'Brow',
            Materials = {13}}}, 'a head keeps its own piece, then the sidecar pieces')
        eq(head.Role, 'head')
        eq(Fits.pack(item('plain'), 1).Body, nil, 'no sidecar: no family')
    end,
    -- Ruling 17 of the mix and match plan: a sidecar's Variants give variant n its own Skin, Hide and Pieces; its
    -- Variant pin is the fit worn as parts or as the picked base body (Fits.pinned), whatever Fits.CHOSEN says.
    a_pinned_variant_is_the_fit_worn_as_parts = function()
        local closet = {Body = 'horsen', Role = 'body', Variant = 2, Skin = {[0] = {'TorsoUpper'}},
            MorphAlias = {Boobs_Body = {'Boobs_Outfit'}},
            Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {3}, OnlyOn = {'bq'}}},
            Variants = {[2] = {Skin = {[1] = {'TorsoUpper'}}, Hide = {6},
                Pieces = {{Slot = 'Chest', Name = 'Top B', Materials = {4, 6}}}}}}
        local one, two = Fits.pack(item('bq', {Closet = closet}), 1), Fits.pack(item('bq', {Closet = closet}), 2)
        same(one.Skin, {[0] = {'TorsoUpper'}}) eq(one.Pieces[1].Name, 'Top') same(one.Pieces[1].OnlyOn, {'bq'})
        eq(one.Pin, 2) same(one.MorphAlias, {Boobs_Body = {'Boobs_Outfit'}})
        same(two.Skin, {[1] = {'TorsoUpper'}}, "variant 2's Skin") same(two.Hide, {6})
        same(two.Pieces[1].Materials, {4}, "variant 2's pieces, its Hide dropped")
        Fits.use({bq = item('bq', {Closet = closet})})
        local good, why = pcall(function()
            eq(Fits.get('bq').Variant, 1, 'worn whole: the chosen variant')
            local pinned = Fits.pinned('bq')
            eq(pinned.Variant, 2) eq(pinned.Mesh, '/Game/P/V2.V2') eq(pinned.Pieces[1].Name, 'Top B')
            eq(Fits.pinned('bq'), pinned, 'made once')
            eq(Fits.piece_in(Fits.pinned('bq'), 'Chest').Name, 'Top B')
            Fits.choose('bq', 2)
            eq(Fits.pinned('bq'), Fits.get('bq'), 'the chosen variant is the pin: the fit itself')
            eq(Fits.pinned('nope'), nil)
            local plain = {Mesh = '/Game/X.X'}
            eq(Fits.pinned('x', function() return plain end), plain, 'no pin: the fit')
        end)
        Fits.use(nil) Fits.CHOSEN = {}
        ok(good, why)
    end,
    -- Ruling 22: Expect is the mesh a sidecar entry was made for, per variant it names (the pin, else variant 1, and
    -- each of its Variants). A mesh that differs drops the sidecar: the fit is made again as with none.
    expect_is_the_named_variants_and_a_changed_mesh_drops_the_sidecar = function()
        local closet = {Body = 'horsen', Role = 'body', Primary = true, Skin = {[0] = {'TorsoUpper'}},
            Expect = {Sections = 2, Materials = {'Skin', 'Heels'}},
            Pieces = {{Slot = 'Shoes', Name = 'Heels', Materials = {1}}}}
        local one, two = Fits.pack(item('h', {Closet = closet}), 1), Fits.pack(item('h', {Closet = closet}), 2)
        eq(one.Primary, true) same(one.Expect, {Sections = 2, Materials = {'Skin', 'Heels'}})
        eq(one.Defaults, nil, 'no Defaults')
        closet.Defaults = {'Heels'}
        same(Fits.pack(item('h', {Closet = closet}), 1).Defaults, {'Heels'}, "the sidecar's Defaults")
        closet.Defaults = nil
        eq(two.Expect, nil, 'variant 2 is not named: nothing to check')
        closet.Variants = {[2] = {Expect = {Materials = {'Skin'}}}}
        same(Fits.pack(item('h', {Closet = closet}), 2).Expect, {Materials = {'Skin'}}, "variant 2's own")
        eq(Fits.mismatch(one.Expect, {'Skin', 'Heels'}), nil, 'the same mesh')
        ok(Fits.mismatch(one.Expect, {'Skin', 'Heels', 'Bag'}):find('3 material slots', 1, true), 'a slot more')
        ok(Fits.mismatch(one.Expect, {'Skin', 'Boots'}):find('Boots', 1, true), 'a slot renamed')
        eq(Fits.mismatch(nil, {'X'}), nil, 'no Expect')
        -- FNames compare without case: the game's slot name can differ in case from the dump (task 9e).
        eq(Fits.mismatch(one.Expect, {'skin', 'HEELS'}), nil, 'case is not a change')
        -- Schizo 8 Dec 2026 (tools/skinsplit.py): a base body whose one skin slot was split per region has the Expect's
        -- slots, then a copy of the skin slot a region, named <skin slot>_<9000 + the region's place in Slots.REGIONS>.
        local all = {'HeadNeck', 'TorsoUpper', 'TorsoLower', 'Pelvis', 'ArmUpper', 'Forearm', 'Hand', 'Thigh', 'Calf', 'Foot'}
        local skin = {[0] = all}
        same(Fits.split(skin, one.Expect, {'Skin', 'Heels', 'Skin_9002', 'skin_9003'}),
            {[0] = {'HeadNeck', 'TorsoUpper', 'ArmUpper', 'Forearm', 'Hand', 'Thigh', 'Calf', 'Foot'},
                [2] = {'TorsoLower'}, [3] = {'Pelvis'}}, 'each split region its own slot, the rest on the skin slot')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Heels'}), nil, 'not split')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Boots', 'Skin_9002'}), nil, 'another mesh')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Heels', 'Bag'}), nil, 'a slot more that is no split')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Heels', 'Heels_9002'}), nil, 'a copy of a slot that is no skin')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Heels', 'Skin_9002', 'Skin_9002'}), nil, 'a region twice')
        eq(Fits.split(skin, one.Expect, {'Skin', 'Heels', 'Skin_9010'}), nil, 'no such region')
        Fits.use({h = item('h', {Closet = closet})})
        local good, why = pcall(function()
            eq(Fits.get('h').Role, 'body')
            Fits.drop('h')
            local f = Fits.get('h')
            eq(f.Role, nil) eq(f.Skin, nil) same(f.Pieces, {}) eq(f.Expect, nil)
            Fits.use({h = item('h', {Closet = closet})})
            eq(Fits.get('h').Role, nil, 'still dropped after a scan')
        end)
        Fits.use(nil) Fits.DROPPED = {}
        ok(good, why)
    end,
    a_hand_map_wins_over_a_sidecar = function()
        local fit = Fits.pack(item('AiK_CH27_14595', {Closet = {Body = 'peakform', Role = 'parts', Hide = {1},
            Pieces = {{Slot = 'Chest', Name = 'X', Materials = {1}}}}}), 1)
        eq(fit.Pieces, Fits.BY_ID.AiK_CH27_14595.Pieces) eq(fit.Body, nil) eq(fit.Hide, nil)
    end,
    piece_finds_by_key = function()
        local it = item('bq', {Closet = {Body = 'peakform', Role = 'parts', Pieces = {
            {Slot = 'Cape', Key = 'cloth', Name = 'Cape (cloth)', Materials = {9}},
            {Slot = 'Cape', Key = 'static', Name = 'Cape (static)', Materials = {0}},
            {Slot = 'Chest', Name = 'Top', Materials = {3}}}}})
        Fits.use({bq = it})
        local good, why = pcall(function()
            eq(Fits.piece('bq', 'Cape.static').Name, 'Cape (static)')
            eq(Fits.piece('bq', 'Cape').Name, 'Cape (cloth)', 'no Key: the first in the slot')
            eq(Fits.piece('bq', 'Chest').Name, 'Top') eq(Fits.piece('bq', 'Cape.nope'), nil)
            eq(Fits.piece('bq', 'Chest.x'), nil, 'a Key the piece has not')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    word_of_and_base = function()
        eq(Fits.word_of({Slot = 'Cape', Key = 'static'}), 'Cape.static') eq(Fits.word_of({Slot = 'Chest'}), 'Chest')
        eq(Fits.base('Cape.static'), 'Cape') eq(Fits.base('Chest'), 'Chest')
    end,
    a_stock_variant_brings_its_own_controls = function()
        local own = {MaterialToggles = {}, VectorControls = {{DisplayName = 'Root colour'}}}
        local it = item('SB.Hair_001', {Slot = 'Hair', Origin = 'original'})
        it.Variants[2].UserConfigs = own
        eq(Fits.pack(it, 2).Controls, own, 'its own controls')
        eq(Fits.pack(it, 1).Controls, it.UserConfigs, 'the item controls without one')
        eq(Fits.pack(it, 2).Origin, 'original')
    end,
    heads_list_stock_first = function()
        local ok_use = pcall(Fits.use, {b = item('b', {Slot = 'Hair', DisplayName = 'Zed'}),
            a = item('a', {Slot = 'Hair', DisplayName = 'zed'}), p = item('p', {Slot = 'Ponytail'}),
            ['SB.Hair_002'] = item('SB.Hair_002', {Slot = 'Hair', Origin = 'original', DisplayName = 'Beta'}),
            ['SB.Hair_001'] = item('SB.Hair_001', {Slot = 'Hair', Origin = 'original', DisplayName = 'alpha'}),
            s = item('s')})
        local good, why = pcall(function()
            same(Fits.heads('Hair'), {'SB.Hair_001', 'SB.Hair_002', 'a', 'b'}, 'stock first, then by name and id')
            same(Fits.heads('Ponytail'), {'p'}) eq(Fits.get('b').Slot, 'Hair')
            local all = Fits.all()
            ok(all.s and not all.b and not all.p and not all['SB.Hair_001'], 'Fits.all: suits only')
        end)
        Fits.use(nil)
        ok(ok_use and good, why)
    end,
    -- An Unlisted head item (closet/head/stock.lua's EARRING_NONE, FACE_NONE: a preset's empty SB slot) is a fit no
    -- slot lists (no tile, no row).
    unlisted_heads_are_fits_no_slot_lists = function()
        local ok_use = pcall(Fits.use, {e = item('e', {Slot = 'EarringL', Origin = 'original'}),
            n = item('n', {Slot = 'EarringL', Origin = 'original', Unlisted = true})})
        local good, why = pcall(function()
            same(Fits.heads('EarringL'), {'e'}) eq(Fits.get('n').Unlisted, true) eq(Fits.get('n').Slot, 'EarringL')
        end)
        Fits.use(nil)
        ok(ok_use and good, why)
    end,
    -- A curated item (closet/packs.lua: Curated) gives a curated fit: closet/ui/model.lua lists it only while its mesh
    -- loads (closet menu game test 2026-12-20).
    curated_items_give_curated_fits = function()
        local ok_use = pcall(Fits.use, {c = item('c', {Curated = true}), s = item('s')})
        local good, why = pcall(function()
            eq(Fits.get('c').Curated, true) eq(Fits.get('s').Curated, nil)
        end)
        Fits.use(nil)
        ok(ok_use and good, why)
    end,
    every_head_slot_reaches_the_packs = function()
        local catalogue = {s = item('s')}
        for _, slot in ipairs({'Face', 'Glasses', 'Mask', 'Headwear', 'EarringL'}) do
            catalogue['h.' .. slot] = item('h.' .. slot, {Slot = slot})
        end
        catalogue['w'] = item('w', {Slot = 'Weapon'})
        local ok_use = pcall(Fits.use, catalogue)
        local good, why = pcall(function()
            for _, slot in ipairs({'Face', 'Glasses', 'Mask', 'Headwear', 'EarringL'}) do
                same(Fits.heads(slot), {'h.' .. slot}, slot)
                eq(Fits.get('h.' .. slot).Slot, slot)
            end
            eq(Fits.get('w'), nil, 'a weapon is not a head fit')
        end)
        Fits.use(nil)
        ok(ok_use and good, why)
    end,
    variant_one_is_worn_by_default = function()
        local all = Fits.all({['p.suit'] = item('p.suit')})
        eq(all['p.suit'].Variant, 1) eq(all['p.suit'].Mesh, '/Game/P/V1.V1')
    end,
    every_slot_named_once = function()
        for id, fit in pairs(Fits.BY_ID) do
            local count = SLOT_COUNT[id]
            ok(count, id .. ': no slot count in this test')
            local seen = {}
            local function take(index, what)
                ok(math.type(index) == 'integer' and index >= 0 and index < count, id .. ': ' .. what .. ' index ' ..
                    tostring(index))
                ok(not seen[index], ('%s: index %d named twice (%s and %s)'):format(id, index, tostring(seen[index]),
                    what))
                seen[index] = what
            end
            for index in pairs(fit.Skin) do take(index, 'skin') end
            for _, piece in ipairs(fit.Pieces) do
                for _, index in ipairs(piece.Materials) do take(index, piece.Name) end
            end
            for _, index in ipairs(fit.Unknown) do take(index, 'unknown') end
            for index = 0, count - 1 do ok(seen[index], ('%s: index %d named nowhere'):format(id, index)) end
        end
    end,
    slots_and_regions_are_known = function()
        for id, fit in pairs(Fits.BY_ID) do
            local used = {}
            for _, piece in ipairs(fit.Pieces) do
                ok(Slots.known(piece.Slot), id .. ': slot ' .. tostring(piece.Slot))
                ok(not used[piece.Slot], id .. ': two pieces in ' .. piece.Slot)
                used[piece.Slot] = true
                for _, slot in ipairs(piece.Occupies or {}) do ok(Slots.known(slot), id .. ': occupies ' .. slot) end
            end
            for _, regions in pairs(fit.Skin) do
                for _, region in ipairs(regions) do ok(Slots.IS_REGION[region], id .. ': region ' .. region) end
            end
            ok(fit.Mesh:match('^/Game/'), id .. ': mesh path')
            ok(fit.Image == nil or fit.Image:match('^/Game/'), id .. ': image path')
            ok(fit.Origin == nil or fit.Origin == 'original' or fit.Origin == 'custom', id .. ': origin')
        end
    end,
    kunoichi_skin_covers_each_region_once = function()
        local fit = Fits.get('AiK_CH46_xSH_14462')
        local covered = {}
        for _, regions in pairs(fit.Skin) do
            for _, region in ipairs(regions) do
                ok(not covered[region], region .. ' twice') covered[region] = true
            end
        end
        for _, region in ipairs(Slots.REGIONS) do ok(covered[region], region .. ' missing') end
    end,
    lookups = function()
        eq(Fits.piece('AiK_CH46_xSH_14462', 'Shoes').Name, 'Shadow heel boots')
        same(Fits.piece('AiK_CH27_14595', 'Chest').Materials[1], 15)
        eq(Fits.piece('AiK_CH27_14595', 'Mask'), nil) eq(Fits.get('nope'), nil) eq(Fits.piece('nope', 'Shoes'), nil)
        eq(Fits.piece('AiK_CH27_14595', 'BaseBody'), nil, 'BaseBody is a pseudo slot of every fit with Skin')
    end,
    pack_line_is_readable_not_the_raw_id = function()
        eq(Fits.pack_line({Pack = 'AiK_CH55_9855', Outfit = 'AiK : Neurolink Prototype Suit'}, 'AiK_CH55_9855'), 'AiK')
        eq(Fits.pack_line({Pack = 'AiK', Author = 'AiK', Outfit = 'Ocean Maid'}, 'AiK_CH27_14595'), 'AiK / AiK')
        eq(Fits.pack_line({Pack = 'AiK_CH55_9855', Description = 'A custom suit', Outfit = 'X'}, 'AiK_CH55_9855'),
            'A custom suit')
        eq(Fits.pack_line({Pack = 'AiK_CH55_9855'}, 'AiK_CH55_9855'), '', 'no readable line: not the raw id')
    end,
}
-- Measured in game (the merge's 'packs 16.0'): Fits.use_steps makes Fits.use's pack fits, at least
-- one a call while under its budget. It sets Fits.ITEMS and Fits.PACKS at its last call only.
tests.use_in_steps_makes_the_same_fits = function()
    local catalogue = {}
    for i = 1, 5 do
        local id = 'p' .. i
        catalogue[id] = {UniqueFitID = id, DisplayName = id, Slot = 'FullOutfit', File = '~mods\\P\\p.dekcns.json',
            Variants = {{Mesh = '/Game/P/' .. id .. '.' .. id, HiddenMats = {}}}, UserConfigs = {MaterialToggles = {}}}
    end
    Fits.use(catalogue)
    local whole = Fits.PACKS
    Fits.use(nil)
    local before = Fits.PACKS
    local now = 0
    local step = Fits.use_steps(catalogue, function() now = now + 1; return now end)
    local calls = 0
    repeat calls = calls + 1 until step(0) or calls > 20
    eq(calls, 5, 'one fit a call at budget 0')
    same(Fits.PACKS, whole, "Fits.use's fits") eq(Fits.ITEMS, catalogue)
    local again = Fits.use_steps(catalogue)
    Fits.use(nil)
    eq(Fits.PACKS ~= before and Fits.PACKS ~= whole, true, 'a new table each use')
    local packs = Fits.PACKS
    ok(again(1) and Fits.PACKS ~= packs, 'a budget of 1 s: all in one call')
    Fits.use(nil)
end
tests.raw_name_keys_read_as_words = function()
    -- Selftest of 8 Dec 2026: SB.BS_OneMillion_01 showed BS_OneMillion_01_Name.
    eq(Fits.plain_name('Item_BS_1_Name'), '1') eq(Fits.plain_name('BS_OneMillion_01_Name'), 'OneMillion 01')
    eq(Fits.plain_name('Godfather'), 'Godfather')
end
run('fits_test', tests)
