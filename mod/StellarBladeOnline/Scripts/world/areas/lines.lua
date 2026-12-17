-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/areas/lines.lua: Lily's radio line when an Online player is in a closed area (rule.lua), once per approach
-- (Q76): said again only after the player has been on another map. A map with no world (a loading screen) is not
-- leaving. The area is the world whose map in core/worlds.lua is the player's map.
-- shortcut: it speaks once the player is inside the closed area's map, not at its edge; the edge and the wall need
-- Ghidra facts (plan W2). Say it at the wall once that exists.
local WORLDS=require('core.worlds')
local Lines={}
-- The text key of each area's line; any other closed area gets 'other'.
Lines.KEYS={WasteLandA='wasteland',WasteLandB='desert'}
-- o: map() the player's map or nil, online() true on the Online save, open(id) rule.lua's answer, say(key) the line.
function Lines.new(o)
    local self={}
    local told=nil -- The closed world whose line was said, until the player is on another map.
    function self.tick()
        local map=o.map()
        if map==nil then return end
        local here=nil
        for id,m in pairs(WORLDS) do if m==map then here=id end end
        if not (here and o.online()==true and o.open(here)==false) then told=nil return end
        if told==here then return end
        told=here
        o.say(Lines.KEYS[here] or 'other')
    end
    return self
end
return Lines
