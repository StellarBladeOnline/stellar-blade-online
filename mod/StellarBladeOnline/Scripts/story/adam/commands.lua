-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/commands.lua: sbo adam probe logs SB's own Adam actors on this map (probe.lua), for the research of his
-- body; sbo adam here stands his body at EVE's place, sbo adam pod the memory pod (body/stand.lua's here and pod_here);
-- sbo adam gesture plays one of body/gestures.lua's CLIPS on him.
-- story/adam/wiring.lua builds it with
-- new(o) at each Lua load and main/loader.lua merges it into the command table. o: probe() runs probe.lua and returns
-- the number of actors it logged, here() the Spot.AT line or nil and why, pod() the pod's numbers or nil and why,
-- gesture(name) true, or false and why.
local Commands={USE='sbo adam probe|here|pod|gesture <name>'}
function Commands.new(o)
    local self={}
    function self.adam(sub,name)
        if sub=='gesture' and name then -- body/gestures.lua's CLIPS.
            local ok,why=o.gesture(name)
            return ok,why or 'adam gesture '..name
        end
        if sub=='here' or sub=='pod' then
            local line,why=o[sub]()
            if not line then return false,why end
            return true,'adam '..sub..': '..line
        end
        if sub~='probe' then return false,Commands.USE end
        local n=o.probe()
        return true,'adam probe: '..n..' actor(s) logged'
    end
    return self
end
return Commands
