-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/tier.lua: the difficulty tier of one coop save, 1 (Dawn) to 6 (Extinction). Every coop save has one
-- from its first moment, story finished or not. There is no way back. It rises by one when the tier is cleared: missions
-- 1 to 12 and one finale done at it (missions.lua). Nothing else raises it.
-- The file (o.read, o.write) is one line: v4 tier=<1-6> cycle=<n> fresh=<15 of 0 and 1> done=<15 of 0 and 1>. cycle is
-- the New Game+ count the fresh marks are of. With another count the slot holds another story (a New Game+, a save put
-- in its place), so what was seen not done before says nothing about it and is dropped. No file: tier 1 with nothing
-- seen and nothing done. It is written once there is something to keep: a mark or a higher tier. A file that does not
-- parse or cannot be read: no tier. It is never written over, so a player's progress is not lost. One that cannot be read
-- (another program holds it) is read again every AGAIN s.
-- A v1 file is from when raid bosses raised the tier: tier 1 again. A v2 file is from when a tier had 14 missions, a v3
-- file from when it had 13: the marks go to the 15 as Missions.migrate says, nothing done is lost. An old file is kept
-- beside the new one (o.keep).
-- A new game in the slot of a save with a file starts on tier 1 again, the old file kept beside the new one (o.keep).
-- Its sign has three parts. The New Game+ count is 0. Mission 1 reads held and not done while mission 3 reads not held:
-- Quest_Epic_01 is held without Quest_Epic_02. The file has tier 2 or more, a count above 0 or a mission after 1 done.
-- Never in a replay save. Mission 1 alone says nothing: a load fills the kills after the quests (ending.h), so a save
-- past Abaddon reads it held and not done for a while.
-- A mission counts only against enemies of the tier. While they fight below it (o.low) for STOOD s, what was seen not
-- done is dropped and nothing is ticked: a mission done there then reads done without having been seen not done. One still
-- not done is seen again once they are at the tier.
-- In a replay save o.save gives the key of the save it came from: that file's tier and missions, tier 1 without a file.
-- That the replay save's missions (Missions.REPLAY) were seen not done there counts in that replay save alone: it is not
-- read from the file and not written to it. The save it came from holds those missions done.
local Missions=require('story.escalation.missions')
local Tier={TOP=6,STOOD=3,AGAIN=1} -- STOOD: s the same read stands before it counts (a load keeps the last's).
local function start(n,cycle) return {tier=n,cycle=cycle,fresh=Missions.NONE,done=Missions.NONE} end

-- The file's line: {tier, cycle, fresh, done}, or nil. Second: true for an old file to keep (v1 to v3). A v1 file holds
-- no count: 0.
function Tier.parse(text)
    text=text or ''
    local v,n,cycle,fresh,done=text:match('^v([234]) tier=([1-6]) cycle=(%d%d?) fresh=([01]+) done=([01]+)%s*$')
    local old=Missions.OLD[v]
    local size=old and old.size or Missions.COUNT
    if n and #fresh==size and #done==size then
        if old then fresh,done=Missions.migrate(v,fresh,done) end
        return {tier=math.tointeger(tonumber(n)),cycle=math.tointeger(tonumber(cycle)),fresh=fresh,done=done},old~=nil
    end
    if text:match('^v1 tier=[0-6] last=%S+%s*$') then return start(1,0),true end
end
function Tier.text(s)
    return string.format('v4 tier=%d cycle=%d fresh=%s done=%s\n',s.tier,s.cycle,s.fresh,s.done)
end

-- o: save() the save's key (its own file), nil off a coop save, in Online and after sbo off, then true in a replay
-- save; read(key) that file's text, nil when there is none, or nil and true when it is there and cannot be read;
-- write(key, text) true once on disk; keep(key, text) the same for the old file beside it, never over an older one;
-- cycle() the New Game+ count, nil while the world is not read; low(tier) whether the enemies fight below that tier;
-- missions() the 15 reads as one text, nil when not read; say(id, ...) a notice; clock() in seconds; log(m).
function Tier.new(o)
    local self={}
    local replay=false -- A replay save of save key is loaded, not that save itself.
    local key,s,broken=nil,nil,false -- The save's key, its state (Tier.parse; nil: a file we must not touch).
    local bare=false -- No file is on disk for key yet.
    local old=nil -- The old file's text until it is kept, then true until the new one is written.
    local again=nil -- When the file that cannot be read is read again.
    local count,since=nil,0 -- cycle()'s answer and since when it stands.
    local reads,held=nil,0 -- missions()'s answer and since when it stands.
    local below,told=nil,false -- Since when the enemies fight below the tier (nil: they do not). told: it was logged.
    local unwritten=false -- The failed write was logged.
    local function load()
        local k,r=o.save()
        r=r==true
        if k==key and r==replay and not (again and o.clock()>=again) then return end
        if k~=key or r~=replay then key,replay,s,broken,count,again,reads,old=k,r,nil,false,nil,nil,nil,nil end
        if not k then return end
        local text,unread=o.read(k)
        local kept
        s,kept=Tier.parse(text)
        bare=text==nil and not unread
        if bare then s=start(1,0) end
        if s and replay then s=Missions.unseen(s,Missions.REPLAY) end
        old=kept and text or nil
        again=text==nil and unread and o.clock()+Tier.AGAIN or nil
        local was=broken
        broken=not s
        if broken and not was then
            o.log('the file of save '..k..' does not parse or cannot be read: no tier, the file stays')
        end
    end
    local function stood(from) return o.clock()-from>=Tier.STOOD end
    local function put(new)
        if type(old)=='string' and o.keep(key,old) then
            o.log('the old file of save '..key..' is kept beside it')
            old=true -- Kept once: a failed write that follows does not keep it again.
        end
        if type(old)~='string' and o.write(key,Tier.text(new)) then
            s,old,bare,unwritten=new,nil,false,false
            return true
        end
        if not unwritten then unwritten=true o.log('the tier was not written') end
        return false
    end
    -- Every 250 ms. The ticks are on disk before the tier rises: a game closed in between raises it at the next load.
    function self.tick()
        load()
        local cycle,line=nil,nil
        if key then cycle,line=o.cycle(),o.missions() end
        if cycle~=count then count,since=cycle,o.clock() end
        if line~=reads then reads,held=line,o.clock() end
        local read=stood(held) and reads or nil
        -- A new game in this slot: tier 1 again. The file stays as it is until the old one is kept.
        if s and not replay and not old and count==0 and stood(since) and read and read:sub(1,1)=='1'
            and read:sub(3,3)=='0' and (s.tier>1 or s.cycle>0 or s.done:find('1',2,true)) then
            o.log('a new game on save '..key..': tier 1 again')
            old,s=Tier.text(s),start(1,0)
        end
        if s and o.low(s.tier) then below=below or o.clock() else below,told=nil,false end
        if not s or count==nil or not stood(since) then return end
        local from=s
        -- The count of a replay save is as old as the save it was made from.
        if not replay and count~=s.cycle then from=Missions.forget(s,count) end
        local new,all=nil,false
        if below and stood(below) then
            if from.fresh~=from.done then from=Missions.forget(from,from.cycle) end
            if not told then
                told=true
                o.log('the enemies fight below tier '..s.tier..': no mission counts until they are at it')
            end
        else new,all=Missions.step(from,read,replay and Missions.REPLAY or nil) end
        new=new or from~=s and from or nil
        local before=Missions.count(s)
        if replay and Missions.count(new or s)==before then s=new or s
        elseif bare and new and new.fresh==Missions.NONE then s=new -- Nothing to keep yet: no file.
        elseif new or old then
            -- A replay save's marks of the missions not done stay in memory only: they are not of the save it came from.
            local keep=new or s
            if not put(replay and Missions.unseen(keep,Missions.REPLAY) or keep) then return end
            if replay then s=keep end
            local done=Missions.count(s)
            if done>before then
                o.log('tier '..s.tier..': '..done..' missions done')
                o.say('mission',s.tier,Missions.clears(s.done)) -- Its clears of CLEARS.
            end
        end
        if all and s.tier<Tier.TOP and put(start(s.tier+1,s.cycle)) then
            o.log('tier '..s.tier..' on save '..key)
            o.say('raised',s.tier)
        end
    end
    -- 1 to 6, or nil off a coop save and while the file cannot be read.
    function self.tier()
        load()
        return s and s.tier or nil
    end
    -- The 15 missions at this tier, each open, fresh or done (missions.lua), or nil without a tier.
    function self.missions() return self.tier() and Missions.list(s) or nil end
    -- Each nil without a tier. done_at(i,t): whether mission i was done at tier t. ever_done(i): at any tier. open(i):
    -- whether mission i can be played (Missions.open, the reason second). top(): the highest tier open, the tier itself.
    local function marks() return self.tier() and Missions.marks(s,Tier.TOP) or nil end
    function self.done_at(i,t)
        local m=marks()
        if m and m[t] then return m[t]:sub(i,i)=='1' end
    end
    function self.ever_done(i)
        local m=marks()
        if m then return Missions.ever(m,i) end
    end
    function self.open(i)
        local m=marks()
        if m then return Missions.open(m,i) end
    end
    self.top=self.tier
    -- nosave (also in a replay of no known save), open (the tier second) or broken.
    function self.state()
        load()
        if not key then return 'nosave' end
        if s then return 'open',s.tier end
        return 'broken'
    end
    return self
end
return Tier
