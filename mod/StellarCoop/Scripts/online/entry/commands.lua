-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- coop entry: the online entry's state line (online/entry/entry.lua's state: its hooks, the title visit and what
-- reached the Online entry). o.entry is nil without the Steam link. online/entry/wiring.lua builds it with new(o) at
-- each Lua load and main/loader.lua merges it into the command table.
local Commands={}
function Commands.new(o)
    local self={}
    function self.entry(extra)
        if extra~=nil then return false,'Use: coop entry' end
        if not o.entry then return false,'coop entry needs the Steam link and the native part' end
        return true,o.entry.state()
    end
    return self
end
return Commands
