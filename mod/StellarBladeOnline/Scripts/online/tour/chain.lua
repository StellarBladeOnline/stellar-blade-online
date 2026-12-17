-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/chain.lua: Lily's quest chain on the Online save, one chain an account. She gives one quest at a time;
-- the next one comes by itself.
-- A quest whose system is not here (its module off, no Survival Protocol, no session to chat in) is passed over.
-- Skipped or finished, every quest can be played again from the page; a replay pays nothing.
-- The file (o.read, o.write) is one line: v2 state=<new|on|skipped|done> at=<quest|none> done=<ids|none>
-- social=<ids|none|skipped> owed=<seeds>. social holds the social quest's steps done. owed is written before Lily pays
-- and cleared once the ledger took it, so a crash between the two pays at the next start. The ledger refuses a second
-- payment by its key (economy.lua's tour_pay).
-- A v1 line (the 8-quest chain before the first hour, without social) belongs to an old tester: it reads as skipped,
-- its social quest skipped too (Schizo's answer to Q4, 17 Dec). Lily's intro is not in this file: it has one file a
-- character slot (wiring.lua).
-- A file that does not parse starts the chain again: nothing but the quests' marks is lost.
local Quests=require('online.tour.quests')
local Chain={PAY_EVERY=5} -- s between two tries to pay.
local STATES={new=true,on=true,skipped=true,done=true}
local BY={}
for i,q in ipairs(Quests) do BY[q.id]=i end

-- The file's line: {state, at (a quest's number), done={[id]=true}, social={[id]=true}, social_skipped, owed}.
function Chain.parse(text)
    text=text or ''
    local state,at,done,social,owed=text:match('^v2 state=(%a+) at=(%a+) done=([%a,]+) social=([%a_,]+) owed=(%d+)')
    if not state then
        state,at,done,owed=text:match('^v1 state=(%a+) at=(%a+) done=([%a,]+) owed=(%d+)')
        if STATES[state or ''] then state,at,social='skipped','none','skipped' end
    end
    if not STATES[state or ''] or (state=='on' and not BY[at]) then return {state='new',done={},social={},owed=0} end
    local s={state=state,at=state=='on' and BY[at] or nil,done={},social={},social_skipped=social=='skipped',
        owed=math.tointeger(tonumber(owed))}
    for id in done:gmatch('%a+') do if BY[id] then s.done[id]=true end end
    if not s.social_skipped then for id in social:gmatch('[%a_]+') do if id~='none' then s.social[id]=true end end end
    return s
end
function Chain.text(s)
    local ids,social={},{}
    for _,q in ipairs(Quests) do if s.done[q.id] then ids[#ids+1]=q.id end end
    for id in pairs(s.social) do social[#social+1]=id end
    table.sort(social)
    return string.format('v2 state=%s at=%s done=%s social=%s owed=%d\n',s.state,s.at and Quests[s.at].id or 'none',
        #ids>0 and table.concat(ids,',') or 'none',
        s.social_skipped and 'skipped' or #social>0 and table.concat(social,',') or 'none',s.owed)
end

-- o: save() the save's key (its own file) or nil while no save of ours is loaded; read(key) and write(key, text) that
-- file; has(id) whether the quest's system is here; sees(id) whether its signal reads true now; pay(amount) the new
-- total, or nil and why; say(id, ...) a line of Lily's; clock() in seconds; log(m).
function Chain.new(o)
    local self={}
    local key,s=nil,nil -- The save's key and its chain; nil with no save.
    local again=nil -- The quest played again (its number); for this Lua load only.
    local seen=false -- The current quest's screen was open at the last tick.
    local pay_at,said=-math.huge,nil
    local function save() if not o.write(key,Chain.text(s)) then o.log('tour: the progress was not written') end end
    local function current() return again or s and s.at end
    -- The first quest from number i whose system is here and that is not done, or nil.
    local function from(i)
        for k=i,#Quests do if not s.done[Quests[k].id] and o.has(Quests[k].id) then return k end end
    end
    local function pay(now)
        if s.owed==0 or now-pay_at<Chain.PAY_EVERY then return end
        pay_at=now
        local total,why=o.pay(s.owed)
        if not total then
            if why~=said then said=why; o.log('tour: '..s.owed..' Beta Seeds wait: '..tostring(why)) end
            return
        end
        local amount=s.owed
        s.owed=0
        save()
        if why~='already paid' then o.say('paid',amount,total) end
    end
    local function go(i)
        seen=false
        s.at=i
        s.state=i and 'on' or 'done'
        save()
        pay(o.clock()) -- After the save: what is owed outlives a crash. Before the next quest's line.
        if i then o.say('quest',Quests[i].id) else o.say('finished') end
        o.log('tour: '..(i and 'quest '..Quests[i].id or 'done'))
    end
    local function finish()
        if again then
            again,seen=nil,false
            return o.say('again')
        end
        local q=Quests[s.at]
        s.done[q.id]=true
        if q.pays then s.owed=q.pays end
        go(from(s.at+1))
    end
    -- Every 250 ms.
    function self.tick()
        local k=o.save()
        if k~=key then
            key,s,again,seen=k,k and Chain.parse(o.read(k)) or nil,nil,false
        end
        if not s then return end
        pay(o.clock())
        local i=current()
        if not i then return end
        local q=Quests[i]
        if not o.has(q.id) then -- Gone since it was given.
            if again then again=nil else go(from(i+1)) end
            return
        end
        local now=o.sees(q.id)==true
        if q.screen then
            if seen and not now then return finish() end
            seen=now
        elseif now then finish() end
    end
    -- The page's view, or nil with no save: {state, at (the current quest's id), again, quests={{id, done}} of the
    -- systems that are here}.
    function self.view()
        if not s then return nil end
        local i,list=current(),{}
        for _,q in ipairs(Quests) do if o.has(q.id) then list[#list+1]={id=q.id,done=s.done[q.id]==true} end end
        return {state=s.state,at=i and Quests[i].id,again=again~=nil,quests=list}
    end
    -- Start, or go on after a skip with the first quest not done.
    function self.start()
        if not s or s.state=='on' then return false end
        again=nil
        go(from(1))
        return true
    end
    function self.skip()
        if not s then return false end
        again,seen,s.state,s.at=nil,false,'skipped',nil
        save()
        o.log('tour: skipped')
        return true
    end
    -- Skip this step: the current quest stays not done and the chain goes on with the next one. Not during a replay.
    function self.skip_step()
        if not (s and s.state=='on' and s.at) or again then return false end
        o.log('tour: step '..Quests[s.at].id..' skipped')
        go(from(s.at+1))
        return true
    end
    -- A quest again, beside the chain. The chain's own current quest is not a replay.
    function self.replay(id)
        local i=BY[id]
        if not (s and i and o.has(id)) or s.at==i then return false end
        again,seen=i,false
        o.log('tour: again '..id)
        return true
    end
    function self.status()
        if not s then return 'tour: the Online save is not loaded' end
        return 'tour: '..Chain.text(s):gsub('\n','')..(again and ' again='..Quests[again].id or '')
    end
    return self
end
return Chain
