-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/skills.lua: the class skills on the game's four Burst buttons, data only. BUTTONS: the
-- SkillCommandTable row of each command BurstSkill1 to BurstSkill4 with its SkillAlias and SkillPriorityAlias as
-- shipped on build 26123051. OF: by class, the skill on button 1, 2 and 3. A button with none, button 4 always, keeps
-- EVE's own skill. A skill is a tool of classes.lua by its id, or vital_strike, which is a row of rows/list.lua alone.
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills={BUTTONS={
    {command='P_Eve_Sword_Burst_SpinAttack1_1',skill='None',priority='P_Eve_Sword_Burst_SpinAttack1_1'},
    {command='P_Eve_Sword_Burst_FinishAttack1_1',skill='None',priority='P_Eve_Sword_Burst_FinishAttack1_1'},
    {command='P_Eve_Sword_Burst_MeleeCombatBuff1_1',skill='P_Eve_Sword_Burst_MeleeCombatBuff1_1',priority='None'},
    {command='P_Eve_Sword_Burst_MassiveAttack1_1',skill='None',priority='P_Eve_Sword_Burst_MassiveAttack1_1'},
},OF={
    vitalist={'heal_pulse','vital_strike'},
    overseer={'mending_field','sentry'},
    exoguard={'shield_boost','brace'},
    mechanist={'barrier','beta_battery'},
    descender={'shockwave','ricochet'},
    lancer={'scanner','long_shot'},
    tachyon={'counter_window','surge'},
    splicer={'stasis','shield_breaker','slow_field'},
}}
-- The skills with no button. The wheel starts Second Wind.
Skills.PASSIVE={vitalist={'second_wind'}}
-- Every skill of a class: those of the buttons, then the passives.
function Skills.list(class)
    local out={table.unpack(Skills.OF[class])}
    for _,id in ipairs(Skills.PASSIVE[class] or {}) do out[#out+1]=id end
    return out
end
-- A skill's Burst and its cooldown. Every reader asks here.
function Skills.values(id) return Nodes[id].cost,Nodes[id].cooldown end
return Skills
