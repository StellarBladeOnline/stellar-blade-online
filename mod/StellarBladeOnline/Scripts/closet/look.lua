-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- An Online look: the SBO server's form of a closet look (PUT /v1/me/look, SBO-Server branch closet-look),
-- {body=<id or nil>, pieces={[<slot word>]=<id>}}. The body is a curated entry with Base, or a stock suit: SB.<its
-- ItemTable row> (closet/suits.lua), SB.<a variant's row> for a colour variant past the first. No body: SB's own suit
-- stays (head pieces over it). Pieces are the curated parts entries of exactly one piece under their Slot. The stock
-- head pieces of closet/head/stock.lua go under its slot words Hair, Ponytail, EarringL and Glasses. The body's
-- Defaults (SBO_Eve's bra and panty) are never in a look: closet/dress.lua wears them while no piece claims their slot.
-- items: the raw pack catalogue (closet/packs.lua's catalogue(): {[id]=item}, a curated item has Curated and its
-- sidecar entry in Closet) with the stock items (SB. ids, Origin original) merged in.
-- unread (Look.check, Look.of): true while the stock items are not read: an SB. id is then refused as stock_unread.
-- Look.online(o) keeps one look per Online character in sbo-closet-online.txt, one line per character:
-- <id><tab><the look's choices as Dress.words writes them>, a stock suit's word its look id (the variant's).
-- Look.offline(o) keeps EVE's offline look (sbo-closet.txt's line) aside in sbo-closet-offline.txt while Online.
local Dress = require('closet.dress')
local Fits = require('closet.fits')
local Look = {FILE = 'sbo-closet-online.txt', ASIDE = 'sbo-closet-offline.txt'}
-- The stock head slot words a look takes (closet/head/stock.lua's slot_of and its fixed ponytail and empty ids).
Look.HEAD = {Hair = true, Ponytail = true, EarringL = true, Glasses = true}

-- Whether id is a character id the file takes (the server's id rule).
function Look.valid_id(id)
    return type(id) == 'string' and #id >= 1 and #id <= 128 and id:match('^[%w_%.%-]+$') ~= nil
end
local function stock_id(id) return type(id) == 'string' and id:sub(1, 3) == 'SB.' end
-- The server's rule for a body or piece id: an SB. id has 1 to 125 characters after SB.
local function valid_fit(id) return Look.valid_id(id) and (not stock_id(id) or #id >= 4) end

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
local function stock_of(items, id)
    local item = stock_id(id) and items[id]
    return item and item.Origin == 'original' and item or nil
end
local function suit(item) return item and item.Slot == 'FullOutfit' and item or nil end
-- A stock suit id as its suit's id and variant: its own id (variant nil: the one worn), or a variant's SB.<row>.
local function suit_of(items, id)
    if suit(stock_of(items, id)) then return id, nil end
    if not stock_id(id) or items[id] then return nil end
    for base, item in pairs(items) do
        if suit(stock_of(items, base)) then
            for v, x in ipairs(item.Variants or {}) do
                if v > 1 and x.Row and 'SB.' .. x.Row == id then return base, v end
            end
        end
    end
    return nil
end
-- A stock suit's look id in variant v: its own id for the first, else SB.<the variant's row>; nil with no such row.
local function suit_id(items, base, v)
    if v == 1 then return base end
    local x = (items[base].Variants or {})[v]
    return x and x.Row and 'SB.' .. x.Row or nil
end
local function head_of(items, id)
    local item = stock_of(items, id)
    return item and Look.HEAD[item.Slot] and item or nil
end
-- A piece's Slot and its piece entry (nil for a stock one) by id, or nil when the closet has no such piece.
local function slot_of(items, id)
    local p = piece_of(items, id)
    if p then return p.Slot, p end
    local h = head_of(items, id)
    return h and h.Slot or nil
end
local function sorted(pieces)
    local slots = {}
    for slot in pairs(pieces) do slots[#slots + 1] = slot end
    table.sort(slots)
    return slots
end

-- true, or false and the server's why word: bad_request (shape), wrong_slot (an SB. piece under a slot word besides
-- Look.HEAD's, as the server's check), stock_unread, unknown_body, unknown_piece, wrong_slot, not_on_body, overlap,
-- checked in that order over every piece.
-- bad_request as the server's putLook: a key besides body and pieces, no body and no piece, or a body, slot or piece id
-- off the id rule (an SB. id with nothing after SB.).
function Look.check(look, items, unread)
    if type(look) ~= 'table' or type(look.pieces) ~= 'table' or look.body ~= nil and not valid_fit(look.body)
        or look.body == nil and next(look.pieces) == nil then
        return false, 'bad_request'
    end
    for k in pairs(look) do
        if k ~= 'body' and k ~= 'pieces' then return false, 'bad_request' end
    end
    local any = stock_id(look.body)
    for slot, id in pairs(look.pieces) do
        if not (Look.valid_id(slot) and valid_fit(id)) then return false, 'bad_request' end
        any = any or stock_id(id)
    end
    for slot, id in pairs(look.pieces) do
        if stock_id(id) and not Look.HEAD[slot] then return false, 'wrong_slot' end
    end
    if any and unread then return false, 'stock_unread' end
    local base = look.body and (body_of(items, look.body) and look.body or suit_of(items, look.body))
    if look.body and not base then return false, 'unknown_body' end
    local slots = sorted(look.pieces)
    for _, slot in ipairs(slots) do
        if not slot_of(items, look.pieces[slot]) then return false, 'unknown_piece' end
    end
    for _, slot in ipairs(slots) do
        if slot_of(items, look.pieces[slot]) ~= slot then return false, 'wrong_slot' end
    end
    for _, slot in ipairs(slots) do
        local on = piece_of(items, look.pieces[slot])
        on = on and on.OnlyOn
        local fits = on == nil
        for _, b in ipairs(on or {}) do fits = fits or b == base end
        if not fits then return false, 'not_on_body' end
    end
    -- A piece's Occupies slots count as claimed: no two pieces claim one slot.
    local claimed = {}
    for _, slot in ipairs(slots) do claimed[slot] = true end
    for _, slot in ipairs(slots) do
        local p = piece_of(items, look.pieces[slot])
        for _, s in ipairs(p and p.Occupies or {}) do
            if claimed[s] then return false, 'overlap' end
            claimed[s] = true
        end
    end
    return true
end

-- A checked look as the closet's choices, as its screens build them: a curated body picked as BaseBody or a stock
-- suit worn whole with variant (the one held before the wear: closet/options.lua's hold_variant; the studio wears it
-- alone), then each piece by its slot word, in slot order.
function Look.choices(look, items)
    local out = {}
    if body_of(items, look.body) then out[1] = {fit = look.body, slots = {'BaseBody'}}
    elseif look.body then
        local base, v = suit_of(items, look.body)
        out[1] = {fit = base, variant = v or 1}
    end
    for _, slot in ipairs(sorted(look.pieces)) do
        local id = look.pieces[slot]
        local p = piece_of(items, id)
        out[#out + 1] = {fit = id, slots = {p and Fits.word_of(p) or slot}}
    end
    return out
end

-- The look of worn choices, or nil when any choice is not a curated body, a stock suit worn whole, a curated one-piece
-- parts entry worn as its piece or a stock head piece in its slot, or when the look does not pass Look.check. A stock
-- suit's variant: the one its id names, else the choice's variant, else the one worn (closet/fits.lua's pack fit).
function Look.of(choices, items, unread)
    local look = {pieces = {}}
    for _, c in ipairs(choices or {}) do
        local body, piece, head = body_of(items, c.fit), piece_of(items, c.fit), head_of(items, c.fit)
        local base, v = suit_of(items, c.fit)
        if body and not look.body then
            local defaults = {}
            for _, p in ipairs(Fits.defaults(body)) do defaults[Fits.word_of(p)] = true end
            local picked = c.slots == nil
            for _, s in ipairs(c.slots or {}) do
                if s == 'BaseBody' then picked = true elseif not defaults[s] then return nil end
            end
            if not picked then return nil end
            look.body = c.fit
        elseif base and not c.slots and not look.body then
            look.body = suit_id(items, base, v or c.variant or (Fits.get(base) or {}).Variant or 1)
            if not look.body then return nil end
        elseif piece and c.slots and #c.slots == 1 and c.slots[1] == Fits.word_of(piece)
            and not look.pieces[piece.Slot] then
            look.pieces[piece.Slot] = c.fit
        elseif head and (not c.slots or #c.slots == 1 and c.slots[1] == head.Slot) and not look.pieces[head.Slot] then
            look.pieces[head.Slot] = c.fit
        else
            return nil
        end
    end
    if not Look.check(look, items, unread) then return nil end
    return look
end

-- closet_online_look's answer for worn choices: the look; nil and 'none' when none is worn (the line goes); nil and
-- 'other' for any other look that is no Online look (the line stays).
local function answer(choices, items, unread)
    local look = Look.of(choices, items, unread)
    if look then return look end
    return nil, (not choices or #choices == 0) and 'none' or 'other'
end

-- Each Online character's own look. o: dress (closet/dress.lua's: wear, off, choices, choices_key), items() (the raw
-- catalogue with the stock items), stock() (true once the stock items are read), variant(fit, v) (a stock suit's
-- variant chosen before its wear: true, or false and why), online() (true while Online), character() (the Online
-- character's id, or nil), ready() (true once a look may go on: a world with the catalogue merged), read(name) (the
-- file's text or nil), write(name, text) (true, or false), log, release() (optional: the variants the earlier
-- character's look held go, closet/options.lua's release; called when the Online character changes from a known one).
-- While Online with a known id: a new id wears its kept look once ready() (her own look with none), tried again each
-- pass while the dress refuses it as busy or a kept SB. id waits for stock(); each later change of the worn look (a
-- variant pick alone too) is kept under that id (answer's 'none' clears the line, its 'other' leaves it). Off Online
-- nothing.
function Look.online(o)
    local self = {}
    local lines = nil -- {[id] = words}, read at first use.
    -- The Online character, its wear still due, the choices kept and Fits.REV then (a variant pick changes only that).
    local cur, pending, key, rev = nil, false, nil, nil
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
        local words = nil
        if look then
            local choices = Look.choices(look, o.items())
            -- A stock suit's word is the look's body id: its variant comes back with it. While the stock is unread the
            -- suit is not in the items (Look.choices gives {fit = nil, variant = 1}): the id is kept raw all the same.
            for _, c in ipairs(choices) do if c.variant then c.fit, c.variant = look.body, nil end end
            words = Dress.words(choices)
        end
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
    -- false while the dress refuses as busy (SBO's own state holds her body: closet/dress.lua's held()) or a kept SB.
    -- id waits for the stock read.
    local function wear_kept(id)
        local line = load()[id]
        if line then
            local kept = Dress.parse(words_of(line))
            for _, c in ipairs(kept) do c.variant = 1 end -- A suit's own id in a line is its first variant.
            local look = Look.of(kept, o.items(), not o.stock())
            if not look and not o.stock() and (' ' .. line):find(' SB.', 1, true) then return false end
            local choices = look and Look.choices(look, o.items())
            local fine, why = choices ~= nil, 'not a look the closet has'
            for _, c in ipairs(choices or {}) do
                if fine and c.variant then fine, why = o.variant(c.fit, c.variant) end
            end
            if fine then fine, why = o.dress.wear(choices) end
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
        if id ~= cur then
            -- The earlier character's variants never stay on the next one, her look or her own look.
            if cur and o.release then o.release() end
            cur, pending = id, id ~= nil
        end
        if not cur then return end
        if pending then
            if not o.ready() or not wear_kept(cur) then return end
            pending = false
            key, rev = o.dress.choices_key(), Fits.REV
            return
        end
        local k = o.dress.choices_key()
        if k == key and Fits.REV == rev then return end
        key, rev = k, Fits.REV
        local look, why = answer(o.dress.choices(), o.items(), not o.stock())
        if why ~= 'other' then put(cur, look) end
    end
    -- closet_wear_look: look (nil clears) kept under id. When id is the Online character the tick wears it as a
    -- switch does: once ready(), tried again each pass while the dress refuses it as busy. Off Online: refused, the
    -- file untouched. While the stock is not read a look with an SB. id is kept after the shape checks: its wear waits
    -- for the stock and checks the rest then.
    function self.keep(id, look)
        if not o.online() then return false, 'offline' end
        if not Look.valid_id(id) then return false, 'bad_request' end
        if look ~= nil then
            local fine, why = Look.check(look, o.items(), not o.stock())
            if not fine and why ~= 'stock_unread' then return false, why end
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
        return answer(o.dress.choices(), o.items(), not o.stock())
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
