-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Night Operation's console commands: sbo no (the T6 probe), sbo nightop, sbo challenge and sbo recruiter, all on a
-- co-op save only but sbo nightop stop and sbo challenge stop. online/modes/nightop/wiring.lua builds them with
-- new(o) at each Lua load and main/loader.lua merges them into the command table. o: coop_slot, nightop
-- (online/modes/nightop/probe.lua's), night (online/modes/nightop/run.lua's), race (its armed(),
-- online/modes/race/run.lua's read at each call: no run starts while a Doro race is armed), recruiter, and roxanne
-- (online/modes/nightop/roxanne.lua's: sbo nightop stop drops her booking).
local NightOp={}
function NightOp.new(o)
    local coop_slot,nightop,night,race,recruiter=o.coop_slot,o.nightop,o.night,o.race,o.recruiter
    local self={}
    function self.no(sub,extra)
        local ok,why=coop_slot('sbo no')
        if not ok then return false,why end
        return nightop.run(sub,extra)
    end
    function self.nightop(sub,a,b,c)
        if sub=='stop' and a==nil and o.roxanne then
            local level=o.roxanne.cancel()
            if level then
                local ok,said=night.command(sub)
                local dropped='the '..level..' run booked at Roxanne is dropped'
                return true,ok and said..'; '..dropped or dropped
            end
        end
        if sub=='start' and race.armed() then return false,'a Doro race is armed: sbo race quit leaves it' end
        if sub~='stop' then
            local ok,why=coop_slot('sbo nightop')
            if not ok then return false,why end
        end
        return night.command(sub,a,b,c)
    end
    function self.challenge(sub,extra)
        if sub~='stop' then
            if sub~=nil and race.armed() then return false,'a Doro race is armed: sbo race quit leaves it' end
            local ok,why=coop_slot('sbo challenge')
            if not ok then return false,why end
        end
        return night.challenge(sub,extra)
    end
    function self.recruiter(sub,extra)
        local ok,why=coop_slot('sbo recruiter')
        if not ok then return false,why end
        return recruiter.run(sub,extra)
    end
    return self
end
return NightOp
