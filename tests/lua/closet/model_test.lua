-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The menu's data model (closet/ui/model.lua): tabs, rows, tiles and the pure choice edits.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end} -- dress.lua needs it to load
local Model = require('closet.ui.model')
local Slots = require('closet.slots')
local Fits = require('closet.fits')
local Dress = require('closet.dress')
local CnsImport = require('closet.cns_import')

local CH27, CH46 = 'AiK_CH27_14595', 'AiK_CH46_xSH_14462'

local function new(o)
    o = o or {}
    return Model.new({slots = Slots, fits = Fits, installed = o.installed or function() return true end,
        adult = o.adult, shapes = o.shapes, owned = o.owned})
end

local function slots_of(choices, fit)
    for _, c in ipairs(choices) do
        if c.fit == fit then
            local out = {}
            for _, s in ipairs(c.slots or {}) do out[#out + 1] = s end
            table.sort(out)
            return out
        end
    end
    return nil
end

-- A pack item for Ocean Maid's id (its hand map knows slots 40 and 41 as the leotard) with its toggles and the piece
-- hints closet/cns_import.lua guesses from their names.
local function maid_item(toggles)
    local hints = {}
    for _, t in ipairs(toggles) do
        hints[#hints + 1] = {MaterialIndex = t.MaterialIndex, Name = t.DisplayName,
            Slot = CnsImport.piece_slot(t.DisplayName)}
    end
    return {UniqueFitID = CH27, DisplayName = 'Ocean Maid', Slot = 'FullOutfit', File = '~mods\\AiK\\m.dekcns.json',
        Variants = {{Mesh = '/Game/M.M', HiddenMats = {}, Materials = {}, Parameters = {}},
            {Mesh = '/Game/M2.M2', HiddenMats = {}, Materials = {}, Parameters = {}}},
        PieceHints = hints, UserConfigs = {MaterialToggles = toggles}}
end

-- Runs fn with pack fits: a suit, a pack hair, two stock hairs (one not installed) and the empty-mesh ponytail.
local function with_heads(fn)
    local function head(slot, name, origin, mesh)
        return {Outfit = name, Pack = 'p', Origin = origin, Slot = slot, Mesh = mesh or '/Game/H.H', Whole = true,
            Pieces = {{Slot = slot, Name = name}}}
    end
    Fits.PACKS = {['p.suit'] = {Outfit = 'P', Pack = 'p', Origin = 'custom', Slot = 'FullOutfit',
        Mesh = '/Game/P.P', Whole = true, Pieces = {}},
        b = head('Hair', 'Bee', 'custom'), ['SB.Hair_001'] = head('Hair', 'Hair 1', 'original'),
        ['SB.Hair_Nier_002'] = head('Hair', 'Nier', 'original'),
        ['SB.Ponytail_None'] = head('Ponytail', 'None', 'original', '')}
    local good, why = pcall(fn)
    Fits.use(nil)
    ok(good, why)
end

-- Peak Form's two bodies and Battle Queen's parts: pack suits with their sidecar (closet/cns_import.lua's item.Closet).
local PF_SKIN = {[0] = {'HeadNeck', 'TorsoUpper', 'TorsoLower', 'Pelvis', 'ArmUpper', 'Forearm', 'Hand', 'Thigh',
    'Calf', 'Foot'}}
local function sidecar_item(id, closet)
    return {UniqueFitID = id, DisplayName = id, Slot = 'FullOutfit', File = '~mods\\P\\p.dekcns.json',
        Variants = {{Mesh = '/Game/PF/' .. id, HiddenMats = {}, Materials = {}, Parameters = {}}}, PieceHints = {},
        UserConfigs = {MaterialToggles = {}}, Closet = closet}
end
local function with_peakform(fn)
    local hoops = {Slot = 'NippleL', Key = 'hoops', Name = 'Hoops', Materials = {18}, Occupies = {'NippleR'}}
    Fits.use({
        pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {hoops,
            {Slot = 'DecalChest', Name = 'Chest decal', Materials = {10}, Off = true}}}),
        suit = sidecar_item('suit', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {
            {Slot = 'NippleL', Key = 'hoops', Name = 'Hoops', Materials = {21}, Occupies = {'NippleR'}}}}),
        bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Hide = {6, 8}, Pieces = {
            {Slot = 'Chest', Name = 'Top', Materials = {37, 32}},
            {Slot = 'Cape', Key = 'cloth', Name = 'Cape (cloth)', Materials = {9, 10}},
            {Slot = 'Cape', Key = 'static', Name = 'Cape (static)', Materials = {0, 1}, Off = true}}})})
    local good, why = pcall(fn)
    Fits.use(nil)
    ok(good, why)
end
-- SBO's curated catalogue as shipped (Scripts/closet/curated) beside a Nexus Peak Form body pf: fn runs with them.
local function with_curated(fn)
    local function read(name)
        local h = assert(io.open('mod/StellarBladeOnline/Scripts/closet/curated/' .. name, 'rb'))
        local s = h:read('a')
        h:close()
        return s
    end
    local out = CnsImport.parse(read('SBO_Curated.dekcns.json'), 'SBO_Curated.dekcns.json')
    same(CnsImport.sidecar(read('SBO_Curated.closet.json'), 'SBO_Curated.closet.json', out.items), {}, 'sidecar')
    local catalogue = {pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {
        {Slot = 'UndergarmentTop', Name = 'Bra', Materials = {3}}}})}
    for _, item in ipairs(out.items) do catalogue[item.UniqueFitID] = item end
    Fits.use(catalogue)
    local good, why = pcall(fn)
    Fits.use(nil)
    ok(good, why)
end
local function fits_of(tiles)
    local out = {}
    for _, t in ipairs(tiles) do out[#out + 1] = t.none and 'none' or t.fit .. ' ' .. t.slot end
    return out
end

local tests = {
    -- The options page: the outfit's name, Variant (two or more), then a row per section, each followed by its pieces.
    -- A piece's section: its hand map piece's slot, else its piece hint's, else a word of its name, else Other.
    options_rows_group_toggles_in_sections = function()
        Fits.use({[CH27] = maid_item({
            {DisplayName = 'Bag', MaterialIndex = 39, Value = true},
            {DisplayName = 'Long boots', MaterialIndex = 35, Value = true},
            {DisplayName = 'Boots lining', MaterialIndex = 36, Value = true, ControlledBy = 'Long boots'},
            {DisplayName = 'Skin', MaterialIndex = 14, Value = true},
            {DisplayName = 'Vinyl', MaterialIndex = 40, Value = false},
            {DisplayName = 'Jacket', MaterialIndex = 3, Value = true},
            {DisplayName = 'Jacket again', MaterialIndex = 3, Value = true}})})
        local good, why = pcall(function()
            local rows = new().options(CH27)
            same(rows, {
                {header = 'Ocean Maid'}, {variant = true},
                {section = 'BaseBody', toggles = {14}}, {toggle = 14, name = 'Skin', section = 'BaseBody', depth = 1},
                {section = 'UndergarmentTop', toggles = {40}},
                {toggle = 40, name = 'Vinyl', section = 'UndergarmentTop', depth = 1},
                {section = 'Shoes', toggles = {35}}, {toggle = 35, name = 'Long boots', section = 'Shoes', depth = 1},
                {section = 'Outerwear', toggles = {3}}, {toggle = 3, name = 'Jacket', section = 'Outerwear', depth = 1},
                {section = 'Other', toggles = {39}}, {toggle = 39, name = 'Bag', section = 'Other', depth = 1},
                {reset_fit = true},
            }, 'sections in slot order, Other last; no row for the follower or a second toggle on slot 3; '
                .. 'a piece is a child of its section (depth 1)')
            same(new().options(CH46), {}, 'a hand fit with no pack controls: no page')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- The open piece's controls below it (its follower's slot too): finishes, colours (a Custom one's channels per
    -- Sliders), numbers; the controls of a slot no piece has at the end of Other; the Shape section; Reset this outfit.
    a_piece_opens_its_controls_and_shape_keys_close_the_page = function()
        local item = maid_item({
            {DisplayName = 'Long boots', MaterialIndex = 35, Value = true},
            {DisplayName = 'Boots lining', MaterialIndex = 36, Value = true, ControlledBy = 'Long boots'}})
        item.Variants[2] = nil
        item.UserConfigs.VectorControls = {
            {DisplayName = 'Boot colour', Description = 'Leather', MaterialIndex = 35, Value = {1, 1, 1, 1},
                Sliders = {true, true, true, true}},
            {DisplayName = 'Lining colour', MaterialIndex = 36, Value = {1, 1, 1, 1}},
            {DisplayName = 'Follower', MaterialIndex = 36, Value = {1, 1, 1, 1}, ControlledBy = 'Lining colour'},
            {DisplayName = 'Glow', MaterialIndex = 50, Value = {1, 1, 1, 1}}}
        item.UserConfigs.ScalarControls = {{DisplayName = 'Shine', MaterialIndex = 35, Value = 0}}
        item.UserConfigs.TextureOptions = {{DisplayName = 'Finish', MaterialIndex = 36, Textures = {}, Value = 0}}
        item.UserConfigs.ShapeKeys = {{DisplayName = 'Hips', Min = -1, Max = 1, Value = 0}}
        Fits.use({[CH27] = item})
        local good, why = pcall(function()
            local boots = {toggle = 35, name = 'Long boots', section = 'Shoes', controls = true, depth = 1}
            local tail = {{section = 'Other', toggles = {}}, {colour = 4, name = 'Glow', depth = 1},
                {section = 'Shape', toggles = {}}, {shape = 1, name = 'Hips', depth = 1}, {reset_fit = true}}
            same(new().options(CH27), {{header = 'Ocean Maid'}, {section = 'Shoes', toggles = {35}}, boots,
                table.unpack(tail)}, 'closed: one variant, no Variant row')
            same(new().options(CH27, 35, function(n) return n == 1 end), {{header = 'Ocean Maid'},
                {section = 'Shoes', toggles = {35}}, boots,
                {colour = 1, name = 'Boot colour', desc = 'Leather', depth = 2, of = 'Long boots'},
                {channel = 1, c = 'r', depth = 3}, {channel = 1, c = 'g', depth = 3},
                {channel = 1, c = 'b', depth = 3}, {channel = 1, c = 'a', depth = 3},
                {number = 1, name = 'Shine', depth = 2, of = 'Long boots'},
                {finish = 1, name = 'Finish', depth = 2, of = 'Long boots'},
                {colour = 2, name = 'Lining colour', depth = 2, of = 'Long boots'}, table.unpack(tail)},
                'open: its slot, then its follower\'s; Boot colour is Custom; each row its depth, a control its piece')
            -- Map rank 7: worn as pieces (body slots named), Dress.plan puts no toggle on the fit. No toggle rows:
            -- the colours, finishes and numbers of the worn pieces' materials are rows of Other, the shape keys stay.
            -- Game check of b4548f6d6: Glow (material 50, no piece's) is not the boots' control.
            local loose = {{header = 'Ocean Maid'}, {section = 'Other', toggles = {}},
                {colour = 1, name = 'Boot colour', desc = 'Leather', depth = 1}, {number = 1, name = 'Shine', depth = 1},
                {finish = 1, name = 'Finish', depth = 1}, {colour = 2, name = 'Lining colour', depth = 1},
                table.unpack(tail, 3)}
            same(new().options(CH27, nil, nil, {'Shoes'}), loose, 'worn as pieces: only their controls')
            same(new().options(CH27, 35, nil, {'Shoes', 'Gloves'}), loose, 'an open toggle opens nothing')
            local every = {{header = 'Ocean Maid'}, {section = 'Other', toggles = {}},
                {colour = 1, name = 'Boot colour', desc = 'Leather', depth = 1}, {number = 1, name = 'Shine', depth = 1},
                {finish = 1, name = 'Finish', depth = 1}, {colour = 2, name = 'Lining colour', depth = 1},
                {colour = 4, name = 'Glow', depth = 1}, table.unpack(tail, 3)}
            same(new().options(CH27, nil, nil, {'Gloves'}), {{header = 'Ocean Maid'}, table.unpack(tail, 3)},
                "the cuffs (17, 24, 25): none of these controls, the shape keys stay")
            same(new().options(CH27, nil, nil, {'Hood'}), every, 'no worn piece with materials: every control')
            same(new().options(CH27, nil, nil, nil), {{header = 'Ocean Maid'}, {section = 'Shoes', toggles = {35}},
                boots, table.unpack(tail)}, 'worn whole: the toggles stay')
            item.UserConfigs.VectorControls, item.UserConfigs.ScalarControls = nil, nil
            item.UserConfigs.TextureOptions, item.UserConfigs.ShapeKeys = nil, nil
            Fits.use({[CH27] = item})
            same(new().options(CH27, nil, nil, {'Shoes'}), {}, 'toggles only, worn as pieces: no page')
        end)
        Fits.use(nil)
        ok(good, why)
    end,

    full_tab_lists_outfits = function()
        local m = new({installed = function(f) return f == CH27 end})
        local rows = m.rows('full')
        eq(#rows, 3, 'rows: the outfits, then Reset Stellar Closet')
        same(rows[1], {whole = CH46, outfit = 'Kunoichi Shadow', pack = 'AiK', locked = true}, 'first by name')
        same(rows[2], {whole = CH27, outfit = 'Ocean Maid', pack = 'AiK', locked = false}, 'second')
        same(rows[3], {reset = true}, 'the Reset row last')
    end,

    -- With presets (their favourites): the filter row, then the outfits, each with its favourite mark; no preset rows
    -- (presets live only on the Presets page); the filter on Favourites lists the favourites only.
    favourites_filter_the_list = function()
        local favs, only = {[CH27] = true}, 'all'
        local presets = {is_fav = function(f) return favs[f] == true end,
            list = function() return {{n = 1, fit = CH27, variant = 1, gone = false},
                {n = 3, name = 'Old', fit = 'gone.suit', variant = 2, gone = true}} end}
        local m = Model.new({slots = Slots, fits = Fits, installed = function() return true end, presets = presets,
            filter = function() return only end})
        local rows = m.rows('full')
        same(rows[1], {filter = true}, 'the filter row first')
        same(rows[2], {whole = CH46, outfit = 'Kunoichi Shadow', pack = 'AiK', locked = false}, 'not a favourite')
        same(rows[3], {whole = CH27, outfit = 'Ocean Maid', pack = 'AiK', locked = false, fav = true}, 'a favourite')
        eq(#rows, 4, 'then Reset')
        only = 'favourites'
        rows = m.rows('full')
        eq(rows[2].whole, CH27, 'Favourites: the favourite only')
        ok(rows[3].reset, 'then Reset')
        eq(#rows, 3, 'no other outfit')
    end,

    -- The filter on Original lists Shift Up's own suits only, under their header; on Custom, the pack and hand
    -- outfits only, with no header.
    the_filter_lists_original_or_custom_suits = function()
        Fits.BY_ID.ZZ_ORIG = {Outfit = 'Original suit', Pack = 'Shift Up', Origin = 'original', Mesh = '/Game/O.O',
            Pieces = {}}
        local show = 'original'
        local presets = {is_fav = function() return false end, list = function() return {} end}
        local good, why = pcall(function()
            local m = Model.new({slots = Slots, fits = Fits, installed = function() return true end,
                presets = presets, filter = function() return show end})
            local rows = m.rows('full')
            same(rows[1], {filter = true}, 'the filter row')
            same(rows[2], {header = 'original'}, 'Original: the header')
            eq(rows[3].whole, 'ZZ_ORIG', 'the Original suit') ok(rows[4].reset, 'then Reset')
            eq(#rows, 4, 'no Custom suit')
            show = 'custom'
            rows = m.rows('full')
            eq(rows[2].whole, CH46) eq(rows[3].whole, CH27)
            ok(rows[4].reset, 'Custom: no header, no Original suit')
            eq(#rows, 4, 'the two Custom suits only')
        end)
        Fits.BY_ID.ZZ_ORIG = nil
        ok(good, why)
    end,

    -- With pictures (sbo closet thumbs given), Clear preview pictures is the row before Reset Stellar Closet.
    clear_preview_pictures_comes_before_reset = function()
        local rows = Model.new({slots = Slots, fits = Fits, installed = function() return true end, pictures = true})
            .rows('full')
        eq(rows[#rows - 2].whole, CH27, 'the last outfit')
        same(rows[#rows - 1], {clear_thumbs = true}, 'then Clear preview pictures')
        ok(rows[#rows].reset, 'Reset Stellar Closet last')
        for _, r in ipairs(new().rows('full')) do eq(r.clear_thumbs, nil, 'no pictures: no Clear row') end
    end,

    -- Closet menu game test (2026-12-20): the curated Battle Queen rows showed in the Nano Suit list with no curated
    -- pak. A curated fit (its pack item Curated) whose mesh does not load has no row and no tile. It counts for no
    -- region; once it loads it is listed. Another fit that does not load keeps its row, locked.
    curated_fits_are_listed_only_while_their_mesh_loads = function()
        local packs, rev = Fits.PACKS, Fits.REV
        local function fit(name, slot, curated, piece)
            return {Outfit = name, Pack = 'p', Origin = 'custom', Slot = slot, Mesh = '/Game/' .. name, Whole = true,
                Curated = curated, Pieces = {{Slot = piece or slot, Name = name}}}
        end
        Fits.PACKS = {['c.suit'] = fit('Queen', 'FullOutfit', true, 'Chest'),
            ['p.suit'] = fit('Plain', 'FullOutfit', nil, 'Chest'), ['c.glasses'] = fit('Shades', 'Glasses', true)}
        Fits.REV = Fits.REV + 1
        local good, why = pcall(function()
            local loads = false
            local m = new({installed = function() return loads end})
            local function whole(id)
                for _, r in ipairs(m.rows('full')) do if r.whole == id then return r end end
            end
            local function tile(slot, id)
                for _, t in ipairs(m.tiles(slot, {})) do if t.fit == id then return t end end
            end
            eq(whole('c.suit'), nil, 'a curated suit that does not load: no row')
            eq(tile('Chest', 'c.suit'), nil, 'nor its pieces') eq(tile('Glasses', 'c.glasses'), nil, 'nor a curated head')
            eq(whole('p.suit').locked, true, 'another suit that does not load: its row, locked')
            ok(tile('Chest', 'p.suit'), 'and its piece')
            local n = m.count({'Chest', 'Glasses'}, {})
            eq(m.any({'Glasses'}, {}), false, 'no region for a curated piece that does not load')
            loads = true
            ok(whole('c.suit'), 'its mesh loads: listed') ok(tile('Chest', 'c.suit')) ok(tile('Glasses', 'c.glasses'))
            eq(m.count({'Chest', 'Glasses'}, {}), n + 2, 'and counted')
            eq(m.any({'Glasses'}, {}), true)
        end)
        Fits.PACKS, Fits.REV = packs, rev + 1
        ok(good, why)
    end,

    -- Game test of 86a9b4bcb (no curated pak): the Equipment page's first pass took 1746 ms, each curated mesh loaded
    -- on the game thread by the list (about 80 ms a miss). With o.known a list loads nothing: a curated fit not known
    -- yet is not listed. m.warm asks those meshes async (o.preload), then checks each (o.installed, no load then).
    curated_fits_are_listed_by_the_known_answer_and_warmed_async = function()
        local packs, rev = Fits.PACKS, Fits.REV
        local function fit(name, slot, curated, piece)
            return {Outfit = name, Pack = 'p', Origin = 'custom', Slot = slot, Mesh = '/Game/' .. name, Whole = true,
                Curated = curated, Pieces = {{Slot = piece or slot, Name = name}}}
        end
        Fits.PACKS = {['c.suit'] = fit('Queen', 'FullOutfit', true, 'Chest'),
            ['p.suit'] = fit('Plain', 'FullOutfit', nil, 'Chest'), ['c.glasses'] = fit('Shades', 'Glasses', true)}
        Fits.REV = Fits.REV + 1
        local good, why = pcall(function()
            local cache, loads, asked, steps, logs = {}, {}, nil, 0, {}
            local m = Model.new({slots = Slots, fits = Fits,
                installed = function(id) loads[#loads + 1] = id; cache[id] = id == 'c.suit'; return cache[id] end,
                known = function(id) return cache[id] end, log = function(line) logs[#logs + 1] = line end,
                preload = function(paths, what)
                    asked = {paths = paths, what = what}
                    return function() steps = steps + 1; return steps >= 2 end
                end})
            local function whole(id)
                for _, r in ipairs(m.rows('full')) do if r.whole == id then return r end end
            end
            local function tile(slot, id)
                for _, t in ipairs(m.tiles(slot, {})) do if t.fit == id then return t end end
            end
            eq(whole('c.suit'), nil, 'not known yet: no row') eq(tile('Glasses', 'c.glasses'), nil, 'nor a tile')
            eq(m.any({'Glasses'}, {}), false, 'nor a region')
            ok(whole('p.suit'), 'another suit: its row')
            eq(#loads, 0, 'a list loads no mesh')
            eq(m.warm(), true, 'asked') same(asked, {paths = {'/Game/Shades', '/Game/Queen'},
                what = 'closet curated meshes'})
            eq(m.warm(), true, 'loading') eq(m.warm(), true, 'loaded') eq(#loads, 0, 'no check before the load ended')
            local rev = m.rev
            eq(m.warm(), false, 'checked') same(loads, {'c.glasses', 'c.suit'}, 'by id')
            eq(m.rev, rev + 1, 'a fit listed now: the revision bumped (review of OL7d)')
            eq(logs[#logs], 'model: 2 curated mesh(es) asked async, then checked')
            ok(whole('c.suit'), 'its mesh loads: listed') eq(tile('Glasses', 'c.glasses'), nil, 'not loading: not listed')
            eq(m.warm(), false, 'nothing left to ask') eq(#loads, 2) eq(m.rev, rev + 1, 'no bump with nothing checked')
        end)
        Fits.PACKS, Fits.REV = packs, rev + 1
        ok(good, why)
    end,

    -- Every installed pack's suit (FitMeshType Body or none, EVE's) gets a row, the hand fits with them, by name.
    every_pack_suit_gets_a_row = function()
        local file = '~mods\\P\\p.dekcns.json'
        local text = '[{"UniqueFitID":"z.suit","DisplayName":"Zeta","FitMeshType":"Body","OutfitPaths":["/Game/Z.Z"]},'
            .. '{"UniqueFitID":"a.suit","DisplayName":"alpha","OutfitPaths":["/Game/A.A"]},'
            .. '{"UniqueFitID":"h.hair","DisplayName":"Aaa","FitMeshType":"Hair","OutfitPaths":["/Game/H.H"]},'
            .. '{"UniqueFitID":"d.suit","DisplayName":"Tachy","CharacterID":"Tachy","OutfitPaths":["/Game/D.D"]}]'
        local catalogue = {}
        CnsImport.merge(catalogue, CnsImport.parse(text, file).items, file)
        Fits.use(catalogue)
        local good, why = pcall(function()
            local rows = new({installed = function(f) return f ~= 'z.suit' end}).rows('full')
            eq(#rows, 5, 'four suits, Reset')
            same(rows[1], {whole = 'a.suit', outfit = 'alpha', pack = 'p', locked = false}, 'by name in any case')
            eq(rows[2].whole, CH46) eq(rows[3].whole, CH27)
            same(rows[4], {whole = 'z.suit', outfit = 'Zeta', pack = 'p', locked = true}, 'not installed: locked')
            ok(rows[5].reset, 'then Reset')
        end)
        Fits.use(nil)
        ok(good, why)
    end,

    -- Game check of 51995e9f (test-all, 9 Dec): each list fill sorted 1111 suits again ('our suit rows listed in 12-17
    -- ms'). The sorted order is read once a catalogue (Fits.PACKS, Fits.REV, Fits.BY_ID); the rows stay as before.
    full_rows_sort_once_per_catalogue = function()
        local all, n = Fits.all, 0
        Fits.all = function(...) n = n + 1; return all(...) end
        local good, why = pcall(function()
            local favs, show = {}, 'all'
            local m = Model.new({slots = Slots, fits = Fits, installed = function() return true end,
                presets = {is_fav = function(f) return favs[f] == true end, list = function() return {} end},
                filter = function() return show end})
            local first = m.rows('full')
            same(m.rows('full'), first, 'the same rows again')
            show, favs[CH27] = 'favourites', true
            eq(m.rows('full')[2].whole, CH27, 'Favourites: the favourite only')
            eq(n, 1, 'one read of the catalogue for three listings')
            Fits.REV = Fits.REV + 1
            show = 'all'
            m.rows('full')
            eq(n, 2, 'a changed catalogue is read again')
        end)
        Fits.all = all
        ok(good, why)
    end,

    -- installed loads the outfit's mesh: a Full row asks it only when its locked state is read, once.
    full_rows_ask_installed_only_when_read = function()
        local asked = {}
        local rows = new({installed = function(f) asked[#asked + 1] = f; return f ~= CH27 end}).rows('full')
        eq(#asked, 0, 'listing the rows loads no mesh')
        for _, row in ipairs(rows) do
            if row.whole == CH27 then
                eq(row.locked, true, 'not installed: locked') eq(row.locked, true, 'again')
            end
        end
        same(asked, {CH27}, 'asked once, for the row read')
    end,

    -- Shift Up's own suits (Origin original) come after the pack outfits, under the Original header.
    original_suits_sit_under_their_header = function()
        Fits.BY_ID.ZZ_ORIG = {Outfit = 'Original suit', Pack = 'Shift Up', Origin = 'original', Mesh = '/Game/O.O',
            Pieces = {}}
        Fits.BY_ID.ZZ_ORIG2 = {Outfit = 'Another original', Pack = 'Shift Up', Origin = 'original',
            Mesh = '/Game/O2.O2', Pieces = {}}
        local good, why = pcall(function()
            local rows = new().rows('full')
            eq(#rows, 6, 'two Custom suits, the header, two Original suits, Reset')
            eq(rows[1].whole, CH46) eq(rows[2].whole, CH27)
            same(rows[3], {header = 'original'}, 'the header after the pack outfits')
            eq(rows[4].whole, 'ZZ_ORIG2', 'by name') eq(rows[5].whole, 'ZZ_ORIG')
            ok(rows[6].reset, 'then Reset')
        end)
        Fits.BY_ID.ZZ_ORIG, Fits.BY_ID.ZZ_ORIG2 = nil, nil
        ok(good, why)
        for _, r in ipairs(new().rows('full')) do eq(r.header, nil, 'no Original suit: no header') end
    end,

    -- The Equipment page's rows (closet/equip/rows.lua) show a stock suit or hair SB does not own as display only.
    original_rows_and_tiles_say_display = function()
        Fits.BY_ID.ZZ_ORIG = {Outfit = 'Original suit', Pack = 'Shift Up', Origin = 'original', Mesh = '/Game/O.O',
            Pieces = {}}
        local good, why = pcall(function()
            for _, r in ipairs(new().rows('full')) do eq(r.display, r.whole == 'ZZ_ORIG' or nil, tostring(r.whole)) end
        end)
        Fits.BY_ID.ZZ_ORIG = nil
        ok(good, why)
        with_heads(function()
            for _, t in ipairs(new().tiles('Hair')) do
                eq(t.display, (t.fit == 'SB.Hair_001' or t.fit == 'SB.Hair_Nier_002') or nil, tostring(t.fit))
            end
        end)
    end,

    -- A whole outfit with no piece map comes off whole when a piece is picked.
    a_whole_pack_fit_comes_off_for_a_piece = function()
        Fits.PACKS = {['p.suit'] = {Outfit = 'P', Pack = 'p', Origin = 'custom', Mesh = '/Game/P.P', Whole = true,
            Pieces = {}}}
        local good, why = pcall(function()
            local m = new()
            same(m.choose(m.whole('p.suit'), 'Chest', CH27), {{fit = CH27, slots = {'Chest'}}}, 'only the piece')
        end)
        Fits.use(nil)
        ok(good, why)
    end,

    basebody_lists_fits_with_skin = function()
        local m = new({installed = function(f) return f == CH27 end})
        local t = m.tiles('BaseBody')
        eq(#t, 3, 'None, then each fit with Skin')
        same(t[1], {none = true}, 'None: the body rule picks the body')
        -- slot: the tile's word (closet/fits.lua's Fits.word_of), which a pick wears.
        same(t[2], {fit = CH27, slot = 'BaseBody', name = 'Ocean Maid', outfit = 'Ocean Maid', pack = 'AiK',
            locked = false}, 'Ocean Maid')
        eq(t[3].fit, CH46) eq(t[3].name, 'Kunoichi Shadow') eq(t[3].locked, true, 'not installed: locked')
        eq(m.piece(CH46, 'BaseBody').Name, 'Kunoichi Shadow', 'the body pseudo piece')
        eq(m.piece(CH46, 'Gloves').Name, 'Long gloves', 'a real piece')
    end,

    -- One tile per piece: a slot with two keyed pieces (the capes) lists both, each with its word.
    tiles_list_each_keyed_piece = function()
        with_peakform(function()
            local m = new()
            same(fits_of(m.tiles('Cape')), {'none', 'bq Cape.cloth', 'bq Cape.static'})
            local t = m.tiles('Cape')
            eq(t[2].name, 'Cape (cloth)') eq(t[3].off, true, 'the static cape is off by default')
            same(fits_of(m.tiles('NippleL')), {'none', 'pf NippleL.hoops'}, 'no base body: once per word')
            same(fits_of(m.tiles('Chest')), {'none', CH27 .. ' Chest', CH46 .. ' Chest', 'bq Chest'}, 'one word')
            local worn = {{fit = 'bq', slots = {'Cape.static'}}}
            local fit, word = m.worn(worn, 'Cape')
            eq(fit, 'bq') eq(word, 'Cape.static', 'the worn word')
            same(m.choose(worn, 'Cape.cloth', 'bq'), {{fit = 'bq', slots = {'Cape.cloth'}}},
                'one cape takes the other off')
        end)
    end,
    -- The base body's family (none picked: eve, EVE's own): a piece of another family is listed as unavailable, with
    -- the family it needs. A base body tile never is.
    tiles_of_another_family_are_unavailable = function()
        with_peakform(function()
            local m = new()
            local function need(choices)
                local out = {}
                for _, t in ipairs(m.tiles('Chest', choices)) do
                    if t.fit then out[#out + 1] = t.fit .. ' ' .. tostring(t.unavailable) end
                end
                return out
            end
            same(need({{fit = 'pf', slots = {'BaseBody'}}}), {CH27 .. ' eve', CH46 .. ' eve', 'bq nil'})
            same(need({}), {CH27 .. ' nil', CH46 .. ' nil', 'bq peakform'}, 'no base body: eve')
            for _, t in ipairs(m.tiles('BaseBody', {{fit = 'pf', slots = {'BaseBody'}}})) do
                eq(t.unavailable, nil, tostring(t.fit))
            end
            eq(m.tiles('Chest')[4].unavailable, nil, 'no choices given: none marked')
        end)
    end,
    -- The curated plan's underwear rule (owner answer 3): a slot of the base body's Defaults (SBO_Eve's bra and
    -- panty) has no None; another base body's slot keeps its None.
    a_default_slot_of_the_base_body_has_no_none = function()
        with_curated(function()
            local m = new()
            local eve = {{fit = 'SBO_Eve', slots = {'BaseBody'}}}
            eq(m.tiles('UndergarmentTop', eve)[1].none, nil, 'SBO_Eve: no None for the bra')
            eq(m.tiles('UndergarmentBottom', eve)[1].none, nil, 'SBO_Eve: no None for the panty')
            eq(m.tiles('Chest', eve)[1].none, true, 'SBO_Eve: Chest keeps its None')
            eq(m.tiles('UndergarmentTop', {{fit = 'pf', slots = {'BaseBody'}}})[1].none, true, 'peakform: None')
            eq(m.tiles('UndergarmentTop')[1].none, true, 'no look given: None')
        end)
    end,
    -- The shop's hook (o.owned(fit_id, key)): a piece tile is locked while not owned; no hook: installed only.
    a_piece_tile_is_locked_while_not_owned = function()
        with_curated(function()
            local eve = {{fit = 'SBO_Eve', slots = {'BaseBody'}}}
            local function first(m)
                for _, t in ipairs(m.tiles('Chest', eve)) do if t.fit then return t end end
            end
            ok(first(new()), 'a curated chest piece')
            eq(first(new()).locked, false, 'no hook: follows installed')
            eq(first(new({installed = function() return false end})).locked, true, 'not installed')
            eq(first(new({owned = function() return false end})).locked, true, 'not owned')
            local asked
            eq(first(new({owned = function() return true end})).locked, false, 'owned')
            local t = first(new({owned = function(id, key) asked = {id, key}; return true end}))
            local _ = t.locked
            eq(asked[1], t.fit, 'asked with the fit id')
        end)
    end,
    -- The Hex model: over a Base body a sidecar part of its own family is available, one of eve (the family of every
    -- sidecar no body matched) is not.
    a_base_body_is_offered_only_parts_built_for_it = function()
        local function top(family)
            return {Body = family, Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {1}}}}
        end
        Fits.use({hb = sidecar_item('hb', {Body = 'horsen', Role = 'body', Base = true, Skin = PF_SKIN}),
            et = sidecar_item('et', top('eve')), ht = sidecar_item('ht', top('horsen'))})
        local good, why = pcall(function()
            local need = {}
            for _, t in ipairs(new().tiles('Chest', {{fit = 'hb', slots = {'BaseBody'}}})) do
                if t.fit then need[t.fit] = t.unavailable or 'fits' end
            end
            eq(need.et, 'eve') eq(need.ht, 'fits')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- Ruling 18 of the mix and match plan: a piece with OnlyOn is unavailable on another base body, named by the
    -- outfit of the first base body it lists ("Needs body: <base name>"). Ruling 17: the tiles list the pieces of the
    -- pinned variant, the one worn as parts.
    a_piece_only_on_another_base_body_is_unavailable = function()
        local items = {
            pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN}),
            suit = sidecar_item('suit', {Body = 'peakform', Role = 'body', Skin = PF_SKIN}),
            bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Variant = 2,
                Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {37}}},
                Variants = {[2] = {Pieces = {{Slot = 'Chest', Name = 'Top B', Materials = {37}, OnlyOn = {'pf'}}}}}})}
        items.pf.DisplayName = 'Peak Form'
        items.bq.Variants[2] = {Mesh = '/Game/PF/bq2', HiddenMats = {}}
        Fits.use(items)
        local good, why = pcall(function()
            local m = new()
            local function top(choices)
                for _, t in ipairs(m.tiles('Chest', choices)) do if t.fit == 'bq' then return t end end
            end
            eq(top({{fit = 'pf', slots = {'BaseBody'}}}).name, 'Top B', "the pinned variant's piece")
            eq(top({{fit = 'pf', slots = {'BaseBody'}}}).unavailable, nil, 'on its base body')
            eq(top({{fit = 'suit', slots = {'BaseBody'}}}).unavailable, 'Peak Form', "another: its base body's name")
            eq(m.piece('bq', 'Chest').Name, 'Top B', 'a pick wears the pinned piece')
            same(m.choose({{fit = 'pf', slots = {'BaseBody'}}}, 'Chest', 'bq'),
                {{fit = 'pf', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Chest'}}})
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- Game check of c62583f72 (1041 packs, the Mix and Match page froze 91 s): count gives what counting the tiles of
    -- the slots gives, for each look (Role bodies with and without Hide, OnlyOn, two families, no base body).
    count_agrees_with_the_tiles = function()
        local items = {
            pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {
                {Slot = 'NippleL', Key = 'hoops', Name = 'Hoops', Materials = {18}}}}),
            suit = sidecar_item('suit', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {
                {Slot = 'NippleL', Key = 'hoops', Name = 'Hoops', Materials = {21}}}}),
            bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Pieces = {
                {Slot = 'Chest', Name = 'Top', Materials = {37}, OnlyOn = {'pf'}},
                {Slot = 'Cape', Name = 'Cape', Materials = {9}}}}),
            hb = sidecar_item('hb', {Body = 'horsen', Role = 'body', Skin = PF_SKIN}),
            ayane = sidecar_item('ayane', {Body = 'horsen', Role = 'body', Skin = {[43] = {'TorsoUpper'}}, Hide = {43},
                Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {3}}, {Slot = 'Cape', Name = 'Skirt',
                    Materials = {4}, OnlyOn = {'ayane'}}}})}
        Fits.use(items)
        local good, why = pcall(function()
            local m = new()
            local slots = {}
            for _, s in ipairs(Slots.LIST) do if s[1] ~= 'BaseBody' then slots[#slots + 1] = s[1] end end
            for _, look in ipairs({{}, {{fit = 'pf', slots = {'BaseBody'}}}, {{fit = 'suit', slots = {'BaseBody'}}},
                    {{fit = 'hb', slots = {'BaseBody'}}}, {{fit = 'ayane', slots = {'BaseBody'}}}, {{fit = 'bq'}}}) do
                local n, others, seen, base = 0, 0, {}, Fits.base_body(look)
                for _, slot in ipairs(slots) do
                    for _, t in ipairs(m.tiles(slot, look)) do
                        if not t.none and not t.unavailable then
                            n = n + 1
                            if t.fit ~= base and not seen[t.fit] then seen[t.fit] = true; others = others + 1 end
                        end
                    end
                end
                local cn, co = m.count(slots, look)
                local name = look[1] and look[1].fit or 'no look'
                eq(cn, n, name .. ': tiles') eq(co, others, name .. ': other outfits')
            end
            local _, over_hb = m.count(slots, {{fit = 'hb', slots = {'BaseBody'}}})
            eq(over_hb, 1, "Horsen nude: Ayane's top (her skirt is hers alone)")
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- The region grid's any-fit (Schizo 7 Dec 2026): sub keeps only that subcategory's pieces, a piece's own Sub
    -- when it is in the set subs, else its slot's (Slots.sub).
    any_filters_by_sub = function()
        Fits.use({
            pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {
                {Slot = 'NippleL', Key = 'hoops', Name = 'Hoops', Materials = {18}}}}),
            bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Pieces = {
                {Slot = 'Chest', Name = 'Top', Materials = {37}, Sub = 'swim'}}})})
        local good, why = pcall(function()
            local m, look = new(), {{fit = 'pf', slots = {'BaseBody'}}}
            eq(m.any({'Chest', 'Cape', 'NippleL'}, look), true, 'no sub: any piece')
            eq(m.any({'Chest', 'Cape'}, look, 'piercings'), false, 'no piercing in Chest or Cape')
            eq(m.any({'Chest', 'NippleL'}, look, 'piercings'), true, "the body's own hoops")
            eq(m.any({'Chest'}, look, 'clothing'), true, "Sub not in subs: the slot's clothing")
            eq(m.any({'Chest'}, look, 'clothing', {swim = true}), false, 'its own Sub set: not clothing')
            eq(m.any({'Chest'}, look, 'swim', {swim = true}), true, 'its own Sub')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- The tiles are kept until the catalogue changes: a fit changed in place (a variant pick) counts in Fits.REV.
    tiles_follow_a_change_counted_by_rev = function()
        with_peakform(function()
            local m = new()
            same(fits_of(m.tiles('Chest')), {'none', CH27 .. ' Chest', CH46 .. ' Chest', 'bq Chest'})
            Fits.PACKS.top = Fits.pack(sidecar_item('top', {Role = 'parts',
                Pieces = {{Slot = 'Chest', Name = 'Tee', Materials = {1}}}}), 1)
            Fits.REV = Fits.REV + 1
            same(fits_of(m.tiles('Chest')), {'none', CH27 .. ' Chest', CH46 .. ' Chest', 'bq Chest', 'top Chest'})
        end)
    end,
    -- Ruling 18: Ayane is a Role body (it can be the base body) whose pieces are also parts over Horsen. A Role body
    -- with Hide (its own skin, hidden when worn as parts) lists its pieces over another base body of its family; one
    -- without (Peak Form: its pieces are sections of its body) only as the base body (Ruling 7).
    a_role_body_with_hide_lists_its_pieces_over_another_base = function()
        Fits.use({hb = sidecar_item('hb', {Body = 'horsen', Role = 'body', Skin = PF_SKIN}),
            ayane = sidecar_item('ayane', {Body = 'horsen', Role = 'body', Skin = {[43] = {'TorsoUpper'}}, Hide = {43},
                Pieces = {{Slot = 'Chest', Name = 'Top', Materials = {3}}}})})
        local good, why = pcall(function()
            local m = new()
            same(fits_of(m.tiles('Chest', {{fit = 'hb', slots = {'BaseBody'}}})), {'none', CH27 .. ' Chest',
                CH46 .. ' Chest', 'ayane Chest'}, 'Ayane Top over Horsen')
            local look = m.choose({{fit = 'hb', slots = {'BaseBody'}}}, 'Chest', 'ayane')
            same(look, {{fit = 'hb', slots = {'BaseBody'}}, {fit = 'ayane', slots = {'Chest'}}})
            local plan = assert(Dress.plan(look))
            eq(plan.body.fit, 'hb') same(plan.added[1].show, {[3] = true}, 'its skin stays hidden')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- Schizo 5 Dec 2026: the Head page works on any base body. A suit's piece in a head slot (Battle Queen's Crown)
    -- is never unavailable for its body family.
    head_pieces_fit_any_base_body = function()
        Fits.use({bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Pieces = {
            {Slot = 'Chest', Name = 'Top', Materials = {37}}, {Slot = 'Headwear', Name = 'Crown', Materials = {40}}}})})
        local good, why = pcall(function()
            local m = new()
            local eve = {{fit = CH27, slots = {'BaseBody'}}}
            local crown
            for _, t in ipairs(m.tiles('Headwear', eve)) do if t.fit == 'bq' then crown = t end end
            ok(crown, 'the Crown is listed') eq(crown.unavailable, nil, 'on an eve body')
            eq(m.tiles('Chest', eve)[#m.tiles('Chest', eve)].unavailable, 'peakform', 'its Top still needs its body')
        end)
        Fits.use(nil)
        ok(good, why)
        -- A part picked over Peak Form worn whole (Ruling 14) drops the eve parts, not an eve Crown.
        Fits.use({pf = sidecar_item('pf', {Body = 'peakform', Role = 'body', Skin = PF_SKIN, Pieces = {}}),
            bq = sidecar_item('bq', {Body = 'peakform', Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'Top',
                Materials = {37}}}}),
            crown = sidecar_item('crown', {Role = 'parts', Pieces = {{Slot = 'Headwear', Name = 'Crown',
                Materials = {4}}}}),
            gl = sidecar_item('gl', {Role = 'parts', Pieces = {{Slot = 'Gloves', Name = 'Gloves', Materials = {5}}}})})
        good, why = pcall(function()
            local out = new().choose({{fit = 'pf'}, {fit = 'crown', slots = {'Headwear'}},
                {fit = 'gl', slots = {'Gloves'}}}, 'Chest', 'bq')
            local fits = {}
            for _, c in ipairs(out) do fits[#fits + 1] = c.fit .. ' ' .. table.concat(c.slots or {'whole'}, ',') end
            same(fits, {'pf BaseBody', 'crown Headwear', 'bq Chest'})
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- Ruling 7: a Role body fit's pieces are listed only when it is the base body (picked, or worn whole: Ruling 6);
    -- with none, once per word, unavailable.
    body_pieces_are_the_base_bodys_only = function()
        with_peakform(function()
            local m = new()
            local function tiles(choices)
                local out = {}
                for _, t in ipairs(m.tiles('NippleL', choices)) do
                    if t.fit then out[#out + 1] = t.fit .. ' ' .. t.slot .. ' ' .. tostring(t.unavailable) end
                end
                return out
            end
            same(tiles({{fit = 'suit', slots = {'BaseBody'}}}), {'suit NippleL.hoops nil'})
            same(tiles({{fit = 'pf', slots = {'BaseBody'}}}), {'pf NippleL.hoops nil'})
            same(tiles({{fit = 'pf'}}), {'pf NippleL.hoops nil'}, 'Peak Form worn whole is the base body')
            same(tiles({}), {'pf NippleL.hoops peakform'}, 'no base body: once, unavailable')
            same(tiles({{fit = CH27, slots = {'BaseBody'}}}), {'pf NippleL.hoops peakform'}, 'an eve body')
        end)
    end,
    -- Peak Form worn whole is the base body (Ruling 6): its family's parts are offered, eve's are not.
    a_role_body_worn_whole_sets_the_family = function()
        with_peakform(function()
            local m = new()
            local out = {}
            for _, t in ipairs(m.tiles('Chest', {{fit = 'pf'}})) do
                if t.fit then out[#out + 1] = t.fit .. ' ' .. tostring(t.unavailable) end
            end
            same(out, {CH27 .. ' eve', CH46 .. ' eve', 'bq nil'})
            eq(Fits.family({{fit = 'pf'}}), 'peakform') eq(Fits.family({{fit = 'bq'}}), 'eve', 'parts are no body')
            eq(Fits.family({{fit = 'pf'}, {fit = 'suit', slots = {'BaseBody'}}}), 'peakform')
            eq(Fits.base_body({{fit = 'pf'}, {fit = 'suit', slots = {'BaseBody'}}}), 'suit', 'a picked body first')
        end)
    end,
    -- Revised Ruling 6: Peak Form worn whole wears BaseBody, so a part picked over it keeps it as the picked base body
    -- and the look plans.
    a_part_over_a_whole_role_body_keeps_it_as_the_base_body = function()
        with_peakform(function()
            local m = new()
            eq(m.worn({{fit = 'pf'}}, 'BaseBody'), 'pf')
            local look = m.choose({{fit = 'pf'}}, 'Chest', 'bq')
            same(look, {{fit = 'pf', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Chest'}}})
            local plan = assert(Dress.plan(look))
            eq(plan.body.fit, 'pf') eq(plan.added[1].fit, 'bq', 'the Top worn on Peak Form') eq(plan.unmatched, nil)
            look = m.choose({{fit = 'pf'}}, 'NippleL.hoops', 'pf')
            same(look, {{fit = 'pf', slots = {'BaseBody', 'NippleL.hoops'}}})
            eq(assert(Dress.plan(look)).body.fit, 'pf')
        end)
    end,
    -- Only the base body's whole choice becomes the picked BaseBody: another whole Role body comes off whole, as on dev.
    only_the_base_bodys_whole_choice_wears_base_body = function()
        with_peakform(function()
            local m = new()
            local both = {{fit = 'pf'}, {fit = 'suit'}}
            eq(m.worn(both, 'BaseBody'), 'pf', 'the base body only')
            local look = m.choose(both, 'Chest', 'bq')
            same(look, {{fit = 'pf', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Chest'}}})
            eq(assert(Dress.plan(look)).body.fit, 'pf')
            look = m.choose(both, 'Gloves', nil)
            same(look, {{fit = 'pf', slots = {'BaseBody'}}}, 'None in Gloves')
            eq(assert(Dress.plan(look)).body.fit, 'pf')
            look = m.choose({{fit = CH27}, {fit = 'pf'}}, 'Gloves', CH46)
            eq(m.worn(look, 'BaseBody'), nil, 'no picked body')
            local plan = assert(Dress.plan(look))
            ok(plan.body.fit ~= 'pf', 'the body is not switched to Peak Form') eq(plan.unmatched, nil)
        end)
    end,
    -- Ruling 14: the base body's whole choice turned into the picked BaseBody drops the parts of another family.
    promoting_the_base_body_drops_parts_of_another_family = function()
        with_peakform(function()
            local look = new().choose({{fit = 'pf'}, {fit = CH46, slots = {'Gloves'}}}, 'Chest', 'bq')
            same(look, {{fit = 'pf', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Chest'}}})
            eq(assert(Dress.plan(look)).unmatched, nil)
        end)
    end,
    -- A forced plan body of Role body that no choice names is the base body.
    a_forced_role_body_is_the_base_body = function()
        with_peakform(function()
            local look = {{fit = 'bq', slots = {'Chest'}}}
            eq(Fits.base_body(look, nil, 'pf'), 'pf')
            eq(Fits.base_body(look, nil, CH27), nil, 'not a Role body')
            eq(Fits.base_body({{fit = 'pf', slots = {'NippleL.hoops'}}}, nil, 'pf'), nil, 'worn as parts')
        end)
    end,
    -- A sidecar pack worn whole has no pieces (as before its sidecar): it wears no slot and comes off whole.
    a_role_fit_worn_whole_has_no_pieces = function()
        with_peakform(function()
            local m = new()
            eq(m.worn({{fit = 'bq'}}, 'Chest'), nil, 'no Chest worn')
            eq(m.worn({{fit = 'pf'}}, 'NippleL'), nil)
            same(m.choose({{fit = 'bq'}}, 'Chest', CH27), {{fit = CH27, slots = {'Chest'}}}, 'off whole')
        end)
    end,
    -- Task 9e: a fit whose sidecar was dropped (Fits.drop) has no piece: a pick of it (a row read before the drop) is
    -- nothing to wear, never an error. It is no base body tile either.
    a_dropped_sidecar_is_nothing_to_wear = function()
        with_peakform(function()
            local m = new()
            Fits.drop('suit')
            local worn = {{fit = 'pf', slots = {'BaseBody'}}}
            same(m.choose(worn, 'BaseBody', 'suit'), worn, 'the look kept')
            same(m.choose(worn, 'NippleL.hoops', 'suit'), worn, 'a part too')
            same(fits_of(m.tiles('BaseBody')), {'none', CH27 .. ' BaseBody', CH46 .. ' BaseBody', 'pf BaseBody'})
        end)
        Fits.DROPPED = {}
    end,
    -- The Peak Form Head's piercings are listed under their slot always (Ruling 4), each by its word.
    head_piercings_are_listed = function()
        local item = sidecar_item('fbface', {Body = 'peakform', Role = 'head', Pieces = {
            {Slot = 'BrowPiercing', Name = 'Brow', Materials = {1}},
            {Slot = 'NosePiercing', Key = 'stud', Name = 'Stud', Materials = {2}},
            {Slot = 'NosePiercing', Key = 'ring', Name = 'Ring', Materials = {3}}}})
        item.Slot = 'Face'
        Fits.use({fbface = item})
        local good, why = pcall(function()
            local m = new()
            same(fits_of(m.tiles('BrowPiercing')), {'none', 'fbface BrowPiercing'})
            same(fits_of(m.tiles('NosePiercing', {})), {'none', 'fbface NosePiercing.stud', 'fbface NosePiercing.ring'})
            eq(m.tiles('NosePiercing')[3].name, 'Ring')
            same(fits_of(m.tiles('Face')), {'none', 'fbface Face'}, 'the face once')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    -- Peak Form to Peak Form: Skin Suit: its worn pieces move to the suit's piece of the same Slot and Key.
    choosing_the_suit_body_carries_pieces = function()
        with_peakform(function()
            local m = new()
            local out = m.choose({{fit = 'pf', slots = {'BaseBody', 'NippleL.hoops'}}}, 'BaseBody', 'suit')
            eq(Dress.words(out), 'suit:BaseBody,NippleL.hoops')
            out = m.choose({{fit = 'pf', slots = {'BaseBody', 'NippleL.hoops'}}}, 'BaseBody', CH27)
            eq(Dress.words(out), 'pf:NippleL.hoops ' .. CH27 .. ':BaseBody', 'another family: nothing carried')
        end)
    end,
    -- The Peak Form Head's piercings go with their face (mix and match spec): another face (or None) takes them off, a
    -- piercing takes another face off and keeps its own.
    another_face_takes_off_head_piercings = function()
        local function face(id, closet)
            local item = sidecar_item(id, closet)
            item.Slot = 'Face'
            return item
        end
        Fits.use({fbface = face('fbface', {Body = 'peakform', Role = 'head', Pieces = {
            {Slot = 'BrowPiercing', Name = 'Brow', Materials = {1}},
            {Slot = 'NosePiercing', Name = 'Nose', Materials = {2}}}}), other = face('other')})
        local good, why = pcall(function()
            local m = new()
            local worn = {{fit = 'fbface', slots = {'Face', 'BrowPiercing'}}}
            eq(Dress.words(m.choose(worn, 'Face', 'other')), 'other:Face', 'another face takes its piercings off')
            same(m.choose({{fit = 'fbface', slots = {'BrowPiercing'}}}, 'Face', nil), {}, 'Face None too')
            eq(Dress.words(m.choose({{fit = 'other', slots = {'Face'}}}, 'NosePiercing', 'fbface')),
                'fbface:NosePiercing', 'a piercing takes another face off')
            eq(Dress.words(m.choose(worn, 'NosePiercing', 'fbface')), 'fbface:Face,BrowPiercing,NosePiercing',
                'its own face stays')
            eq(Dress.words(m.choose(worn, 'BrowPiercing', nil)), 'fbface:Face', 'a piercing off keeps its face')
        end)
        Fits.use(nil)
        ok(good, why)
    end,
    sorted_fits_include_pack_fits = function()
        with_peakform(function()
            local m = new()
            same(fits_of(m.tiles('BaseBody')), {'none', CH27 .. ' BaseBody', CH46 .. ' BaseBody', 'pf BaseBody',
                'suit BaseBody'})
        end)
    end,
    choose_sets_and_clears_basebody = function()
        local m = new()
        local start = {{fit = CH46, slots = {'Gloves'}}}
        local out = m.choose(start, 'BaseBody', CH27)
        eq(m.worn(out, 'BaseBody'), CH27) eq(m.worn(out, 'Gloves'), CH46)
        eq(assert(Dress.plan(out)).body.fit, CH27, 'the picked body')
        out = m.choose(out, 'BaseBody', CH46)
        eq(m.worn(out, 'BaseBody'), CH46) eq(#out, 1, "Ocean Maid's choice goes with its body")
        same(slots_of(out, CH46), {'BaseBody', 'Gloves'})
        out = m.choose(out, 'BaseBody', nil)
        same(out, {{fit = CH46, slots = {'Gloves'}}}, 'None: no body picked')
        same(start, {{fit = CH46, slots = {'Gloves'}}}, 'input untouched')
        -- A whole outfit keeps its pieces when its body is picked.
        out = m.choose(m.whole(CH27), 'BaseBody', CH27)
        eq(m.worn(out, 'Chest'), CH27) eq(m.worn(out, 'BaseBody'), CH27)
        eq(assert(Dress.plan(out)).body.fit, CH27)
    end,

    tiles_start_with_none_and_lock_missing_packs = function()
        local asked = 0
        local m = new({installed = function(f) asked = asked + 1; return f == CH27 end})
        local t = m.tiles('Chest')
        eq(#t, 3, 'tiles')
        eq(asked, 0, 'counting tiles loads no mesh (locked read on first use)')
        same(t[1], {none = true}, 'none')
        eq(t[2].fit, CH27) eq(t[2].name, 'Maid top') eq(t[2].outfit, 'Ocean Maid') eq(t[2].pack, 'AiK')
        eq(t[2].locked, false) eq(t[3].fit, CH46) eq(t[3].locked, true)
        eq(m.tiles('Legs')[2].off, true, 'stockings off by default')
        same(m.tiles('Gloves')[3].covers, {'ArmUpper', 'Forearm', 'Hand'}, 'covers')
        same(m.tiles('UndergarmentTop')[2].also, {'UndergarmentBottom'}, 'also')
        eq(#m.tiles('Face'), 1, 'none only')
    end,

    choose_replaces_a_slot_across_outfits = function()
        local m = new()
        local start = {{fit = CH27, slots = {'Chest', 'Shoes'}}}
        eq(m.worn(start, 'Chest'), CH27)
        local out = m.choose(start, 'Chest', CH46)
        eq(m.worn(out, 'Chest'), CH46) eq(m.worn(out, 'Shoes'), CH27)
        same(slots_of(out, CH27), {'Shoes'}) same(slots_of(out, CH46), {'Chest'})
        same(start, {{fit = CH27, slots = {'Chest', 'Shoes'}}}, 'input untouched')
        ok(Dress.plan(out), 'plans')
    end,

    choose_expands_a_whole_outfit = function()
        local m = new()
        local start = m.whole(CH27)
        same(start, {{fit = CH27}}, 'whole')
        eq(m.worn(start, 'Chest'), CH27) eq(m.worn(start, 'Legs'), nil, 'Off piece not worn')
        local out = m.choose(start, 'Chest', CH46)
        eq(m.worn(out, 'Collar'), CH27) eq(m.worn(out, 'Chest'), CH46) eq(m.worn(out, 'Legs'), nil)
        ok(out[1].slots, 'expanded')
        ok(Dress.plan(out), 'plans')
        same(start, {{fit = CH27}}, 'input untouched')
    end,

    choose_frees_occupied_slots = function()
        local m = new()
        -- CH27's Leotard (UndergarmentTop) occupies UndergarmentBottom.
        local out = m.choose({{fit = CH46, slots = {'Chest'}}}, 'UndergarmentTop', CH27)
        eq(m.worn(out, 'UndergarmentTop'), CH27)
        local worn = {{fit = CH27, slots = {'UndergarmentTop', 'Shoes'}}}
        -- Picking a piece for the occupied slot takes the Leotard off.
        local off = m.choose(worn, 'UndergarmentBottom', nil)
        eq(m.worn(off, 'UndergarmentTop'), nil) eq(m.worn(off, 'Shoes'), CH27)
        ok(Dress.plan(off), 'plans')
        -- Picking the Leotard frees the slot it occupies in another outfit.
        local both = m.choose({{fit = CH46, slots = {'Chest'}}, {fit = CH27, slots = {'Shoes'}}}, 'UndergarmentTop',
            CH27)
        eq(m.worn(both, 'UndergarmentTop'), CH27) eq(m.worn(both, 'Chest'), CH46)
        ok(Dress.plan(both), 'plans')
    end,

    none_takes_a_slot_off = function()
        local m = new()
        local out = m.choose({{fit = CH27, slots = {'Chest', 'Shoes'}}}, 'Chest', nil)
        eq(m.worn(out, 'Chest'), nil) eq(m.worn(out, 'Shoes'), CH27)
        same(m.choose({{fit = CH27, slots = {'Chest'}}}, 'Chest', nil), {}, 'empty choices dropped')
        local w = m.choose(m.whole(CH27), 'Chest', nil)
        eq(m.worn(w, 'Chest'), nil) eq(m.worn(w, 'Collar'), CH27)
    end,

    -- Head fits: the Full tab lists suits only; the Hair row lists stock then pack fits; a head pick keeps the suit;
    -- a fit whose mesh does not load is locked, read lazily; an empty Mesh counts as installed.
    the_full_tab_lists_suits_only = function()
        with_heads(function()
            local full = {}
            for _, r in ipairs(new().rows('full')) do if r.whole then full[r.whole] = true end end
            ok(full['p.suit'] and not full.b and not full['SB.Hair_001'], 'Full lists the suit, not the hair')
        end)
    end,

    hair_rows_list_stock_then_custom = function()
        with_heads(function()
            local asked = {}
            local m, names = new({installed = function(id) asked[#asked + 1] = id return true end}), {}
            eq(#asked, 0, 'no installed call yet')
            for _, t in ipairs(m.tiles('Hair')) do names[#names + 1] = t.none and 'none' or t.fit end
            same(names, {'none', 'SB.Hair_001', 'SB.Hair_Nier_002', 'b'}, 'none, stock, then pack')
        end)
    end,

    a_head_pick_keeps_the_suit = function()
        with_heads(function()
            local m = new()
            same(m.choose(m.whole('p.suit'), 'Hair', 'b'), {{fit = 'p.suit'}, {fit = 'b', slots = {'Hair'}}})
        end)
    end,

    a_head_fit_has_an_options_page = function()
        with_heads(function()
            Fits.PACKS.b.Controls = {VectorControls = {{DisplayName = 'Root', ParamName = 'RootColor',
                MaterialIndex = 0}}}
            same(new().options('b'), {{header = 'Bee'}, {section = 'Other', toggles = {}},
                {colour = 1, name = 'Root', depth = 1}, {reset_fit = true}}, 'its colour under Other')
        end)
    end,

    -- Hair parts (Schizo 1 Dec 2026): every toggle of a hair (its pack's or one per mesh slot) is in the Parts section,
    -- whatever its name says ('hair' would put it under Hair).
    a_hair_lists_its_toggles_under_parts = function()
        with_heads(function()
            Fits.PACKS.b.Controls = {MaterialToggles = {{DisplayName = 'Hair', MaterialIndex = 0, Value = true},
                {DisplayName = 'Hat', MaterialIndex = 1, Value = true}}}
            same(new().options('b'), {{header = 'Bee'}, {section = 'Parts', toggles = {0, 1}},
                {toggle = 0, name = 'Hair', section = 'Parts', depth = 1},
                {toggle = 1, name = 'Hat', section = 'Parts', depth = 1}, {reset_fit = true}}, 'both under Parts')
            same(new().options('b', nil, nil, {'Hair'}), new().options('b'),
                'a head slot named: the head part applies the toggles, the rows stay')
        end)
    end,

    -- A part made from a mesh slot (closet/fits.lua's Part) carries its place for the 'Part N' label.
    a_mesh_slot_part_carries_its_place = function()
        with_heads(function()
            Fits.PACKS.b.Controls = {MaterialToggles = {{DisplayName = 'Material #26', MaterialIndex = 1, Part = 2,
                Value = true}}}
            same(new().options('b')[3], {toggle = 1, name = 'Material #26', section = 'Parts', depth = 1, part = 2})
        end)
    end,

    -- Game check of 6baae99f: [BG3] Shadowheart lost its Other section once its parts covered every mesh slot. A
    -- hair's parts cover no control: Accessory Color and Root Color stay rows of Other next to the Parts section.
    a_hairs_parts_leave_its_controls_in_other = function()
        with_heads(function()
            Fits.PACKS.b.Controls = {MaterialToggles = {{DisplayName = 'Accessories', MaterialIndex = 0, Value = true},
                {DisplayName = 'Hair', MaterialIndex = 1, Value = true}},
                VectorControls = {{DisplayName = 'Accessory Color', MaterialIndex = 0},
                    {DisplayName = 'Root Color', MaterialIndex = 1}}}
            same(new().options('b', 0), {{header = 'Bee'}, {section = 'Parts', toggles = {0, 1}},
                {toggle = 0, name = 'Accessories', section = 'Parts', depth = 1},
                {toggle = 1, name = 'Hair', section = 'Parts', depth = 1},
                {section = 'Other', toggles = {}},
                {colour = 1, name = 'Accessory Color', depth = 1}, {colour = 2, name = 'Root Color', depth = 1},
                {reset_fit = true}}, 'the parts, then the pack controls under Other')
        end)
    end,

    whole_keeps_the_head_choices = function()
        with_heads(function()
            same(new().whole('q.suit', {{fit = 'p.suit'}, {fit = 'b', slots = {'Hair'}}}),
                {{fit = 'q.suit'}, {fit = 'b', slots = {'Hair'}}})
        end)
    end,

    a_head_fit_whose_mesh_does_not_load_is_locked = function()
        with_heads(function()
            local asked = {}
            local m = new({installed = function(id) asked[#asked + 1] = id return id ~= 'SB.Hair_Nier_002' end})
            local tiles = m.tiles('Hair')
            eq(#asked, 0, 'tiles built without loading a mesh')
            eq(tiles[3].locked, true, 'mesh does not load: locked') eq(tiles[2].locked, false)
            same(asked, {'SB.Hair_Nier_002', 'SB.Hair_001'}, 'asked once per tile read, in the order read')
            eq(m.tiles('Ponytail')[2].locked, false, 'an empty mesh is installed')
            eq(#asked, 2, 'and is never asked')
        end)
    end,

    -- User decision: Original (game) suits are worn whole only, from Full outfit; the region tabs and the Body tab list
    -- Custom pieces only.
    original_suits_are_listed_in_full_outfit_only = function()
        Fits.BY_ID.ZZ_ORIG = {Outfit = 'Original suit', Pack = 'Shift Up', Origin = 'original', Mesh = '/Game/O.O',
            Skin = {[0] = {'HeadNeck'}}, Pieces = {{Slot = 'Chest', Name = 'Suit top', Materials = {1}},
                {Slot = 'Necklace', Name = 'Suit necklace', Materials = {2}}}}
        local good, why = pcall(function()
            local m = new()
            local full = {}
            for _, r in ipairs(m.rows('full')) do if r.whole then full[r.whole] = true end end
            ok(full.ZZ_ORIG and full[CH27], 'Full outfit lists the Original suit with the Custom ones')
            local n = 0
            for _, entry in ipairs(Slots.LIST) do
                -- Stock hair is listed on the Head tab (Schizo's decision): head slots are not in this rule.
                for _, t in ipairs(Slots.group(entry[1]) ~= 'head' and m.tiles(entry[1]) or {}) do
                    ok(t.fit ~= 'ZZ_ORIG', entry[1] .. ': an Original tile')
                    n = n + (t.fit and 1 or 0)
                end
            end
            ok(n > 0, 'Custom tiles listed')
            eq(m.tiles('Chest')[2].fit, CH27, 'the Custom tops stay')
            eq(#m.tiles('Necklace'), 1, 'a slot only the Original suit fills: None alone')
        end)
        Fits.BY_ID.ZZ_ORIG = nil
        ok(good, why)
    end,

    choose_always_plans = function()
        local m = new()
        local starts = {m.whole(CH27), m.whole(CH46),
            {{fit = CH27, slots = {'Chest'}}, {fit = CH46, slots = {'Gloves'}}}}
        local n = 0
        for _, start in ipairs(starts) do
            for _, slot in ipairs(Slots.LIST) do
                for _, tile in ipairs(m.tiles(slot[1])) do
                    local out = m.choose(start, slot[1], tile.fit)
                    n = n + 1
                    if #out > 0 then
                        local plan, why = Dress.plan(out)
                        ok(plan, ('%s %s: %s'):format(slot[1], tostring(tile.fit), tostring(why)))
                    end
                end
            end
        end
        ok(n > 0, 'ran')
    end,
}
run('model_test', tests)
