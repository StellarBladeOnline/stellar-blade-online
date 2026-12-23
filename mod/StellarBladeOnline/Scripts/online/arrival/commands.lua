-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo arrival: alone or with status, the mark of the played character (online/arrival/mark.lua). shot <n> plays
-- one shot of the movie (movie/shots.lua) and holds its last point. shot off gives the view back to EVE.
local Shots=require('online.arrival.movie.shots')
local Commands={}
local USE='Use: sbo arrival [status|shot <1-13>|shot off]'
local SAYS={movie='never started, the movie is due',again='started once, the movie is due again',
    place='started twice, EVE is put at her landing',seen='over'}
-- o: mark (mark.lua's), id() the played character's id or nil, shot(points) true or nil and why, off().
function Commands.new(o)
    local self={}
    local function shot(n)
        if n=='off' then
            o.off()
            return true,"arrival: EVE's camera is back"
        end
        n=math.tointeger(tonumber(n))
        if Shots.LEFT_OUT[n or 0] then return false,'shot '..n..' is left out: '..Shots.LEFT_OUT[n] end
        local points=Shots.LIST[n or 0]
        if not points then return false,USE end
        local ok,why=o.shot(points)
        if not ok then return false,why end
        return true,string.format('arrival: shot %d, %g s, then held until sbo arrival shot off',n,points[#points].t)
    end
    function self.arrival(sub,n,extra)
        if sub=='shot' and n and extra==nil then return shot(n) end
        if n~=nil or (sub~=nil and sub~='status') then return false,USE end
        local at,why=o.mark.state()
        return true,'arrival: character '..(o.id() or 'none')..', mark '
            ..(at and at..' ('..SAYS[at]..')' or 'none ('..why..')')
    end
    return self
end
return Commands
