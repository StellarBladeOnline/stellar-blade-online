-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/xp.lua: the XP of the chosen class. Raid kills, Survival Protocol runs and world tier
-- kills are read from the Beta Seeds ledger, each line once: store.lua's file keeps the newest one counted. A skill
-- used in a fight gives TOOL. A story mission pays once for each difficulty tier it is done at.
local Xp={
    EVERY=10, -- Seconds between two reads of the ledger and the missions.
    HOLD=30,  -- Seconds at least between two writes for skill XP alone. A crash loses no more than that.
    TOOL=2,
    RAID=100, -- A raid kill, for each pay tier: the lower of the boss's tier and the player's, at least 1.
    SEEDS=10, -- A seed of a Survival Protocol run or of world tier kills.
    MISSION=400, -- A story mission done, for each difficulty tier.
    MISSIONS=15, -- The story missions of a tier (story.escalation).
    CLEARS=13, -- fight.classes' copy of story.escalation's Missions.CLEARS: the clears that open the next tier.
}

-- The XP owed for story missions at that tier (nil or false: not known) with done missions done there, after paid
-- {tier, count}: what is left of the tiers passed since, then those of this one. 0 at or below paid. A tier passed
-- since pays CLEARS at most: it rose after 13 clears, so its other finales were never played.
-- shortcut: a count of a file from when a tier had 13 or 14 missions is read as one of 15, so a Matrix 11 paid there as
-- one mission pays its two new parts once. Move the counts if that XP ever matters.
function Xp.missions(paid,tier,done)
    local sum=0
    for t=paid[1],tier or 0 do
        sum=sum+t*math.max(0,(t<tier and Xp.CLEARS or done)-(t==paid[1] and math.min(paid[2],Xp.MISSIONS) or 0))
    end
    return Xp.MISSION*sum
end

-- The XP of one ledger line {kind, key, amount} at a difficulty tier, nil without one.
function Xp.line(e,tier)
    if e.kind~='pay' then return 0 end
    local boss=e.key:match('^raidz%w+t([1-6])@') or e.key:match('^raid([1-6])@')
    if boss then
        boss,tier=math.tointeger(tonumber(boss)),tier or 1
        local xp=Xp.RAID*math.max(1,math.min(boss,tier))
        return tier-boss>=2 and xp//5 or xp
    end
    if e.key:match('^%d+%-%d+%-%d+%-%d+$') or e.key:match('^wt%-%d+$') then return Xp.SEEDS*e.amount end
    return 0
end

-- The ledger lines after last: their XP, the newest line counted and whether last was there. The read stops at a
-- pending line. A dropped one paid nothing and its key may come again, so it is skipped and never becomes last.
-- last gone: nothing counts and the newest line is the new last. An empty ledger keeps a last: its file may be away.
function Xp.read(lines,last,tier)
    if #lines==0 and last~='?' then return 0,last,true end
    local sum,newest,found=0,'-',last=='-'
    for _,e in ipairs(lines) do
        if e.state=='pending' then break end
        if e.state~='dropped' then
            newest=e.kind..':'..e.key
            if found then sum=sum+Xp.line(e,tier) end
            found=found or newest==last
        end
    end
    return sum,newest,found
end

-- o: store (store.lua's); class() the chosen class's id or nil; ledger() every ledger line {kind, key, amount, state}
-- in order, or nothing while it cannot be read; tier() the difficulty tier, nil without one, false while it cannot be
-- told: nothing counts then, the ledger and the missions wait; done() how many story missions are done at that tier,
-- nil while not known; fighting() whether an enemy near EVE fights; say() the notice that the class can buy a step now;
-- clock() in seconds; log(text).
function Xp.new(o)
    local self={}
    local key,tools=nil,{} -- The save and its skill XP not written yet, by class.
    local due,wrote=-math.huge,-math.huge -- When the next read comes, when the last write was.
    local asked,could=nil,nil -- The save and class last asked whether a step can be bought, and the answer.
    local function last()
        local l,k=o.store.last()
        if k~=key then key,tools=k,{} end
        return l
    end
    -- A skill of the chosen class was used.
    function self.used()
        last()
        local class=o.class()
        if class and o.fighting() then tools[class]=(tools[class] or 0)+Xp.TOOL end
    end
    -- Writes n skill XP of a class with the rest of x. store.add's answer.
    local function add(class,n,x)
        x.used=n
        local ok,why=o.store.add(class,x)
        -- Nothing to write and no reason: the day or the class holds no more, so that skill XP is lost.
        if n>0 and (ok or not why) then tools[class]=tools[class]-n end
        return ok
    end
    -- Says once that the class has enough for a step. The first answer after a load and for another save or class says
    -- nothing.
    local function notice(class)
        local of,can=key..' '..tostring(class),class~=nil and o.store.can(class)
        if of==asked and can and not could then o.say() end
        asked,could=of,can
    end
    -- Every 250 ms.
    function self.tick()
        local now=o.clock()
        if now<due then return end
        due=now+Xp.EVERY
        local from,tier,class=last(),o.tier(),o.class()
        if not from or tier==false then return end
        local lines,done=o.ledger(),tier and o.done()
        local sum,newest,found=0,from,true
        if lines then sum,newest,found=Xp.read(lines,from,tier) end
        -- What a class chosen before has left comes first.
        for other,n in pairs(tools) do if other~=class and n>0 then add(other,n,{}) end end
        local used=(newest~=from or now-wrote>=Xp.HOLD) and tools[class] or 0
        if add(class,used,{xp=sum,missions=done and {tier,done},last=newest}) then
            wrote=now
            if not found and from~='?' then
                o.log('ledger line '..from..' is gone: class XP counts on after '..newest)
            end
        end
        notice(class)
    end
    return self
end
return Xp
