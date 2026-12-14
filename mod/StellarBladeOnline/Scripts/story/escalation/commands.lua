-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo escalation: alone or with status, the state, the tier, its 14 missions and the raw reads; open opens it, with no
-- confirm. No word sets a tier.
local Commands={}
local USE='Use: sbo escalation [status|open]'
local WHY={nosave='closed: no coop save is loaded',wait='closed: the story is not read yet, try again in a moment',
    unfinished='closed: the story is not finished on this save',ready='closed: sbo escalation open opens it',
    broken='closed: the file of this save cannot be read',unwritten='not opened: the file could not be written'}
-- o: tier (tier.lua's), reads() the raw reads as text.
function Commands.new(o)
    local self={}
    function self.escalation(sub,extra)
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' then
            local state,n=o.tier.state()
            local text=WHY[state]
            if n then
                local missions={}
                for i,now in ipairs(o.tier.missions() or {}) do missions[i]=i..' '..now end
                text='open, tier '..n..' of 6, missions '..table.concat(missions,', ')
            end
            return true,'escalation: '..text..' ('..o.reads()..')'
        end
        if sub~='open' then return false,USE end
        local ok,why=o.tier.open()
        if ok then return true,'escalation: opened at tier 1' end
        return false,'escalation: '..(WHY[why] or 'it is open already')
    end
    return self
end
return Commands
