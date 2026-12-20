-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- An Online look: the SBO server's form of a closet look (PUT /v1/me/look, SBO-Server branch closet-look),
-- {body=<UniqueFitID>, pieces={[<Slot>]=<UniqueFitID>}}, over SBO's curated catalogue. Bodies are the curated entries
-- with Base; pieces are the curated parts entries of exactly one piece. The body's Defaults (SBO_Eve's bra and panty)
-- are never in a look: closet/dress.lua wears them while no piece claims their slot.
-- items: the raw pack catalogue (closet/packs.lua's catalogue(): {[id]=item}, a curated item has Curated and its
-- sidecar entry in Closet).
-- Look.online(o) keeps one look per Online character in sbo-closet-online.txt, one line per character:
-- <id><tab><the look's choices as Dress.words writes them>.
local Dress = require('closet.dress')
local Fits = require('closet.fits')
local Look = {FILE = 'sbo-closet-online.txt'}

-- Whether id is a character id the file takes (the server's id rule).
function Look.valid_id(id)
    return type(id) == 'string' and #id >= 1 and #id <= 128 and id:match('^[%w_%.%-]+$') ~= nil
end

local function curated(items, id)
    local item = items[id]
    return item and item.Curated and item.Closet or nil
end
local function body_of(items, id)
    local c = curated(items, id)
    return c and c.Base and c or nil
end
local function piece_of(items, id)
    local c = curated(items, id)
    return c and c.Role == 'parts' and #(c.Pieces or {}) == 1 and c.Pieces[1] or nil
end
local function sorted(pieces)
    local slots = {}
    for slot in pairs(pieces) do slots[#slots + 1] = slot end
    table.sort(slots)
    return slots
end

-- true, or false and the server's why word: bad_request (shape), unknown_body, unknown_piece, wrong_slot,
-- not_on_body, overlap, checked in that order over every piece.
-- bad_request as the server's putLook: a key besides body and pieces, or a body, slot or piece id off the id rule.
function Look.check(look, items)
    if type(look) ~= 'table' or not Look.valid_id(look.body) or type(look.pieces) ~= 'table' then
        return false, 'bad_request'
    end
    for k in pairs(look) do
        if k ~= 'body' and k ~= 'pieces' then return false, 'bad_request' end
    end
    for slot, id in pairs(look.pieces) do
        if not (Look.valid_id(slot) and Look.valid_id(id)) then return false, 'bad_request' end
    end
    if not body_of(items, look.body) then return false, 'unknown_body' end
    local slots = sorted(look.pieces)
    for _, slot in ipairs(slots) do
        if not piece_of(items, look.pieces[slot]) then return false, 'unknown_piece' end
    end
    for _, slot in ipairs(slots) do
        if piece_of(items, look.pieces[slot]).Slot ~= slot then return false, 'wrong_slot' end
    end
    for _, slot in ipairs(slots) do
        local on = piece_of(items, look.pieces[slot]).OnlyOn
        local fits = on == nil
        for _, b in ipairs(on or {}) do fits = fits or b == look.body end
        if not fits then return false, 'not_on_body' end
    end
    -- A piece's Occupies slots count as claimed: no two pieces claim one slot.
    local claimed = {}
    for _, slot in ipairs(slots) do claimed[slot] = true end
    for _, slot in ipairs(slots) do
        for _, s in ipairs(piece_of(items, look.pieces[slot]).Occupies or {}) do
            if claimed[s] then return false, 'overlap' end
            claimed[s] = true
        end
    end
    return true
end

-- A checked look as the closet's choices, as its screens build them: the body picked as BaseBody, then each piece
-- by its slot word, in slot order.
function Look.choices(look, items)
    local out = {{fit = look.body, slots = {'BaseBody'}}}
    for _, slot in ipairs(sorted(look.pieces)) do
        local id = look.pieces[slot]
        out[#out + 1] = {fit = id, slots = {Fits.word_of(piece_of(items, id))}}
    end
    return out
end

-- The look of worn choices, or nil when any choice is not a curated body or a curated one-piece parts entry worn as
-- its piece, when there is no body or when the look does not pass Look.check.
function Look.of(choices, items)
    local look = {pieces = {}}
    for _, c in ipairs(choices or {}) do
        local body, piece = body_of(items, c.fit), piece_of(items, c.fit)
        if body and not look.body then
            local defaults = {}
            for _, p in ipairs(Fits.defaults(body)) do defaults[Fits.word_of(p)] = true end
            local picked = c.slots == nil
            for _, s in ipairs(c.slots or {}) do
                if s == 'BaseBody' then picked = true elseif not defaults[s] then return nil end
            end
            if not picked then return nil end
            look.body = c.fit
        elseif piece and c.slots and #c.slots == 1 and c.slots[1] == Fits.word_of(piece)
            and not look.pieces[piece.Slot] then
            look.pieces[piece.Slot] = c.fit
        else
            return nil
        end
    end
    if not look.body or not Look.check(look, items) then return nil end
    return look
end

-- Whether worn choices leave no look to keep: none worn, or a stock suit (a fit of Origin original in FullOutfit).
local function no_look(choices)
    if not choices or #choices == 0 then return true end
    for _, c in ipairs(choices) do
        local f = Fits.get(c.fit)
        if f and f.Origin == 'original' and f.Slot == 'FullOutfit' then return true end
    end
    return false
end

-- Each Online character's own look. o: dress (closet/dress.lua's: wear, off, choices, choices_key), items() (the raw
-- catalogue), online() (true while Online), character() (the Online character's id, or nil), ready() (true once a
-- look may go on: a world with the catalogue merged), read(name) (the file's text or nil), write(name, text) (true,
-- or false), log.
-- While Online with a known id: a new id wears its kept look once ready() (her own look with none), tried again each
-- pass while the dress refuses it as busy; each later change of the worn look is kept under that id (a stock suit or
-- no closet look clears the line, any other look that is not an Online look leaves it). Off Online nothing.
function Look.online(o)
    local self = {}
    local lines = nil -- {[id] = words}, read at first use.
    local cur, pending, key = nil, false, nil -- The Online character, its wear still due, the choices kept.
    local function words_of(line)
        local w = {}
        for word in line:gmatch('%S+') do w[#w + 1] = word end
        return w
    end
    local function load()
        if lines then return lines end
        lines = {}
        for line in (o.read(Look.FILE) or ''):gmatch('[^\r\n]+') do
            local id, words = line:match('^([^\t]*)\t(.*)$')
            local w = words_of(words or '')
            local choices = Look.valid_id(id) and #w > 0 and Dress.parse(w)
            if choices then lines[id] = words
            else o.log('online look: a bad line of ' .. Look.FILE .. ' skipped: ' .. line) end
        end
        return lines
    end
    local function put(id, look)
        local words = look and Dress.words(Look.choices(look, o.items())) or nil
        if load()[id] == words then return true end
        lines[id] = words
        local ids, text = {}, {}
        for i in pairs(lines) do ids[#ids + 1] = i end
        table.sort(ids)
        for _, i in ipairs(ids) do text[#text + 1] = i .. '\t' .. lines[i] .. '\n' end
        if o.write(Look.FILE, table.concat(text)) then return true end
        o.log('online look: ' .. Look.FILE .. ' not written')
        return false, Look.FILE .. ' not written'
    end
    -- false while the dress refuses as busy (SBO's own state holds her body: closet/dress.lua's held()).
    local function wear_kept(id)
        local line = load()[id]
        if line then
            local fine, why = o.dress.wear(Dress.parse(words_of(line)))
            if fine then return true end
            if tostring(why):find('^closet: not while ') then return false end
            -- Never another character's look: her own look back.
            o.log('online look: the look of ' .. id .. ' did not go on (' .. tostring(why) .. '): her own look back')
        end
        o.dress.off()
        return true
    end
    function self.tick()
        if not o.online() then cur, pending = nil, false; return end
        local id = o.character()
        if not Look.valid_id(id) then id = nil end
        if id ~= cur then cur, pending = id, id ~= nil end
        if not cur then return end
        if pending then
            if not o.ready() or not wear_kept(cur) then return end
            pending = false
            key = o.dress.choices_key()
            return
        end
        local k = o.dress.choices_key()
        if k == key then return end
        key = k
        local choices = o.dress.choices()
        local look = Look.of(choices, o.items())
        if look or no_look(choices) then put(cur, look) end
    end
    -- closet_wear_look: look (nil clears) kept under id; worn now when id is the Online character. Off Online:
    -- refused, the file untouched.
    function self.keep(id, look)
        if not o.online() then return false, 'offline' end
        if not Look.valid_id(id) then return false, 'bad_request' end
        if look ~= nil then
            local fine, why = Look.check(look, o.items())
            if not fine then return false, why end
        end
        local saved, why = put(id, look)
        if not saved then return false, why end
        if not (id == cur and not pending) then return true end
        local fine, said
        if look then fine, said = o.dress.wear(Look.choices(look, o.items())) else fine, said = o.dress.off() end
        key = o.dress.choices_key()
        return fine, said
    end
    -- closet_online_look: the worn Online look, or nil.
    function self.worn()
        if not o.online() then return nil end
        return Look.of(o.dress.choices(), o.items())
    end
    return self
end

return Look
