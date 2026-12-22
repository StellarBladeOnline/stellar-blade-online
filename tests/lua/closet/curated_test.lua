-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SBO's curated catalogue (Scripts/closet/curated, written by tools/closet/catalogue.py): each pack its list.txt
-- names is read through CnsImport.parse and CnsImport.sidecar as closet/packs.lua reads it.
local run=dofile('tests/lua/closet/run.lua')
local CnsImport = require('closet.cns_import')

local DIR = 'mod/StellarBladeOnline/Scripts/closet/curated'

local function read(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local s = f:read('a')
    f:close()
    return s
end

-- list.txt's lines as {size, time, name}.
local function listed()
    local out = {}
    for line in assert(read(DIR .. '/list.txt'), 'no list.txt'):gmatch('[^\r\n]+') do
        local size, time, name = line:match('^(%d+) (%d+) (.+)$')
        ok(name, 'bad line ' .. line)
        out[#out + 1] = {size = tonumber(size), time = tonumber(time), name = name}
    end
    return out
end

-- Every listed pack's items with their sidecar read; fails on any parse or sidecar line.
local function items()
    local all = {}
    for _, e in ipairs(listed()) do
        local text = read(DIR .. '/' .. e.name)
        local out = CnsImport.parse(text, e.name)
        same(out.errors, {}, e.name .. ' errors') same(out.warnings, {}, e.name .. ' warnings')
        same(out.skipped, {}, e.name .. ' skipped')
        local side = e.name:gsub('%.dekcns%.json$', '.closet.json')
        same(CnsImport.sidecar(assert(read(DIR .. '/' .. side), 'no ' .. side), side, out.items), {}, side)
        for _, item in ipairs(out.items) do all[item.UniqueFitID] = item end
    end
    return all
end

local tests = {
    every_listed_file_exists_with_its_size = function()
        local list = listed()
        ok(#list > 0, 'list.txt names no pack')
        for _, e in ipairs(list) do
            local text = read(DIR .. '/' .. e.name)
            ok(text, e.name .. ' is missing')
            eq(e.size, #text, e.name .. ' size') eq(e.time, 0, e.name .. ' time')
            ok(CnsImport.should_read(e.name), e.name .. ' is not a pack name')
        end
    end,
    every_item_reads_with_no_line_and_has_a_sidecar_entry = function()
        for id, item in pairs(items()) do ok(item.Closet, id .. ' got no Closet') end
    end,
    the_body_is_sbo_eve_with_its_underwear_as_defaults = function()
        local body = items().SBO_Eve
        ok(body, 'no SBO_Eve')
        local c = body.Closet
        eq(c.Body, 'sbo_eve') eq(c.Role, 'body') eq(body.CharacterID, 'EVE')
        eq(body.Mesh, '/Game/SBO/Closet/Eve/SK_SBO_Eve_Body.SK_SBO_Eve_Body')
        same(body.UserConfigs.ShapeKeys, {}, 'no sliders')
        same(c.Defaults, {'Bra', 'Panty'})
        local by = {}
        for _, p in ipairs(c.Pieces) do by[p.Key] = p end
        eq(by.Bra and by.Bra.Slot, 'UndergarmentTop') eq(by.Panty and by.Panty.Slot, 'UndergarmentBottom')
        ok(next(c.Skin) ~= nil, 'a body has Skin')
    end,
    every_parts_entry_sits_on_sbo_eve_only = function()
        local n = 0
        for id, item in pairs(items()) do
            local c = item.Closet
            if c.Role == 'parts' then
                n = n + 1
                eq(c.Body, 'sbo_eve', id)
                eq(item.Mesh, ('/Game/SBO/Closet/Pieces/%s/SK_%s.SK_%s'):format(id, id, id), id .. ' mesh')
                eq(#c.Pieces, 1, id .. ': one piece')
                same(c.Pieces[1].OnlyOn, {'SBO_Eve'}, id .. ' OnlyOn')
                ok(#c.Pieces[1].Materials > 0, id .. ': no Materials')
            end
        end
        eq(n, 21, 'one parts entry a piece of tools/closet/pieces.json')
    end,
}
run('curated_test', tests)
