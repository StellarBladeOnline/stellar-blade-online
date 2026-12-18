-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo notices: alone or with status, the status line of Announcements and notices. online/notices/wiring.lua builds it
-- with new(o) at each Lua load and main/loader.lua merges it into the command table. o: state() online/notices/
-- notices.lua's {signed, live, done, notices, new}.
local Commands={}
local USE='Use: sbo notices [status]'
function Commands.new(o)
    local self={}
    function self.notices(sub,extra)
        if extra~=nil or (sub~=nil and sub~='status') then return false,USE end
        local s=o.state()
        return true,string.format('notices: %d live announcements, %d shown; %d notices, %d new; %s',s.live,s.done,
            s.notices,s.new,s.signed and 'signed in' or 'not signed in')
    end
    return self
end
return Commands
