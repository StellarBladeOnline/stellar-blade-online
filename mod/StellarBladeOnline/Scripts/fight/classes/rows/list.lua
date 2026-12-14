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
local function step(...) return row('SkillActiveStepTable',...) end
-- A Burst skill of EVE's made ours: its first step, no achievement, nothing she has to learn first. Its CoolTime and
-- UseEnergyAmount are not checked: they are for Lua to write into the live row.
local function skill(name,id,first,more)
    local checks={{'AchievementTags','N',''},{'FirstSkillActiveAlias','n',first},{'AcquisitionSkillAlias','n','None'}}
    for _,c in ipairs(more or {}) do checks[#checks+1]=c end
    return row('SkillTable',name,id,checks)
end
-- The second wind's end: HP at 6 % or less, then its heal, whose row's name it takes.
local WIND_END='{"checkActorStat":"ActorStatType_HP","checkActorStatCompare":"LessOrEqual",'
    ..'"CheckActorStatMaxRatePercent":true,"checkActorStatValue":6,"chainEffectAlias":"%s",'
    ..'"execChainEffect":true}'
-- The barrier's end: shots take nothing from EVE any more. Above that they would heal her.
local BARRIER_END='{"checkActorStat":"ActorStatType_RangeAttackDamageReductionRate","checkActorStatCompare":'
    ..'"GreaterOrEqual","checkActorStatValue":1}'
-- The mark's end: the enemy takes 85 % less damage or better (0.6 with the mark's own -0.25 in it, 0.5 with -0.35).
local MARK_END='{"checkActorStat":"ActorStatType_FinalHPDamageReduceRate","checkActorStatCompare":"GreaterOrEqual",'
    ..'"checkActorStatValue":%s}'
-- The slow field: enemies at half speed.
local SLOW_AREA='{"TargetFilterAlias":"Enemy_3DCircle","FadeInTime":0.2,"FadeOutTime":0.2,"TimeScaleValue":-50,'
    ..'"bApplyProjectile":false,"bApplyWorldObject":false}'
L.ROWS={
    filter('Area600',9101901,{{'FarDistance','f',600}}),
    filter('One1500',9101902,{{'bMultipleTargets','b',0},{'FarDistance','f',1500}}),
    filter('One4000',9101903,{{'FarDistance','f',4000}}),
    filter('Lock1500',9101904,{{'TargetType','e',9}}),
    filter('Lock4000',9101905,{{'TargetType','e',9}}),
    filter('Area900',9101906,{{'FarDistance','f',900}}),
    effect('HealPulse',9101001,{{'CalculationValue','f',35},{'ExpansionFromAcquisitionAlias1','n','None'},
        {'ExpansionType1','e',0},{'ExpansionValue1','s',''}}),
    effect('SecondWind',9101002,{{'StatType','e',107},{'StatCalculationType','e',4},{'CalculationValue','f',5},
        {'bStatRestore','b',1},{'LifeType','e',2},{'LifeTime','f',90},
        {'ConditionEnd1','s',WIND_END:format('SBOClass_SecondWindHeal')}}),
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
        {'bStatRestore','b',1},{'LifeTime','f',10},{'ConditionEnd1','s',MARK_END:format('0.6')}}),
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
    -- The class trees' rows (fight/classes/progress/nodes.lua).
    effect('HealSome',9101101,{{'CalculationValue','f',10}}),
    effect('ShieldSome',9101102,{{'CalculationValue','f',40}}),
    effect('BetaSome',9101103,{{'CalculationValue','f',100}}),
    effect('HealPulse2',9101111,{{'CalculationValue','f',45}}),
    effect('AfterGlow',9101112,{{'CalculationValue','f',15},{'StartDelayTime','f',5}}),
    effect('SecondWind2',9101113,{{'LifeTime','f',120}}),
    effect('SecondWindHeal3',9101114,{{'CalculationValue','f',60}}),
    effect('SecondWind3',9101115,{{'ConditionEnd1','s',WIND_END:format('SBOClass_SecondWindHeal3')}}),
    effect('SecondWindHeal4',9101116,{{'ActiveTargetEffectAliasArray','N','SBOClass_Brace'}}),
    effect('SecondWind4',9101117,{{'ConditionEnd1','s',WIND_END:format('SBOClass_SecondWindHeal4')}}),
    effect('Sentry2',9101121,{{'LifeTime','f',16}}),
    effect('SentryHit3',9101122,{{'CalculationValue','f',-0.7}}),
    effect('Sentry3',9101123,{{'LoopTargetEffectAliasArray','N','SBOClass_SentryHit3'}}),
    effect('Sentry4',9101124,{{'LoopIntervalTime','f',0.7}}),
    effect('ShieldUp2',9101131,{{'LifeTime','f',20}}),
    effect('ShieldUp3',9101132,{{'CalculationValue','f',0.75}}),
    effect('Brace2',9101133,{{'LifeTime','f',10}}),
    effect('Brace3',9101134,{{'CalculationValue','f',45}}),
    effect('Battery2',9101141,{{'CalculationValue','f',400}}),
    effect('Barrier2',9101142,{{'LifeTime','f',14}}),
    effect('Cover',9101143,{{'Flag','n','SBOClass_Cover'},{'CalculationValue','f',15},{'LifeTime','f',14}}),
    effect('Ricochet2',9101151,{{'LifeTime','f',14}}),
    effect('RicochetArea3',9101153,{{'ActiveTargetEffectAliasArray','N','SBOClass_SentryHit'}}),
    effect('Ricochet3',9101154,{{'ConditionChainSelfEffectAliasArray','N','SBOClass_RicochetArea3'}}),
    effect('ShockHit2',9101155,{{'CalculationValue','f',-2.6}}),
    effect('Shock2',9101156,{{'ActiveTargetEffectAliasArray','N','SBOClass_ShockHit2|HitStun'}}),
    effect('Shock3',9101157,{{'ActiveTargetFilterAlias','n','SBOClass_Area900'}}),
    effect('AttackUp',9101158,{
        {'CalculationValue','f',0.1},{'ActiveShowPath','s',''},{'ConditionChainSelfEffectAliasArray','N',''}}),
    effect('Mark2',9101161,{{'LifeTime','f',14}}),
    effect('Scan2',9101162,{{'ActiveTargetEffectAliasArray','N','SBOClass_Mark2'}}),
    effect('Mark3',9101163,{{'CalculationValue','f',-35},{'ConditionEnd1','s',MARK_END:format('0.5')}}),
    effect('Scan3',9101164,{{'ActiveTargetEffectAliasArray','N','SBOClass_Mark3'}}),
    effect('ShotHit2',9101165,{{'CalculationValue','f',-4}}),
    effect('Shot2',9101166,{{'ActiveTargetEffectAliasArray','N','SBOClass_ShotHit2'}}),
    effect('Shot3',9101167,{{'StartDelayTime','f',0.4}}),
    effect('Counter2',9101171,{{'LifeTime','f',11}}),
    effect('Counter3',9101172,{{'CalculationValue','f',0.14}}),
    effect('Surge2',9101173,{{'LifeTime','f',13}}),
    effect('Surge3',9101174,{{'CalculationValue','f',0.25}}),
    effect('SurgeHeal4',9101175,{{'CalculationValue','f',2}}),
    effect('Surge4',9101176,{{'ConditionChainSelfEffectAliasArray','N','SBOClass_SurgeHeal4'}}),
    effect('BreakerHit2',9101181,{{'CalculationValue','f',-45}}),
    effect('BreakerBoss2',9101182,{{'CalculationValue','f',-25}}),
    effect('Breaker2',9101183,{{'ActiveTargetEffectAliasArray','N','SBOClass_BreakerHit2|SBOClass_BreakerBoss2'}}),
    effect('Breaker3',9101184,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_BreakerHit2|SBOClass_BreakerBoss2|HitStun'}}),
    effect('Scan2Lock',9101191,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('Scan3Lock',9101192,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('Shot2Lock',9101193,{{'ActiveTargetFilterAlias','n','SBOClass_Lock4000'}}),
    effect('Shot3Lock',9101194,{{'ActiveTargetFilterAlias','n','SBOClass_Lock4000'}}),
    -- The Burst skills' rows.
    effect('VitalHeal',9101195,{{'CalculationValue','f',15}}),
    row('SkillResultTable','VitalHit',9102201,{{'ResultSelfCommonEffect','s','[{"Alias":"SBOClass_VitalHeal"}]'}}),
    step('BurstCast',9102101,{{'Duration','f',0.7},{'NextStepAlias','n','SBOClass_BurstFinish'}}),
    step('BurstFinish',9102102,{{'StartSelfEffect','s','[{"Alias":"UseSkill_Step", "Time":0.3}, '
        ..'{"Alias":"BlockMove_Step", "Time":0.3}, {"Alias":"BlockSkill_Step", "Time":0.3}]'}}),
    step('VitalCast',9102103,{{'NextStepAlias','n','SBOClass_VitalBlow'}}),
    step('VitalBlow',9102104,{{'SkillResultAlias','n','SBOClass_VitalHit'}}),
    skill('Burst1',9102001,'SBOClass_BurstCast'),
    skill('Burst2',9102002,'SBOClass_BurstCast'),
    skill('Burst3',9102003,'SBOClass_BurstCast'),
    skill('Burst4',9102004,'SBOClass_BurstCast'),
    skill('VitalStrike',9102005,'SBOClass_VitalCast',{{'AttackDamageRate','f',6},{'ShieldAttackDamageRate','f',6},
        {'ExpansionFromAcquisitionAlias1','n','None'},{'ExpansionType1','e',0},{'ExpansionValue1','s',''}}),
}
return L
