-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua: the Escalation page (export escalation_page) on the SBO menu's Modes tab. Closed: one
-- row, why it cannot be opened yet or Open Escalation (a second Select within CONFIRM s opens it). Opened: the tier and
-- the missions done there. Words: the escalation table of ui/text/.
local Page={}
local CONFIRM=3
-- The label and the detail line of each state that only says why.
local WHY={nosave={'no_save','no_save'},wait={'wait','wait'},unfinished={'unfinished','unfinished_why'},
    broken={'broken','broken_why'}}
-- o: tier (tier.lua's), hidden() true in Online, after sbo off and without raid zones, clock() in seconds.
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
        local done=0
        for _,now in ipairs(o.tier.missions() or {}) do if now=='done' then done=done+1 end end
        local function say() return true,n<6 and t.how or t.top end
        return {{id='tier',label=t.tier:format(n),value='',select=say},
            {id='done',label=n==6 and done==14 and t.top or t.done:format(done),value='',select=say}}
    end
    return self
end
return Page
