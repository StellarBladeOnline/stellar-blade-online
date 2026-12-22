-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/over.lua: how much of EVE's shield the hit of Vital Strike fills, in percent of the full shield.
-- Pure.
local Over={}
-- v: the skill's numbers with its steps (progress/steps.lua). shield is what a node fills. over, from the tenth step of
-- the mastery on, adds the part of the heal that is over her full HP. stronger: the percent that her own rows add to
-- every heal (SB's HealAdditiveRate). hp, max, top: her HP, her max HP and her max shield, nil or 0 while unread.
-- Nothing is over then.
function Over.percent(v,stronger,hp,max,top)
    local over=0
    if v.over and hp and max and top and top>0 then
        over=math.max(0,hp+max*v.heal/100*(1+stronger/100)-max)/top*100
    end
    return math.min(100,v.shield+over)
end
return Over
