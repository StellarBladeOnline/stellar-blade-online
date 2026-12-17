-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo areas: alone or with status, the open areas and whether the rule applies (world/areas/rule.lua).
-- world/areas/wiring.lua builds it with new(o) at each Lua load. o: list() (the open areas' ids), online().
local Commands={}
local USE='Use: sbo areas [status]'
function Commands.new(o)
    local self={}
    function self.areas(sub,extra)
        if extra~=nil or (sub~=nil and sub~='status') then return false,USE end
        local rule=o.online() and 'Online save, the rule applies' or 'not the Online save, every area is open'
        return true,'Areas open: '..table.concat(o.list(),', ')..' ('..rule..')'
    end
    return self
end
return Commands
