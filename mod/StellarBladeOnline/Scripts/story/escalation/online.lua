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
--   POST /v1/me/missions/step    {character, run, step}       {run, step}
--   POST /v1/me/missions/giveup  {character, run}             Missions
--   POST /v1/me/missions/invite  {character, run, steamid}    {run, members}
--   POST /v1/me/missions/join    {character, run}             Missions
-- Missions: {character, tier, marks: [6 x 15 of 0 and 1], open: [i], framing, run: null|{run, mission, tier, step},
-- invite: null|{run, mission, tier, host}, joined: null|{run, mission, tier, host, open, credited, xp}}.
-- Mid-mission play (Schizo, 2026-12-19). Her open run's mission save (story.replay's keep) is armed from the server's
-- step while the run is open. Each new step it reports is posted. Adam's Resume plays the copy when it is this run's
-- (resumable()), else its mission's start again. Give up closes the run. A host in a Coop session invites each member
-- past the handshake into her run while the start of its mission plays. Her done names those members (with): the server
-- credits each one who joined. A member sees the invite on Adam's page. Her join loads the start of the host's mission
-- in her own game: the follow brings her to the host. While she is joined her own run waits: no done of hers, no
-- mission save. The joined answer then says whether the host's done credited her.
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

-- The invite and joined parts of a Missions answer, or nil.
local function invite(v)
    if type(v)=='table' and type(v.run)=='string' and v.run:match('^[0-9a-f]+$') and int(v.mission) and int(v.tier)
        and type(v.host)=='string' and v.host:match('^[1-9]%d+$') then
        return {run=v.run,mission=int(v.mission),tier=int(v.tier),host=v.host}
    end
end
local function joined(v)
    local j=invite(v)
    if j then j.open,j.credited,j.xp=v.open==true,v.credited==true,int(v.xp) or 0 end
    return j
end
Online.invite,Online.joined=invite,joined

-- A Missions answer as {tier, marks={[t]=15 of 0 and 1}, open={[i]=true}, framing, run={run, mission, tier, step}|nil,
-- invite, joined}, or nil.
function Online.take(v)
    if type(v)~='table' or not int(v.tier) or type(v.marks)~='table' then return nil end
    local s={tier=math.max(1,math.min(Online.TOP,int(v.tier))),marks={},open={},framing=v.framing==true,
        invite=invite(v.invite),joined=joined(v.joined)}
    for t=1,Online.TOP do
        local m=v.marks[t]
        s.marks[t]=type(m)=='string' and #m==Missions.COUNT and m:match('^[01]+$') and m or Missions.NONE
    end
    for _,i in ipairs(type(v.open)=='table' and v.open or {}) do if int(i) then s.open[int(i)]=true end end
    local r=type(v.run)=='table' and v.run or nil
    if r and type(r.run)=='string' and r.run:match('^[0-9a-f]+$') and int(r.mission) and int(r.tier) then
        s.run={run=r.run,mission=int(r.mission),tier=int(r.tier),step=math.max(0,int(r.step) or 0)}
    end
    return s
end

-- o: api() online.entry's entry_api ({call, busy, ready, character}) or nil; missions() the status line's 15 reads or
-- nil; tell(build) a notice; log(m); clock() in seconds. Mid-mission play, each optional: saved() story.replay's
-- saved() ({run, step, resumable, playing} or nil), keep(character, run, step, mission) and keep_off() its asks (true
-- or false and why), load(mission) that mission's start in this game (story.replay's online(): true or false and why),
-- session() the Coop session ({host=true, members={SteamID}} on its host, {host=false, id=the host's SteamID} on a
-- member, nil outside one).
function Online.new(o)
    local self={}
    local state,of,at=nil,nil,nil -- The server's last Missions, its character, the clock of its read.
    local absent,calling,last=false,false,nil
    local fresh=nil -- The run whose mission was read not done.
    local due,step_due=0,0 -- When done may be posted again. When a step may be.
    local armed=nil -- character..run of the mission save armed, nil while none is.
    local member=nil -- The host's run she joined in this game run ({run, mission, tier, host}), nil while none.
    local invited={} -- run..SteamID: the invites that got an answer.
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
        for _,m in pairs(s and v.marks or {}) do
            if type(m)=='string' and #m~=Missions.COUNT then
                once('the SBO server\'s mission record has '..#m..' missions, this mod has '..Missions.COUNT
                    ..': read as none done')
            end
        end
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
    -- The refusal words of the server: ui/text's adam.page.server.words, then those of the invite and the join.
    local function refused(status,v,what)
        local w=status==0 and 'no_answer' or word(v) or ('http '..status)
        o.log(what..': the SBO server refused it ('..w..')')
        o.tell(function(t)
            local s=t.adam.page.server
            return s.refused:format(s.words[w] or t.adam.page.mid.words[w] or w)
        end)
    end
    -- The SteamIDs of the Coop session she hosts (past the handshake), or nil.
    local function members()
        local s=o.session and o.session()
        return s and s.host and #s.members>0 and s.members or nil
    end
    -- The run's done posted: true when a call went.
    local function done(c)
        local r=state and state.run
        if member or not r or o.clock()<due then return false end
        local reads=o.missions()
        local place=reads and reads:sub(r.mission,r.mission)
        if place=='1' then fresh=r.run end
        if place~='2' or fresh~=r.run then return false end
        local body={character=c,run=r.run,with=members()}
        return call('POST','/v1/me/missions/done',body,function(status,v)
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
                if type(v.members)=='table' and #v.members>0 then
                    o.log(('run %s: %d members credited'):format(r.run,#v.members))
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
    -- The mission save armed for her open run, off while she has none or plays a host's run.
    local function arm(c)
        if not (o.keep and state) then return end
        local r=not member and state.run or nil
        if r and armed~=c..r.run then
            if o.keep(c,r.run,r.step,r.mission) then armed=c..r.run end
        elseif not r and armed then
            o.keep_off()
            armed=nil
        end
    end
    -- A new step of her open run's mission save posted: true when a call went.
    local function step(c)
        local r=state and not member and state.run
        local m=r and o.saved and o.saved()
        if not (m and m.run==r.run and m.step>r.step) or o.clock()<step_due then return false end
        return call('POST','/v1/me/missions/step',{character=c,run=r.run,step=m.step},function(status,v)
            if status==200 and type(v)=='table' and int(v.step) then
                r.step=int(v.step)
            else
                at,step_due=nil,o.clock()+Online.POST -- Read again: the run may have closed.
                once('run '..r.run..': step '..m.step..' not kept by the SBO server ('..(word(v) or status)..')')
            end
        end)==true
    end
    -- Each member of the session she hosts invited into her open run while the start of its mission plays: true when a
    -- call went.
    local function invite_members(c)
        local r=state and not member and state.run
        local m=r and o.saved and o.saved()
        local ids=m and m.playing and members()
        for _,id in ipairs(ids or {}) do
            if not invited[r.run..id] then
                return call('POST','/v1/me/missions/invite',{character=c,run=r.run,steamid=id},function(status,v)
                    if not Online.again(status,v) then invited[r.run..id]=true end
                    once(('run %s: invite of %s: %s'):format(r.run,id,status==200 and 'sent' or word(v) or status))
                end)==true
            end
        end
        return false
    end
    -- Her membership's end, from the server's joined: the credit or the host's run closed without it. After a game
    -- restart in the host's session, a joined run still open is hers again.
    local function member_end()
        local s=o.session and o.session()
        local open=state and state.joined
        if not member and open and open.open and not open.credited and s and not s.host and s.id==open.host then
            member={run=open.run,mission=open.mission,tier=open.tier,host=open.host}
        end
        if member and not (s and not s.host and s.id==member.host) then -- She left the host's session.
            local m=member
            member=nil
            o.log(('run %s: left the session of %s, no credit from it'):format(m.run,m.host))
            o.tell(function(w) return w.adam.page.mid.left:format(m.mission) end)
            return
        end
        local j=member and state and state.joined
        if not (j and j.run==member.run and (j.credited or not j.open)) then return end
        member=nil
        o.log(('run %s: joined run ended, %s'):format(j.run,
            j.credited and 'credited '..j.xp..' class XP' or 'no credit'))
        o.tell(function(w)
            local p=w.adam.page.mid
            if j.credited then return p.credited:format(j.mission,w.difficulty[j.tier],j.xp) end
            return p.ended:format(j.mission)
        end)
    end
    -- The invite of the session's host, said once.
    local function invite_said()
        local i=state and state.invite
        local s=o.session and o.session()
        if not (i and s and not s.host and s.id==i.host) or said['invite '..i.run] then return end
        said['invite '..i.run]=true
        o.tell(function(w) return w.adam.page.mid.invited:format(i.mission,w.difficulty[i.tier]) end)
    end
    -- Every 250 ms in Online: one call at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if absent or last and t-last<Online.EVERY then return end
        last=t
        local c=character()
        if not c then return end
        if c~=of then of,state,at,fresh,member=c,nil,nil,nil,nil end
        arm(c)
        member_end()
        invite_said()
        if done(c) or step(c) or invite_members(c) then return end
        -- A member reads again every POST seconds: the host's done comes from another game.
        if not at or t-at>=(member and Online.POST or Online.REFRESH) then refresh(c) end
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
    -- Her open run ({run, mission, tier, step}), nil while none or while she plays a host's run.
    function self.run() local s=read() return s and not member and s.run or nil end
    -- Whether this run's mission save is on this PC at the server's step: Adam's Resume plays it.
    function self.resumable()
        local r,m=self.run(),o.saved and o.saved()
        return r~=nil and m~=nil and m.run==r.run and m.resumable
    end
    -- The invite of the Coop session's host ({run, mission, tier, host}), nil while none.
    function self.invite()
        local s,sess=read(),o.session and o.session()
        local i=s and not member and s.invite
        return i and sess and not sess.host and sess.id==i.host and i or nil
    end
    -- The host's run she plays ({run, mission, tier, host}), nil while none.
    function self.member() return member end
    -- Give up her open run: true once asked, or false and why. done(ok) after the answer.
    function self.giveup(done_)
        local r,c=self.run(),of
        if not r then return false,'no_run' end
        local ok=call('POST','/v1/me/missions/giveup',{character=c,run=r.run},function(status,v)
            if status==200 and take(c,v) then
                o.log('run '..r.run..': given up')
                o.tell(function(w) return w.adam.page.mid.given_up:format(r.mission) end)
                if done_ then done_(true) end
                return
            end
            at=nil
            refused(status,v,'give up '..r.run)
            if done_ then done_(false) end
        end)
        if not ok then return false,'wait' end
        return true
    end
    -- Joins the host's run of the invite: true once asked, or false and why. Then the start of its mission loads here.
    function self.join(done_)
        local i,c=self.invite(),of
        if not i then return false,'no_invite' end
        local ok=call('POST','/v1/me/missions/join',{character=c,run=i.run},function(status,v)
            if status==200 and take(c,v) then
                member=i
                if armed and o.keep_off then o.keep_off(); armed=nil end
                local went,why=false,'no load'
                if o.load then went,why=o.load(i.mission) end
                o.log(('run %s: joined %s, mission %d %s: %s'):format(i.run,i.host,i.mission,
                    went and 'asked' or 'refused',tostring(why)))
                o.tell(function(w)
                    local p=w.adam.page.mid
                    return (went and p.joined or p.no_load):format(i.mission,w.difficulty[i.tier])
                end)
                if done_ then done_(true) end
                return
            end
            at=nil
            refused(status,v,'join '..i.run)
            if done_ then done_(false) end
        end)
        if not ok then return false,'wait' end
        return true
    end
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
