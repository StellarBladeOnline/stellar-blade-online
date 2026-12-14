-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/notes.lua: what a node of the class trees does, in one sentence: a says word of ui/text/'s classes
-- table with the names of the tools and the numbers in it. The sentence of seconds, charges and times comes from the
-- node's own data (progress/nodes.lua). OWN has those whose numbers stand in a table row (rows/list.lua).
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.nodes')
local Notes={}
-- By node id: the says word, then what follows the tool's name: a tool's id or a number. Attack in % of EVE's own,
-- short times in ms.
local OWN={
    deep_pulse={'heals',45,35},shield_pulse={'shield',40},strong_wind={'heals',60,45},hard_return={'after_heal',35,8},
    beta_pulse={'beta',100},after_glow={'later_heal',15,5},
    shield_field={'shield',40},still_field={'starts_for','slow_field',4},heavy_sentry={'hits',70,50},
    rapid_sentry={'every',700,1000},guard_post={'shots',30,10},full_post={'starts_idle','sentry'},
    thick_shield={'max_shield',75,50},second_fill={'refill',10},firm_brace={'cuts',45,35},shield_brace={'shield',40},
    shot_plates={'shots',30,10},ram={'starts','shockwave'},
    big_battery={'gives',400,300},warm_battery={'shield',40},thick_cover={'cuts_too',15,14},
    slow_cover={'starts_for','slow_field',4},charged_cover={'beta',100},salvage={'heal',10},
    hard_ricochet={'hits',50,35},opening_shock={'starts','shockwave'},strong_shock={'hits',260,200},
    wide_shock={'reaches',9,6},blood_shock={'heal',10},hot_blood={'attack_too',10,10},
    deep_mark={'marks',35,25},marked_shot={'starts','long_shot'},heavy_shot={'hits',400,300},
    short_breath={'sooner',400,1000},calm_breath={'heal',10},beta_scope={'beta',100},
    wide_counter={'window',140,100},time_slip={'starts_for','slow_field',4},strong_surge={'attack',25,15},
    deep_surge={'melee',2},surge_guard={'shield',40},double_time={'starts_idle','counter_window'},
    -- One tier band lower: the most a normal enemy gains, from which tier.
    beta_drain={'beta',100},deep_stasis={'tiers',1,3},long_slow={'tiers',2,3},
    deep_breaker={'breaks',45,25},stun_breaker={'stuns'},leech_breaker={'shield',40},life_field={'heal',10},
    weak_field={'marks_too',25,10},
}
-- The says word and its arguments from the node's data, e one tool's part of it, both when two tools have one.
local function from(e,tool,both)
    if e.cooldown then return both and {'cooldowns',-e.cooldown} or {'cooldown',-e.cooldown} end
    if e.charges then return {'charges'} end
    if e.again then return {'again',e.again} end
    if e.off then
        local other,s=next(e.off)
        if both then return {'off_both',s} end
        return s==math.huge and {'at_once',other} or {'off',other,s}
    end
    return {'lasts',e.active,tool.active}
end
-- Node n of branch b of a class, in the words t (the classes table).
function Notes.of(t,class,b,n)
    local node=Nodes.LIST[class][b][n]
    local tool,count=nil,0
    for _,c in ipairs(Classes.BY[class].tools) do
        if node[c.id] then tool,count=tool or c,count+1 end
    end
    local say=OWN[node.id] or from(node[tool.id],tool,count>1)
    local args={}
    if count==1 then args[1]=t.tools[tool.id] end -- A sentence about both tools names none.
    for i=2,#say do args[#args+1]=t.tools[say[i]] or say[i] end
    return t.says[say[1]]:format(table.unpack(args))
end
return Notes
