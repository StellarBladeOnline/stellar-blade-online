-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua: the Escalation page (export escalation_page) on the SBO menu's Modes tab. Closed: one
-- row, why it cannot be opened yet or Open Escalation (a second Select within CONFIRM s opens it). Opened: the tier and
-- the next step. Words: the escalation table of ui/text/.
local Page={}
local CONFIRM=3
-- The label and the detail line of each state that only says why.
local WHY={nosave={'no_save','no_save'},wait={'wait','wait'},unfinished={'unfinished','unfinished_why'},
    broken={'broken','broken_why'}}
-- o: tier (tier.lua's), hidden(words) true in Online, after sbo off and without raid bosses, clock() in seconds.
function Page.new(o)
    local self={}
    local asked=-math.huge
    function self.title(w) if not o.hidden(w) then return w.escalation.title end end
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
        -- The only tier 6 bosses stand at the god spots (world/raids/zones/list.lua).
        local step,how=t.next:format(n+1),t.how
        if n>=6 then step=t.top elseif n==5 then step,how=t.next_god,t.how_god end
        local function say() return true,how end
        return {{id='tier',label=t.tier:format(n),value='',select=say},{id='next',label=step,value='',select=say}}
    end
    return self
end
return Page
