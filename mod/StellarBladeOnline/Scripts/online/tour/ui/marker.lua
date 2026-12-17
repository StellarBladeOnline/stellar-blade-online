-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.tour's copy of online/partner/hud.lua's marker and arrow (its place()), cut to still NPCs with no gauges.
-- online/tour/ui/marker.lua: the first hour's world markers (Q14) on the Uplink kit (ui/kit/kit.lua), one for each NPC
-- still to talk to (Aria, Adam) and one on the tour's next stop. On screen: a diamond over the NPC and the distance
-- past 15 m. Out of view or behind: an arrow on the screen's edge, turned towards the NPC, with the distance. The kit's
-- project() reads the camera (the engine's PlayerCameraManager and ProjectWorldLocationToScreen); ui/kit/hud_parts.lua
-- places the marker or the arrow. No engine call here.
local Parts=require('ui.kit.hud_parts')
local M={}
local MW,MH,AW,AH,AC=160,96,160,180,80 -- Marker and arrow sizes in layout units; the arrow's diamond centre in it.
M.IDS={'aria','adam','stop'}
local function group(kind,id) return 'tour_'..kind..'_'..id end
M.group=group
-- o: kit, theme (the kit's THEME).
function M.new(o)
    local kit,theme=o.kit,o.theme
    local self,was_on={},{}
    -- The build step: a marker and an arrow for each NPC, added before the kit's first slow.
    function self.build()
        for _,id in ipairs(M.IDS) do
            -- Scaled from its bottom centre, over the NPC.
            kit.add(group('mark',id),{x=0,y=0,w=MW,h=MH,pivot={X=0.5,Y=1},inside=true},function(b)
                return {diamond=b.image(MW/2-16,MH-40,32,32,'diamond',theme.teal),far=b.text(MW/2-40,16,'','num')}
            end)
            -- The chevron turns around the diamond, at the group's (80, 80): the point on the edge.
            kit.add(group('arrow',id),{x=0,y=0,w=AW,h=AH,pivot={X=0.5,Y=AC/AH},inside=true},function(b)
                return {chevron=b.image(64,16,32,32,'chevron',theme.teal,{X=0.5,Y=2}),
                    diamond=b.image(64,64,32,32,'diamond',theme.teal),far=b.text(52,116,'','num')}
            end)
        end
    end
    local function hide(id)
        kit.show(group('mark',id),false)
        kit.show(group('arrow',id),false)
        was_on[id]=nil
    end
    -- marks: {[id]={at=the anchor over the NPC, feet=its place}} for the NPCs to mark (others hide); me: EVE's place
    -- ({X,Y,Z}) or nil; now: os.clock. Hidden all while the game is paused or on one of its screens.
    function self.draw(marks,me,now)
        -- No NPC to mark: no pause check, which is an engine call on the game thread.
        if next(marks)==nil then for _,id in ipairs(M.IDS) do hide(id) end return end
        local away=kit.paused() or kit.menu_held()
        for _,id in ipairs(M.IDS) do
            local t=not away and marks[id]
            local m,a=kit.view(group('mark',id)),kit.view(group('arrow',id))
            local v=t and m and a and kit.project(t.at,now)
            if not v then hide(id) else
                local on,x,y,angle=Parts.place(v,was_on[id])
                was_on[id]=on
                local far=me and Parts.distance(me,t.feet or t.at,on) or ''
                if on then
                    kit.show(group('arrow',id),false)
                    kit.move(group('mark',id),x-MW/2,y-MH)
                    m.far.set(far or '')
                    kit.show(group('mark',id),true)
                else
                    kit.show(group('mark',id),false)
                    kit.move(group('arrow',id),x-AC,y-AC)
                    a.chevron.turn(angle+90) -- Its art points up.
                    a.far.set(far)
                    kit.show(group('arrow',id),true)
                end
            end
        end
    end
    function self.stop() for _,id in ipairs(M.IDS) do hide(id) end end
    return self
end
return M
