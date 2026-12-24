-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/skills.lua: the class skills on the game's four Burst buttons, data only. BUTTONS: the
-- SkillCommandTable row of each command BurstSkill1 to BurstSkill4 with its SkillAlias and SkillPriorityAlias as
-- shipped on build 26123051. OF: by class, the skills on the buttons 1 to 4. A button with none keeps EVE's own skill.
-- A skill is a tool of classes.lua by its id, or one with rows in rows/list.lua alone. progress/skill_nodes.lua has its
-- Burst, its cooldown and its steps.
local Skills={BUTTONS={
    {command='P_Eve_Sword_Burst_SpinAttack1_1',skill='None',priority='P_Eve_Sword_Burst_SpinAttack1_1'},
    {command='P_Eve_Sword_Burst_FinishAttack1_1',skill='None',priority='P_Eve_Sword_Burst_FinishAttack1_1'},
    {command='P_Eve_Sword_Burst_MeleeCombatBuff1_1',skill='P_Eve_Sword_Burst_MeleeCombatBuff1_1',priority='None'},
    {command='P_Eve_Sword_Burst_MassiveAttack1_1',skill='None',priority='P_Eve_Sword_Burst_MassiveAttack1_1'},
},OF={
    vitalist={'heal_pulse','vital_strike','purge','revive'},
    overseer={'mending_field','sentry'},
    exoguard={'shield_boost','brace','challenge','guard_slam'},
    mechanist={'barrier','beta_battery'},
    descender={'shockwave','ricochet','drop_strike','frenzy'},
    lancer={'scanner','long_shot'},
    tachyon={'counter_window','surge','blink_strike','afterimage'},
    splicer={'stasis','shield_breaker','slow_field'},
}}
-- ROW: the SkillTable row of a skill that has one of its own. Every other skill starts the row of its button,
-- SBOClass_Burst1 to 4. slots.lua writes the skill's first step into that row. CAST names it. A skill that is not there
-- has SBOClass_BurstCast.
Skills.ROW={vital_strike='SBOClass_VitalStrike',challenge='SBOClass_Challenge',
    guard_slam='SBOClass_GuardSlam',drop_strike='SBOClass_DropStrike',blink_strike='SBOClass_BlinkStrike'}
Skills.CAST={heal_pulse='SBOClass_PulseCast',purge='SBOClass_PurgeCast',revive='SBOClass_ReviveCast',
    shield_boost='SBOClass_ShieldBoostCast',brace='SBOClass_BraceCast',shockwave='SBOClass_ShockwaveCast',
    ricochet='SBOClass_RicochetCast',frenzy='SBOClass_FrenzyCast',counter_window='SBOClass_CounterCast',
    surge='SBOClass_SurgeCast',blink_strike='SBOClass_BlinkCast',afterimage='SBOClass_AfterCast'}
-- The skills with no button. passives/list.lua says what each does.
Skills.PASSIVE={vitalist={'second_wind','triage','good_timing','field_medic'},
    exoguard={'counter_plate','stand_together','last_plate','surrounded'},
    descender={'chain_reaction','executioner','momentum','blood_rush'},
    tachyon={'rhythm','quick_hands','flow','even_keel'}}
-- Every skill of a class: those of the buttons, then the passives.
function Skills.list(class)
    local out={table.unpack(Skills.OF[class])}
    for _,id in ipairs(Skills.PASSIVE[class] or {}) do out[#out+1]=id end
    return out
end
-- What the class screen and the class tree show: the SIDE active skills of a class, then its SIDE passive ones. One
-- that stands neither in OF nor in PASSIVE is not in the game yet: Skills.built says so.
Skills.SIDE=4
Skills.ALL={
    vitalist={'heal_pulse','vital_strike','purge','revive','second_wind','triage','good_timing','field_medic'},
    overseer={'mending_field','sentry','mending_drone','drone_strike',
        'remote_link','long_circuits','safe_distance','backup_drone'},
    exoguard={'shield_boost','brace','challenge','guard_slam','counter_plate','stand_together','last_plate','surrounded'},
    mechanist={'barrier','beta_battery','shock_mine','decoy','recycler','self_repair','spare_mine','live_wire'},
    descender={'shockwave','ricochet','drop_strike','frenzy','chain_reaction','executioner','momentum','blood_rush'},
    lancer={'scanner','long_shot','piercing_beam','disengage','far_sight','bounty','steady_hands','reload'},
    tachyon={'counter_window','surge','blink_strike','afterimage','rhythm','quick_hands','flow','even_keel'},
    splicer={'stasis','shield_breaker','slow_field','splice','weak_code','beta_blood','siphon','contagion'},
}
local built={}
for class in pairs(Skills.OF) do for _,id in ipairs(Skills.list(class)) do built[id]=true end end
function Skills.built(id) return built[id]==true end
return Skills
