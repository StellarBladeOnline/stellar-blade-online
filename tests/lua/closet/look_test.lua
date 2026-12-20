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

local DIR = 'mod/StellarBladeOnline/Scripts/closet/curated/'
local function read(path)
    local f = assert(io.open(path, 'rb'))
    local s = f:read('a')
    f:close()
    return s
end
-- The curated items as M.closet_packs.catalogue() gives them, plus extras (a second body, an overlapping piece).
local function items(extra)
    local out = CnsImport.parse(read(DIR .. 'SBO_Curated.dekcns.json'), 'SBO_Curated.dekcns.json')
    same(CnsImport.sidecar(read(DIR .. 'SBO_Curated.closet.json'), 'SBO_Curated.closet.json', out.items), {}, 'sidecar')
    local all = {}
    for _, item in ipairs(out.items) do item.Curated = true; all[item.UniqueFitID] = item end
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

-- The store over fakes: dress (wear, off, choices, choices_key), the file and the Online character.
local function store(file)
    local s = {online = true, id = 'c1', ready = true, worn = nil, key = false, wore = {}, files = {}, logged = {},
        busy = false}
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
        ready = function() return s.ready end,
        read = function(name) return s.files[name] end,
        write = function(name, text) s.files[name] = text; return true end,
        log = function(m) s.logged[#s.logged + 1] = m end})
    return s
end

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
    the_online_look_is_nil_offline_with_a_stock_suit_a_pack_fit_or_no_look = function()
        local s = store()
        s.look.tick()
        eq(s.look.worn(), nil, 'no look')
        s.worn = Look.choices(LOOK, items())
        same(s.look.worn(), LOOK, 'the curated look')
        s.online = false
        eq(s.look.worn(), nil, 'offline')
        s.online = true
        s.worn = {{fit = 'SB.CH_P_EVE_01'}}
        eq(s.look.worn(), nil, 'a stock suit')
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'AiK_CH27_14595', slots = {'Chest'}}}
        eq(s.look.worn(), nil, 'a fit not curated')
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Tee'}}
        eq(s.look.worn(), nil, 'a parts entry worn whole')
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
        eq(s.files['sbo-closet-online.txt'], 'c2\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'a stock suit clears c1')
    end,
    a_stock_hair_over_a_look_leaves_the_line = function()
        local s = store('c1\tSBO_Eve:BaseBody CI_Collar:Collar\n')
        s.look.tick()
        s.worn, s.key = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Collar', slots = {'Collar'}},
            {fit = 'SB.HR_01'}}, {}
        s.look.tick()
        eq(s.files['sbo-closet-online.txt'], 'c1\tSBO_Eve:BaseBody CI_Collar:Collar\n', 'a stock hair: c1 kept')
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
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Collar', slots = {'Collar'}}, {fit = 'SB.HR_01'}}
        says(s, {nil, 'other'}, 'a curated body with a stock hair')
        eq(s.files['sbo-closet-online.txt'], KEPT, "'other': the line kept")
        s.worn = {{fit = 'SBO_Eve', slots = {'BaseBody'}}, {fit = 'CI_Tee', slots = {'Collar'}}}
        says(s, {nil, 'other'}, 'a curated piece under another slot')
        eq(s.files['sbo-closet-online.txt'], KEPT, "'other': the line kept")
        s.online = false
        same({s.look.worn()}, {nil, 'other'}, 'offline')
        s.online = true
        s.worn = {{fit = 'SB.CH_P_EVE_01'}}
        says(s, {nil, 'none'}, 'a stock suit')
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
