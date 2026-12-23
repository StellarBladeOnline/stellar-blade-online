-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/stand.lua: the landed pods as scenery on the gate road, on the Online save: three closed ones and
-- the open one, at the ends of the fall (fall.lua). Every player's own mod makes the same four, so nothing is sent.
-- They stand while EVE is near. One is made a pass at most, once its mesh has loaded off the game thread (load.lua).
-- With EVE far away a pass costs one distance: nothing is loaded and nothing stands.
local Fall=require('online.arrival.pods.fall')
local Pods=require('online.arrival.pods.pods')
-- NEAR, FAR: cm from the own pod within which they are made, past which they go (story/adam/body/stand.lua's).
local Stand={NEAR=15000,FAR=16000}
-- o: actors (core/actors.lua), player (core/player.lua), load (load.lua's: load(path)), store (core/link.lua's), log(m).
function Stand.new(o)
    local self={}
    local made={} -- By the number of its pod in Fall.PODS: core/actors.lua's spawn.
    local up,failed=false,false -- failed: one could not be made. No more try until they are not wanted once.
    local swept,said=false,{}
    local function once(m)
        if not said[m] then o.log('standing pods: '..m) end
        said[m]=true
    end
    local function gone()
        if next(made) then o.store.clear() end
        for _,d in pairs(made) do pcall(o.actors.remove,d) end
        made,up={},false
    end
    local function sweep()
        if swept or not o.player.her() then return end
        swept=true
        Pods.sweep(o.store,o.actors)
    end
    -- Makes the first one whose mesh is in. True when all stand.
    local function build()
        local all=true
        for i,pod in ipairs(Fall.PODS) do
            if made[i] and not o.actors.same(made[i].actor,made[i].path) then made[i]=nil end -- Its world went.
            if not made[i] then
                all=false
                local path=pod.opens and Pods.OPEN or Pods.CLOSED
                local mesh=o.load(path)
                if mesh then
                    local eve=assert(o.player.her(),'no EVE in the world')
                    made[i]=o.actors.spawn(eve:GetWorld(),pod.at,{Pitch=0,Yaw=pod.yaw,Roll=0},{path=path,static=true})
                    local paths={}
                    for _,d in pairs(made) do paths[#paths+1]=d.path end
                    o.store.save(table.concat(paths,' '))
                    return false
                elseif mesh==nil then once(path:match('[^.]+$')..' is late or missing on this PC') end
            end
        end
        return all
    end
    -- Whether the own pod, the open one, stands.
    function self.own() return made[1]~=nil end
    -- Every 250 ms. at: EVE's place while they are wanted, else nil. True when nothing is left to do: all stand, or she
    -- is far away.
    function self.tick(at)
        local ok,why=pcall(sweep)
        if not ok then once(tostring(why)) end
        if not at then
            gone()
            failed=false
            return false
        end
        local to=Fall.PODS[1].at
        local cm=math.sqrt((at.X-to.X)^2+(at.Y-to.Y)^2+(at.Z-to.Z)^2)
        if cm>(up and Stand.FAR or Stand.NEAR) then
            gone()
            return true
        end
        if failed then return false end
        up=true
        ok,why=pcall(build)
        if ok then return why end
        once(tostring(why))
        gone()
        failed=true
        return false
    end
    return self
end
return Stand
