-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.density's own; fight/scaling/group.lua is its copy.
-- How many players share the host's memory mission: her and each member of her session past the handshake who does not
-- stand in a solo area (SBO Xion's zone type is one). A member counts from her first vitals on. While her vitals stop
-- for a moment, her last zone counts. Until both games run the shared fight (the fight= line's fight=on and her=on) the
-- host counts alone: her enemies are her own then, so nobody helps with his.
local Group={TOP=4}
-- solo(type): core/link.lua's Link.solo. Returns count(link): 1 to TOP.
function Group.new(solo)
    local zones={} -- The zone type of each member's last vitals, by SteamID.
    return function(link)
        local n,now=1,{}
        for _,m in ipairs(link.members() or {}) do
            if m.linked and not m.lost then
                local v=link.vitals(m.id)
                now[m.id]=v and v.zone or zones[m.id]
                if now[m.id] and not solo(now[m.id]) then n=n+1 end
            end
        end
        zones=now
        local fight=link.fight() or ''
        if not (fight:find('^fight=on mode=on ') and fight:find(' her=on',1,true)) then return 1 end
        return math.min(n,Group.TOP)
    end
end
return Group
