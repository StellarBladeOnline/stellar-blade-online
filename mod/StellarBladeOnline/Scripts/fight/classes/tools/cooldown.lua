-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua: the seconds of each skill, by its id: those it still owes (each use adds its
-- cooldown) and those its effect still runs. No skill starts again while its own effect runs: the game refuses a
-- second Unique row and adds up two counter windows. One whose rows replace themselves may (renew), AGAIN seconds
-- after its last start. A passive may take seconds off what a skill owes (sooner) or let a running effect go on for
-- longer (longer). The 250 ms pass takes them down while the game is not paused (main/base.lua's logic_paused: a shop
-- or a dialogue choice, which shows the game's cursor, counts as a pause too). No world clock: a new map starts that
-- one again. Nothing is saved, so a Lua reload makes every skill ready.
local Cooldown={
    GAP=1,  -- Seconds between any two tools.
    LATE=1, -- A pass that comes later (a map load) counts as this many seconds.
    TAIL=0.5,  -- Seconds added to an effect's time: the game starts it after this count.
    AGAIN=3,   -- Seconds at least between two starts of one skill, from the wheel or its Burst button.
}
-- o: clock() in seconds; paused() true while the game is paused, read only while a tool cools down.
function Cooldown.new(o)
    local self={}
    local owed,runs,busy,gap={},{},{},0 -- busy: until the tool's effect may start again.
    local whole,began={},{} -- The seconds its effect runs in all, and the clock at its last start.
    local last=o.clock()
    local function down(list,by)
        for id,s in pairs(list) do list[id]=s>by and s-by or nil end
    end
    function self.tick()
        local now=o.clock()
        local by=math.min(now-last,Cooldown.LATE)
        last=now
        if next(owed)==nil and next(busy)==nil and next(runs)==nil or o.paused() then return end
        down(owed,by)
        down(runs,by)
        down(busy,by)
        gap=math.max(0,gap-by)
    end
    -- A skill was used: it owes seconds more and its effect runs for active seconds. renew: it may start again then.
    function self.start(id,seconds,active,renew)
        owed[id],gap=self.owed(id)+seconds,Cooldown.GAP
        runs[id]=active>0 and active or nil
        whole[id],began[id]=runs[id],o.clock()
        busy[id]=math.max(renew and 0 or active+Cooldown.TAIL,Cooldown.AGAIN)
    end
    -- The skill owes that many seconds less, never less than none. busy stays: AGAIN seconds after its last start hold.
    function self.sooner(id,by) if owed[id] then owed[id]=owed[id]>by and owed[id]-by or nil end end
    -- Its running effect goes on for that many seconds more, most in all since its start. Returns the seconds it has
    -- left, or nil when it ran out or had them all. The caller makes the effect itself last.
    function self.longer(id,by,most)
        by=runs[id] and math.min(by,most-whole[id]) or 0
        if by<=0 then return nil end
        -- A skill that may not start while it runs waits that much longer too.
        if (busy[id] or 0)>=runs[id] then busy[id]=busy[id]+by end
        whole[id],runs[id]=whole[id]+by,runs[id]+by
        return runs[id]
    end
    -- The seconds since its last start, math.huge without one.
    function self.ago(id) return began[id] and o.clock()-began[id] or math.huge end
    function self.owed(id) return owed[id] or 0 end
    function self.busy(id) return busy[id]~=nil end
    function self.reset() owed,runs,busy,whole,began,gap={},{},{},{},{},0 end
    -- The seconds until the tool can be used (its own, or the gap after another one), then those its effect still runs.
    function self.left(id) return math.max(self.owed(id),busy[id] or 0,gap),runs[id] or 0 end
    -- The seconds until every tool owes nothing and its effect ended, 0 when they do.
    function self.longest()
        local top=0
        for _,list in ipairs({owed,busy,runs}) do
            for _,s in pairs(list) do top=math.max(top,s) end
        end
        return top
    end
    return self
end
return Cooldown
