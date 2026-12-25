-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/run/run.lua: a Survival Protocol run started from the coop save (sbo sp start <tier>, sbo sp
-- back). The native part (native/src/online/modes/sp/run.h) saves, starts SP's stage and reloads the coop save after
-- the run. This file checks first, asks it and follows its sprun line in sbo-status.txt and SP's sbo-result.txt.
-- The order: the checks; out of SBO Xion first (sprun back, until returned=1); SP's request (economy.request writes
-- sbo-sp-request.txt) right before sprun start <tier> <stage>. SP marks a request seen at every map load, so one
-- written before a reload would be stale at the arena. Then SP's result for the run id, 3 s, sprun back (again while
-- refused) until returned=1. The request goes after a refusal, a result or the game leaving the run: a request left on
-- disk arms SP at the next map load. The economy pays only while no trip is on.
-- While the phase is run, the native part has our party id (sprun party <id>, sprun party off out of a run): its link
-- reads the arena as no solo area between players of the same run (link/core.h's solo_pair).
local Enemy=require('core.enemy')
local Run={}
Run.ANSWER=10  -- Seconds for the native part's answer to sprun back.
Run.SAVE=60    -- Seconds for its answer to sprun start, which comes after SB's save is written (30 s at most there).
Run.WAIT=3     -- Seconds from SP's result to sprun back.
Run.HOLD=30    -- Seconds from a won run's result to sprun back while no one confirms the win screen.
Run.RETRY=2    -- Seconds between two asks the native part refused: sprun back or a waiting guest's start.
Run.REJOIN=10  -- Seconds between two joins the SBO server refused for now.
Run.RETURN=120 -- Seconds for SB's reload to bring EVE back to the coop save.
-- Seconds from returned=1 out of SBO Xion to SP's request and sprun start. returned=1 comes on the frame SB's map
-- load ends. A start on that frame crashed SB in the stage's load on 3 December (a null object at +0x1371).
Run.SETTLE=5
-- Seconds for the SBO server's run id in Online (the ask phase): over the API client's own 60 s (online/entry/api.lua's
-- WAIT), whose end answers status 0, so a call that may still make a run is never forgotten here first.
Run.ASK=70
-- SBO Xion's map, as world/maps/sboxion/data.lua's D.MAP names it (core/unreal.lua's map_of).
local XION='/game/sbo_world/xion_p'
local ROLE={solo='none',host='host',guest='guest'} -- The link mode each role needs.
local NO_LINE='sbo-status.txt has no sprun line: the native part is off, or older than sbo sp start'
local BUSY='sbo sp start: a Survival Protocol run is under way: sbo sp back ends it'
-- SP's data: its rows (the stage rows BC_RL_D1..6 and the wave rows a run starts from), which SBO adds at the title on
-- the coop save files (online/modes/sp/rows/rows.lua). Also its condition pak zSBO_SPConditions_P, the 39 condition
-- assets its effect rows load (tools/install.py --sp-pak).
Run.NO_TABLES='sbo sp start: Survival Protocol\'s data is not ready (%s). Its rows go in at the title on the '
    ..'coop save files, before a save loads. Its condition pak zSBO_SPConditions_P holds the 39 condition assets its '
    ..'effects load: no run or raid starts without both'
-- sprun back refusals that a later ask cannot change: the trip ends with them (run.h's Why words).
local FINAL={left=true,nostart=true,notrun=true,stuck=true,off=true,fault=true,build=true,verb=true,slot=true}
-- Refusals of a start, or of the way out of SBO Xion, that pass by themselves (run.h's Why words). A guest's trip stays
-- and asks again: its end would use up her one result of the host's run. A host's or a solo trip ends.
local PASSING={flow=true,phase=true,warp=true,camp=true,reload=true,logic=true,theater=true,photo=true,nosave=true,
    inzone=true,queue=true,dying=true,busy=true}
-- The SBO server's refusals of a guest's join that pass too. So do no answer and an http 5xx with no word.
local LATER={run_open=true,rate_limited=true,not_seated=true,not_together=true,world_unreachable=true}
local GIVEN_UP='EVE left the run before the arena'
-- A run's party id for the native part: FNV-1a 32 of its run id (a string), 1 to 2^32-1 (0 means none, so 0 reads 1).
function Run.party_id(run)
    local h=0x811c9dc5
    for i=1,#run do h=((h~run:byte(i))*0x01000193)&0xffffffff end
    return h==0 and 1 or h
end

-- o: status() the native part's status text; ask(line) a request for it: true, or false and why; slot(command) true,
-- or false and why off a coop save; mode() host, guest, none or nil (no Steam link yet); off() true after sbo off;
-- tables() nil, or what SP's data lacks (a list: its rows not all in, the condition pak's files missing, SP's
-- old tables pak to set aside);
-- me() EVE's {at, map} or nil (core/where.lua); economy (economy/economy.lua's, economy/online.lua's in Online);
-- tell(build) (optional: a notice, main/base.lua's M.tell); members() (optional:
-- ui/party.lua's, for the end page); host_left() (optional: true on a guest whose host left); log(m); clock() in seconds. Online (DESIGN 2026-12-08, all
-- optional): online() true in Online, where the SBO server makes the run id (the ask phase, economy.ask) and the way
-- back ends in SBO Xion: home() asks world.maps.sboxion's warp (true, or false and why).
function Run.new(o)
    local self={}
    local t={phase='idle'} -- The trip: phase (idle, xion, start, run, back), tier, role, kind, stage, run, why.
    local drop=true -- sbo-sp-request.txt is to go: at the Lua load (one a crash left) and after each run.
    local ended_at=nil -- The sprun line's asks when a trip of this Lua load ended: not taken up again by the tick.
    local said_drop=nil -- The last removal's why, logged once.
    local out=false -- leave()'s way out of SBO Xion settled, or an arena trip over (left()).
    local out_why=nil -- The last leave()'s failure after its ask (left()'s second value).
    local party_sent=0 -- The party id the native part has from us (sprun party), 0 for off.

    local function line() return Enemy.parse(o.status(),'sprun') end
    local function online() return o.online~=nil and o.online()==true end
    -- The native part's trip: 'run' (SB's entry returned 1, no way back asked yet), 'back' (SB's reload under way)
    -- or nil.
    local function native(s)
        if not s or s.returned~='0' or s.left~='0' then return nil end
        if s.back=='1' then return 'back' end
        if s.start=='1' and s.back=='-' then return 'run' end
    end
    -- The trip ends: why for the page (nil after a way back that came home). In Online a run the server made and no
    -- arena played is closed with quit (left for a guest) through the outbox, so the account is not held until it
    -- expires. Then, once EVE left SBO Xion and the game is not at the title, the phase home warps her back to SBO
    -- Xion before the trip ends (SB's reload lands on the Online save's own place: Ghidra gate G4).
    local function finish(why)
        if t.online and t.run and not t.closed and (t.phase=='ask' or t.phase=='xion' or t.phase=='start') then
            t.closed=true
            o.economy.abandon(t.run,t.role)
        end
        if t.online and t.away and not t.homed then
            local s=line()
            if not (s and s.left=='1') then
                t.homed,t.home_why,t.phase,t.awaited,drop=true,why,'home',nil,true -- No request left for the warp's load.
                t.home_at,t.due,t.again=o.clock(),o.clock()+Run.RETURN,nil
                o.log((why and 'run over: '..why..': ' or 'run over: ')..'EVE goes back to SBO Xion in '..Run.SETTLE..' s')
                return
            end
        end
        if t.online then o.log(why and 'run over: '..why or 'run over: EVE is back in SBO Xion')
        else o.log(why and 'run over: '..why or 'run over: EVE is back on the coop save') end
        local s=line()
        ended_at=s and s.asks
        -- world.raids waits on left(): a failed leave says why, an arena trip that ended is over.
        if t.leave then out_why=why elseif t.kind=='raid' then out=true end
        t={phase='idle',why=why}
        drop=true
    end
    -- A request for the native part: true, or false and why. Its answer is the sprun line once its asks grew.
    local function ask(word,limit)
        local s=line()
        if not s then return false,NO_LINE end
        if s.state=='fault' then return false,'stopped by a fault this game run ('..tostring(s.where)..')' end
        local asked,why=o.ask(word)
        if not asked then return false,'not asked: '..tostring(why) end
        t.awaited={asks=s.asks,due=o.clock()+limit}
        o.log('asked of the native part: '..word)
        return true
    end
    -- The answer to the last request: the sprun line, false while it waits, or nil and why.
    local function answer(s)
        if s and s.state=='fault' then
            t.awaited=nil
            return nil,'the native part stopped by a fault ('..tostring(s.where)..')'
        end
        if s and s.asks>t.awaited.asks then
            t.awaited=nil
            o.log('the native part answers: '..s.line)
            return s
        end
        if o.clock()<t.awaited.due then return false end
        local limit=t.phase=='start' and Run.SAVE or Run.ANSWER
        t.awaited=nil
        return nil,'no answer of the native part in '..limit..' s (sbo-link.log says why)'
    end
    -- A guest's trip refused for now: it stays and is asked again in s seconds (true), unless back() was asked. SP's
    -- request goes until then: one on disk at a map load is stale for SP.
    local function stay(why,s)
        if t.role~='guest' or t.quit then return false end
        if t.wait~=why then o.log('the run waits ('..why..'): asked again every '..s..' s') end
        t.wait,t.again,drop=why,o.clock()+s,true
        return true
    end
    -- SP's request, then sprun start. A refusal ends the trip.
    local function start_now()
        local ok,run=o.economy.request(t.tier,t.role,t.kind,t.run,t.party,t.open)
        if not ok then return finish('the run did not start: '..tostring(run)) end
        t.run,drop=run,false
        -- The shop's offers before the run: the win screen names what the run's seeds and clear add to it.
        -- A raising shelf costs the shop line only: the run still starts (SP's request is already on disk).
        local got,shelf=pcall(o.economy.shelf)
        t.shelf=got and shelf or nil
        if not got then o.log('run '..run..': no shop line on the win screen: '..tostring(shelf)) end
        local asked,why=ask('sprun start '..t.tier..' '..t.stage,Run.SAVE)
        if not asked then return finish(why) end
        t.phase='start'
    end
    local function back_now()
        local asked,why=ask('sprun back',Run.ANSWER)
        if asked then t.phase,t.again,t.due='back',nil,nil end
        return asked,why
    end
    -- A trip the native part has that this Lua load does not know (a Lua reload, a start answered after its time):
    -- watched again. A run's id and its party's (a guest's: the host's run id) come from the request on disk. Without one
    -- SP has no request to answer: EVE goes back.
    local function take_up(n,s)
        if n=='back' then
            t={phase='back',due=o.clock()+Run.RETURN,online=online() or nil,away=online() or nil}
            o.log('a way back is under way: watched again ('..s.line..')')
            return
        end
        local r=o.economy.requested()
        t={phase='run',tier=r and r.tier or tonumber(s.tier),role=r and r.role,run=r and r.run,kind=r and r.kind,
            party=r and r.party,online=online() or nil,away=online() or nil}
        if r then drop=false else t.seen=o.clock() end
        o.log('a run is on: watched again ('..(r and 'run '..r.run or 'no request on disk: EVE goes back')..')')
    end

    -- After the SBO server's run id in Online or a waiting guest's pause: out of SBO Xion first, else the start at once.
    local function go()
        t.again,t.home=nil,nil -- Each way out of SBO Xion settles anew.
        local me=o.me()
        if me and me.map==XION then
            local asked,aw=ask('sprun back',Run.ANSWER)
            if not asked then return finish(aw) end
            t.phase='xion'
            return
        end
        if t.role~='guest' then t.away=true end -- A guest who waits in the open world stays where she is.
        start_now()
    end
    -- What refuses a start before anything is asked: SP's line for the tier and SP's tiers, or nil and why. soon: the
    -- session for a host's run is not there yet.
    local function may(tier,role,kind,soon)
        if math.type(tier)~='integer' or tier<1 or tier>6 then return nil,'the tier is a whole number from 1 to 6' end
        if not ROLE[role] then return nil,'the role is solo, host or guest' end
        if kind~=nil and kind~='raid' then return nil,'the kind is raid or none' end
        local s=line()
        if t.phase~='idle' or native(s) then return nil,BUSY end
        if o.off() then return nil,'sbo sp start: SBO is off until the game restarts' end
        local gone=o.tables()
        if gone then
            local why=Run.NO_TABLES:format(table.concat(gone,', '))
            o.log(why)
            return nil,why
        end
        local ok,why=o.slot('sbo sp start')
        if not ok then return nil,why end
        if kind~=nil and online() then return nil,'sbo sp start: a raid is not in Online' end
        local mode=o.mode()
        if mode==nil then return nil,'sbo sp start: the Steam link is not ready yet: try again in a moment' end
        if mode~=ROLE[role] and not soon then
            if role=='solo' then return nil,'sbo sp start is solo only: leave the session first (sbo leave)' end
            return nil,'sbo sp start as '..role..': EVE is not the '..role..' of a Coop session'
        end
        local tiers,tw=o.economy.tiers()
        if not tiers then return nil,tw end
        local entry=nil
        for _,e in ipairs(tiers) do if e.tier==tier then entry=e end end
        if not entry then return nil,'this Survival Protocol has no tier '..tier end
        if not entry.open and role~='guest' then
            return nil,'tier '..tier..' ('..entry.name..') is locked in Survival Protocol'
        end
        if not s then return nil,NO_LINE end
        if s.state=='fault' then
            return nil,'sbo sp start: stopped by a fault this game run ('..tostring(s.where)..')'
        end
        -- Night Operation busy, an SBO lobby record open, an unpaid result: before EVE leaves SBO Xion for nothing.
        ok,why=o.economy.check(tier,role)
        if not ok then return nil,why end
        return entry,tiers
    end
    -- Whether a host's run of that tier could start once his session is there: true, or false and why.
    function self.ready(tier)
        local entry,why=may(tier,'host',nil,true)
        if not entry then return false,why end
        return true
    end
    -- sbo sp start <tier>, the page's start and the cabinet's start. role: solo (the default), host or guest (an online
    -- session's; a guest's tier is not checked here, SP decides). kind: nil, or raid (world.raids' arena trip). party:
    -- the run id players of the run share (a guest's: the host's, from his offer), our own run id when nil. guest:
    -- the host's linked guest's SteamID or nil (Online: the server lists her for the join). True, what happens and the
    -- run id the request carries (taken now, written to SP's request later; nil in Online until the server answers), or
    -- false and why.
    function self.start(tier,role,kind,party,guest)
        role=role or 'solo'
        local entry,tiers=may(tier,role,kind)
        if not entry then return false,tiers end
        if online() then -- The SBO server makes the run (the ask phase), then go().
            t={phase='ask',tier=tier,role=role,stage=entry.stage,party=party,guest=guest,online=true,
                tiers=tiers,due=o.clock()+Run.ASK}
            out,out_why=false,nil
            o.log('run: tier '..tier..' '..role..': the SBO server is asked for a run')
            return true,'Survival Protocol: tier '..tier..': the SBO server is asked for a run, then EVE leaves for '
                ..'the arena'
        end
        local run,rw=o.economy.run_id()
        if not run then return false,rw end
        -- tiers: SP's tiers before the run. The win screen names the tiers its clear opens (economy.opened).
        t={phase='idle',tier=tier,role=role,kind=kind,stage=entry.stage,run=run,party=party,tiers=tiers}
        out,out_why=false,nil -- A new trip: an earlier leave() or arena trip says nothing about it.
        local me=o.me()
        if me and me.map==XION then
            -- SB's save does nothing in SBO Xion: the reload brings EVE to the coop save's place first.
            local asked,aw=ask('sprun back',Run.ANSWER)
            if not asked then
                t={phase='idle'}
                return false,aw
            end
            t.phase='xion'
            return true,'Survival Protocol: tier '..tier..': EVE leaves SBO Xion for the coop save, then the run '
                ..'starts',run
        end
        start_now()
        if t.phase~='start' then return false,t.why end
        return true,'Survival Protocol: tier '..tier..': SB saves the coop save, then EVE travels to the arena',run
    end
    -- world.raids' way out of SBO Xion (sp_raid's leave_xion): sprun back as start's, with no run after it. Outside
    -- SBO Xion nothing is asked and left() is true at once. True and what happens, or false and why.
    function self.leave()
        out,out_why=false,nil
        local s=line()
        if t.phase~='idle' or native(s) then return false,BUSY end
        if o.off() then return false,'SBO is off until the game restarts' end
        if online() then return false,'a raid is not in Online' end
        local ok,why=o.slot('a raid')
        if not ok then return false,why end
        local me=o.me()
        if not (me and me.map==XION) then
            out=true
            return true,'EVE is not in SBO Xion: nothing to leave'
        end
        if not s then return false,NO_LINE end
        if s.state=='fault' then return false,'stopped by a fault this game run ('..tostring(s.where)..')' end
        t={phase='idle',leave=true}
        local asked,aw=ask('sprun back',Run.ANSWER)
        if not asked then
            t={phase='idle'}
            return false,aw
        end
        t.phase='xion'
        return true,'EVE leaves SBO Xion for the coop save'
    end
    -- True once the last leave() brought EVE out of SBO Xion and Run.SETTLE s passed, or once the last arena trip
    -- (kind raid) ended, whatever its end. False while either goes on; false and why after a leave that failed after
    -- its ask (a refusal, no answer, the title).
    function self.left() return out,out_why end
    -- sbo sp back and the page's "Leave the run": the way back now. A guest leaves before the arena too: at once while
    -- she waits, else once the native part has answered. True and what happens, or false and why.
    function self.back()
        if t.phase=='idle' then
            local s=line()
            local n=native(s)
            if not n then return false,'sbo sp back: no Survival Protocol run is under way' end
            take_up(n,s)
        end
        if t.phase=='ask' or t.phase=='xion' or t.phase=='start' then
            if t.role=='guest' then
                if t.phase=='ask' or t.again then finish(GIVEN_UP) else t.quit=true end
                return true,'Survival Protocol: EVE leaves the run'
            end
            return false,'sbo sp back: the start is under way: wait for its answer'
        end
        if t.phase=='back' or t.phase=='home' then return true,'Survival Protocol: EVE is on the way back' end
        drop=true -- SP keeps the run it armed. A request left on disk would arm the next map load.
        local asked,why=back_now()
        if not asked then return false,why end
        return true,'Survival Protocol: EVE leaves the run for the coop save'
    end
    -- The win screen's confirm: the way back goes at the next tick (Run.WAIT s after the result at the earliest). True,
    -- or false and why.
    function self.confirm()
        if t.phase~='run' or not t.won then return false,'no won run waits for a confirm' end
        t.won.ok=true
        return true
    end
    -- The win screen is on screen (ui/menu.lua): it names the tiers the run opened, so the way back adds no notice.
    function self.shown()
        if t.phase=='run' and t.won then t.won.shown=true end
    end
    -- The trip for the page: {phase, tier, run, why, won} (why: the last trip's end or refusal, nil after a way home).
    -- won while an ended run waits for its confirm: {tier, name, waves, earned, kind, new, opened, lost, gone (the host
    -- left), members (ui/party.lua's members()), left (whole seconds to the way back)}, else nil.
    -- For coop.lua also role, party (the run id its players share), wait (a guest's trip
    -- refused for now: the native part's word, or server), online, guest (the SteamID the host's start named) and ended
    -- (how SP's result ended the run, nil before one).
    function self.state()
        local w=t.won
        -- A lost run's page waits Run.WAIT s: SP's own fail screen shows first.
        if w and not w.ok and t.phase=='run' and not (w.lost and o.clock()-t.seen<Run.WAIT) then
            w={tier=w.tier,name=w.name,waves=w.waves,earned=w.earned,kind=w.kind,new=w.new,opened=w.opened,
                lost=w.lost,gone=w.gone,members=w.members,
                left=math.ceil(Run.HOLD-(o.clock()-t.seen))}
        else
            w=nil
        end
        return {phase=t.phase,tier=t.tier,run=t.run,why=t.why,won=w,role=t.role,party=t.party or t.run,wait=t.wait,
            online=t.online,guest=t.guest,ended=t.ended}
    end
    -- Our party id (Run.party_id of the shared run id) while the phase is run and coop is on, else 0.
    function self.party()
        local id=t.party or t.run
        if t.phase~='run' or o.off() or not id then return 0 end
        return Run.party_id(id)
    end

    local steps={}
    -- Online: the SBO server's run id (economy.ask, asked again while the API client is busy), then go(). An answer
    -- that comes after the trip ended closes the server's run with quit.
    function steps.ask()
        if t.again then
            if o.clock()<t.again then return end
            t.again,t.due=nil,o.clock()+Run.ASK
        end
        if t.answer then
            local a=t.answer
            t.answer=nil
            if not a.run then
                local first=not t.wait -- The notice comes once.
                local later=(a.word==nil or LATER[a.word] or a.word:find('^http 5')) and stay('server',Run.REJOIN)
                if o.tell and first and a.word~='late' then -- late: coop.lua says that the run is over for her.
                    o.tell(function(w) return a.word and w.sp.online.refused:format(a.word) or w.sp.online.no_answer end)
                end
                if later then t.sent=nil return end
                return finish('the run did not start: '..tostring(a.why))
            end
            t.run,t.open,t.wait=a.run,a.open,nil
            o.log('run '..a.run..': the SBO server made it (open='..tostring(a.open)..')')
            return go()
        end
        if t.sent then
            if o.clock()>=t.due then return finish('the run did not start: no answer of the SBO server in '..Run.ASK..' s') end
            return
        end
        local mine=t
        local ok,why,again=o.economy.ask(t.tier,t.role,t.party,t.guest,function(run,v,word)
            if t~=mine then
                if run then o.economy.abandon(run,mine.role) end
                return
            end
            mine.answer=run and {run=run,open=v} or {why=v,word=word}
        end)
        if ok then t.sent=true return end
        if again and o.clock()<t.due then return end
        if o.tell then o.tell(function(w) return w.sp.online.no_answer end) end
        finish('the run did not start: '..tostring(why))
    end
    -- Online: world.maps.sboxion's warp to SBO Xion, Run.SETTLE s after the trip's end, asked again every Run.RETRY s
    -- until it goes or Run.RETURN s passed; then the trip ends with the end that led here.
    function steps.home(s)
        if s and s.left=='1' then return finish(t.home_why or "the game left for the title before SBO Xion") end
        local now=o.clock()
        if now-t.home_at<Run.SETTLE or (t.again and now<t.again) then return end
        local ok,why=false,'no way to SBO Xion'
        if o.home then ok,why=o.home() end
        if ok then
            o.log('the warp to SBO Xion is asked: '..tostring(why))
            return finish(t.home_why)
        end
        if now>=t.due then
            if o.tell then o.tell(function(w) return w.sp.online.home end) end
            return finish((t.home_why and t.home_why..'; ' or '')..'EVE did not get back to SBO Xion: '..tostring(why))
        end
        if t.said~=why then
            t.said=why
            o.log('the warp to SBO Xion waits: '..tostring(why)..': asked again every '..Run.RETRY..' s')
        end
        t.again=now+Run.RETRY
    end
    function steps.xion(s)
        if t.again then
            if o.clock()>=t.again then go() end
            return
        end
        if t.awaited then
            local a,why=answer(s)
            if a==false then return end
            if not a then return finish('EVE did not leave SBO Xion: '..why) end
            if a.why~='none' then
                if PASSING[a.why] and stay(a.why,Run.RETRY) then return end
                return finish('EVE did not leave SBO Xion: the native part refused ('..a.why..')')
            end
            t.due,t.wait=o.clock()+Run.RETURN,nil
            return
        end
        if s and s.returned=='1' then
            if not t.home then
                t.home,t.away=o.clock(),t.online
                o.log('EVE is back on the coop save: the run starts in '..Run.SETTLE..' s')
            end
            if o.clock()-t.home<Run.SETTLE then return end
            if t.quit then return finish(GIVEN_UP) end
            if not t.leave then return start_now() end
            o.log('EVE is out of SBO Xion: the raid goes on')
            t,out={phase='idle'},true
            return
        end
        if s and s.left=='1' then
            return finish("SB's reload out of SBO Xion ended on the title: load the coop save")
        end
        if o.clock()>=t.due then return finish("SB's reload out of SBO Xion did not end in "..Run.RETURN..' s') end
    end
    function steps.start(s)
        if t.again then
            if o.clock()>=t.again then go() end
            return
        end
        local a,why=answer(s)
        if a==false then return end
        if not a then return finish('the run did not start: '..why) end
        if a.why~='none' then
            if PASSING[a.why] and stay(a.why,Run.RETRY) then return end
            return finish('the run did not start: the native part refused ('..a.why..')')
        end
        t.phase,t.wait,t.away='run',nil,t.online
        o.log('run '..tostring(t.run)..": SB's entry returned 1: EVE travels to the arena")
        if t.quit then self.back() end
    end
    function steps.run(s)
        if s and s.state=='fault' then
            return finish("the native part stopped by a fault ("..tostring(s.where).."): leave by the game's own menu")
        end
        if s and s.left=='1' then
            return finish('the game left the run on its own: load the coop save if EVE is at the title')
        end
        if t.quit then return self.back() end -- The way back steps.start could not ask.
        if not t.seen then
            local ended=o.economy.ended(t.run)
            if not ended then return end
            t.seen,t.ended,drop=o.clock(),ended,true
            o.log('run '..t.run..': SP wrote its result ('..ended..'): the way back in '..Run.WAIT..' s')
            -- A won or a lost run: the end page (ui/menu.lua) shows until a confirm or Run.HOLD s. After a Lua reload t.shelf
            -- is nil. shortcut: no shop line then; keep t.shelf on disk if reloads mid-run become common.
            local ok,w=pcall(o.economy.won,t.run,t.shelf,t.tiers)
            t.won=ok and w or nil
            if not ok then o.log('run '..t.run..': the win screen is skipped: '..tostring(w)) end
            if t.won then
                t.won.members=o.members and o.members() or {}
                t.won.gone=t.won.lost and ended=='host' and t.role=='guest' and o.host_left~=nil and o.host_left()
                o.log('run '..t.run..': '..(t.won.lost and 'lost' or 'won')..': the way back waits for a confirm or '
                    ..Run.HOLD..' s')
            end
        end
        local held=o.clock()-t.seen
        if held<Run.WAIT then return end
        -- shortcut: host and guest each wait for their own confirm or Run.HOLD. A host who confirms at once can leave a
        -- guest alone in the arena for up to 30 s. Upgrade: the guest confirms when the host's head reports back.
        if t.won and not t.won.ok and held<Run.HOLD then return end
        -- No win screen showed (no summary, a cutscene or no world past its give-up, a refusal until Run.HOLD): each
        -- tier the run opened goes on screen as its own notice (won_opened names one tier). A won run that opened none says it was won. A summary that
        -- raised leaves t.won nil: ended=clear still says won.
        if not (t.won and t.won.shown) and o.tell then
            -- Online's economy has no opened: it answers nil and why (wiring.lua's proxy), so no tier is named.
            local got,names,why=pcall(o.economy.opened,t.tiers)
            if not got or type(names)~='table' then
                o.log('run '..t.run..': the opened tiers were not read: '..tostring(got and why or names))
                names={}
            end
            if #names>0 then
                o.log('run '..t.run..': no win screen showed: notice of the opened tiers '..table.concat(names,', '))
                for _,name in ipairs(names) do o.tell(function(w) return w.spmenu.won_opened:format(name) end) end
            elseif t.won and t.won.gone then
                o.tell(function(w) return w.spmenu.end_left end)
            elseif t.won and not t.won.lost or t.ended=='clear' then
                o.log('run '..t.run..': no win screen showed: notice of the won run')
                o.tell(function(w) return w.spmenu.won_done end)
            end
        end
        local asked,why=back_now()
        if not asked then finish(why) end
    end
    function steps.back(s)
        if t.awaited then
            local a,why=answer(s)
            if a==false then return end
            if a and a.why=='none' then
                t.due=o.clock()+Run.RETURN
                return
            end
            if a and a.why=='stuck' then
                return finish('SB refused the reload after the run flags were written: quit to the title without '
                    ..'saving')
            end
            if a and FINAL[a.why] then return finish('the way back was refused ('..a.why..')') end
            if not a and s and s.state=='fault' then return finish(why) end
            if t.said~=(a and a.why or why) then
                t.said=a and a.why or why
                o.log('the way back waits: '..(a and 'refused ('..a.why..')' or why)..': asked again every '..Run.RETRY
                    ..' s')
            end
            t.again=o.clock()+Run.RETRY
            return
        end
        if t.again then
            if o.clock()<t.again then return end
            local asked,aw=back_now()
            if not asked then finish(aw) end
            return
        end
        if s and s.returned=='1' then return finish(nil) end
        if s and s.left=='1' then return finish("SB's reload ended on the title: load the coop save") end
        if o.clock()>=t.due then return finish("SB's reload did not end in "..Run.RETURN..' s') end
    end

    -- The 250 ms tick (coop.lua's after): a trip taken up, the trip's step, the request's removal, then the economy's
    -- payout while no trip is on.
    function self.tick()
        local s=line()
        if t.phase=='idle' then
            local n=native(s)
            if n and s.asks~=ended_at then take_up(n,s) end
        end
        if t.phase~='idle' then steps[t.phase](s) end
        if drop then
            local gone,why=o.economy.unrequest()
            drop=not gone
            if drop and said_drop~=why then
                said_drop=why
                o.log(tostring(why)..': tried again at the next tick')
            end
        end
        if t.phase=='idle' then o.economy.tick() end
        -- The party id to the native part on each change; an ask that failed goes again at the next tick.
        local party=self.party()
        if party~=party_sent and o.ask('sprun party '..(party==0 and 'off' or party)) then party_sent=party end
    end
    return self
end

return Run
