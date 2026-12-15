-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/missions.lua: the story missions of one difficulty tier. A mission is done at a tier when it was
-- seen not done there first (fresh) and done after that. New Game+ starts each one again, so any order counts. A state
-- s is {tier, cycle, fresh, done}: cycle the New Game+ count the fresh marks are of, the last two one digit a mission:
-- 1 to 13 are the main quests, 14 the story's end (native/src/story/escalation/missions.h). Pure.
-- A replay save holds only the mission REPLAY (Quest_Epic_02, Eidos 7), without the ones before it.
local Missions={COUNT=14,REPLAY=2}
Missions.NONE=('0'):rep(Missions.COUNT)
local ALL=('1'):rep(Missions.COUNT)
local function mark(list,i) return list:sub(1,i-1)..'1'..list:sub(i+1) end

-- One read of the missions (0 not held, 1 not done, 2 done; nil: not read): the state after it, nil when nothing
-- changes, then whether all are done. Without the story's first quest the read counts for nothing: the game clears the
-- quests while a save loads. only: a replay save, where the mission of that number alone counts, in place of the first
-- too.
function Missions.step(s,reads,only)
    local fresh,done=s.fresh,s.done
    local first=only or 1
    if reads and reads:sub(first,first)~='0' then
        for i=first,only or Missions.COUNT do
            local seen=fresh:sub(i,i)=='1'
            if reads:sub(i,i)~='2' then
                if not seen then fresh=mark(fresh,i) end
            elseif seen and done:sub(i,i)=='0' then
                done=mark(done,i)
            end
        end
    end
    local changed=fresh~=s.fresh or done~=s.done
    return changed and {tier=s.tier,cycle=s.cycle,fresh=fresh,done=done} or nil,done==ALL
end
-- The state with every fresh mark dropped but those of the missions done, for the New Game+ count cycle.
function Missions.forget(s,cycle) return {tier=s.tier,cycle=cycle,fresh=s.done,done=s.done} end
-- The state without the fresh mark of mission i, unless it is done.
function Missions.unseen(s,i)
    return {tier=s.tier,cycle=s.cycle,fresh=s.fresh:sub(1,i-1)..s.done:sub(i,i)..s.fresh:sub(i+1),done=s.done}
end
function Missions.count(s) return select(2,s.done:gsub('1','')) end
-- Each mission as open (not seen not done yet at this tier), fresh or done.
function Missions.list(s)
    local out={}
    for i=1,Missions.COUNT do
        out[i]=s.done:sub(i,i)=='1' and 'done' or s.fresh:sub(i,i)=='1' and 'fresh' or 'open'
    end
    return out
end
return Missions
