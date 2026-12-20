-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The played character's closet look in Online goes to the SBO server (Schizo, 2026-12-20: the server look and the
-- closet look match, per Online character). The closet (its closet_online_look export) gives the look EVE wears:
-- {body=, pieces={[slot]=piece}} of SBO's curated pieces and SB's stock items ("SB.<row>", Schizo's rule of
-- 2026-12-20). body is nil when the closet wears no suit or body: the pieces go over the suit of her save, sent as
-- body null. With no look it gives nil and a word: 'none' when the closet wears nothing, 'other' for a look that is no
-- Online look (a piece of another mod, say). Only 'none' sends JSON null. A look with no word (a closet older than
-- that word) or 'other' sends nothing: a null would delete the server's look (review of 2026-12-20).
-- The server's look of the slot (flow.look(), from GET /v1/me/characters at the Play) is the start. Nothing goes until
-- EVE is seen wearing that look in a world off the Online map (armed). Before that she may wear the look of before the
-- Play: the closet wears the kept look only once its stock read is done (18.9 s after the world in its game check of
-- 2026-12-08). A server look this PC cannot wear (a piece its curated list lacks) never arms: the server's look stays.
-- A look goes once it held HOLD s, with PUT /v1/me/look {character, look}, one call at a time through online.entry's
-- API client. The server's answer decides. A 200 is held. A 400 (bad_look with its why, or bad_request) is logged and
-- not sent again until the look changes. A 503 closet_closed (the server has no curated list) or a 404 (a server with
-- no look route) waits CLOSED s. No answer, a 429 or another error sends it again after AGAIN s. Solo and Coop send
-- nothing.
local Send={}
Send.EVERY=1   -- Seconds between two works (each sends one call at most).
Send.HOLD=5    -- Seconds a changed look stays the same before it goes (closet browsing sends one call, not 30).
Send.AGAIN=30  -- Seconds before a look whose call got no answer goes again.
Send.CLOSED=300 -- Seconds before a look the server could not check goes again.

local key_of=require('online.entry.flow').look_key

-- o: api() online.entry's API client ({call, busy, null, object}) or nil; ready() the sign-in holds and no flow call
-- can come; online() true in Online; character() the played character's id or nil; known() {look=} of this Play's slot
-- as the server holds it, nil before a Play's select answered or with a server that gave no look (a new table each
-- Play); worn() -> the closet's look and word (see the top), or false when the closet module is off; world() EVE
-- stands in a world off the Online map; log(line); clock() seconds.
function Send.new(o)
    local self={}
    local last=nil      -- The last work's clock.
    local known=nil     -- The Play's table the server's look comes from (o.known()).
    local server=nil    -- The look key the server holds.
    local armed=false   -- EVE was seen in the server's look since the Play.
    local refused=nil   -- The look key the server refused (not sent again while EVE wears it).
    local wait=0        -- The clock before which nothing goes again.
    local held,since=nil,nil -- The changed look key and the clock it was first read.

    local function body(a,id,look)
        if not look then return {character=id,look=a.null} end
        local pieces={}
        for slot,piece in pairs(look.pieces) do pieces[slot]=piece end
        return {character=id,look=a.object({body=look.body or a.null,pieces=a.object(pieces)})}
    end
    local function send(a,id,look,key)
        local mine=known
        local ok,why=a.call('PUT','/v1/me/look',body(a,id,look),function(status,v)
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
            elseif (status==503 and word=='closet_closed') or status==404 then
                wait=o.clock()+Send.CLOSED
                o.log('entry: closet look: the SBO server keeps no looks now ('..(word or 'http '..status)
                    ..'): sent again in '..Send.CLOSED..' s')
            else
                wait=o.clock()+Send.AGAIN
                o.log('entry: closet look: '..key..' waits for the SBO server ('..(status==0 and 'no answer' or 'http '
                    ..status..(word and ', '..word or ''))..'): sent again in '..Send.AGAIN..' s')
            end
        end)
        if not ok then o.log('entry: closet look: '..key..' not sent: '..tostring(why)) end
    end
    -- The 250 ms tick: the work at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if last and t-last<Send.EVERY then return end
        last=t
        local k=o.known()
        if k~=known then -- A new Play: the server's look of its slot, or nil until its select answers.
            known,armed,refused,wait,held,since=k,false,nil,0,nil,nil
            server=k and key_of(k.look) or nil
        end
        local id=o.online() and o.character() or nil
        -- Each return before a look is read starts the hold again: a look held only while EVE wore it counts.
        if not id or not known or not o.world() then held,since=nil,nil; return end
        local look,word=o.worn()
        if look==false then held,since=nil,nil; return end -- The closet module is off.
        if not look and word~='none' then held,since=nil,nil; return end -- No Online look to send (see the top).
        local key=key_of(look)
        if not armed then
            if key~=server then return end
            armed=true
            o.log('entry: closet look: EVE wears the SBO server\'s look '..key..': changes go to the server')
        end
        if key==server or key==refused then held,since=nil,nil; return end
        if key~=held then held,since=key,t; return end
        local a=o.api()
        if t-since<Send.HOLD or t<wait or not a or a.busy() or not o.ready() then return end
        send(a,id,look,key)
    end
    return self
end
return Send
