-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua: the seconds of each tool, by its id: those it still owes (each use adds its
-- cooldown) and those its effect still runs. A tool that holds two charges is ready while it owes one cooldown or
-- less. No tool is ready while its own effect runs: the game refuses a second Unique row and adds up two counter
-- windows. The 250 ms pass takes them down while the game is not paused (main/base.lua's logic_paused: a shop or a
-- dialogue choice, which shows the game's cursor, counts as a pause too). No world clock: a new map starts that one
-- again. Nothing is saved, so a Lua reload makes every tool ready.
local Cooldown={
    GAP=1,  -- Seconds between any two tools.
    LATE=1, -- A pass that comes later (a map load) counts as this many seconds.
    TAIL=0.5,  -- Seconds added to an effect's time: the game starts it after this count.
    AGAIN=1.5, -- Seconds at least between two starts of one tool's effect.
}
-- o: clock() in seconds; paused() true while the game is paused, read only while a tool cools down.
function Cooldown.new(o)
    local self={}
    local owed,runs,busy,gap={},{},{},0 -- busy: until the tool's effect may start again.
    local last=o.clock()
    local function down(list,by)
        for id,s in pairs(list) do list[id]=s>by and s-by or nil end
    end
    -- waiting: a later cast (use.lua) needs the time too. The seconds this pass took off, 0 while paused.
    function self.tick(waiting)
        local now=o.clock()
        local by=math.min(now-last,Cooldown.LATE)
        last=now
        if next(owed)==nil and next(busy)==nil and not waiting or o.paused() then return 0 end
        down(owed,by)
        down(runs,by)
        down(busy,by)
        gap=math.max(0,gap-by)
        return by
    end
    -- A tool's effect was started for active seconds, with no cooldown of its own.
    function self.run(id,active)
        runs[id],busy[id]=active>0 and active or nil,math.max(active+Cooldown.TAIL,Cooldown.AGAIN)
    end
    -- A tool was used: it owes seconds more.
    function self.start(id,seconds,active)
        owed[id],gap=(owed[id] or 0)+seconds,Cooldown.GAP
        self.run(id,active)
    end
    -- The tool owes seconds less, never under 0.
    function self.off(id,seconds)
        local left=self.owed(id)-seconds
        owed[id]=left>0 and left or nil
    end
    function self.owed(id) return owed[id] or 0 end
    function self.busy(id) return busy[id]~=nil end
    function self.reset() owed,runs,busy,gap={},{},{},0 end
    -- The seconds until the tool can be used (its own, or the gap after another one), then those its effect still runs.
    -- spare: the seconds it may owe and be ready all the same, its cooldown for each charge past the first (nil: none).
    function self.left(id,spare)
        return math.max(self.owed(id)-(spare or 0),busy[id] or 0,gap),runs[id] or 0
    end
    -- The seconds until every tool owes nothing and its effect ended, 0 when they do.
    function self.longest()
        local top=0
        for _,list in ipairs({owed,busy}) do
            for _,s in pairs(list) do top=math.max(top,s) end
        end
        return top
    end
    return self
end
return Cooldown
