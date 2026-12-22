-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/maps/sboxion/leftover.lua: hides one leftover of SB's Xion in SBO Xion: a plain cube of the engine, 8 m wide
-- with the engine's grey default material, that hangs in the canyon behind the Tetrapod's deck. It stands in every view
-- of Lieutenant Aria's training ground. SB's own Xion keeps it.
-- sboxion.lua starts this part at each arrival and ticks it each 250 ms pass, as rooms/rooms.lua. The cube is asked
-- for only once its level reads loaded and visible: a find of an object that is not in memory costs 25 to 35 ms.
-- Read in the running game (build 26123051) on 22 December 2026.
local U=require('core.unreal')
local Leftover={PACE=4,WAIT=120} -- Passes between two looks at the levels, and the passes until it gives up.
-- A row of engine.lua's piece().
Leftover.CUBE={level='E04_Area04_Architecture_B_01',actor='Cube2_2',component='StaticMeshComponent0',index=-1,
    mesh='/Engine/BasicShapes/Cube',at={X=18142,Y=17744,Z=580}}

-- o: world (engine.lua's levels, piece, piece_out and piece_back, or a fake), log(m).
function Leftover.new(o)
    local self={}
    local hidden,passes=nil,nil -- The piece, and the passes since the arrival while it is waited for.
    local function look()
        for _,l in ipairs(o.world.levels()) do
            if l.name==Leftover.CUBE.level and l.loaded and l.visible then
                passes=nil
                hidden=o.world.piece(Leftover.CUBE) -- Kept first: stop() undoes a hide that raises halfway.
                return o.world.piece_out(hidden)
            end
        end
    end
    function self.tick()
        if not passes then return end
        passes=passes+1
        if (passes-1)%Leftover.PACE~=0 then return end
        local ok,why=pcall(look)
        if ok and (not passes or passes<Leftover.WAIT) then return end
        passes=nil
        o.log('leftover: the cube stays: '..(ok and 'its level is not loaded' or U.why(why)))
    end
    function self.stop()
        if hidden then pcall(o.world.piece_back,hidden) end
        hidden,passes=nil,nil
    end
    function self.arrive()
        self.stop()
        passes=0
    end
    return self
end
return Leftover
