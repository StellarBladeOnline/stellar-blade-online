-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/online/trip.lua: one raid of the Online save from Adam and back, one state table ticked every 250 ms.
-- Single play. The phases:
--   start   the SBO server opens the run (POST /v1/me/raids/start {character, raid} 201 {run}). It checks the mission.
--   out     online.entry writes the save with the raid's place and SB reloads it (o.out).
--   arrive  EVE stands on the raid's map, ARRIVE s at most.
--   near    the boss's classes load, then the boss is asked once she is within CORE m of its spot. A refused spawn is
--           asked again after RETRY s: she has just landed.
--   spawn   the native part's answer, ANSWER s at most.
--   up      the fight. Past LEASH m the boss goes and comes back whole at her next approach. After her death too: SB
--           brings her back at a camp and she may walk to it again.
--   home    REST s after the kill SBO Xion's warp, again every HOME s, until she stands there. A fight holds her FIGHT s
--           at most: the enemies of the open world can stay in a fight with her from 20 m away and never come.
--   pay     only when she is home before the server answered.
-- From the kill on POST /v1/me/raids/done {character, run} is sent until the server answers: ok or dup pays, too_soon,
-- 429, 5xx and no answer are sent again after POST s, another refusal ends it.
-- Leaving the raid gives the run up at the server (a lost give-up costs nothing: the next start replaces the run).
-- She is told the way home by the same steps when the trip out fails after the load.
-- shortcut: a kill whose done has no answer yet is lost at a restart or a Lua reload: keep it in a file once a tester
-- loses one.
local Bodies=require('world.raids.zones.bodies')
local Flow=require('world.raids.zones.flow')
local List=require('world.raids.online.list')
local Z=require('world.raids.zones.rules')
local Zones=require('world.raids.zones.list')
local WORLDS=require('core.worlds')
local Trip={OUT=90,ARRIVE=180,LOAD=5,ANSWER=10,RETRY=5,POST=10,REST=8,HOME=10,FIGHT=15,TITLE=1}

local function word(v) return type(v)=='table' and type(v.error)=='string' and v.error or nil end
-- The native raid line as fields (a copy of zones/flow.lua's parse), or nil.
local function parse(status)
    local line=('\n'..(status or '')):match('\n(raid=[^\r\n]*)')
    if not line then return nil end
    local s={line=line,state=line:match('^raid=(%a+)')}
    for k,v in line:gmatch(' (%a+)=(%S+)') do s[k]=v end
    return s
end

-- o: api() online.entry's entry_api ({call, busy, ready, character}) or nil; out(at, name, still, on) its way out (true
-- once asked, or false and why; on(true) once SB reloads, or on(false, why)); enter() SBO Xion's warp (ok, why); xion
-- its map; me() EVE's {map, at={X,Y,Z}} or nil; status(), ask(line) the native part's; online() the Online save in play;
-- off() after sbo off; mode() none, host, guest or nil (not read); blocked() why no
-- boss may come (a load, photo mode) or nil; elsewhere() true once a mission plays or waits to bring her home;
-- quiet(late) true, or false and what holds her (late: a fight no longer does); rows() true, or false and the raids
-- word of why the bosses cannot come (missing, no_rows); ever(i) whether mission i was done at any tier; title(name) the boss bar's name; words(); tell(f) a notice, f(words) its
-- text; log(m); clock() in seconds; list (tests only).
function Trip.new(o)
    local self={}
    -- raid, zone, run, character, at (the clock of the next step or of the deadline), due (the clock of the next done).
    local t={phase='idle'}
    local swept=false
    local warmed=nil
    local function say(key,...)
        local args=table.pack(...)
        o.tell(function(w) return w.raids.online[key]:format(table.unpack(args,1,args.n)) end)
    end
    local function refused(code)
        o.tell(function(w)
            local s=w.adam.page.server
            return s.refused:format(s.words[code] or tostring(code))
        end)
    end
    local function to(phase,wait) t.phase,t.at=phase,o.clock()+(wait or 0) end
    local function drop()
        if t.up then o.ask('raid drop') end
        t.up=nil
    end
    local function idle(why)
        drop()
        if warmed and o.ask('raid warm off') then warmed=nil end
        if why then o.log('raid '..tostring(t.raid and t.raid.id)..': '..why) end
        t={phase='idle'}
    end
    local function call(verb,url,body,on)
        local a=o.api()
        if not a or a.busy() or not a.ready() then return false end
        return a.call(verb,url,body,on)==true
    end
    -- An answer that comes after its raid ended says nothing any more.
    local function mine(f)
        local at=t
        return function(...) if t==at then f(...) end end
    end
    local function give_up()
        if t.run then
            call('POST','/v1/me/raids/giveup',{character=t.character,run=t.run},function() end)
            t.run=nil
        end
    end
    local function session() local m=o.mode() return m=='host' or m=='guest' end
    local function near(r)
        local me=o.me()
        return me~=nil and me.map==WORLDS[t.zone.world] and Z.metres({me.at.X,me.at.Y,me.at.Z},t.zone.at)<=r
    end
    local function warm()
        local line=Bodies.warm(t.raid.id)
        if warmed~=line then
            if not o.ask('raid warm '..line) then return false end
            warmed=line
        end
        local state,paths=('\n'..(o.status() or '')):match('\nraid_warm=(%a+) ([^\r\n]*)')
        return paths==line and (state=='ready' or state=='failed')
    end

    -- What a raid's row shows: open, or locked and the mission that opens it. nil: no place yet, or no record.
    function self.how(r)
        local done=o.ever(r.mission)
        if not r.out or done==nil then return nil end
        return done and 'open' or 'locked'
    end
    function self.list()
        local out={}
        for _,r in ipairs(o.list or List.LIST) do
            local how=self.how(r)
            if how then out[#out+1]={id=r.id,mission=r.mission,rank=r.rank,world=Zones.of(r.zone).world,how=how} end
        end
        return out
    end
    function self.state() return {phase=t.phase,raid=t.raid and t.raid.id,rank=t.raid and t.raid.rank} end
    -- The page's Select: true, or false and the text of why.
    function self.go(id)
        local w,r=o.words(),nil
        for _,e in ipairs(o.list or List.LIST) do if e.id==id then r=e end end
        local how=r and self.how(r)
        if not how or o.off() or not o.online() then return false,w.raids.unavailable end
        if how=='locked' then return false,w.adam.page.locked_why:format(r.mission) end
        if t.phase~='idle' then return false,w.raids.under_way end
        local mode=o.mode()
        if mode==nil or o.elsewhere() then return false,w.adam.page.server.wait end
        if mode~='none' then return false,w.raids.online.single end
        local rows,why=o.rows()
        if not rows then return false,why=='missing' and w.raids.missing or w.raids.online.no_rows end
        local me=o.me()
        if not me or me.map~=o.xion then return false,w.raids.online.from_xion end
        local a=o.api()
        local c=a and a.character()
        t={phase='start',raid=r,zone=Zones.of(r.zone),character=c}
        local asked=c and call('POST','/v1/me/raids/start',{character=c,raid=id},mine(function(status,v)
            local run=status==201 and type(v)=='table' and type(v.run)=='string' and v.run:match('^[0-9a-f]+$')
            if not run then
                refused(status==0 and 'no_answer' or word(v) or 'http '..status)
                return idle('start refused: http '..status..' '..tostring(word(v)))
            end
            t.run=run
            o.log('run '..run..': '..id..' rank '..r.rank..' in zone '..r.zone)
            to('out')
        end))
        if not asked then
            t={phase='idle'}
            return false,w.adam.page.server.wait
        end
        return true,w.raids.online.asked
    end
    -- Leave the raid: the boss goes, the run is given up and she goes home. Not while a load runs. At home with a kill
    -- the server has not answered for: that kill is dropped.
    function self.leave()
        if t.phase=='pay' then idle('the unpaid kill is dropped') return true end
        if t.phase~='near' and t.phase~='spawn' and t.phase~='up' then return false,o.words().raids.unavailable end
        drop()
        give_up()
        o.log('raid '..t.raid.id..': left')
        say('home')
        to('home')
        return true
    end

    local steps={}
    function steps.start() end -- The server's answer moves it on.
    function steps.out()
        local function failed(why)
            give_up()
            say('no_load')
            idle('no way out: '..tostring(why))
        end
        if t.asked and o.clock()>=t.asked then return failed('no answer') end
        if t.asked or o.clock()<t.at then return end
        local name=o.words().raids[t.zone.world=='WasteLandA' and 'wasteland' or 'desert']
        local ok,why=o.out(t.raid.out,name,function()
            if o.off() or session() then return false,'not single play' end
            return true
        end,mine(function(went,said)
            if not went then return failed(said) end
            to('arrive',Trip.ARRIVE)
        end))
        if ok then t.asked=o.clock()+Trip.OUT
        elseif (t.tries or 0)<5 then t.tries,t.at=(t.tries or 0)+1,o.clock()+1 -- The start's call may still close.
        else failed(why) end
    end
    function steps.arrive()
        local me=o.me()
        if me and me.map==WORLDS[t.zone.world] then
            o.log(string.format('raid %s: EVE at %.0f %.0f %.0f',t.raid.id,me.at.X,me.at.Y,me.at.Z))
            return to('near')
        end
        if o.clock()<t.at then return end
        give_up()
        say('no_load')
        o.log('raid '..t.raid.id..': EVE is not on '..t.zone.world..' after '..Trip.ARRIVE..' s')
        to('home')
    end
    -- The native raid part stopped after a fault: no boss comes until the game restarts.
    local function broken(s)
        if not s or s.state~='fault' and s.state~='off' then return false end
        t.up=nil
        give_up()
        say('no_load')
        o.log('raid '..t.raid.id..': '..s.line)
        to('home')
        return true
    end
    function steps.near()
        if o.clock()<t.at or o.blocked() then return end
        local me=o.me()
        if me and me.map==o.xion then -- She went home by herself.
            give_up()
            return idle('EVE left for SBO Xion')
        end
        if not near(Z.WARM) then return end
        local ready=warm()
        t.load=t.load or o.clock()+Trip.LOAD
        if not near(Z.CORE) or not ready and o.clock()<t.load then return end
        local s=parse(o.status())
        if broken(s) then return end
        local z=t.zone
        local ok,why=o.ask(Flow.spawn_line(Bodies.of(t.raid.id),t.raid.rank,z.at,z.yaw or 0))
        if not ok then
            o.log('raid '..t.raid.id..': '..tostring(why))
            return to('near',Trip.RETRY)
        end
        t.before,t.up=s and s.line,true
        to('spawn',Trip.ANSWER)
    end
    function steps.spawn()
        local s=parse(o.status())
        if s and s.line~=t.before then
            if s.state=='up' then
                to('up')
                if not t.told then
                    t.told=true
                    o.tell(function(w) return w.raids.near end)
                end
                return
            end
            if broken(s) then return end
            if s.state~='asked' then
                t.up=nil
                o.log('raid '..t.raid.id..': '..s.state..' '..tostring(s.why))
                return to('near',Trip.RETRY)
            end
        end
        if o.clock()>=t.at then
            drop()
            o.log('raid '..t.raid.id..': no answer to the spawn')
            to('near',Trip.RETRY)
        end
    end
    function steps.up()
        local s=parse(o.status())
        if s and s.state=='killed' then
            t.up=nil
            if s.killer~='1' then
                o.log('raid '..t.raid.id..': killed, not by EVE: nothing paid')
                return to('near',Trip.RETRY)
            end
            o.log('raid '..t.raid.id..': killed')
            say('home')
            t.due=o.clock()
            return to('home',Trip.REST)
        end
        if broken(s) then return end
        if s and s.state~='up' and s.state~='asked' then -- A map load or EVE's death.
            t.up=nil
            o.log('raid '..t.raid.id..': '..s.state..' '..tostring(s.why))
            say('again')
            return to('near',Trip.RETRY)
        end
        if o.me() and not near(Z.LEASH) then -- No EVE read this pass: unknown, not gone.
            drop()
            o.log('raid '..t.raid.id..': EVE left the zone: the boss goes')
            say('again')
            return to('near',Trip.RETRY)
        end
        if o.clock()>=t.at then
            t.at=o.clock()+Trip.TITLE
            o.title(Bodies.name(t.raid.id,t.raid.rank,o.words()))
        end
    end
    function steps.pay() if not t.due then idle('home') end end
    -- The done of a kill, beside the way home.
    local function pay()
        if t.posted or not t.due or o.clock()<t.due then return end
        t.posted=call('POST','/v1/me/raids/done',{character=t.character,run=t.run},mine(function(status,v)
            t.posted=nil
            if status==200 and type(v)=='table' then
                local paid,seeds=math.tointeger(v.paid) or 0,math.tointeger(v.seeds) or 0
                o.log('raid '..t.raid.id..': '..tostring(v.verdict)..', paid '..paid)
                o.tell(function(w) return paid>0 and w.raids.paid:format(paid,seeds) or w.raids.capped end)
                t.run,t.due=nil,nil
                return
            end
            local code=word(v)
            if status==0 or status==429 or status>=500 or code=='too_soon' then
                if status==0 and not t.waits then t.waits=true refused('no_answer') end
                t.due=o.clock()+Trip.POST
                return
            end
            refused(code or 'http '..status)
            o.log('raid '..t.raid.id..': done refused: http '..status..' '..tostring(code))
            t.run,t.due=nil,nil
        end)) or nil
        if not t.posted then t.due=o.clock()+1 end
    end
    function steps.home()
        local me=o.me()
        if me and me.map==o.xion then return to('pay') end
        if o.clock()<t.at then return end
        t.hold=t.hold or o.clock()+Trip.FIGHT
        local calm,why=o.quiet(o.clock()>=t.hold)
        if calm then calm,why=o.enter() end
        if why~=t.said then t.said=why o.log('raid '..t.raid.id..': way home: '..tostring(why)) end
        t.at=o.clock()+(calm and Trip.HOME or 1)
    end
    function self.tick()
        if not swept and o.online() then -- A Lua reload in a raid left its boss: nobody owns it, its kill pays nothing.
            swept=true
            local s=parse(o.status())
            if t.phase=='idle' and s and (s.state=='up' or s.state=='asked') then o.ask('raid drop') end
        end
        if t.phase=='idle' then return end
        if o.off() then return idle('sbo off') end
        -- The slot line and EVE are not read during a load: only another save in play ends the raid.
        if o.online()==false and t.phase~='out' and t.phase~='arrive' then return idle('the Online save is not in play') end
        if o.elsewhere() and t.phase~='start' and t.phase~='out' and t.phase~='arrive' and t.phase~='pay' then
            if not t.due then give_up() return idle('a mission plays') end
            to('pay')
        end
        if session() and (t.phase=='near' or t.phase=='spawn' or t.phase=='up') then
            say('single')
            return self.leave()
        end
        pay()
        steps[t.phase]()
    end
    return self
end
return Trip
