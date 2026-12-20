-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Stellar Closet: the menu's data model. Pure Lua, no engine calls: what the tabs, rows and tiles list, and the edits
-- of a list of choices {{fit=<UniqueFitID>, slots=<Slot ids, or nil for every piece the fit shows by default>}}
-- (the shape of Dress.plan's input). Edits never touch their input.
-- Full outfit lists every suit of closet/fits.lua's Fits.all (the installed packs' and the hand fits); the fitting tabs
-- list the hand fits' pieces only. The head slots (Hair, Ponytail) list closet/fits.lua's Fits.heads (stock first,
-- then the packs') with the None tile first; a head pick leaves the worn suit on.
-- display = true marks a stock suit or hair (Origin original): closet/equip/rows.lua shows it as a preview-only row
-- unless SB's own list holds it.
local Model = {}
-- Words (lower case, in a toggle's name) -> the section of a piece with no hand map slot and no piece hint
-- (closet/cns_import.lua's PIECE_WORDS found none), checked in order.
Model.SECTION_WORDS = {{'skin', 'BaseBody'}, {'body', 'BaseBody'}, {'hair', 'Hair'}, {'hood', 'Headwear'},
    {'mask', 'Mask'}, {'strap', 'ChestHardware'}, {'chain', 'Necklace'}}

-- custom: Custom fits only (the region tabs and the Body tab: Original suits are worn whole only, from Full outfit).
-- Every suit: the hand fits and the pack suits (a sidecar gives a pack suit its pieces).
-- Kept until the catalogue changes (fits.PACKS, fits.REV, fits.BY_ID, as closet/fits.lua's Fits.REV says): the Mix and
-- Match page's body list reads every body slot's tiles over each base body. With 1041 packs, sorting them again at
-- each call froze the game for 91 s (game check of c62583f72, 7 Dec 2026). Callers never change the list.
local sorted = {}
local function sorted_fits(fits, custom)
    if sorted.packs ~= fits.PACKS or sorted.rev ~= fits.REV or sorted.by_id ~= fits.BY_ID then
        sorted = {packs = fits.PACKS, rev = fits.REV, by_id = fits.BY_ID}
    end
    local key = custom and 'custom' or 'all'
    if sorted[key] then return sorted[key] end
    local ids = {}
    for id in pairs(fits.all()) do
        if not custom or fits.origin(id) == 'custom' then ids[#ids + 1] = id end
    end
    table.sort(ids)
    sorted[key] = ids
    return ids
end

-- o = {slots=closet.slots, fits=closet.fits, installed=function(fit)->bool, known=function(fit)->bool|nil (dress's
-- cached installed answer, no load; nil: not asked yet), preload=function(paths, what)->step|nil (closet/wiring.lua's
-- async route), log=function(line) (m.warm's lines), presets=closet/presets.lua's or nil (its
-- favourites: no filter row or favourite marks without it; presets live only on the Equipment page's Presets page),
-- owned=function(fit_id, key)->bool (default all true: a tile is locked while not installed or not owned; see owned below),
-- filter=function()->the filter row's list: 'all', 'favourites', 'original' (Shift Up's own suits) or 'custom' (the
-- pack and hand outfits), pictures=true with sbo closet thumbs (a Clear preview pictures row then)}
-- rows('full') lists Full outfit's rows; any other tab lists none.
function Model.new(o)
    local Slots, Fits = o.slots, o.fits
    local m = {}
    -- o.owned(fit_id, key) -> bool: the shop's hook (a piece is locked while not owned). No hook: everything is owned.
    -- locked is display data only: no production code reads it yet. Phase 3 must gate page.lua's Select (as row.unavailable),
    -- dress's saved-choice restore and presets' pick with this same hook, or a not-owned tile is still worn.
    local owned = o.owned or function() return true end

    -- The slot words a choice wears (Slot or Slot.Key): its own list, or the pieces its fit shows by default when
    -- worn whole (Fits.whole_pieces: none of a sidecar's). The base body (base: Fits.base_body of the look) worn whole
    -- wears BaseBody when it has Skin: a part picked over it keeps it as the picked base body (revised Ruling 6).
    local function slots_of(choice, base)
        if choice.slots then return choice.slots end
        local fit = Fits.get(choice.fit)
        if choice.fit == base and next(fit.Skin or {}) ~= nil then return {'BaseBody'} end
        local out = {}
        for _, piece in ipairs(Fits.whole_pieces(fit)) do
            if not piece.Off then out[#out + 1] = Fits.word_of(piece) end
        end
        return out
    end

    -- A fit's piece in a slot, or nil. The pseudo slot BaseBody has no piece: a fit with Skin gives one named after
    -- its outfit (closet/dress.lua's Dress.plan wears that outfit's body).
    function m.piece(fit_id, slot)
        local fit = Fits.get(fit_id)
        if slot == 'BaseBody' and fit and next(fit.Skin or {}) ~= nil then return {Name = fit.Outfit} end
        return Fits.piece(fit_id, slot)
    end


    local function is_head(slot) return Slots.group(slot) == 'head' end

    -- Closet menu game test (2026-12-20): the curated Battle Queen rows showed with no curated pak. A curated fit
    -- (fit.Curated: closet/packs.lua's curated sidecar) is listed, as a row, a tile or a count, only while its mesh
    -- loads (o.installed), so its rows show once the curated pak is in. Every other fit is listed as before (locked
    -- when it does not load).
    -- Game test of 86a9b4bcb: o.installed loaded each curated mesh on the game thread at its first ask. With no curated
    -- pak each miss cost about 80 ms (a walk, a LoadAsset that finds nothing, a walk, the registry): the Equipment
    -- page's first pass took 1746 ms for 21 curated meshes, the Head page's open from SB's empty Earring tile 118 ms
    -- for BQ_Crown. Now listed reads o.known (dress's cached answer, no load); a curated fit not known yet is not
    -- listed and m.warm asks its mesh async, then checks it (a find, no load). No o.known: o.installed as before.
    local stale = true -- A curated fit not known yet: m.warm has work.
    local function listed(id, fit)
        if not (fit and fit.Curated) then return true end
        if not o.known then return o.installed(id) end
        local k = o.known(id)
        if k == nil then stale = true end
        return k == true
    end
    -- The curated meshes not known yet asked async (o.preload(paths, what) -> a step that answers true once done, as
    -- closet/presets.lua's warm), then each checked by o.installed: in memory, or in closet/dress.lua's Dress.LATE,
    -- so no load on the game thread. A step a call; true while it has work (closet/wiring.lua's packs_tick runs it in a
    -- world). No route (no EVE): not listed until a later call, one line a Lua load.
    local warming, route_said = nil, false
    m.rev = 0 -- Bumped when m.warm lists a curated fit that was not listed before.
    local function say(line) if o.log then o.log(line) end end
    function m.warm()
        if not warming then
            if not (stale and o.known) then return false end
            stale = false
            local ids, paths = {}, {}
            for id, fit in pairs(Fits.PACKS) do
                if fit.Curated and fit.Mesh and fit.Mesh ~= '' and o.known(id) == nil then ids[#ids + 1] = id end
            end
            if #ids == 0 then return false end
            table.sort(ids)
            for i, id in ipairs(ids) do paths[i] = Fits.PACKS[id].Mesh end
            local fine, step = pcall(o.preload or function() return nil, 'no route' end, paths, 'closet curated meshes')
            if not (fine and type(step) == 'function') then
                if not route_said then
                    route_said = true
                    local why = fine and (step or 'no route') or step
                    say('model: no async load of the curated meshes (' .. tostring(why)
                        .. '): they are not listed until a later try')
                end
                return false
            end
            warming = {ids = ids, step = step}
            return true
        end
        if warming.step then
            local fine, done = pcall(warming.step)
            if fine and not done then return true end
            if not fine then say('model: the async load of the curated meshes stopped (' .. tostring(done) .. ')') end
            warming.step = nil
            return true -- Checked at the next call: the last poll and the checks in a call each.
        end
        local found = false
        for _, id in ipairs(warming.ids) do found = o.installed(id) == true or found end
        -- Review of OL7d: a cache of what is listed (closet/equip/page_model.lua's counts, an open page's rows) keys on
        -- m.rev too: a curated fit found here was not listed before.
        if found then m.rev = m.rev + 1 end
        say(('model: %d curated mesh(es) asked async, then checked'):format(#warming.ids))
        warming = nil
        return false
    end

    -- The suits' pieces in a slot (not BaseBody) that m.tiles lists, in sorted_fits order, kept until the catalogue
    -- changes (as sorted_fits): each {id, fit = its pinned variant (Ruling 17), piece, own}. A Role body's pieces
    -- (one with no Hide: Ayane's are parts over another base body) are own with a Role body as the base body
    -- (role_base): listed only when that fit is the base body; with none, the first by fit of each word is listed
    -- (Ruling 7). by[family] = those of the fits of that body family, in the same order (m.count reads one family).
    local cands = {}
    local function candidates(slot, role_base)
        if cands.packs ~= Fits.PACKS or cands.rev ~= Fits.REV or cands.by_id ~= Fits.BY_ID then
            cands = {packs = Fits.PACKS, rev = Fits.REV, by_id = Fits.BY_ID}
        end
        local key = slot .. (role_base and '+' or '-')
        if cands[key] then return cands[key] end
        local list, by, seen = {}, {}, {}
        for _, id in ipairs(sorted_fits(Fits, true)) do
            local fit = Fits.pinned(id)
            local other = fit.Role == 'body' and #(fit.Hide or {}) == 0
            local need = fit.Body or 'eve'
            for _, piece in ipairs(fit.Pieces or {}) do
                local word = Fits.word_of(piece)
                if piece.Slot == slot and not (other and not role_base and seen[word]) then
                    local e = {id = id, fit = fit, piece = piece, own = other and role_base or nil}
                    list[#list + 1] = e
                    by[need] = by[need] or {}
                    table.insert(by[need], e)
                    if other and not role_base then seen[word] = true end
                end
            end
        end
        cands[key] = {list = list, by = by}
        return cands[key]
    end

    -- Why a body slot's piece (a candidates entry) does not fit the look's family and base body: nil when it fits,
    -- else the family it needs, or for a piece whose OnlyOn does not list the base body the Outfit of the first base
    -- body it lists (Ruling 18). On a Base body (a compat sidecar's) only sidecar parts fit: a fit with no Role
    -- (a loose outfit) needs that body's Outfit (Schizo 7 Dec 2026: "only it's available parts become available"), and
    -- so does a part of Shift Up's own suit mesh (game check of 9 Dec 2026, Ayane: those suits carry only the skin they
    -- show, so their parts clip through a Base body's whole skin).
    -- A Shift Up suit mesh: Art/Character/PC/CH_P_EVE_* right under /Game/, a DLC_n/ or a CNSRepacked/<hash>/ copy;
    -- not CH_P_EVE_Head or _Hair, nor a pack's own folder (/Game/Moonling/Art/Character/PC/CH_P_EVE_Lupa_01, Minervha).
    local function stock_suit(mesh)
        local rest = (mesh or ''):lower()
        rest = rest:match('^/game/cnsrepacked/[^/]+/(.*)') or rest:match('^/game/(.*)') or ''
        rest = rest:gsub('^dlc_%d+/', '')
        local folder = rest:match('^art/character/pc/(ch_p_eve_[^/]*)/')
        return folder ~= nil and folder ~= 'ch_p_eve_head' and folder ~= 'ch_p_eve_hair'
    end
    local function need_of(e, family, base)
        local need = e.fit.Body or 'eve'
        if need ~= family then return need end
        -- The Base body's own pieces always fit it, whatever its mesh (Repacked Horsen is a repacked CH_P_EVE_09).
        if not e.fit.Role or (e.id ~= base and stock_suit(e.fit.Mesh)) then
            local b = Fits.get(base)
            if b and b.Base then return b.Outfit end
        end
        local only = e.piece.OnlyOn
        if not only or #only == 0 then return nil end
        for _, on in ipairs(only) do if on == base then return nil end end
        return (Fits.get(only[1]) or {}).Outfit or only[1]
    end

    -- Every suit's id by origin, sorted by name in any case then by id, kept until the catalogue changes (as
    -- sorted_fits). Game check of 51995e9f (test-all, 9 Dec 2026): sorting 1111 suits again at each call (two lower()
    -- strings a compare) made 'our suit rows listed in 12-17 ms', one pass over the 8 ms budget at each list fill.
    local by_origin = {}
    -- locked is read on first use, once: o.installed loads the outfit's mesh on the game thread, so a menu of many
    -- packs loads only the rows it shows. One metatable for every row (no closure a row).
    local lazy = {__index = function(row, k)
        if k ~= 'locked' then return nil end
        rawset(row, 'locked', not (o.installed(rawget(row, 'whole')) and owned(rawget(row, 'whole'))))
        return row.locked
    end}
    function m.rows(tab)
        local out = {}
        if tab == 'full' then
            -- With presets (their favourites): the filter row.
            local presets = o.presets
            if presets then out[#out + 1] = {filter = true} end
            local show = presets and o.filter and o.filter() or 'all'
            -- Every suit (the pack fits and the hand fits, Fits.all) by name in any case, then by id; Shift Up's own
            -- suits after the others, under the Original header. The filter on Favourites keeps the favourites only,
            -- on Original or Custom the suits of that origin only.
            local b = by_origin
            if b.packs ~= Fits.PACKS or b.rev ~= Fits.REV or b.by_id ~= Fits.BY_ID then
                local all = Fits.all()
                b = {packs = Fits.PACKS, rev = Fits.REV, by_id = Fits.BY_ID, all = all, custom = {}, original = {}}
                for id in pairs(all) do table.insert(b[Fits.origin(id)], id) end
                local low = {}
                for id, fit in pairs(all) do low[id] = fit.Outfit:lower() end
                local function by_name(x, y)
                    if low[x] ~= low[y] then return low[x] < low[y] end
                    return x < y
                end
                table.sort(b.custom, by_name)
                table.sort(b.original, by_name)
                by_origin = b
            end
            local all = b.all
            for _, origin in ipairs({'custom', 'original'}) do
                local header = origin == 'original'
                for _, id in ipairs(b[origin]) do
                    if (show == 'all' or show == origin or show == 'favourites' and presets.is_fav(id))
                        and listed(id, all[id]) then
                        if header then header = false; out[#out + 1] = {header = 'original'} end
                        local fit = all[id]
                        out[#out + 1] = setmetatable({whole = id, outfit = fit.Outfit, pack = fit.Pack,
                            fav = presets and presets.is_fav(id) or nil,
                            display = origin == 'original' or nil}, lazy)
                    end
                end
            end
            -- Clear preview pictures (the camera hint row's Preview picture makes them, closet/equip/page.lua).
            if o.pictures then out[#out + 1] = {clear_thumbs = true} end
            out[#out + 1] = {reset = true} -- Reset Stellar Closet, last.
            return out
        end
        return out
    end

    -- The options page of a pack outfit ({} for an outfit with no pack controls and one variant): {header=its name},
    -- {variant=true} with two variants or more, then each section ({section=<Slot id or 'Other'>, toggles={slots}})
    -- followed by its pieces ({toggle=<material slot>, name=, desc=, controls=true when a material control is on its
    -- slots}), sections in closet/slots.lua's order, Other last. A follower (ControlledBy) and a second toggle on one
    -- material slot get no row. A piece's section: the hand map's piece (or skin: Body) on its slot, else its piece
    -- hint's slot, else a word of Model.SECTION_WORDS in its name, else Other. A hair's pieces are all in Parts and
    -- cover no control: its controls are rows of Other. A part made from a mesh slot carries part=<its place>.
    -- The piece whose toggle is open (open: its material slot) has its controls as rows right below it: each finish
    -- ({finish=n}, TextureOptions), colour ({colour=n}, VectorControls) and, when custom(n) says its colour is Custom,
    -- its channels ({channel=n, c='r'|'g'|'b'|'a'}, those its Sliders show: R, G, B when left out), each number
    -- ({number=n}, ScalarControls); n is the control's place in its list. A piece's slots: its own and its followers'.
    -- The controls on a slot no piece has close the Other section, always shown. The Shape section ({section='Shape',
    -- toggles={}}) lists each shape key ({shape=n}), then {reset_fit=true} (Reset this outfit) is the last row.
    -- Control rows carry name= and desc= (the pack's DisplayName and Description); followers get no row.
    -- depth= says how deep a row sits under its section row (none: the header, Variant, a section, Reset this outfit):
    -- a piece, a loose control and a shape key 1, a piece's control 2 (of=its piece's name), a channel one more than
    -- its colour.
    -- worn: the slots the shown look wears of the fit (nil: worn whole). A body slot named (the fit worn as pieces):
    -- no toggle rows, as closet/dress.lua's Dress.plan puts the toggles on a fit worn whole only. Every control is
    -- then a row of Other. A head slot named keeps them: the head part applies them.
    function m.options(fit_id, open, custom, worn)
        local fit = Fits.get(fit_id)
        local cfg = fit and fit.Controls
        if not cfg then return {} end
        local function list_of(kind) return type(cfg[kind]) == 'table' and cfg[kind] or {} end
        local pieces = false
        for _, slot in ipairs(worn or {}) do pieces = pieces or Slots.group(Fits.base(slot)) ~= 'head' end
        local list = pieces and {} or list_of('MaterialToggles')
        -- Game check of b4548f6d6: Battle Queen's Top alone on the Body page listed the pack's pubic hair, skin and
        -- heels colours. Worn as pieces (no BaseBody among them), only the controls whose material chain (the
        -- leader and its followers) touches a worn piece's materials (a sidecar piece's Materials, a hint's
        -- MaterialIndex) are rows; shape keys stay. No worn piece with materials: every control, as before.
        local keep, body_worn = nil, false
        for _, slot in ipairs(worn or {}) do body_worn = body_worn or Fits.base(slot) == 'BaseBody' end
        if pieces and not body_worn then
            local words = {}
            for _, slot in ipairs(worn) do words[slot] = true end
            for _, piece in ipairs(fit.Pieces or {}) do
                local word = piece.Key and (piece.Slot .. '.' .. piece.Key) or piece.Slot
                if words[word] or words[piece.Slot] then
                    for _, index in ipairs(piece.Materials or {}) do keep = keep or {}; keep[index] = true end
                end
            end
            for _, h in ipairs(fit.Hints or {}) do
                if words[h.Slot] and type(h.MaterialIndex) == 'number' then
                    keep = keep or {}; keep[math.tointeger(h.MaterialIndex)] = true
                end
            end
        end
        local function text(v) return type(v) == 'string' and v ~= '' and v or nil end
        -- The control rows of each material slot: finishes, colours (with their channels), numbers.
        local on_slot, any = {}, #list > 0 or #(fit.Variants or {}) > 1
        for _, kind in ipairs({{'TextureOptions', 'finish'}, {'VectorControls', 'colour'}, {'ScalarControls', 'number'},
            {'ShapeKeys', 'shape'}}) do
            local controls = list_of(kind[1])
            local hit = nil -- With keep: the leaders whose chain touches a kept material.
            if keep and kind[2] ~= 'shape' then
                hit = {}
                for _, c in ipairs(controls) do
                    local i = type(c) == 'table' and type(c.MaterialIndex) == 'number' and math.tointeger(c.MaterialIndex)
                    if i and keep[i] then hit[Fits.leader(controls, c)] = true end
                end
            end
            for n, c in ipairs(controls) do
                local index = type(c) == 'table' and type(c.MaterialIndex) == 'number'
                    and math.tointeger(c.MaterialIndex)
                if type(c) == 'table' and Fits.leader(controls, c) == c and (index or kind[2] == 'shape')
                    and (not hit or hit[c]) then
                    any = true
                    local key = index or 'shape'
                    on_slot[key] = on_slot[key] or {}
                    table.insert(on_slot[key],
                        {[kind[2]] = n, name = text(c.DisplayName) or '', desc = text(c.Description)})
                    if kind[2] == 'colour' and custom and custom(n) then
                        local sliders = type(c.Sliders) == 'table' and c.Sliders or {true, true, true, false}
                        for i, ch in ipairs({'r', 'g', 'b', 'a'}) do
                            if sliders[i] then table.insert(on_slot[key], {channel = n, c = ch}) end
                        end
                    end
                end
            end
        end
        if not any then return {} end
        local hand, hints = {}, {}
        for index in pairs(fit.Skin or {}) do hand[index] = 'BaseBody' end
        for _, piece in ipairs(fit.Pieces or {}) do
            -- A head fit's one piece (closet/fits.lua's Fits.pack) names no materials.
            for _, index in ipairs(piece.Materials or {}) do hand[index] = piece.Slot end
        end
        for _, h in ipairs(fit.Hints or {}) do hints[h.MaterialIndex] = hints[h.MaterialIndex] or h.Slot end
        local function index_of(t)
            local i = type(t) == 'table' and type(t.MaterialIndex) == 'number' and math.tointeger(t.MaterialIndex)
            return i and i >= 0 and i or nil
        end
        -- Each piece's slots: its own, then its followers'. A hair's parts cover none: its pack's controls stay rows
        -- of Other (game check of 6baae99f: one part per mesh slot took every control of [BG3] Shadowheart).
        local covers, covered = {}, {}
        for _, t in ipairs(fit.Slot == 'Hair' and {} or list) do
            local index, lead = index_of(t), type(t) == 'table' and index_of(Fits.leader(list, t))
            if index and lead and not covered[index] then
                covers[lead] = covers[lead] or {}
                table.insert(covers[lead], index)
                covered[index] = true
            end
        end
        local sections, seen = {}, {}
        for _, t in ipairs(list) do
            local index = index_of(t)
            if index and not seen[index] and Fits.leader(list, t) == t then
                seen[index] = true
                local name = type(t.DisplayName) == 'string' and t.DisplayName or ''
                -- A hair's toggles are its parts (closet/fits.lua's hair_parts): one Parts section.
                local id = fit.Slot == 'Hair' and 'Parts' or hand[index] or hints[index]
                for _, pair in ipairs(Model.SECTION_WORDS) do
                    if not id and name:lower():find(pair[1], 1, true) then id = pair[2] end
                end
                id = id or 'Other'
                if not sections[id] then sections[id] = {}; sections[#sections + 1] = id end
                -- part: a hair part made from a mesh slot (closet/fits.lua's hair_parts), its place; nil: the pack's.
                local piece = {toggle = index, name = name, section = id, desc = text(t.Description), depth = 1,
                    part = math.tointeger(t.Part)}
                local rows = {}
                for _, i in ipairs(covers[index] or {}) do
                    for _, row in ipairs(on_slot[i] or {}) do
                        row.depth, row.of = row.channel and 3 or 2, not row.channel and name or nil
                        rows[#rows + 1] = row
                    end
                end
                piece.controls = #rows > 0 or nil
                table.insert(sections[id], piece)
                if open == index then
                    for _, row in ipairs(rows) do table.insert(sections[id], row) end
                end
            end
        end
        -- The controls of the slots no piece has: at the end of Other.
        local loose = {}
        for index, rows in pairs(on_slot) do
            if index ~= 'shape' and not covered[index] then loose[#loose + 1] = index end
        end
        table.sort(loose)
        for _, index in ipairs(loose) do
            if not sections.Other then sections.Other = {}; sections[#sections + 1] = 'Other' end
            for _, row in ipairs(on_slot[index]) do
                row.depth = row.channel and 2 or 1
                table.insert(sections.Other, row)
            end
        end
        table.sort(sections, function(a, b) return (Slots.order(a) or math.huge) < (Slots.order(b) or math.huge) end)
        if on_slot.shape then
            for _, row in ipairs(on_slot.shape) do row.depth = 1 end
            sections[#sections + 1], sections.Shape = 'Shape', on_slot.shape
        end
        local out = {{header = fit.Outfit}}
        if #(fit.Variants or {}) > 1 then out[2] = {variant = true} end
        for _, id in ipairs(sections) do
            local row = {section = id, toggles = {}}
            out[#out + 1] = row
            for _, piece in ipairs(sections[id]) do
                if piece.toggle then row.toggles[#row.toggles + 1] = piece.toggle end
                out[#out + 1] = piece
            end
        end
        out[#out + 1] = {reset_fit = true}
        return out
    end

    -- slot's tiles: None (left out in a slot of the base body's Defaults), then each piece {fit, slot=<its word, Slot.Key
    -- for a keyed piece>, name, sub=<its Sub>?, ...}. A head slot lists its head fits, then the pieces in it of the head fits of Role head (the Peak Form Head's
    -- piercings, always: Ruling 4 of the mix and match plan), then the suits' pieces in it (Battle Queen's Crown).
    -- With choices (the worn look) a suit's piece whose body family is not the base body's (Fits.family) has
    -- unavailable=<the family it needs>, or for a piece whose OnlyOn does not list the base body the Outfit name of
    -- the first base body it lists (Ruling 18 of the mix and match plan); a base body tile never has. A sidecar fit's
    -- pieces are its pinned variant's (Fits.pinned, Ruling 17). A Role body fit's pieces are listed only when it is
    -- the base body (Fits.base_body); with no Role body as the base body, once per word (Ruling 7). One with Hide (its
    -- skin hidden when worn as parts) is listed as parts too.
    function m.tiles(slot, choices)
        local base = choices and Fits.base_body(choices)
        -- No None in a slot of the base body's Defaults (SBO_Eve's bra and panty): never a free None (owner answer 3
        -- of the curated bodies spec). closet/dress.lua wears the default while no worn piece claims the slot.
        local out = {{none = true}}
        for _, piece in ipairs(base and Fits.defaults(Fits.pinned(base)) or {}) do
            if piece.Slot == slot then out = {} end
        end
        -- locked read on first use, as a head tile's (counting tiles loaded every mesh).
        local function piece_tile(id, fit, piece, need)
            return setmetatable({fit = id, slot = Fits.word_of({Slot = slot, Key = piece.Key}), name = piece.Name,
                outfit = fit.Outfit, pack = fit.Pack, off = piece.Off, covers = piece.Covers, also = piece.Occupies,
                sub = piece.Sub, unavailable = need}, {__index = function(tile, k)
                    if k ~= 'locked' then return nil end
                    rawset(tile, 'locked', not (o.installed(id) and owned(id, piece.Key)))
                    return tile.locked
                end})
        end
        if is_head(slot) then
            for _, id in ipairs(Fits.heads(slot)) do
                local fit = Fits.get(id)
                if listed(id, fit) then
                    -- locked is read on first use, once (as a Full row's): o.installed loads the mesh. An empty Mesh
                    -- (SB.Ponytail_None) has nothing to load: installed.
                    out[#out + 1] = setmetatable({fit = id, slot = slot, name = fit.Pieces[1].Name,
                        outfit = fit.Outfit, pack = fit.Pack, display = fit.Origin == 'original' or nil},
                        {__index = function(tile, k)
                            if k ~= 'locked' then return nil end
                            rawset(tile, 'locked', fit.Mesh ~= '' and not (o.installed(id) and owned(id)))
                            return tile.locked
                        end})
                end
            end
            local ids = {}
            for id, fit in pairs(Fits.PACKS) do
                if fit.Role == 'head' and fit.Slot ~= slot and not fit.Unlisted and listed(id, fit) then
                    ids[#ids + 1] = id
                end
            end
            table.sort(ids)
            for _, id in ipairs(ids) do
                local fit = Fits.get(id)
                for _, piece in ipairs(fit.Pieces) do
                    if piece.Slot == slot then out[#out + 1] = piece_tile(id, fit, piece) end
                end
            end
        end
        local family = choices and Fits.family(choices)
        if slot == 'BaseBody' then
            for _, id in ipairs(sorted_fits(Fits, true)) do
                local piece = m.piece(id, slot)
                if piece and listed(id, Fits.get(id)) then out[#out + 1] = piece_tile(id, Fits.pinned(id), piece) end
            end
            return out
        end
        local role_base = base ~= nil and (Fits.get(base) or {}).Role == 'body'
        -- A head slot's piece fits any base body (the Head page, Schizo 5 Dec 2026).
        local body = family and not is_head(slot)
        for _, e in ipairs(candidates(slot, role_base).list) do
            if (not e.own or e.id == base) and listed(e.id, e.fit) then
                out[#out + 1] = piece_tile(e.id, e.fit, e.piece, body and need_of(e, family, base) or nil)
            end
        end
        return out
    end

    -- How many tiles of slots choices can wear, as m.tiles lists them (neither None nor unavailable), and of how many
    -- fits other than its base body. A body slot reads only the pieces of the base body's family: the Mix and Match
    -- page counts this for every base body.
    function m.count(slots, choices)
        local family, base = Fits.family(choices), Fits.base_body(choices)
        local role_base = base ~= nil and (Fits.get(base) or {}).Role == 'body'
        local n, others, seen = 0, 0, {}
        local function add(id)
            n = n + 1
            if id ~= base and not seen[id] then seen[id] = true; others = others + 1 end
        end
        for _, slot in ipairs(slots) do
            if slot == 'BaseBody' or is_head(slot) then
                for _, tile in ipairs(m.tiles(slot, choices)) do
                    if not tile.none and not tile.unavailable then add(tile.fit) end
                end
            else
                for _, e in ipairs(candidates(slot, role_base).by[family] or {}) do
                    if (not e.own or e.id == base) and not need_of(e, family, base) and listed(e.id, e.fit) then
                        add(e.id)
                    end
                end
            end
        end
        return n, others
    end
    -- Whether slots have one tile choices can wear, as m.count counts them, stopping at the first (the Mix and Match
    -- grid's greyed regions, no count). sub: only the pieces of that subcategory (a piece's own Sub when it is in the
    -- set subs, else its slot's Slots.sub), as page_model's region rows.
    function m.any(slots, choices, sub, subs)
        local family, base = Fits.family(choices), Fits.base_body(choices)
        local role_base = base ~= nil and (Fits.get(base) or {}).Role == 'body'
        subs = subs or {}
        local function in_sub(slot, own) return sub == nil or (subs[own] and own or Slots.sub(slot)) == sub end
        for _, slot in ipairs(slots) do
            if slot == 'BaseBody' or is_head(slot) then
                for _, tile in ipairs(m.tiles(slot, choices)) do
                    if not tile.none and not tile.unavailable and in_sub(slot, tile.sub) then return true end
                end
            else
                for _, e in ipairs(candidates(slot, role_base).by[family] or {}) do
                    if (not e.own or e.id == base) and not need_of(e, family, base) and in_sub(slot, e.piece.Sub)
                        and listed(e.id, e.fit) then
                        return true
                    end
                end
            end
        end
        return false
    end

    -- The fit that wears slot in choices and its word there (Slot or Slot.Key), or nil.
    function m.worn(choices, slot)
        local base = Fits.base_body(choices)
        for _, choice in ipairs(choices) do
            for _, s in ipairs(slots_of(choice, base)) do
                if Fits.base(s) == slot then return choice.fit, s end
            end
        end
        return nil
    end

    -- Wearing fit whole: the head choices (Hair, Ponytail fits) of choices stay on.
    function m.whole(fit, choices)
        local out = {{fit = fit}}
        for _, choice in ipairs(choices or {}) do
            local worn = Fits.get(choice.fit)
            if worn and is_head(worn.Slot) then out[#out + 1] = choice end
        end
        return out
    end

    -- Wear fit's piece in slot, a word (Slot or Slot.Key; fit=nil: wear nothing there). Every worn piece that uses
    -- its slot, or a slot the new piece occupies, comes off, whatever outfit it belongs to. A whole-outfit choice that
    -- loses a piece becomes an explicit list of its slots first. slot BaseBody picks fit's body (nil: the body
    -- rule's): the old base body's worn pieces move to the new one's piece of the same word when both are of one
    -- family (Peak Form and Peak Form: Skin Suit). A head fit's pieces (Role head) come off with another face; one
    -- of them takes another face off. The base body worn whole (Fits.base_body) becomes the picked BaseBody when a
    -- part is picked over it: the look's parts of another body family then come off.
    function m.choose(choices, slot, fit)
        local piece = fit and m.piece(fit, slot)
        -- No piece there (its sidecar dropped by closet/dress.lua's guard after its row was read): nothing to wear.
        if fit and not piece then return choices end
        local taken = {[Fits.base(slot)] = true}
        for _, s in ipairs(piece and piece.Occupies or {}) do taken[s] = true end
        local family = slot == 'BaseBody' and fit and Fits.get(fit).Body
        local carried = {}
        local head = fit and Fits.get(fit).Role == 'head'
        local function clashes(fit_id, s)
            local p = Fits.piece(fit_id, s)
            if taken[Fits.base(s)] then return true end
            -- A head's pieces (the Peak Form Head's piercings) go with its face: another face takes them off. One of
            -- them takes another face off.
            local theirs = (Fits.get(fit_id) or {}).Role == 'head'
            if fit_id ~= fit and (taken.Face and theirs or head and Fits.base(s) == 'Face') then return true end
            for _, occupied in ipairs(p and p.Occupies or {}) do
                if taken[occupied] then return true end
            end
            return false
        end
        local out, target, base, promoted = {}, nil, Fits.base_body(choices), false
        for _, choice in ipairs(choices) do
            -- A whole outfit with no piece map (a pack fit, closet/fits.lua) cannot be split: it comes off whole.
            -- A head pick never takes the suit off: the suit's pieces are not the head's.
            local kept = {}
            local lost = not choice.slots and not is_head(Fits.base(slot))
                and #Fits.whole_pieces(Fits.get(choice.fit)) == 0
            local body = false
            for _, s in ipairs(slots_of(choice, base)) do body = body or s == 'BaseBody' end
            local carry = body and family and choice.fit ~= fit and Fits.get(choice.fit).Body == family
            for _, s in ipairs(slots_of(choice, base)) do
                if clashes(choice.fit, s) then lost = true
                elseif carry and Fits.piece(fit, s) then lost = true; carried[#carried + 1] = s
                else kept[#kept + 1] = s end
            end
            local copy
            if choice.fit == fit then
                target, copy = #out + 1, {fit = choice.fit, slots = kept}
            elseif lost or choice.slots then
                copy = {fit = choice.fit, slots = lost and kept or {table.unpack(choice.slots)}}
            else
                copy = {fit = choice.fit}
            end
            if not copy.slots or #copy.slots > 0 or choice.fit == fit then out[#out + 1] = copy end
            for _, s in ipairs(choice.fit == base and not choice.slots and copy.slots or {}) do
                promoted = promoted or s == 'BaseBody'
            end
        end
        if fit then
            if not target then out[#out + 1] = {fit = fit, slots = {}} target = #out end
            table.insert(out[target].slots, slot)
            table.move(carried, 1, #carried, #out[target].slots + 1, out[target].slots)
        end
        -- The base body worn whole is now the picked BaseBody: Dress.plan leaves out the look's parts of another
        -- family (Ruling 14), so they come off rather than read as worn. The new pick stays.
        if promoted then
            local own = Fits.get(base).Body or 'eve'
            for i = #out, 1, -1 do
                local f = Fits.get(out[i].fit)
                local heads = #(out[i].slots or {}) > 0 -- Head slots alone (a suit's Crown) fit any base body.
                for _, s in ipairs(out[i].slots or {}) do heads = heads and is_head(Fits.base(s)) end
                if out[i].slots and out[i].fit ~= base and out[i].fit ~= fit and f.Role ~= 'head'
                    and not is_head(f.Slot) and not heads and (f.Body or 'eve') ~= own then table.remove(out, i) end
            end
        end
        for i = #out, 1, -1 do
            if out[i].slots and #out[i].slots == 0 then table.remove(out, i) end
        end
        return out
    end

    return m
end

return Model
