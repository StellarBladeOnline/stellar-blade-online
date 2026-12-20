-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's sub-pages on the Equipment page (closet/equip/page_model.lua) over fake layers: the Colour and options
-- page (Global colours first, the outfit's sections, Reset this outfit), the preset page, the name page and the Yes/No
-- page. A change writes through its layer and shows the page's preview look on the studio.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end}
local T = require('ui.text')
local PageModel = require('closet.equip.page_model')
local Fits = require('closet.fits')
local Slots = require('closet.slots')
local Model = require('closet.ui.model')

-- Model.options' answer for fit 'x': its header, a variant row, a section with one piece, Reset this outfit.
local OPTIONS = {x = {{header = 'X'}, {variant = true}, {section = 'Chest', toggles = {1}},
    {toggle = 1, name = 'Top', section = 'Chest', depth = 1}, {reset_fit = true}}}

local function make(list, cam)
    local s = {calls = {}, shows = {}, tells = {}, worn = {{fit = 'x'}, {fit = 'h', slots = {'Hair'}}}}
    local function log(x) s.calls[#s.calls + 1] = x end
    local options = {variant = function() return 1 end, get = function() return true end,
        set = function(_, _, key, v) log('options.set ' .. key .. ' ' .. tostring(v)); return true end,
        step = function() log('options.step'); return true end,
        cycle = function() log('options.cycle'); return true end,
        set_variant = function() log('options.set_variant'); return true end, choice = function() return 'pack' end,
        reset = function(fit) log('options.reset ' .. fit); return true end, off = function() log('options.off') end}
    s.on = {} -- The Global colour roles turned on.
    local colour = {get = function(r) return s.on[r] == true, {R = 0, G = 0, B = 0} end,
        turn = function(r, on) log('colour.turn ' .. r .. ' ' .. tostring(on)); s.on[r] = on; return true end,
        step = function(r, c, d) log('colour.step ' .. r .. ' ' .. c .. ' ' .. d); return true end,
        off = function() log('colour.off') end}
    s.lily_on = {} -- Lily's own palette's roles turned on.
    local lily_colour = {get = function(r) return s.lily_on[r] == true, {R = 0, G = 0, B = 0} end,
        turn = function(r, on) log('lily.turn ' .. r .. ' ' .. tostring(on)); s.lily_on[r] = on; return true end,
        step = function(r, c, d) log('lily.step ' .. r .. ' ' .. c .. ' ' .. d); return true end,
        off = function() log('lily.off') end}
    s.adam_on = {} -- Adam's own palette's roles turned on.
    local adam_colour = {get = function(r) return s.adam_on[r] == true, {R = 0, G = 0, B = 0} end,
        turn = function(r, on) log('adam.turn ' .. r .. ' ' .. tostring(on)); s.adam_on[r] = on; return true end,
        step = function(r, c, d) log('adam.step ' .. r .. ' ' .. c .. ' ' .. d); return true end,
        off = function() log('adam.off') end}
    local pm = PageModel.new({model = {options = function(fit) return OPTIONS[fit] or {} end}, options = options,
        colour = colour, lily_colour = lily_colour, comrade_colours = {adam = adam_colour}, shape = {off = function() log('shape.off') end},
        presets = {list = function() return list or {{n = 1, fit = 'x'}} end,
            wear = function(n) log('presets.wear ' .. n); if s.wear_fails then return false, 'gone' end return true end, delete = function(n) log('presets.delete ' .. n) end,
            overwrite = function(n) log('presets.overwrite ' .. n); return true end,
            rename = function(n, name) log('presets.rename ' .. n .. ' ' .. name); return true end,
            worn = function() return s.preset_worn end},
        thumbs = {clear = function() log('thumbs.clear'); return not s.clear_fails, 'busy now' end,
            running = function() return s.running end},
        dress = {off = function()
            log('dress.off')
            if s.dress_raises then error('no EVE') end
            return true
        end, choices = function() return s.worn end},
        words = function() return T.en end, studio = {show = function(c) s.shows[#s.shows + 1] = c; return true end,
            comrade = function(kind, fit)
                if kind == 'lily' then s.lilies = s.lilies or {}; s.lilies[#s.lilies + 1] = fit
                else s.comrades = s.comrades or {}; s.comrades[#s.comrades + 1] = kind .. ' ' .. fit end
            end,
            stock_tints = function() return s.tints end, colour_roles = function() return s.reach end},
        tell = function(key) s.tells[#s.tells + 1] = key end, cam = cam,
        log = function(m) s.calls[#s.calls + 1] = 'log ' .. m end})
    s.options = options
    return pm, s
end
local function rows_of(pm)
    local out = {}
    for _, c in ipairs(pm.categories({})) do
        for _, sec in ipairs(c.sections) do for _, r in ipairs(sec.rows) do out[#out + 1] = r end end
    end
    return out
end
local function ids(pm)
    local out = {}
    for i, r in ipairs(rows_of(pm)) do out[i] = r.id end
    return out
end
local function owner(pm, id)
    for _, r in ipairs(rows_of(pm)) do
        if r.id == id then
            local m = pm.owner(r)
            m.point({}, r)
            assert(m.current({}) == r, id .. ' pointed')
            return m
        end
    end
    error('no row ' .. id)
end
local function change(pm, id, dir) return owner(pm, id).change({}, nil, dir) end
local function pick(pm, id) return owner(pm, id).select({}, 0, nil) end
local function count(list, x)
    local n = 0
    for _, v in ipairs(list) do if v == x then n = n + 1 end end
    return n
end
-- The name page's places as one string.
local function name_of(pm)
    local out = {}
    for i = 1, PageModel.PLACES do
        for _, r in ipairs(rows_of(pm)) do if r.id == 'c' .. i then out[i] = r.char end end
    end
    return table.concat(out)
end

-- A page model over the real closet/ui/model.lua: head pieces of each head slot (hairs, ponytails and an earring
-- among them), a hand outfit with a Chest piece; worn: the face f1. s.steps, s.shows count the shape and studio calls.
local function region_make()
    local function head(slot, name)
        return {Outfit = name, Pack = 'Pk', Origin = 'custom', Slot = slot, Mesh = '/Game/H.H', Whole = true,
            Pieces = {{Slot = slot, Name = name}}}
    end
    Fits.BY_ID = {top = {Outfit = 'Top', Pack = 'Pk', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/T.T',
        Pieces = {{Slot = 'Chest', Name = 'Top'}}}}
    Fits.PACKS = {}
    for _, slot in ipairs({'Face', 'Hair', 'Ponytail', 'PonytailShort', 'Eyes', 'EarringL', 'Glasses', 'Headwear',
        'Mask'}) do
        for i = 1, 2 do Fits.PACKS[slot .. i] = head(slot, slot .. ' ' .. i) end
    end
    local s = {steps = 0, shows = 0, worn = {{fit = 'Face1', slots = {'Face'}}}}
    local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
    local pm = PageModel.new({model = model, words = function() return T.en end,
        shape = {rows = function() return {'Breasts', 'Hips'} end, get = function() return 30 end,
            step = function() s.steps = s.steps + 1; return true end},
        dress = {choices = function() return s.worn end},
        studio = {show = function() s.shows = s.shows + 1; return true end},
        presets = {list = function() return {} end}})
    return pm, s, model
end
local HAIRS = {Hair = true, Ponytail = true, PonytailShort = true}
-- A page model over the real model with Peak Form's body, Battle Queen's parts (two capes) and a hand outfit's top
-- (family eve); worn: the Peak Form body and the static cape. f(pm) runs with them, the fits put back after.
local function with_parts(f)
    local by_id, packs = Fits.BY_ID, Fits.PACKS
    local function suit(name, closet)
        local fit = {Outfit = name, Pack = 'Pk', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/' .. name,
            Whole = true}
        for k, v in pairs(closet) do fit[k] = v end
        return fit
    end
    Fits.BY_ID = {top = suit('Top', {Pieces = {{Slot = 'Chest', Name = 'Top'}}})}
    Fits.PACKS = {
        pf = suit('Peak Form', {Body = 'peakform', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}}, Pieces = {}}),
        bq = suit('Battle Queen', {Body = 'peakform', Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'BQ top'},
            {Slot = 'Cape', Key = 'cloth', Name = 'Cape (cloth)'},
            {Slot = 'Cape', Key = 'static', Name = 'Cape (static)'}}})}
    local worn = {{fit = 'pf', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Cape.static'}}}
    local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
    local pm = PageModel.new({model = model, words = function() return T.en end,
        dress = {choices = function() return worn end}, studio = {show = function() return true end},
        presets = {list = function() return {} end}})
    local good, why = pcall(f, pm, worn, model)
    Fits.BY_ID, Fits.PACKS = by_id, packs
    ok(good, why)
end
local function ids_of(rows) local out = {} for i, r in ipairs(rows) do out[i] = r.id end return out end
local function row_of(rows, id)
    for _, r in ipairs(rows) do if r.id == id then return r end end
    return nil
end

return run('page_model', {
    -- Review of OL7d: a curated fit not known yet is not listed until the model's warm checks it
    -- (closet/ui/model.lua's m.warm, m.rev). A base body's parts counted before the warm are counted again after it.
    a_count_read_before_the_curated_warm_is_read_again_after_it = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID = {}
        Fits.PACKS = {
            pf = {Outfit = 'Peak Form', Pack = 'Pk', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/P',
                Whole = true, Body = 'peakform', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}},
                Pieces = {}},
            bq = {Outfit = 'Battle Queen', Pack = 'Bq', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/B',
                Whole = true, Body = 'peakform', Role = 'parts', Curated = true,
                Pieces = {{Slot = 'Chest', Name = 'BQ top'}}}}
        local good, why = pcall(function()
            local known, done = {}, false
            local model = Model.new({slots = Slots, fits = Fits, known = function(id) return known[id] end,
                installed = function(id) known[id] = true; return true end,
                preload = function() return function() return done end end})
            local worn = {{fit = 'pf', slots = {'BaseBody'}}}
            local pm = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return worn end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            eq(row_of(pm.region_rows('base'), 'BaseBody:pf'), nil, 'before the warm: no part over it, not listed')
            eq(model.warm(), true, 'asked') done = true
            eq(model.warm(), true, 'loaded') eq(model.warm(), false, 'checked')
            local pf = row_of(pm.region_rows('base'), 'BaseBody:pf')
            ok(pf, 'after the warm: its curated part counted')
            eq(pf.text, T.en.closet.equip.part:format('Peak Form', 1))
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- A row per piece: its id and slot are the tile's word (Slot.Key for a keyed piece); worn only on the worn piece.
    region_rows_use_the_tile_word = function()
        with_parts(function(pm)
            local rows = pm.region_rows('torso')
            local cloth, static = row_of(rows, 'Cape.cloth:bq'), row_of(rows, 'Cape.static:bq')
            ok(cloth and static, 'both capes listed')
            eq(cloth.slot, 'Cape.cloth') eq(static.slot, 'Cape.static') eq(cloth.text, 'Cape (cloth) · Battle Queen')
            eq(static.worn, true, 'the worn cape') eq(cloth.worn, nil, 'the other cape is not worn')
            eq(row_of(rows, 'none:Cape').worn, nil, 'a cape is worn')
        end)
    end,
    -- A piece of another family than the base body's is listed, cannot be worn (no slot: no pick wears it) and its
    -- line says the body it needs.
    -- region_rows(id, sub): only the slots of that subcategory (Slots.sub). Body's Skin lists one row to the Shape
    -- page (its Skin category) while the base body has skin controls, its Shape the Shape row (Ruling 2).
    region_rows_filter_by_sub = function()
        with_parts(function(pm)
            local clothing = pm.region_rows('torso', 'clothing')
            ok(row_of(clothing, 'Chest:bq') and row_of(clothing, 'Cape.cloth:bq'), 'the clothing pieces')
            for _, r in ipairs(clothing) do
                eq(Slots.sub((r.slot or r.id):match('^(%w+)')), 'clothing', r.id)
            end
            same(ids_of(pm.region_rows('torso', 'piercings')), {},
                'a sub with no piece: no row (game check of 6d682fc76: a None alone is not listed)')
            eq(#pm.region_rows('torso'), #clothing, 'no sub: the slots with a piece, as clothing')
            ok(row_of(pm.region_rows('base'), 'BaseBody:pf'), 'the base body under Base Body')
            eq(row_of(pm.region_rows('base'), 'shape'), nil, 'the Shape row under Body only')
        end)
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID = {}
        Fits.PACKS = {pf = {Outfit = 'Peak Form', Pack = 'FitBase', Origin = 'custom', Slot = 'FullOutfit',
            Mesh = '/Game/PF', Whole = true, Body = 'peakform', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}},
            Pieces = {}, Variants = {{}}, Controls = {
                ScalarControls = {{DisplayName = 'Skin Oil', ParamName = 'Oil', MaterialIndex = 0, Value = 0,
                    Min = 0, Max = 1}},
                ShapeKeys = {{DisplayName = 'Breast Size', ShapeKeyName = 'FB_Breast', Min = -2, Max = 0, Step = 0.5,
                    Value = 0}}}}}
        local good, why = pcall(function()
            local worn = {{fit = 'pf', slots = {'BaseBody'}}}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, words = function() return T.en end,
                shape = {rows = function() return {} end},
                dress = {choices = function() return worn end, plan = function() return {body = {fit = 'pf'}} end},
                presets = {list = function() return {} end}})
            local skin = pm.region_rows('body', 'skin')
            local r = row_of(skin, 'skin')
            ok(r, 'the Skin row') eq(r.action, 'shape') eq(r.text, T.en.closet.subs.skin)
            same(ids_of(pm.region_rows('body', 'shape')), {'shape'}, 'Shape: the Shape row')
            same(pm.subs('body'), {'skin', 'shape'})
            -- The base body is Fits.base_body's (revised Ruling 6): Peak Form worn as a part with no BaseBody is none.
            worn = {{fit = 'pf', slots = {'NippleL'}}}
            eq(row_of(pm.region_rows('body', 'skin'), 'skin'), nil, 'no base body: no Skin row')
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- Schizo 7 Dec 2026 (region grid): Base Body is one flat list, No base body first, then each body as
    -- '<Outfit> · N parts', most parts first, the fewest at the bottom, then by name. No family rows. A body with
    -- nothing of another outfit to mix is not listed (Schizo 6 Dec 2026). On a Base body only sidecar parts fit: a
    -- loose outfit (no Role) is not listed (Schizo 7 Dec 2026: "only it's available parts become available").
    base_body_is_one_flat_list_most_parts_first = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        local function suit(name, pack, closet)
            local fit = {Outfit = name, Pack = pack, Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/' .. name,
                Whole = true, Image = '/Game/I/' .. name}
            for k, v in pairs(closet) do fit[k] = v end
            return fit
        end
        local SKIN = {[0] = {'TorsoUpper'}}
        Fits.BY_ID = {top = suit('Top', 'Pk', {Pieces = {{Slot = 'Chest', Name = 'Top'}}})}
        Fits.PACKS = {
            ep = suit('Eve Top', 'Ep', {Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'Eve top'}}}),
            e1 = suit('Zed body', 'Zp', {Role = 'body', Base = true, Skin = SKIN, Pieces = {}}),
            e2 = suit('Ann body', 'Ap', {Role = 'body', Base = true, Skin = SKIN, Pieces = {}}),
            pf2 = suit('Skin Suit', 'FitBase', {Body = 'peakform', Role = 'body', Base = true, Skin = SKIN, Pieces = {}}),
            pf = suit('Peak Form', 'FitBase', {Body = 'peakform', Role = 'body', Base = true, Skin = SKIN, Pieces = {}}),
            -- Schizo 7 Dec 2026: an outfit with its own skin and no sidecar is no base body (TONS of them were listed).
            tifa = suit('Purple Dress', 'Tf', {Role = 'body', Skin = SKIN}), -- A pack's own Role body sidecar, no Base.
            bq = suit('Battle Queen', 'StageFighter', {Body = 'peakform', Role = 'parts', Pieces = {
                {Slot = 'Chest', Name = 'BQ top'}, {Slot = 'Cape', Key = 'cloth', Name = 'Cape (cloth)'}}}),
            h1 = suit('Horsen nude', 'Horsen', {Body = 'horsen', Role = 'body', Base = true, Primary = true, Skin = SKIN,
                Pieces = {{Slot = 'Shoes', Name = 'Heels'}}}),
            h0 = suit('Ayane', 'Ayane', {Body = 'horsen', Role = 'body', Base = true, Skin = SKIN, Hide = {1},
                Pieces = {{Slot = 'Cape', Name = 'Skirt', OnlyOn = {'h0'}}}}),
            hm = suit('Mitts', 'Mitts', {Body = 'horsen', Role = 'parts',
                Pieces = {{Slot = 'Gloves', Name = 'Mitts', OnlyOn = {'h0'}}}})}
        local worn = {{fit = 'e1', slots = {'BaseBody'}}}
        local good, why = pcall(function()
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return worn end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            local rows = pm.region_rows('base')
            same(ids_of(rows), {'none:BaseBody', 'BaseBody:h0', 'BaseBody:pf', 'BaseBody:pf2', 'BaseBody:e2',
                'BaseBody:e1'}, 'two parts each by name, then one each by name; Horsen nude has nothing to mix')
            for _, r in ipairs(rows) do ok(not r.id:find('^family:'), 'no family row: ' .. r.id) end
            eq(rows[1].text, T.en.closet.equip.no_base) eq(rows[1].slot, 'BaseBody') eq(rows[1].worn, nil)
            local e1, h0, pf = row_of(rows, 'BaseBody:e1'), row_of(rows, 'BaseBody:h0'), row_of(rows, 'BaseBody:pf')
            eq(e1.other, nil) eq(e1.worn, true) eq(e1.family, 'eve') eq(e1.slot, 'BaseBody') eq(e1.fit, 'e1')
            eq(e1.text, T.en.closet.equip.part:format('Zed body', 1), 'the loose Top is no part of a Base body')
            eq(h0.other, true) eq(h0.family, 'horsen') eq(h0.worn, nil)
            eq(h0.text, T.en.closet.equip.parts:format('Ayane', 2), 'its skirt and the mitts')
            eq(pf.text, T.en.closet.equip.parts:format('Peak Form', 2)) eq(pf.icon, '/Game/I/Peak Form')
            ok(row_of(pm.region_rows('torso'), 'Chest:ep'), 'a sidecar part on a Base body')
            eq(row_of(pm.region_rows('torso'), 'Chest:top'), nil, 'a loose outfit on a Base body: not listed')
            eq(pf.line, T.en.closet.slots.BaseBody .. ': Peak Form')
            worn = {{fit = 'h0', slots = {'BaseBody'}}}
            rows = pm.region_rows('base')
            same(ids_of(rows), {'none:BaseBody', 'BaseBody:h0', 'BaseBody:pf', 'BaseBody:pf2', 'BaseBody:e2',
                'BaseBody:e1'}, 'Horsen worn: the same order')
            eq(row_of(rows, 'BaseBody:h0').other, nil) eq(row_of(rows, 'BaseBody:h0').worn, true)
            eq(row_of(rows, 'BaseBody:e1').other, true)
            eq(row_of(rows, 'none:BaseBody').worn, nil)
            worn = {{fit = 'tifa', slots = {'BaseBody'}}}
            ok(row_of(pm.region_rows('base'), 'BaseBody:tifa'), 'a skin outfit worn as the base body is listed')
            ok(row_of(pm.region_rows('torso'), 'Chest:top'), 'no Base body: a loose outfit is listed')
            worn = {{fit = 'h0', slots = {'BaseBody'}}}
            -- Schizo 5 Dec 2026: a list shows only the pieces for her body (no base body: EVE's own). The Horsen heels
            -- and Ayane's skirt are not listed, so Legs is gone; Head is the Head tile's page.
            worn = {{fit = 'top'}}
            same(pm.regions(), {'base', 'torso'}, 'no Legs: its heels are for Horsen')
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- Game check of 9 Dec 2026: on Ayane's base body nearly every torso piece looked broken; 21 of its 22 were Shift
    -- Up's own suit meshes (/Game/Art/Character/PC/) listed through CNS packs. Those suits carry only the skin they
    -- show, so over a Base body's whole skin they clip: on a Base body they are not listed, on her own body they are.
    stock_suit_parts_are_not_listed_on_a_base_body = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        local function suit(name, mesh, closet)
            local fit = {Outfit = name, Pack = 'P', Origin = 'custom', Slot = 'FullOutfit', Mesh = mesh, Whole = true}
            for k, v in pairs(closet) do fit[k] = v end
            return fit
        end
        Fits.BY_ID = {}
        Fits.PACKS = {
            ay = suit('Ayane', '/Game/OutfitMods/A/A.A', {Body = 'eve', Role = 'body', Base = true, Hide = {1},
                Skin = {[1] = {'TorsoUpper'}}, Pieces = {}}),
            bs = suit('Orca Techie', '/Game/Art/Character/PC/CH_P_EVE_15/CH_P_EVE_15_V02.CH_P_EVE_15_V02',
                {Body = 'eve', Role = 'parts', Hide = {0}, Pieces = {{Slot = 'Chest', Name = 'Upper'}}}),
            mp = suit('Cammy', '/Game/OutfitMods/C/C.C', {Body = 'eve', Role = 'parts', Hide = {0},
                Pieces = {{Slot = 'Chest', Name = 'Top'}}})}
        -- Shift Up's DLC suits and CNSRepacked copies of stock suits are stock suit meshes too; a pack's own mesh under
        -- an Art/Character/PC folder (Minervha's, Moonling's CH_P_EVE_Lupa_01, real paths from ~mods) is not.
        local function part(name, mesh) return suit(name, mesh, {Body = 'eve', Role = 'parts', Hide = {0},
            Pieces = {{Slot = 'Chest', Name = 'Top'}}}) end
        Fits.PACKS.nier = part('BS_Nier_01', '/Game/DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/CH_P_EVE_Nier_01.CH_P_EVE_Nier_01')
        Fits.PACKS.nikke = part('BS_Nikke_02', '/Game/DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/CH_P_EVE_Nikke_02.CH_P_EVE_Nikke_02')
        Fits.PACKS.rp = part('Repacked _Black Kunoichi - skimpier',
            '/Game/CNSRepacked/99b196466608c7c1/Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16.CH_P_EVE_16')
        Fits.PACKS.rpdlc = part('Repacked Nikke',
            '/Game/CNSRepacked/10cd44424b348104/DLC_2/Art/Character/PC/CH_P_EVE_Nikke_06/CH_P_EVE_Nikke_06.CH_P_EVE_Nikke_06')
        Fits.PACKS.mi = part('Minervha Cammy', '/Game/Art/Character/PC/Minervha/Cammy/Minervha_Cammy.Minervha_Cammy')
        Fits.PACKS.lupa = part('Lupa', '/Game/Moonling/Art/Character/PC/CH_P_EVE_Lupa_01/CH_P_EVE_Lupa_01.CH_P_EVE_Lupa_01')
        -- A Base body that is itself a repacked suit mesh (shipped compat sidecar: Repacked Horsen, CH_P_EVE_09).
        Fits.PACKS.hr = suit('Repacked Horsen',
            '/Game/CNSRepacked/f2e1960b2ec3c99d/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09',
            {Body = 'eve', Role = 'body', Base = true, Hide = {1}, Skin = {[1] = {'TorsoUpper'}},
                Pieces = {{Slot = 'Chest', Name = 'Heels'}}})
        local worn = {{fit = 'ay', slots = {'BaseBody'}}}
        local good, why = pcall(function()
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return worn end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            ok(row_of(pm.region_rows('torso'), 'Chest:mp'), 'a pack part on a Base body')
            eq(row_of(pm.region_rows('torso'), 'Chest:bs'), nil, 'a stock suit part on a Base body: not listed')
            for _, id in ipairs({'nier', 'nikke', 'rp', 'rpdlc'}) do
                eq(row_of(pm.region_rows('torso'), 'Chest:' .. id), nil, id .. ': a stock suit part on a Base body')
            end
            ok(row_of(pm.region_rows('torso'), 'Chest:mi'), 'a pack mesh under /Game/Art/Character/PC/ on a Base body')
            ok(row_of(pm.region_rows('torso'), 'Chest:lupa'), 'a pack mesh in its own CH_P_EVE folder on a Base body')
            worn = {{fit = 'hr', slots = {'BaseBody'}}}
            ok(row_of(pm.region_rows('torso'), 'Chest:hr'), 'a Base body own piece, though its mesh is a repacked suit')
            eq(row_of(pm.region_rows('torso'), 'Chest:rp'), nil, 'another repacked suit part on it: not listed')
            worn = {{fit = 'mp', slots = {'Chest'}}}
            ok(row_of(pm.region_rows('torso'), 'Chest:bs'), 'no base body: the stock suit part is listed')
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- A subcategory with no piece (its slots' None rows only) is not offered, nor a region with nothing to wear: in
    -- Slots.MENUS order. A region with no subs has none.
    empty_subs_are_hidden = function()
        with_parts(function(pm)
            same(pm.subs('torso'), {'clothing'}, 'only the subs with a piece')
            same(pm.subs('head'), {}, 'no head piece')
            same(pm.subs('hips'), {}, 'a flat region')
            same(pm.subs('body'), {}, 'no skin control and no shape row')
            same(pm.regions(), {'base', 'torso'}, 'Base Body first')
        end)
    end,
    -- Schizo 5 Dec 2026: Head is a page of its own (its tile), never a region of the Body page (Mix and Match).
    head_is_no_body_page_region = function()
        with_parts(function(pm)
            Fits.PACKS.fbface = {Outfit = 'PF Head', Pack = 'Pk', Origin = 'custom', Slot = 'Face', Mesh = '/Game/F',
                Whole = true, Body = 'peakform', Role = 'head', Pieces = {{Slot = 'Face', Name = 'PF Head'}}}
            same(pm.subs('head'), {'face'}, 'the Head page has its face')
            same(pm.regions(), {'base', 'torso'}, 'no head region')
        end)
    end,
    -- The Peak Form Head's piercings are rows under Head > Piercings (Ruling 4), each by its word; a piece's own Sub
    -- wins over its slot's (Ruling 9).
    head_piercings_are_rows = function()
        with_parts(function(pm)
            Fits.PACKS.fbface = {Outfit = 'PF Head', Pack = 'Pk', Origin = 'custom', Slot = 'Face', Mesh = '/Game/F',
                Whole = true, Body = 'peakform', Role = 'head', Pieces = {{Slot = 'Face', Name = 'PF Head'},
                    {Slot = 'NosePiercing', Key = 'stud', Name = 'Stud'}, {Slot = 'BrowPiercing', Name = 'Brow'}}}
            local rows = pm.region_rows('head', 'piercings')
            local stud, brow = row_of(rows, 'NosePiercing.stud:fbface'), row_of(rows, 'BrowPiercing:fbface')
            ok(stud and brow, table.concat(ids_of(rows), ' '))
            eq(stud.slot, 'NosePiercing.stud') eq(stud.text, 'Stud') eq(brow.slot, 'BrowPiercing')
            ok(row_of(pm.region_rows('head', 'face'), 'Face:fbface'), 'the face under Face')
            Fits.PACKS.bq.Pieces[3].Sub = 'piercings'
            ok(row_of(pm.region_rows('torso', 'piercings'), 'Cape.static:bq'), 'its Sub')
            eq(row_of(pm.region_rows('torso', 'clothing'), 'Cape.static:bq'), nil, 'not under its slot sub')
            ok(row_of(pm.region_rows('torso', 'clothing'), 'Cape.cloth:bq'), 'the other cape stays')
            Fits.PACKS.bq.Pieces[3].Sub = 'face' -- No sub of Torso: its slot's sub.
            ok(row_of(pm.region_rows('torso', 'clothing'), 'Cape.static:bq'), 'a Sub of another region: Slots.sub')
        end)
    end,
    -- Peak Form worn whole is the base body (Ruling 6): its family's parts can be worn, eve's cannot.
    a_role_body_worn_whole_is_the_base_body = function()
        with_parts(function()
            Fits.PACKS.pf.Pieces = {}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local whole = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return {{fit = 'pf'}} end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            local rows = whole.region_rows('torso')
            ok(row_of(rows, 'Chest:bq'), 'its family piece') eq(row_of(rows, 'Chest:top'), nil, "EVE's piece: not listed")
        end)
    end,
    -- Game check of b4548f6d6: two rows from two packs were both named 'Pubic hair'. The detail line named the pack's
    -- folder (Top: StageFighter). Pieces of one name get their outfit's name; the line names the outfit.
    pieces_of_one_name_name_their_outfit = function()
        with_parts(function(pm)
            Fits.PACKS.bq2 = {Outfit = 'Ruby Set', Pack = 'RubyFolder', Origin = 'custom', Slot = 'FullOutfit',
                Mesh = '/Game/R', Whole = true, Body = 'peakform', Role = 'parts',
                Pieces = {{Slot = 'Chest', Name = 'BQ top'}}}
            local rows = pm.region_rows('torso')
            eq(row_of(rows, 'Chest:bq').text, 'BQ top · Battle Queen')
            eq(row_of(rows, 'Chest:bq2').text, 'BQ top · Ruby Set')
            eq(row_of(rows, 'Chest:bq2').line, T.en.closet.slots.Chest .. ': Ruby Set', 'the outfit, not its folder')
            eq(row_of(rows, 'Cape.cloth:bq').text, 'Cape (cloth) · Battle Queen', 'game check of 6d682fc76: every piece names its outfit')
        end)
    end,
    -- Game check of b4548f6d6: a body family with no name of ours showed its sidecar Body id (Haley_Bunny) and the
    -- line its folder (Body: FitBase). The family row names its main base body's outfit, the line the outfit.
    a_family_without_a_name_shows_its_outfit = function()
        with_parts(function(pm)
            Fits.PACKS.hb = {Outfit = 'Haley Bunny', Pack = 'Haley_Folder', Origin = 'custom', Slot = 'FullOutfit',
                Mesh = '/Game/H', Whole = true, Body = 'Haley_Bunny', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}},
                Pieces = {}}
            -- (A part of another outfit for it: a body with nothing to mix is not listed.)
            Fits.PACKS.hbp = {Outfit = 'Bunny Top', Pack = 'Bunny_Folder', Origin = 'custom', Slot = 'FullOutfit',
                Mesh = '/Game/HT', Whole = true, Body = 'Haley_Bunny', Role = 'parts',
                Pieces = {{Slot = 'Chest', Name = 'Bunny top'}}}
            local rows = pm.region_rows('base')
            local hb, pf = row_of(rows, 'BaseBody:hb'), row_of(rows, 'BaseBody:pf')
            eq(hb and hb.text, T.en.closet.equip.part:format('Haley Bunny', 1))
            eq(hb.line, T.en.closet.slots.BaseBody .. ': Haley Bunny')
            ok(pf.text:find('^' .. T.en.closet.families.peakform), 'a family of ours keeps its name: ' .. pf.text)
        end)
    end,
    -- Schizo 6 Dec 2026: nothing to mix. A base body is listed only when a part of another outfit (not itself) fits
    -- on it; No base body always is.
    a_body_with_nothing_to_mix_is_not_listed = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        local function fit(name, closet)
            local f = {Outfit = name, Pack = name, Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/' .. name,
                Whole = true}
            for k, v in pairs(closet) do f[k] = v end
            return f
        end
        Fits.BY_ID = {}
        local SKIN = {[0] = {'TorsoUpper'}}
        Fits.PACKS = {
            B1 = fit('Fam', {Body = 'fam', Role = 'body', Base = true, Skin = SKIN, Pieces = {}}),
            B2 = fit('Fam Two', {Body = 'fam', Role = 'body', Base = true, Skin = SKIN, Pieces = {{Slot = 'Gloves', Name = 'G2', OnlyOn = {'B2'}}}}),
            P = fit('Pk', {Body = 'fam', Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'P top', OnlyOn = {'B1'}}}}),
            L1 = fit('Lone', {Body = 'lone', Role = 'body', Base = true, Skin = SKIN, Pieces = {{Slot = 'Shoes', Name = 'L shoes'}}})}
        local worn = {}
        local good, why = pcall(function()
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return worn end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            same(ids_of(pm.region_rows('base')), {'none:BaseBody', 'BaseBody:B1'},
                'No base body always; B2: only its own pieces fit on it; Lone: nothing to mix')
            eq(row_of(pm.region_rows('base'), 'BaseBody:B1').text, T.en.closet.equip.part:format('Fam', 1),
                'its one part')
            worn = {{fit = 'B2', slots = {'BaseBody'}}}
            same(ids_of(pm.region_rows('base')), {'none:BaseBody', 'BaseBody:B1'}, 'B2 worn: still not listed')
            eq(row_of(pm.region_rows('base'), 'BaseBody:B1').worn, nil)
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- The region grid (Schizo 7 Dec 2026): the seven regions in Slots.MENUS order, Head not one; a region with
    -- nothing for her body is greyed (empty).
    grid_lists_seven_regions_and_greys_empty_ones = function()
        with_parts(function(pm)
            local grid, by = pm.grid(), {}
            local list = {}
            for i, g in ipairs(grid) do list[i] = g.id; by[g.id] = g.empty end
            same(list, {'base', 'torso', 'hips', 'intimate', 'arms', 'legs', 'body'})
            eq(by.base, false, 'Peak Form has parts to mix') eq(by.torso, false, 'BQ top and capes')
            eq(by.hips, true) eq(by.intimate, true) eq(by.arms, true) eq(by.legs, true)
            eq(by.body, true, 'no skin piece, no control, no shape row')
        end)
    end,
    -- Review of the region grid: with no part to mix over any body, Base Body stays open while a base body is worn
    -- (No base body takes it off); with none worn it is greyed.
    grid_base_body_open_while_one_is_worn = function()
        with_parts(function(pm, worn)
            Fits.PACKS = {pf = Fits.PACKS.pf}
            worn[2] = nil
            eq(pm.grid()[1].empty, false, 'Peak Form worn: No base body has a job')
            worn[1] = nil
            eq(pm.grid()[1].empty, true, 'nothing worn: nothing on Base Body')
        end)
    end,
    -- The any-fit test is cached per worn base body: a second grid reads no tiles; another base body reads again.
    grid_any_fit_is_cached_per_body = function()
        with_parts(function(pm, worn, model)
            local reads = 0
            local tiles, any = model.tiles, model.any
            model.tiles = function(...) reads = reads + 1; return tiles(...) end
            model.any = function(...) reads = reads + 1; return any(...) end
            pm.grid()
            local first = reads
            ok(first > 0, 'the first grid reads')
            pm.grid()
            eq(reads, first, 'same body: no new read')
            worn[1] = {fit = 'top', slots = {'Chest'}}
            local grid = pm.grid()
            ok(reads > first, 'another body reads again')
            eq(grid[2].empty, false, "EVE's top on torso")
        end)
    end,
    -- The worn pieces Dress.plan leaves off: a choice of another body counts its pieces, any other refusal one.
    hidden_counts_pieces_left_off_by_the_plan = function()
        local plan = {unmatched = {{fit = 'a', why = 'needs body horsen (base body eve)'},
            {fit = 'b', why = 'Chest needs body x (base body eve)'}}}
        local pm = PageModel.new({model = {}, words = function() return T.en end, presets = {list = function() return {} end},
            dress = {choices = function() return {{fit = 'a', slots = {'Chest', 'Gloves'}}, {fit = 'b', slots = {'Chest'}}} end,
                plan = function() return plan end}})
        eq(pm.hidden(), 3)
        plan = {}
        eq(pm.hidden(), 0, 'nothing left off')
        -- A choice of another body with no slots listed (a whole outfit) is one piece.
        local choices = {{fit = 'w'}}
        pm = PageModel.new({model = {}, words = function() return T.en end, presets = {list = function() return {} end},
            dress = {choices = function() return choices end,
                plan = function() return {unmatched = {{fit = 'w', why = 'needs body horsen (base body eve)'}}} end}})
        eq(pm.hidden(), 1, 'slotless: one')
    end,
    -- Review of the region grid: the page reads pm.grid() every tick; with nothing changed it is the same table (no
    -- allocation), another base body a new one.
    grid_is_the_same_table_while_nothing_changes = function()
        with_parts(function(pm, worn)
            local first = pm.grid()
            ok(rawequal(pm.grid(), first), 'no change: the same table')
            worn[1] = {fit = 'top', slots = {'Chest'}}
            ok(not rawequal(pm.grid(), first), 'another base body: a new list')
        end)
    end,
    -- Review of b4548f6d6: after a body family switch an old family's piece stays in the choices, off her. Its row is
    -- not listed (Schizo 5 Dec 2026: only pieces for her body); the slot's None is marked worn.
    -- Game check of 6d682fc76: a slot with nothing for her body lists no row at all; with a piece for her body its
    -- None comes back. Piece rows name their outfit ('Top · Battle Queen').
    slot_rows_need_a_piece_for_her_body = function()
        with_parts(function(pm)
            local rows = pm.region_rows('torso')
            for _, r in ipairs(rows) do
                if r.none then
                    local any = false
                    for _, q in ipairs(rows) do if q.fit and (q.slot or ''):match('^[^.]+') == r.slot then any = true end end
                    ok(any, 'a None row only beside a piece of its slot: ' .. r.id)
                end
                if r.fit and r.outfit and r.outfit ~= r.text:sub(1, #r.outfit) and not r.action then
                    ok(r.text:find(r.outfit, 1, true), 'a piece names its outfit: ' .. r.text)
                end
            end
        end)
    end,
    a_piece_off_her_marks_its_none_not_its_row = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID = {}
        Fits.PACKS = {
            pf = {Outfit = 'Peak Form', Pack = 'Pk', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/P',
                Whole = true, Body = 'peakform', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}}, Pieces = {}},
            hz = {Outfit = 'Horsen', Pack = 'Hz', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/H',
                Whole = true, Body = 'horsen', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}}, Pieces = {}},
            bq = {Outfit = 'Battle Queen', Pack = 'Bq', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/B',
                Whole = true, Body = 'peakform', Role = 'parts', Pieces = {{Slot = 'Chest', Name = 'BQ top'}}}}
        local good, why = pcall(function()
            local worn = {{fit = 'hz', slots = {'BaseBody'}}, {fit = 'bq', slots = {'Chest'}}}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, words = function() return T.en end,
                dress = {choices = function() return worn end}, studio = {show = function() return true end},
                presets = {list = function() return {} end}})
            local rows = pm.region_rows('torso')
            local bq, none = row_of(rows, 'Chest:bq'), row_of(rows, 'none:Chest')
            eq(bq, nil, 'off her: not listed on Horsen')
            eq(none.worn, true, 'the None row is: it takes the choice off (review of the empty-slot rule)')
            worn[1] = {fit = 'pf', slots = {'BaseBody'}}
            rows = pm.region_rows('torso')
            eq(row_of(rows, 'Chest:bq').worn, true, 'on her body: Equipped') eq(row_of(rows, 'none:Chest').worn, nil)
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- Schizo 5 Dec 2026: on a base body every list shows only the pieces for that body; pieces made for another
    -- body (once 'Needs body: X' rows at the end) are not listed, Base Body's SkinSuit slot included. A sub or region
    -- left with None rows alone is not offered.
    pieces_for_another_body_are_not_listed = function()
        with_parts(function(pm)
            Fits.BY_ID.aaa = {Outfit = 'AAA', Pack = 'Aa', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/A.A',
                Pieces = {{Slot = 'Chest', Name = 'AAA'}}}
            Fits.PACKS.cat = {Outfit = 'Latex Catsuit', Pack = 'Cat', Origin = 'custom', Slot = 'FullOutfit',
                Mesh = '/Game/C', Whole = true, Body = 'horsen', Role = 'parts', Pieces = {{Slot = 'SkinSuit', Name = 'Catsuit'},
                    {Slot = 'Shoes', Name = 'Boots'}}}
            Fits.PACKS.ss = {Outfit = 'Peak Suit', Pack = 'Pk', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/S',
                Whole = true, Body = 'peakform', Role = 'parts', Pieces = {{Slot = 'SkinSuit', Name = 'Peak suit'}}}
            Fits.REV = Fits.REV + 1 -- Changed in place (closet/fits.lua's Fits.REV): the model's tiles are kept until then.
            ok(row_of(pm.region_rows('body', 'skin'), 'SkinSuit:ss'), 'a Peak Form skin suit: listed under Body > Skin')
            eq(row_of(pm.region_rows('base'), 'SkinSuit:ss'), nil, 'and not under Base Body')
            Fits.PACKS.ss = nil -- (its None row would stay: the check below is of a body with no skin suit)
            Fits.REV = Fits.REV + 1
            local rows = pm.region_rows('torso')
            ok(row_of(rows, 'Chest:bq') and row_of(rows, 'Cape.cloth:bq'), "Peak Form's pieces")
            eq(row_of(rows, 'Chest:top'), nil, "EVE's Top: not listed") eq(row_of(rows, 'Chest:aaa'), nil, 'nor AAA')
            for _, r in ipairs(rows) do eq(r.unavailable, nil, r.id) ok(r.none or r.slot, r.id .. ' can be worn') end
            eq(row_of(pm.region_rows('body', 'skin'), 'SkinSuit:cat'), nil, "the Horsen catsuit: not on Body > Skin's SkinSuit")
            eq(row_of(pm.region_rows('base'), 'SkinSuit:cat'), nil, 'nor on Base Body')
            eq(row_of(pm.region_rows('body', 'skin'), 'none:SkinSuit'), nil, 'nor its None: nothing for her body (game check of 6d682fc76)')
            same(pm.regions(), {'base', 'torso'}, 'Legs (the Horsen boots alone) is not offered')
        end)
    end,
    region_rows_lists_its_slots = function()
        local pm, _, model = region_make()
        local rows = pm.region_rows('head')
        local want, starts = {}, {}
        for _, slot in ipairs(Slots.in_menu('head')) do
            -- Game check of 6d682fc76: a slot with no piece lists no row, its None neither.
            if not HAIRS[slot] and #model.tiles(slot) > 1 then want[#want + 1] = 'none:' .. slot end
        end
        local at = {}
        for i, r in ipairs(rows) do
            ok(not r.header, 'no header row: SB draws it as a blank selected row')
            if r.none then starts[#starts + 1] = r.id; at[#at + 1] = i end
        end
        same(starts, want, 'Slots.in_menu order without hair, each slot opened by its None row')
        same(starts, {'none:Face', 'none:Eyes', 'none:EarringL', 'none:Glasses', 'none:Headwear',
            'none:Mask'}, 'the earring with the glasses (closet menu game test 2026-12-20)')
        for k, i in ipairs(at) do
            local n = rows[i]
            local name = T.en.closet.slots[n.slot]
            eq(n.text, name .. ': None') eq(n.line, T.en.closet.tabs.head)
            local tiles = model.tiles(n.slot)
            for j, tile in ipairs(tiles) do
                local r = rows[i + j - 1]
                eq(r.slot, n.slot)
                if not tile.none then eq(r.fit, tile.fit) eq(r.text, tile.name) eq(r.line, name .. ': Pk') end
            end
            eq(at[k + 1] or #rows + 1, i + #tiles, 'the next slot after the tiles')
        end
        eq(rows[2].worn, true, 'the worn face') eq(rows[1].worn, nil, 'None is not worn')
        local body = pm.region_rows('body')
        for _, r in ipairs(body) do
            ok(r.none or r.fit or r.id == 'shape', 'only slot rows and the Shape page row: ' .. r.id)
            ok(not r.id:find('^morph:'), 'no shape slider row')
        end
        eq(body[#body].id, 'shape') eq(body[#body].action, 'shape')
        Fits.BY_ID, Fits.PACKS = {}, nil
    end,
    -- Game check of 3e0f0c0e4: EVE's own eyes (a stock fit, no pack) read 'Eyes: ' in the detail panel. A stock
    -- piece's line names Stock; an empty pack name never shows.
    a_row_line_never_ends_blank = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        local pm = region_make()
        Fits.PACKS['SB.Eyes_Own'] = {Outfit = 'Eyes_Own', Pack = '', Origin = 'original', Slot = 'Eyes', Mesh = '',
            Whole = true, Pieces = {{Slot = 'Eyes', Name = 'Eyes_Own'}}}
        Fits.PACKS.blank = {Outfit = 'Lenses', Pack = '', Origin = 'custom', Slot = 'Eyes', Mesh = '/Game/E.E',
            Whole = true, Pieces = {{Slot = 'Eyes', Name = 'Lenses'}}}
        Fits.REV = Fits.REV + 1
        local rows = pm.region_rows('head', 'eyes')
        local eyes = T.en.closet.slots.Eyes
        eq(row_of(rows, 'Eyes:SB.Eyes_Own').line, eyes .. ': ' .. T.en.closet.equip.sorts.stock)
        eq(row_of(rows, 'Eyes:SB.Eyes_Own').text, "EVE's eyes", "game check of 2fb4381b6: not 'Eyes_Own'")
        eq(row_of(rows, 'Eyes:blank').line, eyes .. ': ' .. T.en.closet.tabs.head)
        eq(row_of(rows, 'Eyes:Eyes1').line, eyes .. ': Pk', 'a pack piece: its pack')
        Fits.BY_ID, Fits.PACKS = by_id, packs
    end,
    no_region_has_hair = function()
        local pm = region_make()
        for _, m in ipairs(Slots.MENUS) do
            local id = m.id
            for _, r in ipairs(pm.region_rows(id)) do
                ok(not HAIRS[r.slot or ''], id .. ': ' .. r.id)
                ok(r.text ~= T.en.closet.slots.Hair and r.text ~= T.en.closet.slots.Ponytail, id .. ': ' .. r.id)
                ok(not (r.header and (r.id == 'slot:Hair' or r.id == 'slot:Ponytail' or r.id == 'slot:PonytailShort')),
                    r.id)
            end
        end
        Fits.BY_ID, Fits.PACKS = {}, nil
    end,
    open_shape_has_one_slider_per_shape_row = function()
        local pm, s = region_make()
        pm.open_shape()
        local rows = rows_of(pm)
        eq(#rows, 2) eq(rows[1].kind, 'slider') eq(rows[1].text, 'Breasts') eq(rows[1].shown, '30%')
        eq(rows[1].min, 0) eq(rows[1].max, 100)
        eq(rows[1].jump_step, 10, "a slider carries its step (Shape.STEP): a click or drag jumps to its place")
        eq(change(pm, 'morph:Breasts', 1), 'set')
        eq(s.steps, 1) eq(s.shows, 1, 'the worn look on the studio')
        eq(pm.categories({})[1].label, T.en.closet.options.shape)
        Fits.BY_ID, Fits.PACKS = {}, nil
    end,
    -- The Body page of a base body (Peak Form): a Skin category with its skin controls (colours, numbers, finishes)
    -- and a Shape category with its ShapeKeys (the options layer's rows, the pack's range), then closet/shape.lua's
    -- rows. Labels are the pack's DisplayName. The Body region lists the Shape row while the base body has controls.
    the_shape_page_lists_skin_and_shape_keys_of_the_base_body = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID = {}
        Fits.PACKS = {pf = {Outfit = 'Peak Form', Pack = 'FitBase', Origin = 'custom', Slot = 'FullOutfit',
            Mesh = '/Game/PF', Whole = true, Body = 'peakform', Role = 'body', Base = true, Skin = {[0] = {'TorsoUpper'}},
            Pieces = {}, Variants = {{}}, Controls = {
                VectorControls = {{DisplayName = 'Skin Tan', ParamName = 'Tan', MaterialIndex = 0,
                    Value = {0.5, 0.5, 0.5, 1}}},
                ScalarControls = {{DisplayName = 'Skin Oil', ParamName = 'Oil', MaterialIndex = 0, Value = 0,
                    Min = 0, Max = 1}},
                TextureOptions = {{DisplayName = 'Nipple Colour', ParamName = 'Nip', MaterialIndex = 0,
                    OptionNames = {'Pink', 'Brown'}, Textures = {'/Game/A.A', '/Game/B.B'}, Value = 0}},
                ShapeKeys = {{DisplayName = 'Breast Size', ShapeKeyName = 'FB_Breast', Min = -2, Max = 0, Step = 0.5,
                    Value = 0}}}}}
        local good, why = pcall(function()
            local worn, steps, shows, morphs = {{fit = 'pf', slots = {'BaseBody'}}}, {}, 0, {}
            local options = {variant = function() return 1 end,
                get = function(_, _, key) return key == 'colour:1' and {R = 0.5, G = 0.5, B = 0.5, A = 1} or 0 end,
                range = function(_, key) if key == 'shape:1' then return -2, 0, 0.5 end return 0, 1, 0.05 end,
                choice = function() return 'pack' end,
                step = function(_, _, key, dir) steps[#steps + 1] = key .. ' ' .. dir; return true end}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, options = options, words = function() return T.en end,
                shape = {rows = function() return morphs end, get = function() return 0 end,
                    step = function() return true end},
                dress = {choices = function() return worn end, plan = function() return {body = {fit = 'pf'}} end},
                studio = {show = function() shows = shows + 1; return true end},
                presets = {list = function() return {} end}})
            ok(row_of(pm.region_rows('body'), 'shape'), 'the Shape row with no closet/shape.lua row')
            morphs = {'Hips'}
            pm.open_shape()
            local cats = pm.categories({})
            eq(#cats, 2, 'Skin and Shape')
            eq(cats[1].label, T.en.closet.subs.skin) eq(cats[2].label, T.en.closet.options.shape)
            local function texts(c)
                local out = {}
                for _, r in ipairs(c.sections[1].rows) do out[#out + 1] = r.text end
                return out
            end
            same(texts(cats[1]), {'Nipple Colour', 'Skin Tan', 'Skin Oil'}, 'skin controls by DisplayName')
            same(texts(cats[2]), {'Breast Size', 'Hips'}, 'the shape keys, then the shape rows')
            local breast = row_of(cats[2].sections[1].rows, 'shape:1')
            eq(breast.kind, 'slider') eq(breast.min, -2) eq(breast.max, 0) eq(breast.jump_step, 0.5)
            eq(change(pm, 'shape:1', -1), 'set')
            same(steps, {'shape:1 -1'}, 'written through the options layer') eq(shows, 1, 'the look on the studio')
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- Game check of 6b182313e: a base body whose options are its header and variant only (CNS_Apron_A) opened an
    -- empty Shape page. can_shape answers only for a row the page draws; the Body region lists no Shape row then.
    can_shape_counts_only_the_rows_the_shape_page_draws = function()
        local by_id, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID = {}
        local bare = {Outfit = 'Apron', Pack = 'A', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/A',
            Whole = true, Body = 'apron', Role = 'body', Base = true, Pieces = {}, Variants = {{Name = 'One'}, {Name = 'Two'}},
            Controls = {}}
        Fits.PACKS = {bare = bare}
        local good, why = pcall(function()
            local morphs = {}
            local options = {variant = function() return 1 end, get = function() return 0 end,
                range = function() return 0, 1, 0.05 end, choice = function() return 'pack' end}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local pm = PageModel.new({model = model, options = options, words = function() return T.en end,
                shape = {rows = function() return morphs end, get = function() return 0 end},
                dress = {choices = function() return {{fit = 'bare', slots = {'BaseBody'}}} end,
                    plan = function() return {body = {fit = 'bare'}} end},
                studio = {show = function() return true end}, presets = {list = function() return {} end}})
            ok(#model.options('bare', nil, nil, {'BaseBody'}) > 0, 'its options: a header and a variant')
            eq(pm.can_shape(), false, 'nothing to shape')
            eq(row_of(pm.region_rows('body'), 'shape'), nil, 'no Shape row')
            morphs = {'Hips'}
            eq(pm.can_shape(), true, 'a closet/shape.lua row')
            morphs = {}
            bare.Controls = {ScalarControls = {{DisplayName = 'Oil', ParamName = 'Oil', MaterialIndex = 0, Value = 0}}}
            Fits.REV = Fits.REV + 1
            eq(pm.can_shape(), true, 'a skin control')
        end)
        Fits.BY_ID, Fits.PACKS = by_id, packs
        ok(good, why)
    end,
    -- Review of PR 65 (F9): the grid is read twice a tick. With a base body worn, no shape.lua row and no Body piece it
    -- ran model.options of the body at each read. The body's controls are kept until the catalogue changes.
    the_grid_reads_the_body_options_once_a_catalogue = function()
        local by_id, packs, rev = Fits.BY_ID, Fits.PACKS, Fits.REV
        Fits.BY_ID = {}
        local bare = {Outfit = 'Apron', Pack = 'A', Origin = 'custom', Slot = 'FullOutfit', Mesh = '/Game/A',
            Whole = true, Body = 'apron', Role = 'body', Base = true, Pieces = {}, Variants = {{Name = 'One'}, {Name = 'Two'}},
            Controls = {}}
        Fits.PACKS = {bare = bare}
        local good, why = pcall(function()
            local options = {variant = function() return 1 end, get = function() return 0 end,
                range = function() return 0, 1, 0.05 end, choice = function() return 'pack' end}
            local model = Model.new({slots = Slots, fits = Fits, installed = function() return true end})
            local n = 0
            local opts = model.options
            model.options = function(...) n = n + 1; return opts(...) end
            local pm = PageModel.new({model = model, options = options, words = function() return T.en end,
                shape = {rows = function() return {} end, get = function() return 0 end},
                dress = {choices = function() return {{fit = 'bare', slots = {'BaseBody'}}} end,
                    plan = function() return {body = {fit = 'bare'}} end},
                studio = {show = function() return true end}, presets = {list = function() return {} end}})
            pm.grid()
            n = 0
            for _ = 1, 100 do pm.grid() end
            eq(n, 0, 'no options read while nothing changed')
            bare.Controls = {ScalarControls = {{DisplayName = 'Oil', ParamName = 'Oil', MaterialIndex = 0, Value = 0}}}
            Fits.REV = Fits.REV + 1
            eq(pm.can_shape(), true, 'read again once the catalogue changed')
        end)
        Fits.BY_ID, Fits.PACKS, Fits.REV = by_id, packs, rev
        ok(good, why)
    end,
    -- Hair parts: the Parts section reads 'Parts' (closet.options.parts), its rows toggle each part.
    a_hair_parts_section_is_named_parts = function()
        OPTIONS.hp = {{header = 'HP'}, {section = 'Parts', toggles = {1}},
            {toggle = 1, name = 'Headphones', section = 'Parts', depth = 1}, {reset_fit = true}}
        local pm, s = make()
        pm.open_outfit('hp', {{fit = 'hp', slots = {'Hair'}}})
        local cat
        for _, c in ipairs(pm.categories({})) do if c.id == 'section:Parts' then cat = c end end
        OPTIONS.hp = nil
        ok(cat, 'a Parts section') eq(cat.label, T.en.closet.options.parts) eq(T.en.closet.options.parts, 'Parts')
        local r = cat.sections[1].rows[2]
        eq(r.id, 'toggle:1') eq(r.text, 'Headphones')
        pm.owner(r).change(nil, nil, 1)
        ok(table.concat(s.calls, ' '):find('options.set toggle:1 false', 1, true), 'the part hidden')
    end,
    -- Game check of 6baae99f: hair parts made from mesh slots read 'Part 2 (Material #26)' ('Part 3' with no slot
    -- name); a pack's own toggle keeps its name.
    hair_parts_from_mesh_slots_read_part_n = function()
        OPTIONS.hp = {{header = 'HP'}, {section = 'Parts', toggles = {0, 1, 2}},
            {toggle = 0, name = 'Accessories', section = 'Parts', depth = 1},
            {toggle = 1, name = 'Material #26', section = 'Parts', depth = 1, part = 2},
            {toggle = 2, name = '', section = 'Parts', depth = 1, part = 3}, {reset_fit = true}}
        local pm = make()
        pm.open_outfit('hp', {{fit = 'hp', slots = {'Hair'}}})
        local cat
        for _, c in ipairs(pm.categories({})) do if c.id == 'section:Parts' then cat = c end end
        OPTIONS.hp = nil
        local rows = cat.sections[1].rows
        eq(rows[2].text, 'Accessories') eq(rows[3].text, 'Part 2 (Material #26)') eq(rows[4].text, 'Part 3')
        local n = 0
        for lang in ('ar da de en es-MX es fi fr it ja ko nl no pl pt-BR pt ru sv th tr zh-Hans zh-Hant'):gmatch('%S+') do
            local t = dofile('mod/StellarBladeOnline/Scripts/ui/text/' .. lang .. '.lua')
            n = n + 1
            ok(t.closet.options.part:find('%d', 1, true), lang .. ' part')
            ok(t.closet.options.part_named:find('%d', 1, true) and t.closet.options.part_named:find('%s', 1, true),
                lang .. ' part_named')
        end
        eq(n, 22, 'every language file')
    end,
    global_colours_come_first = function()
        local pm = make()
        pm.open_outfit('x', {{fit = 'x'}})
        local cats = pm.categories({})
        eq(cats[1].id, 'global') eq(cats[1].label, T.en.closet.equip.global)
        eq(cats[2].id, 'outfit') eq(cats[2].label, 'X', 'the outfit\'s name over its variant row')
        eq(cats[3].id, 'section:Chest') eq(cats[3].label, T.en.closet.slots.Chest)
        eq(cats[#cats].id, 'reset_fit')
        for _, c in ipairs(cats) do ok(type(c.label) == 'string' and c.label ~= '', c.id .. ' has a label') end
        same({table.unpack(ids(pm), 1, 5)}, {'role:primary', 'role:secondary', 'role:accent', 'role:glow', 'variant'},
            'a role that is off: its On/Off row alone')
    end,
    -- Once the studio painted the look (studio.colour_roles) a body pack lists only the roles that reach a slot of it.
    roles_that_reach_no_slot_are_hidden = function()
        local pm, s = make()
        s.reach = {primary = true, accent = true}
        Fits.PACKS = Fits.PACKS or {}
        pm.open_outfit('x', {{fit = 'x'}})
        same({table.unpack(ids(pm), 1, 3)}, {'role:primary', 'role:accent', 'variant'})
    end,
    -- A role that is on shows its Red, Green and Blue sliders under its row; turned off they go. The role row is the
    -- same table (the online page keeps its cursor on it by identity).
    a_role_on_shows_its_sliders = function()
        local pm = make()
        pm.open_outfit('x', {{fit = 'x'}})
        local role = rows_of(pm)[1]
        eq(change(pm, 'role:primary', 1), 'set')
        same({table.unpack(ids(pm), 1, 5)}, {'role:primary', 'rgb:primary:r', 'rgb:primary:g', 'rgb:primary:b',
            'role:secondary'}, 'on: 4 rows')
        eq(rows_of(pm)[1], role, 'the role row kept')
        local r = rows_of(pm)[2]
        eq(r.kind, 'slider') eq(r.min, 0) eq(r.max, 255) eq(r.default, 0) eq(r.shown, '0')
        eq(r.jump_step, 255 / 20, 'a channel slider carries its step in 0-255 (Colour.STEP)')
        eq(change(pm, 'role:primary', 1), 'set')
        same({table.unpack(ids(pm), 1, 2)}, {'role:primary', 'role:secondary'}, 'off: 1 row')
        eq(rows_of(pm)[1], role)
    end,
    -- Map rank 3 (user39 02:37:40: one press of a section row turned Pubic Hair 1-4 on together): a section row flips
    -- between every toggle off and the pack's defaults. It never turns default-off alternates on in bulk. A piece's
    -- own row still takes any choice.
    a_section_row_flips_between_all_off_and_the_pack_defaults = function()
        local function piece(i, section) return {toggle = i, name = 'P' .. i, section = section, depth = 1} end
        OPTIONS.alt = {{header = 'Alt'}, {section = 'Chest', toggles = {1, 2}}, piece(1, 'Chest'), piece(2, 'Chest'),
            {section = 'Other', toggles = {38, 39, 40, 41}}, piece(38, 'Other'), piece(39, 'Other'),
            piece(40, 'Other'), piece(41, 'Other'), {reset_fit = true}}
        local pm, s = make()
        local pack = {[1] = true, [2] = false, [38] = false, [39] = false, [40] = false, [41] = false}
        local now = {}
        local function at(key) return tonumber(key:match('^toggle:(%d+)$')) end
        s.options.default = function(_, key) return pack[at(key)] end
        s.options.get = function(_, _, key)
            if now[at(key)] ~= nil then return now[at(key)] end
            return pack[at(key)]
        end
        s.options.set = function(_, _, key, v) now[at(key)] = v; return true end
        local function on(list)
            local out = {}
            for _, i in ipairs(list) do if s.options.get(nil, 1, 'toggle:' .. i) then out[#out + 1] = i end end
            return table.concat(out, ',')
        end
        pm.open_outfit('alt', {{fit = 'alt'}})
        local alts = {38, 39, 40, 41}
        for _ = 1, 3 do
            change(pm, 'section:Other', 1)
            eq(on(alts), '', 'default-off alternates never turned on by the section row')
        end
        eq(change(pm, 'toggle:39', 1), 'set') eq(on(alts), '39', 'a piece\'s own row turns one on')
        eq(change(pm, 'toggle:40', 1), 'set') eq(on(alts), '39,40', 'single rows allow any choice')
        eq(change(pm, 'section:Other', 1), 'set') eq(on(alts), '', 'some on: every one off')
        change(pm, 'section:Other', 1)
        eq(on(alts), '', 'all off: the pack defaults, all off here')
        eq(on({1, 2}), '1', 'Chest at its defaults')
        eq(change(pm, 'section:Chest', 1), 'set') eq(on({1, 2}), '', 'Chest: every toggle off')
        eq(change(pm, 'section:Chest', 1), 'set') eq(on({1, 2}), '1', 'Chest: back to the defaults, 2 stays off')
        change(pm, 'toggle:2', 1)
        eq(on({1, 2}), '1,2')
        change(pm, 'section:Chest', 1)
        eq(on({1, 2}), '', 'the pack defaults changed: every toggle off')
        change(pm, 'section:Chest', 1)
        eq(on({1, 2}), '1')
        OPTIONS.alt = nil
    end,
    -- Map rank 7: the page hands closet/ui/model.lua's options the slots the preview look wears of the fit (nil: the
    -- fit worn whole), so a fit worn as pieces lists no toggle rows.
    the_page_hands_options_the_worn_slots = function()
        local _, s = make()
        Fits.PACKS = Fits.PACKS or {} -- The region checks before this one leave it nil.
        local seen = {}
        local model_options = function(fit, _, _, slots) seen[#seen + 1] = slots or 'whole'; return OPTIONS[fit] or {} end
        local pm = PageModel.new({model = {options = model_options}, options = s.options, colour = {get = function()
            return false, {R = 0, G = 0, B = 0} end}, words = function() return T.en end,
            studio = {show = function() return true end}, presets = {list = function() return {} end}})
        pm.open_outfit('x', {{fit = 'x', slots = {'Gloves', 'Shoes'}}, {fit = 'h', slots = {'Hair'}}})
        pm.categories({})
        same(seen[#seen], {'Gloves', 'Shoes'}, 'the fit\'s slots in the look')
        pm.open_outfit('x', {{fit = 'x'}})
        pm.categories({})
        eq(seen[#seen], 'whole')
    end,
    a_change_saves_and_shows = function()
        local pm, s = make()
        pm.open_outfit('x', {{fit = 'x'}})
        eq(#s.shows, 1, 'the outfit shows at the open')
        eq(change(pm, 'role:primary', -1), 'set') eq(count(s.calls, 'colour.turn primary true'), 1)
        eq(change(pm, 'rgb:primary:r', 1), 'set')
        eq(count(s.calls, 'colour.step primary r 1'), 1) eq(#s.shows, 3)
        eq(change(pm, 'toggle:1', 1), 'set') eq(count(s.calls, 'options.set toggle:1 false'), 1)
        eq(pick(pm, 'reset_fit'), 'set') eq(count(s.calls, 'options.reset x'), 1)
        eq(#s.shows, 5, 'each change shows')
    end,
    an_unworn_outfit_shows_while_edited = function()
        local pm, s = make()
        local look = {{fit = 'y'}, {fit = 'h', slots = {'Hair'}}}
        s.on.glow = true
        pm.open_outfit('y', look)
        change(pm, 'rgb:glow:b', 1)
        eq(s.shows[1], look, 'the preview look, not the worn one')
    end,
    -- An SB suit (or an outfit with no options): Global colours only, the studio keeps SB's preview.
    global_colours_alone_without_an_outfit = function()
        local pm, s = make()
        s.on.accent = true
        pm.open_outfit(nil, nil)
        local cats = pm.categories({})
        eq(#cats, 1) eq(cats[1].id, 'global')
        same(ids(pm), {'no_tint'})
        eq(rows_of(pm)[1].text, T.en.closet.equip.no_tint)
        eq(#s.shows, 0, 'no show call')
        local said = 0
        for _, c in ipairs(s.calls) do if c:find('^log colour: no tint parameter on the stock outfit') then said = said + 1 end end
        eq(said, 1, 'the no-tint line logged')
    end,
    -- A stock suit whose studio material has a tint parameter (studio.stock_tints): Primary alone, no no-tint line.
    -- Every stock slot is FullOutfit, which takes Primary: Secondary, Accent and Glow reach no slot of it (Schizo,
    -- 1 Dec 2026: on Planet Diving Suit (7th) some sliders changed nothing), so they are hidden.
    global_colours_on_a_stock_suit_with_tint_params = function()
        local pm, s = make()
        s.tints, s.on.primary = 2, true
        pm.open_outfit(nil, nil)
        local got = ids(pm)
        eq(got[1], 'role:primary') eq(got[2], 'rgb:primary:r')
        for _, id in ipairs(got) do
            ok(id ~= 'no_tint', 'no no-tint row')
            ok(not id:find('secondary', 1, true) and not id:find('accent', 1, true) and not id:find('glow', 1, true),
                'only Primary reaches a stock slot: ' .. id)
        end
        change(pm, 'rgb:primary:r', 1)
        eq(#s.shows, 0, 'no show call: the studio keeps the stock look')
    end,
    -- A Lily outfit's page ('lily'): its preview goes on the studio's Lily (studio.lily), never studio.show (EVE).
    a_lily_outfit_page_previews_on_lily = function()
        local pm, s = make()
        s.lily_on.primary = true
        pm.open_outfit('y', {{fit = 'y'}}, 'lily')
        change(pm, 'rgb:primary:r', 1)
        eq(#s.shows, 0, 'never on EVE') same(s.lilies, {'y', 'y'}, 'on Lily at the open and the change')
    end,
    -- Lily's page writes Lily's own palette (studio.lua's Lily painter reads it), never EVE's.
    a_lily_page_writes_her_own_palette = function()
        local pm, s = make()
        s.lily_on.primary = true
        pm.open_outfit('y', {{fit = 'y'}}, 'lily')
        change(pm, 'rgb:primary:r', 1)
        change(pm, 'role:primary', 1)
        eq(count(s.calls, 'lily.step primary r 1'), 1, "Lily's palette stepped")
        eq(count(s.calls, 'lily.turn primary false'), 1, "Lily's role turned")
        for _, c in ipairs(s.calls) do ok(not c:find('^colour%.'), "EVE's palette untouched: " .. c) end
        s.tints, s.lily_on.primary = 1, true
        pm.open_outfit(nil, nil, 'lily')
        change(pm, 'rgb:primary:r', 1)
        eq(count(s.calls, 'lily.step primary r 1'), 2, "Lily's stock suit: her palette too")
    end,
    -- Adam's page ('adam', closet/equip/comrades.lua): his preview on his studio body, his own palette written; EVE's
    -- and Lily's untouched.
    an_adam_page_previews_on_adam_and_writes_his_palette = function()
        local pm, s = make()
        s.adam_on.primary = true
        pm.open_outfit('y', {{fit = 'y'}}, 'adam')
        change(pm, 'rgb:primary:r', 1)
        eq(#s.shows, 0, 'never on EVE') eq(s.lilies, nil, 'never on Lily')
        same(s.comrades, {'adam y', 'adam y'}, 'on Adam at the open and the change')
        eq(count(s.calls, 'adam.step primary r 1'), 1, "Adam's palette stepped")
        for _, c in ipairs(s.calls) do
            ok(not c:find('^colour%.') and not c:find('^lily%.'), "EVE's and Lily's palettes untouched: " .. c)
        end
    end,
    -- A comrade with no palette given (the Drone here): no colour row, so EVE's palette is never written for it.
    a_comrade_with_no_palette_gets_no_colour_rows = function()
        local pm, s = make()
        s.on.primary = true
        pm.open_outfit(nil, nil, 'drone')
        for _, id in ipairs(ids(pm)) do
            ok(not id:find('^role:') and not id:find('^rgb:'), 'no colour row: ' .. id)
        end
    end,
    hair_global_shows_only_mapped_roles = function()
        local Fits = require('closet.fits')
        Fits.PACKS = Fits.PACKS or {}
        Fits.PACKS.hair_x = {Slot = 'Hair', Controls = {VectorControls = {
            {DisplayName = 'Root Color', ParamName = 'RootColor'},
            {DisplayName = 'Tip Color', ParamName = 'TipColor'},
        }}}
        local pm = make()
        pm.open_outfit('hair_x', {{fit = 'hair_x', slots = {'Hair'}}})
        same(ids(pm), {'role:primary', 'role:secondary'}, 'Accent and Glow hidden when the pack has no param')
        Fits.PACKS.hair_x = nil
    end,
    -- A preset's page over the Presets list: Load wears it and closes every page; Overwrite and Delete ask first.
    preset_page_rows = function()
        local pm, s = make()
        eq(pm.kind(), nil, 'no page open')
        pm.open_preset(1)
        eq(pm.kind(), 'preset', ": the hint line reads the page's kind")
        same(ids(pm), {'load', 'overwrite', 'rename', 'delete'})
        eq(pm.categories({})[1].label, 'Preset 1')
        eq(rows_of(pm)[1].text, T.en.closet.equip.load) eq(rows_of(pm)[2].text, T.en.closet.equip.overwrite)
        same({pick(pm, 'load')}, {'closet', 'close'}) same(s.calls, {'presets.wear 1'})
        same({pick(pm, 'rename')}, {'closet', 'name', 1})
        local a, k, t = pick(pm, 'delete')
        eq(a, 'closet') eq(k, 'confirm') eq(t.delete, 1)
        a, k, t = pick(pm, 'overwrite')
        eq(a, 'closet') eq(k, 'confirm') eq(t.overwrite, 1)
        same(s.calls, {'presets.wear 1'}, 'no overwrite before Yes')
    end,
    -- A refused Load says so on screen (all languages) and keeps the preset's page.
    a_refused_load_tells_and_keeps_the_page = function()
        local pm, s = make()
        s.wear_fails = true
        pm.open_preset(1)
        same({pick(pm, 'load')}, {}, 'no close')
        same(s.tells, {'closet.equip.load_failed'})
        eq(pm.categories({})[1].label, 'Preset 1', 'the page stays')
    end,
    -- Overwrite's Yes takes the look now and goes back to the preset's page; No only goes back.
    confirm_overwrite = function()
        local pm, s = make({{n = 2, fit = 'x', name = 'Beach'}})
        pm.open_confirm({overwrite = 2})
        eq(pm.categories({})[1].label, T.en.closet.equip.overwrite_ask:format('Beach'))
        same({pick(pm, 'no')}, {'closet', 'back'}) same(s.calls, {})
        same({pick(pm, 'yes')}, {'closet', 'back'}) same(s.calls, {'presets.overwrite 2'})
    end,
    -- The Presets page: Save current look first, then each preset (its name or Preset n, its outfit's name, Missing
    -- pieces when a pack is gone); the region's rows of no slot.
    -- The worn presets (presets.worn: each one EVE's look still equals) are the only rows marked worn.
    presets_page_marks_the_worn_preset_only = function()
        local pm, s = make({{n = 1}, {n = 3}})
        s.preset_worn = {[3] = true}
        local rows = pm.region_rows('presets')
        eq(rows[1].worn, nil, 'Save current look') eq(rows[2].worn, nil) eq(rows[3].worn, true)
        s.preset_worn = nil
        rows = pm.region_rows('presets')
        eq(rows[3].worn, nil, 'the look left it')
        pm.region_rows('presets')
        -- Every preset that equals the look is marked.
        s.preset_worn = {[1] = true, [3] = true}
        rows = pm.region_rows('presets')
        eq(rows[2].worn, true) eq(rows[3].worn, true)
        -- One line a change of the mark, for the game check.
        same(s.calls, {'log presets page: worn mark on Preset 3', 'log presets page: worn mark on no preset',
            'log presets page: worn mark on Preset 1, Preset 3'})
    end,
    presets_page_rows = function()
        local by, packs = Fits.BY_ID, Fits.PACKS
        Fits.BY_ID, Fits.PACKS = {x = {Outfit = 'Ocean', Slot = 'FullOutfit', Mesh = '/Game/X.X'}}, {}
        local good, why = pcall(function()
            local pm = make({{n = 1, fit = 'x'}, {n = 3, fit = 'x', name = 'Beach', gone = true}, {n = 4}})
            local rows = pm.region_rows('presets')
            eq(#rows, 4)
            eq(rows[1].id, 'save') eq(rows[1].action, 'save') eq(rows[1].text, T.en.closet.equip.save_look)
            eq(rows[1].glyph, 'presets')
            -- Game check of 30fbada4: its line says what it does in SB's detail panel.
            ok(T.en.closet.equip.save_look_line ~= nil) eq(rows[1].line, T.en.closet.equip.save_look_line)
            eq(rows[2].id, 'preset:1') eq(rows[2].preset, 1) eq(rows[2].text, 'Preset 1') eq(rows[2].fit, 'x')
            eq(rows[2].line, 'Ocean', "its outfit's name")
            eq(rows[3].text, 'Beach') eq(rows[3].line, T.en.closet.equip.missing)
            eq(rows[4].text, 'Preset 4') eq(rows[4].line, T.en.closet.tabs.presets, 'no outfit: the page name')
            for _, r in ipairs(rows) do eq(r.slot, nil, 'no slot row') eq(r.worn, nil, 'no preset worn') end
        end)
        Fits.BY_ID, Fits.PACKS = by, packs
        ok(good, why)
    end,
    name_page_rolls_and_saves = function()
        local pm, s = make()
        pm.open_name(1)
        eq(pm.kind(), 'name')
        eq(name_of(pm), 'Preset 1    ')
        eq(change(pm, 'c1', 1), 'set') eq(name_of(pm):sub(1, 1), 'Q')
        eq(change(pm, 'c1', -1), 'set') eq(name_of(pm):sub(1, 1), 'P')
        change(pm, 'c1', 1)
        same({pick(pm, 'save')}, {'closet', 'back'})
        same(s.calls, {'presets.rename 1 Qreset 1'}, 'trailing spaces trimmed')
        -- The last character and the first wrap.
        pm.open_name(1)
        change(pm, 'c12', 1) eq(name_of(pm):sub(12, 12), '-')
        change(pm, 'c12', 1) eq(name_of(pm):sub(12, 12), 'A', 'past the last character: the first')
        change(pm, 'c12', -1) eq(name_of(pm):sub(12, 12), '-', 'and back')
        eq(pick(pm, 'c12'), 'set', 'select is a step up') eq(name_of(pm):sub(12, 12), 'A')
    end,
    name_page_starts_from_the_label = function()
        local pm = make({{n = 1, fit = 'x'}, {n = 2, fit = 'x', name = 'my look'},
            {n = 3, fit = 'x', name = 'a fifteen chars'}})
        pm.open_name(1) eq(name_of(pm), 'Preset 1    ')
        pm.open_name(2) eq(name_of(pm), 'my look     ', 'lower case kept')
        change(pm, 'c1', 1) eq(name_of(pm):sub(1, 1), 'n')
        pm.open_name(3) eq(name_of(pm), 'a fifteen ch', 'cut to 12')
    end,
    confirm_yes_resets = function()
        local pm, s = make()
        pm.open_confirm('reset')
        same(ids(pm), {'yes', 'no'})
        eq(pm.categories({})[1].label, T.en.closet.equip.reset_ask)
        same({pick(pm, 'yes')}, {'closet', 'close'})
        for _, c in ipairs({'dress.off', 'options.off', 'colour.off', 'lily.off', 'shape.off'}) do
            eq(count(s.calls, c), 1, c)
        end
        same(s.tells, {'closet.reset_done'})
        for _, c in ipairs(s.calls) do ok(not c:find('^presets'), 'no presets call') end
    end,
    confirm_yes_resets_forgets_the_camera = function()
        local forgets = 0
        local pm = make(nil, {forget = function() forgets = forgets + 1 end})
        pm.open_confirm('reset')
        pick(pm, 'yes')
        eq(forgets, 1, 'cam.forget once')
        pm.open_confirm('clear') pick(pm, 'yes') eq(forgets, 1, 'clear does not forget the camera')
    end,
    -- A dress.off that raises (no EVE during a map change) stops the reset with one line, as the old menu did.
    a_reset_that_raises_stops = function()
        local pm, s = make()
        s.dress_raises = true
        pm.open_confirm('reset')
        same({pick(pm, 'yes')}, {'closet', 'close'})
        eq(count(s.calls, 'colour.off'), 0) eq(count(s.calls, 'options.off'), 0) same(s.tells, {})
        ok(s.calls[#s.calls]:find('^log page: reset failed: '), s.calls[#s.calls])
    end,
    confirm_yes_clears = function()
        local pm, s = make()
        pm.open_confirm('clear')
        eq(pm.categories({})[1].label, T.en.closet.equip.clear_ask)
        pick(pm, 'yes')
        same(s.calls, {'thumbs.clear'})
        same(s.tells, {'closet.thumbs.cleared'})
        -- Refused while pictures are made: its reason logged, Busy told.
        s.clear_fails, s.running, s.calls, s.tells = true, true, {}, {}
        pm.open_confirm('clear')
        pick(pm, 'yes')
        same(s.calls, {'thumbs.clear', 'log page: preview pictures not cleared: busy now'})
        same(s.tells, {'closet.thumbs.busy'})
        s.running, s.tells = false, {}
        pm.open_confirm('clear')
        pick(pm, 'yes')
        same(s.tells, {'closet.thumbs.failed'})
    end,
    confirm_yes_deletes = function()
        local pm, s = make({{n = 4, fit = 'x', name = 'Four'}})
        pm.open_confirm({delete = 4})
        eq(pm.categories({})[1].label, T.en.closet.equip.delete_ask:format('Four'))
        pick(pm, 'yes')
        same(s.calls, {'presets.delete 4'})
    end,
    confirm_no_does_nothing = function()
        for _, what in ipairs({'reset', 'clear', {delete = 1}}) do
            local pm, s = make()
            pm.open_confirm(what)
            same({pick(pm, 'no')}, {'closet', 'back'})
            same(s.calls, {}) same(s.tells, {})
        end
    end,
    a_row_of_another_page_has_no_owner = function()
        local pm = make()
        pm.open_preset(1)
        local r = rows_of(pm)[1]
        pm.open_confirm('clear')
        eq(pm.owner(r), nil)
        eq(pm.owner({id = 'yes'}), nil)
    end,
})
