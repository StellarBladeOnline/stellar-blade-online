-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' arrival hold (world/maps/outlands/outlands.lua starts it at each arrival and each staff move, then ticks
-- it each 250 ms pass while EVE's map is Outlands). World Composition streams the tiles around EVE after the load, so
-- she may arrive before her ground. Her move input is held (world.hold, AController::SetIgnoreMoveInput) from the
-- start. The hold ends D.HOLD s later, or earlier once D.MIN s passed and, on D.SETTLED passes in a row, no streaming
-- level of her world reads pending (world.pending). Then she walks on the ground, or she is put on it: the first hit of
-- a line traced down from D.ABOVE cm over the point to D.FLOOR (world.ground), plus her capsule's half height and
-- D.LIFT, facing the point's yaw. A trace with no hit leaves her where she is, with one line. Her input is given back
-- at the end, at a map change and at sbo off. Each step logs one line. Time counts passes, so it runs in real time
-- whatever the world's time does. tests/lua/world/maps/outlands/arrival_test.lua covers it.
local U=require('core.unreal')
local D=require('world.maps.outlands.data')
local Arrival={}
local TICK=0.25 -- s between two passes (main/pass.lua's loop).
local GROUND={[1]=true,[2]=true} -- EMovementMode: Walking, NavWalking.
local function place(at) return string.format('(%.0f, %.0f, %.0f)',at.X,at.Y,at.Z) end

-- o: log(m), world (world/maps/outlands/engine.lua's hold, pending, move, ground and put; a fake in the tests).
function Arrival.new(o)
    local log,world=o.log,o.world
    local job=nil -- {name=, point=, passes=, quiet=, held=}
    local self={}
    local function release(why)
        if not job then return end
        local held=job.held
        job=nil
        if not held then return end
        local ok,e=pcall(world.hold,false)
        if not ok then log('arrival: move input not given back: '..U.why(e)) end
        if why then log('arrival: move input given back ('..why..')') end
    end
    -- Each arrival or staff move to point (data.lua's POINTS entry) named name: the hold starts again.
    function self.start(name,point)
        release()
        job={name=name,point=point,passes=0,quiet=0}
        local ok,e=pcall(world.hold,true)
        job.held=ok
        log(string.format('arrival: %s %s, move input %s, for %d s at most',name,place(point),
            ok and 'held' or 'not held ('..U.why(e)..')',D.HOLD))
    end
    -- The end of the hold: EVE on the ground, then her input back.
    local function settle(why)
        local p,name=job.point,job.name
        local m=world.move()
        if m and GROUND[m.mode] then
            release(string.format('%s, EVE walks at %s',why,place(m.at)))
            return
        end
        local ok,z=pcall(world.ground,p.X,p.Y,p.Z+D.ABOVE,D.FLOOR)
        if not ok or not z or not m then
            release(string.format('%s, no ground found under %s %s%s',why,name,place(p),
                ok and (m and '' or ', no EVE') or ': '..U.why(z)))
            return
        end
        local to={X=p.X,Y=p.Y,Z=z+(m.half or 0)+D.LIFT}
        local put,e=pcall(world.put,to,p.Yaw)
        release(string.format('%s, EVE %s at %s put on the ground at %s%s',why,
            m.mode and 'in mode '..m.mode or 'with no mode',place(m.at),place(to),
            not put and ': refused ('..U.why(e)..')' or e==false and ': refused by K2_TeleportTo' or ''))
    end
    -- Each 250 ms pass while EVE's map is Outlands.
    function self.tick()
        if not job then return end
        job.passes=job.passes+1
        local ok,pending=pcall(world.pending)
        job.quiet=ok and pending==0 and job.quiet+1 or 0
        local spent=job.passes*TICK
        if spent>=D.MIN and job.quiet>=D.SETTLED then return settle(string.format('tiles in after %.2f s',spent)) end
        if spent>=D.HOLD then
            return settle(string.format('%d s up%s',D.HOLD,ok and ', '..pending..' levels still pending'
                or ', the levels unread ('..U.why(pending)..')'))
        end
    end
    -- Whether a hold runs.
    function self.busy() return job~=nil end
    -- A map change or sbo off (reason): her input back, nothing put.
    function self.stop(reason) release(reason) end
    -- One part of sbo outlands status.
    function self.status()
        if not job then return 'arrival hold none' end
        return string.format('arrival hold at %s for %.2f s',job.name,job.passes*TICK)
    end
    return self
end
return Arrival
