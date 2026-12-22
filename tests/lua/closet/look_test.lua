-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- An Online look (closet/look.lua): the server's {body, pieces} form and the closet's choices. Its refusals use the
-- server's why words. Each Online character keeps its own look in sbo-closet-online.txt. Over SBO's curated catalogue
-- as closet/packs.lua reads it.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end} -- closet/dress.lua needs it to load
local CnsImport = require('closet.cns_import')
local Dress = require('closet.dress')
local Fits = require('closet.fits')
local Look = require('closet.look')
-- The merged catalogue's stock fits (closet/suits.lua's suit, closet/head/stock.lua's hair), as Fits.use makes them.
Fits.PACKS['SB.CH_P_EVE_01'] = {Slot = 'FullOutfit', Origin = 'original'}
Fits.PACKS['SB.HR_01'] = {Slot = 'Hair', Origin = 'original'}
Fits.PACKS['SB.BS_05'] = {Slot = 'FullOutfit', Origin = 'original', Variant = 1}
-- The stock items as closet/suits.lua and closet/head/stock.lua make them (the fields a look reads): BS_05 has a
-- colour variant of its own row, BS_05_Var2_E.
local function suit(row, ...)
    local list = {{Row = row}}
    for _, r in ipairs({...}) do list[#list + 1] = {Row = r} end
    return {UniqueFitID = 'SB.' .. row, Slot = 'FullOutfit', Origin = 'original', Variants = list}
end
local function head(id, slot) return {UniqueFitID = id, Slot = slot, Origin = 'original', Variants = {{}}} end
local STOCK = {['SB.CH_P_EVE_01'] = suit('CH_P_EVE_01'), ['SB.BS_05'] = suit('BS_05', 'BS_05_Var2_E'),
    ['SB.HR_01'] = head('SB.HR_01', 'Hair'), ['SB.Ponytail_Short'] = head('SB.Ponytail_Short', 'Ponytail'),
    ['SB.Ponytail_None'] = head('SB.Ponytail_None', 'Ponytail'), ['SB.EarringL_None'] = head('SB.EarringL_None', 'EarringL'),
    ['SB.Earring_02'] = head('SB.Earring_02', 'EarringL'), ['SB.Glasses_01'] = head('SB.Glasses_01', 'Glasses'),
    ['SB.Glasses_None'] = head('SB.Glasses_None', 'Glasses'), ['SB.Eyes_Own'] = head('SB.Eyes_Own', 'Eyes')}

local DIR = 'mod/StellarBladeOnline/Scripts/closet/curated/'
local function read(path)
    local f = assert(io.open(path, 'rb'))
    local s = f:read('a')
    f:close()
    return s
end
-- The curated items as M.closet_packs.catalogue() gives them with the stock items, plus extras (a second body, an
-- overlapping piece).
local function items(extra)
    local out = CnsImport.parse(read(DIR .. 'SBO_Curated.dekcns.json'), 'SBO_Curated.dekcns.json')
    same(CnsImport.sidecar(read(DIR .. 'SBO_Curated.closet.json'), 'SBO_Curated.closet.json', out.items), {}, 'sidecar')
    local all = {}
    for _, item in ipairs(out.items) do item.Curated = true; all[item.UniqueFitID] = item end
    for id, item in pairs(STOCK) do all[id] = item end
    for id, item in pairs(extra or {}) do all[id] = item end
    return all
end
local OTHER = {Curated = true, Closet = {Role = 'body', Base = true, Body = 'other', Pieces = {}}}
local WIDE = {Curated = true, Closet = {Role = 'parts', Body = 'sbo_eve',
    Pieces = {{Slot = 'Outerwear', Occupies = {'Chest'}, OnlyOn = {'SBO_Eve'}}}}}
local LOOK = {body = 'SBO_Eve', pieces = {Chest = 'CI_Tee', Collar = 'BQ_Collar', Shoes = 'BQ_Heels'}}

local function why(id, look, it)
    local good, w = Look.check(look, it or items())
    eq(good, false, id)
    return w
end

-- The store over fakes: dress (wear, off, choices, choices_key), the file, the Online character, the stock read and
-- the variant chosen (closet/options.lua's set_variant: the pack fit's Variant).
local function store(file)
    local s = {online = true, id = 'c1', ready = true, worn = nil, key = false, wore = {}, files = {}, logged = {},
        busy = false, stock = true, chose = {}, released = {}}
    s.files['sbo-closet-online.txt'] = file
    local it = items()
    s.items = it -- The catalogue the store reads.
    s.dress = {
        wear = function(choices)
            if s.busy then s.wore[#s.wore + 1] = 'busy'; return false, 'closet: not while on the bike' end
            s.wore[#s.wore + 1] = Dress.words(choices)
            s.worn, s.key = choices, {}
            return true, 'worn'
        end,
        off = function() s.wore[#s.wore + 1] = 'off'; s.worn, s.key = nil, false; return true, 'closet: off' end,
        choices = function() return s.worn end,
        choices_key = function() return s.key end,
    }
    s.look = Look.online({dress = s.dress, items = function() return it end,
        online = function() return s.online end, character = function() return s.id end,
        stock = function() return s.stock end,
        variant = function(fit, v)
            s.chose[#s.chose + 1] = fit .. ' ' .. v
            Fits.PACKS[fit].Variant = v
            return true
        end,
        ready = function() return s.ready end,
        release = function() s.released[#s.released + 1] = #s.wore end, -- The wears before each release.
        read = function(name) return s.files[name] end,
        write = function(name, text) s.files[name] = text; return true end,
        log = function(m) s.logged[#s.logged + 1] = m end})
    return s
end

-- The stock looks of the round trips: a suit alone, a suit with stock head pieces, a curated body with a stock hair
-- and curated pieces, head pieces alone over SB's own suit, a suit's colour variant.
local STOCK_LOOKS = {
    suit = {body = 'SB.CH_P_EVE_01', pieces = {}},
    suit_and_head = {body = 'SB.BS_05', pieces = {Hair = 'SB.HR_01', EarringL = 'SB.Earring_02',
        Glasses = 'SB.Glasses_01', Ponytail = 'SB.Ponytail_Short'}},
    mixed = {body = 'SBO_Eve', pieces = {Hair = 'SB.HR_01', Collar = 'BQ_Collar', Chest = 'CI_Tee'}},
    hair_only = {body = nil, pieces = {Hair = 'SB.HR_01'}},
    variant = {body = 'SB.BS_05_Var2_E', pieces = {Glasses = 'SB.Glasses_None', EarringL = 'SB.EarringL_None'}},
}
local tests = {
    a_look_goes_to_choices_and_back = function()
        local it = items()
        local choices = Look.choices(LOOK, it)
        eq(Dress.words(choices), 'SBO_Eve:BaseBody CI_Tee:Chest BQ_Collar:Collar BQ_Heels:Shoes', 'choices')
        same(Look.of(choices, it), LOOK, 'back')
    end,
    the_defaults_are_never_in_the_look = function()
        local it = items()
        local look = Look.of({{fit = 'SBO_Eve', slots = {'BaseBody', 'UndergarmentTop.Bra', 'UndergarmentBottom.Panty'}},
            {fit = 'CI_Collar', slots = {'Collar'}}}, it)
        same(look, {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}}, 'bra and panty left out')
        same(Look.of({{fit = 'SBO_Eve', slots = {'BaseBody'}}}, it), {body = 'SBO_Eve', pieces = {}}, 'the body alone')
    end,
    each_refusal_has_the_servers_word = function()
        eq(why('not a table', 'SBO_Eve'), 'bad_request')
        eq(why('no body', {pieces = {}}), 'bad_request')
        eq(why('pieces not a table', {body = 'SBO_Eve', pieces = 'CI_Tee'}), 'bad_request')
        eq(why('a piece not a string', {body = 'SBO_Eve', pieces = {Chest = 3}}), 'bad_request')
        eq(why('a body off the id rule', {body = 'bad id', pieces = {}}), 'bad_request')
        eq(why('an empty body', {body = '', pieces = {}}), 'bad_request')
        eq(why('a slot off the id rule', {body = 'SBO_Eve', pieces = {['Ch est'] = 'CI_Tee'}}), 'bad_request')
        eq(why('a piece off the id rule', {body = 'SBO_Eve', pieces = {Chest = 'CI Tee'}}), 'bad_request')
        eq(why('an extra key', {body = 'SBO_Eve', pieces = {}, hat = 'x'}), 'bad_request')
        eq(why('unknown body', {body = 'sbo_eve', pieces = {}}), 'unknown_body')
        eq(why('a part as the body', {body = 'CI_Tee', pieces = {}}), 'unknown_body')
        eq(why('unknown piece', {body = 'SBO_Eve', pieces = {Chest = 'CI_Nope'}}), 'unknown_piece')
        eq(why('the body as a piece', {body = 'SBO_Eve', pieces = {Chest = 'SBO_Eve'}}), 'unknown_piece')
        eq(why('wrong slot', {body = 'SBO_Eve', pieces = {Collar = 'CI_Tee'}}), 'wrong_slot')
        eq(why('not on body', {body = 'Other', pieces = {Chest = 'CI_Tee'}}, items({Other = OTHER})), 'not_on_body')
        eq(why('overlap', {body = 'SBO_Eve', pieces = {Chest = 'CI_Tee', Outerwear = 'Wide'}}, items({Wide = WIDE})),
            'overlap')
        local good = Look.check(LOOK, items())
        eq(good, true, 'a good look')
        local raw = items()
        raw.CI_Tee.Curated = nil
        eq(why('a pack item that is not curated', {body = 'SBO_Eve', pieces = {Chest = 'CI_Tee'}}, raw), 'unknown_piece')
    end,
    -- closet_online_look's answer -> closet_wear_look -> the same look worn, for each stock look.
    each_stock_look_goes_round = function()
        for name, look in pairs(STOCK_LOOKS) do
            Fits.PACKS['SB.BS_05'].Variant = 1
            local s = store()
            s.look.tick()
            s.worn, s.key = Look.choices(look, s.items), {}
            if look.body == 'SB.BS_05_Var2_E' then Fits.PACKS['SB.BS_05'].Variant = 2 end -- Worn in its variant.
            local answer = s.look.worn()
            same(answer, look, name .. ': the answer')
            s.look.tick()
            s.worn, s.key = nil, {}
            Fits.PACKS['SB.BS_05'].Variant = 1
            eq(s.look.keep('c1', answer), true, name .. ': kept')
            s.look.tick()
            same({s.look.worn()}, {look}, name .. ': the same look worn')
        end
        Fits.PACKS['SB.BS_05'].Variant = 1
    end,
    a_suit_variant_comes_back_by_its_own_row = function()
        local s = store()
        s.look.tick()
        s.worn, s.key = {{fit = 'SB.BS_05'}}, {}
        Fits.PACKS['SB.BS_05'].Variant = 2
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05_Var2_E\n', 'the variant row is the word')
        s.id = 'c2'
        s.look.tick()
        Fits.PACKS['SB.BS_05'].Variant = 1 -- Another character wore its first variant.
        s.id = 'c1'
        s.look.tick()
        same(s.chose, {'SB.BS_05 2'}, 'the variant chosen before the wear')
        eq(s.wore[#s.wore], 'SB.BS_05', 'the suit worn')
        same({s.look.worn()}, {{body = 'SB.BS_05_Var2_E', pieces = {}}}, 'in its variant')
        Fits.PACKS['SB.BS_05'].Variant = 1
        s.worn, s.key = {{fit = 'SB.BS_05'}}, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05\n', 'the first variant: the suit\'s own id')
        s.look.keep('c1', {body = 'SB.BS_05', pieces = {}})
        Fits.PACKS['SB.BS_05'].Variant = 2
        s.look.tick()
        eq(s.chose[#s.chose], 'SB.BS_05 1', 'its own id: the first variant chosen')
        Fits.PACKS['SB.BS_05'].Variant = 1
    end,
    a_stock_look_waits_for_the_stock = function()
        local s = store('c1\tSB.BS_05 SB.HR_01:Hair\n')
        s.stock = false
        same({s.look.keep('c2', {body = 'SB.', pieces = {}})}, {false, 'bad_request'}, 'unread: the shape checked')
        same({s.look.keep('c2', STOCK_LOOKS.suit)}, {true}, 'unread: a keep kept, its stock checked at the wear')
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05 SB.HR_01:Hair\nc2\tSB.CH_P_EVE_01\n', 'c2 kept')
        s.look.tick()
        s.look.tick()
        same(s.wore, {}, 'unread: nothing worn, never off')
        same({s.look.worn()}, {nil, 'other'}, 'unread: other')
        s.stock = true
        s.look.tick()
        same(s.wore, {'SB.BS_05 SB.HR_01:Hair'}, 'read: the kept look')
        s.stock = false
        s.key = {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05 SB.HR_01:Hair\nc2\tSB.CH_P_EVE_01\n',
            'unread: other leaves the line')
        same({s.look.worn()}, {nil, 'other'}, 'unread while worn: other')
        s.stock, s.id = false, 'c2'
        s.look.tick()
        eq(s.wore[#s.wore], 'SB.BS_05 SB.HR_01:Hair', 'a switch to c2 unread: its look waits, never off')
        s.stock = true
        s.look.tick()
        eq(s.wore[#s.wore], 'SB.CH_P_EVE_01', 'read: c2\'s look kept unread goes on')
    end,
    a_stock_look_kept_unread_keeps_its_raw_words = function()
        local s = store()
        s.stock = false
        for id in pairs(STOCK) do s.items[id] = nil end -- No stock read yet: the items lack every stock item.
        same({s.look.keep('c2', STOCK_LOOKS.suit)}, {true}, 'unread: kept')
        eq(s.files['sbo-closet-online.txt'], 'c2\tSB.CH_P_EVE_01\n', 'the stock suit\'s own id')
        same({s.look.keep('c3', STOCK_LOOKS.suit_and_head)}, {true}, 'unread: kept with head pieces')
        eq(s.files['sbo-closet-online.txt']:match('c3\t([^\n]*)'),
            'SB.BS_05 SB.Earring_02:EarringL SB.Glasses_01:Glasses SB.HR_01:Hair SB.Ponytail_Short:Ponytail',
            'the suit and its piece words')
    end,
    the_stock_checks_have_the_servers_words = function()
        eq(why('an unknown SB. suit', {body = 'SB.BS_99', pieces = {}}), 'unknown_body')
        eq(why('a stock hair as the body', {body = 'SB.HR_01', pieces = {}}), 'unknown_body')
        eq(why('an unknown SB. piece', {body = 'SB.BS_05', pieces = {Hair = 'SB.HR_99'}}), 'unknown_piece')
        eq(why('a stock suit as a piece', {pieces = {Hair = 'SB.BS_05'}}), 'unknown_piece')
        eq(why('the stock eyes', {pieces = {Eyes = 'SB.Eyes_Own'}}), 'wrong_slot')
        eq(why('an SB. piece under a curated slot', {body = 'SBO_Eve', pieces = {Chest = 'SB.X'}}), 'wrong_slot')
        same({Look.check({pieces = {Chest = 'SB.X'}}, items(), true)}, {false, 'wrong_slot'},
            'an SB. piece off the head slots: wrong_slot also unread, as the server')
        eq(why('SB. alone', {body = 'SB.', pieces = {}}), 'bad_request')
        eq(why('an SB. piece off the rule', {body = 'SB.BS_05', pieces = {Hair = 'SB.HR 01'}}), 'bad_request')
        eq(why('an SB. id too long', {body = 'SB.' .. ('x'):rep(126), pieces = {}}), 'bad_request')
        eq(why('no body and no piece', {pieces = {}}), 'bad_request')
        eq(why('a stock hair under Ponytail', {body = 'SB.BS_05', pieces = {Ponytail = 'SB.HR_01'}}), 'wrong_slot')
        eq(why('a stock earring under Glasses', {pieces = {Glasses = 'SB.Earring_02'}}), 'wrong_slot')
        eq(why('CI_Tee (OnlyOn SBO_Eve) on a stock suit', {body = 'SB.BS_05', pieces = {Chest = 'CI_Tee'}}),
            'not_on_body')
        eq(why('CI_Tee with no body', {pieces = {Chest = 'CI_Tee'}}), 'not_on_body')
        local unread = {Look.check(STOCK_LOOKS.hair_only, items(), true)}
        same(unread, {false, 'stock_unread'}, 'stock_unread when the stock is not read')
        eq(Look.check(LOOK, items(), true), true, 'a curated look needs no stock')
        for name, look in pairs(STOCK_LOOKS) do eq(Look.check(look, items()), true, name) end
        eq(why('an SB. id the catalogue gives but not the stock', {body = 'SB.Pack', pieces = {}},
            items({['SB.Pack'] = {Slot = 'FullOutfit'}})), 'unknown_body')
    end,
    a_stock_look_answers_the_look_and_pieces_worn_as_the_screens_wear_them = function()
        local s = store()
        s.look.tick()
        s.worn = {{fit = 'SB.BS_05'}, {fit = 'SB.HR_01'}, {fit = 'SB.Ponytail_Short', slots = {'Ponytail'}}}
        same({s.look.worn()}, {{body = 'SB.BS_05', pieces = {Hair = 'SB.HR_01', Ponytail = 'SB.Ponytail_Short'}}},
            'a stock suit and head pieces, with or without their slot word')
        s.worn = {{fit = 'SB.HR_01', slots = {'Ponytail'}}}
        same({s.look.worn()}, {nil, 'other'}, 'a stock hair under another slot')
        s.worn = {{fit = 'SB.BS_05', slots = {'BaseBody'}}}
        same({s.look.worn()}, {nil, 'other'}, 'a stock suit as parts')
        s.worn = {{fit = 'SB.BS_05'}, {fit = 'SB.CH_P_EVE_01'}}
        same({s.look.worn()}, {nil, 'other'}, 'two suits')
        s.worn = {{fit = 'SB.BS_05'}, {fit = 'CI_Tee', slots = {'Chest'}}}
        same({s.look.worn()}, {nil, 'other'}, 'a curated piece not on the stock suit')
        s.worn = {{fit = 'SB.BS_05'}, {fit = 'AiK_CH27_14595', slots = {'Chest'}}}
        same({s.look.worn()}, {nil, 'other'}, 'a CNS piece')
        s.look.keep('c1', STOCK_LOOKS.suit)
        same({s.look.worn()}, {nil, 'other'}, 'pending')
    end,
    -- A variant picked on the Colour and options page wears the same choices again (closet/dress.lua's again): only
    -- Fits.REV changes (Fits.choose). The line keeps the new variant.
    a_variant_pick_alone_is_kept = function()
        local s = store()
        s.look.tick()
        s.worn, s.key = {{fit = 'SB.BS_05'}}, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05\n', 'the first variant kept')
        Fits.PACKS['SB.BS_05'].Variant, Fits.REV = 2, Fits.REV + 1
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05_Var2_E\n', 'the variant pick kept')
        Fits.PACKS['SB.BS_05'].Variant = 1
    end,
    a_stock_look_is_kept_per_character_and_worn_again_on_a_switch = function()
        local s = store()
        s.look.tick()
        s.worn, s.key = Look.choices(STOCK_LOOKS.suit_and_head, s.items), {}
        s.look.tick()
        s.id = 'c2'
        s.look.tick()
        eq(s.look.keep('c2', STOCK_LOOKS.mixed), true, 'c2 kept')
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.BS_05 SB.Earring_02:EarringL SB.Glasses_01:Glasses '
            .. 'SB.HR_01:Hair SB.Ponytail_Short:Ponytail\nc2\tSBO_Eve:BaseBody CI_Tee:Chest BQ_Collar:Collar '
            .. 'SB.HR_01:Hair\n', 'both lines')
        s.id = 'c1'
        s.look.tick()
        eq(s.wore[#s.wore], 'SB.BS_05 SB.Earring_02:EarringL SB.Glasses_01:Glasses SB.HR_01:Hair '
            .. 'SB.Ponytail_Short:Ponytail', 'c1 again: its stock look')
        same({s.look.worn()}, {STOCK_LOOKS.suit_and_head}, 'c1 answers its look')
    end,
    keep_refuses_a_bad_id_or_look = function()
        local s = store()
        local function no(id, look, want)
            local good, w = s.look.keep(id, look)
            eq(good, false, tostring(id)) eq(w, want, tostring(id))
        end
        no(7, LOOK, 'bad_request')
        no(nil, LOOK, 'bad_request')
        no('c 1', LOOK, 'bad_request')
        no(('x'):rep(129), LOOK, 'bad_request')
        no('c2', 'SBO_Eve', 'bad_request')
        no('c2', {body = 'SBO_Eve', pieces = {Collar = 'CI_Tee'}}, 'wrong_slot')
        eq(s.files['sbo-closet-online.txt'], nil, 'nothing written')
        eq(#s.wore, 0, 'nothing worn')
    end,
    the_online_look_is_nil_offline_with_a_pack_fit_or_no_look = function()
        local s = store()
        s.look.tick()
        eq(s.look.worn(), nil, 'no look')
        s.worn = Look.choices(LOOK, items())
        same(s.look.worn(), LOOK, 'the curated look')
        s.online = false
        eq(s.look.worn(), nil, 'offline')
        s.online = true
        s.worn = {{fit = 'SB.CH_P_EVE_01'}}
        same(s.look.worn(), {body = 'SB.CH_P_EVE_01', pieces = {}}, 'a stock suit')
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'AiK_CH27_14595', slots = {'Chest'}}}
        eq(s.look.worn(), nil, 'a fit not curated')
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Tee'}}
        eq(s.look.worn(), nil, 'a parts entry worn whole')
    end,
    -- Task OL6b: a switch to another Online character releases the variants the earlier look held (o.release) before
    -- her look or her own look goes on.
    a_switch_releases_the_held_variants_first = function()
        local s = store('c1\tSB.CH_P_EVE_01\n')
        s.look.tick()
        eq(s.wore[1], 'SB.CH_P_EVE_01', 'c1 in her look')
        same(s.released, {}, 'the first character: nothing released')
        s.id = 'c2'
        s.look.tick()
        same(s.released, {1}, 'released before c2 goes on')
        eq(s.wore[2], 'off', 'c2 has no line: her own look')
        s.id = 'c1'
        s.look.tick()
        same(s.released, {1, 2}, 'released before c1 goes on again')
        eq(s.wore[3], 'SB.CH_P_EVE_01', 'c1 in her look again')
    end,
    each_character_keeps_its_own_look = function()
        local s = store()
        s.look.tick()
        same(s.wore, {'off'}, 'c1 has no line: her own look')
        s.worn, s.key = Look.choices(LOOK, items()), {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody CI_Tee:Chest BQ_Collar:Collar BQ_Heels:Shoes\n',
            'c1 kept')
        s.id = 'c2'
        s.look.tick()
        same(s.wore, {'off', 'off'}, 'c2 has no line: her own look')
        eq(s.look.keep('c2', {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}}), true, 'c2 kept')
        eq(#s.wore, 2, 'not worn in the keep')
        s.look.tick()
        eq(s.wore[3], 'SBO_Eve:BaseBody CI_Collar:Collar', 'c2 is the current one: worn at the next pass')
        eq(s.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody CI_Tee:Chest BQ_Collar:Collar BQ_Heels:Shoes\n'
            .. 'c2\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'two ids, two looks')
        s.id = 'c1'
        s.look.tick()
        eq(s.wore[4], 'SBO_Eve:BaseBody CI_Tee:Chest BQ_Collar:Collar BQ_Heels:Shoes', 'back to c1: her look')
        eq(s.look.keep('c3', LOOK), true, 'another id: kept')
        eq(#s.wore, 4, 'not the current one: not worn')
        eq(s.look.keep('c3', nil), true, 'cleared')
        ok(not s.files['sbo-closet-online.txt']:find('c3', 1, true), 'c3 gone')
        s.worn, s.key = {{fit = 'SB.CH_P_EVE_01'}}, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSB.CH_P_EVE_01\nc2\tSBO_Eve:BaseBody CI_Collar:Collar\n',
            'a stock suit is c1\'s look')
        s.worn, s.key = nil, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c2\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'no closet look clears c1')
    end,
    a_cns_piece_over_a_look_leaves_the_line = function()
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.look.tick()
        s.worn, s.key = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Collar', slots = {'Collar'}},
            {fit = 'AiK_CH27_14595', slots = {'Chest'}}}, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'a CNS piece: c1 kept')
        s.worn, s.key = nil, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], '', 'no closet look clears c1')
    end,
    -- closet_online_look's words: 'none' (the sender PUTs null, the line goes), 'other' (nothing sent, the line stays).
    the_online_look_says_none_or_other = function()
        local function says(s, want, what)
            same({s.look.worn()}, want, what)
            s.key = {}
            s.look.tick()
        end
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        local KEPT = 'c1\tSBO_Eve:BaseBody CI_Collar:Collar\n'
        s.look.tick()
        s.worn = Look.choices(LOOK, items())
        local look = {s.look.worn()}
        eq(#look, 1, 'a look: no second value')
        same(look[1], LOOK, 'a look: the table')
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Collar', slots = {'Collar'}}}
        s.key = {}
        s.look.tick()
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Collar', slots = {'Collar'}},
            {fit = 'AiK_CH27_14595', slots = {'Chest'}}}
        says(s, {nil, 'other'}, 'a curated body with a CNS piece')
        eq(s.files['sbo-closet-online.txt'], KEPT, "'other': the line kept")
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Tee', slots = {'Collar'}}}
        says(s, {nil, 'other'}, 'a curated piece under another slot')
        eq(s.files['sbo-closet-online.txt'], KEPT, "'other': the line kept")
        s.online = false
        same({s.look.worn()}, {nil, 'other'}, 'offline')
        s.online = true
        s.worn = {}
        says(s, {nil, 'none'}, 'no choices')
        eq(s.files['sbo-closet-online.txt'], '', "'none': the line cleared")
        s.look.keep('c1', {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}})
        s.look.tick()
        s.worn = nil
        says(s, {nil, 'none'}, 'nothing worn')
        eq(s.files['sbo-closet-online.txt'], '', "'none': the line cleared")
        local e = store('c1\tSBO_Eve:BaseBody\n')
        e.look.tick()
        for id in pairs(e.items) do e.items[id] = nil end
        e.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}}
        says(e, {nil, 'other'}, 'an empty catalogue')
        eq(e.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody\n', "'other': the line kept")
    end,
    a_same_id_keep_refused_as_busy_goes_on_later = function()
        local s = store()
        s.look.tick()
        same(s.wore, {'off'}, 'c1 has no line: her own look')
        s.busy = true
        eq(s.look.keep('c1', {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}}), true, 'kept')
        s.look.tick()
        s.look.tick()
        same(s.wore, {'off', 'busy', 'busy'}, 'busy: tried each pass')
        s.busy = false
        s.look.tick()
        same(s.wore, {'off', 'busy', 'busy', 'SBO_Eve:BaseBody CI_Collar:Collar'}, 'free: the kept look on')
        s.look.tick()
        eq(#s.wore, 4, 'worn once')
    end,
    -- While a wear is due the worn look is not this character's yet: the sender must never arm on it.
    a_pending_switch_says_other_until_the_kept_look_is_on = function()
        local KEPT = {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}}
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.worn, s.key = Look.choices(LOOK, items()), {} -- The previous character's curated Online look.
        same({s.look.worn()}, {nil, 'other'}, 'a switch the tick has not seen yet')
        s.ready = false
        s.look.tick()
        same({s.look.worn()}, {nil, 'other'}, 'not ready: a curated look worn, still other')
        s.ready = true
        s.look.tick()
        same({s.look.worn()}, {KEPT}, 'the kept look on: the look itself')
    end,
    a_same_id_keep_refused_as_busy_says_other_each_pass = function()
        local KEPT = {body = 'SBO_Eve', pieces = {Collar = 'CI_Collar'}}
        local s = store()
        s.look.tick()
        s.worn, s.key = Look.choices(LOOK, items()), {}
        s.look.tick()
        same({s.look.worn()}, {LOOK}, 'before the keep: the worn look')
        s.busy = true
        s.look.keep('c1', KEPT)
        same({s.look.worn()}, {nil, 'other'}, 'kept, the tick not yet run')
        s.look.tick()
        same({s.look.worn()}, {nil, 'other'}, 'busy: pass 1')
        s.look.tick()
        same({s.look.worn()}, {nil, 'other'}, 'busy: pass 2')
        s.busy = false
        s.look.tick()
        same({s.look.worn()}, {KEPT}, 'on: the kept look')
    end,
    a_pending_switch_to_no_line_says_other_until_her_own_look = function()
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.look.tick()
        s.id, s.ready = 'c2', false
        same({s.look.worn()}, {nil, 'other'}, 'c2 unseen: other')
        s.look.tick()
        same({s.look.worn()}, {nil, 'other'}, 'c2 not ready: other')
        s.ready = true
        s.look.tick()
        same(s.wore[#s.wore], 'off', 'her own look back')
        same({s.look.worn()}, {nil, 'none'}, 'her own look: none')
    end,
    a_busy_switch_is_tried_again = function()
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.busy = true
        s.look.tick()
        s.look.tick()
        same(s.wore, {'busy', 'busy'}, 'busy: tried each pass, never off')
        s.busy = false
        s.look.tick()
        same(s.wore, {'busy', 'busy', 'SBO_Eve:BaseBody CI_Collar:Collar'}, 'free: her kept look')
        s.look.tick()
        eq(#s.wore, 3, 'worn once')
    end,
    the_switch_waits_for_the_catalogue = function()
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.ready = false
        s.worn, s.key = {{fit = 'SB.CH_P_EVE_01'}}, {} -- The dress's restore of sbo-closet.txt.
        s.look.tick()
        eq(#s.wore, 0, 'not ready: nothing worn')
        eq(s.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'the restore is not kept')
        s.ready = true
        s.look.tick()
        same(s.wore, {'SBO_Eve:BaseBody CI_Collar:Collar'}, 'ready: her kept look')
    end,
    a_bad_line_is_skipped_and_said_once = function()
        local s = store('bad id\tSBO_Eve:BaseBody\nc9\tSBO_Eve:BaseBody CI_Tee:Chest\nc8\t;;\nc1\tSBO_Eve:BaseBody\n')
        s.look.tick()
        same(s.wore, {'SBO_Eve:BaseBody'}, 'c1 read past the bad lines')
        eq(#s.logged, 2, 'one line for each bad line: ' .. table.concat(s.logged, ' | '))
        s.id = 'c9'
        s.look.tick()
        eq(s.wore[2], 'SBO_Eve:BaseBody CI_Tee:Chest', 'c9 read')
        eq(#s.logged, 2, 'said once')
    end,
    offline_wears_never_touch_the_file = function()
        local s = store()
        s.online = false
        s.look.tick()
        s.worn, s.key = Look.choices(LOOK, items()), {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], nil, 'offline: no file')
        eq(#s.wore, 0, 'offline: nothing worn by the store')
        same({s.look.keep('c1', LOOK)}, {false, 'offline'}, 'offline: refused')
        eq(s.files['sbo-closet-online.txt'], nil, 'offline: the keep wrote no file')
        eq(#s.wore, 0, 'offline: not worn now')
    end,
}
run('look_test', tests)
