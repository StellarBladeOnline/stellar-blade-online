-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/skills.lua: the class skills on the game's four Burst buttons, data only. BUTTONS: the
-- SkillCommandTable row of each command BurstSkill1 to BurstSkill4 with its SkillAlias and SkillPriorityAlias as
-- shipped on build 26123051. OF: by class, the skill on button 1, 2 and 3. A button with none, button 4 always, keeps
-- EVE's own skill. A skill is a tool of classes.lua by its id, or vital_strike, which is a row of rows/list.lua alone.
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
local VALUES={ -- Burst, then the cooldown in seconds.
    heal_pulse={500,12},vital_strike={600,8},
    mending_field={600,15},sentry={500,12},
    shield_boost={500,18},brace={400,15},
    barrier={500,15},beta_battery={500,20},
    shockwave={500,8},ricochet={500,18},
    scanner={400,15},long_shot={600,10},
    counter_window={300,15},surge={600,20},
    stasis={500,15},shield_breaker={500,10},slow_field={600,18},
}
-- A skill's Burst and its cooldown. Every reader asks here.
function Skills.values(id) return table.unpack(VALUES[id]) end
return Skills
