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
}

run('compat_test',tests)
