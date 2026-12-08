-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo presence: alone or with status, what the player's Steam and Discord friends are shown now
-- (online/presence/presence.lua's line()). online/presence/wiring.lua builds it with new(o) at each Lua load and
-- main/loader.lua merges it into the command table. o: {presence=M.presence, nil without the link}.
local Commands={}
local USE='Use: sbo presence [status]'
function Commands.new(o)
    local self={}
    function self.presence(sub,extra)
        if extra~=nil or (sub~=nil and sub~='status') then return false,USE end
        if not o.presence then return true,'presence: off (no Steam link)' end
        return true,o.presence.line()
    end
    return self
end
return Commands
