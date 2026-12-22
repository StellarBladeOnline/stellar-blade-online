-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' arrival hold (world/maps/outlands/outlands.lua starts it at each arrival and each staff move, the recovery
-- at each put-back to the stay's arrival point; outlands.lua ticks it each 250 ms pass while EVE's map is Outlands).
-- World Composition streams the tiles around EVE after the load or the put, so she may arrive before her ground. From
-- the start her move input is held (world.hold, AController::SetIgnoreMoveInput) and she is held in the air where she
-- stands (world.freeze). The hold ends once D.MIN s passed and, on D.SETTLED passes in a row, no streaming level of her
-- world reads pending (world.pending), or D.HOLD s after the start. Then she walks on the ground, or she is put on it:
-- the first hit of a line traced down from D.ABOVE cm over the point to D.FLOOR (world.ground), plus her capsule's half
-- height and D.LIFT, facing the point's yaw. Then she is let go and her input is given back. While she is held in the
-- air a trace with no hit lets nothing go: one line says so and the trace runs again each pass. After D.CAP s one more
-- line names the way back. A hold that could not hold her in the air ends at D.HOLD s as before: a trace with no hit
-- leaves her where she is, with one line. She is let go and her input is given back at a map change and at sbo off too.
-- Each step logs one line. Time counts passes, so it runs in real time whatever the world's time does.
-- tests/lua/world/maps/outlands/arrival_test.lua covers it.
local U=require('core.unreal')
local D=require('world.maps.outlands.data')
local Arrival={}
local TICK=0.25 -- s between two passes (main/pass.lua's loop).
local GROUND={[1]=true,[2]=true} -- EMovementMode: Walking, NavWalking.
local function place(at) return string.format('(%.0f, %.0f, %.0f)',at.X,at.Y,at.Z) end

-- o: log(m), world (world/maps/outlands/engine.lua's hold, freeze, pending, move, ground and put; a fake in the tests).
function Arrival.new(o)
    local log,world=o.log,o.world
    local job=nil -- {name=, point=, passes=, quiet=, held=, frozen=, none=<the no-ground line said>, capped=}
    local self={}
    local function release(why)
        if not job then return end
        local held,frozen=job.held,job.frozen
        job=nil
        local done={}
        if held then
            local ok,e=pcall(world.hold,false)
            if ok then done[#done+1]='move input given back'
            else log('arrival: move input not given back: '..U.why(e)) end
        end
        if frozen then
            local ok,mode=pcall(world.freeze,false)
            if not ok then log('arrival: EVE not let go: '..U.why(mode))
            elseif mode==false then done[#done+1]='EVE let go (her movement is gone)'
            else done[#done+1]='EVE let go in mode '..tostring(mode) end
        end
        if why and #done>0 then log('arrival: '..table.concat(done,', ')..' ('..why..')') end
    end
    -- Each arrival, staff move or put-back to point ({X=, Y=, Z=, Yaw=}) named name: the hold starts again.
    function self.start(name,point)
        release()
        job={name=name,point=point,passes=0,quiet=0}
        local ok,e=pcall(world.hold,true)
        local fok,how=pcall(world.freeze,true)
        job.held,job.frozen=ok,fok
        log(string.format('arrival: %s %s, move input %s, EVE %s',name,place(point),
            ok and 'held' or 'not held ('..U.why(e)..')',fok and 'held in the air ('..how..') until her ground is in'
            or 'not held in the air ('..U.why(how)..'), for '..D.HOLD..' s at most'))
    end
    -- The end of the hold: EVE on the ground, then let go. false and why while there is no ground to put her on.
    local function settle(why)
        local p,name=job.point,job.name
        local m=world.move()
        if m and GROUND[m.mode] then
            release(string.format('%s, EVE walks at %s',why,place(m.at)))
            return true
        end
        local ok,z=pcall(world.ground,p.X,p.Y,p.Z+D.ABOVE,D.FLOOR)
        if not ok or not z or not m then
            return false,string.format('no ground found under %s %s%s',name,place(p),
                ok and (m and '' or ', no EVE') or ': '..U.why(z))
        end
        local to={X=p.X,Y=p.Y,Z=z+(m.half or 0)+D.LIFT}
        local put,e=pcall(world.put,to,p.Yaw)
        release(string.format('%s, EVE %s at %s put on the ground at %s%s',why,
            m.mode and 'in mode '..m.mode or 'with no mode',place(m.at),place(to),
            not put and ': refused ('..U.why(e)..')' or e==false and ': refused by K2_TeleportTo' or ''))
        return true
    end
    -- Each 250 ms pass while EVE's map is Outlands.
    function self.tick()
        if not job then return end
        job.passes=job.passes+1
        local ok,pending=pcall(world.pending)
        job.quiet=ok and pending==0 and job.quiet+1 or 0
        local spent=job.passes*TICK
        local why
        if spent>=D.MIN and job.quiet>=D.SETTLED then why=string.format('tiles in after %.2f s',spent)
        elseif spent>=D.HOLD then
            why=string.format('%.2f s held%s',spent,ok and ', '..pending..' levels still pending'
                or ', the levels unread ('..U.why(pending)..')')
        else return end
        local done,none=settle(why)
        if done then return end
        if not job.frozen then return release(why..', '..none) end -- Not held in the air: as before the freeze.
        if not job.none then
            job.none=none
            log(string.format('arrival: %s (%s): EVE stays held in the air, traced again each pass',none,why))
        end
        if spent>=D.CAP and not job.capped then
            job.capped=true
            log(string.format('arrival: %s after %d s: EVE stays held in the air; way back: sbo outlands xion',none,
                D.CAP))
        end
    end
    -- Whether a hold runs.
    function self.busy() return job~=nil end
    -- A map change or sbo off (reason): she is let go and her input comes back, nothing put.
    function self.stop(reason) release(reason) end
    -- One part of sbo outlands status.
    function self.status()
        if not job then return 'arrival hold none' end
        return string.format('arrival hold at %s for %.2f s%s',job.name,job.passes*TICK,job.none and ', no ground yet'
            or '')
    end
    return self
end
return Arrival
