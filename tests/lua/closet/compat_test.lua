-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's own compat sidecars (closet/compat). Each file is read through CnsImport.sidecar against stub items
-- made from its own entries, so no game file or creator's pack is needed.
local run=dofile('tests/lua/closet/run.lua')
local CnsImport = require('closet.cns_import')
local Json = require('closet.json')

local DIR = 'mod/StellarBladeOnline/Scripts/closet/compat'

local function files()
    local out = {}
    for path in io.popen("find '" .. DIR .. "' -name '*.closet.json' 2>/dev/null"):lines() do out[#out + 1] = path end
    table.sort(out)
    return out
end

local function read(path) local f = assert(io.open(path, 'rb')); local s = f:read('a'); f:close(); return s end

-- One stub item per entry, with as many variants as the entry's Variant and Variants keys name.
local function stub_items(doc)
    local items = {}
    for id, entry in pairs(doc.Entries) do
        local count = type(entry.Variant) == 'number' and entry.Variant or 1
        for k in pairs(type(entry.Variants) == 'table' and entry.Variants or {}) do
            count = math.max(count, tonumber(k) or 1)
        end
        local variants = {}
        for n = 1, count do variants[n] = {Mesh = '/Game/Stub/' .. n} end
        items[#items + 1] = {UniqueFitID = id, Variants = variants}
    end
    return items
end

local tests={
    the_compat_folder_holds_sidecars = function()
        ok(#files() > 0, 'no .closet.json in ' .. DIR)
    end,
    every_compat_sidecar_reads_with_no_line = function()
        for _, path in ipairs(files()) do
            local text = read(path)
            local doc = assert(Json.decode(text), path)
            ok(type(doc.Entries) == 'table', path .. ': no Entries')
            local items = stub_items(doc)
            ok(#items > 0, path .. ': no entries')
            local lines = CnsImport.sidecar(text, path, items)
            same(lines, {}, path)
            for _, item in ipairs(items) do ok(item.Closet, path .. ': ' .. item.UniqueFitID .. ' got no Closet') end
        end
    end,
    -- Ruling 22: each variant an entry names (its pin, else 1, and its Variants) has the mesh it was made for; a
    -- family has one Primary at most, and each family with a base body here has one.
    every_named_variant_expects_its_mesh_and_each_family_has_one_primary = function()
        local primary, bodies = {}, {}
        for _, path in ipairs(files()) do
            local text = read(path)
            local items = stub_items(Json.decode(text))
            CnsImport.sidecar(text, path, items)
            for _, item in ipairs(items) do
                local c = item.Closet
                local named = {[c.Variant or 1] = true}
                for n in pairs(c.Variants or {}) do named[n] = true end
                for n in pairs(named) do
                    local e = (c.Variants or {})[n] and c.Variants[n].Expect or n == (c.Variant or 1) and c.Expect
                    ok(e and e.Sections and #(e.Materials or {}) > 0, ('%s: %s variant %d has no Expect')
                        :format(path, item.UniqueFitID, n))
                end
                if c.Role == 'body' then bodies[c.Body] = true end
                if c.Primary then
                    eq(primary[c.Body], nil, path .. ': a second Primary of ' .. tostring(c.Body))
                    primary[c.Body] = item.UniqueFitID
                end
            end
        end
        for family in pairs(bodies) do ok(primary[family], family .. ' has no Primary') end
    end,
    -- The Hex model: a base body is offered only parts built for it. eve is also the family of every sidecar no body
    -- matched, so a base body in it is offered all of them.
    a_base_body_is_never_in_the_eve_family = function()
        local family = {}
        for _, path in ipairs(files()) do
            local text = read(path)
            local items = stub_items(Json.decode(text))
            CnsImport.sidecar(text, path, items)
            for _, item in ipairs(items) do
                local c = item.Closet
                family[item.UniqueFitID] = c.Body or 'eve'
                if c.Base then ok((c.Body or 'eve') ~= 'eve', item.UniqueFitID .. ' is a base body of family eve') end
            end
        end
        for _, id in ipairs({'Repacked Horsen Eve Nude Original Proportions', 'Inokentych_EVE_Ayane_Phantom_Butterfly',
            'latex_catsuit', 'Grokbot_ProjectionSkin'}) do eq(family[id], 'horsen', id) end
        for _, id in ipairs({'Minervha_SBikini_519', 'Minervha_Kaine_508', 'Minervha_Home_520', 'Minervha_Cammy_515',
            'Minervha_ChunLiBahting_521'}) do eq(family[id], 'minervha', id) end
    end,
    -- The seven P-series bodies are one body from the thigh up and differ in heel pose. Base Body lists Haley (Harris
    -- and Nell have the same skin) and Serena (Sharen's is the same; Mantis and Psylocke differ only below the knee).
    the_p_series_lists_one_base_body_per_shape = function()
        local base = {}
        for _, path in ipairs(files()) do
            local text = read(path)
            local items = stub_items(Json.decode(text))
            CnsImport.sidecar(text, path, items)
            for _, item in ipairs(items) do
                local c = item.Closet
                if c.Body == 'p_series' and c.Base then base[#base + 1] = item.UniqueFitID end
            end
        end
        table.sort(base)
        same(base, {'Haley_Bunny_P', 'SerenaSwimsuit_P'})
    end,
    -- Task 4: the Ayane pieces that fit only her body sit on it alone; EmaFrost's Leg Gems fit no listed body.
    ayane_pieces_sit_on_ayane_only_and_emafrost_leg_gems_are_left_out = function()
        local function load(name)
            local text = read(DIR .. '/' .. name)
            local items = stub_items(Json.decode(text))
            CnsImport.sidecar(text, name, items)
            return items[1].Closet
        end
        local ayane = load('InokentychCNS-EVE_Ninja_Gaiden_Ayane_Phantom_Butterfly-1801.closet.json')
        local by = {}
        for _, p in ipairs(ayane.Pieces) do by[p.Name] = p end
        for _, name in ipairs({'Panties', 'Skirt', 'Belt and Ribbons', 'Knife Sheaths'}) do
            same(by[name] and by[name].OnlyOn, {'Inokentych_EVE_Ayane_Phantom_Butterfly'}, name)
        end
        local ema = load('EmaFrostX-Revolution.closet.json')
        for _, p in ipairs(ema.Pieces) do ok(p.Name ~= 'Leg Gems', 'Leg Gems still a piece') end
        local hidden = {}
        for _, i in ipairs(ema.Hide) do hidden[i] = true end
        ok(hidden[5], 'material 5 not hidden')
    end,
}

run('compat_test',tests)
