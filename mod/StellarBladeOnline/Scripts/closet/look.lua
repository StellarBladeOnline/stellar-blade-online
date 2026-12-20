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
-- Look.offline(o) keeps EVE's offline look (sbo-closet.txt's line) aside in sbo-closet-offline.txt while Online.
local Dress = require('closet.dress')
local Fits = require('closet.fits')
local Look = {FILE = 'sbo-closet-online.txt', ASIDE = 'sbo-closet-offline.txt'}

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

-- closet_online_look's answer for worn choices: the look; nil and 'none' when they leave no look to keep (the line
-- goes); nil and 'other' for any other look that is no Online look (the line stays).
local function answer(choices, items)
    local look = Look.of(choices, items)
    if look then return look end
    return nil, no_look(choices) and 'none' or 'other'
end

-- Each Online character's own look. o: dress (closet/dress.lua's: wear, off, choices, choices_key), items() (the raw
-- catalogue), online() (true while Online), character() (the Online character's id, or nil), ready() (true once a
-- look may go on: a world with the catalogue merged), read(name) (the file's text or nil), write(name, text) (true,
-- or false), log.
-- While Online with a known id: a new id wears its kept look once ready() (her own look with none), tried again each
-- pass while the dress refuses it as busy; each later change of the worn look is kept under that id (answer's 'none'
-- clears the line, its 'other' leaves it). Off Online nothing.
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
        local look, why = answer(o.dress.choices(), o.items())
        if why ~= 'other' then put(cur, look) end
    end
    -- closet_wear_look: look (nil clears) kept under id. When id is the Online character the tick wears it as a
    -- switch does: once ready(), tried again each pass while the dress refuses it as busy. Off Online: refused, the
    -- file untouched.
    function self.keep(id, look)
        if not o.online() then return false, 'offline' end
        if not Look.valid_id(id) then return false, 'bad_request' end
        if look ~= nil then
            local fine, why = Look.check(look, o.items())
            if not fine then return false, why end
        end
        local saved, why = put(id, look)
        if not saved then return false, why end
        if id == cur then pending = true end
        return true
    end
    -- closet_online_look: the worn Online look, or nil and answer's word ('other' off Online). 'other' too while a
    -- wear is due (a switch the tick has not done yet, a same-id keep not on yet): the worn look is not this
    -- character's yet.
    function self.worn()
        if not o.online() then return nil, 'other' end
        local id = o.character()
        if not Look.valid_id(id) then id = nil end
        if pending or id ~= cur then return nil, 'other' end
        return answer(o.dress.choices(), o.items())
    end
    return self
end

-- The offline look kept aside while Online. o: store (link.store of sbo-closet.txt: closet/dress.lua's line),
-- aside (link.store of Look.ASIDE), online(), ready() (as Look.online's), dress() (the dress, at the tick), log,
-- guard (optional: the dress's crash guard store, sbo-closet-restoring.txt).
-- self.store is the dress's store. Its first write while Online first copies sbo-closet.txt's line (none: an empty
-- line) into the aside file, unless that file is there already: an earlier Online stretch's, never replaced. Online
-- writes then go to sbo-closet.txt as before, so the dress can still give her own look back from its fields. A read
-- that fails (not a missing file) writes nothing. Offline, the line goes back into sbo-closet.txt and the aside file
-- goes: at the restore's read of a Lua load (a reload or a game start), or once ready() after Online this Lua load,
-- when the tick wears it again (tried again each pass while the dress refuses it as busy). A crash guard left by an
-- Online restore names the Online look: it goes with the put-back, so the restore never drops the offline line for it.
-- Offline writes are refused while an aside file would bring its older line back over them at the next load: one this
-- Lua load's restore could not read (put back first once it reads), or one its removal left (removed again first).
function Look.offline(o)
    local self = {}
    local taken = false -- The aside file holds the offline look (seen or written while Online).
    local was = false -- Online this Lua load: offline again, the tick puts the look back.
    local due = nil -- The line put back, to wear ('' for none).
    -- Offline writes wait while an aside file would bring its older line back over them at the next load: one this Lua
    -- load's restore could not read (unread), or one still there after its clear (stuck).
    local unread, stuck = false, false
    local said = {}
    local function fields(line)
        local f = {}
        for x in (line .. '\t'):gmatch('([^\t]*)\t') do f[#f + 1] = x end
        return f
    end
    local function failed(what, e)
        if not said[what] then said[what] = true; o.log('offline look: ' .. what .. ': ' .. tostring(e)) end
        return false, what
    end
    -- The aside line ('' for none), false with no aside file, or nil and why when it cannot be read.
    local function aside()
        local line, e, code = o.aside.load()
        if line then return line end
        if not e then return '' end
        if code == 2 then return false end
        return nil, e
    end
    local function set_aside()
        was = true
        if taken then return true end
        local kept, e = aside()
        if kept == nil then return failed('cannot read ' .. Look.ASIDE, e) end
        if kept == false then
            local line, e2, code = o.store.load()
            if not line and e2 and code ~= 2 then return failed('cannot read sbo-closet.txt', e2) end
            local saved, why = o.aside.save(line or '')
            if not saved then return failed('cannot write ' .. Look.ASIDE, why) end
            o.log('offline look set aside in ' .. Look.ASIDE .. ': ' .. (line or 'none'))
        end
        taken = true
        return true
    end
    -- The aside line back in sbo-closet.txt, the aside file gone: the line, false with none, nil after an error.
    local function put_back()
        local line, e = aside()
        if line == nil then failed('cannot read ' .. Look.ASIDE, e); return nil end
        if line == false then return false end
        if line == '' then o.store.clear() else
            local saved, why = o.store.save(line)
            if not saved then failed('cannot write sbo-closet.txt', why); return nil end
        end
        -- Before the aside goes: a cut here leaves both files. The next load puts the line back and drops the guard.
        local guarded = o.guard and o.guard.load()
        if type(guarded) == 'string' and guarded ~= '' and guarded ~= (fields(line)[5] or '') then o.guard.clear() end
        o.aside.clear()
        taken = false
        o.log('offline look back from ' .. Look.ASIDE .. ': ' .. (line ~= '' and line or 'none'))
        -- core/link.lua's clear drops os.remove's answer.
        stuck = aside() ~= false
        if stuck then failed(Look.ASIDE .. ' not removed', 'offline writes wait until it goes') end
        return line
    end
    -- Before an offline write: nil, or false and why it waits. An unread aside file goes back first once it reads.
    local function held()
        if unread then
            if put_back() == nil then
                return failed('sbo-closet.txt not written while ' .. Look.ASIDE .. ' cannot be read',
                    'its older line would come back over this look at the next load')
            end
            unread = false
        end
        if stuck then
            o.aside.clear()
            stuck = aside() ~= false
            if stuck then return failed(Look.ASIDE .. ' not removed') end
        end
    end
    self.store = {
        save = function(line)
            if o.online() then
                local fine, why = set_aside()
                if not fine then return false, why end
            else
                local fine, why = held()
                if fine == false then return false, why end
            end
            return o.store.save(line)
        end,
        clear = function()
            if o.online() then
                if not set_aside() then return end
            elseif held() == false then return end
            return o.store.clear()
        end,
        -- An aside file that cannot be read: no look this Lua load, no offline write while it stays unread.
        load = function()
            if not o.online() then
                unread = put_back() == nil
                if unread then return nil end
            end
            return o.store.load()
        end,
    }
    function self.tick()
        if o.online() then was = true; return end
        if not (was or due) or not o.ready() then return end
        if not due then
            local line = put_back()
            -- Offline writes wait for the put-back too: else this older line comes back over a newer look.
            if line == nil then unread = true; return end
            was = false
            if not line then return end
            due = line
        end
        local f = fields(due)
        local words = {}
        for w in (f[5] or ''):gmatch('%S+') do words[#words + 1] = w end
        local choices = #words > 0 and Dress.parse(words)
        local fine, why = false, 'no look'
        if choices then
            fine, why = o.dress().wear(choices)
            if not fine and tostring(why):find('^closet: not while ') then return end
        end
        if not fine then
            if due ~= '' then
                o.log('offline look: did not go on (' .. tostring(why) .. '): her own look, the line kept')
            end
            o.dress().off()
            -- The next Lua load's restore tries it again.
            if due ~= '' then o.store.save(due) end
        end
        due = nil
    end
    return self
end

return Look
