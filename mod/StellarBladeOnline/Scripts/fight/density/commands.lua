-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo density [on|off|status]: Enemy density's switch and its status line (density=<on|off|held> why=<word> ...).
-- fight/density/wiring.lua builds it with new(o) at each Lua load and main/loader.lua merges it into the command
-- table. o: density (fight/density/density.lua's). A Lua load starts it on.
local Commands={}
local USE='Use: sbo density [on|off|status]'
function Commands.new(o)
    local self={}
    function self.density(sub,extra)
        if extra~=nil or (sub~=nil and sub~='on' and sub~='off' and sub~='status') then return false,USE end
        if sub=='on' or sub=='off' then o.density.set(sub=='on') end
        return true,o.density.line()
    end
    return self
end
return Commands
