-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/commands.lua: sbo adam probe logs SB's own Adam actors on this map (probe.lua), for the research of his
-- body. story/adam/wiring.lua builds it with new(o) at each Lua load and main/loader.lua merges it into the command
-- table. o: probe() runs probe.lua and returns the number of actors it logged.
local Commands={USE='sbo adam probe'}
function Commands.new(o)
    local self={}
    function self.adam(sub)
        if sub~='probe' then return false,Commands.USE end
        local n=o.probe()
        return true,'adam probe: '..n..' actor(s) logged'
    end
    return self
end
return Commands
