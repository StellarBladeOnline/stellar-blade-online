-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo arrival: alone or with status, the mark of the played character (online/arrival/mark.lua).
local Commands={}
local USE='Use: sbo arrival [status]'
local SAYS={movie='never started, the movie is due',again='started once, the movie is due again',
    place='started twice, EVE is put at her landing',seen='over'}
-- o: mark (mark.lua's), id() the played character's id or nil.
function Commands.new(o)
    local self={}
    function self.arrival(sub,extra)
        if extra~=nil or (sub~=nil and sub~='status') then return false,USE end
        local at,why=o.mark.state()
        return true,'arrival: character '..(o.id() or 'none')..', mark '
            ..(at and at..' ('..SAYS[at]..')' or 'none ('..why..')')
    end
    return self
end
return Commands
