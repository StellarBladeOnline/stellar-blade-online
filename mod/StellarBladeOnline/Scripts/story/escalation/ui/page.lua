-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua: the Escalation page (export escalation_page) on the SBO menu's Modes tab. Closed: one
-- row, why it cannot be opened yet or Open Escalation (a second Select within CONFIRM s opens it). Opened: the tier, how
-- many missions are done there and a row for each of the 14: its number, the game's name of it (without one the area it
-- plays in), Done or Open. Select on an open one says where it can be done. Words: the escalation table of ui/text/.
local Line=require('core.line')
local Missions=require('story.escalation.missions')
local Page={}
local CONFIRM,LABEL=3,34 -- LABEL: the menu's label columns.
-- The label and the detail line of each state that only says why.
local WHY={nosave={'no_save','no_save'},wait={'wait','wait'},unfinished={'unfinished','unfinished_why'},
    broken={'broken','broken_why'}}
-- Where mission i can be done, for the coop save of index n: New Game+ there. Mission REPLAY also in a replay of it
-- (sbo replay eidos7), which the last slot has none of: the replay save is written there. The end needs a load of the
-- save before the next New Game+, or its tick is lost (docs/story/escalation.md).
local function where(t,i,n)
    if i==Missions.COUNT then return t.mission_end:format(n+1) end
    if i==Missions.REPLAY and n<4 then return t.mission_replay:format(n+1,n) end
    return t.mission_open:format(n+1)
end
-- o: tier (tier.lua's), hidden() true in Online, after sbo off and without raid zones, clock() in seconds, name(i) the
-- game's name of mission i or nil, slot() the index (from 0) of the coop save the tier is of.
function Page.new(o)
    local self={}
    local asked=-math.huge
    function self.title(w) if not o.hidden() then return w.escalation.title end end
    function self.rows(w)
        local t,state,n=w.escalation,o.tier.state()
        local why=WHY[state]
        if why then
            return {{id=state,label=t[why[1]],value='',select=function() return false,t[why[2]] end}}
        end
        if state=='ready' then
            return {{id='open',label=t.open,value='',select=function()
                local now=o.clock()
                if now-asked>CONFIRM then asked=now return true,t.confirm end
                asked=-math.huge
                local ok,no=o.tier.open()
                if ok then return true,t.opened end
                return false,WHY[no] and t[WHY[no][2]] or t.unwritten
            end}}
        end
        local done,missions=0,{}
        for i,now in ipairs(o.tier.missions() or {}) do
            local is=now=='done'
            if is then done=done+1 end
            missions[i]={id='mission'..i,label=i..'  '..Line.wrap(o.name(i) or t.areas[i],LABEL-4)[1],
                value=is and t.is_done or t.is_open,
                select=function() return true,is and t.is_done or where(t,i,o.slot()) end}
        end
        local function say() return true,n<6 and t.how or t.top end
        return {{id='tier',label=t.tier:format(n),value='',select=say},
            {id='done',label=n==6 and done==14 and t.top or t.done:format(done),value='',select=say},
            table.unpack(missions)}
    end
    return self
end
return Page
