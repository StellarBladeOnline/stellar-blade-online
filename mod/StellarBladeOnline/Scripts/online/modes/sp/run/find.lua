-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/run/find.lua: Quick join (sbo sp quick <tier>). It asks for the public session list, joins the best
-- open run of the tier and hosts a public run of that tier when none lets EVE in. The player is told which of the two
-- happened. After a join the host's own offer brings EVE into the run (online/modes/sp/coop.lua).
-- The best row is the one with the lowest wave, then the most players, then the list's order (best ping first). A row
-- counts with a valid run word, the wanted tier, a free place and a wave up to C.LAST_JOIN.
-- shortcut: two players who press it together both host. Upgrade: search once more before hosting.
local Find={}
Find.TRIES=3 -- Joins at most.
-- In passes of 250 ms.
Find.STALE=8 -- A finished list not seen searching by then is taken: the search ended between two status reads, or one
-- under 5 s old answered for ours.
Find.LIST=80 -- For the list to come.
Find.ENTER=48 -- For Steam to let EVE into the lobby.
Find.LET_IN=120 -- For the host to let her in once she is in the lobby.

-- A session row's run from the end of its rules word, _sp<tier><wave, two digits> (coop.lua's list_word writes it):
-- the tier and the wave, or nil. last: the last wave with an open door.
function Find.read(word,last)
    local tier,wave=tostring(word or ''):match('_sp([1-6])(%d%d)$')
    wave=tonumber(wave)
    if wave and wave<=last then return tonumber(tier),wave end
end
-- The best open run of that tier in link.list()'s rows, or nil. tried: lobbies already asked, by id.
function Find.best(rows,tier,last,tried)
    local best
    for _,r in ipairs(rows or {}) do
        local t,wave=Find.read(r.rules,last)
        local n,most=tostring(r.players or ''):match('^(%d+)/(%d+)$')
        n,most=tonumber(n),tonumber(most)
        if t==tier and n and n<most and not tried[r.lobby]
            and (not best or wave<best.wave or wave==best.wave and n>best.n) then
            best={lobby=r.lobby,wave=wave,n=n}
        end
    end
    return best
end

-- o: link (core/link.lua's list, request, mode, friend), last (coop.lua's LAST_JOIN), on() (true while public runs are
-- there: false ends a search), ready(tier) (true, or false and why the tier cannot start), host(tier) (starts a public
-- run), hosting() (its session is on its way), unhost() (gives that up), tell(build) (an on-screen line), log(line).
function Find.new(o)
    local link=o.link
    local self={}
    local t=nil -- {step='list'|'enter'|'leave'|'host', tier, left (passes), tried, n (joins), rows}
    local function say(key) o.tell(function(w) return w.sp.start[key] end) end
    local function host()
        o.log('quick join: no open run of tier '..t.tier..' let EVE in: she hosts one')
        local ok,why=o.host(t.tier)
        if ok then t.step='host' say('quick_host') return end
        o.log('quick join: the public run did not start: '..tostring(why))
        t=nil
        say('not_open')
    end
    local function next_join()
        local best=t.n<Find.TRIES and Find.best(t.rows,t.tier,o.last,t.tried)
        if not best then return host() end
        t.tried[best.lobby],t.n=true,t.n+1
        o.log('quick join: try '..t.n..', lobby '..best.lobby..' at wave '..best.wave)
        if link.request('join '..best.lobby)==false then return next_join() end
        t.step,t.left,t.inside='enter',Find.ENTER,false
    end
    function self.on() return o.on() end
    -- What it does now: nil (nothing), 'list', 'enter', 'leave' or 'host'.
    function self.step() return t and t.step end
    -- sbo sp quick <tier>. True and what happens, or false and why.
    function self.start(tier)
        if not o.on() then return false,'sbo sp quick: public runs are not open' end
        if t then return false,'sbo sp quick: a search is under way: sbo sp quick off ends it' end
        if link.mode()~='none' then return false,'sbo sp quick: leave the session first (sbo leave)' end
        local ok,why=o.ready(tier)
        if not ok then return false,why end
        ok,why=link.request('list public')
        if ok==false then return false,why end
        t={step='list',tier=tier,left=Find.LIST,age=0,tried={},n=0}
        return true,'Survival Protocol: tier '..tier..': looking for an open run'
    end
    -- sbo sp quick off: the search, the join or the session on its way ends. False with nothing to end.
    function self.cancel()
        if not t then return false,'sbo sp quick: no search is under way' end
        local step=t.step
        t=nil
        if step=='list' then link.request('list stop')
        elseif step=='enter' then link.request('leave') -- A join still on its way is left once it is in.
        elseif step=='host' then o.unhost() end
        return true,'Survival Protocol: the search ends'
    end
    -- Every 250 ms, after the link's pass.
    function self.tick()
        if not t then return end
        if not o.on() then self.cancel() return end
        if t.step=='host' then
            if not o.hosting() then t=nil end
            return
        end
        t.left=t.left-1
        local mode=link.mode()
        if t.step=='list' then
            if mode~='none' then t=nil return end -- She joined or hosts something else meanwhile.
            local s,rows=link.list()
            t.age=t.age+1
            t.seen=t.seen or s~=nil and s.state=='searching'
            local mine=s~=nil and s.tab=='public' and (t.seen or t.age>=Find.STALE)
            if mine and s.state=='done' then t.rows=rows return next_join() end
            if mine and s.state=='failed' or t.left<=0 then return next_join() end
        elseif t.step=='enter' then
            local _,linked=link.friend()
            if mode=='host' then t=nil return end
            if mode=='guest' and linked then
                o.log('quick join: EVE is in')
                t=nil
                return say('quick_join')
            end
            if mode=='guest' and not t.inside then t.inside,t.left=true,Find.LET_IN end
            if t.inside and mode=='none' then return next_join() end
            if t.left<=0 then
                link.request('leave')
                t.step,t.left='leave',Find.ENTER
            end
        elseif t.step=='leave' then
            if mode=='none' and t.left<Find.ENTER-4 or t.left<=0 then next_join() end
        end
    end
    return self
end
return Find
