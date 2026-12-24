-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The class skills' batch as native/src/fight/classes/classes_rows.h writes it, for core/enemy.lua's read-back: ROWS
-- {table, name, ID, checks}, each check {field, kind, value, changed} (core/enemy.lua's kinds). Every check is one
-- patch of the header and differs from the row's template, so reading it back proves the patch landed. A field that
-- progress/skill_nodes.lua names is not here, nor the CalculationValue of a give or a sum row of passives/list.lua:
-- live.lua writes them into the live row, so a read-back after a Lua reload would differ. Nor are the first step of
-- SBOClass_Burst1 to 4 and of SBOClass_BlinkStrike, which burst/slots.lua writes, and the fields of looks/list.lua,
-- which looks/shows.lua writes.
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
-- UseEnergyAmount are not checked: they are for Lua to write into the live row. first: nil where that is Lua's too.
local function skill(name,id,first,more)
    local checks={{'AchievementTags','N',''},{'AcquisitionSkillAlias','n','None'}}
    if first then table.insert(checks,2,{'FirstSkillActiveAlias','n',first}) end
    for _,c in ipairs(more or {}) do checks[#checks+1]=c end
    return row('SkillTable',name,id,checks)
end
-- The second wind's end: HP at 6 % or less, then its heal.
local WIND_END='{"checkActorStat":"ActorStatType_HP","checkActorStatCompare":"LessOrEqual",'
    ..'"CheckActorStatMaxRatePercent":true,"checkActorStatValue":6,"chainEffectAlias":"SBOClass_SecondWindHeal",'
    ..'"execChainEffect":true}'
-- The barrier's end: shots take nothing from EVE any more. Above that they would heal her.
local BARRIER_END='{"checkActorStat":"ActorStatType_RangeAttackDamageReductionRate","checkActorStatCompare":'
    ..'"GreaterOrEqual","checkActorStatValue":1}'
-- The mark's end: the stat reads 0.445 or more with the mark's own rate in it. Without the mark that is 70.5 % less
-- damage before any step and 89.5 % with all its steps (the header has the sum).
local MARK_END='{"checkActorStat":"ActorStatType_FinalHPDamageReduceRate","checkActorStatCompare":"GreaterOrEqual",'
    ..'"checkActorStatValue":0.445}'
-- A slow field: the filter of the enemies in it and what it adds to their speed in percent.
local SLOW_AREA='{"TargetFilterAlias":"%s","FadeInTime":0.2,"FadeOutTime":0.2,"TimeScaleValue":%d,'
    ..'"bApplyProjectile":false,"bApplyWorldObject":false}'
-- The mending field's actor as SB's healing grenade makes its own: 50 cm ahead on the ground, three at most.
local FIELD='{ "CharacterAlias":"SBOClass_Field", "bDamageShareWithOwner":false, "SpawnLocationType":0, '
    ..'"bDespawnWithOwner":false, "DrawDistance":10000, "SpawnLocation":"(X=50.000000,Y=0.000000,Z=0.000000)", '
    ..'"SpawnRotationType":1, "LimitCount":3, "bCheckBlocking":true, "bOnGround":true, '
    ..'"CheckGroundStartZOffset":100, "CheckGroundEndZOffset":-350, "DespawnDistanceToOwner":10000, '
    ..'"bDontDestroy":TRUE }'
-- The effects that keep an enemy out of EVE's grenades, then the one that says an enemy is taken already.
local NOT_PICKED='M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|'
    ..'Check_NotTargetItem_Skill|Check_NotTargetItem_Stance|SBOClass_Picked'
-- The same with the mark of an enemy that Blink Strike struck.
local NOT_BLINKED=NOT_PICKED:gsub('Picked$','BlinkMark')
-- What a step of Blink Strike starts on EVE, then what one of them starts besides.
local BLINK_START='[{"Alias":"UseSkill_Step"}, {"Alias":"BlockAction_Step"}, %s{"Alias":"AddHitDefense_BNSkill", '
    ..'"CalculationValue":2, "Time":0.9}, {"Alias":"SBOClass_BlinkCrit"}]'
-- What the cast of Afterimage starts on EVE: what every Burst cast starts, then Afterimage.
local AFTER_START='[{"Alias":"UseSkill_Step"}, {"Alias":"BlockAction_Step"}, {"Alias":"AddHitDefense_BNSkill", '
    ..'"CalculationValue":2, "Time":0.7}, {"Alias":"Check_LinkIgnore_Step"}, {"Alias":"SBOClass_Afterimage"}]'
-- What the cast of Purge starts on EVE: what every Burst cast starts, SB's get-up, then Purge.
local PURGE_START='[{"Alias":"UseSkill_Step"}, {"Alias":"BlockAction_Step"}, {"Alias":"AddHitDefense_BNSkill", '
    ..'"CalculationValue":2, "Time":0.7}, {"Alias":"Check_LinkIgnore_Step"}, {"Alias":"FastGetup", "Time":0.7}, '
    ..'{"Alias":"P_Eve_FastGetup_Dispel"}, {"Alias":"SBOClass_Purge"}]'
-- One of that item for EVE's bag.
local function bag(item) return '{"ItemAlias":"'..item..'", "RefillTime":0, "AddCount":1}' end
L.ROWS={
    filter('Area600',9101901,{{'FarDistance','f',600}}),
    filter('One1500',9101902,{{'bMultipleTargets','b',0},{'FarDistance','f',1500}}),
    filter('One4000',9101903,{}),
    filter('Lock1500',9101904,{{'TargetType','e',9}}),
    filter('Lock4000',9101905,{{'TargetType','e',9}}),
    -- The node steps' filters.
    filter('ShockFilter',9101911,{}),
    filter('RicochetFilter',9101912,{}),
    filter('BreakerFilter',9101913,{}),
    filter('FieldTarget',9101914,{}),
    filter('SlowArea',9101915,{}),
    filter('NextTarget',9101916,{{'CheckActiveNoneEffectAliasArray','N',NOT_PICKED},
        {'CheckActiveNoneEffectAliasArrayWhenEasyMode','N',NOT_PICKED}}),
    effect('HealPulse',9101001,{{'ExpansionFromAcquisitionAlias1','n','None'},
        {'ExpansionType1','e',0},{'ExpansionValue1','s',''}}),
    effect('SecondWind',9101002,{{'Flag','n','SBOClass_Passive'},{'StatType','e',107},{'StatCalculationType','e',4},
        {'CalculationValue','f',5},{'bStatRestore','b',1},{'ConditionEnd1','s',WIND_END}}),
    effect('SecondWindHeal',9101003,{{'LifeTime','f',0.5}}),
    effect('Sentry',9101011,{{'Overlap','e',1},
        {'LoopTargetFilterAlias','n','SBOClass_One1500'},{'LoopTargetEffectAliasArray','N','SBOClass_SentryHit'},
        {'ActiveShowPath','s',''},{'ChainEffectAliasArray','N',''},{'bIgnoreTimeScale','b',0}}),
    effect('SentryHit',9101012,{{'StartDelayTime','f',0},{'TargetDeadType','n','None'}}),
    effect('ShieldUp',9101021,{{'ActiveTargetEffectAliasArray','N','SBOClass_ShieldFill'}}),
    effect('ShieldFill',9101022,{{'CalculationValue','f',100},{'LifeTime','f',0.1},{'StartDelayTime','f',0.1}}),
    effect('Brace',9101023,{{'Flag','n','SBOClass_Brace'},{'LifeType','e',2}}),
    effect('Battery',9101031,{{'Flag','n','None'}}),
    effect('Barrier',9101032,{{'Flag','n','None'},{'CalculationValue','f',0.3},{'Overlap','e',1},{'LifeType','e',2},
        {'bKeepPlayedShowWhenDeactive','b',0},{'ActiveShowPath','s',''},{'ConditionEnd1','s',BARRIER_END}}),
    effect('Ricochet',9101041,{{'StartDelayTime','f',0},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_RicochetArea|SBOClass_RicochetHeal'}}),
    effect('RicochetArea',9101042,{{'StatType','e',0},{'CalculationValue','f',0},{'bStatRestore','b',0},
        {'Overlap','e',2},{'LifeTime','f',0.4},{'ActiveTargetFilterAlias','n','SBOClass_RicochetFilter'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_RicochetHit'},{'ActiveShowPath','s',''}}),
    effect('RicochetHit',9101043,{}),
    effect('Shockwave',9101044,{{'LifeTime','f',0.1},{'ActiveTargetFilterAlias','n','SBOClass_ShockFilter'},
        {'ActiveTargetEffectAliasArray','N',
            'SBOClass_ShockwaveHit|SBOClass_ShockStun|SBOClass_ShockStunElite|SBOClass_BossSway'}}),
    effect('ShockwaveHit',9101045,{}),
    effect('Scan',9101051,{{'ActiveTargetFilterAlias','n','SBOClass_One1500'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_Mark|SBOClass_Picked'}}),
    effect('Mark',9101052,{{'StatType','e',71},{'StatCalculationType','e',7},
        {'bStatRestore','b',1},{'ConditionEnd1','s',MARK_END}}),
    effect('LongShot',9101053,{{'ActiveTargetFilterAlias','n','SBOClass_One4000'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_LongShotHit'}}),
    effect('LongShotHit',9101054,{}),
    effect('ScanLock',9101055,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('LongShotLock',9101056,{{'ActiveTargetFilterAlias','n','SBOClass_Lock4000'}}),
    effect('Counter',9101061,{{'Overlap','e',1},{'LifeType','e',2}}),
    effect('Surge',9101062,{{'StatType','e',28},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_SurgeHeal'}}),
    effect('SurgeHeal',9101063,{{'StatCalculationType','e',12},{'Overlap','e',2},
        {'LifeTime','f',0.4},{'ActiveShowPath','s',''}}),
    effect('StasisA',9101071,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisA1|SBOClass_StasisA2|SBOClass_StasisA3|SBOClass_Picked'}}),
    effect('StasisB',9101072,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisB1|SBOClass_StasisB2|SBOClass_StasisB3|SBOClass_Picked'}}),
    effect('StasisC',9101073,{
        {'ActiveTargetEffectAliasArray','N','SBOClass_StasisC1|SBOClass_StasisC2|SBOClass_StasisC3|SBOClass_Picked'}}),
    effect('StasisALock',9101074,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisBLock',9101075,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisCLock',9101076,{{'ActiveTargetFilterAlias','n','SBOClass_Lock1500'}}),
    effect('StasisA1',9101081,{{'Flag','n','SBOClass_Stasis'},
        {'ConditionActive_CheckNoneEffectAliasArray','N','M_Common_PhaseChangeReady'},
        {'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3'},{'StatType','e',104},
        {'StatCalculationType','e',0},{'CalculationValue','f',L.SPEED-1},{'LifeType','e',2},
        {'ActorState1','e',36}}),
    effect('StasisA2',9101082,{{'ConditionActive_CheckCharacterRankArray','N','Elite'}}),
    effect('StasisA3',9101083,{{'ConditionActive_CheckCharacterRankArray','N','Boss'}}),
    effect('StasisB1',9101084,{}),
    effect('StasisB2',9101085,{}),
    effect('StasisB3',9101086,{}),
    effect('StasisC1',9101087,{}),
    effect('StasisC2',9101088,{}),
    effect('StasisC3',9101089,{}),
    effect('Breaker',9101091,{{'ActiveTargetFilterAlias','n','SBOClass_BreakerFilter'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_BreakerHit|SBOClass_BreakerBoss'}}),
    effect('BreakerHit',9101092,{
        {'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3|Elite'}}),
    effect('BreakerBoss',9101093,{}),
    effect('SlowA',9101094,{{'ActiveShowPath','s','CH_P_EVE_01/Skill/P_Eve_Sword_Beta_SlowTime_FX'},
        {'ActionValue1','s',SLOW_AREA:format('SBOClass_SlowArea',-50)},{'bIgnoreTimeScale','b',1}}),
    effect('SlowB',9101095,{}),
    effect('SlowC',9101096,{}),
    -- The node steps' rows (fight/classes/progress/skill_nodes.lua).
    effect('AfterGlow',9101112,{{'StartDelayTime','f',5}}),
    effect('Cover',9101143,{{'Flag','n','SBOClass_Cover'},{'Overlap','e',1}}),
    effect('PulseShield',9101201,{}),
    effect('StrikeShield',9101202,{{'Overlap','e',2},{'LifeTime','f',0.4}}),
    effect('Field',9101203,{{'ActionValue1','s',FIELD}}),
    effect('FieldSetup',9101204,{{'ChainEffectAliasArray','N','SBOClass_FieldArea'}}),
    effect('FieldArea',9101205,{{'LoopTargetFilterAlias','n','SBOClass_FieldTarget'},
        {'LoopTargetEffectAliasArray','N','SBOClass_FieldHeal|SBOClass_FieldCover'}}),
    effect('FieldHeal',9101206,{{'Overlap','e',2},{'LifeTime','f',0.4}}),
    effect('FieldCover',9101207,{{'Flag','n','SBOClass_FieldCover'},{'Overlap','e',1},{'LifeTime','f',0.75}}),
    effect('FieldShield',9101208,{}),
    effect('SentryTwo',9101209,{}),
    effect('ShieldAgain',9101210,{{'StartDelayTime','f',8}}),
    effect('ShieldFlow',9101211,{{'LoopTargetFilterAlias','n','Self'},
        {'LoopTargetEffectAliasArray','N','SBOClass_ShieldDrip'}}),
    effect('ShieldDrip',9101212,{{'StartDelayTime','f',0}}),
    effect('BraceShield',9101213,{}),
    effect('BraceAttack',9101214,{{'ActiveShowPath','s',''},{'ConditionChainSelfEffectAliasArray','N',''}}),
    effect('BarrierShield',9101215,{}),
    effect('BarrierSlow',9101216,{{'ActiveShowPath','s',''},
        {'ActionValue1','s',SLOW_AREA:format('SBOClass_Area600',-30)}}),
    effect('BatteryHeal',9101217,{}),
    effect('BatteryShield',9101218,{}),
    effect('ShockAgain',9101219,{{'StartDelayTime','f',2},
        {'ActiveTargetEffectAliasArray','N','SBOClass_ShockAgainHit'}}),
    effect('ShockAgainHit',9101220,{}),
    effect('RicochetHeal',9101221,{}),
    effect('ScanNext',9101222,{{'StartDelayTime','f',0.1},{'ActiveTargetFilterAlias','n','SBOClass_NextTarget'}}),
    effect('SurgeShield',9101223,{}),
    effect('StasisBeta',9101224,{}),
    effect('StasisNextA',9101225,{{'StartDelayTime','f',0.1},{'ActiveTargetFilterAlias','n','SBOClass_NextTarget'}}),
    effect('StasisNextB',9101226,{{'StartDelayTime','f',0.1},{'ActiveTargetFilterAlias','n','SBOClass_NextTarget'}}),
    effect('StasisNextC',9101227,{{'StartDelayTime','f',0.1},{'ActiveTargetFilterAlias','n','SBOClass_NextTarget'}}),
    effect('BreakerShield',9101228,{}),
    effect('BreakerStunArea',9101229,{{'ActiveTargetFilterAlias','n','SBOClass_BreakerFilter'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_BreakerStun|SBOClass_BreakerStunElite'}}),
    effect('BreakerStun',9101230,{{'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3'}}),
    effect('BreakerStunElite',9101231,{{'ConditionActive_CheckCharacterRankArray','N','Elite'}}),
    effect('SlowHeal',9101232,{}),
    effect('Picked',9101233,{{'Overlap','e',1},{'LifeTime','f',0.25},{'ActiveTargetFilterAlias','n','Self'},
        {'ActiveTargetEffectAliasArray','N',''}}),
    -- The Burst skills' rows.
    effect('VitalHeal',9101195,{}),
    row('SkillResultTable','VitalHit',9102201,{{'ResultSelfCommonEffect','s','[{"Alias":"SBOClass_VitalHeal"}, '
        ..'{"Alias":"SBOClass_StrikeShield"}]'}}),
    step('BurstCast',9102101,{{'Duration','f',0.7},{'NextStepAlias','n','SBOClass_BurstFinish'}}),
    step('BurstFinish',9102102,{{'StartSelfEffect','s','[{"Alias":"UseSkill_Step", "Time":0.3}, '
        ..'{"Alias":"BlockMove_Step", "Time":0.3}, {"Alias":"BlockSkill_Step", "Time":0.3}]'}}),
    step('VitalCast',9102103,{{'NextStepAlias','n','SBOClass_VitalBlow'}}),
    step('VitalBlow',9102104,{{'NextStepAlias','n','SBOClass_BurstFinish'},
        {'SkillResultAlias','n','SBOClass_VitalHit'}}),
    skill('Burst1',9102001),
    skill('Burst2',9102002),
    skill('Burst3',9102003),
    skill('Burst4',9102004),
    skill('VitalStrike',9102005,'SBOClass_VitalCast',{
        {'ExpansionFromAcquisitionAlias1','n','None'},{'ExpansionType1','e',0},{'ExpansionValue1','s',''}}),
    -- The actor of the mending field.
    row('CharacterTable','Field',9102301,{
        {'DefaultEffectArray','N','SBOClass_FieldSetup|Off_Hud|Item_Check|DisableRuleMoveBlockArea'}}),
    -- Field dressing (fight/classes/passives/engine.lua).
    effect('Dressing',9101234,{{'LifeTime','f',3.5},{'LoopTargetEffectAliasArray','N','SBOClass_DressingHeal'}}),
    effect('DressingHeal',9101235,{{'CalculationValue','f',10}}),
    -- Long Shot's drone shot (tools/use.lua): the missile of EVE's drone gun flies to the enemy, its hit deals
    -- LongShotHit.
    effect('DroneShot',9101236,{{'ActiveTargetEffectAliasArray','N',''},
        {'ActiveProjectileTargetFilterAlias','n','SBOClass_One4000'},
        {'ActiveProjectileAlias','n','SBOClass_DroneMissile'}}),
    effect('DroneShotLock',9101237,{{'ActiveTargetFilterAlias','n','SBOClass_Lock4000'},
        {'ActiveProjectileTargetFilterAlias','n','SBOClass_Lock4000'}}),
    row('SkillResultTable','DroneShotHit',9102202,{{'ResultSelfCommonEffect','s',''},
        {'ResultTargetCommonEffect','s','[{"Alias":"SBOClass_LongShotHit"}, {"Alias":"M_Common_HitProjectileCheck"}]'},
        {'ResultSelfWeakpointHitEffect','s',''}}),
    row('ProjectileTable','DroneMissile',9102401,{{'SkillResultAliasWhenProjectileHit','n','SBOClass_DroneShotHit'}}),
    -- The passives (fight/classes/passives/). A holder on EVE and the marker it starts: a kill, a hit, a hit taken.
    effect('OnKill',9101300,{{'Flag','n','SBOClass_Passive'},{'StartDelayTime','f',0},{'ConditionChainType','e',5},
        {'ConditionChainSelfEffectAliasArray','N',''},{'ConditionChainTargetEffectAliasArray','N','SBOClass_KillTag'}}),
    effect('Killed',9101301,{{'Overlap','e',0},{'LifeTime','f',0.5}}),
    effect('OnHit',9101302,{{'ConditionChainType','e',1},{'ConditionChainSelfEffectAliasArray','N','SBOClass_Struck'},
        {'ConditionChainTargetEffectAliasArray','N','SBOClass_EliteTag'}}),
    effect('Struck',9101303,{{'Overlap','e',2},{'LifeTime','f',0.4}}),
    effect('OnHurt',9101304,{{'ConditionChainType','e',2},{'ConditionChainSelfEffectAliasArray','N','SBOClass_Hurt'},
        {'ConditionChainTargetEffectAliasArray','N',''}}),
    effect('Hurt',9101305,{{'Overlap','e',2},{'LifeTime','f',0.4}}),
    -- What a passive gives once (passives/give.lua).
    effect('GiveHeal',9101306,{{'Overlap','e',0},{'LifeTime','f',0.1}}),
    effect('GiveShield',9101307,{{'StartDelayTime','f',0}}),
    effect('GiveBurst',9101308,{}),
    effect('GiveBeta',9101309,{}),
    -- What the passives add up to while they last (passives/engine.lua).
    effect('Guard',9101310,{{'Flag','n','SBOClass_Guard'},{'Overlap','e',1}}),
    effect('Power',9101311,{{'Flag','n','SBOClass_Power'},{'Overlap','e',1}}),
    effect('PowerGun',9101312,{{'Flag','n','SBOClass_PowerGun'},{'Overlap','e',1}}),
    effect('Speed',9101313,{{'Flag','n','SBOClass_Speed'},{'LifeType','e',3},{'LifeTime','f',0}}),
    -- On an elite or a boss that EVE hit: its death says so. Then the row that ends the passives' rows.
    effect('EliteTag',9101314,{{'ConditionActive_CheckCharacterRankArray','N','Elite|Boss'},{'Overlap','e',2},
        {'LifeTime','f',60},{'ConditionChainType','e',6},
        {'ConditionChainTargetEffectAliasArray','N','SBOClass_KilledElite'}}),
    -- On whatever with a rank EVE killed: an armour plate or a barrel that breaks is no kill.
    effect('KillTag',9101319,{
        {'ConditionActive_CheckCharacterRankArray','N','Animal|Normal1|Normal2|Normal3|Elite|Boss'},{'Overlap','e',0},{'LifeTime','f',0.5},{'bPlayOnDead','b',1},{'ConditionChainType','e',6},
        {'ConditionChainTargetEffectAliasArray','N','SBOClass_Killed'}}),
    effect('KilledElite',9101315,{{'Overlap','e',0},{'LifeTime','f',0.5}}),
    effect('PassiveEnd',9101316,{
        {'DispelFlagsArray','N','SBOClass_Passive|SBOClass_Guard|SBOClass_Power|SBOClass_PowerGun|SBOClass_Speed|'
            ..'SBOClass_HealUp'}}),
    -- Heal Pulse: the lifeline of its last step and what keeps it from coming again, then its cast.
    effect('Lifeline',9101320,{{'Flag','n','SBOClass_Lifeline'},
        {'ConditionActive_CheckNoneEffectAliasArray','N','SBOClass_LifelineRest'},{'LifeTime','f',5},
        {'ActiveTargetEffectAliasArray','N','SBOClass_LifelineRest'}}),
    effect('LifelineRest',9101321,{{'Overlap','e',2},{'LifeTime','f',60}}),
    step('PulseCast',9102110,{}),
    -- Purge: what it ends and the damage it cuts, the heal and the guard of its nodes, its cast, then its price.
    effect('Purge',9101324,{{'Flag','n','SBOClass_Purge'},{'DispelFlagsArray','N',
        'SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|SBOClass_HarmHunch|SBOClass_HarmStun'},
        {'Overlap','e',1}}),
    effect('PurgeHeal',9101325,{{'bKeepPlayedShowWhenDeactive','b',1},
        {'ActiveShowPath','s','Item/P_Item_Heal_Effect'}}),
    effect('PurgeGuard',9101326,{{'Flag','n','SBOClass_PurgeGuard'},{'StatType','e',37},{'CalculationValue','f',3},
        {'bStatRestore','b',1},{'Overlap','e',1}}),
    step('PurgeCast',9102111,{{'StartSelfEffect','s',PURGE_START}}),
    effect('PurgePrice',9101327,{{'CalculationValue','f',-400}}),
    -- Revive: its six heals, the heal at once and the cover of its nodes, then its cast.
    effect('Revive',9101328,{{'LoopTargetEffectAliasArray','N','SBOClass_ReviveHeal'}}),
    effect('ReviveHeal',9101329,{}),
    effect('ReviveNow',9101330,{}),
    effect('ReviveCover',9101331,{{'Flag','n','SBOClass_ReviveCover'},{'LifeTime','f',6}}),
    step('ReviveCast',9102112,{}),
    -- Triage: how much stronger her heals are.
    effect('HealUp',9101323,{{'Flag','n','SBOClass_HealUp'},{'StatType','e',114},{'StatCalculationType','e',0}}),
    -- Field Medic: what Purge ends, ended by a potion, then the potion of each kind put back into her bag.
    effect('Cleanse',9101322,{{'DispelFlagsArray','N',
        'SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|SBOClass_HarmHunch|SBOClass_HarmStun'}}),
    effect('PotionBack',9101332,{{'LifeTime','f',0.1},{'ActionValue1','s',bag('HP_Potion')}}),
    effect('SmallBack',9101333,{{'ActionValue1','s',bag('HP_Potion_Small')}}),
    effect('TumblerBack',9101334,{{'ActionValue1','s',bag('Recovery_HP_Potion')}}),
    step('ShieldBoostCast',9102120,{}), -- Shield Boost's cast.
    -- Brace's cast and the steady stand of its mastery.
    step('BraceCast',9102121,{{'Duration','f',0.6}}),
    effect('BraceSteady',9101389,{{'Flag','n','SBOClass_BraceSteady'},{'LifeType','e',2},
        {'ImmuneEffectGroupArray','N','Airborne|Down|Groggy|KnockBack|KnockDown|WallHit|Stun|HitAir'}}),
    -- Challenge: whom it takes, what the enemies and EVE get, its two steps, its hit, then the skill.
    filter('DareFilter',9101925,{}),
    effect('Dare',9101380,{{'Flag','n','SBOClass_Dare'},{'Overlap','e',1},{'bAggroToConstructorActor','b',1}}),
    effect('DareGuard',9101381,{{'Flag','n','SBOClass_DareGuard'},{'Overlap','e',1}}),
    effect('DareFill',9101382,{{'StartDelayTime','f',0}}),
    effect('DareMark',9101383,{{'Flag','n','SBOClass_Marked'},{'ActorState1','e',0}}),
    step('DareCast',9102122,{{'NextStepAlias','n','SBOClass_DareBlow'}}),
    step('DareBlow',9102123,{{'SkillResultAlias','n','SBOClass_DareHit'},
        {'OverrideTargetFilterAlias','n','SBOClass_DareFilter'}}),
    row('SkillResultTable','DareHit',9102220,{
        {'ResultSelfCommonEffect','s','[{"Alias":"SBOClass_DareGuard"}, {"Alias":"SBOClass_DareFill"}]'},
        {'ResultTargetCommonEffect','s','[{"Alias":"SBOClass_Dare"}, {"Alias":"SBOClass_DareMark"}]'}}),
    row('SkillTable','Challenge',9102020,{{'FirstSkillActiveAlias','n','SBOClass_DareCast'}}),
    -- Guard Slam: whom it hits, the shield of the first four enemies, the balance, its two steps, its hit, the skill.
    filter('SlamFilter',9101926,{}),
    effect('Slam1',9101384,{}),
    effect('Slam2',9101385,{{'ConditionActive_CheckEffectAliasArray','N','SBOClass_Slam1'}}),
    effect('Slam3',9101386,{{'ConditionActive_CheckEffectAliasArray','N','SBOClass_Slam2'}}),
    effect('Slam4',9101387,{{'ConditionActive_CheckEffectAliasArray','N','SBOClass_Slam3'}}),
    effect('SlamBalance',9101388,{{'LifeTime','f',10},{'ActiveTargetEffectAliasArray','N',''}}),
    step('SlamCast',9102124,{{'NextStepAlias','n','SBOClass_SlamBlow'}}),
    step('SlamBlow',9102125,{{'SkillResultAlias','n','SBOClass_SlamHit'},
        {'OverrideTargetFilterAlias','n','SBOClass_SlamFilter'}}),
    row('SkillResultTable','SlamHit',9102221,{
        {'ResultSelfCommonEffect','s','[{"Alias":"SBOClass_Slam4"}, {"Alias":"SBOClass_Slam3"}, '
            ..'{"Alias":"SBOClass_Slam2"}, {"Alias":"SBOClass_Slam1"}]'},
        {'ResultTargetCommonEffect','s','[{"Alias":"DisableDeadSkill_Lurker"}, {"Alias":"SkillDamage_Eve"}, '
            ..'{"Alias":"SBOClass_SlamBalance"}]'},
        {'HitLevelResultTargetCommonEffect','s','[{"Alias":"HitStun", "Time":1}, '
            ..'{"Alias":"KnockDownBackward", "startDelayTime":0.05}, '
            ..'{"Alias":"KnockDownForward", "startDelayTime":0.05}]'}}),
    row('SkillTable','GuardSlam',9102021,{{'FirstSkillActiveAlias','n','SBOClass_SlamCast'}}),
    -- Counter Plate: less damage from the next hit, then what ends that after the hit.
    effect('Riposte',9101390,{{'Flag','n','SBOClass_Riposte'},{'Overlap','e',1},{'LifeTime','f',5},
        {'ConditionChainType','e',2},{'ConditionChainSelfEffectAliasArray','N','SBOClass_RiposteEnd'}}),
    effect('RiposteEnd',9101391,{{'DispelFlagsArray','N','SBOClass_Riposte'},{'Overlap','e',2},
        {'StartDelayTime','f',0.1}}),
    -- Last Plate: the blast, then what its node adds: the stuns and the balance of a boss.
    effect('PlateBlast',9101392,{{'ActiveTargetFilterAlias','n','SBOClass_Area600'},{'ActiveTargetEffectAliasArray','N',
        'Item_GrenadeAreaEffect_BlockSkill_ForKnockBack|Item_P_GrenadeAreaKnockBack'}}),
    effect('PlateStunArea',9101393,{{'ActiveTargetFilterAlias','n','SBOClass_Area600'},{'ActiveTargetEffectAliasArray',
        'N','SBOClass_PlateStun|SBOClass_PlateStunElite|SBOClass_PlateBoss'}}),
    effect('PlateStun',9101394,{}),
    effect('PlateStunElite',9101395,{}),
    effect('PlateBoss',9101396,{{'ConditionActive_CheckNoneEffectAliasArray','N','SBOClass_SlamBalance'},
        {'ConditionActive_CheckCharacterRankArray','N','Boss'},{'LifeTime','f',0.1}}),
    -- Shockwave: a boss's balance, the stuns, then what every third one adds with its balance, then its cast.
    effect('BossSway',9101318,{{'ConditionActive_CheckCharacterRankArray','N','Boss'},{'CalculationValue','f',-1},
        {'Overlap','e',2},{'LifeTime','f',5},{'bAggroToConstructorActor','b',0}}),
    effect('ShockStun',9101440,{{'LifeTime','f',1.5}}),
    effect('ShockStunElite',9101441,{{'LifeTime','f',0.75}}),
    effect('CataclysmSway',9101442,{{'CalculationValue','f',-2},{'Overlap','e',2},{'bAggroToConstructorActor','b',0}}),
    effect('Cataclysm',9101443,{{'ActiveTargetEffectAliasArray','N','SBOClass_ShockwaveHit|SBOClass_CataclysmSway'}}),
    step('ShockwaveCast',9102150,{}),
    -- Ricochet's second jump with its heal, then its cast.
    effect('RicochetStorm',9101444,{{'ActiveShowPath','s',''},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_RicochetAgain|SBOClass_RicochetAgainHeal'}}),
    effect('RicochetAgain',9101445,{{'LifeTime','f',0.2},{'StartDelayTime','f',0.2}}),
    effect('RicochetAgainHeal',9101446,{}),
    step('RicochetCast',9102151,{}),
    -- Drop Strike: its enemy and whom it hits, the shield, the stuns, what the last node adds, its glow, its three
    -- steps, its hit, the skill.
    filter('DropNear',9101931,{{'FarDistance','f',1000}}),
    filter('DropLock',9101932,{{'FarDistance','f',1000}}),
    filter('DropArea',9101933,{{'FarDistance','f',300}}),
    effect('DropBreak',9101447,{}),
    effect('DropBreakBoss',9101448,{}),
    effect('DropStun',9101449,{}),
    effect('DropStunElite',9101450,{}),
    effect('DropStunning',9101451,{{'LifeTime','f',1.2},{'ConditionChainType','e',1},
        {'ConditionChainTargetEffectAliasArray','N','SBOClass_DropStun|SBOClass_DropStunElite|SBOClass_BossSway'}}),
    effect('MeteorHit',9101452,{{'ConditionActive_CheckCharacterRankArray','N','Elite|Boss'}}),
    effect('DropMeteor',9101453,{{'ConditionChainTargetEffectAliasArray','N','SBOClass_MeteorHit'}}),
    effect('DropGlow',9101466,{{'LifeTime','f',0.6}}),
    step('DropRise',9102153,{{'Duration','f',0.57},{'NextStepAlias','n','SBOClass_DropDive'},
        {'SelfMoveAliasArray','N','P_Eve_Sword_Burst_FinishAttack1_1_Move1'}}),
    step('DropDive',9102154,{{'Duration','f',0.2},{'NextStepAlias','n','SBOClass_DropBlow'}}),
    step('DropBlow',9102155,{{'NextStepAlias','n','SBOClass_BurstFinish'},{'SkillResultAlias','n','SBOClass_DropHit'},
        {'OverrideTargetFilterAlias','n','SBOClass_DropArea'}}),
    row('SkillResultTable','DropHit',9102250,{{'ResultSelfCommonEffect','s',''},
        {'ResultTargetCommonEffect','s','[{"Alias":"SBOClass_DropBreak"}, {"Alias":"SBOClass_DropBreakBoss"}, '
            ..'{"Alias":"SkillDamage_Eve"}]'},
        {'ResultSelfCriticalEffect','s',''}}),
    row('SkillTable','DropStrike',9102050,{{'bCheckTargetExists','b',1},{'TargetFilterAlias','n','SBOClass_DropNear'},
        {'LockOnOverrideTargetFilterAlias','n','SBOClass_DropLock'},{'FirstSkillActiveAlias','n','SBOClass_DropRise'}}),
    -- Frenzy: a stack, its heal, what a hit starts, the end of the stacks, the skill, the same after a kill, its cast
    -- and the step for the second clip.
    effect('FrenzyStack',9101454,{{'Flag','n','SBOClass_FrenzyStack'},{'OverlapCount','i',10},{'LifeType','e',2},
        {'LifeTime','f',10}}),
    effect('FrenzyHeal',9101455,{}),
    effect('FrenzyHit',9101456,{{'Overlap','e',2},{'LifeTime','f',0.4},
        {'ActiveTargetEffectAliasArray','N','SBOClass_FrenzyStack|SBOClass_FrenzyHeal'}}),
    effect('FrenzyEnd',9101457,{{'DispelFlagsArray','N','SBOClass_FrenzyStack'}}),
    effect('Frenzy',9101458,{{'Flag','n','SBOClass_Frenzy'},{'ChainEffectAliasArray','N','SBOClass_FrenzyEnd'},
        {'ConditionChainType','e',1},{'ConditionChainSelfEffectAliasArray','N','SBOClass_FrenzyHit'}}),
    effect('FrenzyMore',9101459,{{'ActiveShowPath','s',''}}),
    step('FrenzyCast',9102152,{{'NextStepAlias','n','SBOClass_FrenzyRise'}}),
    step('FrenzyRise',9102156,{{'Duration','f',1}}),
    -- Executioner: the mark on an enemy low on HP, the holder on EVE.
    effect('ExecutionerMark',9101460,{{'Flag','n','SBOClass_Marked'},{'ConditionActive_ActorStat1','e',1},
        {'ConditionActive_ActorStatCheck1','e',2},{'ConditionActive_CheckNoneEffectAliasArray','N',
            'M_Common_PhaseChangeReady|FinalHPDamageReduceRate090_Skill|FinalHPDamageReduceRate090_Step|'
            ..'FinalHPDamageReduceRate090_Infinite|FinalHPDamageReduceRate100_Skill|FinalHPDamageReduceRate100_Step|'
            ..'FinalHPDamageReduceRate100_Infinite|M_Crawler_DamageReduceHP|M_Tachy_DamageReduceHP'},
        {'LifeTime','f',0.5},{'ActorState1','e',0}}),
    effect('Executioner',9101461,{{'ConditionChainSelfEffectAliasArray','N',''},
        {'ConditionChainTargetEffectAliasArray','N','SBOClass_ExecutionerMark'}}),
    -- Momentum: its end at a hit, the skill, the end of the first of two hits, the skill for two hits.
    effect('MomentumSpent',9101462,{{'DispelFlagsArray','N','SBOClass_Momentum'},{'Overlap','e',2},
        {'StartDelayTime','f',0.1}}),
    effect('Momentum',9101463,{{'Flag','n','SBOClass_Momentum'},{'Overlap','e',1},{'LifeType','e',2},
        {'ConditionChainType','e',1},{'ConditionChainSelfEffectAliasArray','N','SBOClass_MomentumSpent'}}),
    effect('MomentumNext',9101464,{{'DispelFlagsArray','N','SBOClass_MomentumTwo'},
        {'ActiveTargetEffectAliasArray','N','SBOClass_Momentum'}}),
    effect('MomentumTwo',9101465,{{'Flag','n','SBOClass_MomentumTwo'},{'DispelFlagsArray','N','SBOClass_Momentum'},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_MomentumNext'}}),
    -- Counter Window: a strike with the light of a sword's hit, the balance of a parry, its strike, the results of a
    -- perfect parry and a perfect dodge, its cast.
    effect('AfterStrike',9101508,{{'Overlap','e',2},{'LifeTime','f',0.4},
        {'ActiveShowPath','s','Hit/Result_Hit_Stand_Sword_StrongAttack_NoAnim'}}),
    effect('CounterBalance',9101511,{}),
    effect('CounterStrike',9101512,{}),
    row('SkillResultTable','ParryResult',9102240,{{'ResultTargetCommonEffect','s',
        '[{"Alias":"P_Eve_SkillTree_JustParry_StaminaDamage", "CalculationValue":-1}, '
            ..'{"Alias":"SBOClass_CounterBalance"}, {"Alias":"SBOClass_CounterStrike"}]'}}),
    row('SkillResultTable','DodgeResult',9102241,{{'ResultTargetCommonEffect','s',
        '[{"Alias":"P_Eve_SkillTree_JustParry_StaminaDamage", "CalculationValue":-1}]'}}),
    step('CounterCast',9102160,{}),
    -- Surge: its attack speed, its cast.
    effect('SurgeSpeed',9101513,{{'Flag','n','SBOClass_SurgeSpeed'}}),
    step('SurgeCast',9102161,{}),
    -- Blink Strike: its enemy, the next one of the mastery, the one struck already, that mark, the crits, its steps, its
    -- hit, the skill.
    filter('BlinkFilter',9101940,{}),
    filter('BlinkLock',9101941,{}),
    filter('BlinkNext',9101942,{{'CheckActiveNoneEffectAliasArray','N',NOT_BLINKED},
        {'CheckActiveNoneEffectAliasArrayWhenEasyMode','N',NOT_BLINKED}}),
    filter('BlinkLone',9101943,{{'FarDistance','f',500},{'CheckActiveEffectAliasArray','N','SBOClass_BlinkMark'},
        {'CheckActiveEffectAliasArrayWhenEasyMode','N','SBOClass_BlinkMark'}}),
    effect('BlinkMark',9101509,{{'LifeTime','f',1.5}}),
    effect('BlinkCrit',9101510,{{'StatType','e',38}}),
    step('BlinkCast',9102163,{{'NextStepAlias','n','SBOClass_BlinkHit'},{'StartSelfEffect','s',BLINK_START:format('')},
        {'StartTargetEffect','s','[{"Alias":"Check_EveSkill"}, {"Alias":"SBOClass_BlinkMark"}]'},{'CanCutoff','b',0}}),
    step('BlinkVanish',9102164,{{'Duration','f',0.3},{'NextStepAlias','n','SBOClass_BlinkBehind'},
        {'StartSelfEffect','s',BLINK_START:format('{"Alias":"DisableLockOnControl_Skill"}, ')},
        {'SelfMoveAliasArray','N',''}}),
    step('BlinkBehind',9102165,{{'Duration','f',0.45},{'NextStepAlias','n','SBOClass_BlinkHit'},
        {'SelfMoveAliasArray','N','P_Eve_Sword_Normal_FlashBehindAttack1_Move2'},{'ShowPath','n','None'}}),
    step('BlinkHit',9102166,{{'NextStepAlias','n','SBOClass_BurstFinish'},
        {'NextStepCheckEffectArray','s','[{"Effect":"SBOClass_BlinkMark","NextStepAlias":"SBOClass_BlinkNext2",'
            ..'"bCheckTarget":0,"bHit":1,"bParry":0,"bJustParry":0}]'},
        {'SkillResultAlias','n','SBOClass_BlinkResult'}}),
    step('BlinkNext2',9102167,{{'NextStepAlias','n','SBOClass_BlinkHit2'},
        {'NextStepAliasWhenNoTarget','n','SBOClass_BlinkLone2'},{'StartSelfEffect','s',BLINK_START:format('')},
        {'OverrideTargetFilterAlias','n','SBOClass_BlinkNext'},{'ConditionEnd1','s',''}}),
    step('BlinkHit2',9102168,{{'NextStepAlias','n','SBOClass_BlinkNext3'},{'NextStepCheckEffectArray','s',''},
        {'OverrideTargetFilterAlias','n','SBOClass_BlinkNext'}}),
    step('BlinkNext3',9102169,{{'NextStepAlias','n','SBOClass_BlinkHit3'},
        {'NextStepAliasWhenNoTarget','n','SBOClass_BurstFinish'}}),
    step('BlinkHit3',9102170,{{'NextStepAlias','n','SBOClass_BurstFinish'}}),
    step('BlinkLone2',9102171,{{'NextStepAlias','n','SBOClass_BlinkLoneHit2'},
        {'NextStepAliasWhenNoTarget','n','SBOClass_BurstFinish'},{'StartSelfEffect','s',BLINK_START:format('')},
        {'OverrideTargetFilterAlias','n','SBOClass_BlinkLone'},{'CanCutoff','b',0}}),
    step('BlinkLoneHit2',9102172,{{'Duration','f',0.35},{'SkillAttackDamageRate','f',0.5},
        {'SkillShieldAttackDamageRate','f',0.5},{'NextStepAlias','n','SBOClass_BlinkLoneHit3'},
        {'OverrideTargetFilterAlias','n','SBOClass_BlinkLone'}}),
    step('BlinkLoneHit3',9102173,{{'Duration','f',0.1},{'NextStepAlias','n','SBOClass_BurstFinish'}}),
    row('SkillResultTable','BlinkResult',9102242,{{'ResultSelfCommonEffect','s',''},
        {'ResultTargetCommonEffect','s','[{"Alias":"SkillDamage_Eve"}, {"Alias":"SkillCancel"}, '
            ..'{"Alias":"BlockSkill", "Time":0.2}, {"Alias":"SBOClass_BlinkMark"}]'},
        {'ResultSelfCriticalEffect','s',''}}),
    row('SkillTable','BlinkStrike',9102040,{{'AchievementTags','N',''},{'bCheckTargetExists','b',1},
        {'TargetFilterAlias','n','SBOClass_BlinkFilter'},{'LockOnOverrideTargetFilterAlias','n','SBOClass_BlinkLock'},
        {'AcquisitionSkillAlias','n','None'}}),
    -- Afterimage: the row on EVE that stops a hit, what ends it, the same for a second hit with its clock and its end,
    -- the stuns, the shield of a stopped hit, its cast.
    effect('Afterimage',9101500,{{'Flag','n','SBOClass_Afterimage'},{'StatType','e',37},{'CalculationValue','f',10},
        {'bStatRestore','b',1},{'Overlap','e',1},{'ActorState1','e',4},{'ActorState2','e',0},{'ActorState3','e',0},
        {'ConditionChainType','e',2},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_AfterStop|SBOClass_AfterShield'},
        {'ConditionChainTargetEffectAliasArray','N',
            'SBOClass_AfterStun|SBOClass_AfterStunElite|SBOClass_BossSway|SBOClass_AfterStrike'}}),
    effect('AfterStop',9101501,{{'DispelFlagsArray','N','SBOClass_Afterimage'},{'LifeTime','f',0},
        {'StartDelayTime','f',0.02},{'ChainEffectAliasArray','N','SBOClass_AfterTwo'}}),
    effect('AfterTwo',9101502,{{'Flag','n','SBOClass_AfterTwo'},
        {'ConditionActive_CheckEffectAliasArray','N','SBOClass_AfterClock'},
        {'ConditionChainSelfEffectAliasArray','N','SBOClass_AfterEnd|SBOClass_AfterShield'}}),
    effect('AfterClock',9101503,{{'ChainEffectAliasArray','N','SBOClass_AfterEnd'}}),
    effect('AfterEnd',9101504,{{'DispelFlagsArray','N','SBOClass_AfterTwo'},{'ChainEffectAliasArray','N',''}}),
    effect('AfterStun',9101505,{{'ActiveShowPath','s','Condition/Result_State_Stun'}}),
    effect('AfterStunElite',9101506,{{'ActiveShowPath','s','Condition/Result_State_Stun'}}),
    effect('AfterShield',9101507,{{'StartDelayTime','f',0}}),
    step('AfterCast',9102162,{{'Duration','f',0.5},{'StartSelfEffect','s',AFTER_START},
        {'SelfMoveAliasArray','N','M_Scarlet_CounterMove_Move1'},{'bLookAtTarget','b',0}}),
}
return L
