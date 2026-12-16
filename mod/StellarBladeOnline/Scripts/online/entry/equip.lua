-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Her outfit in Online goes to the SBO server (her decision Q13 b of 2026-12-08): the relay shows other players the
-- outfit the server holds for the played character, never the one the game sends. At each Online entry her whole
-- outfit goes once (her decision of 2026-12-08: nobody shows an empty outfit), every slot, also the pieces the server
-- already holds. Then each part EVE wears (the realm sender's realm_outfit line: suit, hair, earrings, face accessory)
-- that differs from the server's goes there. Each goes with PUT /v1/me/equipped {character, slot, item}, one call at
-- a time through online.entry's API client. The slots are
-- the words SBO-Server's relay reads (its OUTFIT_SLOTS): suit, hair, ear and face; the shell (online/entry/shell.lua)
-- turns them into SB's equip types 5, 8, 10 and 11 at the next load. The server's answer decides: a 200 is what others see; a 409 not_held or a 400
-- unknown_item keeps the server's item for others (a notice says so once per piece), the piece is not sent again until
-- EVE wears another one; no answer, a 429, a 503 or a 5xx sends it again after AGAIN s. The next load dresses EVE from
-- the server's items (the shell). Solo and Coop send nothing: only while online(), a played character is known and
-- this Play's server map came. The realm_outfit line the native part held at that moment is the EVE of before this
-- Play's load (a previous Online session or Coop): only a line with a newer gen is hers. The entry's realm on makes the
-- native watch publish a newer gen once her outfit was read again (online/mmo/acts/outfit.h's again()), also when it
-- equals the older line.
-- shortcut: EVE keeps a refused piece on her own screen until the next load; put the server's item back on her with
-- SB's own actor equip request (its arguments: her actor GUID, the equip type, an item instance of her bucket) once an
-- in-game probe shows how to pass her bucket's item instance.
local Equip={}
Equip.EVERY=2  -- Seconds between two works (each sends one call at most).
Equip.AGAIN=30 -- Seconds before a piece whose call got no answer goes again.
Equip.SLOTS={{part='suit',slot='suit'},{part='hair',slot='hair'},{part='ear',slot='ear'},{part='face',slot='face'}}

-- {suit=, hair=, ear=, face=} (an ItemTable row, '-' for none) and the gen of the first realm_outfit line of a status
-- text, or nil.
function Equip.worn(text)
    local line=('\n'..(text or '')):match('\nrealm_outfit ([^\r\n]*)')
    if not line then return nil end
    local f={}
    for k,v in line:gmatch('(%w+)=(%S+)') do f[k]=v end
    if not math.tointeger(tonumber(f.gen or '')) then return nil end
    local out={}
    for _,s in ipairs(Equip.SLOTS) do
        local row=f[s.part]
        if not row or not (row=='-' or row:match('^[%w_.%-]+$')) then return nil end
        out[s.part]=row
    end
    return out,math.tointeger(tonumber(f.gen))
end

-- o: api() online.entry's API client ({call, busy, null}) or nil; ready() the sign-in holds and no flow call can come;
-- online() true in Online; character() the played character's id or nil; known() the server's equipped map (slot ->
-- item) of this Play's GET /v1/me/online, nil from a Play until that GET answers (a new table each Play); status()
-- the native status text; tell(build) a notice; log(line); clock() seconds.
function Equip.new(o)
    local self={}
    local last=nil      -- The last work's clock.
    local known=nil     -- The Play's map server comes from (o.known()'s table).
    local floor=0       -- The gen of the realm_outfit line when that map came: that line and older are not hers.
    local server={}     -- slot -> item, as the server holds it.
    local refused={}    -- slot -> the row the server refused, '-' for none (not sent again while she wears it).
    local whole={}      -- slot -> true until this Play's whole outfit sent it (a 200 or a refusal).
    local whole_said=false -- This Play's whole outfit was logged.
    local wait={}       -- slot -> the clock before which it is not sent again.
    local calling=false
    local said={}       -- Items whose refusal was told once.

    local function item_of(row) return row~='-' and row or nil end
    -- The first piece that differs from the server's and may go now: slot, row.
    local function next_piece(worn,t)
        for _,s in ipairs(Equip.SLOTS) do
            local row=worn[s.part]
            local want=item_of(row)
            if (whole[s.slot] or want~=server[s.slot]) and refused[s.slot]~=row and t>=(wait[s.slot] or 0) then
                refused[s.slot]=nil
                return s.slot,want
            end
        end
    end
    local function send(id,slot,want)
        local a=o.api()
        local mine=known
        local ok,why=a.call('PUT','/v1/me/equipped',{character=id,slot=slot,item=want or a.null},function(status,v)
            calling=false
            local word=type(v)=='table' and type(v.error)=='string' and v.error or nil
            if known~=mine then return end -- Another Play since: its map came with it.
            if status==200 then
                server[slot],whole[slot]=want,nil
                o.log('entry: equip: '..slot..' '..(want or 'none')..' taken by the SBO server')
            elseif (status==409 and word=='not_held') or (status==400 and word=='unknown_item') then
                refused[slot],whole[slot]=want or '-',nil
                o.log('entry: equip: the SBO server refused '..slot..' '..tostring(want)..' ('..word
                    ..'): other players see '..(server[slot] or 'none'))
                if want and not said[want] then
                    said[want]=true
                    o.tell(function(w) return w.entry.equip_refused end)
                end
            else
                wait[slot]=o.clock()+Equip.AGAIN
                o.log('entry: equip: '..slot..' waits for the SBO server ('..(status==0 and 'no answer' or 'http '
                    ..status..(word and ', '..word or ''))..'): sent again in '..Equip.AGAIN..' s')
            end
        end)
        if ok then calling=true else o.log('entry: equip: '..slot..' not sent: '..tostring(why)) end
    end
    -- The 250 ms tick: the work at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if last and t-last<Equip.EVERY then return end
        last=t
        local map=o.known()
        if map~=known then -- A new Play: the server's map of its character, or nil until its GET answers.
            known,server,refused,wait,whole,whole_said=map,{},{},{},{},false
            for _,s in ipairs(map and Equip.SLOTS or {}) do whole[s.slot]=true end
            for slot,item in pairs(map or {}) do
                if type(slot)=='string' and type(item)=='string' then server[slot]=item end
            end
            local _,gen=Equip.worn(o.status())
            floor=gen or 0
        end
        local id=o.online() and o.character() or nil
        local a=o.api()
        if not id or not known or calling or not a or a.busy() or not o.ready() then return end
        local worn,gen=Equip.worn(o.status())
        if not worn or gen<=floor then return end
        if not whole_said and next(whole) then
            whole_said=true
            o.log('entry: equip: her whole outfit goes to the SBO server (Online entry, gen '..gen..')')
        end
        local slot,want=next_piece(worn,t)
        if slot then send(id,slot,want) end
    end
    return self
end
return Equip
