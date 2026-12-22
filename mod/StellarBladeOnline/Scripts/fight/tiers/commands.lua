-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/commands.lua: sbo tiers [status|on|off|pay|force <1-6|boss>|remix [on|off]|trait [<name> <on|off>]|
-- bosshp [on|off]]. status: the flow's line. on and off: the setting of this coop save. pay: the open kills now.
-- force: the next eligible spawn gets that tier (a test word). remix: the enemy remixes' line, or their switch for
-- this game launch. trait: the tier traits' switches (traits.lua), for this game launch. bosshp: the story bosses'
-- MaxHP raise from Dusk on (tiers.lua's boss_hp), for this game launch.
-- o: tiers (fight/tiers/tiers.lua's), traits (optional: traits.lua's).
local Commands={}
local USE='Use: sbo tiers [status|on|off|pay|force <1-6|boss>|remix [on|off]|trait [<name> <on|off>]|bosshp [on|off]]'
function Commands.new(o)
    local self={}
    function self.tiers(sub,extra,more)
        if sub=='trait' and o.traits then
            if extra==nil and more==nil then return true,o.traits.state() end
            if more~='on' and more~='off' then return false,USE end
            local ok,why=o.traits.set(extra,more=='on')
            if not ok then return false,why end
            return true,o.traits.state()
        end
        if more~=nil then return false,USE end
        if sub=='remix' then
            if extra==nil then return o.tiers.remix() end
            if extra~='on' and extra~='off' then return false,USE end
            return o.tiers.remix(extra=='on')
        end
        if sub=='bosshp' then
            if extra~=nil and extra~='on' and extra~='off' then return false,USE end
            local on,guest=o.tiers.boss_hp(extra and extra=='on')
            local word='world tiers: boss HP raise '..(on and 'on' or 'off')
            if guest then return true,word..' here. The host of the Coop session decides' end
            return true,word..' (from Dusk on, for this game launch)'
        end
        if sub=='force' then
            if extra==nil then return false,USE end
            return o.tiers.force(extra)
        end
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' then return true,o.tiers.line() end
        if sub=='on' or sub=='off' then
            local ok,why=o.tiers.set(sub=='on')
            if not ok then return false,why end
            return true,'world tiers: '..sub..' for this save'
        end
        if sub=='pay' then
            local paid,why=o.tiers.pay()
            if not paid then return false,why end
            return true,'world tiers: '..paid..' Beta Seeds paid'..(why and ' ('..tostring(why)..')' or '')
        end
        return false,USE
    end
    return self
end
return Commands
