-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The read-only CNS-format importer (closet/cns_import.lua). Samples are written here from the public format docs;
-- no creator's pack is copied into the repo.
local run=dofile('tests/lua/closet/run.lua')
local CnsImport = require('closet.cns_import')
local Slots = require('closet.slots')

local function one(json)
    local out = CnsImport.parse(json, 'sample')
    same(out.errors, {}, 'errors')
    eq(#out.items, 1, 'items')
    return out.items[1], out
end

-- A pack of two outfits and its sidecar, shaped on OutfitGenerator's FitBase.closet.json and StageFighter.closet.json
-- (build fb49, bq10) with fewer pieces.
local PACK = '[{"UniqueFitID":"FitBase_fitbase","OutfitPaths":["/Game/M/A.A"]},' ..
    '{"UniqueFitID":"StageFighter_sf_fighter","OutfitPaths":["/Game/M/B.B"]}]'
local SIDECAR = [=[{"Format":1,"Entries":{
  "FitBase_fitbase":{"Body":"peakform","Role":"body","Skin":{"0":["HeadNeck","TorsoUpper"],"3":["TorsoUpper"]},
    "Pieces":[{"Slot":"NippleL","Key":"hoops","Sub":"piercings","Occupies":["NippleR"],"Off":true,"Name":"Hoops",
      "Materials":[18]},{"Slot":"DecalChest","Off":true,"Name":"Chest Decal","Materials":[10]}]},
  "StageFighter_sf_fighter":{"Body":"peakform","Role":"parts","Hide":[6,8],
    "Pieces":[{"Slot":"Cape","Key":"cloth","Name":"Cape (cloth)","Materials":[9,10]},
      {"Slot":"Cape","Key":"static","Off":true,"Name":"Cape (static)","Materials":[0,1]}]}}}]=]
local function pack_items() return CnsImport.parse(PACK, 'pack').items end

local tests={
    body_becomes_full_outfit = function()
        local item = one([=[[{"UniqueFitID":"me.suit","DisplayName":"Suit","Description":"d","FitMeshType":"Body",
            "OutfitPaths":["/Game/M/A.A","/Game/M/B.B"],"OutfitNames":["Red","Blue"],"CharacterID":"EVE"}]]=])
        eq(item.Id, 'cns:me.suit') eq(item.Slot, Slots.FULL_OUTFIT) eq(item.Source, 'cns')
        eq(#item.Variants, 2, 'variants') eq(item.Variants[2].Mesh, '/Game/M/B.B') eq(item.Variants[2].Name, 'Blue')
        eq(item.Mesh, '/Game/M/A.A', 'first variant')
    end,
    missing_or_empty_fit_mesh_type_is_body = function()
        eq(one('[{"UniqueFitID":"a","OutfitPaths":["/Game/M/A.A"]}]').Slot, Slots.FULL_OUTFIT, 'missing')
        eq(one('[{"UniqueFitID":"a","FitMeshType":"","OutfitPaths":["/Game/M/A.A"]}]').Slot, Slots.FULL_OUTFIT, 'empty')
    end,
    eyes_and_ears_items_are_sorted_by_name_and_mesh = function()
        local function slot_of(kind, name, mesh)
            return one(('[{"UniqueFitID":"a","FitMeshType":"%s","DisplayName":"%s","OutfitPaths":["%s"]}]')
                :format(kind, name, mesh)).Slot
        end
        for _, kind in ipairs({'Eyes', 'Ears'}) do
            eq(slot_of(kind, 'Red Mask', '/Game/M/A.A'), 'Mask', kind .. ' mask')
            eq(slot_of(kind, 'Round GLASSES', '/Game/M/A.A'), 'Glasses', kind .. ' glass')
            eq(slot_of(kind, 'Shades', '/Game/M/Gla_01.Gla_01'), 'Glasses', kind .. ' gla_ in the path')
            eq(slot_of(kind, 'Goggles', '/Game/M/A.A'), 'Glasses', kind .. ' goggle')
            eq(slot_of(kind, 'Gold Earrings', '/Game/M/A.A'), 'EarringL', kind .. ' earring')
            for _, word in ipairs({'Hat', 'Horns', 'Cap', 'Helmet', 'Crown', 'Whatever'}) do
                eq(slot_of(kind, word, '/Game/M/A.A'), 'Headwear', kind .. ' ' .. word)
            end
        end
        eq(slot_of('Eyes', 'Mask glasses', '/Game/M/A.A'), 'Mask', 'mask is checked first')
        eq(slot_of('Ears', 'Glass earrings', '/Game/M/A.A'), 'Glasses', 'glass before earring')
        -- The name before the path: AiK's Classic Glasses sit under Glasses_For_Mask (probe 8, 27 Nov 2026).
        eq(slot_of('Eyes', 'AiK : Classic Glasses', '/Game/AiK/Glasses_For_Mask/ACC_GLA_15M.ACC_GLA_15M'), 'Glasses',
            'a keyword in the name wins over the path')
        eq(slot_of('Face', 'Red Mask', '/Game/M/A.A'), 'Face', 'Face stays Face')
    end,
    head_slots_and_ponytail = function()
        local kinds = {Face = 'Face', Ears = 'Headwear', Eyes = 'Headwear', Weapon = 'Weapon', Hair = 'Hair'}
        for kind, slot in pairs(kinds) do
            eq(one(('[{"UniqueFitID":"a","FitMeshType":"%s","OutfitPaths":["/Game/M/A.A"]}]'):format(kind)).Slot,
                slot, kind)
        end
        for _, sub in ipairs({'PonyTail', 'Ponytail', 'ponytail'}) do
            eq(one(('[{"UniqueFitID":"a","FitMeshType":"Hair","MeshSubType":"%s","OutfitPaths":["/Game/M/A.A"]}]')
                :format(sub)).Slot, 'Ponytail', sub)
        end
    end,
    character_case_and_other_characters = function()
        eq(one('[{"UniqueFitID":"a","CharacterID":"Eve","OutfitPaths":["/Game/M/A.A"]}]').CharacterID, 'EVE', 'Eve')
        local lily = one('[{"UniqueFitID":"l","CharacterID":"Lily","OutfitPaths":["/Game/M/A.A"]}]')
        eq(lily.CharacterID, 'LILY', 'Lily is imported')
        -- Adam's and the Drone's outfits show on their own Clothes lists (closet/equip/comrades.lua).
        eq(one('[{"UniqueFitID":"d","CharacterID":"Drone","OutfitPaths":["/Game/M/A.A"]}]').CharacterID, 'DRONE')
        eq(one('[{"UniqueFitID":"a","CharacterID":"Adam","OutfitPaths":["/Game/M/A.A"]}]').CharacterID, 'ADAM')
        local out = CnsImport.parse('[{"UniqueFitID":"t","CharacterID":"TACHY","OutfitPaths":["/Game/M/A.A"]}]', 's')
        eq(#out.items, 0, 'none imported') eq(#out.skipped, 1, 'skipped') same(out.errors, {}, 'not errors')
        -- A comrade has only its Clothes list: its hair or head piece is skipped, so it never lands on EVE's lists.
        out = CnsImport.parse('[{"UniqueFitID":"h","CharacterID":"Adam","FitMeshType":"Hair",' ..
            '"OutfitPaths":["/Game/M/A.A"]}]', 's')
        eq(#out.items, 0, "Adam's hair not imported") eq(#out.skipped, 1, 'skipped') same(out.errors, {})
    end,
    outfit_datas_win = function()
        local item = one([=[[{"UniqueFitID":"a","OutfitPaths":["/Game/M/Old.Old"],
            "OutfitDatas":[{"Mesh":"/Game/M/New.New","Materials":["/Game/M/MI.MI"],"HiddenMats":[2,5],
            "Parameters":[{"MaterialIndex":0,"ParamType":"Scalar","ParamName":"Gloss","Value":0.5}]}]}]]=])
        eq(#item.Variants, 1) eq(item.Variants[1].Mesh, '/Game/M/New.New')
        same(item.Variants[1].Materials, {'/Game/M/MI.MI'}) same(item.Variants[1].HiddenMats, {2, 5})
        eq(#item.Variants[1].Parameters, 1, 'parameters kept')
    end,
    empty_outfit_datas_fall_back_to_paths = function()
        eq(one('[{"UniqueFitID":"a","OutfitDatas":[],"OutfitPaths":["/Game/M/A.A"]}]').Variants[1].Mesh, '/Game/M/A.A')
    end,
    user_configs_tolerate_missing_lists = function()
        local item = one([=[[{"UniqueFitID":"a","OutfitPaths":["/Game/M/A.A"],
            "UserConfigs":{"MaterialToggles":[{"DisplayName":"Boots","MaterialIndex":3,"Value":true}]}}]]=])
        eq(#item.UserConfigs.MaterialToggles, 1)
        same(item.UserConfigs.ShapeKeys, {}, 'missing list becomes empty')
    end,
    piece_hints_from_toggles = function()
        local item = one([=[[{"UniqueFitID":"a","OutfitPaths":["/Game/M/A.A"],"UserConfigs":{"MaterialToggles":[
            {"DisplayName":"Heels","MaterialIndex":4},{"DisplayName":"Jacket P2","MaterialIndex":6},
            {"DisplayName":"Nipple Piercing: Hoops","MaterialIndex":9},{"DisplayName":"Sparkles","MaterialIndex":11}],
            "ShapeKeys":[],"ScalarControls":[],"VectorControls":[],"TextureOptions":[]}}]]=])
        eq(#item.PieceHints, 4)
        eq(item.PieceHints[1].Slot, 'Shoes') eq(item.PieceHints[1].MaterialIndex, 4)
        eq(item.PieceHints[2].Slot, 'Outerwear') eq(item.PieceHints[3].Slot, 'NippleL')
        eq(item.PieceHints[4].Slot, nil, 'no guess for an unknown name') eq(item.PieceHints[4].Name, 'Sparkles')
    end,
    piece_words = function()
        eq(CnsImport.piece_slot('Bracer'), 'Gloves', 'bracer is not a bra')
        eq(CnsImport.piece_slot('Bracelet L'), 'BraceletL')
        eq(CnsImport.piece_slot('Sports Bra'), 'UndergarmentTop')
        eq(CnsImport.piece_slot('Stockings'), 'Legs') eq(CnsImport.piece_slot('Choker'), 'Collar')
        eq(CnsImport.piece_slot('Navel piercing: ring'), 'Navel') eq(CnsImport.piece_slot('Clit piercing: x'),
            'ClitPiercing')
        eq(CnsImport.piece_slot(nil), nil)
        -- Names from installed packs that would land wrong without the word order.
        eq(CnsImport.piece_slot('plugsuit'), 'SkinSuit', 'a plugsuit is not a plug')
        eq(CnsImport.piece_slot('Anal plug-Main'), 'AnalPlug') eq(CnsImport.piece_slot('Butt Plug'), 'AnalPlug')
        eq(CnsImport.piece_slot('Nails Foot'), 'Toenails') eq(CnsImport.piece_slot('Nails'), 'Fingernails')
        eq(CnsImport.piece_slot('Ruffled skirt'), 'Pants', 'ruffled is not an LED')
        eq(CnsImport.piece_slot('Pussy Piercing'), nil, 'no guess where the place is unclear')
        eq(CnsImport.piece_slot('Pubic Hair'), 'PubicHair') eq(CnsImport.piece_slot('Necklace'), 'Necklace')
        eq(CnsImport.piece_slot('Earrings'), 'EarringL')
        -- TK_REKU251226A's names: the words outside the brackets first, the bracket text only when they name nothing.
        eq(CnsImport.piece_slot('Hot pants(Offset-cooperate anal plug)'), 'Pants', 'hot pants are not a plug')
        eq(CnsImport.piece_slot('(anal plug)'), 'AnalPlug', 'the bracket text when nothing is outside')
        eq(CnsImport.piece_slot('Sparkles (Heels)'), 'Shoes', 'the bracket text when the words outside name nothing')
        eq(CnsImport.piece_slot('Individual Pantyhose'), 'Legs', 'pantyhose is legwear, not a panty')
        eq(CnsImport.piece_slot('Nail-Foot'), 'Toenails', 'a foot nail is not a fingernail')
        eq(CnsImport.piece_slot('Chocker'), 'Collar', "the pack's spelling of choker")
        -- Every hint names a slot that exists.
        for _, pair in ipairs(CnsImport.PIECE_WORDS) do ok(Slots.known(pair[2]), pair[2]) end
    end,
    head_items_get_no_piece_hints = function()
        local item = one([=[[{"UniqueFitID":"a","FitMeshType":"Hair","OutfitPaths":["/Game/M/A.A"],
            "UserConfigs":{"MaterialToggles":[{"DisplayName":"Top Bun","MaterialIndex":1}]}}]]=])
        same(item.PieceHints, {})
    end,
    bad_entries_reported_rest_loads = function()
        local out = CnsImport.parse([=[[{"DisplayName":"no id","OutfitPaths":["/Game/M/A.A"]},
            {"UniqueFitID":"x","FitMeshType":"Tail","OutfitPaths":["/Game/M/A.A"]},
            {"UniqueFitID":"y"},
            {"UniqueFitID":"ok","OutfitPaths":["/Game/M/A.A"]},
            {"UniqueFitID":"ok","OutfitPaths":["/Game/M/B.B"]}, 7]]=], 'p')
        eq(#out.items, 1, 'one good')
        has(out.errors, 'no UniqueFitID') has(out.errors, 'unknown FitMeshType Tail')
        has(out.errors, 'no mesh') has(out.errors, 'UniqueFitID repeats') has(out.errors, 'not an outfit object')
    end,
    id_with_a_space_imported = function()
        -- The closet's files write such an id as one word (Fits.word), so "Foo Suit" is worn again after a reload
        -- (dress_test's any_pack_id_survives_the_file).
        eq(one('[{"UniqueFitID":"Foo Suit","OutfitPaths":["/Game/M/A.A"]}]').Id, 'cns:Foo Suit')
    end,
    comments_trailing_commas_and_lone_object = function()
        eq(one('// c\n{"UniqueFitID":"a","OutfitPaths":["/Game/M/A.A",],}').Slot, Slots.FULL_OUTFIT)
    end,
    unknown_keys_warn = function()
        local _, out = one('[{"UniqueFitID":"a","OutfitPaths":["/Game/M/A.A"],"MaterialOverrides":{}}]')
        has(out.warnings, 'MaterialOverrides')
    end,
    should_read_skips_dekcns_own_files = function()
        ok(CnsImport.should_read('SomePack/outfit.dekcns.json'))
        ok(CnsImport.should_read('CustomNanosuitSystem\\Repacked\\X\\X.dekcns.json'), 'repacks are creator packs')
        ok(not CnsImport.should_read('CustomNanosuitSystem/Cosmetics/DekCNS-DefaultHairs.dekcns.json'))
        ok(not CnsImport.should_read('customnanosuitsystem\\cosmetics\\dekcns-defaultfaces.DEKCNS.JSON'))
        ok(not CnsImport.should_read('SomePack/readme.json'))
    end,
    should_read_takes_the_dll_path_and_no_dot_names = function()
        ok(CnsImport.should_read('~mods\\SomePack\\outfit.dekcns.json'), 'from Content\\Paks')
        ok(CnsImport.should_read('~MODS/SomePack/outfit.dekcns.json'), 'any case, either slash')
        ok(not CnsImport.should_read('~mods\\CustomNanosuitSystem\\Cosmetics\\DekCNS-DefaultHairs.dekcns.json'),
            'DekCNS own files under ~mods')
        ok(CnsImport.should_read('~mods\\SomePack\\OutfitDekcns.json'), 'no dot before dekcns')
        ok(not CnsImport.should_read('~mods\\SomePack\\outfit.json'))
    end,
    merge_keeps_the_first_unique_fit_id_across_files = function()
        local into = {}
        local a = CnsImport.parse('[{"UniqueFitID":"x","DisplayName":"A","OutfitPaths":["/Game/M/A.A"]}]', 'a.json')
        local b = CnsImport.parse('[{"UniqueFitID":"x","DisplayName":"B","OutfitPaths":["/Game/M/B.B"]},' ..
            '{"UniqueFitID":"y","OutfitPaths":["/Game/M/Y.Y"]}]', 'b.json')
        same(CnsImport.merge(into, a.items, 'a.json'), {}, 'nothing repeats yet')
        same(CnsImport.merge(into, b.items, 'b.json'), {'b.json: UniqueFitID x repeats a.json, ignored'}, 'flagged')
        eq(into.x.DisplayName, 'A', 'first kept') eq(into.x.File, 'a.json') eq(into.y.File, 'b.json')
    end,
    sidecar_merges_by_unique_fit_id = function()
        local items = pack_items()
        same(CnsImport.sidecar(SIDECAR, 'side', items), {}, 'no line')
        local body, parts = items[1].Closet, items[2].Closet
        same({body.Body, body.Role}, {'peakform', 'body'})
        same(body.Skin[0], {'HeadNeck', 'TorsoUpper'}, 'Skin by integer index') same(body.Skin[3], {'TorsoUpper'})
        eq(body.Skin['0'], nil, 'no string key')
        local hoops = body.Pieces[1]
        same({hoops.Slot, hoops.Key, hoops.Sub, hoops.Name, hoops.Off},
            {'NippleL', 'hoops', 'piercings', 'Hoops', true})
        same(hoops.Occupies, {'NippleR'}) same(hoops.Materials, {18})
        eq(math.type(hoops.Materials[1]), 'integer', 'Materials are integers')
        eq(#body.Pieces, 2) eq(body.Pieces[2].Key, nil, 'a lone piece has no Key')
        same({parts.Body, parts.Role}, {'peakform', 'parts'}) same(parts.Hide, {6, 8})
        eq(math.type(parts.Hide[1]), 'integer') eq(parts.Skin, nil, 'no Skin')
        same({parts.Pieces[1].Key, parts.Pieces[2].Key}, {'cloth', 'static'})
    end,
    sidecar_with_another_format_is_ignored = function()
        local items = pack_items()
        local lines = CnsImport.sidecar((SIDECAR:gsub('"Format":1', '"Format":2')), 'side', items)
        eq(items[1].Closet, nil) eq(items[2].Closet, nil)
        eq(#lines, 1, 'one line') ok(lines[1]:find('format', 1, true), lines[1])
        eq(#CnsImport.sidecar('{"Entries":{}}', 'side', items), 1, 'no Format')
    end,
    sidecar_drops_bad_parts = function()
        local items = pack_items()
        local lines = CnsImport.sidecar([=[{"Format":1,"Entries":{
          "FitBase_fitbase":{"Body":"peakform","Role":"body"},
          "Nobody_here":{"Body":"peakform","Role":"parts","Pieces":[]},
          "StageFighter_sf_fighter":{"Body":"peakform","Role":"parts","Pieces":[
            {"Slot":"NoSuchSlot","Name":"X","Materials":[1]},
            {"Slot":"Cape","Key":"cloth","Name":"Cape (cloth)","Materials":[-1,9]},
            {"Slot":"Cape","Key":"cloth","Name":"Again","Materials":[2]},
            {"Slot":"Chest","Name":"Top","Materials":[37]}]}}}]=], 'side', items)
        eq(items[1].Closet, nil, 'a body entry with no Skin is dropped')
        local pieces = items[2].Closet.Pieces
        eq(#pieces, 2, 'the good pieces kept') same(pieces[1].Materials, {9}, 'index -1 dropped')
        eq(pieces[1].Name, 'Cape (cloth)', 'the first of a repeated Key') eq(pieces[2].Slot, 'Chest')
        eq(#lines, 5, table.concat(lines, ' | '))
        for _, line in ipairs(lines) do ok(line:match('^side: [^:]+: .+'), line) end
        for _, word in ipairs({'Nobody_here', 'NoSuchSlot', '-1', 'cloth', 'Skin'}) do
            ok(table.concat(lines, ' | '):find(word, 1, true), word)
        end
    end,
    -- A Skin key is a plain decimal material index: 0x1, 3.0, 1e0 or a padded number is dropped with a line.
    sidecar_skin_keys_are_plain_indexes = function()
        local items = pack_items()
        local lines = CnsImport.sidecar([=[{"Format":1,"Entries":{"FitBase_fitbase":{"Body":"peakform",
          "Role":"body","Skin":{"0":["HeadNeck"],"0x1":["Hand"],"3.0":["Foot"],"1e0":["Calf"]," 2":["Thigh"]}}}}]=],
            'side', items)
        same(items[1].Closet.Skin, {[0] = {'HeadNeck'}}, 'only the plain index')
        eq(#lines, 4, table.concat(lines, ' | '))
    end,
    -- Rulings 17, 18 and 20 of the mix and match plan: a Variant pin (1-based, the pack's variant order), per-variant
    -- Skin, Hide and Pieces (Variants), a piece's OnlyOn base bodies and a body's MorphAlias.
    sidecar_reads_variant_pin_only_on_and_morph_alias = function()
        local items = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A","/Game/M/B.B"]}]',
            'pack').items
        same(CnsImport.sidecar([=[{"Format":1,"Entries":{"Ayane":{"Body":"horsen","Role":"body","Variant":2,
          "Skin":{"43":["TorsoUpper"]},"MorphAlias":{"Boobs_Body":["Boobs_Outfit","Boobs_Extra"]},
          "Pieces":[{"Slot":"Cape","Name":"Skirt","Materials":[3],"OnlyOn":["Ayane"]}],
          "Variants":{"2":{"Skin":{"40":["TorsoUpper"]},"Hide":[1],
            "Pieces":[{"Slot":"Cape","Name":"Skirt B","Materials":[4],"OnlyOn":["Ayane"]}]}}}}}]=], 'side', items),
            {}, 'no line')
        local closet = items[1].Closet
        eq(closet.Variant, 2) eq(math.type(closet.Variant), 'integer')
        same(closet.MorphAlias, {Boobs_Body = {'Boobs_Outfit', 'Boobs_Extra'}})
        same(closet.Pieces[1].OnlyOn, {'Ayane'})
        local two = closet.Variants[2]
        same(two.Skin, {[40] = {'TorsoUpper'}}) same(two.Hide, {1})
        eq(two.Pieces[1].Name, 'Skirt B') same(two.Pieces[1].OnlyOn, {'Ayane'})
    end,
    sidecar_drops_a_bad_pin_alias_or_only_on = function()
        local items = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A","/Game/M/B.B"]}]',
            'pack').items
        local lines = CnsImport.sidecar([=[{"Format":1,"Entries":{"Ayane":{"Body":"horsen","Role":"parts",
          "Variant":3,"MorphAlias":{"Boobs_Body":["Boobs_Outfit",4],"Hips":"x"},
          "Pieces":[{"Slot":"Cape","Name":"Skirt","Materials":[3],"OnlyOn":["Ayane",""]},
            {"Slot":"Chest","Name":"Top","Materials":[5],"OnlyOn":"Ayane"}],
          "Variants":{"9":{"Hide":[1]},"x":{"Hide":[1]},"1":[1]}}}}]=], 'side', items)
        local closet = items[1].Closet
        eq(closet.Variant, nil, 'variant 3 of 2 dropped')
        same(closet.MorphAlias, {Boobs_Body = {'Boobs_Outfit'}}, 'the bad names dropped')
        same(closet.Pieces[1].OnlyOn, {'Ayane'}, 'an empty id dropped')
        eq(#closet.Pieces, 1, 'a piece whose OnlyOn is not a list is dropped')
        same(closet.Variants, {}, 'no good variant')
        eq(#lines, 8, table.concat(lines, ' | '))
        for _, line in ipairs(lines) do ok(line:match('^side: [^:]+: .+'), line) end
        for _, v in ipairs({'"Variant":0', '"Variant":"2"', '"Variant":1.5'}) do
            local again = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A"]}]', 'pack').items
            eq(#CnsImport.sidecar(('{"Format":1,"Entries":{"Ayane":{"Role":"parts",%s}}}'):format(v), 'side', again),
                1, v)
            eq(again[1].Closet.Variant, nil, v)
        end
    end,
    sidecar_reads_primary_and_expect = function()
        local items = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A","/Game/M/B.B"]}]',
            'pack').items
        same(CnsImport.sidecar([=[{"Format":1,"Entries":{"Ayane":{"Body":"horsen","Role":"body","Primary":true,"Base":true,
          "Skin":{"0":["TorsoUpper"]},"Expect":{"Sections":2,"Materials":["Skin","Heels"]},
          "Variants":{"2":{"Expect":{"Sections":3,"Materials":["Skin","Heels",""]}}}}}}]=], 'side', items),
            {}, 'no line')
        local closet = items[1].Closet
        eq(closet.Primary, true) eq(closet.Base, true, 'listed under Base Body')
        same(closet.Expect, {Sections = 2, Materials = {'Skin', 'Heels'}})
        eq(math.type(closet.Expect.Sections), 'integer')
        same(closet.Variants[2].Expect, {Sections = 3, Materials = {'Skin', 'Heels', ''}})
    end,
    sidecar_drops_a_bad_expect_or_primary = function()
        local items = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A"]}]', 'pack').items
        local lines = CnsImport.sidecar([=[{"Format":1,"Entries":{"Ayane":{"Role":"parts","Primary":"yes","Base":1,
          "Expect":{"Sections":-1,"Materials":["Skin",3]}}}}]=], 'side', items)
        local closet = items[1].Closet
        eq(closet.Primary, nil, 'a Primary that is not true') eq(closet.Base, nil, 'a Base that is not true')
        same(closet.Expect, {Materials = {'Skin'}}, 'a bad count and a bad name dropped')
        eq(#lines, 4, table.concat(lines, ' | '))
        local again = CnsImport.parse('[{"UniqueFitID":"Ayane","OutfitPaths":["/Game/M/A.A"]}]', 'pack').items
        eq(#CnsImport.sidecar('{"Format":1,"Entries":{"Ayane":{"Role":"parts","Expect":[1]}}}', 'side', again), 1)
        eq(again[1].Closet.Expect, nil, 'an Expect that is not an object')
    end,
    -- The curated plan: a body's Defaults are the Keys of its pieces worn when no other piece claims their slots. A
    -- word that is not one of its piece Keys is dropped with a line.
    sidecar_reads_defaults_and_drops_an_unknown_key = function()
        local items = CnsImport.parse('[{"UniqueFitID":"Eve","OutfitPaths":["/Game/M/A.A"]}]', 'pack').items
        local side = [=[{"Format":1,"Entries":{"Eve":{"Body":"sbo_eve","Role":"body","Skin":{"0":["TorsoUpper"]},
          "Pieces":[{"Slot":"UndergarmentTop","Key":"Bra","Name":"Bra","Materials":[4]},
            {"Slot":"UndergarmentBottom","Key":"Panty","Name":"Panty","Materials":[5]}],"Defaults":%s}}}]=]
        same(CnsImport.sidecar(side:format('["Bra","Panty"]'), 'side', items), {}, 'no line')
        same(items[1].Closet.Defaults, {'Bra', 'Panty'})
        local lines = CnsImport.sidecar(side:format('["Bra","Socks",3]'), 'side', items)
        same(items[1].Closet.Defaults, {'Bra'}, 'the unknown words dropped')
        eq(#lines, 2, table.concat(lines, ' | '))
        for _, line in ipairs(lines) do ok(line:match('^side: Eve%.Defaults: unknown .+ dropped$'), line) end
        eq(#CnsImport.sidecar(side:format('"Bra"'), 'side', items), 1, 'not a list')
        same(items[1].Closet.Defaults, {}, 'not a list: none')
    end,
    sidecar_not_an_object_is_ignored = function()
        local items = pack_items()
        for _, text in ipairs({'[1,2]', 'x', '', '{"Format":1,"Entries":[1]}'}) do
            local good, lines = pcall(CnsImport.sidecar, text, 'side', items)
            ok(good, text) eq(#lines, 1, text)
            eq(items[1].Closet, nil, text) eq(items[2].Closet, nil, text)
        end
    end,
}

run('cns_import_test',tests)
