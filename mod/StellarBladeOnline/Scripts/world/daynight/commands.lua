-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo daynight (a test tool, left out of the usage line): alone or status, the cycle's state, hour, sun and map; on
-- and off, the clock or Stellar Blade's own light until another word or a Lua reload; hour <h>, the hour pinned (0 to
-- under 24, decimals allowed); light <n>, the intensity the drone's floodlight adds. Never written to
-- sbo-settings.txt. world/daynight/wiring.lua builds it with new(o) at
-- each Lua load and main/loader.lua merges it into the command table. o: daynight (world/daynight/daynight.lua's).
local Daynight={}
local USE='Use: sbo daynight [on | off | status | hour <h> | light <n>]'
function Daynight.new(o)
    local self={}
    function self.daynight(sub,a,extra)
        if extra~=nil then return false,USE end
        if (sub==nil or sub=='status') and a==nil then return true,o.daynight.status() end
        if (sub=='on' or sub=='off') and a==nil then return o.daynight.command(sub) end
        if (sub=='hour' or sub=='light') and a~=nil then return o.daynight.command(sub,a) end
        return false,USE
    end
    return self
end
return Daynight
