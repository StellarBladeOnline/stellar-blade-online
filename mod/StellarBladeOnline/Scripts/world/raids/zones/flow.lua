-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/flow.lua: the open-world raid zones, one state table ticked every 250 ms. EVE within CORE m of a
-- zone's spot (list.lua, on its map) whose rest is over: the zone's boss (draw.lua, seeded by this save and the
-- zone's kill count, so the same boss until it is killed) is asked of the native part (raid spawn, as raid.lua asks
-- it) at the spot. EVE farther than LEASH m or off the map: raid drop, the boss goes and comes back whole at the next
-- visit. From WARM m on the native part loads the boss's blueprint class ahead (raid warm), so the spawn does not load
-- it in one frame; the spawn waits for that unless EVE is within CLOSE m.
-- A kill by EVE pays 5 or 2 x tier (rules.lua) through SP's ledger under raidz<zone>t<tier>@<day>#<unix>;
-- the zone rests REST s from that time. Until SP's ledger takes the pay the kill's key waits in the pending file
-- (sbo-raidz-<steamid>-<index>.txt, written as raid.lua's): a Lua reload or a restart pays it under that key. No entry
-- price. Single play only (no Coop session, never in Online: D5 pays Online from the server wallet), never during
-- sbo off, photo mode or a raid of raid.lua. Only on a coop save with SP installed. A refused spawn, or a boss
-- ended by a map load or EVE's death, waits RETRY s. A spawn refused because EVE stands in another of SB's zones (why
-- zone) waits ZONE s only: CORE m out she can be past the spot's border.
-- With a difficulty tier (o.tier(), story.escalation's: 1 to 6 on a coop save) a boss above EVE's tier brings the gap
-- rule (gap.lua): a notice when it is up, then its rows on EVE every GAP s while it is up, never in photo mode or a
-- pause. Whether it applies is fixed at the spawn (t.own): a boss that came while o.tier() was nil (its file could not
-- be read) keeps its fight once the tier reads.
-- A god spot (list.lua) has no gap rule: its boss has F.GOD.HP, blinks behind EVE (o.blink) and, ENRAGE s of play after
-- it is up, puts the rows of a gap of two on her. Photo mode and a pause stop that clock.
-- A kill pays by rules.lua's open_reward() with EVE's tier at the kill; the day's seeds are the ledger's. It never
-- raises the tier: the story does (story.escalation). It pays grade points first (o.grades, grades.lua's), under the
-- same key: a kill whose seeds wait has them already, and the retry finds them paid.
-- A kill that waits belongs to the save it was made on (t.save): with another save loaded it is put aside, that
-- save's zones run, and it goes on once its own save is loaded again. The pending file keeps only the kill's key: a
-- kill taken up from it after a reload pays by EVE's tier then and pays no grade points (its body is not known).
local Bodies=require('world.raids.zones.bodies')
local Draw=require('world.raids.zones.draw')
local Gap=require('world.raids.zones.gap')
local Grades=require('world.raids.grades')
local List=require('world.raids.zones.list')
local Z=require('world.raids.zones.rules')
local WORLDS=require('core.worlds')
local F={ANSWER=10,RETRY=30,ZONE=2,TITLE=1,LOOK=1,LOAD=5,GAP=2,TEST=30}
-- The raid stats added on top of the body's own per raid tier (stat 4 MaxHP rate, stat 28 attack rate), as the raid
-- zone proposal's table (revision 2) sets them. raid spawn takes rates from 0 to 50.
F.HP={2,3,4.5,6,8,10}
F.ATK={0.3,0.5,0.7,0.9,1.2,1.5}
-- A god spot's boss: MaxHP rate 21, so x22 where raid tier 6 has x11 (half the damage taken). The notice before the
-- enrage comes at WARN s.
F.GOD={HP=21,WARN=840,ENRAGE=900}

-- The raid spawn request for body b at tier (god: a god spot's): its first row on the spot, the tier's rates and, for a
-- pair fight, its second row as the eleventh field (the native part spawns it beside the first; the kill counts once
-- both are dead).
function F.spawn_line(b,tier,at,yaw,god)
    local line={'raid spawn',tier,b.rows[1][2],0,0,at[1],at[2],at[3],yaw,god and F.GOD.HP or F.HP[tier],
        F.ATK[tier]}
    if b.rows[2] then line[#line+1]=b.rows[2][2] end
    return table.concat(line,' ')
end

-- The native raid line as fields (raid.lua's parse), or nil.
local function parse(status)
    local line=('\n'..(status or '')):match('\n(raid=[^\r\n]*)')
    if not line then return nil end
    local s={line=line,state=line:match('^raid=(%a+)')}
    for k,v in line:gmatch(' (%a+)=(%S+)') do s[k]=v end
    return s
end

-- A zone's kill key; the parts of one: zone id, tier, day, unix (nil for another key).
function F.key(id,tier,unix) return string.format('raidz%st%d@%s#%d',id,tier,os.date('%Y-%m-%d',unix),unix) end
function F.parts(key)
    local id,tier,d,u=tostring(key):match('^raidz(%w+)t(%d)@([%d%-]+)#(%d+)$')
    if not id then return nil end
    return id,math.tointeger(tonumber(tier)),d,math.tointeger(tonumber(u))
end

-- A zone's kills in the ledger lines (sp_raid.keys('raidz')'s; a dropped line changed nothing), the line of key skip
-- left out: count, last unix and whether day d has one.
function F.kills(lines,id,d,skip)
    local n,last,today=0,nil,false
    for _,e in ipairs(type(lines)=='table' and lines or {}) do
        local zid,_,day,u=F.parts(type(e)=='table' and e.state~='dropped' and e.key~=skip and e.key or nil)
        if zid==id then
            n=n+1
            if not last or u>last then last=u end
            today=today or day==d
        end
    end
    return n,last,today
end

-- The seeds day d's zone kills paid, the kill under key own left out (its own retry).
function F.paid(lines,d,own)
    local sum=0
    for _,e in ipairs(lines) do
        local id,_,day=F.parts(e.state~='dropped' and e.key~=own and e.key or nil)
        if id and day==d then sum=sum+(tonumber(e.amount) or 0) end
    end
    return sum
end

-- o: sp (online.modes.sp's sp_raid: keys, pay), me() EVE's {map, at={X,Y,Z}} or nil, status() the native status text,
-- ask(line) a native request (ok and why), off() true after sbo off, online() true in Online (main/base.lua's
-- M.online), slot() ok or false off a coop save, mode() none, host, guest or nil, blocked() why in photo mode or nil,
-- busy() true while raid.lua's raid is under way, seed() this save's whole-number seed or nil, title(name) puts the
-- boss bar's name (once a TITLE s while up), words() the screen's ui/text/ table for that name (M.words; English when
-- absent; logs and console replies stay English), tell(id, ...) a notice (near; paid amount total), log(m), clock() s,
-- unix() the unix time, path() the pending file's path or nil, files (core/link.lua's), zones (tests only; default
-- List.LIST). tell's paid and capped get a kill's grade points and their total after their own numbers when the wallet
-- paid them. The difficulty tier's, each may be missing: tier() EVE's difficulty tier, nil without one; apply(ids) puts
-- those effect rows on EVE, false and why when it cannot; say(key) a notice; paused() true while the game stands
-- still; blink() ticks the god spot boss's blink (blink.lua). grades (optional): grades.lua's wallet; the paid notice
-- then also says the grade points.
function F.new(o)
    local self={}
    -- phase: idle, warm (sbo raid try's load), spawn, up, pay. Then zone, key (body), tier, before, due, kill (unix),
    -- save (o.seed()), own (EVE's difficulty tier at the spawn, then at the kill; nil: none).
    local t={phase='idle'}
    local aside={}         -- save -> its kill in phase pay, while another save is loaded
    local wait={}          -- zone id -> clock time before which a refused zone is not asked again
    local said=nil
    local warmed=nil       -- the paths of the last raid warm, nil once let go
    local look=0           -- the clock time of the next look at a zone EVE is not within CORE m of
    local test=nil         -- sbo raid gap: {word, rows (nil for 0), due, press} in place of the rule, nil for auto
    local resumed=false    -- the pending file was read once this Lua load
    local function note(m) if m~=said then said=m; o.log(m) end end
    -- The pending file (raid.lua's): text written whole (true once on disk), or nil removes it and its .tmp.
    local function pending(text)
        local p=o.path()
        if not p then return false end
        if text then
            if not o.files.write(p..'.tmp',text) then return false end
            o.files.remove(p) -- rename never replaces on Windows.
            return o.files.rename(p..'.tmp',p)==true
        end
        o.files.remove(p)
        o.files.remove(p..'.tmp')
        return true
    end
    -- The pending file of an earlier Lua load: its kill is paid under the same key. A bad one is logged and removed.
    -- False while there is no path or save seed yet. The kill belongs to this save and pays by EVE's tier now.
    local function resume()
        local p,save=o.path(),o.seed()
        if not p or not save then return false end
        local text=o.files.read(p) or o.files.read(p..'.tmp') -- The .tmp: a rename that failed after the remove.
        if not text then return true end
        local id,tier,_,unix=F.parts(text:match('^(%S+)%s*$'))
        if not id or not Z.reward(tier,true) then
            o.log('raid zone: bad pending file removed: '..text)
            pending(nil)
            return true
        end
        t={phase='pay',zone={id=id},tier=tier,kill=unix,save=save,own=o.tier and o.tier()}
        o.log('raid zone: pending kill taken up: '..text)
        return true
    end
    local function ready()
        if not resumed then resumed=resume() end
        return resumed
    end
    local function idle(why)
        if why then o.log('raid zone '..(t.zone and t.zone.id or '-')..': '..why) end
        t={phase='idle'}
    end
    local function own()
        local n=o.tier and o.tier()
        return n
    end
    local function near(z,me,r)
        return z.at and me and me.map==WORLDS[z.world]
            and Z.metres({me.at.X,me.at.Y,me.at.Z},z.at)<=r
    end

    -- Asks the native part to load body key's classes, once. True once it answered for them, loaded or not. Its line
    -- names every path: two bodies can share the first.
    local function warm(key)
        local line=Bodies.warm(key)
        if warmed~=line then
            if not o.ask('raid warm '..line) then return false end
            warmed=line
        end
        local state,paths=('\n'..(o.status() or '')):match('\nraid_warm=(%a+) ([^\r\n]*)')
        return paths==line and (state=='ready' or state=='failed')
    end
    local function cool()
        if warmed and o.ask('raid warm off') then warmed=nil end
    end

    -- The nearest zone within WARM m of EVE and the metres to it, or nil.
    local function nearest(me)
        local best,m
        for _,z in ipairs(o.zones or List.LIST) do
            if near(z,me,Z.WARM) then
                local d=Z.metres({me.at.X,me.at.Y,me.at.Z},z.at)
                if not m or d<m then best,m=z,d end
            end
        end
        return best,m
    end
    -- The boss zone z has now, or nil and why not.
    local function pick(z,now,seed)
        if (wait[z.id] or 0)>o.clock() then return nil end
        local lines,kw=o.sp.keys('raidz')
        if not lines then return nil,kw end
        local n,last=F.kills(lines,z.id)
        if last and now-last<Z.REST then return nil end
        if not seed then return nil,'no seed for this save' end
        return Draw.draw(List.now(z,own()~=nil),Draw.seed(seed,z.id,n))
    end

    local steps={}
    function steps.idle()
        local save=o.seed()
        if save and aside[save] then
            t,aside[save]=aside[save],nil
            return steps.pay()
        end
        if o.off() then return end
        if o.online() or not o.slot() or o.mode()~='none' then return cool() end
        if o.blocked() or o.busy() then return end
        local me=o.me()
        if not me then return end
        local z,metres=nearest(me)
        if not z then return cool() end
        if metres>Z.CORE then
            if o.clock()<look then return end
            look=o.clock()+F.LOOK
        end
        local key,tier=pick(z,o.unix(),save)
        if not key then
            if tier then note('raid zone: '..tier) end
            return
        end
        local ready=warm(key)
        if metres>Z.CORE or metres>Z.CLOSE and not ready then return end
        local b,s=Bodies.of(key),parse(o.status())
        local at,mine=z.at,own()
        local god=z.god and mine~=nil
        local ok,why=o.ask(F.spawn_line(b,tier,at,z.yaw or 0,god))
        if not ok then
            wait[z.id]=o.clock()+F.RETRY
            return note('raid zone '..z.id..': '..tostring(why))
        end
        o.log(string.format('raid zone %s: %s, tier %d%s asked',z.id,Bodies.name(key,tier),tier,god and ' god spot' or ''))
        t={phase='spawn',zone=z,key=key,tier=tier,god=god,own=mine,save=save,before=s and s.line,
            due=o.clock()+F.ANSWER}
    end
    -- sbo raid try: the spawn once the body's classes answered, LOAD s after the ask at most.
    function steps.warm()
        if not warm(t.key) and o.clock()<t.due then return end
        local b,s,at=Bodies.of(t.key),parse(o.status()),t.zone.at
        local ok,why=o.ask(F.spawn_line(b,t.tier,at,0))
        if not ok then return idle(tostring(why)) end
        o.log(string.format('raid zone try: %s (%d), tier %d asked at %d %d %d',Bodies.name(t.key,t.tier),b.rows[1][2],
            t.tier,at[1],at[2],at[3]))
        t.phase,t.before,t.due,t.own='spawn',s and s.line,o.clock()+F.ANSWER,own()
    end
    function steps.spawn()
        local s=parse(o.status())
        if s and s.line~=t.before then
            if s.state=='up' then
                t.phase,t.next=('up'),0
                o.tell('near')
                local _,word=Gap.of(t.tier,own())
                if word and t.own and not t.god then o.say(word) end
                return
            end
            if s.state=='refused' or s.state=='fault' or s.state=='off' or s.state=='gone' then
                wait[t.zone.id]=o.clock()+(s.why=='zone' and F.ZONE or F.RETRY)
                return idle(s.state..' '..tostring(s.why))
            end
        end
        if o.clock()>=t.due then
            o.ask('raid drop')
            wait[t.zone.id]=o.clock()+F.RETRY
            idle('no answer')
        end
    end
    local function still() return o.blocked() or o.paused and o.paused() end
    -- The gap rule's rows on EVE, every GAP s. A god spot: its clock, its notices, its blink and its enrage.
    local function press(now)
        local passed=now-(t.seen or now)
        t.seen=now
        if not t.own or still() then return end
        if t.god then
            local before=t.fought or 0
            t.fought=before+passed
            if before<F.GOD.WARN and t.fought>=F.GOD.WARN then o.say('enrage_soon') end
            if before<F.GOD.ENRAGE and t.fought>=F.GOD.ENRAGE then
                o.say('enrage')
                o.log('raid zone '..t.zone.id..': the god spot boss is enraged')
            end
            o.blink()
        end
        if test or now<(t.press or 0) then return end
        local rows
        if t.god then rows=t.fought>=F.GOD.ENRAGE and Gap.FAR or nil else rows=Gap.of(t.tier,own()) end
        if not rows then return end
        t.press=now+F.GAP
        o.apply(rows)
    end
    function steps.up()
        local s=parse(o.status())
        if s and s.state=='killed' then
            if t.test then return idle('test boss killed: nothing paid') end
            if s.killer~='1' then
                wait[t.zone.id]=o.clock()+F.RETRY -- Not the same boss again at once.
                return idle('killed, not by EVE: nothing paid')
            end
            t.phase,t.kill,t.own='pay',o.unix(),own() or t.own
            if not pending(F.key(t.zone.id,t.tier,t.kill)) then
                o.log('raid zone '..t.zone.id..': pending file not written: a reload loses this kill')
            end
            return steps.pay()
        end
        if s and s.state~='up' and s.state~='asked' then
            -- A map load or EVE's death: a warp away reads the old spot a while, so the zone waits as a refusal does.
            if t.zone then wait[t.zone.id]=o.clock()+F.RETRY end
            return idle(s.state..' '..tostring(s.why))
        end
        -- No EVE read this pass (core/where.lua's world() failed): unknown, not gone, so the boss keeps its HP.
        local me=o.me()
        if o.off() or me and not near(t.zone,me,Z.LEASH) then
            o.ask('raid drop')
            return idle('EVE left the zone: the boss goes')
        end
        local now=o.clock()
        if now>=t.next then
            t.next=now+F.TITLE
            o.title(Bodies.name(t.key,t.tier,o.words and o.words()))
        end
        press(now)
    end

    -- Pays a kill of zone id at raid tier at unix: the first of that zone on that day pays FIRST x tier. mine: EVE's
    -- difficulty tier at the kill, nil without one. body: the boss's key in bodies.lua and god: a god spot's, for its
    -- grade points (none without body). Without mine the kill's own line (a try that SP's ledger refused can leave it
    -- pending) is no kill of that day: a retry asks the same amount. A key paid already pays nothing again (the ledger's, the wallet's). True once
    -- paid; false and why while SP's ledger or the wallet's write refuses.
    function self.pay(id,tier,unix,mine,body,god)
        local key=F.key(id,tier,unix)
        local lines,kw=o.sp.keys('raidz')
        if not lines then return false,kw end
        local day=os.date('%Y-%m-%d',unix)
        -- shortcut: with a difficulty tier the retry's own line still counts as a kill of its day (the tier side's
        -- tested amount); without one it does not (raid-zones' fix). Pick one rule once both sides agree.
        local _,_,today=F.kills(lines,id,day,not mine and key or nil)
        if o.grades and body then
            local ok,gw=o.grades.kill(key,Grades.reward(Grades.rank(Bodies.of(body).home,god),tier,not today,mine))
            if not ok then return false,gw end
        end
        local amount=mine and Z.open_reward(tier,mine,not today,F.paid(lines,day,key)) or Z.reward(tier,not today)
        local was
        for _,e in ipairs(lines) do if e.key==key then was=e.state end end
        local total,why=o.sp.pay(key,amount)
        if not total then return false,why end
        -- why (already paid): an earlier try wrote the key's line. Told only when this pay settled it (pending before,
        -- done now). A line done before was settled by SP's own tick, which told it. An unclear line is not told.
        local told=why==nil
        if not told and was=='pending' then
            for _,e in ipairs(o.sp.keys('raidz') or {}) do if e.key==key then told=e.state=='done' end end
        end
        local g,gt
        if o.grades then g,gt=o.grades.news(key) end
        if told and amount>0 then o.tell('paid',amount,total,g,gt)
        elseif told and g then o.tell('capped',g,gt)
        elseif told then o.say('capped') end
        o.log('raid zone: '..key..' paid '..amount)
        return true
    end
    -- The kill waits here until SP's ledger takes it (a Night Operation run or its shop, a line still pending), tried
    -- each pass under the kill's own key, as raid.lua's steps.pay. No zone spawns meanwhile.
    function steps.pay()
        local save=o.seed()
        if save~=t.save then
            if save then
                o.log('raid zone '..t.zone.id..': the unpaid kill waits for its own save')
                aside[t.save]=t
                t={phase='idle'}
            end
            return
        end
        local paid,why=self.pay(t.zone.id,t.tier,t.kill,t.own,t.key,t.god)
        if paid then
            pending(nil)
            return idle(nil)
        end
        note('raid zone '..t.zone.id..': kill not paid yet: '..tostring(why))
    end

    -- sbo raid try <body> <tier> (a test tool): that body at that raid tier 10 m east of EVE, on her map, with no zone,
    -- rest or pay; it goes past LEASH m as a zone's does. Only on a coop save, as the zones (main/lock.lua refuses it
    -- in Online). sbo raid try off drops it. A zone kill that waits for its pay stays: both refuse until it is paid.
    -- True and what, or false and why.
    function self.try(key,tier)
        local unpaid='a zone kill waits for its pay: it is paid once SP\'s ledger takes it'
        if key=='off' then
            if t.phase=='idle' then return false,'no raid zone boss is up' end
            if t.phase=='pay' then return false,unpaid..'. Nothing to drop' end
            o.ask('raid drop')
            idle('dropped by sbo raid try off')
            return true,'raid drop asked'
        end
        local b,n=Bodies.of(key),math.tointeger(tonumber(tier))
        if not b then
            local keys={}
            for _,e in ipairs(Bodies.LIST) do keys[#keys+1]=e.key end
            return false,'bodies: '..table.concat(keys,' ')
        end
        if not n or n<1 or n>6 then return false,'the tier is 1 to 6' end
        if o.off() then return false,'SBO is off until the game restarts' end
        local coop,why=o.slot()
        if not coop then return false,why end
        if o.mode()~='none' then return false,'raid zones are single play' end
        -- No path yet (no SteamID in the status): no pending file can be read. The test boss pays nothing.
        if not ready() and o.path() then return false,'the raid zone state is not read yet: try again in a moment' end
        if t.phase=='pay' then return false,unpaid..'. Try again then' end
        if t.phase~='idle' then return false,'a raid zone boss is '..t.phase..': sbo raid try off first' end
        local me=o.me()
        local world
        for w,map in pairs(WORLDS) do if me and map==me.map then world=w end end
        if not world then return false,'EVE is not on a story map' end
        local at={math.floor(me.at.X+1000),math.floor(me.at.Y),math.floor(me.at.Z)}
        t={phase='warm',zone={id='try',world=world,at=at},key=key,tier=n,test=true,due=o.clock()+F.LOAD}
        steps.warm()
        return true,'asked: '..Bodies.name(key,n)
    end

    -- sbo raid gap <0|1|2|auto> (a tester's word): that gap's rows on EVE every GAP s in place of the gap rule and of
    -- the enrage, for any raid boss that is up on the native raid line, without a difficulty tier too. 0: no rows. It
    -- ends with auto, TEST s after the last boss that was up (or after the word), or when shut() has a reason. True
    -- and what, or false and why.
    local GAPS={['0']={},['1']={rows=Gap.ONE},['2']={rows=Gap.FAR}}
    local function shut()
        if o.off() then return 'SBO is off until the game restarts' end
        if o.online() then return 'sbo raid gap is refused in Online' end
        if o.mode()~='none' then return 'sbo raid gap is refused while a Coop session or a friend is linked' end
        local coop,why=o.slot()
        if not coop then return why or 'no coop save is loaded' end
    end
    function self.gap(word)
        if word=='auto' then
            test=nil
            return true,'the gap rule decides again'
        end
        local why=shut()
        if why then return false,why end
        local now,rows=o.clock(),GAPS[word].rows
        local held=still()
        if rows and not held then
            local fine,no=o.apply(rows)
            if fine==false then return false,no end
        end
        test={word=word,rows=rows,due=now+F.TEST,press=held and now or now+F.GAP}
        return true,string.format('gap %s: %s until %d s pass with no raid boss up',word,
            rows and 'its rows go on EVE every '..F.GAP..' s' or 'no rows on EVE',F.TEST)
    end
    local function tested()
        if not test then return end
        local now,s,why=o.clock(),parse(o.status()),shut()
        if s and s.state=='up' then test.due=now+F.TEST end
        if why or now>=test.due then
            o.log('raid gap '..test.word..' ended: '..(why or 'no raid boss is up'))
            test=nil
            return
        end
        if not test.rows or now<test.press or still() then return end
        test.press=now+F.GAP
        o.apply(test.rows)
    end

    function self.state() return {phase=t.phase,zone=t.zone and t.zone.id,tier=t.tier,key=t.key} end
    -- sbo raid zones: one line per zone: its id, map, max tier (fixed or god spot: always that tier), place or none yet,
    -- its state.
    function self.status()
        local out={}
        local lines=o.sp.keys('raidz')
        local now=o.unix()
        for _,z in ipairs(o.zones or List.LIST) do
            local n,last=F.kills(lines,z.id)
            local s=List.now(z,own()~=nil)
            local state=not z.at and 'no spot yet'
                or (t.zone==z and t.phase..' '..Bodies.name(t.key,t.tier))
                or (last and now-last<Z.REST and string.format('rests %d s',Z.REST-(now-last)))
                or 'ready'
            out[#out+1]=string.format('zone %s %s max %d%s kills %d: %s',z.id,z.world,s.max,
                s.god and own()~=nil and ' god spot' or s.fixed and ' fixed' or '',
                n,state)
        end
        return table.concat(out,'\n')
    end
    function self.tick()
        tested()
        -- The pending file is taken up only while idle: it never replaces a boss under way (sbo raid try's).
        if t.phase=='idle' and not ready() then return end
        -- A Coop session began (or the link mode is no longer none) or Online began with a boss asked or up: the boss
        -- goes with no pay on this PC, as at a map load. The shared fight never mirrors it (no EventSpawn id). The test
        -- boss of sbo raid try (a staff word in Online) pays nothing: Online leaves it.
        if t.phase=='warm' or t.phase=='spawn' or t.phase=='up' then
            local why=o.mode()~='none' and 'the link mode is '..tostring(o.mode())
                or not t.test and o.online() and 'Online began'
            if why then
                o.ask('raid drop')
                wait[t.zone.id]=o.clock()+F.RETRY
                return idle(why..': the boss goes, nothing paid')
            end
        end
        local step=steps[t.phase]
        if step then step() end
    end
    return self
end
return F
