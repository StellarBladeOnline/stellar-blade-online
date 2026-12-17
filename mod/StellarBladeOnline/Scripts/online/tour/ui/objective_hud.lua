-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/objective_hud.lua: the first hour's objective, one line of text on the Uplink kit (ui/kit/kit.lua) at
-- the top left. The projected world marker on the target waits for a Ghidra read of the camera and actor reads it
-- needs; this file draws the line only.
local Hud={GROUP='tour_objective'}
-- Kit layout units (3840 by 2160).
local X,Y,W,H=160,420,1600,80
-- o: kit, theme (the kit's THEME).
function Hud.new(o)
    local self={}
    -- The build step: the group, added before the kit's first slow.
    function self.build()
        o.kit.add(Hud.GROUP,{x=X,y=Y,w=W,h=H},function(b) return {line=b.text(0,0,'','body',o.theme.teal)} end)
    end
    -- Every 250 ms: the line, or nil to hide it.
    function self.draw(text)
        local v=o.kit.view(Hud.GROUP)
        if v and text then v.line.set(text) end
        o.kit.show(Hud.GROUP,v~=nil and text~=nil)
    end
    return self
end
return Hud
