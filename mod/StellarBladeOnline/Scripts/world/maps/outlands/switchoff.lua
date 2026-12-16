-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' switch-off of SB's logic actors (world/maps/outlands/outlands.lua ticks it each 250 ms pass while EVE's map
-- is Outlands, which only the Online save reaches). Outlands keeps SB's level-design tiles for their look and their
-- traversal. Their logic actors would run under SBO's world row: SB's zone and world-transition triggers warp to SB's
-- maps, the camps' machines open SB's shops, fast travel, skills and storage, corpses, boxes and remains give loot that
-- the Online shell loses at the next connection, battle areas and quest markers wait for SB's story. Every data.lua
-- SWITCH_OFF class's actor is hidden, with no collision and no tick (world.off), once a sweep finds it. A sweep runs
-- every D.SWEEP s: each class found so far gives its actors (world.actors, the engine's class hash), a new one is
-- switched off. A class is looked for (world.class, core/unreal.lua's class_at) until it is found, in turn, since a
-- class exists only once a level holding one of its actors is in. A sweep looks for LOOKS classes by the soft path. It
-- stops after one lookup by the walk (its route when the soft path is not proven), which costs a frame. An actor is
-- known by its address from one sweep to the next; one gone from its class's list is forgotten (its tile streamed out),
-- so a new actor at the same address later is switched off again. A class whose actors do not read (it went with its
-- levels) is looked for again. Each sweep that switched some off logs one line with the counts by kind. A map change
-- forgets everything. sbo off puts every actor still there back as it was (world.back).
-- shortcut: the soft path's cost was not measured in this sweep, so LOOKS caps the lookups a sweep; a class found late
-- leaves its actors on for up to (#SWITCH_OFF / LOOKS) sweeps; raise LOOKS if her test shows no hitch.
-- tests/lua/world/maps/outlands/switchoff_test.lua covers it.
local U=require('core.unreal')
local D=require('world.maps.outlands.data')
local SwitchOff={}
local TICK=0.25 -- s between two passes (main/pass.lua's loop).
SwitchOff.LOOKS=8

-- o: log(m), world (world/maps/outlands/engine.lua's class, actors, key, off and back; a fake in the tests).
function SwitchOff.new(o)
    local log,world=o.log,o.world
    local classes={} -- By SWITCH_OFF index: the class object once found.
    local known={} -- By class index: {[key]=entry} of the last sweep.
    local next_look,passes,total=1,0,0
    local self={}
    local function name_of(path) return path:match('[^.]+$') end
    local function sweep()
        local looks=0
        for _=1,#D.SWITCH_OFF do
            if looks>=SwitchOff.LOOKS then break end
            local i=next_look
            next_look=next_look%#D.SWITCH_OFF+1
            if not classes[i] then
                looks=looks+1
                local ok,c,route=pcall(world.class,D.SWITCH_OFF[i].path)
                if ok and c then classes[i]=c end
                if ok and route~='soft path' then break end -- One walk a sweep at most.
            end
        end
        local now,failed={},nil
        for i,c in pairs(classes) do
            local s=D.SWITCH_OFF[i]
            local ok,list=pcall(world.actors,c,name_of(s.path))
            if not ok then -- The class went with its levels, or the call failed: it is looked for again.
                failed=failed or s.kind..': '..U.why(list)
                classes[i]=nil
            else
                local was,kept=known[i] or {},{}
                for _,a in ipairs(list) do
                    local got,key=pcall(world.key,a)
                    if got then
                        if was[key] then kept[key]=was[key]
                        else
                            local off,entry=pcall(world.off,a)
                            if off then
                                kept[key]=entry
                                now[s.kind]=(now[s.kind] or 0)+1
                                total=total+1
                            else failed=failed or s.kind..': '..U.why(entry) end
                        end
                    end
                end
                known[i]=kept
            end
        end
        local said={}
        for _,s in ipairs(D.SWITCH_OFF) do
            if now[s.kind] then
                said[#said+1]=s.kind..' '..now[s.kind]
                now[s.kind]=nil
            end
        end
        if said[1] then log('switch-off: '..table.concat(said,', ')..'; '..total..' this stay') end
        if failed then log('switch-off: a call failed: '..failed) end
    end
    -- Each 250 ms pass while EVE's map is Outlands: a sweep every D.SWEEP s, the first at once.
    function self.tick()
        passes=passes+1
        if (passes-1)%math.max(1,math.floor(D.SWEEP/TICK+0.5))~=0 then return end
        sweep()
    end
    -- A map change: the actors went with the map; nothing is put back.
    function self.forget()
        classes,known,next_look,passes,total={},{},1,0,0
    end
    -- sbo off: every actor switched off that is still there, back as it was.
    function self.close(reason)
        local back,gone=0,0
        for _,list in pairs(known) do
            for _,entry in pairs(list) do
                local ok,there=pcall(world.back,entry)
                if ok and there then back=back+1 else gone=gone+1 end
            end
        end
        if back+gone>0 then
            log(string.format('switch-off: %d actors back as they were, %d gone (%s)',back,gone,reason))
        end
        self.forget()
    end
    -- One part of sbo outlands status.
    function self.status()
        local found=0
        for _ in pairs(classes) do found=found+1 end
        return string.format('switch-off %d actors, %d of %d classes found',total,found,#D.SWITCH_OFF)
    end
    return self
end
return SwitchOff
