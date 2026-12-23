-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo arrival: alone or with status, the mark of the played character (online/arrival/mark.lua). shot <n> plays
-- one cut of the movie (movie/shots.lua) and holds its last picture. shot off gives the view back to EVE. screen plays
-- the title's cut with the movie's screen: the game's name at SPLASH s, the skip hint, the input held, its end after
-- LAST s. pods lets the arrival pods fall (pods/pods.lua), without a camera: hold the last shot over the road to see
-- them. pods clear takes them away. land puts EVE at her landing (landing.lua), without the movie. play plays the whole
-- movie (movie/movie.lua), or what is left of it from a second on, and leaves the mark as it is. skip ends it as the
-- skip on screen does.
local Shots=require('online.arrival.movie.shots')
local CUTS=Shots.CUTS
local Commands={}
local USE='Use: sbo arrival [status|play [<second>]|skip|shot <1-'..#CUTS..'>|shot off|screen|pods [clear]|land]'
local SPLASH,LAST=2,30
local SAYS={movie='never started, the movie is due',again='started once, the movie is due again',
    place='started twice, EVE is put at her landing',seen='over'}
-- o: mark (mark.lua's), id() the played character's id or nil, shot(from, to) from one second to another and
-- screen(splash, last) true or nil and why, off() true or nil and why, play(second) and skip() true or nil and why,
-- state() the movie's in words, pods() true or nil and why, clear() the pods, the
-- standing ones too,
-- land() true, or false and why.
function Commands.new(o)
    local self={}
    local function shot(n)
        if n=='off' then
            local ok,why=o.off()
            if not ok then return false,why end
            return true,"arrival: EVE's camera is back"
        end
        n=math.tointeger(tonumber(n))
        local cut=CUTS[n or 0]
        if not cut then return false,USE end
        local to=CUTS[n+1] and CUTS[n+1].t or CUTS.ends
        local ok,why=o.shot(cut.t,to)
        if not ok then return false,why end
        return true,string.format('arrival: shot %d, second %g to %g, then held until sbo arrival shot off',n,cut.t,to)
    end
    function self.arrival(sub,n,extra)
        if sub=='shot' and n and extra==nil then return shot(n) end
        if sub=='pods' and n==nil then
            local ok,why=o.pods()
            if not ok then return false,why end
            return true,'arrival: the pods fall once they are loaded'
        end
        if sub=='pods' and n=='clear' and extra==nil then
            o.clear()
            return true,'arrival: the pods are gone'
        end
        if sub=='play' and extra==nil then
            local second=tonumber(n or 0)
            if not (second and second>=0 and second<CUTS.ends) then return false,USE end
            local ok,why=o.play(second)
            if not ok then return false,why end
            return true,'arrival: the movie plays once its pods are made, the mark stays'
        end
        if sub=='skip' and n==nil then
            local ok,why=o.skip()
            if not ok then return false,why end
            return true,'arrival: the movie is skipped'
        end
        if sub=='land' and n==nil then
            local ok,why=o.land()
            if not ok then return false,why end
            return true,'arrival: EVE is at her landing'
        end
        if n~=nil or (sub~=nil and sub~='status' and sub~='screen') then return false,USE end
        if sub=='screen' then
            local ok,why=o.screen(SPLASH,LAST)
            if not ok then return false,why end
            return true,string.format('arrival: the name in %d s, the end after %d s or by the skip',SPLASH,LAST)
        end
        local at,why=o.mark.state()
        return true,'arrival: character '..(o.id() or 'none')..', mark '
            ..(at and at..' ('..SAYS[at]..')' or 'none ('..why..')')..', movie '..o.state()
    end
    return self
end
return Commands
