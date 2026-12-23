-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/targets.lua: the engine's render targets are kept while the arrival's movie needs them. A cut to
-- a lamp's light needs that lamp's shadow map. The engine drops the ones no picture used for some frames once its pool
-- is over r.RenderTargetPoolMin MB, 400 in SB. A new one took the graphics driver 100 to 400 ms in the middle of a cut
-- (the render thread's stack in the game, 23 December 2026). movie.lua shows the camera each view under its first
-- black. With a larger pool what those views needed is still there at the cut.
-- tests/tools/matchmaking_scan_test.py allows this one console call as it stands: one name, a whole number.
local POOL='r.RenderTargetPoolMin'
local Targets={KEEP=2000}
-- o: unreal (core/unreal.lua). Gives hold(on). It answers the MB the pool got on top, 0 without any.
function Targets.new(o)
    local was=nil -- The game's own value while ours is set.
    return function(on)
        if on==(was~=nil) then return 0 end
        local pc=assert(o.unreal.controller(),'no controller')
        local library=o.unreal.find('/Script/Engine.Default__KismetSystemLibrary')
        local value,own=was,nil
        if on then
            was=library:GetConsoleVariableIntValue(POOL)
            -- shortcut: a Lua reload in the movie forgets it, so the larger pool stays until the game is closed.
            own,value=was,math.max(was,Targets.KEEP)
        else was=nil end
        library:ExecuteConsoleCommand(pc,POOL..' '..math.floor(value),pc)
        return own and value-own or 0
    end
end
return Targets
