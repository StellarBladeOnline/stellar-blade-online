-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/tier.lua: the escalation tier of one coop save, 1 to 6. Closed until the player opens it, which
-- takes a finished story. There is no way back. It rises by one when every story mission was done at the tier
-- (missions.lua). Nothing else raises it.
-- The file (o.read, o.write) is one line: v2 tier=<1-6> cycle=<n> fresh=<14 of 0 and 1> done=<14 of 0 and 1>. cycle is
-- the New Game+ count the fresh marks are of. With another count the slot holds another story (a New Game+, a new game, a
-- save put in its place), so what was seen not done before says nothing about it and is dropped. No file: closed. A file
-- that does not parse or cannot be read: closed and never written over, so a player's progress is not lost. One
-- that cannot be read (another program holds it) is read again every AGAIN s.
-- A v1 file is from when raid bosses raised the tier: open, at tier 1 again. It is kept beside the new one (o.keep).
-- A save whose story reads unfinished for STOOD s is closed with a file too: a new game in that slot found the old
-- save's. The file stays.
-- A mission counts only against enemies of the tier. While they fight below it (o.low) for STOOD s, what was seen not
-- done is dropped and nothing is ticked: a mission done there then reads done without having been seen not done. One still
-- not done is seen again once they are at the tier.
-- In a replay save o.save gives the key of the save it came from: that file's tier and missions. The story of a replay
-- save always reads unfinished, so there the file alone says whether it is open. It cannot be opened from a replay.
-- That the replay save's mission was seen not done there counts in that replay save alone: it is not read from the file
-- and stays in memory until the mission is done. The save it came from holds that mission done.
local Missions=require('story.escalation.missions')
local Tier={TOP=6,STOOD=3,AGAIN=1} -- STOOD: s the same read stands before it counts (a load keeps the last's).
local function start(n,cycle) return {tier=n,cycle=cycle,fresh=Missions.NONE,done=Missions.NONE} end

-- The file's line: {tier, cycle, fresh, done}, or nil. Second: true for a v1 file, which holds no count: 0.
function Tier.parse(text)
    text=text or ''
    local n,cycle,fresh,done=text:match('^v2 tier=([1-6]) cycle=(%d%d?) fresh=([01]+) done=([01]+)%s*$')
    if n and #fresh==Missions.COUNT and #done==Missions.COUNT then
        return {tier=math.tointeger(tonumber(n)),cycle=math.tointeger(tonumber(cycle)),fresh=fresh,done=done}
    end
    if text:match('^v1 tier=[0-6] last=%S+%s*$') then return start(1,0),true end
end
function Tier.text(s)
    return string.format('v2 tier=%d cycle=%d fresh=%s done=%s\n',s.tier,s.cycle,s.fresh,s.done)
end

-- o: save() the save's key (its own file), nil off a coop save, in Online and after sbo off, then true in a replay
-- save; read(key) that file's text, or nil and true when it is there and cannot be read; write(key, text) true once on
-- disk; keep(key, text) the same for the v1 file beside it; finished() whether the story is finished, nil when not
-- read; cycle() the New Game+ count, nil when not read; low(tier) whether the enemies fight below that tier; missions()
-- the 14 reads as one text, nil when not read; say(id, ...) a notice; clock() in seconds; log(m).
function Tier.new(o)
    local self={}
    local replay=false -- A replay save of save key is loaded, not that save itself.
    local key,s,broken=nil,nil,false -- The save's key, its state (Tier.parse; nil: closed), a file we must not touch.
    local old=nil -- The v1 file's text until it is kept and the new one written.
    local again=nil -- When the file that cannot be read is read again.
    local answer,count,since=nil,nil,0 -- finished()'s and cycle()'s answers and since when both stand.
    local reads,held=nil,0 -- missions()'s answer and since when it stands.
    local below,told=nil,false -- Since when the enemies fight below the tier (nil: they do not), and whether it was logged.
    local unwritten=false -- The failed write was logged.
    local function load()
        local k,r=o.save()
        r=r==true
        if k==key and r==replay and not (again and o.clock()>=again) then return end
        if k~=key or r~=replay then key,replay,s,broken,answer,again,reads,old=k,r,nil,false,nil,nil,nil,nil end
        if not k then return end
        local text,unread=o.read(k)
        local v1
        s,v1=Tier.parse(text)
        if s and replay then s=Missions.unseen(s,Missions.REPLAY) end
        old=v1 and text or nil
        again=text==nil and unread and o.clock()+Tier.AGAIN or nil
        local was=broken
        broken=not s and (text~=nil or unread==true)
        if broken and not was then
            o.log('the file of save '..k..' does not parse or cannot be read: closed, the file stays')
        end
    end
    local function stood(from) return o.clock()-from>=Tier.STOOD end
    local function unfinished() return not replay and answer==false and stood(since) end
    local function put(new)
        if (not old or o.keep(key,old)) and o.write(key,Tier.text(new)) then
            if old then o.log('the raid bosses\' tier of save '..key..' is kept as .old.txt: tier 1') end
            s,old,unwritten=new,nil,false
            return true
        end
        if not unwritten then unwritten=true o.log('the tier was not written') end
        return false
    end
    -- Every 250 ms. The ticks are on disk before the tier rises: a game closed in between raises it at the next load.
    function self.tick()
        load()
        local now,cycle,line=nil,nil,nil
        if key then now,cycle,line=o.finished(),o.cycle(),o.missions() end
        if now~=answer or cycle~=count then answer,count,since=now,cycle,o.clock() end
        if line~=reads then reads,held=line,o.clock() end
        if s and o.low(s.tier) then below=below or o.clock() else below,told=nil,false end
        if not s or answer==nil or unfinished() or not stood(since) then return end
        local from=s
        if not replay then -- The count of a replay save is as old as the save it was made from.
            if not count then return end
            if count~=s.cycle then from=Missions.forget(s,count) end
        end
        local new,all=nil,false
        if below and stood(below) then
            if from.fresh~=from.done then from=Missions.forget(from,from.cycle) end
            if not told then
                told=true
                o.log('the enemies fight below tier '..s.tier..': no mission counts until they are at it')
            end
        else new,all=Missions.step(from,stood(held) and reads or nil,replay and Missions.REPLAY or nil) end
        new=new or from~=s and from or nil
        local before=Missions.count(s)
        if replay and Missions.count(new or s)==before then s=new or s
        elseif new or old then
            if not put(new or s) then return end
            local done=Missions.count(s)
            if done>before then
                o.log('tier '..s.tier..': '..done..' missions done')
                o.say('mission',s.tier,done)
            end
        end
        if all and s.tier<Tier.TOP and put(start(s.tier+1,s.cycle)) then
            o.log('tier '..s.tier..' on save '..key)
            o.say('raised',s.tier)
        end
    end
    -- 1 to 6, or nil while closed.
    function self.tier()
        load()
        return s and not unfinished() and s.tier or nil
    end
    -- The 14 missions at this tier, each open, fresh or done (missions.lua), or nil while closed.
    function self.missions() return self.tier() and Missions.list(s) or nil end
    -- nosave (also in a replay of a save where it is closed), open (the tier second), broken, ready (it may be opened),
    -- unfinished or wait (the story is not read yet).
    function self.state()
        load()
        if not key then return 'nosave' end
        if s and not unfinished() then return 'open',s.tier end
        if broken then return 'broken' end
        if replay then return 'nosave' end
        if answer==nil or not stood(since) then return 'wait' end
        return answer and 'ready' or 'unfinished'
    end
    -- Opens it at tier 1: true, or false and the state that refuses (unwritten: the file was not written).
    function self.open()
        local state=self.state()
        if state~='ready' then return false,state end
        if not put(start(1,count or 0)) then return false,'unwritten' end
        o.log('opened at tier 1 on save '..key)
        return true
    end
    return self
end
return Tier
