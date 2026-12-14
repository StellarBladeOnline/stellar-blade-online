-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The class tools' batch as native/src/fight/classes/classes_rows.h writes it, for core/enemy.lua's read-back: ROWS
-- {table, name, ID, checks}, each check {field, kind, value, changed} (core/enemy.lua's kinds). Every check is one
-- patch of the header and differs from the row's template, so reading it back proves the patch landed.
-- tests/lua/fight/classes/rows/list_test.lua checks that it says what the header writes. The header says what each row
-- is for. SPEED is its kStasisSpeed.
local L={SPEED=0.1}
local function row(tab,name,id,checks)
    for _,c in ipairs(checks) do c[4]=true end
    return {tab,'SBOClass_'..name,id,checks}
end
local function filter(...) return row('TargetFilterTable',...) end
local function effect(...) return row('EffectTable',...) end
-- The second wind's end: HP at 6 % or less, then its heal.
local WIND_END='{"checkActorStat":"ActorStatType_HP","checkActorStatCompare":"LessOrEqual",'
    ..'"CheckActorStatMaxRatePercent":true,"checkActorStatValue":6,"chainEffectAlias":"SBOClass_SecondWindHeal",'
    ..'"execChainEffect":true}'
-- The barrier's end: shots take nothing from EVE any more. Above that they would heal her.
local BARRIER_END='{"checkActorStat":"ActorStatType_RangeAttackDamageReductionRate","checkActorStatCompare":'
    ..'"GreaterOrEqual","checkActorStatValue":1}'
-- The mark's end: the enemy takes 85 % less damage or better (0.6 with the mark's own -0.25 in it).
local MARK_END='{"checkActorStat":"ActorStatType_FinalHPDamageReduceRate","checkActorStatCompare":"GreaterOrEqual",'
    ..'"checkActorStatValue":0.6}'
-- The slow field: enemies at half speed.
local SLOW_AREA='{"TargetFilterAlias":"Enemy_3DCircle","FadeInTime":0.2,"FadeOutTime":0.2,"TimeScaleValue":-50,'
    ..'"bApplyProjectile":false,"bApplyWorldObject":false}'
L.ROWS={
    filter('Area600',9101901,{{'FarDistance','f',600}}),
    filter('One1500',9101902,{{'bMultipleTargets','b',0},{'FarDistance','f',1500}}),
    filter('One4000',9101903,{{'FarDistance','f',4000}}),
    filter('Lock1500',9101904,{{'TargetType','e',9}}),
    filter('Lock4000',9101905,{{'TargetType','e',9}}),
    effect('HealPulse',9101001,{{'CalculationValue','f',35},{'ExpansionFromAcquisitionAlias1','n','None'},
        {'ExpansionType1','e',0},{'ExpansionValue1','s',''}}),
    effect('SecondWind',9101002,{{'StatType','e',107},{'StatCalculationType','e',4},{'CalculationValue','f',5},
        {'bStatRestore','b',1},{'LifeType','e',2},{'LifeTime','f',90},{'ConditionEnd1','s',WIND_END}}),
    effect('SecondWindHeal',9101003,{{'CalculationValue','f',45}}),
    effect('Sentry',9101011,{{'LifeTime','f',12},{'LoopIntervalTime','f',1},
        {'LoopTargetFilterAlias','n','SBOClass_One1500'},{'LoopTargetEffectAliasArray','N','SBOClass_SentryHit'},
        {'ActiveShowPath','s',''},{'ChainEffectAliasArray','N',''},{'bIgnoreTimeScale','b',0}}),
    effect('SentryHit',9101012,{{'CalculationValue','f',-0.5},{'StartDelayTime','f',0},
        {'TargetDeadType','n','None'}}),
    effect('ShieldUp',9101021,{{'CalculationValue','f',0.5},{'LifeTime','f',15},
        {'ActiveTargetEffectAliasArray','N','SBOClass_ShieldFill'}}),
    effect('ShieldFill',9101022,{{'CalculationValue','f',100},{'LifeTime','f',0.1},{'StartDelayTime','f',0.1}}),
    effect('Brace',9101023,{{'Flag','n','SBOClass_Brace'},{'CalculationValue','f',35},{'LifeType','e',2},
        {'LifeTime','f',8}}),
    effect('Battery',9101031,{{'Flag','n','None'},{'CalculationValue','f',300}}),
    effect('Barrier',9101032,{{'Flag','n','None'},{'CalculationValue','f',0.3},{'LifeType','e',2},{'LifeTime','f',10},
        {'bKeepPlayedShowWhenDeactive','b',0},{'ActiveShowPath','s',''},{'ConditionEnd1','s',BARRIER_END}}),
    effect('Ricochet',9101041,{{'LifeTime','f',10},{'StartDelayTime','f',0},
        {'ActiveShowPath','s','CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX'},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_RicochetArea'}}),
    effect('RicochetArea',9101042,{{'StatType','e',0},{'CalculationValue','f',0},{'bStatRestore','b',0},
        {'Overlap','e',2},{'LifeTime','f',0.4},{'ActiveTargetFilterAlias','n','SBOClass_Area600'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_RicochetHit'},{'ActiveShowPath','s',''}}),
    effect('RicochetHit',9101043,{{'CalculationValue','f',-0.35}}),
    effect('Shockwave',9101044,{{'LifeTime','f',0.1},
        {'ActiveTargetEffectAliasArray','N','SBOClass_ShockwaveHit|HitStun'}}),
    effect('ShockwaveHit',9101045,{{'CalculationValue','f',-2}}),
    effect('Scan',9101051,{{'ActiveTargetFilterAlias','n','SBOClass_One1500'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_Mark'}}),
    effect('Mark',9101052,{{'StatType','e',71},{'StatCalculationType','e',7},{'CalculationValue','f',-25},
        {'bStatRestore','b',1},{'LifeTime','f',10},{'ConditionEnd1','s',MARK_END}}),
    effect('LongShot',9101053,{{'StartDelayTime','f',1},{'ActiveTargetFilterAlias','n','SBOClass_One4000'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_LongShotHit'}}),
    effect('LongShotHit',9101054,{{'CalculationValue','f',-3}}),
    effect('ScanLock',9101055,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('LongShotLock',9101056,{{'ActiveTargetFilterAlias','n','SBOClass_Lock4000'}}),
    effect('Counter',9101061,{{'CalculationValue','f',0.1},{'LifeType','e',2},{'LifeTime','f',8}}),
    effect('Surge',9101062,{{'StatType','e',28},{'CalculationValue','f',0.15},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_SurgeHeal'}}),
    effect('SurgeHeal',9101063,{{'StatCalculationType','e',12},{'CalculationValue','f',1.5},{'Overlap','e',2},
        {'LifeTime','f',0.2},{'ActiveShowPath','s',''}}),
    effect('StasisA',9101071,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisA1|SBOClass_StasisA2|SBOClass_StasisA3'}}),
    effect('StasisB',9101072,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisB1|SBOClass_StasisB2|SBOClass_StasisB3'}}),
    effect('StasisC',9101073,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisC1|SBOClass_StasisC2|SBOClass_StasisC3'}}),
    effect('StasisALock',9101074,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisBLock',9101075,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisCLock',9101076,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisA1',9101081,{{'Flag','n','SBOClass_Stasis'},
        {'ConditionActive_CheckNoneEffectAliasArray','N','M_Common_PhaseChangeReady'},
        {'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3'},{'StatType','e',104},
        {'StatCalculationType','e',0},{'CalculationValue','f',L.SPEED-1},{'LifeType','e',2},
        {'LifeTime','f',4*L.SPEED},{'ActorState1','e',36}}),
    effect('StasisA2',9101082,{{'ConditionActive_CheckCharacterRankArray','N','Elite'},{'LifeTime','f',2.5*L.SPEED}}),
    effect('StasisA3',9101083,{{'ConditionActive_CheckCharacterRankArray','N','Boss'},{'LifeTime','f',1.5*L.SPEED}}),
    effect('StasisB1',9101084,{{'LifeTime','f',3*L.SPEED}}),
    effect('StasisB2',9101085,{{'LifeTime','f',1.9*L.SPEED}}),
    effect('StasisB3',9101086,{{'LifeTime','f',1.1*L.SPEED}}),
    effect('StasisC1',9101087,{{'LifeTime','f',2*L.SPEED}}),
    effect('StasisC2',9101088,{{'LifeTime','f',1.3*L.SPEED}}),
    effect('StasisC3',9101089,{{'LifeTime','f',0.8*L.SPEED}}),
    effect('Breaker',9101091,{{'ActiveTargetEffectAliasArray','N','SBOClass_BreakerHit|SBOClass_BreakerBoss'}}),
    effect('BreakerHit',9101092,{
        {'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3|Elite'},
        {'CalculationValue','f',-35}}),
    effect('BreakerBoss',9101093,{{'CalculationValue','f',-20}}),
    effect('SlowA',9101094,{{'LifeTime','f',8},
        {'ActiveShowPath','s','CH_P_EVE_01/Skill/P_Eve_Sword_Beta_SlowTime_FX'},{'ActionValue1','s',SLOW_AREA},
        {'bIgnoreTimeScale','b',1}}),
    effect('SlowB',9101095,{{'LifeTime','f',6}}),
    effect('SlowC',9101096,{{'LifeTime','f',4}}),
}
return L
