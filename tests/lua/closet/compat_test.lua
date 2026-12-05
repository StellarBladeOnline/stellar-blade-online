-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The closet's own compat sidecars (closet/compat). Each file is read through CnsImport.sidecar against stub items
-- made from its own entries, so no game file or creator's pack is needed.
local run=dofile('tests/lua/closet/run.lua')
local CnsImport = require('closet.cns_import')
local Json = require('closet.json')

local DIR = 'mod/StellarCoop/Scripts/closet/compat'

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
}

run('compat_test',tests)
