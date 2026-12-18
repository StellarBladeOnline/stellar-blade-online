-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo outlands (a staff test tool left out of the usage line, needing the zSBO_Outlands test pak and the Online save):
-- sbo outlands <point> warps EVE to one of data.lua's test points (camp alone), sbo outlands status says its status
-- line, sbo outlands water says SB's water height at EVE's place, sbo outlands clouds on|off turns the volumetric
-- clouds on or off for their frame-time check and sbo outlands recover [on|death|off] sets the mode of its recovery
-- after a fall or a death (world/maps/outlands/outlands.lua, o.outlands; nil without the Steam link).
-- In Online every word but status is a developer test word (main/lock.lua's Lock.DEV): it runs once the SBO server
-- logged it for staff with the dev power. world/maps/outlands/wiring.lua builds it with new(o) at each Lua load and
-- main/loader.lua merges it into the command table.
local D=require('world.maps.outlands.data')
local Commands={}
local USE='Use: sbo outlands ['..table.concat(D.ORDER,'|')..'|status|water|clouds on|off|recover [on|death|off]]'
local MODE={on=true,death=true,off=true}
local SWITCH={on=true,off=true}
function Commands.new(o)
    local self={}
    function self.outlands(sub,extra,more)
        if more~=nil or extra~=nil and not (sub=='recover' and MODE[extra] or sub=='clouds' and SWITCH[extra]) then
            return false,USE
        end
        if sub=='clouds' and not extra then return false,USE end
        local word=sub=='status' or sub=='water' or sub=='recover' or sub=='clouds'
        if sub~=nil and not word and not D.POINTS[sub] then return false,USE end
        if not o.outlands then return false,'sbo outlands needs the Steam link and the native part' end
        if sub=='status' then return o.outlands.status() end
        if sub=='water' then return o.outlands.water() end
        if sub=='clouds' then return o.outlands.clouds(extra) end
        if sub=='recover' then return o.outlands.recover(extra) end
        return o.outlands.enter(sub or 'camp')
    end
    return self
end
return Commands
