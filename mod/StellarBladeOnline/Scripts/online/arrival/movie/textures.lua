-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/textures.lua: while the arrival's movie runs, the streamed textures give up the graphics memory
-- that its render targets take (targets.lua). With both at their full size a card of 10 GB overflowed: 1 GB of the game
-- lay in the PC's memory. Then the dive over Earth ran at 15 frames a second and a cut stalled for 0.2 s (measured in
-- the game, 23 December 2026). r.Streaming.PoolSize (string 0x145c960d8, build 26123051) is in MB, 4000 there.
-- tests/tools/matchmaking_scan_test.py allows this one console call as it stands: one name, a whole number.
local TEXTURES='r.Streaming.PoolSize'
local Textures={}
-- o: unreal (core/unreal.lua). Gives hold(on, taken): taken, the MB the render targets took, 0 after a Lua reload in
-- the movie. The textures keep half of what they had at least.
function Textures.new(o)
    local was=nil -- The game's own value while ours is set.
    return function(on,taken)
        if on==(was~=nil) or on and taken<=0 then return end
        local pc=assert(o.unreal.controller(),'no controller')
        local library=o.unreal.find('/Script/Engine.Default__KismetSystemLibrary')
        local value=was
        if on then
            local own=library:GetConsoleVariableIntValue(TEXTURES)
            if own<=0 then return end -- No limit is set.
            was=own
            value=math.max(own-taken,own/2)
        else was=nil end
        library:ExecuteConsoleCommand(pc,TEXTURES..' '..math.floor(value),pc)
    end
end
return Textures
