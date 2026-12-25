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
-- or a fault (5xx) or does not answer. Any other refusal ends the posts for that run, logged and said. A first read of
-- 2 counts too while the run's mission save plays (saved()): SB saved after the end and the done never reached the
-- server. A mission's start never holds its end. That first read does not count while the mission in play may still be
-- another run's: until the place reads something else once.
-- That win is kept (won) until the server took it, whatever the place reads later. A done taken once she is in SBO Xion
-- gives the notice alone. A game exit or a Lua reload loses it.
-- The way home. Once the server's record marks the run's mission done, the game's own story would go on: she is brought
-- back to SBO Xion instead. Nothing holds her for CALM s first (quiet(): no scene, load, fight, menu or Survival
-- Protocol run). She is told at the first quiet pass. Then online.entry writes the character's own state again and SB
-- reloads the Online save. A try that did not start is made again after twice the quiet time, WAIT_TOP s at most. A
-- member goes home too, once the server credited her and the host went home: his game sends the session a WORD line
-- with the run then. She waits no longer once his session ended. Until she is home her own run waits as it does while
-- she plays the host's: the mission in play is not her run's. She is home once the missions= place of the mission reads
-- no longer done.
-- After an ending (held()) SB would show the title. The game waits on its last picture instead, 75 s at most. She goes
-- at the first quiet pass there, without the CALM s. With no way home after LEAVE s (the done was not taken, no run is
-- open, another ending than the run's) she goes all the same, without a notice or a result. Her run stays open. A
-- credited member waits LEAVE s for her host's word at most. One not credited yet goes after LEAVE s too: her credit is
-- a notice.
-- The result of the mission she goes home from is kept as plain data for the results page (result()): what the done
-- answer or, for a member, the record said. What the end opened shows against the last record read before it. It is
-- dropped once seen, at another Play, for another character, at a Start and at a join. The notice of the done is said
-- only when no page will show it: she does not go home, or shows() is not true. A result dropped unseen at a Play of
-- the same character, a Start or a join gets that notice after CALM s of quiet.
-- A done may count and its answer get lost. The next record then has no open run and the mark, and it can come before
-- the done is sent again: she goes home by that record, with a result whose XP is not known (dup). A mark that the
-- mission had before the run proves nothing once the run was replaced: she goes home without a result.
-- A 404 not_found (an SBO server without these routes) marks the record absent for this Lua load: no tier in Online.
local Missions=require('story.escalation.missions')
local Online={EVERY=2,REFRESH=60,POST=30,TOP=6,CALM=10,LEAVE=40,WAIT_TOP=300,WORD='missionhome'}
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
-- or false and why), load(mission, on, run) that mission's start in this game (story.replay's online(): true once
-- asked, then on(true) or on(false, why); or false and why with no on()), session() the Coop session ({host=true,
-- members={SteamID}} on its host, {host=false, id=the host's SteamID} on a member, nil outside one). The way home, each
-- optional: home() online.entry's entry_home ({go(still, on), plays()}) or nil, quiet() true or false and what holds
-- her, send(run) a WORD line to the session's members, heard() the WORD lines since the last call ({from=, text=}
-- each). shows(), optional: true while the results page can show. held(), optional: true while SB's ending screen is
-- over and holds her.
function Online.new(o)
    local self={}
    local state,of,at=nil,nil,nil -- The server's last Missions, its character, the clock of its read.
    local absent,calling,last=false,false,nil
    local fresh=nil -- The run whose mission was read not done.
    -- The run whose mission she won, its done not taken by the server yet: {run, with (the members of that moment),
    -- plays (the count of Plays then)}.
    local won=nil
    local left=nil -- The open run whose mission she left for a host's or for SBO Xion.
    local over=nil -- The run whose place may read done of another run's mission, or whose done the server answered.
    local due,step_due=0,0 -- When done may be posted again. When a step may be.
    local armed=nil -- character..run of the mission save armed, nil while none is.
    -- The host's run she joined in this game run ({run, mission, tier, host}), nil while none. own: she started a mission
    -- of her own since, so only the notice of its end is left.
    local member=nil
    local function guest() return member and not member.own and member or nil end -- The mission in play is the host's.
    local invited={} -- run..SteamID: the invites that got an answer.
    -- Her way home while it is not over: {run, mission, host (a member's), plays, wait, calm, told, asked, loaded (SB
    -- loads her hub), sent (the host's word went), twice}.
    local home=nil
    -- The run whose done may have counted unheard, as homeward() takes it, with plays. no_run: the server said so.
    local ended=nil
    local held_at=nil -- The clock when held() was first true, nil while it is not.
    local before={} -- By run: the last record read while it was open.
    local kept=nil -- result()'s, with the count of Plays she played the mission at.
    local lost={} -- The results that no page can show any more, their notices not said yet.
    local lost_at=nil -- The clock since when nothing holds her while a notice waits.
    local host_home={} -- run..SteamID of the host whose game said that he went home from it.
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
        if s and c==of then
            state,at=s,o.clock()
            if s.run then before[s.run.run]=s end
            if s.joined and s.joined.open then before[s.joined.run]=s end
        end
        for _,m in pairs(s and v.marks or {}) do
            if type(m)=='string' and #m~=Missions.COUNT then
                once('the SBO server\'s mission record has '..#m..' missions, this mod has '..Missions.COUNT
                    ..': read as none done')
            end
        end
        return s
    end
    -- The count of her Plays (nil while online.entry is off). A mission in play since one count is over at the next.
    local function plays()
        local h=o.home and o.home()
        return h and h.plays()
    end
    -- The notice of a done, the member's or her own.
    local function say_done(r)
        r.told=true
        o.tell(function(w)
            local p=w.adam.page
            return (r.host and p.mid.credited or p.server.done):format(r.mission,w.difficulty[r.tier],r.xp)
        end)
    end
    -- The result is dropped before the page showed it: its notice is due. None for a dup, whose XP is not known, nor
    -- for another character.
    local function drop()
        if kept and kept.verdict=='ok' and not kept.told and kept.character==character() then
            lost[#lost+1],lost_at=kept,nil
        end
        kept=nil
    end
    -- Her way home from the mission in play starts to wait: r is its result ({run, mission, tier, verdict, first, xp,
    -- members, host the host's SteamID for a member}), count the count of Plays she played it at. True once she goes.
    -- Nothing when another Play took her out of it already, she is on her way or stands in SBO Xion.
    local function homeward(r,count)
        if home or not count or plays()~=count then return false end
        if left==r.run and (o.missions() or ''):sub(r.mission,r.mission)=='0' then return false end
        local host,old=r.host,before[r.run]
        home={run=r.run,mission=r.mission,host=host,plays=count,wait=Online.CALM}
        drop()
        kept=r
        r.character,r.plays,r.home,r.opened=of,count,false,{}
        for i=1,old and Missions.COUNT or 0 do
            if state.open[i] and not old.open[i] then r.opened[#r.opened+1]=i end
        end
        r.raised=old and state.tier>old.tier and state.tier or nil
        fresh=nil -- Her own run may be of this mission: this one's end is not its end.
        o.log(('run %s: mission %d is marked done: she goes home%s'):format(r.run,r.mission,
            host and ' after the host '..host or ''))
        return true
    end
    -- Whether the results page says the end of the mission she goes home from: no notice of it then.
    local function shown(going) return going and o.shows~=nil and o.shows()==true end
    local function refresh(c)
        return call('GET','/v1/me/missions?character='..c,nil,function(status,v)
            at=o.clock()
            if not (status==200 and take(c,v)) then
                once('the SBO server\'s mission record: '..(status==0 and 'no answer' or 'http '..status))
                return
            end
            local e=ended
            if not e or c~=of or state.run and state.run.run==e.run then return end -- Open still: the done goes again.
            ended=nil
            local function marked(s) return (s.marks[e.tier] or ''):sub(e.mission,e.mission)=='1' end
            if marked(state) and homeward(e,e.plays) and marked(before[e.run]) and (e.no_run or state.run) then
                kept=nil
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
    -- She leaves the mission: the members of a host may go then.
    local function leaves(why)
        o.log(('run %s: her way home: %s'):format(home.run,why))
        if not home.host and not home.sent and members() and o.send then o.send(home.run) end
        home.sent=true
    end
    -- Her way home ends: she is home, or went another way.
    local function homed(why)
        if not home then return end
        leaves(why)
        home=nil
    end
    local function leaving() return held_at~=nil and o.clock()-held_at>=Online.LEAVE end
    local function homing()
        local h=o.home and o.home()
        if not h then return end
        if h.plays()~=home.plays then return homed('another Play took her there') end
        if home.asked and not home.loaded then return end
        local quiet,why=o.quiet()
        if home.loaded then
            -- The hub holds no mission's quest (its place reads 0). A save of SB's own written over the hub's before SB
            -- read it brought the ended mission back: once more, now from SBO Xion, where SB saves nothing.
            local reads=quiet and o.missions()
            if not reads then return end
            if reads:sub(home.mission,home.mission)~='2' or home.twice then
                if kept then kept.home=true end
                return homed('she is home')
            end
            o.log(('run %s: her way home: SB loaded the ended mission again: once more'):format(home.run))
            home.twice,home.loaded,home.asked,home.calm=true,nil,nil,nil
            return
        end
        if not quiet then
            home.calm=nil
            once('run '..home.run..': her way home waits: '..tostring(why))
            return
        end
        home.calm=home.calm or o.clock()
        if not home.told then
            home.told=true
            local i=home.mission
            o.tell(function(w) return w.adam.page.mid.home:format(i) end)
        end
        local s=home.host and o.session and o.session()
        if s and not s.host and s.id==home.host and not host_home[home.run..home.host] and not leaving() then
            return
        end
        if o.clock()-home.calm<home.wait-(held_at and Online.CALM or 0) then return end
        local mine=home
        mine.asked=true
        local function no(what)
            mine.asked,mine.calm,mine.wait=nil,nil,math.min(mine.wait*2,Online.WAIT_TOP)
            o.log(('run %s: her way home did not start (%s): again after %d quiet s'):format(mine.run,tostring(what),
                mine.wait))
        end
        local went,what=h.go(o.quiet,function(fine,w)
            if home~=mine then return end
            if not fine then return no(w) end
            leaves('SB loads her hub')
            mine.loaded=true
        end)
        if not went and mine.asked then -- Another call of the server runs, or the sign-in waits: asked again next time.
            mine.asked=nil
            once('run '..mine.run..': her way home waits: '..tostring(what))
        end
    end
    -- An ending holds her for LEAVE s and nothing brought her home: she goes, whatever the server says.
    local function leave()
        local count=not home and leaving() and plays()
        if not count then return end
        local r=guest() or state and state.run or {run='-',mission=0} -- Mission 0: no place of missions= to wait for.
        home={run=r.run,mission=r.mission,plays=count,wait=Online.CALM,told=true,sent=r.run=='-'}
        if member then member.seen=false end -- Her credit after this is a notice, no second way home.
        o.log(('run %s: her way home after the ending: %d s with no done taken'):format(r.run,Online.LEAVE))
    end
    -- The host's WORD lines: a member reads the server's record at once for the credit of his done.
    local function hear()
        for _,l in ipairs(o.heard and o.heard() or {}) do
            local run=l.text:match('^[0-9a-f]+$')
            if run then
                host_home[run..l.from]=true
                if member and member.run==run and member.host==l.from then at=nil end
            end
        end
    end
    -- The run's win kept, then its done posted: true when a call went.
    local function done(c)
        local r=state and state.run
        if not r then return false end
        if guest() or home then -- The mission in play is not her run's.
            fresh,over,left=nil,r.run,r.run
        else
            local reads=o.missions()
            local place=reads and reads:sub(r.mission,r.mission)
            if place=='1' then fresh=r.run end
            if place=='0' or place=='1' then over=nil end
            local m=place=='2' and fresh~=r.run and over~=r.run and o.saved and o.saved()
            local holds=m and m.run==r.run and m.playing
            if holds then once(('run %s: its mission save holds the end of mission %d'):format(r.run,r.mission)) end
            if place=='2' and (fresh==r.run or holds) and not (won and won.run==r.run) then
                won={run=r.run,with=members(),plays=plays()}
            end
        end
        if guest() or not (won and won.run==r.run) or o.clock()<due then return false end
        if won.plays~=plays() then left=r.run end -- Another Play took her out of the mission.
        local body,count={character=c,run=r.run,with=won.with},plays()
        return call('POST','/v1/me/missions/done',body,function(status,v)
            local unheard={run=r.run,mission=r.mission,tier=r.tier,verdict='dup',members={},plays=count}
            ended=nil
            if status==200 and type(v)=='table' then
                take(c,v)
                fresh,over,won=nil,r.run,nil
                local xp=int(v.xp) or 0
                -- The tier the server marked: run_tier, the run's own. v.tier is her tier after the clear (a tier-1
                -- ending opens tier 2). The run as read stands in for a server without run_tier.
                local t=int(v.run_tier)
                if not (t and t>=1 and t<=Online.TOP) then t=r.tier end
                o.log(('run %s: mission %d done at tier %d (%s), %d class XP'):format(r.run,r.mission,t,
                    tostring(v.verdict),xp))
                local ok,credited=v.verdict=='ok',{}
                for _,m in ipairs(type(v.members)=='table' and v.members or {}) do
                    if type(m)=='table' and type(m.steamid)=='string' then
                        credited[#credited+1]={steamid=m.steamid,first=m.first==true,xp=int(m.xp) or 0}
                    end
                end
                local result={run=r.run,mission=r.mission,tier=t,verdict='dup',members=credited}
                -- Any other verdict (dup) says that an earlier post counted: its first and its XP are not known here.
                if ok then result.verdict,result.first,result.xp='ok',v.first==true,xp end
                local going=state and state.marks[t]:sub(r.mission,r.mission)=='1' and homeward(result,count)
                if ok and not shown(going) then say_done(result) end
                if type(v.members)=='table' and #v.members>0 then
                    o.log(('run %s: %d members credited'):format(r.run,#v.members))
                end
            elseif Online.again(status,v) then
                due=o.clock()+Online.POST
                if word(v)~='too_soon' then ended=unheard end
                once('run '..r.run..': done waits for the SBO server ('..(word(v) or status)..'): sent again every '
                    ..Online.POST..' s')
            else
                -- Refused for good (no run open any more, a bad call, a ban): read again, no retry.
                fresh,at,over,won=nil,nil,r.run,nil
                -- No open run: an earlier done of this one may have counted with its answer lost. The record says it.
                if word(v)=='no_run' then
                    ended,unheard.no_run=unheard,true
                end
                refused(status,v,'done '..r.run)
            end
        end)==true
    end
    -- The mission save armed for her open run, off while she has none, plays a host's run or is on her way home.
    local function arm(c)
        if not (o.keep and state) then return end
        local r=not guest() and not home and state.run or nil
        if r and armed~=c..r.run then
            if o.keep(c,r.run,r.step,r.mission) then armed=c..r.run end
        elseif not r and armed then
            o.keep_off()
            armed=nil
        end
    end
    -- A new step of her open run's mission save posted: true when a call went.
    local function step(c)
        local r=state and not guest() and not home and state.run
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
        local r=state and not guest() and not home and state.run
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
            member={run=open.run,mission=open.mission,tier=open.tier,host=open.host,plays=plays()}
        end
        local saved=member and member.seen==nil and o.saved and o.saved()
        if saved and saved.playing then member.seen=true end -- She stands in the host's mission.
        if member and not (s and not s.host and s.id==member.host) then -- She left the host's session.
            local m=member
            member=nil
            o.log(('run %s: left the session of %s, no credit from it'):format(m.run,m.host))
            o.tell(function(w) return w.adam.page.mid.left:format(m.mission) end)
            return
        end
        local j=member and state and state.joined
        if not (j and j.run==member.run and (j.credited or not j.open)) then return end
        local m=member
        member=nil
        o.log(('run %s: joined run ended, %s'):format(j.run,
            j.credited and 'credited '..j.xp..' class XP' or 'no credit'))
        local old=before[j.run]
        local result={run=j.run,mission=j.mission,tier=j.tier,verdict='ok',
            first=old and (old.marks[j.tier] or ''):sub(j.mission,j.mission)~='1',xp=j.xp,members={},host=m.host}
        if shown(j.credited and m.seen and homeward(result,m.plays)) then return end
        if j.credited then return say_done(result) end
        o.tell(function(w) return w.adam.page.mid.ended:format(j.mission) end)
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
        if c~=of then
            of,state,at,fresh,won,member,home,ended,before,lost=c,nil,nil,nil,nil,nil,nil,nil,{},{}
        end
        hear()
        arm(c)
        member_end()
        held_at=o.held and o.held() and (held_at or t) or nil
        leave()
        if home then homing() end
        invite_said()
        self.result() -- Dropped at another Play while no page asks for it too.
        -- CALM s of quiet: after a Start or a join it is still quiet for the seconds before the load.
        if lost[1] then
            lost_at=(not o.quiet or o.quiet()) and (lost_at or t) or nil
            if lost_at and t-lost_at>=Online.CALM then say_done(table.remove(lost,1)) end
        end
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
    -- Her open run ({run, mission, tier, step}), nil while none, while she plays a host's run or is on her way home.
    function self.run() local s=read() return s and not guest() and not home and s.run or nil end
    -- Whether this run's mission save is on this PC at the server's step: Adam's Resume plays it. nil until the native
    -- part has looked for it (armed for this run): that takes a moment after the login.
    function self.resumable()
        local r,m=self.run(),o.saved and o.saved()
        if not r then return false end
        if o.saved and not (m and m.run==r.run) then return nil end
        return m~=nil and m.resumable
    end
    -- The invite of the Coop session's host ({run, mission, tier, host}), nil while none.
    function self.invite()
        local s,sess=read(),o.session and o.session()
        local i=s and not member and s.invite
        return i and sess and not sess.host and sess.id==i.host and i or nil
    end
    -- The host's run she plays ({run, mission, tier, host}), nil while none.
    function self.member() return guest() end
    -- The result of the mission she goes home from or came home from, until it was seen: {run, mission, tier (the run's),
    -- verdict, first, xp, opened (the missions newly open), raised (her new tier or nil), members ({steamid, first, xp}
    -- each, the host's), host (a member's), told (true: the notice of the done was said), character, home}. verdict dup: first and xp are nil, not known. A member's
    -- first is nil when no record was read before the end.
    function self.result()
        if kept and (kept.plays~=plays() or kept.character~=character()) then drop() end
        return kept
    end
    -- The result of that run was shown: it is not given again.
    function self.result_seen(run) if kept and kept.run==run then kept=nil end end
    -- Give up her open run: true once asked, or false and why. done(ok) after the answer.
    function self.giveup(done_)
        local r,c=self.run(),of
        if not r then return false,'no_run' end
        local ok=call('POST','/v1/me/missions/giveup',{character=c,run=r.run},function(status,v)
            if status==200 and take(c,v) then
                ended,won=nil,nil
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
            if status==200 then drop() end -- The server took it.
            if status==200 and take(c,v) then
                member,kept,ended=i,nil,nil
                i.plays=plays()
                homed('she joined a mission of the host')
                if armed and o.keep_off then o.keep_off(); armed=nil end
                local function loads(went,why)
                    o.log(('run %s: joined %s, mission %d %s: %s'):format(i.run,i.host,i.mission,
                        went and 'asked' or 'refused',tostring(why)))
                    o.tell(function(w)
                        local p=w.adam.page.mid
                        return (went and p.joined or p.no_load):format(i.mission,w.difficulty[i.tier])
                    end)
                end
                local asked,why=false,'no load'
                if o.load then asked,why=o.load(i.mission,loads,i.run) end
                if not asked then loads(false,why) end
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
                -- over: the last mission may still be in play, the same one among them, until the start loads.
                drop()
                ended,won=nil,nil
                if state and c==of then
                    state.run,fresh,over,at={run=run,mission=i,tier=t},nil,run,nil
                    before[run]=state
                end
                if member then member.own,member.seen=true,false end
                homed('she started another mission')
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
