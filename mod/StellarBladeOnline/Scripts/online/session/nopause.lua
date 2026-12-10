-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Whether no_pause may act on this PC: main/pass.lua asks the native part (online/session/nopause.h) nopause on only
-- while this holds and the setting is on. In a Coop session (hosting or joined, a match lobby too) it holds while at
-- least one member past the handshake stands on our map, as her ghost's map says. A member whose map is not known yet
-- counts as elsewhere. While our own map is not read (a load, a pawn that is not EVE) the last one read counts. In
-- Online it always holds: the rule stays as it was. Outside a session it holds too. The native part acts only while a
-- peer is linked. The solo areas stay the native part's (nopause.h's solo_area).
local Nopause={}
-- o: online() (Online), mode() (link.mode(): 'none', 'host', 'guest', or nil before Steam is ready), members()
-- (link.members()), her_map(slot) (the map of that ghost slot's member, or nil), my_map() (our EVE's map, or nil).
function Nopause.shared(o)
    local mine=nil
    return function()
        if o.online() then return true end
        local mode=o.mode()
        if mode==nil or mode=='none' then return true end
        mine=o.my_map() or mine
        if mine==nil then return false end
        for _,m in ipairs(o.members()) do
            if m.linked and o.her_map(m.slot)==mine then return true end
        end
        return false
    end
end
return Nopause
