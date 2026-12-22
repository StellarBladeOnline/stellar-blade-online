-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo tour: alone or with status, the chain's and Lily's lines; here puts Lily where EVE stands until the mod reloads
-- and answers the line that keeps her there (online/tour/lily.lua's Lily.AT).
local Commands={}
local USE='Use: sbo tour [status|here|gesture <name>]'
-- o: chain, lily (the two parts), place() EVE's place in SBO Xion, or nil, gesture(name) (voice/gestures.lua's show).
function Commands.new(o)
    local self={}
    function self.tour(sub,extra)
        if sub=='gesture' and extra then
            local ok,why=o.gesture(extra)
            return ok,why or 'gesture '..extra
        end
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' then return true,o.chain.status()..'; '..o.lily.status() end
        if sub~='here' then return false,USE end
        local at=o.place()
        if not at then return false,'EVE is not in SBO Xion' end
        return true,o.lily.here(at)
    end
    return self
end
return Commands
