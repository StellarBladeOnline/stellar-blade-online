-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo difficulty: alone or with status, the difficulty tier, its 15 missions and the raw reads. No word sets a tier.
local Commands={}
local USE='Use: sbo difficulty [status]'
local WHY={nosave='no tier: no coop save is loaded',broken='no tier: the file of this save cannot be read'}
local NAMES=require('ui.text').en.difficulty -- The console's words are English.
-- o: tier (tier.lua's), reads() the raw reads as text.
function Commands.new(o)
    local self={}
    function self.difficulty(sub,extra)
        if extra~=nil or sub~=nil and sub~='status' then return false,USE end
        local state,n=o.tier.state()
        local text=WHY[state]
        if n then
            local missions={}
            for i,now in ipairs(o.tier.missions() or {}) do missions[i]=i..' '..now end
            text=NAMES[n]..', tier '..n..' of 6, missions '..table.concat(missions,', ')
        end
        return true,'difficulty: '..text..' ('..o.reads()..')'
    end
    return self
end
return Commands
