-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/tiers.lua: world tiers' flow, ticked every 250 ms. It decides on or off and sends the native part
-- (native/src/fight/tiers/tiers.h) its lines, one a pass: on a change, `tiers seed <n>` (solo from the native part's
-- run; in a Coop session the host's, so both games roll a spawn alike; `tiers seed <n> near` while the pair is linked,
-- so a kill within 50 m of EVE pays her too: solo only her own kill pays), which starts a group, `tiers base <n>` while
-- this save has a difficulty tier (o.base(): 1 Dawn to 6 Extinction), which the rolls' chance and odds and, from 2 on,
-- the raises of plain enemies and bosses follow, one
-- `tiers set <n> <hp> <atk> <e1> <e2> <e3>` per SP world line (1-6 the tier enemies, 7-12 the boss lines up to SP's
-- highest open tier, or up to the difficulty tier), then `tiers on`, which hands the whole group to the job: a group
-- sent again while on leaves no time off. Off: `tiers off`, which stops the native job. The raises made stay, so
-- the same group sent again changes nothing. A save with world tiers off still runs the group while it has a
-- difficulty tier: `tiers base <n> only`, with no rolls. In a Coop session the host decides: he sends his
-- on or off, seed, difficulty tier and lines on mode word tiers. A guest's game runs that group in place of her own.
-- The native part holds new rolls by itself (net mode, zone, theater, photo mode, map load) and says so in its
-- status line: held.
-- Enemy remixes (native/src/fight/tiers/remix/remix.h): from Dusk on the native part makes some spawns as a stronger
-- body of a later area. On by default; `sbo tiers remix off` turns them off for this game launch: the group then
-- carries `tiers remix off` and the host's line ` noremix`, so a guest's game follows the host's switch.
-- It takes the kill events of that line into this save's journal (pay.lua) by run id and seq. It pays the open ones
-- every 30 s (or at pay()) through sp_world.
-- The native ring outlives a save change: a journal opened on a save change in this Lua run (or one whose last run is
-- not the native part's) first marks the ring's events as taken, so a kill of the save before is not taken twice.
-- On the Online save the tiers run only while a memory mission is in play (o.run()): at the tier of that run, not the
-- character's highest. The rolls are always on there. No journal is opened: the SBO server decides the pay, so the
-- kills pay nothing here. The switches of `sbo tiers bosshp` and `sbo tiers remix` count on a coop save only. A member who plays the host's mission follows his line. Each other game uses its own run.
-- SP's names stay here: the native part gets numbers only.
local Pay=require('fight.tiers.pay')
local RAISES=require('fight.tiers.raises') -- The lines of the Online save.
-- BATCH: seconds between two batches; TIERS: SP's tiers; WORD: the mode word of the host's line; EVERY: seconds
-- between two sends of the same line.
local Tiers={BATCH=30,TIERS=6,WORD='tiers',EVERY=5}

-- A roll seed from a text (FNV-1a 32, never 0); 0 for none: the native part's run (its start time), so the rolls
-- change at each game launch. The host of a Coop session sends its own to every guest.
function Tiers.seed_of(id)
    if id==nil or id=='' then return 0 end
    local h=2166136261
    for i=1,#tostring(id) do h=((h~tostring(id):byte(i))*16777619)&0xffffffff end
    return h==0 and 1 or h
end

-- The status line's tiers field: {state, why, run, seen, elig, tiered, raised, kept, events, ways, paint, died,
-- bodies}, or nil
-- with none. ways: the nearest raised enemies from tw=, nearest first, {tier, boss, metres, up, hour} (hour 12 ahead of
-- EVE, 3 right). paint: the kept actors' characters from tc=, {tier, boss, addr} (paint.lua colours them). died: the
-- kept actors that died with their characters from td=, {seq, addr} (traits.lua's frenzy and split). bodies:
-- {[addr]=true} from tb=, the dead kept actors whose body still lies there (paint.lua keeps their look).
local function parse(status)
    local line=('\n'..(status or '')):match('\ntiers=([^\r\n]*)')
    if not line then return nil end
    local s={state=line:match('^(%a+)'),events={}}
    for k,v in line:gmatch(' (%a+)=(%S+)') do s[k]=v end
    for q,t,b,id,i in (s.tk or ''):gmatch('([^.;]*)%.([^.;]*)%.([^.;]*)%.([^.;]*)%.([^.;]*)') do
        s.events[#s.events+1]={seq=tonumber(q),tier=tonumber(t),boss=tonumber(b),id=tonumber(id),index=tonumber(i)}
    end
    s.kills=tonumber((s.tk or ''):match('(%d+)%.[^;]*$')) or 0
    s.ways={}
    for t,b,m,u,h in (s.tw or ''):gmatch('(%d+)%.(%d+)%.(%d+)%.(%-?%d+)%.(%d+)') do
        s.ways[#s.ways+1]={tier=tonumber(t),boss=b=='1',metres=tonumber(m),up=tonumber(u),hour=tonumber(h)}
    end
    s.paint={}
    for t,b,h in (s.tc or ''):gmatch('(%d+)%.(%d)%.(%x+)') do
        s.paint[#s.paint+1]={tier=tonumber(t),boss=b=='1',addr=math.tointeger(tonumber(h,16))}
    end
    s.died={}
    for q,h in (s.td or ''):gmatch('(%d+)%.(%x+)') do
        s.died[#s.died+1]={seq=math.tointeger(tonumber(q)),addr=math.tointeger(tonumber(h,16))}
    end
    s.bodies={}
    for h in (s.tb or ''):gmatch('%x+') do s.bodies[math.tointeger(tonumber(h,16))]=true end
    return s
end

-- A rate in plain digits (no exponent), trailing zeros cut. shortcut: below 0.000001 it reads 0, fine for SP's rates.
local function num(x)
    return (string.format('%.6f',x):gsub('0+$',''):gsub('%.$',''))
end
-- One line's fields as `tiers set` and the host's line carry them: "<n> <hp> <atk> <e1> <e2> <e3>".
local function fields(n,l)
    local e=l.effects or {}
    return string.format('%d %s %s %d %d %d',n,num(l.hp),num(l.atk),e[1] or 0,e[2] or 0,e[3] or 0)
end
-- The difficulty tier of a plan as the group and the host's line carry it: "base <1-6>", with " only" for no rolls.
local function base_words(plan) return 'base '..plan.base..(plan.only and ' only' or '') end
-- A plan's remix switch: on unless it says false (an older host's line has none).
local function remix_on(plan) return plan.remix~=false end
-- The group for a plan ({seed, base: 0-6, only, sets: {n, line} each}). near: the pair is linked, so a kill within
-- 50 m pays. session: this game is the host or a guest of a Coop session, so `tiers force 0` drops a force left from
-- solo play: the other games roll that spawn by the seed.
local function group(plan,near,session)
    local out={'tiers seed '..plan.seed..(near and ' near' or '')}
    if session then out[#out+1]='tiers force 0' end
    if plan.base>0 then out[#out+1]='tiers '..base_words(plan) end
    if not remix_on(plan) then out[#out+1]='tiers remix off' end
    for _,x in ipairs(plan.sets) do out[#out+1]='tiers set '..fields(x[1],x[2]) end
    out[#out+1]='tiers on'
    return table.concat(out,'\n')
end
-- The host's line (mode word tiers): "off", or "on <seed>" (with " base <n>" or " base <n> only" while his save has a
-- difficulty tier, then " noremix" while his remix switch is off) then ";<fields>" per line. shortcut: one mode line holds
-- about 30 lines of SP's size; effect ids of 10 digits on all 12 lines would not fit, upgrade to several lines if SP
-- ever sends them.
local function line_text(on,plan)
    if not on then return 'off' end
    local out={'on '..plan.seed..(plan.base>0 and ' '..base_words(plan) or '')..(remix_on(plan) and '' or ' noremix')}
    for _,x in ipairs(plan.sets) do out[#out+1]=fields(x[1],x[2]) end
    return table.concat(out,';')
end
-- The host's line read back: 'off', a plan, or nil for anything else. One with no base (an older host's too): 0.
-- One with no noremix: remixes on.
-- Each line is read into numbers and written again by fields(), so the native part takes the group as the
-- host's game took it.
local function line_plan(text)
    if text=='off' then return 'off' end
    local head,base,rest=tostring(text):match('^on (%d+)([^;]*)(.*)$')
    local noremix=0
    if base then base,noremix=base:gsub(' noremix$','') end
    local seed=head and #head<=10 and math.tointeger(tonumber(head))
    local alone=base and base:match('^ base ([1-6]) only$')
    local n=base=='' and 0 or alone or base and base:match('^ base ([1-6])$')
    if not (seed and seed<=0xffffffff and n) then return nil end
    local plan={seed=seed,base=math.tointeger(tonumber(n)),only=alone~=nil,remix=noremix==0,sets={}}
    for part in rest:gmatch(';([^;]*)') do
        local n,hp,atk,e1,e2,e3=part:match('^(%d+) (%d+%.?%d*) (%d+%.?%d*) (%d+) (%d+) (%d+)$')
        n,hp,atk=math.tointeger(tonumber(n)),tonumber(hp),tonumber(atk)
        local e={tonumber(e1),tonumber(e2),tonumber(e3)}
        if not (n and n>=1 and n<=2*Tiers.TIERS and hp and hp<=10 and atk and atk<=10 and #plan.sets<2*Tiers.TIERS)
        then return nil end
        for i=1,3 do
            e[i]=math.tointeger(e[i])
            if not (e[i] and e[i]<=2147483647) then return nil end
        end
        plan.sets[#plan.sets+1]={n,{hp=hp,atk=atk,effects=e}}
    end
    return plan
end

-- o: status() the native part's status text; ask(line) true, or false and why; world (online.modes.sp's sp_world:
-- installed(), lines(), tiers(), busy(), pay(key, amount)); runs, a list of functions giving why another mode's run is
-- on (nil when none); base() this save's difficulty tier (nil with none); run() (optional) nil off the Online save,
-- there {id, tier 1-6, joined true for the host's mission} of the mission in play or false with none (its lines are
-- raises.lua's, never world's); mode() the link mode
-- (none, host, guest, nil before the Steam link); off() true after sbo off;
-- files (core/link.lua's read, write, remove, rename); folder (the mod's); optional for a Coop session: pair() true
-- while the pair is linked, host() the session's host's SteamID (nil outside one), send(text) mode word tiers's line
-- out (true when asked), take() its lines in ({from, text} each); tell(build) a notice from the text table
-- (its tiers words); log(m); clock() in seconds; now() unix time; paint (optional: paint.lua's tick(state, list, bodies),
-- stop() and records()); traits (optional: traits.lua's tick(records, died) and stop(), ticked after paint); paused
-- (optional: true while the game is paused).
function Tiers.new(o)
    local self={}
    local pay,pay_name -- This save's journal, made again when the save changes.
    local sent -- {text, run}: the last group the native part took.
    local want={on=false,why='not ticked yet'}
    local native -- The last status field read.
    local last_batch=o.clock()
    local best -- The taken event worth most since the last notice: its SP name goes into the notice.
    local capped=false
    local host_plan -- On a guest: the host's newest good line ('off' or a plan), nil until one came.
    local told,told_at -- On the host: the last line sent and when.
    local refused={} -- A tiers line refused, by its sender's SteamID: logged once.
    local remix=true -- sbo tiers remix: this game launch's switch for the enemy remixes.
    local unread={} -- A tiers line of the host that did not read, by his SteamID: logged once.
    local boss_hp=true -- sbo tiers bosshp: the boss lines' MaxHP raise (the native part's, from Dusk on), this launch.

    -- This save's SteamID and coop index, as online.modes.sp reads them; nil and why off a coop save.
    local function ids()
        local raw='\n'..(o.status() or '')
        local index=raw:match('\nslot=coop index=(%d+)')
        if not index then return nil,'not a coop save' end
        local id=raw:match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
        if not id then return nil,'the Steam link is not ready yet' end
        return id,index
    end
    local function path(name) return o.folder..'\\'..name end
    -- The journal of this save, or nil and why.
    local function journal()
        local id,index=ids()
        if not id then return nil,index end
        local name='sbo-tiers-'..id..'-'..index..'.txt'
        if name~=pay_name then
            local p=path(name)
            local new=Pay.new({
                -- With no file, its .tmp: a write removed the file and then failed to rename. Any other open error
                -- raises, so the journal is never written over a file it could not read.
                read=function()
                    local text,e,code=o.files.read(p)
                    if text==nil and code==2 then text,e,code=o.files.read(p..'.tmp') end
                    if text==nil and code~=2 then error(name..' not read: '..tostring(e)) end
                    return text
                end,
                write=function(text)
                    if not o.files.write(p..'.tmp',text) then return false end
                    o.files.remove(p) -- rename never replaces on Windows.
                    return o.files.rename(p..'.tmp',p)==true
                end,
                now=o.now,
            })
            local s=parse(o.status())
            local run=s and math.tointeger(tonumber(s.run))
            if run and (pay_name or new.took()~=run) then
                local top=0
                for _,e in ipairs(s.events) do if e.seq and e.seq>top then top=e.seq end end
                local ok,why=new.skip(run,top)
                if not ok then return nil,why end
            end
            pay_name,pay=name,new
        end
        return pay
    end
    -- SP's lines, or nil and why.
    local function lines()
        local ok,why=o.world.installed()
        if not ok then return nil,why or 'Survival Protocol is not installed' end
        return o.world.lines()
    end
    local function guest() return o.mode~=nil and o.mode()=='guest' end
    local function online() if o.run then return o.run() end end
    -- SP's world lines w as {n, line} pairs: tiers 1-6, then the boss lines up to SP's highest open tier. With a
    -- difficulty tier (base above 0) they go up to that one, whatever SP has opened. With bosshp off the boss lines
    -- carry no HP: the native part then gives a boss its attack raise only.
    local function sets_of(w,base)
        local open=base
        for _,t in ipairs(base==0 and o.world.tiers() or {}) do
            if t.open and t.tier<=Tiers.TIERS and t.tier>open then open=t.tier end
        end
        local out={}
        for n=1,Tiers.TIERS do if w.tiers[n] then out[#out+1]={n,w.tiers[n]} end end
        for t=1,open do
            local l=w.bosses[t]
            if l and not boss_hp and online()==nil then l={hp=0,atk=l.atk,effects=l.effects,name=l.name} end
            if l then out[#out+1]={t+Tiers.TIERS,l} end
        end
        return out
    end
    -- The rules of on (design 5.5): true and the plan, or false and why. On a guest of a Coop session the host decides:
    -- his line gives on or off, the seed and the lines; this save's setting and this PC's SP lines are not used.
    local function decide()
        local w,why,p
        local run=online()
        if run==false then return false,'no memory mission in play' end
        local base=run and run.tier or o.base and o.base() or 0
        local follows=guest()
        if run then follows=follows and run.joined end
        if follows then
            local id=run
            if not run then id,why=ids() end
            if not id then return false,why end
            if not host_plan then return false,'waiting for the line of the host of the Coop session' end
            if host_plan=='off' then return false,'off on the host of the Coop session' end
        else
            if run then w=RAISES
            else
                w,why=lines()
                if not w then return false,why end
                p,why=journal()
                if not p then return false,why end
            end
            if p and not p.on() and base==0 then return false,'off on this save' end
        end
        why=o.world.busy()
        if why then return false,why end
        for _,other in ipairs(o.runs) do
            why=other()
            if why then return false,why end
        end
        if follows then return true,nil,host_plan end
        -- An Online run has a seed of its own: the native part fixes the remixes' tier as a load begins, before the new
        -- run's group is in. Only another seed makes it take the new tier in that map.
        return true,nil,{seed=Tiers.seed_of(run and run.id or native and native.run),base=base,only=p~=nil and not p.on(),remix=remix or run~=nil,
            sets=sets_of(w,base)}
    end
    -- Mode word tiers in: a guest keeps the host's newest good line. A line from any member but the host of the Coop
    -- session is refused, logged once.
    local function listen()
        local from=o.host and o.host()
        for _,l in ipairs(o.take and o.take() or {}) do
            local plan
            if guest() and from and l.from==from then
                plan=line_plan(l.text)
                if not plan and not unread[from] then
                    unread[from]=true
                    o.log("the host's tiers line does not read: both games need the same SBO version. The last line stays")
                end
            elseif not refused[tostring(l.from)] then
                refused[tostring(l.from)]=true
                o.log('a tiers line from '..tostring(l.from)..' refused: only the host of the Coop session sends it')
            end
            if plan then host_plan=plan end
        end
        if not guest() then host_plan=nil end
    end
    -- Mode word tiers out: the host sends what his game runs while the pair is linked, at once, at a change and every
    -- EVERY seconds, so a guest who joins late gets it.
    local function share(on,plan)
        if not (o.mode and o.mode()=='host' and o.send and o.pair and o.pair() and native and native.run) then
            told=nil
            return
        end
        local text=line_text(on and native.state~='faulted',plan)
        local now=o.clock()
        if text==told and now-told_at<Tiers.EVERY then return end
        if o.send(text) then told,told_at=text,now end
    end
    -- One line a pass: the native part takes one request a pass and core/link.lua's queue keeps 32, so a burst would
    -- push out other modules' requests. A new group starts over from its first line (tiers seed).
    local outbox -- {text, run, lines, at}: the group being sent, at its next line.
    local said -- The last refused ask's why, logged once.
    local function send(text,run)
        if sent and sent.text==text and sent.run==run then outbox=nil return end
        sent=nil
        if not (outbox and outbox.text==text and outbox.run==run) then
            local lines={}
            for l in text:gmatch('[^\n]+') do lines[#lines+1]=l end
            outbox={text=text,run=run,lines=lines,at=1}
        end
        local l=outbox.lines[outbox.at]
        local ok,why=o.ask(l)
        if not ok then
            why='world tiers: not asked: '..l..': '..tostring(why)
            if why~=said then said=why o.log(why) end
            return
        end
        said=nil
        outbox.at=outbox.at+1
        if outbox.at>#outbox.lines then sent,outbox={text=text,run=run},nil end
    end
    -- The SP name of a taken event.
    local function name_of(e)
        local w=lines()
        local l=w and (e.boss and w.bosses or w.tiers)[e.tier]
        return l and l.name or ('tier '..e.tier)
    end
    -- Takes the status field's new kill events into the journal.
    local function take(p,s)
        if not s.run or #s.events==0 then return end
        local got,why=p.take(s.run,s.events)
        if not got then return o.log('world tiers: kills not taken: '..tostring(why)) end
        if why and why>0 then o.log('world tiers: '..why..' bad kill events skipped') end
        for _,e in ipairs(got) do if e.amount>0 and (not best or e.amount>best.amount) then best=e end end
        local full=p.used()>=Pay.CAP
        if full and not capped and #got>0 then o.tell(function(t) return t.tiers.cap end) end
        capped=full
    end
    local function batch(p)
        last_batch=o.clock()
        local paid,total,why=p.batch(o.world.pay)
        if why then o.log('world tiers: not paid: '..tostring(why)) end
        if paid and paid>0 then
            local name=best and name_of(best) or ''
            o.tell(function(t) return t.tiers.paid:format(paid,total,name) end)
            best=nil
        end
        return paid,why
    end

    function self.tick()
        native=parse(o.status())
        if o.paint then
            if o.off() then o.paint.stop() else o.paint.tick(native and native.state,native and native.paint or {},
                native and native.bodies) end
            -- The traits act only while the native part is on and the game runs: held (a load, a cutscene, photo mode,
            -- another zone or net mode), paused, off or faulted, they stop (a frenzy ends, a quake under way drops).
            if o.traits then
                if o.off() or not native or native.state~='on' or o.paused and o.paused() then o.traits.stop()
                else o.traits.tick(o.paint.records(),native.died) end
            end
        end
        -- Without SP no journal is opened or written: the native part gets tiers off and nothing more, except on a
        -- guest of a Coop session, whose game runs the host's group with no journal (her kills are not paid).
        -- On the Online save the journal is let go: the next coop save, the same one too, opens it anew and skips the
        -- kills the ring took meanwhile.
        local away=online()~=nil
        if away then pay,pay_name=nil,'' end
        local p=not away and o.world.installed()==true and journal()
        if p and native then take(p,native) end
        if o.off() then return end
        listen()
        local on,why,plan=decide()
        want={on=on,why=why,base=plan and plan.base>0 and plan.base or nil,remix=plan and remix_on(plan)}
        share(on,plan)
        if native and native.state~='faulted' then
            local mode=o.mode and o.mode()
            send(on and group(plan,o.pair~=nil and o.pair()==true,mode=='host' or mode=='guest') or 'tiers off',
                native.run)
        end
        if p and p.open()>0 and o.clock()-last_batch>=Tiers.BATCH then batch(p) end
    end
    -- sbo tiers on|off: the setting of this coop save. True, or false and why.
    function self.set(on)
        if o.off() then return false,'world tiers: refused after sbo off, until the game restarts' end
        local p,why=journal()
        if not p then return false,'world tiers run on a coop save only' end
        local w
        w,why=lines()
        if not w then return false,why end
        return p.set(on)
    end
    -- sbo tiers pay: the open events now. The seeds paid, or nil and why.
    function self.pay()
        if o.off() then return nil,'world tiers: refused after sbo off, until the game restarts' end
        local p,why=journal()
        if not p then return nil,why end
        return batch(p)
    end
    -- sbo tiers force <1-6|boss>: the next eligible spawn gets it. True, or false and why. Refused in a Coop session:
    -- the other games roll that spawn by the seed, so it would get another tier there.
    function self.force(word)
        local mode=o.mode and o.mode()
        if mode=='host' or mode=='guest' then
            return false,'world tiers force is refused in a Coop session: the other games would roll that spawn'
        end
        local n=math.tointeger(tonumber(word))
        if word=='boss' then n=Tiers.TIERS+1
        elseif not (n and n>=1 and n<=Tiers.TIERS and tostring(n)==word) then
            return false,'world tiers force takes 1 to 6 or boss'
        end
        return o.ask('tiers force '..n)
    end
    -- sbo tiers bosshp [on|off]: the boss lines' MaxHP raise for this game launch, on by default (on nil: unchanged).
    -- The native part raises a story boss's MaxHP from Dusk on only (not in the prologue zone). A boss raised before
    -- keeps its raise while it lives. Returns the switch and whether this game is a guest of a Coop session, whose
    -- game runs the host's lines.
    function self.boss_hp(on)
        if on~=nil then boss_hp=on==true end
        return boss_hp,guest()
    end
    -- {want: on|off, why: why off, native: the status word or nil, held: the native part's why while held, save: this
    -- save's setting, open: the seeds of the kills not paid yet}.
    function self.state()
        local p=journal()
        return {want=want.on and 'on' or 'off',why=want.why,native=native and native.state,
            held=native and native.state=='held' and native.why or nil,save=p and p.on() or false,
            open=p and p.open() or 0}
    end
    -- The difficulty tier the enemies fight at, 0 with none: the host's on a guest. 1 on Dawn too, where it raises no
    -- plain enemy. 0 too while no group runs and after a fault of the native part. For story.escalation, whose missions
    -- count only while it is the save's tier or above.
    function self.base() return native and native.state~='faulted' and want.base or 0 end
    -- The highest tier of the enemies within metres of EVE: at least base(), or a higher one among the 4 nearest raised
    -- ones that the native part names (kSpots). For fight.classes.
    function self.near(metres)
        local top=self.base()
        for _,w in ipairs(native and native.ways or {}) do
            if w.metres<=metres and w.tier>top then top=w.tier end
        end
        return top
    end
    -- The remix part of the line, from the status words rx= (state), rt= (the map's tier), rs= (made since the map
    -- load), rc= (left as they were while their body loaded) and rr= (bodies loaded/asked). Empty without them.
    local STATES={on='on',off='off',dawn='off on Dawn',held='held',faulted='off after a fault',
        refused='off: the game code is not as expected'}
    local function remix_words(n)
        if not n.rx then return '' end
        local switch=want.remix==nil and remix or want.remix
        return string.format('remixes %s, switch %s%s, map tier %s: %s made, %s left as they were while the body loaded,'..
            ' bodies loaded %s',STATES[n.rx] or n.rx,switch and 'on' or 'off',guest() and ' (the host\'s)' or '',
            n.rt or '0',n.rs or '0',n.rc or '0',n.rr or '0/0')
    end
    -- sbo tiers remix [on|off]: no word, the remix line; on or off, the switch for this game launch. True and the text,
    -- or false and why.
    function self.remix(on)
        if on==nil then
            local words=remix_words(native or {})
            return true,'enemy remixes: '..(words~='' and words or (remix and 'switch on' or 'switch off')..
                ', the native part says nothing yet')
        end
        if o.off() then return false,'world tiers: refused after sbo off, until the game restarts' end
        remix=on
        return true,'enemy remixes: '..(on and 'on' or 'off')..' until the game restarts'..
            (guest() and "; in this Coop session the host's switch counts" or '')
    end
    -- sbo tiers' line, then the remixes, then the way to the nearest raised enemies: "tier 1 40 m at 12 o'clock, 5 m
    -- up".
    function self.line()
        local n=native or {}
        local p=journal()
        local word=n.state or 'off'
        if word=='held' then word=word..' '..tostring(n.why) end
        local text=string.format('tiers: %s %s%s, seen %s eligible %s tiered %s raised %s kills %d, respawn seeds %d/%d this hour',
            word,online()~=nil and 'Online' or 'save '..(p and p.on() and 'on' or 'off'),
            want.base and ', difficulty tier '..want.base or '',
            n.seen or 0,n.elig or 0,n.tiered or 0,n.raised or 0,n.kills or 0,p and p.used() or 0,Pay.CAP)
        local rw=remix_words(n)
        if rw~='' then text=text..'; '..rw end
        for i,w in ipairs(n.ways or {}) do
            local up=w.up>0 and ', '..w.up..' m up' or w.up<0 and ', '..-w.up..' m down' or ''
            text=text..(i==1 and '; nearest raised: ' or '; ')..(w.boss and 'boss ' or '')..'tier '..w.tier..' '..
                w.metres..' m at '..w.hour.." o'clock"..up
        end
        return text
    end
    return self
end

return Tiers
