-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's wiring (closet/wiring.lua) over stub parts: sbo off stops each part under a guard of its own, so a part
-- whose stop raises never skips the others. The dress refuses while SBO's own state holds EVE's body, read through its
-- modules' exports.
local run = dofile('tests/lua/closet/run.lua')
local Loader = require('main.loader')
local Link = require('core.link') -- The real one: wire stubs it for the wiring.

-- UE4SS v4.0.0 refuses each of its functions called on a coroutine thread (print in the coroutine of
-- Raised '[process_lua_function] The lua state ... has no instance inside lua_instances unordered map').
local function ue4ss(f)
    return function(...)
        local _, main = coroutine.running()
        if not main then
            error('[process_lua_function] The lua state has no instance inside lua_instances unordered map', 2)
        end
        return f(...)
    end
end

-- Each part a stub whose stop is counted; raising: the parts whose stop raises; real: the closet modules not stubbed
-- (given.rows_out: what the Rows stub gives); fields: M's fields at new (folder, VERSION).
local function wire(raising, real, fields)
    local stopped, logged, given = {}, {}, {}
    local function part(name)
        return {tick = function()
            if given.ticked then given.ticked[#given.ticked + 1] = name end
            if given.on_tick and given.on_tick[name] then given.on_tick[name]() end
        end, stop = function()
            stopped[#stopped + 1] = name
            if raising[name] then error(name .. ' raised') end
        end}
    end
    local stubs = {
        ['closet.dress'] = {new = function(o)
            given.dress = o
            local d = part('dress'); d.installed = function() end; d.choices = function() return {} end
            d.restore = fields and fields.on_dress_restore or function() end
            d.held = function() return given.held == true end
            return d
        end, usable = function(p) given.usable = p; return {path = p} end,
            path_of = function(m) return m.path end},
        ['closet.head.wear'] = {new = function(o)
            given.head = o
            local h = part('head'); h.ponytail = function() return 'SB.Ponytail_Long' end
            h.held = function() return given.head_held == true end
            h.parts_tick = function() if given.ticked then given.ticked[#given.ticked + 1] = 'head parts' end end
            return h
        end},
        ['closet.equip.studio'] = {new = function(o)
            given.studio = o
            local p = part('studio')
            given.studio_part = p
            p.show, p.forget = function() return true end, function() end
            p.lily_worn = function() end
            p.comrade_worn = function(k) return k .. '.fit' end
            return p
        end},
        ['closet.equip.list'] = {ROW_CLASS = '/Game/Row.Row_C',
            hold_row_class = function(find) given.row_held = find('/Game/Row.Row_C') or false; return false end,
            sb_row_class = function(lv)
            given.sb_lv = lv
            return given.row_cls, given.row_how, given.row_why
        end, new = function(o)
            given.list = o
            local p = part('list')
            local tick = p.tick
            given.list_part = p
            p.tick = function() return tick() end
            p.hovered, p.worn_alias = function() return nil, -1 end, function() end
            return p
        end},
        ['closet.equip.salon'] = {new = function(o)
                given.salon = o
                local p = part('salon')
                p.shown = function() return given.salon_up == true end
                p.reicon = function(...) given.reicon = {...} end
                return p
            end,
            find = function()
                given.finds = (given.finds or 0) + 1
                if given.find_why then return nil, given.find_why end
                return 'grid'
            end},
        ['closet.equip.icons'] = {new = function(o)
            given.icons = o
            return {row = function(...) given.icon_row = {...} end, waiting = function() return given.waiting or 0 end,
                page = function() given.icon_pages = (given.icon_pages or 0) + 1 end,
                placeholder = function(...) given.icon_placeholder = {...} end,
                preload_next = function(c)
                    given.icon_preloads, given.preloaded = (given.icon_preloads or 0) + 1, c
                    return false
                end,
                drop = function(file) given.dropped = file end,
                pass = function() given.passes = (given.passes or 0) + 1 end,
                path = function(file) given.pathed = file; return 'path', 'tex' end,
                frame_next = function()
                    given.framed = (given.framed or 0) + 1
                    given.waiting = given.waiting - 1
                    if given.glyphs_in then return nil, nil, nil, true end
                    return 'fit' .. given.framed, 'path', 'tex'
                end}
        end},
        ['closet.equip.rows'] = {FILTERS = {'all', 'custom'}, SLOTS = {suit = {'FullOutfit'}},
            list = function(model, kind, o)
                given.rows = {model = model, kind = kind, o = o}; return given.rows_out or {} end},
        ['closet.ui.model'] = {new = function(o)
            given.model = o
            return {whole = function(fit) return {{fit = fit}} end,
                warm = function() given.model_warms = (given.model_warms or 0) + 1; return false end}
        end},
        -- The online page the closet's pages show on: its options in given.page_opts, removes counted.
        ['ui.kit.online_page'] = {new = function(o)
            given.page_opts = o
            local function none() end
            return {build = function(m) -- Its canvas added once to the master's root, as online_page's build.
                    if not given.canvas then
                        given.canvas = {RemoveFromParent = function() given.removed = (given.removed or 0) + 1 end}
                        m.WidgetTree.RootWidget:AddChildToCanvas(given.canvas)
                    end
                    return true
                end, show = function(on) given.page_up = on end, tick = none,
                click = function() given.clicks = (given.clicks or 0) + 1 end,
                nav = function(w) given.navs = (given.navs or '') .. w .. ' ' end,
                off = function() return false end, forget = none}
        end},
        ['closet.head.stock'] = {build = function() return given.stock or {} end, env = function() end, loc_key = function() end,
            steps = function() return function() return true, {} end, {steps = 1, units = 0, slowest = 0} end},
        ['closet.pin'] = {new = function() return {} end},
        ['closet.options'] = {FILE = 'o', new = function()
            local p = part('options')
            p.release = function() given.released = (given.released or 0) + 1 end
            return p
        end},
        ['closet.presets'] = {FILE = 'p', BACKUP = 'p1', new = function(o) given.presets = o; return {} end},
        ['closet.colour'] = {FILE = 'c', new = function() return part('colour') end},
        ['closet.comrade_world'] = {characters = function(pass)
            given.world_pass = pass
            return function() return 'one walk a pass' end
        end, turns = function(pass)
            given.turn_pass = pass
            return function() return 'one comrade a pass' end
        end, new = function(o)
            given.worlds = given.worlds or {}
            given.worlds[o.kind] = o
            local w = part(o.kind .. ' world')
            w.learn = function(m) given.learnt = (given.learnt or '') .. o.kind .. '=' .. m .. ' ' end
            w.seek = function() given.sought = (given.sought or '') .. o.kind .. ' ' end
            return w
        end},
        ['closet.tints'] = {world = function(o)
            given.world_tint = o
            local p = part('world tint')
            p.unpaint = function() given.unpainted = (given.unpainted or 0) + 1 end
            return p
        end},
        ['closet.shape'] = {FILE = 's', new = function() return part('shape') end},
        ['closet.ui.probe'] = {new = function() return part('probe') end},
        ['closet.thumbs'] = {FILE = 't', new = function(o) given.thumbs = o; return part('thumbs') end},
        -- The read in steps: given.step_done ends it at the next step (a load check: given.report).
        ['closet.packs'] = {FORMAT = 7, new = function(o)
            given.packs = o
            return {scan = function() given.scans = (given.scans or 0) + 1; return given.found end,
                begin = function(check, quiet)
                    given.begun, given.check, given.quiet = (given.begun or 0) + 1, check, quiet
                end,
                step = function()
                    given.steps = (given.steps or 0) + 1
                    if given.step_done then return true, given.found or {}, given.report or {read = 1, indexed = 0, removed = 0} end
                    return false
                end,
                catalogue = function() return given.catalogue or {} end}
        end},
        ['closet.fits'] = {use = function(c) given.uses = (given.uses or 0) + 1; given.used = c end,
            use_steps = function(c) return function() given.merges = (given.merges or 0) + 1; given.stepped = c; return true end end,
            get = function(id) return ({['c.suit'] = {Slot = 'FullOutfit'}})[id] end},
        ['closet.commands'] = {new = function(o) given.commands = o; return {} end},
        ['core.pak_gate'] = {paks_of = function() end},
        ['core.link'] = {files = {read = function(path)
            local f = io.open(path, 'rb')
            if not f then return nil end
            local text = f:read('a'); f:close(); return text
        end}},
    }
    for name in pairs(real or {}) do stubs[name] = nil end
    given.dress_mod = stubs['closet.dress']
    given.fits_mod = stubs['closet.fits']
    for name, stub in pairs(stubs) do package.loaded[name] = stub end
    package.loaded['closet.wiring'] = nil
    package.loaded['closet.look'] = nil -- Real, over this wire's fits stub.
    local M = {print = ue4ss(function(m) given.printed = given.printed or {}; given.printed[#given.printed + 1] = m end)}
    for k, v in pairs(fields or {}) do M[k] = v end
    function M.guarded(name, f, ...)
        local good, why = pcall(f, ...)
        if not good then logged[#logged + 1] = name .. ': ' .. tostring(why) end
    end
    local wiring = require('closet.wiring')
    wiring.new(M)
    local on = fields and fields.slot_online -- The 250 ms pass's slot line: () -> true in Online.
    M.link = fields and fields.real_link or {store = function() end,
        saves = on and function() return on() and {slot = 'online', saves = 'online'} or {slot = 'main', saves = 'main'} end}
    M.kit = {menu_held = function() return false end}
    wiring.build.equip(M, {})
    -- Every part runs at each tick of the page (tests/lua/closet/equip/page_test.lua checks the first show's spread).
    package.loaded['closet.equip.page'].WARM = 0
    for name in pairs(stubs) do package.loaded[name] = nil end
    return M, stopped, logged, given
end

local function contains(list, x)
    for _, v in ipairs(list) do if v == x then return true end end
    return false
end

-- The Equipment page shows while paused (pause menu tab 1): one closet tick lets the salon's walk run after it.
local function arm(M, master)
    M.pause_tab = {master = function() return master or {} end}
    M.kit.paused = function() return true end
    M.pause_page = function() return 1 end
    M.closet.tick()
end

local ALL = {'dress', 'head', 'options', 'lily world', 'adam world', 'drone world', 'world tint', 'colour', 'shape', 'probe', 'thumbs', 'list', 'salon', 'studio'}

local tests = {
    -- Schizo 2026-12-16: in Online a character other than EVE worn (characters' character_look() past 0) keeps none of our
    -- Exterior tiles and SB's Nano Suit and Hair tiles locked (closet/equip/buttons.lua's eve); EVE (0) and an off
    -- characters module (its stub: nil) keep the full closet.
    our_tiles_and_sb_suit_and_hair_are_eve_only = function()
        local Real = require('closet.equip.buttons')
        local seen
        package.loaded['closet.equip.buttons'] = setmetatable({new = function(o)
            seen = o
            return setmetatable({}, {__index = function() return function() end end})
        end}, {__index = Real})
        local good, why = pcall(function()
            local M = wire({})
            local look, online = nil, true
            M.character_look = function() return look end
            M.online = function() return online end
            eq(seen.eve(), true, 'characters off: EVE')
            look = 0
            eq(seen.eve(), true, 'EVE worn')
            look = 2
            eq(seen.eve(), false, 'Raven worn in Online') eq(#seen.shown(), 0, 'Raven: none of our tiles')
            -- On a coop save Lily shows her cut of the Nano Suit picked there: its tile stays open.
            online, look = false, 11
            eq(seen.eve(), true, 'Lily worn on a coop save: the full closet')
        end)
        package.loaded['closet.equip.buttons'] = Real
        if not good then error(why, 0) end
    end,
    -- A preset is a snapshot of the dress's choices and the options, colour and shape layers: made after them, given
    -- them; the older file's copy goes to its own store.
    presets_get_every_layer = function()
        local M, _, _, given = wire({})
        eq(given.presets.colour, M.closet_colour, 'the colour layer') eq(given.presets.shape, M.closet_shape)
        eq(given.presets.options, M.closet_options) eq(given.presets.dress, M.closet)
        ok(given.presets.colour ~= nil and given.presets.shape ~= nil, 'built before the presets')
        eq(given.presets.ponytail(), 'SB.Ponytail_Long', "the head part's ponytail read")
        eq(type(given.presets.preload), 'function', 'the async route for its meshes')
    end,
    sbo_off_stops_every_part = function()
        local M, stopped, logged = wire({})
        M.closet.stop()
        same(stopped, ALL, 'every part, in order') same(logged, {}, 'nothing raised')
    end,
    a_stop_that_raises_never_skips_the_others = function()
        local M, stopped, logged = wire({dress = true, options = true})
        M.closet.stop()
        same(stopped, ALL, 'every part stopped')
        eq(#logged, 2, 'both errors logged')
        ok(logged[1]:find('^closet: .*dress raised'), logged[1])
        ok(logged[2]:find('^closet options: .*options raised'), logged[2])
    end,
    -- The bike ride (the runtime's riding), the Doro look, the rifle out, an emote, a sbo wear suit (eve/wear.lua's
    -- worn() leaves a hair alone out): each one's key (closet.refused) and its words, for the dress. Off modules' stubs
    -- hold nothing.
    sbo_state_that_holds_her_body_refuses = function()
        local M, _, _, given = wire({})
        M.riding = function() return false end
        M.doro, M.gun, M.emote, M.wear = Loader.STUB, Loader.STUB, Loader.STUB, Loader.STUB
        eq(given.dress.busy(), nil, 'off modules hold nothing')
        local on = {}
        M.riding = function() return on.bike end
        M.doro = {active = function() return on.doro end}
        M.gun = {out = function() return on.rifle end}
        M.emote = {active = function() return on.emote end}
        M.wear = {worn = function() return on.wear end}
        eq(given.dress.busy(), nil, 'none on')
        for _, key in ipairs({'bike', 'doro', 'rifle', 'emote', 'wear'}) do
            on = {[key] = true}
            local got, why = given.dress.busy()
            eq(got, key, key) eq(type(why), 'string', key .. ': its words')
            if key == 'wear' then ok(why:find('sbo wear off suit', 1, true), why) end
        end
    end,
    -- The SBO menu's Closet row (M.closet_open, ui/kit/hub_online.lua's has.closet): shown answers true while the closet
    -- is on and nil once sbo off's M.closet.stop ran, so the row goes.
    closet_open_is_exported = function()
        local M = wire({})
        eq(M.closet_open.shown(), true, 'closet on: the row shows')
        ok(contains(require('closet.wiring').exports, 'closet_open'), 'listed in exports')
        M.closet.stop()
        eq(M.closet_open.shown(), nil, 'stopped: no row')
    end,
    -- The F5 Closet tab is gone: the Closet row opens the pause menu's Equipment page instead.
    no_closet_tab = function()
        local M = wire({})
        eq(M.closet_tab, nil, 'no Closet tab after new')
        ok(not contains(require('closet.wiring').exports, 'closet_tab'), 'not in exports')
    end,
    -- The old F5 Closet screen is gone: no closet_menu export.
    no_closet_menu = function()
        local M = wire({})
        eq(M.closet_menu, nil, 'no closet menu after new')
        ok(not contains(require('closet.wiring').exports, 'closet_menu'), 'not in exports')
    end,
    -- The pack catalogue is read in steps from the first closet tick. The Equipment page that
    -- shows before the read ended reads it at once (our rows list the packs' outfits), once.
    the_equipment_page_reads_the_packs_once = function()
        local M, _, _, given = wire({})
        eq(given.scans, nil, 'no scan at new') eq(given.begun, nil, 'no read at new')
        arm(M)
        eq(given.begun, 1, 'the first tick begins the read') eq(given.steps, 1, 'one step')
        eq(given.scans, 1, 'the Equipment page: the read ended at once')
        M.closet.tick()
        eq(given.scans, 1, 'not again') eq(given.steps, 1, 'no more steps')
    end,
    -- The dress's restore and the world Lily wait (false) while the read goes on; at its end in a world the stock is
    -- read and the catalogue merged, then they get true. A kept look with no stock piece (packs(true, true)) gets true
    -- a pass after the packs alone are merged, before the stock. Each later rise of our HUD (a save load) begins the
    -- load check.
    the_packs_read_in_steps_then_a_load_check_at_each_load = function()
        local M, _, _, given = wire({})
        eq(given.dress.packs(true), false, 'the restore waits') eq(given.begun, 1, 'its ask begins the read')
        M.closet.tick()
        eq(given.dress.packs(true), false, 'still going') eq(given.steps, 1)
        eq(given.dress.packs(true, true), false, 'a packs-only look waits for the packs too')
        given.step_done = true
        M.closet.tick()
        eq(given.dress.packs(true, true), false, 'the packs read, their merge at the next pass')
        local early = nil
        given.on_tick = {dress = function() early = given.dress.packs(true, true) end}
        M.closet.tick()
        given.on_tick = nil
        eq(given.merges, 1, 'the packs merged alone') eq(early, false, 'no restore in their merge pass')
        eq(given.dress.packs(true, true), true, 'a packs-only look goes on before the stock')
        eq(given.dress.packs(true), false, 'a look with a stock piece waits for the stock, which waits for a world')
        M.hud_shown = true
        M.closet.tick()
        eq(given.dress.packs(true), false, 'the preload in a world, the read at the next pass')
        M.closet.tick()
        eq(given.dress.packs(true), false, 'the stock read in a world, the merge at the next pass')
        -- Measured in game (the merge and the restore's preload ask in one 22 ms pass): the merge in steps
        -- (Fits.use_steps); the dress's wait in the pass the merge ended gets false, the next call true.
        local in_pass = nil
        given.on_tick = {dress = function() in_pass = given.dress.packs(true) end}
        M.closet.tick()
        given.on_tick = nil
        eq(given.merges, 2, 'merged in steps, with the stock') eq(in_pass, false, 'no restore in the merge pass')
        ok(given.printed[#given.printed]:find('closet packs: merged in 1 pass(es)', 1, true))
        eq(given.dress.packs(true), true, 'merged in a world') eq(given.scans, nil, 'never read at once')
        -- Survival Protocol's run of 8 Dec 2026 ('closet pass: 210.0 ms ... packs 208.0' mid-fight): a load check that
        -- removed a pack merged at once in its last step's pass. It merges in steps, from the next pass.
        given.report = {read = 0, indexed = 0, removed = 1}
        local merges = given.merges
        M.hud_shown = false
        M.closet.tick()
        M.hud_shown = true
        M.closet.tick()
        eq(given.begun, 2, 'a load: the check begun') eq(given.check, true, 'as the load check')
        eq(given.uses, nil, 'never merged at once') eq(given.merges, merges, 'not in the last pass of the check')
        M.closet.tick()
        eq(given.merges, merges + 1, 'merged in steps after the check')
        eq(given.dress.packs(true), true, 'the catalogue stays while the check goes on')
        ok(given.packs.size, 'the loader can size a pack')
        -- The restore's async preload route; with no EVE (no controller here) none, worn at once.
        eq(given.dress.preload({'/Game/X.X'}), nil, 'no EVE: no preload')
    end,
    -- Game check of 8 Dec 2026 (17:32: a stock-only look worn 18.9 s after the world): the stock read kept in
    -- closet-stock.txt is merged with the packs at the title, so a waiting restore goes on then. The live read in the
    -- world still runs. Its items are written to the file.
    the_kept_stock_lets_a_stock_look_go_on_before_the_world = function()
        local dir = os.getenv('TEMP') or os.getenv('TMP') or '.'
        local file = dir .. '\\closet-stock.txt'
        local Index = require('closet.cache.index')
        local f = assert(io.open(file, 'wb'))
        f:write('sbo-closet-stock 1\n' .. Index.encode({['SB.X'] = {UniqueFitID = 'SB.X', DisplayName = 'X'}}))
        f:close()
        local M, _, _, given = wire({}, nil, {folder = dir})
        eq(given.dress.packs(true), false, 'the restore waits')
        M.closet.tick()
        given.step_done = true
        M.closet.tick()
        M.closet.tick()
        eq(given.dress.packs(true), true, 'the kept stock: a stock look goes on at the title')
        local said = false
        for _, l in ipairs(given.printed or {}) do said = said or l:find('1 item(s) from closet-stock.txt', 1, true) end
        ok(said, 'the line said')
        M.hud_shown = true
        for _ = 1, 8 do M.closet.tick() end
        local text = assert(io.open(file, 'rb')):read('a')
        eq(text, 'sbo-closet-stock 1\n{}', 'the live read kept for the next launch')
        os.remove(file)
    end,
    -- Measured in game ('s coroutine stopped: UE4SS refused print on its thread, each of its calls
    -- there raised, the tables were never read): the stock read runs Stock.steps' units on the game thread, one 5 ms
    -- load a pass at most, the merge in a pass of its own, then the restore gets true. The fake engine and print raise
    -- on a coroutine thread, as UE4SS does.
    the_stock_read_runs_in_steps_with_no_coroutine = function()
        local Stock = require('closet.head.stock')
        local env_of = Stock.env
        local loads, per_pass = 0, {}
        local function name(x) return {ToString = ue4ss(function() return x end)} end
        local function dt(rows)
            return {ForEachRow = ue4ss(function(_, fn) for _, k in ipairs(rows.order) do fn(name(k)) end end),
                FindRow = ue4ss(function(_, k) return rows[k] end)}
        end
        local tables = {
            [Stock.TABLES[1]] = dt({order = {'Hair_001'}, Hair_001 = {Category = 21, Name = name('Hair one'),
                EquipmentAlias = name('Hair_001_Part1'), EquipmentAlias2 = name('None')}}),
            [Stock.TABLES[2]] = dt({order = {'Hair_001_Part1'}, Hair_001_Part1 = {Type = 5,
                MountingResourcePath = name('/Game/A/H.H'), AnimAssetPath = name('None'),
                MaterialGroup = name('EM_H'), bUseHidePonytail = false}}),
            [Stock.TABLES[3]] = dt({order = {'EM_H_V0'}, EM_H_V0 = {Group = name('EM_H'), VariationIndex = 0,
                MaterialIndex = 0, MaterialAssetPath = name('/Game/A/MI_H.MI_H')}}),
        }
        local routes = {}
        Stock.env = function(log, _, async)
            routes[#routes + 1] = async or false
            return {log = log, find = ue4ss(function(p) return tables[p] end),
                text = ue4ss(function(v) if type(v) == 'string' then return nil end return v:ToString() end),
                load = ue4ss(function()
                    local t = os.clock()
                    while os.clock() - t < 0.005 do end -- A load of 5 ms (none gives an object).
                    loads = loads + 1
                end)}
        end
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true})
            given.step_done = true
            M.closet.tick()
            M.hud_shown = true
            for i = 1, 40 do
                local before = loads
                M.closet.tick()
                per_pass[i] = loads - before
                if given.dress.packs(true) then break end
            end
            eq(given.dress.packs(true), true, 'merged')
            for i, n in ipairs(per_pass) do ok(n <= 1, 'pass ' .. i .. ': ' .. n .. ' loads') end
            eq(loads, 9, "the hair's material, the face mesh, the cut hairs' 7 materials")
            eq(per_pass[#per_pass], 0, 'the merge in a pass of its own')
            local said, items = 0, nil
            for _, l in ipairs(given.printed or {}) do
                ok(not l:find('stopped', 1, true), l)
                local n = l:match('stock: read in %d+ ms: 0 find%(s%) through object_at, 0 by the walk, '
                    .. '(%d+) item%(s%), in %d+ pass%(es%) of %d+ unit%(s%), the longest %d+ ms, the '
                    .. 'slowest unit %d+ ms %(%a+%) %(no coroutine%)')
                if n then said, items = said + 1, tonumber(n) end
            end
            eq(said, 1, 'one line with the passes and units')
            ok(items and items > 3, 'the stock hair, the stock ponytails, the cut hairs: ' .. tostring(items))
            -- The read in steps asks a path gone since its preload async again (no EVE here: none).
            eq(#routes, 1, 'one env for the read')
            local r = routes[1]
            ok(r and type(r.ask) == 'function' and type(r.loaded) == 'function' and r.wait > 0, 'its async route')
            eq(r.loaded('/Game/X.X'), nil, 'no pawn for the soft path: cannot be told')
            local again = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('; 0 path(s) gone since the preload asked async again, the slowest unit on ', 1, true) then
                    again = again + 1
                end
            end
            eq(again, 1, 'the line says how many were asked again')
            same(logged, {}, 'no part raised')
        end)
        Stock.env = env_of
        ok(good, why)
    end,
    -- Measured in game (an install's new mod version made closet-index.txt another version's, 155
    -- packs parsed again): the index is keyed by the pack parser's format (closet/packs.lua's Packs.FORMAT), never by
    -- the mod's version.
    the_index_is_keyed_by_the_parser_format = function()
        local was = package.loaded['closet.cache.index']
        local made
        package.loaded['closet.cache.index'] = {new = function(o) made = o; return {} end, write_file = function() end}
        local good, why = pcall(function()
            local _, _, _, given = wire({}, nil, {folder = 'MOD', VERSION = '9.9.9'})
            ok(made, 'an index with a folder')
            eq(made.version, 'parser 7', "the stub's Packs.FORMAT")
            -- The closet's own sidecars ship in its Scripts (Ruling 16 of the mix and match plan).
            eq(given.packs.compat, 'MOD\\Scripts\\closet\\compat', 'the compat folder')
            eq(given.packs.curated, 'MOD\\Scripts\\closet\\curated', "SBO's curated catalogue")
        end)
        package.loaded['closet.cache.index'] = was
        ok(good, why)
    end,
    -- Measured in game ('stock 90.0, packs 92.0' in the pass of the preload's last poll, the read's first step
    -- added to it): the read's first step comes a pass after the preload ended; a load in between asks the preload
    -- again.
    the_stock_read_begins_a_pass_after_the_preload = function()
        local was = package.loaded['closet.head.stock']
        local steps = 0
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function()
                return function() steps = steps + 1; return steps >= 2, {} end, {steps = steps, units = 1, slowest = 0}
            end}
        local good, why = pcall(function()
            local M, _, _, given = wire({}, {['closet.head.stock'] = true})
            given.step_done = true
            M.closet.tick()
            M.closet.tick() -- The packs merged alone first.
            M.hud_shown = true
            M.closet.tick()
            eq(steps, 0, 'the preload ended (no route here): no read in its pass')
            M.closet.tick()
            eq(steps, 1, 'the read a pass after')
            M.hud_shown = false
            M.closet.tick()
            M.hud_shown = true
            M.closet.tick()
            eq(steps, 1, 'a load between: the preload again first')
            M.closet.tick()
            eq(steps, 2, 'then the read')
            local said = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('closet stock: the read begins a pass after the preload ended', 1, true) then
                    said = said + 1
                end
            end
            eq(said, 2, 'said at each preload end')
        end)
        package.loaded['closet.head.stock'] = was
        ok(good, why)
    end,
    -- Review of 01c37afe: the stock read's env finds through core/unreal.lua's object_at (the soft path, a name-hash
    -- find), the walk (StaticFindObject) only where object_at cannot tell; one line gives the read's time and routes.
    the_stock_read_finds_by_the_soft_path = function()
        local U = require('core.unreal')
        local object_at, walk = U.object_at, StaticFindObject
        local asks, walks = {}, 0
        U.object_at = function(p) asks[#asks + 1] = p; return 'in memory', true end
        StaticFindObject = function() walks = walks + 1 end
        local was = package.loaded['closet.head.stock']
        local find
        package.loaded['closet.head.stock'] = {env = function(_, f) find = f; return {} end,
            build = function() eq(find('/Game/X.X'), 'in memory'); return {} end, loc_key = function() end,
            steps = function()
                return function() eq(find('/Game/X.X'), 'in memory'); return true, {} end, {steps = 1, units = 1,
                    slowest = 0}
            end}
        local good, why = pcall(function()
            local M, _, _, given = wire({}, {['closet.head.stock'] = true})
            given.step_done = true
            M.closet.tick()
            M.closet.tick() -- The packs merged alone first.
            M.hud_shown = true
            M.closet.tick()
            M.closet.tick()
            same(asks, {'/Game/X.X'}, 'found by object_at') eq(walks, 0, 'no walk')
            U.object_at = function() return nil, nil end -- No pawn for its proof yet.
            find('/Game/Y.Y')
            eq(walks, 1, 'object_at cannot tell: the walk')
            local said = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('stock: read in %d+ ms: 1 find%(s%) through object_at, 0 by the walk') then
                    said = said + 1
                end
            end
            eq(said, 1, 'one line with the time and routes')
        end)
        U.object_at, StaticFindObject = object_at, walk
        package.loaded['closet.head.stock'] = was
        ok(good, why)
    end,
    -- Review of PR 65: the SetSkeletalMesh post-hook had no test. It asks the dress about EVE's body only, with the set
    -- mesh's path, then puts the look back through ExecuteInGameThread.
    the_body_hook_asks_the_dress_for_her_body_only = function()
        local U = require('core.unreal')
        local controller, register, run_on = U.controller, RegisterHook, ExecuteInGameThread
        local hooks, queued, asked, outs = {}, {}, {}, 0
        RegisterHook = function(path, f) hooks[path] = f end
        ExecuteInGameThread = function(f) queued[#queued + 1] = f end
        local function uobj(address, name)
            return {type = function() return 'UObject' end, IsValid = function() return true end,
                GetAddress = function() return address end, GetFullName = function() return name end}
        end
        local body, other = uobj(1, 'SkeletalMeshComponent /Game/P.EVE:Mesh'), uobj(3, 'X /Game/P.EVE:Other')
        local pawn = uobj(2, 'EVE /Game/P.EVE')
        pawn.Mesh = body
        U.controller = function() return {K2_GetPawn = function() return pawn end} end
        local good, why = pcall(function()
            local M = wire({})
            M.off_modules, M.hud_shown = {}, true
            M.closet.wanted = function(path) asked[#asked + 1] = path; return true end
            M.closet.outside = function() outs = outs + 1 end
            local hook = hooks['/Script/Engine.SkinnedMeshComponent:SetSkeletalMesh']
            ok(hook, 'registered')
            local mesh = {get = function() return uobj(9, 'SkeletalMesh /Game/Mods/V1.v1') end}
            hook({get = function() return body end}, mesh)
            same(asked, {'/Game/Mods/V1.v1'}, 'her body: the set mesh\'s path asked')
            eq(#queued, 1, 'put back on the game thread') eq(outs, 0, 'not in the hook')
            queued[1]()
            eq(outs, 1, 'outside() ran')
            hook({get = function() return other end}, mesh)
            eq(#asked, 1, 'another component: not asked')
            M.off_modules.closet = true
            hook({get = function() return body end}, mesh)
            eq(#asked, 1, 'closet off: not asked') eq(#queued, 1)
        end)
        U.controller, RegisterHook, ExecuteInGameThread = controller, register, run_on
        ok(good, why)
    end,
    -- tests/lua/main/session_ui_test.lua (the boot read's 'no pack list' line in the first frame of a Lua load): the boot
    -- read is quiet. The first page or wear that needs the catalogue reads it again at once with one line; a wait never.
    the_boot_read_with_no_pack_list_reads_again_at_the_first_page = function()
        local M, _, _, given = wire({})
        M.closet.tick()
        eq(given.begun, 1) eq(given.quiet, true, 'the boot read of the first pass is quiet')
        M, _, _, given = wire({})
        given.step_done, given.report = true, {read = 0, indexed = 0, removed = 0, why = 'no pack list'}
        eq(given.dress.packs(true), false, 'the restore waits')
        eq(given.quiet, true, "the boot read of the restore's wait is quiet")
        M.closet.tick()
        M.hud_shown = true
        -- The packs' merge, the stock's preload, its read, the merge.
        for _ = 1, 4 do M.closet.tick() end
        eq(given.dress.packs(true), true, 'merged') eq(given.scans, nil, 'a wait reads nothing again')
        M.closet_packs.once()
        eq(given.scans, 1, 'the first page reads the packs again')
        local said = 0
        for _, l in ipairs(given.printed or {}) do
            if l:find('closet packs: the boot read found no pack list (the DLL lists the packs at its start): read '
                .. 'again at once', 1, true) then said = said + 1 end
        end
        eq(said, 1, 'one line')
        M.closet_packs.once()
        eq(given.scans, 1, 'once a Lua load')
    end,
    -- tests/lua/main/idle_test.lua (26 StaticFindObject calls in an idle world with no pawn): with no EVE the stock read
    -- waits. No probe, no read, no walk and no line until she comes; then the preload begins with one line on the wait.
    the_stock_read_waits_for_eve_in_a_world = function()
        local U = require('core.unreal')
        local controller, walk = U.controller, StaticFindObject
        local stock, studio = package.loaded['closet.head.stock'], package.loaded['closet.equip.studio']
        local pawn, walks, probes, preloads, reads = nil, 0, 0, 0, 0
        local pc = {K2_GetPawn = function() return pawn end}
        U.controller = function() return pc end
        StaticFindObject = function() walks = walks + 1 end
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function(_, o)
                if o and o.mode == 'wanted' then probes = probes + 1; return function() return true, {} end end
                return function() reads = reads + 1; return true, {} end, {steps = 1, units = 1, slowest = 0}
            end,
            preload = function() preloads = preloads + 1; return function() return true end end}
        package.loaded['closet.equip.studio'] = {load_async = function() end, done_loading = function() return true end,
            new = function()
                local function none() end
                return {tick = none, stop = none, show = function() return true end, forget = none, lily_worn = none,
                    comrade_worn = function(k) return k .. '.fit' end}
            end}
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true, ['closet.equip.studio'] = true})
            given.step_done = true
            M.closet.tick()
            M.hud_shown = true
            for _ = 1, 4 do M.closet.tick() end
            eq(probes, 0, 'no probe') eq(preloads, 0, 'no preload') eq(reads, 0, 'no read') eq(walks, 0, 'no walk')
            for _, l in ipairs(given.printed or {}) do ok(not l:find('closet stock', 1, true), l) end
            eq(given.dress.packs(true), false, 'the restore waits with the read')
            pawn = {type = function() return 'UObject' end, IsValid = function() return true end}
            M.closet.tick()
            eq(probes, 1, 'EVE: the probe') eq(preloads, 1, 'EVE: the preload')
            local said = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('closet stock: the read waited %d+%.%d s for EVE in this world %(no walk without her pawn%)')
                then said = said + 1 end
            end
            eq(said, 1, 'one line on the wait')
            M.closet.tick()
            M.closet.tick()
            eq(reads, 1, 'then the read')
            same(logged, {}, 'no part raised')
        end)
        U.controller, StaticFindObject = controller, walk
        package.loaded['closet.head.stock'], package.loaded['closet.equip.studio'] = stock, studio
        ok(good, why)
    end,
    -- Review (one key icon the game lacks held its preload 5 s): the look's async
    -- preload (the restore's, the key icons') gives Stock.preload o.late: closet/equip/studio.lua's Studio.late over its
    -- find (object_at, no walk). The poll goes past a path not in after its wait; nothing loads it.
    the_look_preload_goes_past_a_late_path = function()
        local U = require('core.unreal')
        package.loaded['closet.head.stock'] = nil
        local Real = require('closet.head.stock')
        local saved = {U.controller, U.object_at, StaticFindObject, LoadAsset}
        local stock, studio = package.loaded['closet.head.stock'], package.loaded['closet.equip.studio']
        local pawn = {type = function() return 'UObject' end, IsValid = function() return true end}
        local pc = {K2_GetPawn = function() return pawn end}
        local mem, lates, walks, loads = {}, {}, 0, 0
        U.controller = function() return pc end
        U.object_at = function(p, ctx) if ctx == pc then return mem[p], true end end -- The soft path, proven.
        StaticFindObject = function() walks = walks + 1 end
        LoadAsset = function() loads = loads + 1 end
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function() return function() return true, {} end, {steps = 1, units = 1, slowest = 0} end,
            preload = Real.preload}
        package.loaded['closet.equip.studio'] = {done_loading = function() return true end,
            load_async = function(p) if p == '/Game/B.B' then mem[p] = {} end end, -- '/Game/A.A' never comes in.
            late = function(p, _, find) lates[#lates + 1] = p; return find(p) == nil end,
            new = function()
                local function none() end
                return {tick = none, stop = none, show = function() return true end, forget = none, lily_worn = none,
                    comrade_worn = function(k) return k .. '.fit' end}
            end}
        local good, why = pcall(function()
            local _, _, logged, given = wire({}, {['closet.head.stock'] = true, ['closet.equip.studio'] = true})
            local step = given.dress.preload({'/Game/A.A', '/Game/B.B'})
            eq(type(step), 'function', 'EVE: an async preload')
            local ended = false
            for _ = 1, 10 do if step() then ended = true; break end end
            ok(ended, 'ended at once past the late path') same(lates, {'/Game/A.A'}, 'its verdict through Studio.late')
            eq(walks, 0, 'no StaticFindObject') eq(loads, 0, 'no LoadAsset')
            local said = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('closet restore: 1 of 2 path(s) in after ', 1, true) and l:find(' ms, 1 not in after their '
                    .. 'wait: found once in, never loaded on the game thread', 1, true) then said = said + 1 end
            end
            eq(said, 1, 'its line')
            same(logged, {}, 'no part raised')
        end)
        U.controller, U.object_at, StaticFindObject, LoadAsset = table.unpack(saved)
        package.loaded['closet.head.stock'], package.loaded['closet.equip.studio'] = stock, studio
        if not good then error(why, 0) end
    end,
    -- Game check (6 Dec 2026: a CNS face in Dress.LATE since +1.4 s asked again at +17 s, the look worn 21 ms later
    -- without it): a path in Dress.LATE asked again is waited for again, not judged late at its first poll.
    the_look_preload_waits_again_for_a_late_path = function()
        local U = require('core.unreal')
        package.loaded['closet.head.stock'] = nil
        local Real = require('closet.head.stock')
        local saved = {U.controller, U.object_at, StaticFindObject, LoadAsset}
        local stock, studio = package.loaded['closet.head.stock'], package.loaded['closet.equip.studio']
        local pawn = {type = function() return 'UObject' end, IsValid = function() return true end}
        local pc = {K2_GetPawn = function() return pawn end}
        local polls, lates = 0, {}
        U.controller = function() return pc end
        U.object_at = function(p, ctx)
            if ctx ~= pc then return end
            if p == '/Game/A.A' then
                polls = polls + 1
                return polls > 3 and {} or nil, true -- In at its fourth find (the probe's, then the polls).
            end
            return nil, true
        end
        StaticFindObject = function() end
        LoadAsset = function() end
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function() return function() return true, {} end, {steps = 1, units = 1, slowest = 0} end,
            preload = Real.preload}
        package.loaded['closet.equip.studio'] = {done_loading = function() return true end,
            load_async = function() end,
            late = function(p, _, find) lates[#lates + 1] = p; return find(p) == nil end,
            new = function()
                local function none() end
                return {tick = none, stop = none, show = function() return true end, forget = none, lily_worn = none,
                    comrade_worn = function(k) return k .. '.fit' end}
            end}
        local Dress = require('closet.dress')
        local good, why = pcall(function()
            local _, _, logged, given = wire({}, {['closet.head.stock'] = true, ['closet.equip.studio'] = true})
            Dress = require('closet.dress') -- The wiring's.
            Dress.LATE['/Game/A.A'] = true -- Not in after an earlier wait.
            local step = given.dress.preload({'/Game/A.A'}, nil, true) -- The restore's ask again.
            eq(type(step), 'function', 'EVE: an async preload')
            local ended = false
            for _ = 1, 20 do if step() then ended = true; break end end
            ok(ended, 'ended') same(lates, {}, 'never judged late: it came in within its wait')
            -- Another preload (mix again, the head part's, the key icons) goes past it at once, as before.
            polls = -1000 -- Never in.
            step = given.dress.preload({'/Game/A.A'}, 'closet mix again')
            ended = false
            for _ = 1, 5 do if step() then ended = true; break end end
            ok(ended, 'ended at once') same(lates, {'/Game/A.A'}, 'judged late at its first poll')
            local said = 0
            for _, l in ipairs(given.printed or {}) do
                if l:find('closet restore: 1 path(s) in after ', 1, true) then said = said + 1 end
            end
            eq(said, 1, 'in')
            same(logged, {}, 'no part raised')
        end)
        Dress.LATE['/Game/A.A'] = nil
        U.controller, U.object_at, StaticFindObject, LoadAsset = table.unpack(saved)
        package.loaded['closet.head.stock'], package.loaded['closet.equip.studio'] = stock, studio
        if not good then error(why, 0) end
    end,
    -- Review of 083f44eb (tests/lua/main/idle_test.lua: 10 StaticFindObject calls at the title, one a key icon, each
    -- with a LoadAsset on a miss): the hints' key icons load in a world once the catalogue is in, asked async with EVE
    -- as world context, then held one a pass, each found through object_at's soft path (the Image class too). Nothing
    -- at the title or in a world without EVE. No StaticFindObject, no LoadAsset (about 55 ms in a
    -- world is a frame over 16 ms in play). Issue 161: then SB's key image table and the pad glyphs' PlayStation
    -- textures it names, the same way.
    the_key_icons_load_async_in_a_world_and_are_held_through_the_soft_path = function()
        local U, Hints = require('core.unreal'), require('closet.equip.hints')
        package.loaded['closet.head.stock'] = nil
        local Real = require('closet.head.stock')
        local saved = {U.controller, U.object_at, StaticFindObject, LoadAsset, StaticConstructObject, FName, Hints.new}
        local stock, studio = package.loaded['closet.head.stock'], package.loaded['closet.equip.studio']
        local pawn, walks, loads, asked, calls, built, mem = nil, 0, 0, {}, {}, {}, {}
        local function obj(name, extra)
            local o = {type = function() return 'UObject' end, IsValid = function() return true end,
                GetFullName = function() return name end, GetOuter = function() return 'outer' end}
            for k, v in pairs(extra or {}) do o[k] = v end
            return o
        end
        local pc = {K2_GetPawn = function() return pawn end}
        local IMAGE = obj('Class /Script/UMG.Image')
        mem['/Script/UMG.Image'] = IMAGE
        mem[Hints.INPUT] = obj('InputSettings', {ActionMappings = {
            {ActionName = 'UI_FaceButton_Bottom', Key = {KeyName = 'Gamepad_FaceButton_Bottom'}},
            {ActionName = 'UI_SpecialLeft', Key = {KeyName = 'Gamepad_Special_Left'}}}})
        local DS = '/Game/Art/UI/Texture/Interaction/DualSense/KeyIcon_DualSense_'
        local rows = {Default_PS5_Gamepad_FaceButton_Bottom = {AssetPath = "Texture2D'" .. DS .. "Bottom.Bottom'"},
            Default_PS5_Gamepad_Special_Left = {AssetPath = "Texture2D'" .. DS .. "Left.Left'"}}
        U.controller = function() return pc end
        U.object_at = function(p, ctx) if ctx == pc then return mem[p], true end end -- The soft path, proven.
        StaticFindObject = function() walks = walks + 1 end
        LoadAsset = function() loads = loads + 1 end
        FName = function(n) return n end
        StaticConstructObject = function(cls)
            built[#built + 1] = cls
            return obj('Image', {SetBrushFromTexture = function() end})
        end
        Hints.new = function(o)
            local h = saved[7](o)
            local next = h.preload_next
            h.preload_next = function(find) calls[#calls + 1] = find or false; return next(find) end
            return h
        end
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function(_, o)
                if o and o.mode == 'wanted' then return function() return true, {} end end
                return function() return true, {} end, {steps = 1, units = 1, slowest = 0}
            end,
            preload = Real.preload}
        package.loaded['closet.equip.studio'] = {done_loading = function() return true end,
            load_async = function(p, a) -- Loaded at once, EVE the world context.
                ok(a == pawn, 'EVE as world context')
                asked[#asked + 1] = p
                mem[p] = obj('Texture2D ' .. p, p == Hints.KEY_IMAGES
                    and {FindRow = function(_, k) return rows[k] end} or nil)
            end,
            new = function()
                local function none() end
                return {tick = none, stop = none, show = function() return true end, forget = none, lily_worn = none,
                    comrade_worn = function(k) return k .. '.fit' end}
            end}
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true, ['closet.equip.studio'] = true})
            given.step_done = true
            M.at_title = true
            for _ = 1, 5 do M.closet.tick() end
            eq(#calls, 0, 'nothing at the title') eq(#asked, 0, 'no ask at the title')
            eq(given.model_warms, nil, 'no curated warm at the title')
            ok((given.icon_preloads or 0) > 0, "the title's framed squares go on")
            M.at_title, M.hud_shown = false, true
            for _ = 1, 5 do M.closet.tick() end
            eq(#calls, 0, 'no EVE: nothing') eq(#asked, 0, 'no EVE: no ask')
            pawn = obj('EVE')
            for _ = 1, 40 do M.closet.tick() end
            eq(#asked, #Hints.KEYS + 4, "each key icon asked async, then the table and its pad glyphs, then SB's row class")
            eq(asked[1], Hints.key_path(Hints.KEYS[1]))
            same({table.unpack(asked, #Hints.KEYS + 1)}, {Hints.KEY_IMAGES, DS .. 'Bottom.Bottom', DS .. 'Left.Left',
                '/Game/Row.Row_C'})
            ok(given.row_held == mem['/Game/Row.Row_C'], "SB's row class held, found through the soft path")
            eq(#calls, #Hints.KEYS, 'then one held a pass')
            for _, f in ipairs(calls) do eq(type(f), 'function', 'found through the find given') end
            eq(#built, #Hints.KEYS + 2, 'each held, the pad glyphs too') ok(built[1] == IMAGE, 'the Image class through the soft path')
            eq(walks, 0, 'no StaticFindObject') eq(loads, 0, 'no LoadAsset')
            local said = false
            for _, l in ipairs(given.printed or {}) do
                if l:find(('equip hints: key icons preloaded: %d of %d in %%d+ ms, one a frame, found by their soft path '
                    .. 'after an async load in a world'):format(#Hints.KEYS, #Hints.KEYS)) then
                    said = true
                end
            end
            ok(said, 'one line at the end')
            -- Game test of 86a9b4bcb: the curated meshes are asked async in a world (closet/ui/model.lua's warm) after
            -- the key icons, its list reads dress's cached answer (known).
            ok((given.model_warms or 0) > 0, 'the curated warm runs in a world')
            ok(given.model.known == M.closet.known, "the model reads dress's known")
            eq(type(given.model.preload), 'function', 'and asks through the async route')
            same(logged, {}, 'no part raised')
        end)
        U.controller, U.object_at, StaticFindObject, LoadAsset, StaticConstructObject, FName, Hints.new = table.unpack(saved)
        package.loaded['closet.head.stock'], package.loaded['closet.equip.studio'] = stock, studio
        if not good then error(why, 0) end
    end,
    -- The Equipment page (the pause menu's tab 1, M.pause_page) opens the head, dress and thumbs gates while paused;
    -- another tab, or no export (nil and why), keeps them shut.
    paused_gates_open_on_the_equipment_page = function()
        local M, _, _, given = wire({})
        M.kit.paused = function() return true end
        M.pause_page = function() return 1 end
        eq(given.head.paused(), false, 'head') eq(given.dress.paused(), false, 'dress')
        eq(given.thumbs.paused(), false, 'thumbs')
        M.pause_page = function() return 2 end
        eq(given.head.paused(), true, 'head on tab 2') eq(given.dress.paused(), true) eq(given.thumbs.paused(), true)
        M.pause_page = function() return nil, 'no export' end
        eq(given.head.paused(), true, 'head without the export') eq(given.dress.paused(), true)
        eq(given.thumbs.paused(), true)
        M.pause_page = nil
        eq(given.dress.paused(), true, 'no pause_page at all')
        -- A game menu held while the world runs (no_pause: kit.menu_held) closes the gates as the pause does.
        M.kit.paused = function() return false end
        eq(given.dress.paused(), false, 'no pause, no menu')
        M.kit.menu_held = function() return true end
        eq(given.head.paused(), true, 'a menu held') eq(given.dress.paused(), true) eq(given.thumbs.paused(), true)
    end,
    -- Task 10: sbo closet thumbs' run from Make preview pictures (menu=true) on the Equipment page is not refused for
    -- the pause (closet/thumbs.lua's 'screen' wait reads the wiring's paused); on another tab it is. The real
    -- closet/thumbs.lua over the options the wiring gave, with a folder and no EVE (its next wait: loading).
    thumbs_run_on_the_equipment_page = function()
        local M, _, _, given = wire({})
        package.loaded['closet.thumbs'] = nil
        local helpers = package.loaded.UEHelpers
        package.loaded.UEHelpers = helpers or {GetPlayer = function() return nil end} -- core/player.lua's require.
        local o = {folder = 'F', her = function() return nil end}
        for k, v in pairs(given.thumbs) do if o[k] == nil then o[k] = v end end
        local thumbs = require('closet.thumbs').new(o)
        M.kit.paused, M.hud_shown = function() return true end, true
        M.pause_page = function() return 1 end
        local good, why = thumbs.run(false, nil, true)
        eq(good, false) ok(not why:find('paused', 1, true), why) ok(why:find('not in the world', 1, true), why)
        M.pause_page = function() return 2 end
        good, why = thumbs.run(false, nil, true)
        eq(good, false) eq(why, 'closet thumbs: not while the game is paused or shows a screen')
        package.loaded['closet.thumbs'], package.loaded.UEHelpers = nil, helpers
    end,
    -- Measured in game ('world tint 7.0' on the title, the title's EVE read and painted): the world
    -- tint ticks in a world only; its wait is said once.
    the_world_tint_waits_for_a_world = function()
        local M, _, _, given = wire({})
        given.ticked = {}
        M.closet.tick() M.closet.tick()
        ok(not contains(given.ticked, 'world tint'), 'not at the title')
        local said = 0
        for _, l in ipairs(given.printed or {}) do
            if l:find('closet world tint: waits for a world', 1, true) then said = said + 1 end
        end
        eq(said, 1, 'said once')
        M.hud_shown = true
        given.ticked = {}
        M.closet.tick()
        ok(contains(given.ticked, 'world tint'), 'in a world')
    end,
    -- The world stock paint (closet/tints.lua) paints over the dress with the colour layer's palette; the dress's
    -- unpaint reaches it before a closet body goes on.
    the_world_tint_is_wired_to_the_dress = function()
        local M, _, _, given = wire({})
        eq(given.world_tint.dress, M.closet) eq(given.world_tint.colour, M.closet_colour)
        given.dress.unpaint()
        eq(given.unpainted, 1, "the dress's unpaint is the world tint's")
        -- Each world comrade (closet/comrade_world.lua): its choice is the studio's, its palette its own, one
        -- walk a pass shared; SB's costume seen on the studio teaches it, SB's equip seeks it again.
        for _, k in ipairs({'lily', 'adam', 'drone'}) do
            local w = given.worlds[k]
            eq(w.worn(), k .. '.fit', k .. ': the studio choice') eq(w.colour, given.studio.colours[k], k .. ': its palette')
            eq(w.room(), true, k .. ': the room gate of the closet pass')
            eq(w.characters(), 'one walk a pass', k .. ': the shared walk')
            eq(w.turn(), 'one comrade a pass', k .. ':: the shared turn')
            M.hud_shown = false
            eq(w.world(), false, k .. ':: no walk outside a world')
            M.hud_shown = true
            eq(w.world(), true, k .. ': a world')
        end
        eq(type(given.world_pass), 'function', 'walked once a closet pass')
        eq(given.turn_pass, given.world_pass, 'one turn a closet pass')
        M.hud_shown = false
        eq(given.dress.world(), false, "the dress's restore waits for a world too")
        M.hud_shown = true
        eq(given.dress.world(), true, 'the dress: a world')
        given.studio.sb_mesh('adam', '/Game/A/Adam.Adam') given.studio.sb_mesh('eve', '/Game/E/E.E')
        eq(given.learnt, 'adam=/Game/A/Adam.Adam ', "the studio's costume reaches the world Adam only")
        -- characters' follower on the menu stage (M.character_stage_body) is the studio's body while it answers.
        M.character_stage_body = function(a) return a == 'studio' and 'follower' or nil end
        eq(given.studio.stage_body('studio'), 'follower') eq(given.studio.stage_body('other'), nil)
        M.character_stage_beside = function(a, mesh, mats) return {a, mesh, mats} end
        eq(table.concat(given.studio.stage_beside('studio', 'mesh', 'mats'), ' '), 'studio mesh mats')
        M.character_stage_off = function(a, empty) return a .. ' ' .. tostring(empty) end
        eq(given.studio.stage_off('studio', true), 'studio true')
        -- Each comrade (closet/equip/comrades.lua) has a palette of its own on the studio: never EVE's, never another's.
        local seen = {[given.world_tint.colour] = true}
        for _, k in ipairs({'lily', 'adam', 'drone'}) do
            local c = given.studio.colours[k]
            ok(c and not seen[c], k .. ': its own palette') seen[c or k] = true
        end
    end,
    -- The studio part (closet/equip/studio.lua): one, with added parts (the PARTS pick: yes), ticked by the page
    -- after the list and the salon, after the options layer, under the page's guard.
    -- Measured in game (the heap grew about 40 MB in 10 s idle on SB's Exterior grid, about 3.8 KB a closet pass):
    -- idle on the grid, a closet pass (the wiring, its timer and memos, the page over stub parts) allocates next to
    -- nothing.
    an_idle_pass_on_the_grid_allocates_next_to_nothing = function()
        -- The hint line drawn and quiet, as in game (a fake menu takes no hint, so the real line would be drawn again
        -- each frame; closet/equip/hints_test.lua covers its quiet frames).
        local noop = function() end
        package.loaded['closet.equip.hints'] = {new = function()
            return setmetatable({}, {__index = function() return noop end})
        end}
        local M, _, logged = wire({})
        package.loaded['closet.equip.hints'] = nil
        -- The pause menu as UE4SS gives it (a fake that answers type and IsValid; a plain table made every U.valid
        -- raise, an error string a call).
        -- Its full name a new string each read, as UE4SS gives it (a long string is not interned).
        local name = 'GameEngine_2147482610:BP_SBGameInstance_C_2147482557.WB_GameMenu_Master_C_2147470000'
        local master = {type = function() return 'UObject' end, IsValid = function() return true end,
            GetFullName = function() return 'WB_GameMenu_Master_C /Engine/Transient.' .. name end,
            GetAddress = function() return 1 end}
        arm(M, master)
        for _ = 1, 50 do M.closet.tick() end
        collectgarbage('collect') collectgarbage('stop')
        local before = collectgarbage('count')
        local n = 2000
        for _ = 1, n do M.closet.tick() end
        local kb = (collectgarbage('count') - before) / n
        collectgarbage('restart')
        ok(kb < 0.25, ('%.3f KB a pass'):format(kb))
        same(logged, {}, 'nothing raised')
    end,
    -- Measured in game (dress 0.4 KB a pass idle): inside a closet pass the dress, head and thumbs gates and the
    -- salon's arm check read kit.paused once; outside a pass each call reads again.
    kit_paused_is_read_once_a_pass = function()
        local M, _, logged, given = wire({})
        arm(M)
        local reads = 0
        M.kit.paused = function() reads = reads + 1; return true end
        M.pause_page = function() return 2 end
        -- Each part's tick asks the three gates, as the dress, its head part and thumbs do in one pass.
        given.ticked = setmetatable({}, {__newindex = function()
            given.dress.paused() given.head.paused() given.thumbs.paused()
        end})
        for _ = 1, 10 do
            reads = 0
            M.closet.tick()
            ok(reads <= 1, reads .. ' kit.paused reads in one pass')
        end
        given.ticked, reads = nil, 0
        eq(given.dress.paused(), true) eq(given.head.paused(), true)
        eq(reads, 2, 'outside a pass each call reads')
        same(logged, {}, 'nothing raised')
    end,
    the_studio_ticks_after_the_options_layer = function()
        local M, _, logged, given = wire({})
        eq(given.studio.parts, true, 'added parts')
        -- Hair parts: EVE's head reads a hair's parts and the options layer's toggles; so does the studio.
        eq(type(given.head.read_parts), 'function', "EVE's head reads hair parts")
        eq(type(given.head.toggles), 'function', "EVE's head takes the toggles")
        eq(type(given.studio.read_parts), 'function', 'the studio reads hair parts')
        ok(given.studio.options and given.studio.colour and given.studio.shape, 'the three layers given')
        given.ticked = {}
        M.hud_shown = true -- In a world: the world tint ticks there only.
        M.pause_page = function() return 1 end
        M.pause_tab, M.kit.paused = {master = function() return {} end}, function() return true end
        M.closet.tick()
        same(given.ticked, {'dress', 'head', 'head parts', 'options', 'list', 'salon', 'studio', 'colour', 'world tint', 'lily world',
            'adam world', 'drone world', 'shape', 'probe',
            'thumbs'})
        same(logged, {}, 'nothing raised')
    end,
    -- (a restore or mix again frame of set 10-11 with options 3-4 and
    -- colour 6): in a frame the dress holds (a stage wore), the options, colour and shape layers wait for the next.
    the_paint_layers_wait_for_the_frame_after_a_held_one = function()
        local M, _, logged, given = wire({})
        M.pause_page = function() return 2 end
        M.kit.paused = function() return false end
        given.held, given.ticked = true, {}
        M.closet.tick()
        ok(contains(given.ticked, 'dress'), 'the dress ticks')
        for _, p in ipairs({'options', 'colour', 'shape'}) do ok(not contains(given.ticked, p), p .. ' waits') end
        -- Measured in game ('options 5.0 ... colour 10.0' in one 17 ms pass after the restore's body): the options
        -- layer at the next frame, the colour and shape layers at the one after.
        given.held, given.ticked = false, {}
        M.closet.tick()
        ok(contains(given.ticked, 'options'), 'options at the next frame')
        for _, p in ipairs({'colour', 'shape'}) do ok(not contains(given.ticked, p), p .. ' waits a frame more') end
        given.ticked = {}
        M.closet.tick()
        ok(not contains(given.ticked, 'options'), 'options painted the frame before')
        for _, p in ipairs({'colour', 'shape'}) do ok(contains(given.ticked, p), p .. ' at the frame after') end
        given.ticked = {}
        M.closet.tick()
        for _, p in ipairs({'options', 'colour', 'shape'}) do ok(contains(given.ticked, p), p .. ' each frame again') end
        -- The head part's watchdog re-wear holds them too.
        given.head_held, given.ticked = true, {}
        M.closet.tick()
        for _, p in ipairs({'options', 'colour', 'shape'}) do ok(not contains(given.ticked, p), p .. ': head held') end
        eq(type(given.head.frame), 'function', "the head part reads the wiring's frame")
        same(logged, {}, 'nothing raised')
    end,
    -- Review: closet/dress.lua's module lines (its resolve's 'is not in this game') go through main.lua's
    -- masking print (M.print), never the global print.
    the_dress_module_lines_go_through_the_masking_print = function()
        local _, _, _, given = wire({})
        given.dress_mod.log('dress: /Game/X.X is not in this game')
        eq(given.printed and given.printed[#given.printed], '[SBO][CL] dress: /Game/X.X is not in this game\n')
    end,
    -- P5 Make preview: a made icon (o.made) is read again from its framed file, goes on its salon tile with its
    -- texture and on SB's list rows in place (a refill moved the selection to SB's first row), with its texture
    -- for their drawn entries.
    a_made_preview_reaches_the_rows = function()
        local Page = require('closet.equip.page')
        local new, opts = Page.new, nil
        Page.new = function(o) opts = o; return new(o) end
        local M, _, logged, given = wire({})
        Page.new = new
        local refreshes, reicons = 0, {}
        given.list_part.refresh = function() refreshes = refreshes + 1 end
        local texs = {}
        given.list_part.reicon = function(fit, tex) reicons[#reicons + 1] = fit; texs[#texs + 1] = tex end
        package.loaded.UEHelpers = package.loaded.UEHelpers or {GetPlayer = function() return nil end}
        M.folder = 'MOD'
        eq(opts.made('fit1'), 'tex', ": the new picture's texture answered for the region page")
        local Thumbs = require('closet.thumbs')
        eq(given.dropped, Thumbs.framed_file(M.folder, 'fit1')) eq(given.pathed, given.dropped)
        same(given.reicon, {'fit1', 'path', 'tex'}, 'on its salon tile') same(reicons, {'fit1'}, "on SB's list rows")
        same(texs, {'tex'}, ": SB's list rows' drawn entries take the texture")
        eq(refreshes, 0, "SB's list not filled again")
        eq(type(opts.read_parts), 'function', "the page reads a hair's parts before its options page")
        -- SB's equip of a comrade's costume seeks that world comrade again, no other.
        opts.sb_equip('adam') opts.sb_equip('suit')
        eq(given.sought, 'adam ', 'the world Adam sought again')
        same(logged, {}, 'nothing raised')
    end,
    -- P4 (Schizo 1 Dec 2026): a region page's pack images are framed too, one a frame, never on its open frame.
    icons_frame_on_a_region_page = function()
        local RL = require('closet.equip.region_list')
        local new, up = RL.new, false
        RL.new = function(o) local r = new(o); r.shown = function() return up end; return r end
        local M, _, logged, given = wire({})
        RL.new = new
        given.waiting = 1
        M.closet.tick() eq(given.framed, nil, 'no page: no frame')
        up = true
        M.closet.tick() eq(given.framed, nil, 'its open frame: no frame')
        M.closet.tick() eq(given.framed, 1, 'framed on the region page')
        same(logged, {}, 'nothing raised')
    end,
    -- Task OL8k (game log of 21 Dec 2026: 8 passes of 17 to 73 ms as the Head page opened, one picture import on top of
    -- the region part's other work): a region row never imports. One pass imports one waiting picture, the next one puts
    -- it on the page's rows with its texture. After the last one every row reads its icon again.
    a_region_page_imports_and_shows_a_picture_in_two_passes = function()
        local RL = require('closet.equip.region_list')
        local new, up, opts, got = RL.new, false, nil, {}
        RL.new = function(o)
            opts = o
            local r = new(o)
            r.shown = function() return up end
            r.reicon = function(fit, tex) got[#got + 1] = tostring(fit) .. ' ' .. tostring(tex); return 1 end
            return r
        end
        local M, _, logged, given = wire({})
        RL.new = new
        opts.icon({fit = 'f'})
        same(given.icon_row, {{fit = 'f'}, true}, 'its rows wait for their pictures')
        given.waiting, up = 2, true
        M.closet.tick() eq(given.framed, nil, 'its open frame: none')
        M.closet.tick() eq(given.framed, 1, 'one import') same(got, {}, 'nothing else in that pass')
        M.closet.tick() eq(given.framed, 1, 'no import in this pass') same(got, {'fit1 tex'}, 'its rows take it')
        M.closet.tick() eq(given.framed, 2) same(got, {'fit1 tex'})
        M.closet.tick() same(got, {'fit1 tex', 'fit2 tex', 'nil nil'}, 'the last one, then every row read again')
        M.closet.tick() eq(#got, 3, 'nothing more')
        given.waiting = 1
        M.closet.tick() eq(given.framed, 3)
        up = false
        M.closet.tick()
        up = true
        M.closet.tick() M.closet.tick() eq(#got, 3, 'a page closed in between: a new page reads its icons itself')
        same(logged, {}, 'nothing raised')
    end,
    -- Task OL8k: the title's preload took the packs' items alone, so none of SB's own pieces was imported ahead.
    the_title_preloads_the_merged_catalogue = function()
        local M, _, logged, given = wire({})
        given.step_done, M.at_title = true, true
        given.fits_mod.ITEMS = {['SB.glass'] = {Slot = 'Glasses'}}
        for _ = 1, 5 do M.closet.tick() end
        eq(given.preloaded, given.fits_mod.ITEMS, 'the packs and SB\'s own pieces')
        same(logged, {}, 'nothing raised')
    end,
    -- Task OL8l: a first launch has no closet-stock.txt, so the catalogue at the title holds the packs alone. The
    -- preload was done for the whole Lua load after them: every new player's Head page imported each picture as it
    -- opened. It stays open, said once, and runs at the next title screen over the catalogue the world completed.
    the_preload_stays_open_until_the_stock_is_in = function()
        local M, _, logged, given = wire({})
        given.stock = {['SB.S'] = {UniqueFitID = 'SB.S'}}
        given.step_done, M.at_title = true, true
        for _ = 1, 5 do M.closet.tick() end
        local said = 0
        for _, l in ipairs(given.printed or {}) do
            if l:find("the game's own pieces are not read yet", 1, true) then said = said + 1 end
        end
        eq(said, 1, 'said once')
        M.at_title, M.hud_shown = false, true
        for _ = 1, 8 do M.closet.tick() end
        local n = given.icon_preloads
        for _ = 1, 3 do M.closet.tick() end
        eq(given.icon_preloads, n, 'never in a world')
        M.at_title, M.hud_shown = true, false
        given.fits_mod.ITEMS = {['SB.S'] = {}}
        M.closet.tick()
        eq(given.icon_preloads, n + 1, 'the next title screen') eq(given.preloaded, given.fits_mod.ITEMS)
        for _ = 1, 3 do M.closet.tick() end
        eq(given.icon_preloads, n + 1, 'done: it ran over the stock')
        same(logged, {}, 'nothing raised')
    end,
    -- The pictures of a page that opens go before those a page left still waits for: the region page's open, SB's list
    -- and the salon say so to the icons. The region page's glyphs wait too: once they are in every row reads again.
    an_opened_page_says_so_to_the_icons_and_its_glyphs_wait = function()
        local RL = require('closet.equip.region_list')
        local new, up, opts, got = RL.new, false, nil, {}
        RL.new = function(o)
            opts = o
            local r = new(o)
            r.shown = function() return up end
            r.reicon = function(fit) got[#got + 1] = tostring(fit); return 1 end
            return r
        end
        local M, _, logged, given = wire({})
        RL.new = new
        eq(given.icon_pages, nil)
        opts.page() eq(given.icon_pages, 1, 'a region page')
        given.list.rows('suit') eq(given.icon_pages, 2, "SB's list")
        given.salon.rows(function() return true end) eq(given.icon_pages, 3, 'the salon')
        opts.placeholder({slot = 'Glasses'})
        same(given.icon_placeholder, {{slot = 'Glasses'}, true}, 'a glyph not in memory waits')
        given.waiting, given.glyphs_in, up = 2, true, true
        M.closet.tick() M.closet.tick() eq(given.framed, 1) same(got, {}, 'nothing else in that pass')
        M.closet.tick() eq(given.framed, 1) same(got, {'nil'}, 'every row reads its icon again')
        same(logged, {}, 'nothing raised')
    end,
    -- Game test of 92ef31f0a's base (Tester, no SB list opened in that Lua load): the region list's row class with no
    -- SB row kept came from the first item of SB's ListView, a blank on an empty slot. It is List.sb_row_class of
    -- SB's ListView (no blank; else SB's row class by name, logged once); the list's kept class first.
    the_region_lists_row_class_is_never_sbs_blank = function()
        local RL = require('closet.equip.region_list')
        local new, opts = RL.new, nil
        RL.new = function(o) opts = o; return new(o) end
        local M, _, logged, given = wire({})
        RL.new = new
        local lv = {}
        local master = {type = function() return 'UObject' end, IsValid = function() return true end,
            GetAddress = function() return 1 end, WB_Equip_Set = {WB_Equip_Inven = {ListView_Inven = lv}}}
        arm(M, master)
        local kept = nil
        given.list_part.row_class = function() return kept end
        local function said()
            local out = {}
            for _, l in ipairs(given.printed or {}) do
                if l:find("SB's list holds no SB row", 1, true) then out[#out + 1] = l end
            end
            return out
        end
        given.row_cls, given.row_how = 'row class', 'row'
        eq(opts.row_class(), 'row class', "SB's ListView's row class") ok(given.sb_lv == lv, "SB's ListView read")
        eq(#said(), 0, 'a row of SB: no line')
        given.row_cls, given.row_how = 'by path', '/Game/X.X_C'
        eq(opts.row_class(), 'by path', 'no SB row: the class by name')
        opts.row_class()
        eq(#said(), 1, 'said once')
        ok(said()[1]:find('our rows of /Game/X.X_C', 1, true), said()[1])
        -- Game test of 1abc0a1c8: the lookup found an object that is no class (a struct): no row class, said once.
        local function no_class()
            local out = {}
            for _, l in ipairs(given.printed or {}) do
                if l:find('is no class', 1, true) then out[#out + 1] = l end
            end
            return out
        end
        given.row_cls, given.row_how, given.row_why = nil, nil, '/Game/X.X_C is no class (ScriptStruct /Game/X.X_C)'
        eq(opts.row_class(), nil, 'no class: no row class')
        opts.row_class()
        eq(#no_class(), 1, 'said once')
        ok(no_class()[1]:find('region list: /Game/X.X_C is no class', 1, true), no_class()[1])
        given.row_why = nil
        kept, given.sb_lv = 'kept', nil
        eq(opts.row_class(), 'kept', "the list's kept class first") eq(given.sb_lv, nil, "SB's ListView not read")
        same(logged, {}, 'nothing raised')
    end,
    -- Game check of 77d1e14c: 4520 ms of framing on the salon's open frame. Waiting icons are framed one a frame while
    -- the salon shows, never on the frame it opens; each goes on its tile (salon.reicon).
    icons_frame_one_a_frame_never_on_the_open_frame = function()
        local M, _, logged, given = wire({})
        given.waiting = 2
        M.closet.tick()
        eq(given.framed, nil, 'the salon is not up: no frame')
        eq(given.passes, 1, ": each tick ends the icons' frame")
        given.salon_up = true
        M.closet.tick()
        eq(given.framed, nil, 'the frame the salon opens: no frame')
        M.closet.tick()
        eq(given.framed, 1, 'one a frame') same(given.reicon, {'fit1', 'path', 'tex'}, 'on its tile')
        M.closet.tick() M.closet.tick()
        eq(given.framed, 2, 'none left after two')
        given.salon_up, given.waiting = false, 1
        M.closet.tick()
        given.salon_up = true
        M.closet.tick()
        eq(given.framed, 2, 'opened again: that frame frames nothing')
        same(logged, {}, 'nothing raised')
    end,
    -- Measured in game (icons 15-16 ms a frame): a waiting icon is framed only on a pass whose parts before it
    -- took under ICON_ROOM (2 ms), never on top of a busy frame.
    icons_wait_for_a_quiet_pass = function()
        local M, _, logged, given = wire({})
        given.waiting, given.salon_up = 1, true
        M.closet.tick()
        local busy = true
        M.closet_equip.tick = function()
            if busy then local t = os.clock(); while os.clock() - t < 0.004 do end end
        end
        M.closet.tick()
        eq(given.framed, nil, 'a busy pass: no frame')
        busy = false
        M.closet.tick()
        eq(given.framed, 1, 'a quiet pass frames it')
        same(logged, {}, 'nothing raised')
    end,
    -- Review of 0c156da8: a page whose every pass stays over ICON_ROOM still frames its icons, one after 30 busy
    -- passes in a row (ICON_WAIT).
    icons_frame_after_thirty_busy_passes = function()
        local M, _, logged, given = wire({})
        given.waiting, given.salon_up = 2, true
        M.closet.tick()
        M.closet_equip.tick = function() local t = os.clock(); while os.clock() - t < 0.004 do end end
        for _ = 1, 30 do M.closet.tick() end
        eq(given.framed, nil, '30 busy passes: no frame')
        M.closet.tick()
        eq(given.framed, 1, 'the 31st frames one anyway')
        for _ = 1, 30 do M.closet.tick() end
        eq(given.framed, 1, 'the count starts again')
        M.closet.tick()
        eq(given.framed, 2, 'the next one after 30 more')
        same(logged, {}, 'nothing raised')
    end,
    -- Our rows (closet/equip/list.lua) read the pause menu only while the game is paused and a pause menu lives. The
    -- salon's walk (closet/equip/salon.lua) runs only while the game is paused.
    the_list_and_salon_read_the_menu_only_while_paused = function()
        local M, _, _, given = wire({})
        local master = {}
        arm(M, master)
        M.kit.paused = function() return false end
        eq(given.list.master(), nil, 'not paused') eq(given.salon.find(), nil) eq(given.finds, nil, 'no walk')
        M.kit.paused = function() return true end
        eq(given.list.master(), master) eq(given.salon.find(), 'grid') eq(given.finds, 1)
        M.pause_tab = nil
        eq(given.list.master(), nil, 'no pause tab')
    end,
    -- No salon walk while SB's pause menu (its master) is drawn: the salon shows in its place.
    no_salon_walk_while_the_pause_menu_shows = function()
        local M, _, _, given = wire({})
        local master = {IsVisible = function() return true end}
        arm(M, master)
        eq(given.salon.find(), nil, 'the grid page drawn') eq(given.finds, nil, 'no walk')
        master.IsVisible = function() return false end
        eq(given.salon.find(), 'grid', 'the master not drawn: walk') eq(given.finds, 1)
    end,
    -- SB takes its pause menu out while the Hair Salon shows (probe 4 log 15:09:49.974: no WB_GameMenu_Master and no
    -- LookButton while the hint bar reads HairSalon_Back): the salon's walk runs while paused with no pause menu.
    -- A reason for no grid is logged when it changes.
    the_salon_walks_with_no_pause_menu = function()
        local M, _, _, given = wire({})
        local clock, now = os.clock, 100
        os.clock = function() return now end
        local good, why = pcall(function()
            arm(M)
            given.printed = {}
            M.pause_tab = {master = function() return nil end}
            M.kit.paused = function() return true end
            eq(given.list.master(), nil, 'the list needs the pause menu')
            eq(given.salon.find(), 'grid', 'the salon walks') eq(given.finds, 1)
            ok(contains(given.printed, "[SBO][CL] salon: the grid shows with no pause menu\n"))
            given.printed = {}
            now = now + 1
            eq(given.salon.find(), 'grid') same(given.printed, {}, 'once')
            given.find_why = 'no grid'
            now = now + 1
            eq(given.salon.find(), nil)
            now = now + 1
            eq(given.salon.find(), nil)
            same(given.printed, {'[SBO][CL] salon: no grid\n'}, 'a reason once while it stays')
            M.pause_tab = nil
            now = now + 1
            eq(given.salon.find(), nil, 'no pause tab: still a walk, still no grid')
        end)
        os.clock = clock
        if not good then error(why, 0) end
    end,
    -- A reason is logged again after another one: a 'not paused' line in the world does not use up the salon's lines.
    -- A shown grid clears the reason.
    the_salon_logs_a_reason_on_change = function()
        local M, _, _, given = wire({})
        local clock, now = os.clock, 100
        os.clock = function() return now end
        local good, why = pcall(function()
            local function walk(paused)
                now = now + 1
                M.kit.paused = function() return paused end
                return given.salon.find()
            end
            arm(M)
            given.printed = {}
            walk(false) walk(false)
            same(given.printed, {'[SBO][CL] salon: no walk while the game is not paused\n'})
            arm(M)
            given.printed, given.find_why = {}, 'no grid'
            walk(true) walk(true)
            given.find_why = nil
            eq(walk(true), 'grid')
            given.find_why = 'no grid'
            walk(true)
            same(given.printed, {'[SBO][CL] salon: no grid\n', '[SBO][CL] salon: no grid\n'},
                'again after a shown grid')
        end)
        os.clock = clock
        if not good then error(why, 0) end
    end,
    -- Our tiles go only into the Hair Salon opened from the Equipment page: the game paused on that page and still
    -- paused since. A world shop's salon (no Equipment page before) or an unpaused frame in between: no walk.
    the_salon_walks_only_after_the_equipment_page = function()
        local M, _, _, given = wire({})
        local clock, now = os.clock, 100
        os.clock = function() return now end
        local good, why = pcall(function()
            local master = {}
            M.pause_tab = {master = function() return master end}
            M.kit.paused = function() return true end
            M.pause_page = function() return 2 end
            M.closet.tick()
            master = nil
            given.printed = {}
            eq(given.salon.find(), nil, 'a world shop: no walk') eq(given.finds, nil)
            now = now + 1
            eq(given.salon.find(), nil)
            same(given.printed, {'[SBO][CL] salon: no walk: the game was not paused on the Equipment page '
                .. 'since\n'}, 'one line')
            arm(M)
            M.pause_tab = {master = function() return nil end}
            M.closet.tick() M.closet.tick()
            now = now + 1
            eq(given.salon.find(), 'grid', 'the salon from the Equipment page') eq(given.finds, 1)
            arm(M)
            M.kit.paused = function() return false end
            M.closet.tick()
            M.kit.paused = function() return true end
            M.pause_tab = {master = function() return nil end}
            M.closet.tick()
            now = now + 1
            eq(given.salon.find(), nil, 'an unpaused frame in between') eq(given.finds, 1)
        end)
        os.clock = clock
        if not good then error(why, 0) end
    end,
    -- M.closet.tick runs each frame: the list ticks only on the Equipment page, list and salon at most every 0.1 s,
    -- the salon's walk at most every 0.5 s and never while SB's list shows.
    the_list_and_salon_tick_at_their_pace = function()
        local M, _, _, given = wire({})
        M.hud_shown = true -- In a world: the world tint ticks there only.
        local clock, now = os.clock, 100
        os.clock = function() return now end
        local good, why = pcall(function()
            local master = {}
            M.pause_tab = {master = function() return master end}
            M.kit.paused = function() return true end
            M.pause_page = function() return 2 end
            given.ticked = {}
            M.closet.tick()
            ok(not contains(given.ticked, 'list'), 'another tab: no list tick')
            ok(contains(given.ticked, 'salon'), 'the salon may be up off tab 1')
            M.pause_page = function() return 1 end
            now = now + 0.1
            given.ticked = {}
            M.closet.tick() M.closet.tick()
            eq(#given.ticked, 2 * 13 + 2, 'list and salon once in 0.1 s')
            now = now + 0.1
            given.ticked = {}
            M.closet.tick()
            ok(contains(given.ticked, 'list') and contains(given.ticked, 'salon'), 'again after 0.1 s')
            given.finds = 0
            now = now + 0.5
            for _ = 1, 10 do given.salon.find() end
            eq(given.finds, 1, 'one walk in 0.5 s')
            now = now + 0.5
            given.salon.find() eq(given.finds, 2)
            -- SB's list shows (the list's tick answers a kind): no walk.
            given.list_part.tick = function() return 'suit' end
            now = now + 0.5
            M.closet.tick()
            eq(given.salon.find(), nil) eq(given.finds, 2, 'no walk while SB\'s list shows')
        end)
        os.clock = clock
        if not good then error(why, 0) end
    end,
    -- Rows.list gets the model with no filter, SB's owned names, the filter 'all', the favourites and the worn choices
    -- by slot (a whole fit by its own Slot); the salon asks for the hair rows.
    rows_get_the_worn_choices_by_slot = function()
        local M, _, _, given = wire({})
        eq(given.model.filter, nil, 'the model has no filter')
        M.closet.choices = function() return {{fit = 'c.suit'}, {fit = 'h.x', slots = {'Hair', 'Ponytail'}}} end
        M.closet_presets = {is_fav = function(fit) return fit == 'c.suit' end}
        given.list.rows('suit', {BS_01 = true})
        local r = given.rows
        eq(r.kind, 'suit') same(r.o.owned, {BS_01 = true}) eq(r.o.filter, 'all')
        same(r.o.choices, {FullOutfit = 'c.suit', Hair = 'h.x', Ponytail = 'h.x'})
        eq(r.o.is_fav('c.suit'), true) eq(r.o.words.reset, require('ui.text').en.closet.equip.reset)
        eq(r.o.preset_name, nil, 'no preset rows: presets live only on the Presets page')
        given.salon.rows({HR_01 = true})
        eq(given.rows.kind, 'hair') same(given.rows.o.owned, {HR_01 = true})
        M.closet.choices = function() return nil end
        given.list.rows('earring', {})
        same(given.rows.o.choices, {}, 'nothing worn')
    end,
    -- One list, one salon and one studio: the wiring's, ticked and stopped by the page (closet/equip/page.lua). Over
    -- the real list and a fake Equipment page, one tick adds our rows once; sbo off takes them out once.
    one_list_and_one_studio = function()
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        F.reset()
        local p = F.page({items = {F.row(0), F.row(1)}, focused = 1})
        local M, _, logged, given = wire({}, {['closet.equip.list'] = true})
        given.rows_out = F.rows(3)
        M.pause_tab, M.kit.paused = {master = function() return p.master end}, function() return true end
        M.pause_page = function() return 1 end
        M.closet.tick()
        local function ours()
            local n = 0
            for _, x in ipairs(p.lv.items) do if x.DataIndex == -1 then n = n + 1 end end
            return n
        end
        eq(ours(), 3, 'our rows once') eq(F.count('AddItem'), 3, 'no duplicate')
        ok(M.closet_equip.shown(), 'the page shows')
        M.closet.stop()
        eq(ours(), 0) eq(F.count('RemoveItem'), 3, 'taken out once') same(logged, {}, 'nothing raised')
    end,
    -- sbo off (closet off) with the Colour page up: the native hold 0, SB's list and tab strip back, the page's canvas
    -- out of the master, our rows out of SB's list.
    off_drops_the_hold_and_shows_sbs_list = function()
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        F.reset()
        local p = F.page({items = {F.row(0), F.row(1)}, focused = 1})
        p.main = F.widget('WB_Equip_MainTab', 4)
        p.set.WB_Equip_MainTab = p.main
        local root = F.obj('CanvasPanel_0', {children = {}})
        function root:GetChildrenCount() return #self.children end
        function root:GetChildAt(i) return self.children[i + 1] end
        function root:AddChildToCanvas(c) self.children[#self.children + 1] = F.obj('CanvasPanel', c) end
        p.master.WidgetTree = F.obj('WidgetTree', {RootWidget = root})
        local M, _, logged, given = wire({}, {['closet.equip.list'] = true})
        given.rows_out = F.rows(3)
        for _, r in ipairs(given.rows_out) do r.fit = 'c.suit' end
        local holds = {}
        M.pause_hold = function(n) holds[#holds + 1] = n; return 'set' end
        M.pause_tab, M.kit.paused = {master = function() return p.master end}, function() return true end
        M.pause_page = function() return 1 end
        local Page = require('closet.equip.page')
        local tick = Page.TICK
        Page.TICK = 0 -- Each tick reads the list.
        M.closet.tick()
        p.lv.select(2) -- Our first row.
        M.closet.tick()
        Page.TICK = tick
        M.nav_presses_drop = function() given.drops = (given.drops or 0) + 1 end
        eq(M.closet_equip.key('right'), true, 'the Colour key opens the page')
        eq(holds[#holds], 1) eq(p.inven.vis, 2, 'SB list Hidden') eq(p.main.vis, 2) eq(given.page_up, true)
        M.closet.tick()
        eq(p.inven.vis, 2, 'still Hidden') eq(F.count('AddItem'), 3, 'the list keeps its state: no refill')
        -- The native arrow presses (closet/native.lua's M.nav_presses) walk the page's rows; the open dropped the older
        -- ones (M.nav_presses_drop).
        eq(given.drops, 1, 'dropped at the open')
        M.nav_presses = function() return 1, 2 end
        M.closet.tick()
        M.nav_presses = nil
        eq(given.navs, 'up down down ', 'one row a press')
        -- The native left clicks (closet/native.lua's M.left_clicks) press the row under the mouse, one press a click.
        M.left_clicks = function() return 2 end
        M.closet.tick()
        M.left_clicks = nil
        eq(given.clicks, 2, 'one press a click')
        M.closet.stop()
        eq(holds[#holds], 0, 'the hold off') eq(p.inven.vis, 4, 'SB list as it was') eq(p.main.vis, 4)
        eq(given.removed, 1, 'the page canvas out') eq(F.count('RemoveItem'), 3, 'our rows out')
        same(logged, {}, 'nothing raised')
        local inputs = given.page_opts
        eq(type(inputs.guide_words), 'function') eq(type(inputs.ctx), 'function') eq(type(inputs.act), 'function')
    end,
    -- The pause menu, the pause and the language are read once a closet pass, however many parts ask; a
    -- read outside a pass reads again.
    menu_and_words_read_once_a_pass = function()
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        F.reset()
        local p = F.page({items = {F.row(0), F.row(1)}, focused = 1})
        local M, _, logged, given = wire({})
        local masters, pauses, langs = 0, 0, 0
        M.pause_tab = {master = function() masters = masters + 1; return p.master end}
        M.kit.paused = function() pauses = pauses + 1; return true end
        M.words = function() langs = langs + 1; return require('ui.text').en end
        M.pause_page = function() return 1 end
        M.closet.tick()
        eq(masters, 1, 'one master read a pass') eq(pauses, 1, 'one pause read a pass')
        ok(langs <= 1, 'at most one language read a pass: ' .. langs)
        M.closet.tick()
        eq(pauses, 2, 'a new pass reads the pause again')
        -- The menu is kept by its address while the game stays paused (its full name checked again a
        -- MASTER_NAMED s later); a pause again reads it again at once.
        eq(masters, 1, 'the kept menu') eq(given.list.master(), p.master)
        local paused = true
        M.kit.paused = function() pauses = pauses + 1; return paused end
        paused = false; M.closet.tick()
        eq(given.list.master(), nil, 'not paused: no menu')
        paused = true; M.closet.tick()
        eq(masters, 2, 'paused again: read again') eq(given.list.master(), p.master)
        -- Another object at the kept address's place (another address): read again.
        local addr = p.master.GetAddress
        p.master.GetAddress = function() return -1 end
        M.closet.tick()
        eq(masters, 3, 'another address: read again')
        p.master.GetAddress = addr
        same(logged, {}, 'nothing raised')
    end,
    -- Measured in game (f_line 0.6 KB a pass, the language read each pass): inside passes the words are read at
    -- most once a second (os.clock), not once a pass.
    words_read_once_a_second_across_passes = function()
        local F = dofile('tests/lua/closet/equip/fakes.lua')
        F.reset()
        local p = F.page({items = {F.row(0), F.row(1)}, focused = 1})
        local M, _, logged = wire({})
        local langs = 0
        M.pause_tab = {master = function() return p.master end}
        M.kit.paused = function() return true end
        M.words = function() langs = langs + 1; return require('ui.text').en end
        M.pause_page = function() return 1 end
        local t0 = os.clock()
        for _ = 1, 100 do M.closet.tick() end
        local runs = math.floor(os.clock() - t0) + 1
        ok(langs <= runs, langs .. ' language reads in 100 passes (' .. runs .. ' s)')
        same(logged, {}, 'nothing raised')
    end,
    -- Until main/ui.lua's step equip builds the page, M.closet_equip answers nothing; the rows read the page's filter.
    the_page_owns_the_filter = function()
        local M, _, _, given = wire({})
        given.list.rows('suit', {})
        eq(given.rows.o.filter, 'all')
        eq(given.list.hiding(), false, 'no page shows')
        M.closet_equip = {filter = function() return 'custom' end}
        given.list.rows('suit', {})
        eq(given.rows.o.filter, 'custom')
        eq(given.rows.o.colour_row, nil, "no Colour and options row: the hint line's Colour & options is the mouse path")
        -- A closet page that hides SB's list keeps the list's state (closet/equip/list.lua's hiding).
        M.closet_equip.showing = function() return true end
        eq(given.list.hiding(), true)
        ok(contains(require('closet.wiring').exports, 'closet_equip'), 'listed in exports')
    end,
    thumbs_wait_while_the_sbo_menu_is_open = function()
        local M, _, _, given = wire({})
        M.menu = {is_open = function() return true end}
        eq(given.thumbs.menu_open(), true)
        M.menu.is_open = function() return false end
        eq(given.thumbs.menu_open(), false)
        M.menu = nil
        eq(given.thumbs.menu_open(), false, 'no SBO menu: nothing waits')
    end,
    -- sbo closet menu and the Closet row (M.closet_open.open, handed to the commands): the SBO menu closes at once,
    -- then the next closet tick asks M.pause_open_equip once. 'opened' and 'shown' (the open menu now on Equipment)
    -- tell nothing; 'locked', 'off' and no export tell closet.equip.no_open once.
    sbo_closet_menu_opens_the_equipment_page = function()
        local M, _, _, given = wire({})
        local T = require('ui.text')
        local calls, told = {}, {}
        M.menu = {close = function() calls[#calls + 1] = 'close' end}
        M.pause_open_equip = function() calls[#calls + 1] = 'open'; return 'opened' end
        M.tell = function(pick) told[#told + 1] = pick(T.en) end
        local good, line = given.commands.closet_open.open()
        eq(good, true) eq(type(line), 'string', 'a line, never OK: nil')
        same(calls, {'close'}, 'the SBO menu closed first, nothing asked yet')
        M.closet.tick()
        same(calls, {'close', 'open'}, 'asked on the next tick')
        M.closet.tick()
        same(calls, {'close', 'open'}, 'asked once')
        eq(#told, 0, 'opened: no notice')
        for _, answer in ipairs({'shown', 'locked', 'off', false}) do
            told = {}
            M.pause_open_equip = answer and function() return answer end or nil
            given.commands.closet_open.open()
            M.closet.tick()
            eq(#told, answer == 'shown' and 0 or 1, tostring(answer))
            if answer ~= 'shown' then eq(told[1], T.en.closet.equip.no_open, tostring(answer)) end
        end
        M.menu = nil
        eq((given.commands.closet_open.open()), true, 'no SBO menu: the open still asks')
    end,
    -- Review of 8b687a1b: the hints' ps reads a pad's glyphs only. A keyboard (SB's input device 1 or 2) or no report
    -- reads nil, so its hints keep SB's key glyphs. Device 5 draws PlayStation glyphs; another pad does not.
    hints_read_playstation_glyphs_of_a_pad_only = function()
        local seen
        package.loaded['closet.equip.hints'] = {new = function(o)
            seen = o
            return setmetatable({}, {__index = function() return function() end end})
        end}
        local M = wire({})
        package.loaded['closet.equip.hints'] = nil
        local dev
        M.link.uidev = function() return dev end
        for _, c in ipairs({{nil, nil}, {0, nil}, {1, nil}, {2, nil}, {3, false}, {5, true}, {6, false}}) do
            dev = c[1]
            eq(seen.ps(), c[2], 'device ' .. tostring(c[1]))
        end
    end,
    -- The Weapons tab (closet/weapon.lua): its pick kept in sbo-closet-weapon.txt, read at the first restore, worn on
    -- EVE's sword each closet pass (SB's reset of the mesh worn over again), handed to the Equipment page.
    the_weapon_pick_is_kept_and_worn_each_pass = function()
        local U = require('core.unreal')
        local saved = {U.controller, U.object_at, package.loaded['closet.equip.page']}
        local function obj(t)
            t.type, t.IsValid = function() return 'UObject' end, function() return true end
            return t
        end
        local edge = obj({path = require('closet.weapon').BLOOD_EDGE, Skeleton = obj({})})
        local sets = {}
        local sword = obj({SkeletalMesh = edge})
        sword.SetSkeletalMesh = function(self, m) sets[#sets + 1] = m.path; self.SkeletalMesh = obj(m) end
        local class = obj({})
        local scans = 0
        local pawn = obj({K2_GetComponentsByClass = function(_, c)
            scans = scans + 1
            return c == class and {sword} or {}
        end})
        local pc = {K2_GetPawn = function() return obj({K2_GetComponentsByClass = pawn.K2_GetComponentsByClass,
            GetAddress = function() return 1 end}) end} -- A new wrapper at each read, as UE4SS gives.
        U.controller = function() return pc end
        U.object_at = function(p, ctx)
            if ctx == pc and p == '/Script/Engine.SkeletalMeshComponent' then return class, true end
        end
        local page
        package.loaded['closet.equip.page'] = {new = function(o) -- Its parts do nothing: o kept.
            page = o
            return setmetatable({}, {__index = function() return function() end end})
        end}
        local lines, loads, writes = {['sbo-closet-weapon.txt'] = 'weapon X 2'}, 0, {}
        local link = {store = function(name)
            return {load = function()
                    if name == 'sbo-closet-weapon.txt' then loads = loads + 1 end
                    return lines[name]
                end,
                save = function(l) writes[#writes + 1] = name .. '=' .. l; lines[name] = l end,
                clear = function() writes[#writes + 1] = name .. '=nil'; lines[name] = nil end}
        end}
        local printed = {} -- Every [CL] line (M.print).
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, nil, {link = link,
                print = function(m) printed[#printed + 1] = tostring(m) end})
            given.catalogue = {X = {UniqueFitID = 'X', Slot = 'Weapon', DisplayName = 'Spear',
                Variants = {{Mesh = '/Game/A.A'}, {Mesh = '/Game/B.B'}}}}
            M.closet.restore()
            M.closet.restore()
            eq(loads, 1, 'the kept line read once a Lua load')
            M.closet.tick()
            same(sets, {}, 'the catalogue not read: nothing worn yet')
            eq(lines['sbo-closet-weapon.txt'], 'weapon X 2', 'nor the line cleared')
            given.step_done = true -- The packs' read ends.
            for _ = 1, 3 do M.closet.tick() end
            same(sets, {'/Game/B.B'}, 'the kept pick worn once the catalogue is read')
            M.closet.tick()
            eq(#sets, 1, 'worn once')
            sword.SkeletalMesh = edge -- SB put Blood Edge back (an equip change).
            M.closet.tick()
            same(sets, {'/Game/B.B', '/Game/B.B'}, 'worn again at the next pass')
            M.closet.stop() -- sbo off: SB's own sword back, the line kept.
            ok(sword.SkeletalMesh == edge, "SB's own mesh object back at sbo off")
            eq(lines['sbo-closet-weapon.txt'], 'weapon X 2', 'the line kept at sbo off')
            sword.SkeletalMesh = obj({path = '/Game/B.B'}) -- sbo on: ours again for the picks below.
            sets = {}
            eq(scans, 1, 'her pawn kept by its address: the sword is not looked for again')
            eq(page.weapon.worn(), 'weapon:X:2', 'the page gets the weapon')
            ok(page.weapon.pick('weapon:X:1'))
            same(writes, {'sbo-closet-weapon.txt=weapon X 1'}, 'a pick is kept in its own store')
            same(sets, {'/Game/A.A'}, 'and worn')
            ok(page.weapon.pick('weapon:stock'))
            eq(lines['sbo-closet-weapon.txt'], nil, 'Blood Edge: no line')
            -- The studio EVE's sword (spec Goal 2): its own weapon on the studio actor's Mesh_Weapon, no store.
            local studio_sword = obj({SkeletalMesh = edge})
            studio_sword.SetSkeletalMesh = function(self, m) sets[#sets + 1] = 'studio ' .. m.path; self.SkeletalMesh = obj(m) end
            page.studio.actor = function() return obj({Mesh_Weapon = studio_sword}) end
            sets, writes = {}, {}
            ok(page.studio_weapon.pick('weapon:X:2'))
            same(sets, {'studio /Game/B.B'}, 'the studio sword wears the pick')
            same(writes, {}, 'the studio weapon keeps no line')
            page.studio.actor = function() return obj({}) end -- A studio with no Mesh_Weapon: nothing, no error.
            page.studio_weapon.tick()
            -- Schizo 7 Dec 2026 (the weapon preview): SB's menu model's Mesh_Weapon is the sword whatever it holds.
            local held = obj({SkeletalMesh = obj({path = '/Game/Other.Other'})})
            held.SetSkeletalMesh = function(self, m) sets[#sets + 1] = 'held ' .. m.path; self.SkeletalMesh = obj(m) end
            page.studio.actor = function() return obj({Mesh_Weapon = held}) end
            page.studio_weapon.tick()
            eq(sets[#sets], 'held /Game/B.B', 'the pick on a Mesh_Weapon holding another mesh')
            -- Task 4 diagnostics: an actor with no readable Mesh_Weapon says so once an actor.
            local actor = obj({})
            page.studio.actor = function() return actor end
            for k in pairs(printed) do printed[k] = nil end
            local Weapon = require('closet.weapon')
            local rescan = Weapon.RESCAN
            Weapon.RESCAN = 0 -- Each tick looks again: the line is the wiring's once an actor, not the throttle's.
            page.studio_weapon.tick()
            page.studio_weapon.tick()
            Weapon.RESCAN = rescan
            local said = {}
            for _, l in ipairs(printed) do if l:find('Mesh_Weapon not readable', 1, true) then said[#said + 1] = l end end
            eq(#said, 1, 'said once: ' .. table.concat(printed, ' | '))
            same(logged, {}, 'no part raised')
        end)
        U.controller, U.object_at, package.loaded['closet.equip.page'] = saved[1], saved[2], saved[3]
        ok(good, why)
    end,
    -- Issue 115 (a pass of 1179 ms at a world's start, the kept Red Queen's LoadAsset in it): the kept weapon's mesh
    -- not in memory is asked async once. It is worn once it is in. Dress.usable, which loads, is not called before, also
    -- with the mesh not in 3 s on (the map's own loads come first at a world's start) or found but still loading.
    the_kept_weapon_loads_async_before_it_is_worn = function()
        local U = require('core.unreal')
        package.loaded['closet.head.stock'] = nil
        local Real = require('closet.head.stock')
        local saved = {U.controller, U.object_at}
        local stock, studio = package.loaded['closet.head.stock'], package.loaded['closet.equip.studio']
        local function obj(t)
            t.type, t.IsValid = function() return 'UObject' end, function() return true end
            return t
        end
        local sets, asked, mem = {}, {}, {}
        local sword = obj({SkeletalMesh = obj({path = require('closet.weapon').BLOOD_EDGE, Skeleton = obj({})})})
        sword.SetSkeletalMesh = function(self, m) sets[#sets + 1] = m.path; self.SkeletalMesh = obj(m) end
        mem['/Script/Engine.SkeletalMeshComponent'] = obj({})
        local pawn = obj({K2_GetComponentsByClass = function() return {sword} end, GetAddress = function() return 1 end})
        local pc = {K2_GetPawn = function() return pawn end}
        U.controller = function() return pc end
        U.object_at = function(p, ctx) if ctx == pc then return mem[p], true end end
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function() return function() return true, {} end, {steps = 1, units = 1, slowest = 0} end,
            preload = Real.preload}
        package.loaded['closet.equip.studio'] = {SLOW_WAIT = 5,
            done_loading = function(x) return not x.loading end,
            load_async = function(p) asked[#asked + 1] = p end,
            late = function() return false end,
            new = function()
                local function none() end
                return {tick = none, stop = none, show = function() return true end, forget = none, lily_worn = none,
                    comrade_worn = function(k) return k .. '.fit' end}
            end}
        local clock, ahead = os.clock, 0
        os.clock = function() return clock() + ahead end
        local link = {store = function(name)
            return {load = function() return name == 'sbo-closet-weapon.txt' and 'weapon X 1' or nil end,
                save = function() end, clear = function() end}
        end}
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true, ['closet.equip.studio'] = true},
                {link = link})
            given.catalogue = {X = {UniqueFitID = 'X', Slot = 'Weapon', DisplayName = 'Red Queen',
                Variants = {{Mesh = '/Game/Q.Q'}}}}
            given.step_done = true
            M.closet.restore()
            for _ = 1, 8 do M.closet.tick() end
            same(asked, {'/Game/Q.Q'}, 'the mesh asked async, once')
            eq(given.usable, nil, 'no load on the game thread') same(sets, {}, 'Blood Edge stays on')
            ahead = 3
            for _ = 1, 8 do M.closet.tick() end
            eq(given.usable, nil, 'not in 3 s on: no load on the game thread') same(sets, {})
            mem['/Game/Q.Q'] = obj({loading = true})
            ahead = 6
            for _ = 1, 8 do M.closet.tick() end
            eq(given.usable, nil, 'found, still loading after its wait: no load on the game thread') same(sets, {})
            mem['/Game/Q.Q'].loading = nil
            for _ = 1, 2 do M.closet.tick() end
            same(sets, {'/Game/Q.Q'}, 'worn once it is in')
            same(logged, {}, 'no part raised')
        end)
        os.clock = clock
        U.controller, U.object_at = table.unpack(saved)
        package.loaded['closet.head.stock'], package.loaded['closet.equip.studio'] = stock, studio
        ok(good, why)
    end,
    -- A weapon tick that raises is logged under its own guard and the rest of the pass goes on.
    a_weapon_tick_that_raises_never_breaks_the_pass = function()
        local real = package.loaded['closet.weapon']
        package.loaded['closet.weapon'] = {new = function()
            return {tick = function() error('weapon raised') end, restore = function() end}
        end}
        local good, why = pcall(function()
            local M, _, logged, given = wire({})
            given.ticked = {}
            M.closet.tick()
            ok(contains(given.ticked, 'thumbs'), 'the pass went on')
            eq(#logged, 1, 'one error') ok(logged[1]:find('^closet weapon: .*weapon raised'), logged[1])
        end)
        package.loaded['closet.weapon'] = real
        ok(good, why)
    end,
    -- Task OL8j (review of Task OL8i): the frame's slot line watch runs under a guard of its own, as the restores beside
    -- it. One that raises never keeps EVE's kept look or her weapon off.
    a_slot_line_watch_that_raises_never_skips_the_restores = function()
        local real = package.loaded['closet.weapon']
        local dress, weapon = 0, 0
        package.loaded['closet.weapon'] = {new = function()
            return {tick = function() end, restore = function() weapon = weapon + 1 end}
        end}
        local good, why = pcall(function()
            local M, _, logged = wire({}, nil, {on_dress_restore = function() dress = dress + 1 end})
            M.hud_shown = true
            M.link.saves = function() error('saves raised') end
            M.guarded('closet', M.closet.restore) -- As main/frame.lua calls it.
            M.guarded('closet', M.closet.restore)
            eq(dress, 2, "the dress's restore each frame") eq(weapon, 1, "the weapon's once")
            eq(#logged, 2) ok(logged[1]:find('^closet slot line: .*saves raised'), logged[1])
        end)
        package.loaded['closet.weapon'] = real
        ok(good, why)
    end,
    -- In Online only the curated pack items and the stock suits are offered; a change of the online value between
    -- ticks merges again. A runtime whose link has no saves() lists everything.
    online_offers_only_curated_content = function()
        local flag = false
        local M, _, logged, given = wire({}, nil, {slot_online = function() return flag end})
        given.stock = {['SB.S'] = {UniqueFitID = 'SB.S'}}
        given.found = {C = {UniqueFitID = 'C', Curated = true}, P = {UniqueFitID = 'P'}}
        local function ids()
            local out = {}
            for id in pairs(given.used) do out[#out + 1] = id end
            table.sort(out)
            return table.concat(out, ' ')
        end
        M.closet_packs.scan()
        eq(ids(), 'C P SB.S', 'offline: all three')
        flag = true
        M.closet.tick()
        eq(ids(), 'C SB.S', 'online: curated and stock only')
        local uses = given.uses
        M.closet.tick()
        eq(given.uses, uses, 'no change, no merge')
        flag = false
        M.closet.tick()
        eq(ids(), 'C P SB.S', 'offline again: all three')
        same(logged, {}, 'no part raised')
        local N, _, _, g2 = wire({})
        g2.stock, g2.found = given.stock, given.found
        N.closet_packs.scan()
        N.closet.tick()
        eq(#(function() local t = {} for id in pairs(g2.used) do t[#t + 1] = id end return t end)(), 3,
            'a link with no saves(): three, no error')
    end,
    -- Task OL8h (game test of 4c8932d82: one Online check held a frame for 49 ms): the closet's passes open no file for
    -- it. The answer is the real link's, as of the 250 ms pass (changes()). A flip shows at the first closet pass after
    -- it, one value for every part. A pass whose read is refused, or finds no file, is no flip.
    the_online_check_opens_no_file = function()
        local text, code, reads = 'slot=main index=0 marker=none saves=main\n', nil, 0
        local link = Link.new('X', {read = function(path)
            if not path:find('sbo-status.txt', 1, true) then return nil, 'none', 2 end
            reads = reads + 1
            if code then return nil, 'refused', code end
            return text
        end, write = function() return true end, append = function() return true end,
            remove = function() return true end, rename = function() return true end})
        local M, _, logged, given = wire({}, nil, {real_link = link})
        -- main/base.lua's own M.online (a read a call): the closet's rule must stay the same as its.
        local f = assert(io.open('mod/StellarBladeOnline/Scripts/main/base.lua', 'rb'))
        local base = f:read('a'):gsub('\r', ''); f:close()
        assert(load('local M=...\n' .. base:match('\n(function M%.slot_line%(%)[^\n]*\n)')
            .. base:match('\n(function M%.online%(%).-\nend\n)')))(M)
        given.found = {C = {UniqueFitID = 'C', Curated = true}, P = {UniqueFitID = 'P'}}
        M.closet_packs.scan()
        local function pass() link.changes(); link.settle(); reads = 0 end -- main/pass.lua's 250 ms pass.
        local function frames()
            for _ = 1, 16 do M.closet.restore(); M.closet.tick() end
            eq(reads, 0, 'no read in 16 closet passes')
            if not code then eq(M.online(), given.used.P == nil, "as main/base.lua's rule: " .. text); reads = 0 end
            return given.used.P == nil
        end
        frames()
        M.hud_shown = true
        eq(given.dress.world(), false, 'nothing read yet: the restore waits, no offline look put back by mistake')
        code = 13; pass()
        eq(given.dress.world(), false, 'the first read refused: it still waits')
        code = nil; pass()
        eq(given.dress.world(), true, 'the slot line read: a world')
        eq(frames(), false, 'offline: all')
        text = 'slot=none index=? marker=none saves=online\n' -- The title, the Online save name in use.
        M.closet.tick() eq(given.used.P ~= nil, true, 'not before the 250 ms pass')
        pass() eq(frames(), true, 'Online after one pass')
        code = 13
        for _ = 1, 12 do pass() eq(frames(), true, 'refused: still Online') end
        code = 2; pass() eq(frames(), true, 'no file: still Online')
        code, text = nil, 'slot=main index=0 marker=none saves=main\n'
        pass() eq(frames(), false, 'offline after one pass')
        for _, line in ipairs({'slot=online index=0 marker=none saves=main', 'slot=coop index=0 marker=none saves=coop',
            'slot=unknown index=? marker=? saves=?', 'slot=main index=0 marker=none saves=main'}) do
            text = line .. '\n'; pass() frames()
        end
        local open, joined = true, false
        M.entry_flow = {is_open = function() return open end}
        M.realm = {state = function() return {joined = joined} end}
        eq(frames(), true, "the title's Online flow open")
        open = false; eq(frames(), false, 'closed')
        joined = true; eq(frames(), true, 'the realm joined')
        same(logged, {}, 'no part raised')
    end,
    -- Task OL8i (review of OL8h): steam.cpp writes "missing=<export>" or "stopped=fault <code>" alone when its worker
    -- ends. The kept look's restore and the watchdog go on then, as offline. A slot line read before keeps its answer.
    a_status_with_no_slot_line_is_offline_unless_one_was_read = function()
        local SELF = 'e\to\tm\t\t'
        for _, text in ipairs({'missing=SteamAPI_X\n', 'stopped=fault 0xc0000005\n'}) do
            for _, first in ipairs({'none', 'refused', 'online'}) do
                local at = text:sub(1, 8) .. ' after ' .. first .. ': '
                local status, code = nil, nil
                local files = {['sbo-closet.txt'] = SELF .. 'ON:BaseBody',
                    ['sbo-closet-offline.txt'] = SELF .. 'OFF:BaseBody'}
                local function aside() return (files['sbo-closet-offline.txt'] or ''):match('OFF:BaseBody') ~= nil end
                local function name(p) return p:match('[^/\\]+$') end
                local link = Link.new('X', {read = function(p)
                    if name(p) == 'sbo-status.txt' then
                        if code then return nil, 'refused', code end
                        return status
                    end
                    if files[name(p)] then return files[name(p)] end
                    return nil, 'none', 2
                end, write = function(p, s) files[name(p)] = s; return true end, append = function() return true end,
                    remove = function(p) files[name(p)] = nil; return true end, rename = function(a, b)
                        files[name(b)], files[name(a)] = files[name(a)], nil; return true
                    end})
                local M, _, logged, given = wire({}, nil, {link = link, real_link = link})
                local kept = M.link.store('sbo-closet.txt').load()
                eq(kept, SELF .. 'ON:BaseBody', at .. 'the fake files read')
                M.closet.wear = function() return true, 'worn' end
                M.hud_shown = true
                local function pass() link.changes(); link.settle(); M.closet.tick() end
                if first == 'refused' then
                    code = 13; pass()
                    eq(given.dress.world(), false, at .. 'nothing read: it waits')
                elseif first == 'online' then
                    status = 'slot=online index=0 marker=none saves=main\n'; pass()
                    eq(given.dress.world(), true, at .. 'Online')
                end
                code, status = nil, text; pass(); pass()
                eq(given.dress.world(), true, at .. 'a world: the restore goes on')
                if first == 'online' then
                    given.dress.store.save(SELF .. 'ON2:BaseBody')
                    eq(aside(), true, at .. 'the offline look stays aside')
                    eq(files['sbo-closet.txt']:match('ON2:BaseBody') ~= nil, true, at .. 'the Online line')
                else
                    local line = given.dress.store.load() or ''
                    eq(line:match('OFF:BaseBody') ~= nil, true, at .. 'the offline look back')
                    eq(files['sbo-closet-offline.txt'], nil, at .. 'its aside file gone')
                    code = 13; pass(); code = 2; pass()
                    eq(given.dress.world(), true, at .. 'a refused read later is no new world')
                    -- The slot line after all: Online, the offline look set aside before the first Online write.
                    code, status = nil, 'slot=online index=0 marker=none saves=main\n'; pass()
                    given.dress.store.save(SELF .. 'ON2:BaseBody')
                    eq(aside(), true, at .. 'set aside again')
                end
                same(logged, {}, at .. 'no part raised')
            end
        end
    end,
    the_unread_slot_line_is_said_once_in_a_world = function()
        for case, want in pairs({never = 'sbo-status.txt not read yet 5 s after the world came: the kept look waits',
            slotless = 'sbo-status.txt has no slot line: the closet takes the game as offline', read = false}) do
            local status = ({slotless = 'missing=X\n', read = 'slot=main index=0 marker=none saves=main\n'})[case]
            local link = Link.new('X', {read = function(p)
                if p:find('sbo-status.txt', 1, true) and status then return status end
                return nil, 'refused', 13
            end, write = function() return true end, append = function() return true end,
                remove = function() return true end, rename = function() return true end})
            local M, _, logged, given = wire({}, nil, {real_link = link})
            local real, now = os.clock, 100
            local good, why = pcall(function()
                os.clock = function() return now end
                local function said()
                    local n = 0
                    for _, l in ipairs(given.printed or {}) do
                        if l:find('sbo-status.txt', 1, true) then
                            n = n + 1
                            eq(want and l:find(want, 1, true) ~= nil, true, case .. ': ' .. l)
                        end
                    end
                    return n
                end
                local function run_for(s)
                    for _ = 1, s * 4 do now = now + 0.25; link.changes(); link.settle(); M.closet.restore(); M.closet.tick() end
                end
                run_for(20)
                eq(said(), 0, case .. ': nothing at the title')
                M.hud_shown = true
                run_for(4)
                eq(said(), 0, case .. ': not before 5 s of a world')
                run_for(20)
                eq(said(), want and 1 or 0, case .. ': once')
            end)
            os.clock = real
            if not good then error(why, 0) end
            same(logged, {}, case .. ': no part raised')
        end
    end,
    -- Review of 7f402f0f7: at the title the closet sits in phase 'stock' (ready false) until a world. An Online flip
    -- there merges again at once (not at the world's stock merge) and a waiting restore gets false until it has.
    online_at_the_title_filters_before_the_world = function()
        local flag = false
        local M, _, _, given = wire({}, nil, {slot_online = function() return flag end})
        given.found = {C = {UniqueFitID = 'C', Curated = true}, P = {UniqueFitID = 'P'}}
        given.step_done = true
        given.dress.packs(true, true)
        for _ = 1, 4 do M.closet.tick() end
        eq(given.dress.packs(true, true), true, 'offline at the title: the packs merged, the look goes on')
        local function ids(c)
            local out = {}
            for id in pairs(c) do out[#out + 1] = id end
            table.sort(out)
            return table.concat(out, ' ')
        end
        eq(ids(given.stepped), 'C P', 'the boot merge: both (phase stock now)')
        flag = true
        eq(given.dress.packs(true, true), false, 'the flip is due: the restore waits')
        M.closet.tick()
        eq(ids(given.used), 'C', 'merged at once at the title: the curated item only')
        eq(given.dress.packs(true, true), true, 'then the restore goes on, over the curated item only')
    end,
    -- Review of 7f402f0f7: no hand fits (the AiK suits) in Online; the weapon pages list curated pack weapons only.
    online_hides_the_hand_fits_and_pack_weapons = function()
        local flag = false
        local made = {}
        local real = package.loaded['closet.weapon']
        package.loaded['closet.weapon'] = {new = function(o) made[#made + 1] = o; return {tick = function() end,
            restore = function() end} end}
        local good, why = pcall(function()
            local M, _, _, given = wire({}, nil, {slot_online = function() return flag end})
            local raw = {W = {UniqueFitID = 'W', Slot = 'Weapon', Curated = true}, V = {UniqueFitID = 'V', Slot = 'Weapon'}}
            given.catalogue = raw
            eq(#made, 2, 'the sword and the studio sword')
            for _, o in ipairs(made) do
                eq(o.items(), raw, 'offline: the raw catalogue')
                flag = true
                local seen = {}
                for id in pairs(o.items()) do seen[#seen + 1] = id end
                same(seen, {'W'}, 'online: the curated weapon only')
                flag = false
            end
            given.step_done = true
            M.closet.tick()
            ok(not given.fits_mod.only_curated, 'offline: hand fits offered')
            flag = true
            M.closet.tick()
            M.closet.tick()
            eq(given.fits_mod.only_curated, true, 'online: no hand fits')
        end)
        package.loaded['closet.weapon'] = real
        ok(good, why)
    end,
    -- The three look exports (closet/look.lua): the Online character's id from online.mmo's realm, the file through
    -- M.link, the studio dressed through its show. The store's own rules: tests/lua/closet/look_test.lua.
    the_look_exports_are_wired = function()
        local flag, files, shown = false, {}, {}
        local M, _, logged, given = wire({}, nil, {slot_online = function() return flag end})
        local Fits = require('closet.fits') -- The real one: the stub has no piece words.
        given.fits_mod.word_of, given.fits_mod.defaults = Fits.word_of, Fits.defaults
        local helpers = package.loaded.UEHelpers
        package.loaded.UEHelpers = helpers or {GetPlayer = function() return nil end} -- closet/dress.lua's require.
        local Dress = require('closet.dress') -- The real one's word form.
        given.dress_mod.words, given.dress_mod.parse = Dress.words, Dress.parse
        package.loaded['closet.dress'], package.loaded.UEHelpers = nil, helpers
        M.link.read_file = function(name) return files[name] end
        M.link.write_now = function(name, text) files[name] = text; return true end
        given.studio_part.show = function(c) shown[#shown + 1] = c or 'sb'; return true, 'shown' end
        given.catalogue = {B = {Curated = true, Closet = {Role = 'body', Base = true, Pieces = {}}},
            P = {Curated = true, Closet = {Role = 'parts', Pieces = {{Slot = 'Chest', OnlyOn = {'B'}}}}}}
        local look = {body = 'B', pieces = {Chest = 'P'}}
        same({M.closet_online_look()}, {nil, 'other'}, 'offline: no Online look')
        same({M.closet_wear_look('c1', look)}, {false, 'offline'}, 'offline: refused')
        eq(files['sbo-closet-online.txt'], nil, 'offline: no file')
        flag = true
        same({M.closet_online_character('bad id')}, {false, 'bad_request'}, 'a bad played id refused')
        eq(M.closet_online_character('7d2c4f90a1b3e856'), true, 'the played slot id')
        same({M.closet_wear_look('bad id', look)}, {false, 'bad_request'}, 'a bad id refused')
        same({M.closet_wear_look('c1', {body = 'P', pieces = {}})}, {false, 'unknown_body'}, 'a bad look refused')
        eq(M.closet_wear_look('c1', look), true, 'kept')
        eq(files['sbo-closet-online.txt'], 'c1\tB:BaseBody P:Chest\n', 'through M.link')
        local worn = {}
        M.closet.wear = function(c) worn[#worn + 1] = c; return true, 'worn' end
        M.closet.off = function() worn[#worn + 1] = 'off'; return true, 'closet: off' end
        M.closet.choices_key = function() return #worn end
        M.hud_shown, M.closet_packs.once = true, function() return true end
        M.closet.tick() -- The played id's switch: no line yet, her own look.
        same(worn, {'off'}, 'the played id switched to')
        same({M.closet_wear_look('7d2c4f90a1b3e856', look)}, {true}, 'the played id: kept')
        M.closet.tick()
        same(worn[2], {{fit = 'B', slots = {'BaseBody'}}, {fit = 'P', slots = {'Chest'}}}, 'worn at the next pass')
        ok(files['sbo-closet-online.txt']:find('7d2c4f90a1b3e856\tB:BaseBody P:Chest\n', 1, true), 'by the slot id')
        same({M.closet_studio_look(look)}, {true, 'shown'}, 'the studio answer passed on')
        same(shown[1], {{fit = 'B', slots = {'BaseBody'}}, {fit = 'P', slots = {'Chest'}}}, 'the studio in the look')
        same({M.closet_studio_look({body = 'B', pieces = {Collar = 'P'}})}, {false, 'wrong_slot'}, 'refused')
        M.closet_studio_look(nil)
        eq(shown[2], 'sb', "nil: SB's look back")
        M.closet.choices = function() return {{fit = 'B', slots = {'BaseBody'}}} end
        same({M.closet_online_look()}, {{body = 'B', pieces = {}}}, 'online: the worn look')
        M.closet.choices = function() return {} end
        same({M.closet_online_look()}, {nil, 'none'}, 'online: no look, said')
        same(logged, {}, 'no part raised')
    end,
    -- A stock look on the studio (closet/look.lua's stock suits and head pieces): refused as stock_unread before the
    -- stock is in, then dressed with the suit's variant in its choice. Task OL6: no variant is chosen in the options
    -- layer (neither set_variant nor hold_variant): EVE's own variant and sbo-closet-options.txt stay.
    the_studio_takes_a_stock_look_once_the_stock_is_in = function()
        local dir = os.getenv('TEMP') or os.getenv('TMP') or '.'
        local file = dir .. '\\closet-stock.txt'
        os.remove(file)
        local look = {body = 'SB.S_Var2', pieces = {Hair = 'SB.H'}}
        local loads_var2 = true
        local function wired()
            local M, _, logged, given = wire({}, nil, {folder = dir, slot_online = function() return true end})
            local Fits = require('closet.fits')
            given.fits_mod.word_of, given.fits_mod.defaults = Fits.word_of, Fits.defaults
            given.catalogue = {}
            local shown, chose = {}, {}
            given.studio_part.show = function(c) shown[#shown + 1] = c; return true, 'shown' end
            M.closet_options.variant = function() return 1 end
            M.closet_options.set_variant = function(fit, v) chose[#chose + 1] = fit .. ' ' .. v; return true end
            M.closet_options.hold_variant = function(fit, v) chose[#chose + 1] = 'held ' .. fit .. ' ' .. v; return true end
            M.closet.loads = function(path) return path ~= '/Game/S2.S2' or loads_var2 end
            M.closet.tick()
            given.step_done = true
            M.closet.tick()
            M.closet.tick()
            return M, shown, chose, logged
        end
        local M, shown, _, logged = wired()
        same({M.closet_studio_look(look)}, {false, 'stock_unread'}, 'no stock yet: stock_unread')
        eq(#shown, 0, 'nothing shown')
        same(logged, {}, 'no part raised')
        local Index = require('closet.cache.index')
        local f = assert(io.open(file, 'wb'))
        f:write('sbo-closet-stock 1\n' .. Index.encode({
            ['SB.S'] = {UniqueFitID = 'SB.S', Slot = 'FullOutfit', Origin = 'original',
                Variants = {{Row = 'S', Mesh = '/Game/S.S'}, {Row = 'S_Var2', Mesh = '/Game/S2.S2'}}},
            ['SB.H'] = {UniqueFitID = 'SB.H', Slot = 'Hair', Origin = 'original', Variants = {{}}}}))
        f:close()
        local chose
        M, shown, chose, logged = wired()
        os.remove(file)
        same({M.closet_studio_look(look)}, {true, 'shown'}, 'the stock in: shown')
        same(shown[1], {{fit = 'SB.S', variant = 2}, {fit = 'SB.H', slots = {'Hair'}}}, 'the suit and the hair')
        same(chose, {}, 'no variant chosen in the options layer')
        same({M.closet_studio_look({pieces = {Hair = 'SB.H'}})}, {true, 'shown'}, 'no body: the hair alone')
        same(shown[2], {{fit = 'SB.H', slots = {'Hair'}}}, 'her own suit stays')
        same({M.closet_studio_look({body = 'SB.S', pieces = {Ponytail = 'SB.H'}})}, {false, 'wrong_slot'}, 'checked')
        -- Task OL6b: a variant whose mesh does not load (the dress's loads) is refused as OL5's set_variant refused it.
        loads_var2 = false
        same({M.closet_studio_look(look)}, {false, 'closet: SB.S variant 2: its mesh does not load'}, 'refused')
        eq(#shown, 2, 'nothing shown')
        same({M.closet_studio_look({body = 'SB.S', pieces = {}})}, {true, 'shown'}, 'its first variant loads: shown')
        same(logged, {}, 'no part raised')
    end,
    -- Task OL6: an Online look's suit variant is held by the options layer (hold_variant), never set (set_variant
    -- writes sbo-closet-options.txt). Off Online each pass releases the held variants, never while Online.
    an_online_look_holds_its_variant_and_offline_releases_it = function()
        local STOCK = {['SB.S'] = {UniqueFitID = 'SB.S', Slot = 'FullOutfit', Origin = 'original',
            Variants = {{Row = 'S'}, {Row = 'S_Var2'}}}}
        local was = package.loaded['closet.head.stock']
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function()
                return function() return true, STOCK end, {steps = 1, units = 1, slowest = 0}
            end}
        local good, why = pcall(function()
            local flag, files, chose, worn = true, {}, {}, {}
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true}, {slot_online = function() return flag end})
            local Fits = require('closet.fits')
            given.fits_mod.word_of, given.fits_mod.defaults = Fits.word_of, Fits.defaults
            local helpers = package.loaded.UEHelpers
            package.loaded.UEHelpers = helpers or {GetPlayer = function() return nil end} -- closet/dress.lua's require.
            local Dress = require('closet.dress')
            given.dress_mod.words, given.dress_mod.parse = Dress.words, Dress.parse
            package.loaded['closet.dress'], package.loaded.UEHelpers = nil, helpers
            given.catalogue = {}
            M.link.read_file = function(name) return files[name] end
            M.link.write_now = function(name, text) files[name] = text; return true end
            M.closet_options.variant = function() return 1 end
            M.closet_options.set_variant = function(fit, v) chose[#chose + 1] = 'set ' .. fit .. ' ' .. v; return true end
            M.closet_options.hold_variant = function(fit, v)
                chose[#chose + 1] = 'held ' .. fit .. ' ' .. v
                return true
            end
            M.closet.wear = function(c) worn[#worn + 1] = c; return true, 'worn' end
            M.closet.off = function() worn[#worn + 1] = 'off'; return true, 'closet: off' end
            M.closet.choices_key = function() return #worn end
            M.closet.choices = function() return worn[#worn] end
            eq(M.closet_online_character('c1'), true)
            same({M.closet_wear_look('c1', {body = 'SB.S_Var2', pieces = {}})}, {true}, 'kept')
            given.step_done = true
            M.hud_shown, M.closet_packs.once = true, function() return true end
            for _ = 1, 8 do M.closet.tick() end
            same(worn[1], {{fit = 'SB.S', variant = 2}}, 'worn in its variant')
            same(chose, {'held SB.S 2'}, 'the variant held, not set')
            eq(given.released, nil, 'Online: nothing released')
            -- Task OL6b: a switch to another Online character releases before her own look goes on.
            eq(M.closet_online_character('c2'), true)
            M.closet.tick()
            eq(given.released, 1, 'a switch to c2: released')
            eq(worn[#worn], 'off', 'c2 has no line: her own look')
            flag = false
            M.closet.tick()
            eq(given.released, 2, 'off Online: released')
            M.closet.tick()
            eq(given.released, 3, 'each pass off Online (nothing held: no work)')
            same(logged, {}, 'no part raised')
        end)
        package.loaded['closet.head.stock'] = was
        assert(good, why)
    end,
    -- Review of OL5: closet-stock.txt merged at the title, then a live read in the world that fails (the cut hairs and
    -- a why): the stock is not read for a look, so a stock look is stock_unread, never unknown_body.
    the_studio_look_is_stock_unread_after_a_failed_live_read = function()
        local dir = os.getenv('TEMP') or os.getenv('TMP') or '.'
        local file = dir .. '\\closet-stock.txt'
        local Index = require('closet.cache.index')
        local f = assert(io.open(file, 'wb'))
        f:write('sbo-closet-stock 1\n' .. Index.encode({
            ['SB.S'] = {UniqueFitID = 'SB.S', Slot = 'FullOutfit', Origin = 'original', Variants = {{Row = 'S'}}}}))
        f:close()
        local was = package.loaded['closet.head.stock']
        package.loaded['closet.head.stock'] = {loc_key = function() end, env = function() return {} end,
            steps = function()
                return function()
                    return true, {['SB.Cut'] = {UniqueFitID = 'SB.Cut', Slot = 'Hair', Origin = 'original'}}, 'no table'
                end, {steps = 1, units = 1, slowest = 0}
            end}
        local good, why = pcall(function()
            local M, _, logged, given = wire({}, {['closet.head.stock'] = true},
                {folder = dir, slot_online = function() return true end})
            local Fits = require('closet.fits')
            given.fits_mod.word_of, given.fits_mod.defaults = Fits.word_of, Fits.defaults
            given.catalogue = {}
            given.studio_part.show = function() return true, 'shown' end
            M.closet_options.variant = function() return 1 end
            local look = {body = 'SB.S', pieces = {}}
            M.closet.tick()
            same({M.closet_studio_look(look)}, {false, 'stock_unread'}, 'the kept stock read, not merged yet')
            given.step_done = true
            M.closet.tick()
            M.closet.tick()
            same({M.closet_studio_look(look)}, {true, 'shown'}, 'the kept stock merged: shown')
            M.hud_shown = true
            for _ = 1, 8 do M.closet.tick() end
            same({M.closet_studio_look(look)}, {false, 'stock_unread'}, 'the live read failed: stock_unread')
            same(logged, {}, 'no part raised')
        end)
        package.loaded['closet.head.stock'] = was
        os.remove(file)
        assert(good, why)
    end,
    -- The dress's store is closet/look.lua's Look.offline over M.link's sbo-closet.txt and sbo-closet-offline.txt;
    -- its tick puts the offline look back. The layer's own rules: tests/lua/closet/offline_test.lua.
    the_offline_look_is_kept_aside_through_m_link = function()
        local flag, lines = true, {['sbo-closet.txt'] = 'e\to\tm\t\tA:BaseBody'}
        local link = {store = function(name)
            return {load = function()
                    if lines[name] then return lines[name] end
                    return nil, name .. ': No such file', 2
                end,
                save = function(l) lines[name] = l; return true end,
                clear = function() lines[name] = nil end}
        end}
        local M, _, logged, given = wire({}, nil, {link = link, slot_online = function() return flag end})
        local helpers = package.loaded.UEHelpers
        package.loaded.UEHelpers = helpers or {GetPlayer = function() return nil end} -- closet/dress.lua's require.
        local Dress = require('closet.dress') -- The real one's word form.
        given.dress_mod.parse = Dress.parse
        package.loaded['closet.dress'], package.loaded.UEHelpers = nil, helpers
        eq(given.dress.store.save('e\to\tm\t\tB:BaseBody'), true, 'an Online write')
        eq(lines['sbo-closet-offline.txt'], 'e\to\tm\t\tA:BaseBody', 'the offline look set aside')
        local worn = {}
        M.closet.wear = function(c) worn[#worn + 1] = c; return true, 'worn' end
        M.hud_shown, M.closet_packs.once, flag = true, function() return true end, false
        M.closet.tick()
        same(worn, {{{fit = 'A', slots = {'BaseBody'}}}}, 'offline: worn again')
        eq(lines['sbo-closet.txt'], 'e\to\tm\t\tA:BaseBody', 'back in sbo-closet.txt')
        eq(lines['sbo-closet-offline.txt'], nil, 'the aside file gone')
        same(logged, {}, 'no part raised')
    end,
    -- Task OL8j: Lua keeps 200 locals a function at most. The wiring's new was full, so a merge that added two did not
    -- load. Three more at its top must still load. Free some by a do block as slot_tick's.
    the_wiring_keeps_room_for_three_more_locals = function()
        local f = assert(io.open('mod/StellarBladeOnline/Scripts/closet/wiring.lua', 'rb'))
        local text = f:read('a'); f:close()
        local more, n = text:gsub('\nnew=function%(M%)\r?\n', '%0local spare_1,spare_2,spare_3\n')
        eq(n, 1, 'the top of new')
        local good, why = load(more, '=wiring')
        assert(good, why)
    end,
}
run('wiring_test', tests)
