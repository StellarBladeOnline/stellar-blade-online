-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua: the Difficulty page (export escalation_page) on the SBO menu's Modes tab. Without a tier:
-- one row that says why. With one: the tier by its name and its place, its clears of 11 (Missions.clears) and a row for
-- each of the 13: its number, its name (the game's quest title where one quest is the mission, else SBO's), Done or
-- Open. Select on an open one says where it can be done. Words: the escalation table of ui/text/, the tiers' names its difficulty list.
local Line=require('core.line')
local Missions=require('story.escalation.missions')
local Page={}
local LABEL=34 -- The menu's label columns.
-- The label and the detail line of each state that only says why.
local WHY={nosave={'no_save','no_save'},broken={'broken','broken_why'}}
-- Where mission i in that state (open or fresh) can be done, for the coop save of index n. Fresh (seen not done at this
-- tier): finish it there. Open: New Game+ there. The missions of Missions.REPLAY (Eidos 7) also in a replay of them
-- (sbo replay eidos7), which the last slot has none of: the replay save is written there. A finale needs a load of the
-- save before the next New Game+, or its tick is lost (docs/story/escalation.md).
local function where(t,i,state,n)
    if i>=Missions.FINALE then return (state=='fresh' and t.end_fresh or t.mission_end):format(n+1) end
    if state=='fresh' then return t.mission_fresh:format(n+1) end
    if i>=Missions.REPLAY.from and i<=Missions.REPLAY.to and n<4 then return t.mission_replay:format(n+1,n) end
    return t.mission_open:format(n+1)
end
-- o: tier (tier.lua's), hidden() true in Online, after sbo off and without raid zones, name(i) the game's title of
-- mission i or nil (then its name in names), slot() the index (from 0) of the coop save the tier is of.
function Page.new(o)
    local self={}
    function self.title(w) if not o.hidden() then return w.escalation.title end end
    function self.rows(w)
        local t,state,n=w.escalation,o.tier.state()
        local why=WHY[state]
        if why then
            return {{id=state,label=t[why[1]],value='',select=function() return false,t[why[2]] end}}
        end
        local marks,missions={},{}
        for i,now in ipairs(o.tier.missions() or {}) do
            local is=now=='done'
            marks[i]=is and '1' or '0'
            missions[i]={id='mission'..i,label=i..'  '..Line.wrap(o.name(i) or t.names[i],LABEL-4)[1],
                value=is and t.is_done or t.is_open,
                select=function() return true,is and t.is_done or where(t,i,now,o.slot()) end}
        end
        local done=Missions.clears(table.concat(marks))
        local function say() return true,n<6 and t.how or t.top end
        return {{id='tier',label=t.tier:format(w.difficulty[n],n),value='',select=say},
            {id='done',label=n==6 and done==Missions.CLEARS and t.top or t.done:format(done),value='',select=say},
            table.unpack(missions)}
    end
    return self
end
return Page
