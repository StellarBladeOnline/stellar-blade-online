-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/classes.lua: the 8 classes in 4 pairs and their 16 tools, data only. A class: id (the word of the file
-- and of sbo class pick), pair (its heading on the class page), tools. A tool: id (its name in the classes words of
-- ui/text/), row (its EffectTable row, SBO's own; {a, b, c} where control lasts shorter on high tiers: one row a tier
-- band), cooldown in seconds, active (how long it runs in seconds, 0 for an instant one; {a, b, c} with the rows, on a
-- normal enemy), near (it needs an enemy within that many metres; nil: it needs none), lock (its row, or its three, on
-- the enemy EVE is locked on to, used while that one is within near; row takes the nearest), shot ({nearest, locked}:
-- the rows tools/use.lua asks in place of row and lock while its drone shot is on). The numbers are those before any
-- step (progress/steps.lua). cooldown is the wheel's.
-- The mending field is an actor of its own. Its row on EVE ends at once, so it is an instant tool.
local Classes={LIST={
    {id='vitalist',pair='healing',tools={
        {id='heal_pulse',row=9101001,cooldown=45,active=0}}},
    {id='overseer',pair='healing',tools={
        {id='mending_field',row=9101203,cooldown=60,active=0},
        {id='sentry',row=9101011,cooldown=45,active=12,near=15}}},
    {id='exoguard',pair='defense',tools={
        {id='shield_boost',row=9101021,cooldown=45,active=15},
        {id='brace',row=9101023,cooldown=40,active=8}}},
    {id='mechanist',pair='defense',tools={
        {id='beta_battery',row=9101031,cooldown=60,active=0},
        {id='barrier',row=9101032,cooldown=45,active=10}}},
    {id='descender',pair='attack',tools={
        {id='ricochet',row=9101041,cooldown=40,active=10},
        {id='shockwave',row=9101044,cooldown=30,active=0,near=6}}},
    {id='lancer',pair='attack',tools={
        {id='scanner',row=9101051,lock=9101055,cooldown=35,active=10,near=15},
        {id='long_shot',row=9101053,lock=9101056,shot={9101236,9101237},cooldown=35,active=1,near=40}}},
    {id='tachyon',pair='balanced',tools={
        {id='counter_window',row=9101061,cooldown=30,active=8},
        {id='surge',row=9101062,cooldown=60,active=10}}},
    {id='splicer',pair='balanced',tools={
        {id='stasis',row={9101071,9101072,9101073},lock={9101074,9101075,9101076},cooldown=45,active={4,3,2},
            near=15},
        {id='shield_breaker',row=9101091,cooldown=30,active=0,near=6},
        {id='slow_field',row={9101094,9101095,9101096},cooldown=50,active={8,6,4},near=9}}},
},BY={}}
for _,c in ipairs(Classes.LIST) do Classes.BY[c.id]=c end
-- Field dressing, the self-heal of every class but the Vitalist (passives/engine.lua). It is no tool: it starts by
-- itself once EVE has less than under percent of her max HP. Its row heals 10 % of max HP after 1, 2 and 3 s.
Classes.DRESSING={id='field_dressing',row=9101234,cooldown=180,active=3,under=30}
-- Whether the class with that id has it.
function Classes.dresses(id) return Classes.BY[id]~=nil and id~='vitalist' end
-- What the skills show. The game loads a show at its first use, which costs a frame gap in the fight. wiring.lua keeps
-- all of it loaded (core/keep.lua). Keep.get answers only for what was asked, so the clips and lights that the game
-- loads with EVE stand here too. Read in the game's paks, build 26123051.
-- First what the Mending field's effects (9101203 and the ones it starts) show: their shows and every asset those name.
-- Then the moves of the active skills of the Vitalist, the Exoguard, the Descender and the Tachyon: the show and the
-- glow that SBO copies for them, Blink strike's own three shows, the clips, the glow's materials (blue, red, gold and Surge's
-- gold; the green one comes with the glow) and the lights.
Classes.SHOWS={}
for folder,list in pairs({
    ['Art/Show/Item/']={'P_Item_Heal_Setup','P_Item_Heal_Idle','P_Item_Heal_Effect'},
    ['Art/FX/Enviroment/Interactive/Item/Grenade/HealGrenade/']={'NS_D_ItemSet_HealGrenade_01',
        'NS_D_ItemSet_HealGrenade_02','NS_D_HealGrenade_CoreLoop','NS_D_HealGrenade_Loop','NS_D_HealGrenade_Healing'},
    ['Sound/World/SE/Item/']={'SE_Item_HealGrenade_Idle_1_Cue','SE_Item_HealGrenade_Idle_Loop_1_Cue'},
    ['Sound/Character/SE/Common/']={'PC_Heal_effect_Cue'},
    ['Art/Item/Item_HealGrenade/']={'Item_HealGrenade_Setup','Item_HealGrenade_Anim'},
    ['Art/Show/Test/']={'T_Eve_Sword_Normal_TestBuff'},
    ['Art/Show/CH_P_EVE_01/Basic/']={'P_Eve_GunNikke_Potion'},
    ['Art/Show/CH_P_EVE_01/Skill/']={'P_Eve_Tachy_Normal_DashAttackCombo1','P_Eve_Sword_JustEvade_DashAttack1',
        'P_Eve_Sword_Normal_LightAttack6'},
    -- Heal pulse, Vital strike, Purge (also the end of Frenzy), Revive; Shield boost, Brace, Challenge, Guard slam;
    -- Shockwave, Ricochet, Drop strike, Frenzy; Counter window, Surge, Blink strike. Afterimage's is the next one.
    ['Art/Character/PC/CH_P_EVE_01/Animation/']={'P_Eve_Sword_Normal_Buff1','Eve_Sword_Beta_Absorption',
        'P_Eve_Sword_StanceBurst_E','P_Eve_Sword_StanceSB_S','Eve_Sword_DoubleParry_Start',
        'P_Eve_Sword_SuitNormal_SuperGuard_S','Proto_Battle_start','P_Eve_Sword_SlotNormal_ShieldCrush',
        'Proto_Sword_Chargeattack_01_end','Proto_Sword_Parryattack_01','P_Eve_Sword_SlotNormal_PushBackAttack2',
        'P_Eve_Sword_StanceBurst_S','P_Eve_Tachy_Skill_ParrySlash1_Parry','P_Eve_Sword_Beta_ChargeSlash_Charging',
        'P_Eve_Tachy_Normal_DashAttackCombo1'},
    ['DLC_2/Art/Character/Monster/CH_M_NA_961/Animation/']={'M_Scarlet_CounterMove'},
    ['Art/FX/Char/PC/Skill/BurstStance/']={'MI_A_ObjDecal_MassiveAtk_1','NS_A_PCBurstFinishImpact_Heavy'},
    ['Art/FX/Char/PC/Skill/Buff/']={'MI_A_ObjDecal_RimLight_01_3'},
    ['Art/FX/Char/PC/Common/ExMode/']={'MI_A_ObjDecal_ParryMode','MI_A_ObjDecal_TachyModeSkill',
        'NS_A_LightningForce'},
    ['Art/FX/Char/PC/Common/SkillFX/Lightning/']={'NS_A_LightningForce_radial'},
    ['Art/FX/Char/PC/Common/Cloth/']={'NS_A_ClothChange'},
    ['Art/FX/Char/PC/Skill/ChainStab/']={'NS_PC_ChainStab_Shadow_only'},
    ['Art/FX/Char/Monster/Crawler/']={'NS_A_CRW_RingDefault_2'},
    ['Art/FX/Char/Monster/Lion/']={'NS_Lion_RoarShockWv'},
    ['Art/FX/Char/Monster/Juggernaut/']={'NS_C_Juggernaut_ShockWv_02'}}) do
    for _,name in ipairs(list) do Classes.SHOWS[#Classes.SHOWS+1]='/Game/'..folder..name..'.'..name end
end
return Classes
