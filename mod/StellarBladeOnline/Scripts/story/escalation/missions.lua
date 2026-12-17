-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/missions.lua: the story missions of one difficulty tier. A mission is done at a tier when it was
-- seen not done there first (fresh) and done after that. New Game+ starts each one again, so any order counts. A state
-- s is {tier, cycle, fresh, done}: cycle the New Game+ count the fresh marks are of, the last two one digit a mission
-- (native/src/story/escalation/missions.h): 1 Eidos 7 to Abaddon, 2 Eidos 7 to the Corrupter, 3 Eidos 7 to Gigas
-- (Quest_Epic_02), 4 Altess Levoire, 5 Matrix 11, 6 Abyss Levoire, 7 Secret Garden, 8 Spire 4 to the second Belial
-- fight, 9 Spire 4 to the end (Quest_Epic_10), 10 Last Fragment, 11 to 13 the finales (FINALE on). Pure.
-- A tier is cleared with missions 1 to 10 and one finale done there: CLEARS (11) clears. One ending is enough.
-- A replay save of Eidos 7 holds only missions REPLAY.from to REPLAY.to, without the ones before or after them. It
-- starts at Quest_Epic_02, whose place REPLAY.gate is.
local Missions={COUNT=13,FINALE=11,CLEARS=11,REPLAY={from=1,to=3,gate=3}}
Missions.NONE=('0'):rep(Missions.COUNT)
local ALL=('1'):rep(Missions.COUNT)
-- The clears in done (13 of 0 and 1): missions 1 to 10 done, plus 1 once any finale is.
function Missions.clears(done)
    local n=select(2,done:sub(1,Missions.FINALE-1):gsub('1',''))
    return done:find('1',Missions.FINALE,true) and n+1 or n
end
local function mark(list,i) return list:sub(1,i-1)..'1'..list:sub(i+1) end
-- The place in a file of 14 (v2, story/escalation/tier.lua) each mission takes its marks from: there 1 to 13 were
-- Quest_Epic_01 to 13 and 14 the story's end. Quest_Epic_02 (2) gives missions 1 to 3, Quest_Epic_10 (10) 8 and 9, the
-- end all three finales. Mission 7 (Secret Garden) was no mission: 0. The talks, Burning Xion and Quest_Epic_13 go.
Missions.OLD={2,2,2,4,6,8,0,10,10,12,14,14,14}
-- The same for the fresh marks. A quest seen not done says nothing of a kill inside it, which may be behind already:
-- Abaddon (1) takes Quest_Epic_01's mark, the story's first quest. The Corrupter (2) and the second Belial fight (8)
-- take none. A mission done keeps its fresh mark.
Missions.OLD_FRESH={1,0,2,4,6,8,0,0,10,12,14,14,14}
-- The fresh and done marks of a v2 file (14 each) as two of COUNT.
function Missions.migrate(fresh,done)
    local f,d={},{}
    for i,from in ipairs(Missions.OLD) do
        d[i]=from>0 and done:sub(from,from) or '0'
        local at=Missions.OLD_FRESH[i]
        f[i]=(d[i]=='1' or at>0 and fresh:sub(at,at)=='1') and '1' or '0'
    end
    return table.concat(f),table.concat(d)
end

-- One read of the missions (0 not held, 1 not done, 2 done; nil: not read): the state after it, nil when nothing
-- changes, then whether the tier is cleared (CLEARS). Without the story's first quest (place 1 not held) the read counts for nothing:
-- the game clears the quests while a save loads. only: a replay save (REPLAY), where its missions alone count once its gate is held.
function Missions.step(s,reads,only)
    local fresh,done=s.fresh,s.done
    local gate,from,to=1,1,Missions.COUNT
    if only then gate,from,to=only.gate,only.from,only.to end
    if reads and reads:sub(gate,gate)~='0' then
        for i=from,to do
            local seen=fresh:sub(i,i)=='1'
            if reads:sub(i,i)~='2' then
                if not seen then fresh=mark(fresh,i) end
            elseif seen and done:sub(i,i)=='0' then
                done=mark(done,i)
            end
        end
    end
    local changed=fresh~=s.fresh or done~=s.done
    return changed and {tier=s.tier,cycle=s.cycle,fresh=fresh,done=done} or nil,Missions.clears(done)==Missions.CLEARS
end
-- The state with every fresh mark dropped but those of the missions done, for the New Game+ count cycle.
function Missions.forget(s,cycle) return {tier=s.tier,cycle=cycle,fresh=s.done,done=s.done} end
-- The state without the fresh marks of the missions only.from to only.to (REPLAY). Those of the missions done stay.
function Missions.unseen(s,only)
    local a,b=only.from,only.to
    return {tier=s.tier,cycle=s.cycle,fresh=s.fresh:sub(1,a-1)..s.done:sub(a,b)..s.fresh:sub(b+1),done=s.done}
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
-- The done marks of each tier 1 to top, 13 of 0 and 1 each. shortcut: the v3 file keeps only the current tier's marks,
-- so a tier below it reads all 13 done (a rise needed it cleared). Keep real marks per tier once the ledger moves to the
-- Online save (ESC-4).
function Missions.marks(s,top)
    local out={}
    for t=1,top do out[t]=t<s.tier and ALL or t==s.tier and s.done or Missions.NONE end
    return out
end
-- Whether mission i was done at any tier of marks (Missions.marks).
function Missions.ever(marks,i)
    for _,done in ipairs(marks) do if done:sub(i,i)=='1' then return true end end
    return false
end
-- Whether mission i is open: mission 1 always, any other once the one before it was done at any tier, the finales once
-- mission 10 was. One done once stays open. A new tier locks nothing. Second when it is not: 'previous'.
function Missions.open(marks,i)
    local before=i>=Missions.FINALE and Missions.FINALE-1 or i-1
    if i==1 or Missions.ever(marks,i) or Missions.ever(marks,before) then return true end
    return false,'previous'
end
return Missions
