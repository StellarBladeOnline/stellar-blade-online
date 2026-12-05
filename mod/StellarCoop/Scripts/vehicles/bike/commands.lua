-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- coop bike: EVE on the bike or off it, as bike_key does; coop bike status: the preload, the part, the ride, the riding
-- values and where her bike is parked; coop bike tune [<name> <value>]: those values, or one changed for the next rides
-- of this Lua load (vehicles/bike/model.lua's names and bounds). On any save. In a Coop session only its host changes
-- a value (her decision of 2026-12-05); in Online main/lock.lua refuses tune. vehicles/bike/wiring.lua builds it with
-- new(o) at each Lua load and main/loader.lua merges it into the command table. o: its bike (vehicles/bike/ride.lua's),
-- guest() -> true on the guest of a Coop session.
local Bike={}
local USE='Use: coop bike [status | tune [<name> <value>]]'
function Bike.new(o)
    local self={}
    function self.bike(sub,a,b,extra)
        if sub==nil then return o.bike.toggle('coop bike') end
        if sub=='status' and a==nil then return true,o.bike.status() end
        if sub=='tune' and (a==nil)==(b==nil) and extra==nil then
            if a~=nil and o.guest and o.guest() then
                return false,'coop bike tune changes a riding value on the host of the Coop session only'
            end
            return o.bike.tune(a,b)
        end
        return false,USE
    end
    return self
end
return Bike
