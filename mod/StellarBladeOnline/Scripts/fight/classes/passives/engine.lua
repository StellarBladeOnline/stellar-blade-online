-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/engine.lua: runs the passive skills of the class played (list.lua) and Field dressing, the
-- self-heal of every class but the Vitalist (classes.lua's DRESSING). No button starts them. An active skill with an
-- entry in list.lua gets its triggers here too.
-- * A holder is a row with no end on EVE. Each 250 ms the rows that run on her (rows= of the native status' passive=
--   line, native/src/fight/classes/passives/) are compared with those the open passives need. One that is missing is
--   asked. One that should not run is ended by List.END, which ends all of them: the wanted ones come back.
-- * A trigger comes from the native part through burst/watch.lua. It runs the passives that wait for it.
-- * The sums that last while a passive says so (list.lua's SUMS) are one row each, written and asked anew when their
--   number changes. guard also holds the 60 % where the class's own active skills cut more by themselves.
-- * The clocks are one cooldown of their own, so a passive that waits holds back neither a tool nor a change of the
--   class. Another class or save finds the same wait.
-- EVE's HP are the hp= word of the burst= line. Field dressing needs that alone. It does not stop a deadly hit.
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Steps=require('fight.classes.progress.steps')
local Live=require('fight.classes.rows.live')
local List=require('fight.classes.passives.list')
local Give=require('fight.classes.passives.give')
local D=Classes.DRESSING
local Engine={
    JUST=1,  -- Seconds between two perfect parries or dodges that count.
    AGAIN=2, -- Seconds until a holder that is still missing is asked again.
    ENDED=1, -- Seconds until rows that still run are ended again.
    STOPS=3, -- How often stop asks to end them.
}
-- o: off() why no skill may be used where EVE is, or nil and the class (tools/use.lua's); bought(id) the steps of a
-- skill, nil while it is closed; paused() whether the game is paused or in photo mode; status() the native status
-- text, '\n' first; target() her GUID and her controller, or nil while she is down or in a cutscene; controller() her
-- controller alone, for stop; apply(pc, guid, row); cooldown one of its own (tools/cooldown.lua's); clock() in seconds;
-- linked() whether the test words count for nothing (a friend linked, Online); sooner(ids, seconds) makes these actives
-- ready sooner; ago and longer: those of the actives' cooldown; say(word, ...) the notice of ui/text/'s classes word
-- with its numbers; log(text).
function Engine.new(o)
    local self={}
    local HOLDERS={} -- Every row that a passive may keep on EVE.
    for _,row in pairs(List.NEEDS) do HOLDERS[row]=true end
    for _,p in pairs(List.PASSIVES) do for _,row in ipairs(p.hold or {}) do HOLDERS[row]=true end end
    local SUMS,CUTTERS={},{} -- The sums' names in order. The skills whose own rows cut damage.
    for name,s in pairs(List.SUMS) do
        SUMS[#SUMS+1]=name
        for _,row in ipairs(s.rows) do HOLDERS[row]=true end
    end
    table.sort(SUMS)
    for _,c in pairs(List.CUTS) do CUTTERS[c[1]]=true end
    local class,open,kept=nil,{},{} -- The class that may use its skills here, its open entries in order and by id.
    local summed=false -- Whether the sums are written: an open entry adds to them or an open active cuts damage.
    -- The native status as last read: the word of its passive= line, our rows on EVE, her HP and shield, the enemies.
    local state,runs,hp,max,shield,top,near=nil,{},nil,nil,0,0,{}
    local staged=nil -- When List.STAGE last ran on EVE.
    local harms={} -- By ID: the game's rows on EVE that the native part names (kStates in passives.h).
    local missing,asked,totals={},{},{} -- By row: passes without it, when it was asked. By sum: what was asked.
    local ended,holding=nil,false -- When END was asked; whether a holder ran at the last look.
    local guid,used,stops,stopped=nil,false,0,nil -- For stop: the EVE seen last, whether rows of ours may run on her.
    local just,counts,all=nil,{},false -- all: sbo class events on.
    local idle,passed=0,o.clock() -- The seconds of pauses so far, which no entry's own clock counts. The last pass.
    local failed,told,broken=nil,false,{} -- What was logged once.
    -- One row put on EVE, with its number written first where it has one. False when the game did not take it.
    local function ask(pc,who,row,value)
        local ok,why=pcall(function()
            if value then Live.value(row,value) end
            o.apply(pc,who,row)
        end)
        why=not ok and tostring(why) or nil
        if why and why~=failed then o.log('passives: row '..row..' not asked: '..why) end
        failed=why
        return ok
    end
    local function eve()
        local read,who,pc=pcall(o.target)
        if read and who then return who,pc end
    end
    local give=Give.new({clock=o.clock,target=o.target,apply=o.apply,log=o.log,
        vitals=function() return self.vitals() end,stronger=function() return self.stronger() end,
        healing=function()
            local sum=0
            for row,h in pairs(List.HEALS) do
                if runs[row] then sum=sum+Steps.values(h[1],o.bought(h[1]))[h[2]]/h.seconds end
            end
            return sum
        end})
    -- What an entry can do (list.lua's x.p).
    local powers={heal=give.heal,shield=give.shield,burst=give.burst,beta=give.beta,ago=o.ago,
        sooner=function(seconds,id) o.sooner(id and {id} or Skills.OF[class],seconds) end}
    function powers.ask(row)
        local who,pc=eve()
        if who then ask(pc,who,row) end
    end
    function powers.once(key,seconds)
        if o.cooldown.owed(key)>0 or not eve() then return false end
        o.cooldown.start(key,seconds,0)
        return true
    end
    function powers.longer(id,by,most,first,row,name)
        -- A death or a map change ends the effect. The clock runs on.
        if not (runs[first] or runs[row]) then return end
        local left=o.longer(id,by,most)
        if not left then return end
        Live.number(Live.row('EffectTable',name),'LifeTime',left)
        powers.ask(row)
    end

    local function read(text)
        local line=text:match('\npassive=([^\r\n]*)')
        state=line and line:match('^%S+')
        hp,max=text:match('\nburst=[^\r\n]* hp=(%d+)/(%d+)')
        hp,max=tonumber(hp),tonumber(max)
        harms={}
        if state~='on' then return end
        runs,near,holding={},{},false
        for id in (line:match(' state=(%S+)') or ''):gmatch('%d+') do harms[math.tointeger(tonumber(id))]=true end
        for id in (line:match(' rows=(%S+)') or ''):gmatch('%d+') do
            id=math.tointeger(tonumber(id))
            runs[id]=true
            holding=holding or HOLDERS[id]==true
        end
        used=used or holding
        shield,top=line:match(' shield=(%d+)/(%d+)')
        shield,top=tonumber(shield) or 0,tonumber(top) or 0
        for tenths,boss in (line:match(' near=(%S+)') or ''):gmatch('(%d+)(b?)') do
            near[#near+1]={tonumber(tenths)/10,boss=='b'}
        end
    end
    -- The open entries of the class with their numbers now.
    local function list()
        local off,id=o.off()
        local before,was=kept,class
        class,open,kept,summed=not off and id or nil,{},{},false
        if class~=was then give.drop() end
        for _,skill in ipairs(class and Skills.list(class) or {}) do
            local bought,p=o.bought(skill),List.PASSIVES[skill]
            if bought and (CUTTERS[skill] or p and p.sum) then summed=true end
            if bought and p then
                local x=before[skill] or {id=skill,p=powers}
                x.b,x.v=bought,Steps.values(skill,bought)
                open[#open+1],kept[skill]=x,x
            end
        end
    end
    -- fn of an entry. What it raises stops nothing else and is logged once an entry.
    local function call(x,fn,...)
        local ok,out=pcall(fn,x,...)
        if ok then return out end
        if not broken[x.id] then o.log(x.id..': '..tostring(out)) end
        broken[x.id]=true
    end
    -- The rows that may run now: true to be asked, false for one that is left alone, as it rests or is a sum.
    local function wanted()
        local want={}
        if harms[List.STAGE] then staged=o.clock() end
        local stage=staged~=nil and o.clock()-staged<List.AFTER
        for _,x in ipairs(open) do
            local p=List.PASSIVES[x.id]
            for _,row in ipairs(not (p.yields and stage) and p.hold or {}) do want[row]=not p.rest or o.cooldown.owed(x.id)==0 end
            for _,name in ipairs(p.on or {}) do
                if List.NEEDS[name] then want[List.NEEDS[name]]=true end
            end
        end
        if summed then
            for _,s in pairs(List.SUMS) do for _,row in ipairs(s.rows) do want[row]=false end end
        end
        if all and class and not o.linked() then for _,row in pairs(List.NEEDS) do want[row]=true end end
        return want
    end
    -- Whether a row that should run has to be asked: two passes without it, AGAIN seconds after it was asked.
    local function lost(row)
        missing[row]=not runs[row] and (missing[row] or 0)+1 or nil
        return missing[row]~=nil and missing[row]>=2
            and not (asked[row] and o.clock()-asked[row]<Engine.AGAIN)
    end
    -- What the open entries add up to, in tenths of a percent, or nil where no sum is written.
    local function sums()
        if not summed then return nil end
        local total={}
        for _,name in ipairs(SUMS) do total[name]=0 end
        local s={share=hp/max*100,shield=top>0 and shield/top*100 or 0,now=o.clock()-idle,near=function(metres)
            local n,bosses=0,0
            for _,e in ipairs(near) do
                if e[1]<=metres then n,bosses=n+1,bosses+(e[2] and 1 or 0) end
            end
            return n,bosses
        end}
        for _,x in ipairs(open) do
            local p=List.PASSIVES[x.id]
            if p.sum then
                local adds=call(x,p.sum,s) or {}
                for name in pairs(total) do total[name]=total[name]+(adds[name] or 0) end
            end
        end
        local cuts=0
        for row,c in pairs(List.CUTS) do
            if runs[row] then cuts=cuts+Steps.values(c[1],o.bought(c[1]))[c[2]] end
        end
        total.guard=math.min(total.guard,List.MOST-cuts)
        for name,n in pairs(total) do total[name]=math.floor(n*10+0.5)/10 end
        return total
    end
    -- Field dressing: under so little HP, once its clock is over.
    local function dress()
        if o.cooldown.owed(D.id)>0 or not (class and Classes.dresses(class)) then return end
        if not hp or hp==0 or hp*100>=max*D.under then return end
        local who,pc=eve()
        if not who or not ask(pc,who,D.row) then return end
        o.cooldown.start(D.id,D.cooldown,D.active)
        o.log(('%s: row %d asked at %d of %d HP'):format(D.id,D.row,hp,max))
        o.say('dressed',D.active,D.cooldown)
    end

    -- Each 250 ms pass.
    function self.tick()
        stops=0
        o.cooldown.tick()
        local text=o.status()
        read(text)
        list()
        local t=o.clock()
        local waits=(class or holding) and o.paused()
        if waits then idle=idle+t-passed end
        passed=t
        if not (class or holding) or waits then return end -- Nothing to do: the game is asked nothing.
        dress()
        if state~='on' then
            if not state and open[1] and not told and text:find('\nburst=',1,true) then
                told=true
                o.log('passives: off, the native part has no passive line')
            end
            return
        end
        local want,extra,now=wanted(),false,o.clock()
        for row in pairs(runs) do extra=extra or HOLDERS[row] and want[row]==nil end
        local who,pc=eve()
        if not who then return end
        guid=who
        if extra then
            if not ended or now-ended>=Engine.ENDED then
                ended,missing,asked,totals=now,{},{},{}
                if ask(pc,who,List.END) then o.log('passives: row '..List.END..' asked: ends the rows that run') end
            end
            return
        end
        ended=nil
        local rows={}
        for row,yes in pairs(want) do if yes then rows[#rows+1]=row end end
        table.sort(rows)
        for _,row in ipairs(rows) do
            if lost(row) then
                asked[row],used=now,true
                if ask(pc,who,row) then o.log('passives: row '..row..' asked') end
            end
        end
        local total=hp and sums()
        for _,name in ipairs(total and SUMS or {}) do
            local s,n,again=List.SUMS[name],total[name],false
            for _,row in ipairs(s.rows) do again=n~=0 and lost(row) or again end
            -- A row of an earlier Lua load holds a number that is not known.
            if again or n~=(totals[name] or runs[s.rows[1]] and 'unknown' or 0) then
                totals[name],used=n,true
                for _,row in ipairs(s.rows) do
                    asked[row]=now
                    ask(pc,who,row,n*s.one)
                end
            end
        end
        give.flush()
    end
    -- A trigger (List.EVENTS), in the frame the native part gives it.
    function self.event(name)
        counts[name]=(counts[name] or 0)+1
        local now,group=o.clock(),List.GROUP[name] or name
        -- JUST holds back the group alone: an entry that waits for parry or dodge by name gets each of them.
        local early=group=='just' and just~=nil and now-just<Engine.JUST
        if group=='just' and not early then just=now end
        for _,x in ipairs(open) do
            local p=List.PASSIVES[x.id]
            x.now=now-idle
            if p.fires==name and o.cooldown.owed(x.id)==0 then
                local seconds=math.floor(x.v.cooldown+0.5)
                o.cooldown.start(x.id,x.v.cooldown,0)
                o.log(x.id..': '..seconds..' s')
                o.say(name,seconds)
            end
            for _,on in ipairs(p.on or {}) do
                if on==name or on==group and not early then call(x,p.run,name) break end
            end
        end
        if not o.paused() then give.flush() end
    end
    -- After sbo off, each 250 ms pass: ends the rows of the EVE seen last. The status has no GUID any more.
    function self.stop()
        give.drop()
        if not (guid and used) or stopped and stops>0 and o.clock()-stopped<Engine.ENDED then return end
        local fine,pc=pcall(o.controller)
        if not (fine and pc) then return end
        ask(pc,guid,List.END)
        stops,stopped=stops+1,o.clock()
        if stops==Engine.STOPS then used=false end
    end
    -- The seconds until a passive's clock is over, then those Field dressing still runs.
    function self.left(id)
        local _,active=o.cooldown.left(id)
        return o.cooldown.owed(id),active
    end
    -- Whether an open entry may make that active ready sooner.
    function self.soon(id)
        for _,x in ipairs(open) do
            local soon=List.PASSIVES[x.id].soon
            if type(soon)=='function' then
                local fn=soon
                soon=call(x,function() return fn(x.v) end)
            end
            if soon==true or soon==id then return true end
        end
        return false
    end
    -- Whether the native part's last list of our rows on EVE holds that one.
    function self.shown(row) return runs[row]==true end
    -- EVE's HP, her max HP and her max shield as last read. The HP are nil while they cannot be read.
    function self.vitals() return hp,max,top end
    -- The percent that the sum heal adds to every heal that reaches her, as last asked.
    function self.stronger() return totals.heal or 0 end
    -- The game's rows that stun EVE, throw her down, block her skills or hold her, as a set of their IDs
    -- (tools/harm.lua).
    function self.harms() return harms end
    -- Burst for EVE that no passive gives, within the same limit: what a skill gives back of its cost.
    function self.burst(n) give.burst(n) end
    -- Gives every entry one more power: x.p[name] is fn.
    function self.power(name,fn) powers[name]=fn end
    -- Whether the triggers and the rows on EVE are needed: burst/watch.lua polls then.
    function self.reading() return class~=nil or holding end
    -- sbo class events: the holder of every trigger with no passive that needs it. Never while a friend is linked
    -- nor in Online.
    function self.events(on) all=on end
    -- For sbo class.
    function self.line()
        if state~='on' then return 'passives: '..(state or 'no passive line yet') end
        local rows,seen={},{}
        for row in pairs(runs) do if HOLDERS[row] then rows[#rows+1]=row end end
        table.sort(rows)
        for i=1,List.LAST do
            local name=List.EVENTS[i]
            if counts[name] then seen[#seen+1]=name..' '..counts[name] end
        end
        local out={'holds '..(rows[1] and table.concat(rows,' ') or 'none')}
        for _,name in ipairs(SUMS) do out[#out+1]=('%s %g'):format(name,totals[name] or 0) end
        out[#out+1]=('Burst %g of %d'):format(give.spent(),Give.BURST)
        out[#out+1]='events: '..(seen[1] and table.concat(seen,', ') or 'none')
        return 'passives: '..table.concat(out,', ')
    end
    return self
end
return Engine
