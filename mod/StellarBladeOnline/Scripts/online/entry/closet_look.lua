-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The played character's closet look in Online goes to the SBO server (Schizo, 2026-12-20: the server look and the
-- closet look match, per Online character). The closet (its closet_online_look export) gives the look EVE wears:
-- {body=, pieces={[slot]=piece}} of SBO's curated pieces, or nil for none (a stock suit or no closet look). When it
-- differs from the look the server holds for that character, it goes with PUT /v1/me/look {character, look} (JSON null
-- for none), one call at a time through online.entry's API client. The server's look of the slot (flow.look(), from
-- GET /v1/me/characters at the Play) is the start: a Play sends nothing while EVE wears it. The character select
-- screen shows the server's look (online/entry/flow.lua).
-- Nothing goes before EVE has stood in a world off the Online map for SETTLE s: the closet wears the kept look once a
-- world shows, and a look read before that is the one of before the Play.
-- shortcut: SETTLE is a wait, not the closet's word that the kept look is on; ask the closet for that word in an
-- export once a game test shows a look sent before it was worn.
-- The server's answer decides: a 200 is held; a 400 (bad_look with its why, or bad_request) is logged and not sent
-- again until the look changes; a 503 closet_closed (the server has no curated list) waits CLOSED s; no answer, a 429
-- or another error sends it again after AGAIN s. Solo and Coop send nothing.
local Send={}
Send.EVERY=2   -- Seconds between two works (each sends one call at most).
Send.AGAIN=30  -- Seconds before a look whose call got no answer goes again.
Send.CLOSED=300 -- Seconds before a look the server could not check goes again.
Send.SETTLE=10 -- Seconds EVE stands in a world off the Online map before her look is read.

local key_of=require('online.entry.flow').look_key

-- o: api() online.entry's API client ({call, busy, null, object}) or nil; ready() the sign-in holds and no flow call
-- can come; online() true in Online; character() the played character's id or nil; known() {look=} of this Play's slot
-- as the server holds it, nil before a Play's select answered (a new table each Play); worn() -> the look EVE wears or
-- nil, and false when the closet module is off; world() EVE stands in a world off the Online map; log(line); clock()
-- seconds.
function Send.new(o)
    local self={}
    local last=nil      -- The last work's clock.
    local known=nil     -- The Play's table the server's look comes from (o.known()).
    local server=nil    -- The look key the server holds.
    local refused=nil   -- The look key the server refused (not sent again while EVE wears it).
    local wait=0        -- The clock before which nothing goes again.
    local since=nil     -- The clock EVE was first seen in a world off the Online map since the Play.
    local calling=false

    local function body(a,id,look)
        if not look then return {character=id,look=a.null} end
        local pieces={}
        for slot,piece in pairs(look.pieces) do pieces[slot]=piece end
        return {character=id,look=a.object({body=look.body,pieces=a.object(pieces)})}
    end
    local function send(a,id,look,key)
        local mine=known
        local ok,why=a.call('PUT','/v1/me/look',body(a,id,look),function(status,v)
            calling=false
            if known~=mine then return end -- Another Play since: its look came with it.
            local word=type(v)=='table' and type(v.error)=='string' and v.error or nil
            if status==200 then
                server,refused=key,nil
                o.log('entry: closet look: '..key..' taken by the SBO server for '..id)
            elseif status==400 then
                refused=key
                local said=type(v)=='table' and type(v.why)=='string' and v.why or nil
                o.log('entry: closet look: the SBO server refused '..key..' ('..tostring(word)..(said and ' '..said or '')
                    ..'): it keeps '..tostring(server))
            elseif status==503 and word=='closet_closed' then
                wait=o.clock()+Send.CLOSED
                o.log('entry: closet look: the SBO server has no curated list (closet_closed): sent again in '
                    ..Send.CLOSED..' s')
            else
                wait=o.clock()+Send.AGAIN
                o.log('entry: closet look: '..key..' waits for the SBO server ('..(status==0 and 'no answer' or 'http '
                    ..status..(word and ', '..word or ''))..'): sent again in '..Send.AGAIN..' s')
            end
        end)
        if ok then calling=true else o.log('entry: closet look: '..key..' not sent: '..tostring(why)) end
    end
    -- The 250 ms tick: the work at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if last and t-last<Send.EVERY then return end
        last=t
        local k=o.known()
        if k~=known then -- A new Play: the server's look of its slot, or nil until its select answers.
            known,refused,wait,since=k,nil,0,nil
            server=k and key_of(k.look) or nil
        end
        local id=o.online() and o.character() or nil
        if not id or not known then since=nil; return end
        if not o.world() then since=nil; return end
        since=since or t
        local a=o.api()
        if calling or t-since<Send.SETTLE or t<wait or not a or a.busy() or not o.ready() then return end
        local look,on=o.worn()
        if on==false then return end
        local key=key_of(look)
        if key==server or key==refused then return end
        send(a,id,look,key)
    end
    return self
end
return Send
