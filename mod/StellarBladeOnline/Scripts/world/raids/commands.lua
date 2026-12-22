-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/commands.lua: sbo raid [status|list|go <tier>|leave|spot|zones|grades|try <boss> <tier>|try off
-- |gap <0|1|2|auto>]. status: the flow's state and the native status words, then each tier's state. list: one line per
-- SP raid. go <tier>: as the page's row, with no confirm. leave: as the page's Leave the raid. spot: EVE's map and
-- place now, for filling spots.lua and zones/list.lua. zones: one line per open-world raid zone (zones/flow.lua's
-- status). grades: this save's grade points (grades.lua's status). try <boss> <tier> and try off: zones/flow.lua's
-- test spawn of any raid zone boss beside EVE. gap: that file's test of the gap rule's rows on EVE.
local Clock=require('world.raids.clock')
local Spots=require('world.raids.spots')
local Commands={}
local USE='Use: sbo raid [status|list|go <tier>|leave|spot|zones|grades|try <boss> <tier>|try off|gap <0|1|2|auto>]'
-- o: status() (the flow's status text), list and keys (online.modes.sp's sp_raid), go(tier) and leave() (the flow's:
-- ok and why), me (core/where.lua's), unix() the unix time, zones() the zones' status text, try(boss, tier)
-- and gap(word) zones/flow.lua's, grades() the wallet's line, spots (tests only; default Spots.LIST).
function Commands.new(o)
    local self={}
    local function list()
        local raids,why=o.list()
        if not raids then return nil,why end
        local lines,out=o.keys('raid'),{}
        for _,r in ipairs(raids) do
            local spot=Spots.of(r.tier,o.spots)
            local state,back=Clock.state(r,Spots.how(spot),lines,o.unix())
            if state=='down' then state=string.format('back in %d:%02d',back//60,back%60) end
            out[#out+1]=string.format('tier %d %s %s: %s',r.tier,r.name,spot and spot.world or '-',state)
        end
        return table.concat(out,'\n')
    end
    function self.raid(sub,extra,more)
        if more~=nil and sub~='try' then return false,USE end
        if sub=='try' then
            if extra==nil then return false,USE end
            return o.try(extra,more)
        end
        if sub=='go' then
            local n=math.tointeger(tonumber(extra))
            if not n then return false,USE end
            return o.go(n)
        end
        if sub=='gap' then
            if extra~='0' and extra~='1' and extra~='2' and extra~='auto' then return false,USE end
            return o.gap(extra)
        end
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' then
            local text,why=list()
            return true,o.status()..'\n'..(text or why)
        end
        if sub=='list' then
            local text,why=list()
            if not text then return false,why end
            return true,text
        end
        if sub=='leave' then return o.leave() end
        if sub=='zones' then return true,o.zones() end
        if sub=='grades' then return true,o.grades() end
        if sub=='spot' then
            local m=o.me()
            if not m then return false,'EVE is not read yet: try again in a moment' end
            return true,string.format('raid spot: %s at=%.0f %.0f %.0f',m.map,m.at.X,m.at.Y,m.at.Z)
        end
        return false,USE
    end
    return self
end
return Commands
