-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/online.lua: the mission record of the played character on the Online save. The SBO server keeps it
-- (SBO-Server docs/api.md, "Missions"): per tier the missions done, the tier derived from them, the open missions, the
-- run started at Adam and whether Adam's framing line was heard. The calls go through online.entry's API client (its
-- entry_api export, one call at a time):
--   GET  /v1/me/missions?character=<id>                Missions
--   POST /v1/me/missions/start   {character, mission, tier}  201 {run, mission, tier, started_at}
--   POST /v1/me/missions/done    {character, run}   {verdict, mission, tier, run_tier, xp, first, ...Missions}
--   POST /v1/me/missions/framing {character}                 Missions
-- Missions: {character, tier, marks: [6 x 13 of 0 and 1], open: [i], framing, run: null|{run, mission, tier}}.
-- The run's mission done: the status line's missions= place of that mission reads 2 (done) after it read not done
-- while the run was open; then done is posted, again every POST s while the server says too_soon, rate_limited (429)
-- or a fault (5xx) or does not answer. Any other refusal ends the posts for that run, logged and said.
-- A 404 not_found (an SBO server without these routes) marks the record absent for this Lua load: no tier in Online.
local Missions=require('story.escalation.missions')
local Online={EVERY=2,REFRESH=60,POST=30,TOP=6}
local function int(v) return math.tointeger(v) end
local function word(v) return type(v)=='table' and type(v.error)=='string' and v.error or nil end
-- Whether a done refused with that answer is sent again: no answer (0), too many calls (429), a server fault (5xx) or
-- the run's too_soon. Every other refusal stops it.
function Online.again(status,v)
    return status==0 or status==429 or status>=500 and status<600 or word(v)=='too_soon'
end

-- A Missions answer as {tier, marks={[t]=13 of 0 and 1}, open={[i]=true}, framing, run={run, mission, tier}|nil}, or
-- nil.
function Online.take(v)
    if type(v)~='table' or not int(v.tier) or type(v.marks)~='table' then return nil end
    local s={tier=math.max(1,math.min(Online.TOP,int(v.tier))),marks={},open={},framing=v.framing==true}
    for t=1,Online.TOP do
        local m=v.marks[t]
        s.marks[t]=type(m)=='string' and #m==Missions.COUNT and m:match('^[01]+$') and m or Missions.NONE
    end
    for _,i in ipairs(type(v.open)=='table' and v.open or {}) do if int(i) then s.open[int(i)]=true end end
    local r=type(v.run)=='table' and v.run or nil
    if r and type(r.run)=='string' and r.run:match('^[0-9a-f]+$') and int(r.mission) and int(r.tier) then
        s.run={run=r.run,mission=int(r.mission),tier=int(r.tier)}
    end
    return s
end

-- o: api() online.entry's entry_api ({call, busy, ready, character}) or nil; missions() the status line's 13 reads or
-- nil; tell(build) a notice; log(m); clock() in seconds.
function Online.new(o)
    local self={}
    local state,of,at=nil,nil,nil -- The server's last Missions, its character, the clock of its read.
    local absent,calling,last=false,false,nil
    local fresh=nil -- The run whose mission was read not done.
    local due=0 -- When done may be posted again.
    local said={}
    local function once(m) if not said[m] then said[m]=true o.log(m) end end
    local function api() return o.api and o.api() end
    local function character()
        local a=api()
        local c=a and a.character()
        return type(c)=='string' and c:match('^[0-9a-f]+$') and c or nil
    end
    local function call(verb,url,body,done)
        local a=api()
        if not a then return false,'no entry api' end
        if calling or a.busy() or not a.ready() then return false,'a call runs' end
        local ok,why=a.call(verb,url,body,function(status,v)
            calling=false
            if status==404 and word(v)=='not_found' then
                absent=true
                once('the SBO server has no mission record: no tier in Online')
                return
            end
            done(status,v)
        end)
        if ok then calling=true end
        return ok,why
    end
    local function take(c,v)
        local s=Online.take(v)
        if s and c==of then state,at=s,o.clock() end
        return s
    end
    local function refresh(c)
        return call('GET','/v1/me/missions?character='..c,nil,function(status,v)
            at=o.clock()
            if not (status==200 and take(c,v)) then
                once('the SBO server\'s mission record: '..(status==0 and 'no answer' or 'http '..status))
            end
        end)
    end
    -- The refusal words of the server: ui/text's adam.page.server.words.
    local function refused(status,v,what)
        local w=status==0 and 'no_answer' or word(v) or ('http '..status)
        o.log(what..': the SBO server refused it ('..w..')')
        o.tell(function(t)
            local s=t.adam.page.server
            return s.refused:format(s.words[w] or w)
        end)
    end
    -- The run's done posted: true when a call went.
    local function done(c)
        local r=state and state.run
        if not r or o.clock()<due then return false end
        local reads=o.missions()
        local place=reads and reads:sub(r.mission,r.mission)
        if place=='1' then fresh=r.run end
        if place~='2' or fresh~=r.run then return false end
        return call('POST','/v1/me/missions/done',{character=c,run=r.run},function(status,v)
            if status==200 and type(v)=='table' then
                take(c,v)
                fresh=nil
                local xp=int(v.xp) or 0
                -- The tier the server marked: run_tier, the run's own. v.tier is her tier after the clear (a tier-1
                -- ending opens tier 2). The run as read stands in for a server without run_tier.
                local t=int(v.run_tier)
                if not (t and t>=1 and t<=Online.TOP) then t=r.tier end
                o.log(('run %s: mission %d done at tier %d (%s), %d class XP'):format(r.run,r.mission,t,
                    tostring(v.verdict),xp))
                if v.verdict=='ok' then
                    o.tell(function(w) return w.adam.page.server.done:format(r.mission,w.difficulty[t],xp) end)
                end
            elseif Online.again(status,v) then
                due=o.clock()+Online.POST
                once('run '..r.run..': done waits for the SBO server ('..(word(v) or status)..'): sent again every '
                    ..Online.POST..' s')
            else
                fresh,at=nil,nil -- Refused for good (no run open any more, a bad call, a ban): read again, no retry.
                refused(status,v,'done '..r.run)
            end
        end)==true
    end
    -- Every 250 ms in Online: one call at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if absent or last and t-last<Online.EVERY then return end
        last=t
        local c=character()
        if not c then return end
        if c~=of then of,state,at,fresh=c,nil,nil,nil end
        if done(c) then return end
        if not at or t-at>=Online.REFRESH then refresh(c) end
    end
    local function read() return not absent and state and of==character() and state or nil end
    -- nosave (no record read, or none on this server) or open and the tier.
    function self.state()
        local s=read()
        if s then return 'open',s.tier end
        return 'nosave'
    end
    -- absent (no record on this server or no entry), unread or open.
    function self.record()
        if absent or not api() then return 'absent' end
        return read() and 'open' or 'unread'
    end
    -- Each nil while not read: tier() 1 to 6, done_at(i,t), ever_done(i), open(i) (the reason second: previous),
    -- top() the highest tier open, framing().
    function self.tier() local s=read() return s and s.tier end
    self.top=self.tier
    function self.done_at(i,t)
        local s=read()
        if s and s.marks[t] then return s.marks[t]:sub(i,i)=='1' end
    end
    function self.ever_done(i)
        local s=read()
        if s then return Missions.ever(s.marks,i) end
    end
    function self.open(i)
        local s=read()
        if not s then return nil end
        if s.open[i] then return true end
        return false,'previous'
    end
    function self.framing() local s=read() return s and s.framing end
    function self.mark_framing()
        local s,c=read(),of
        if not s or s.framing then return end
        s.framing=true
        call('POST','/v1/me/missions/framing',{character=c},function(status,v)
            if not (status==200 and take(c,v)) then at=nil end
        end)
    end
    -- Starts mission i at tier t on the server: true once asked, or false and why (wait: another call runs; server:
    -- the record is not read). done(run) on 201, done(nil, word) on a refusal (word: the server's, no_answer).
    function self.start(i,t,done_)
        local c=of
        if not read() then return false,'server' end
        local ok=call('POST','/v1/me/missions/start',{character=c,mission=i,tier=t},function(status,v)
            local run=status==201 and type(v)=='table' and type(v.run)=='string' and v.run:match('^[0-9a-f]+$')
            if run then
                if state and c==of then state.run,fresh,at={run=run,mission=i,tier=t},nil,nil end
                o.log(('run %s: mission %d started at tier %d'):format(run,i,t))
                return done_(run)
            end
            refused(status,v,'start '..i)
            done_(nil,status==0 and 'no_answer' or word(v) or ('http '..status))
        end)
        if not ok then return false,'wait' end
        return true
    end
    return self
end
return Online
