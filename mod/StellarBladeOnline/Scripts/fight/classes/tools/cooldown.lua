-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua: the seconds left of each tool, by its id: until it is ready again and until its
-- effect ends. The 250 ms pass takes them down while the game is not paused (main/base.lua's logic_paused: a shop or a
-- dialogue choice, which shows the game's cursor, counts as a pause too). No world clock: a new map starts that one
-- again. Nothing is saved, so a Lua reload makes every tool ready.
local Cooldown={
    GAP=1,  -- Seconds between any two tools.
    LATE=1, -- A pass that comes later (a map load) counts as this many seconds.
}
-- o: clock() in seconds; paused() true while the game is paused, read only while a tool cools down.
function Cooldown.new(o)
    local self={}
    local ready,runs,gap={},{},0
    local last=o.clock()
    local function down(list,by)
        for id,s in pairs(list) do list[id]=s>by and s-by or nil end
    end
    function self.tick()
        local now=o.clock()
        local by=math.min(now-last,Cooldown.LATE)
        last=now
        if next(ready)==nil or o.paused() then return end
        down(ready,by)
        down(runs,by)
        gap=math.max(0,gap-by)
    end
    -- A tool was used: seconds until it is ready again, active until it ends (always the shorter of the two).
    function self.start(id,seconds,active)
        ready[id],runs[id],gap=seconds,active>0 and active or nil,Cooldown.GAP
    end
    function self.reset() ready,runs,gap={},{},0 end
    -- The seconds until the tool can be used (its own, or the gap after another tool), then those its effect still runs.
    function self.left(id) return math.max(ready[id] or 0,gap),runs[id] or 0 end
    -- The seconds until every tool is ready, 0 when they are.
    function self.longest()
        local top=0
        for _,s in pairs(ready) do top=math.max(top,s) end
        return top
    end
    return self
end
return Cooldown
