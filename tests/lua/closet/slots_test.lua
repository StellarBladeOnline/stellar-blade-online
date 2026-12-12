-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The slot taxonomy (closet/slots.lua): unique ids, apply order by layer, each slot's kind and menu, the ghost-part
-- rule, the adult menu, the menu lists, the pairs of left and right slots and each slot's glyph PNG.
local run = dofile('tests/lua/closet/run.lua')
local Slots = require('closet.slots')

local KINDS = {mesh = true, swap = true, skin = true, colour = true, body = true}
local GROUPS = {body = true, head = true, weapon = true, override = true}

-- Weapon and FullOutfit sit in menus that are no region.
local MENU = {weapon = true, full = true}
for _, menu in ipairs(Slots.MENUS) do MENU[menu.id] = true end

local tests = {
    ids_are_unique_and_complete = function()
        local seen = {}
        for _, entry in ipairs(Slots.LIST) do
            ok(not seen[entry[1]], 'duplicate ' .. entry[1])
            seen[entry[1]] = true
            ok(KINDS[entry[4]], entry[1] .. ' kind ' .. tostring(entry[4]))
            ok(GROUPS[entry[3]], entry[1] .. ' group ' .. tostring(entry[3]))
            ok(MENU[entry[5]], entry[1] .. ' menu ' .. tostring(entry[5]))
        end
        ok(Slots.known(Slots.FULL_OUTFIT))
        ok(not Slots.known('Neck') and not Slots.known('PelvicHardware') and not Slots.known('FacePiercings'),
            'the split slots are gone')
    end,
    list_is_in_layer_order = function()
        local last = -1
        for _, entry in ipairs(Slots.LIST) do
            ok(entry[2] >= last, entry[1] .. ' breaks the layer order')
            last = entry[2]
        end
        same(Slots.sort({'Hair', 'Shoes', 'BaseBody', Slots.FULL_OUTFIT, 'Legs'}),
            {'BaseBody', 'Legs', 'Shoes', 'Hair', Slots.FULL_OUTFIT})
    end,
    the_head_survives_a_full_outfit = function()
        for _, id in ipairs(Slots.in_menu('head')) do eq(Slots.group(id), 'head', id) end
        eq(Slots.group('Weapon'), 'weapon')
        for _, id in ipairs(Slots.in_menu('torso')) do eq(Slots.group(id), 'body', id) end
    end,
    the_head_lists_its_rows_in_order = function()
        same(Slots.in_menu('head'), {'Face', 'Hair', 'Ponytail', 'Eyes', 'EarringL', 'Glasses', 'Headwear', 'Mask',
            'BrowPiercing', 'NosePiercing', 'SeptumPiercing', 'BridgePiercing'})
        for _, id in ipairs({'Ears', 'Makeup', 'FaceTattoo', 'HairAccessory', 'EarringR', 'LipPiercing',
            'TonguePiercing'}) do
            ok(Slots.known(id), id .. ' is still a slot')
            eq(Slots.menu(id), 'head', id .. ' keeps its menu')
            ok(Slots.hidden(id), id .. ' is hidden from its menu')
        end
        eq(Slots.hidden('Face'), false)
    end,
    head_piercings_are_visible = function()
        for _, id in ipairs({'BrowPiercing', 'NosePiercing', 'SeptumPiercing', 'BridgePiercing'}) do
            eq(Slots.hidden(id), false, id) eq(Slots.sub(id), 'piercings', id)
        end
    end,
    every_menu_lists_slots = function()
        for _, menu in ipairs(Slots.MENUS) do ok(#Slots.in_menu(menu.id) > 0, menu.id .. ' is empty') end
        same(Slots.in_menu('full'), {Slots.FULL_OUTFIT})
        same(Slots.in_menu('weapon'), {'Weapon'})
    end,
    -- Schizo 5 Dec 2026: Head is its own page; the Body page starts on Base Body and ends on Skin and Shape (Body).
    menus_are_the_eight_regions_in_order = function()
        local ids = {}
        for i, menu in ipairs(Slots.MENUS) do ids[i] = menu.id end
        same(ids, {'head', 'base', 'torso', 'hips', 'intimate', 'arms', 'legs', 'body'})
        same(Slots.MENUS[1].subs, {'hair', 'face', 'eyes', 'piercings', 'accessories'})
        same(Slots.MENUS[3].subs, {'clothing', 'piercings', 'tattoos'})
        same(Slots.MENUS[5].subs, {'hair', 'piercings', 'decals'})
        same(Slots.MENUS[8].subs, {'skin', 'shape'})
        for _, i in ipairs({2, 4, 6, 7}) do eq(Slots.MENUS[i].subs, nil, Slots.MENUS[i].id .. ' is flat') end
    end,
    every_menu_slot_has_a_known_sub = function()
        for _, menu in ipairs(Slots.MENUS) do
            local known = {}
            for _, sub in ipairs(menu.subs or {}) do known[sub] = true end
            for _, entry in ipairs(Slots.LIST) do
                if entry[5] == menu.id and not entry[8] then
                    if menu.subs then ok(known[entry[7]], entry[1] .. ' sub ' .. tostring(entry[7]))
                    else eq(entry[7], nil, entry[1] .. ' has no sub') end
                end
            end
        end
    end,
    new_ids_are_known = function()
        for _, id in ipairs({'BridgePiercing', 'DecalChest', 'DecalButt', 'DecalPubic'}) do ok(Slots.known(id), id) end
        eq(Slots.sub('DecalChest'), 'tattoos') eq(Slots.sub('DecalPubic'), 'decals')
        eq(Slots.sub('BridgePiercing'), 'piercings') eq(Slots.menu('DecalButt'), 'hips')
    end,
    in_menu_filters_by_sub = function()
        same(Slots.in_menu('torso', 'tattoos'), {'TattooChest', 'TattooStomach', 'TattooBack', 'TattooShoulders',
            'DecalChest'})
        same(Slots.in_menu('torso', 'piercings'), {'NippleL', 'NippleR', 'Navel'})
        same(Slots.in_menu('intimate', 'decals'), {'TattooPubic', 'DecalPubic'})
        same(Slots.in_menu('head', 'hair'), {'Hair', 'Ponytail'})
        same(Slots.in_menu('head', 'face'), {'Face'}, 'Ears, Makeup and FaceTattoo stay hidden')
        same(Slots.in_menu('base'), {'BaseBody'})
        same(Slots.in_menu('body', 'skin')[1], 'SkinSuit', 'the skin suit leads Body > Skin')
        same(Slots.in_menu('body', 'shape'), {}, 'the shape sub holds no slot')
    end,
    every_slot_has_a_glyph_png = function()
        -- Each slot's glyph (Slots.glyph) is a 256 px RGBA PNG in closet/ui/icons/ (tools/closet_icons/render.py's):
        -- the PNG signature, then IHDR's width and height (4 bytes each, big end), bit depth 8 and colour type 6.
        local glyphs = {}
        for _, entry in ipairs(Slots.LIST) do
            local name = Slots.glyph(entry[1])
            ok(type(name) == 'string' and name:match('^[a-z_]+$'), entry[1] .. ' glyph ' .. tostring(name))
            if not glyphs[name] then
                glyphs[name], glyphs[#glyphs + 1] = true, name
                local f = io.open('assets/sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/closet/ui/icons/' .. name .. '.png', 'rb')
                ok(f, entry[1] .. ': no ' .. name .. '.png')
                local head = f:read(26)
                f:close()
                eq(head:sub(1, 8), '\137PNG\r\n\26\n', name .. ' signature')
                same({string.unpack('>I4I4BB', head, 17)}, {256, 256, 8, 6, 27}, name .. ' size and colour')
            end
        end
        eq(#glyphs, 41, 'glyphs for the 77 slots')
        eq(#Slots.LIST, 77, 'slots')
        eq(Slots.glyph(Slots.FULL_OUTFIT), 'full_outfit') eq(Slots.glyph('TattooBack'), 'tattoo')
        eq(Slots.glyph('FaceTattoo'), 'tattoo') eq(Slots.glyph('NippleL'), 'piercing') eq(Slots.glyph('Anus'), 'body')
        eq(Slots.glyph('AnkletR'), 'bracelet') eq(Slots.glyph('Garter'), 'band') eq(Slots.glyph('Nope'), nil)
    end,
    left_slots_have_right_twins = function()
        for _, entry in ipairs(Slots.LIST) do
            local base = entry[1]:match('^(.+)L$')
            if base and Slots.known(base .. 'R') then
                eq(Slots.layer(base .. 'R'), entry[2], base) eq(Slots.menu(base .. 'R'), entry[5], base)
            end
        end
        ok(Slots.known('EarringR') and Slots.known('NippleR') and Slots.known('BraceletR') and Slots.known('AnkletR'))
    end,
}
run('slots_test', tests)
