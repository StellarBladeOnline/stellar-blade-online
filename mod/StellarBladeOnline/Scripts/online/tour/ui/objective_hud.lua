-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/objective_hud.lua: the first hour's objective on the Uplink kit (ui/kit/kit.lua), at the place and with
-- the look of SB's own quest line (WB_MainHUD_QuestInfo at (90, 356), its WB_MainHud_Quest: the main quest's icon 80 by
-- 80, the quest's name in Bold 36 and orange, the task under it in grey, 68 in). The markers are world.markers'.
local Hud={GROUP='tour_objective'}
-- Kit layout units (3840 by 2160), SB's own. The colours are linear, as its widgets hold them.
local X,Y,W,H=90,356,1600,140
Hud.ORANGE={R=0.716,G=0.254,B=0.042,A=1}
Hud.GREY={R=0.66,G=0.66,B=0.66,A=1}
-- o: kit.
function Hud.new(o)
    local self={}
    -- The build step: the group, added before the kit's first slow.
    function self.build()
        o.kit.add(Hud.GROUP,{x=X,y=Y,w=W,h=H},function(b)
            b.image(0,0,80,80,'diamond')
            return {title=b.text(92,40,'','name',Hud.ORANGE,{X=0,Y=0.5}),task=b.text(68,110,'','body',Hud.GREY,{X=0,Y=0.5})}
        end)
    end
    -- Every 250 ms: the quest's name and its task, or nil to hide both.
    function self.draw(title,task)
        local v=o.kit.view(Hud.GROUP)
        if v and title then
            v.title.set(title)
            v.task.set(task)
        end
        o.kit.show(Hud.GROUP,v~=nil and title~=nil)
    end
    return self
end
return Hud
