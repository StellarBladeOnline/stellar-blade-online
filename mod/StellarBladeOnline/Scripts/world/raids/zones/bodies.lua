-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/bodies.lua: the 22 raid zone bosses. Each: key, home (the raid tier it fits best, 1-6; Scarlet
-- none: the same small weight at every tier, draw.lua's FLAT) and rows (its CharacterTable rows {name, ID}: two for a
-- pair fight). Its titles at raid tier 1-6 are ui/text/'s raid_bosses[key] in every language. The rows are Survival
-- Protocol's (online/modes/sp/rows/list.lua's CharacterTable batch), so SP's tuning of each boss carries over, except
-- two of the game's own rows: the Royal Guard (WLA_M_RoyalGuardFemale_01, SP's Royal Guard Pair) and Mann's Boss
-- Challenge row (CHAL_XION_M_Mann_01). Their IDs are those of the game's CharacterTable of build 26123051 (exported
-- for SP's data build).
-- The first row is the one spawned (zones/flow.lua), so it must have ActorType 4 (CharacterTable +0x41c): SB's HUD
-- binds its boss bar (FUN_141e4ea60, from FUN_141e4cb30) only to the actor FUN_141a76b90 picks, the first in its list
-- whose row has ActorType 4. RL_B_DblGrubDash_001 sets 3 (native/src/online/modes/sp/sp_rows.h), so the Corrupter
-- Pair spawns RL_B_DblGrubShooter_001 (4, from RL_M_GorillaB_001).
-- B.CLASS: each row's blueprint, the CharacterAssetPath of its RefAppearance row in the game's
-- CharacterAppearanceTable. One with no leading '/' is under B.MONSTER. Its class is loaded ahead of the spawn.
-- The English titles of the 14 SP bosses are SP's BOSS_NAMES (online/modes/sp/legacy/main.lua) at tiers 1-6; the other
-- 8 sets were approved by Schizo on 2026-12-09. The SB names in them stay in Latin letters in every language.
local T=require('ui.text')
local B={}
B.LIST={
    {key='brute',home=1,rows={{'RL_B_HedgeBoarBrute_001',985040106}}},
    {key='abaddon',home=1,rows={{'RL_B_Opener_001',985040104}}},
    {key='corrupter',home=1,rows={{'RL_B_GrubShooter_001',985040105}}},
    {key='gigas',home=1,rows={{'RL_M_GorillaB_001',985040102}}},
    {key='stalker',home=1,rows={{'RL_B_Sawshark_001',985040108}}},
    {key='gigas_wl',home=2,rows={{'RL_B_GorillaBroken_001',985040107}}},
    {key='stalker_wl',home=2,rows={{'RL_B_SawsharkWL_001',985040111}}},
    {key='abaddon_wl',home=2,rows={{'RL_B_OpenerWL_001',985040112}}},
    {key='juggernaut',home=2,rows={{'RL_B_SkullJuggernaut_001',985040109}}},
    {key='corrupter_pack',home=2,rows={{'RL_B_DblGrubShooter_001',985040114},{'RL_B_DblGrubDash_001',985040113}}},
    {key='karakuri',home=3,rows={{'RL_B_Marionette_001',985040116}}},
    {key='democrawler',home=3,rows={{'RL_B_Crawler_001',985040115}}},
    {key='royal_guards',home=3,rows={{'WLA_M_RoyalGuardFemale_01',45050001},{'WLA_M_RoyalGuardFemale_01',45050001}}},
    {key='tachy',home=4,rows={{'RL_B_Tachy_001',985040110}}},
    {key='behemoth',home=4,rows={{'RL_M_Behemoth_001',985040103}}},
    {key='belial',home=4,rows={{'RL_B_WeaponMaster_001',985040117}}},
    {key='raven',home=5,rows={{'RL_B_Raven_001',985040119}}},
    {key='elder',home=5,rows={{'RL_B_Elder_001',985040121}}},
    {key='unidentified',home=5,rows={{'RL_B_RavenBeast_001',985040118}}},
    {key='providence',home=6,rows={{'RL_B_ExoSuit_001',985040120}}},
    {key='mann',home=6,rows={{'CHAL_XION_M_Mann_01',205901000}}},
    {key='scarlet',home=nil,rows={{'RL_B_Scarlet_001',985040122}}},
}
B.MONSTER='/Game/Art/Character/Monster/'
B.CLASS={
    RL_B_HedgeBoarBrute_001='CH_M_NA_43/Blueprints/CH_M_NA_43_Blueprint',
    RL_B_Opener_001='CH_M_NA_39/Blueprints/CH_M_NA_39_Blueprint',
    RL_B_GrubShooter_001='CH_M_NA_07/Blueprints/CH_M_NA_07_02_Blueprint',
    RL_M_GorillaB_001='CH_M_NA_05/Blueprints/CH_M_NA_05_Blueprint',
    RL_B_Sawshark_001='CH_M_NA_13/BluePrints/CH_M_NA_13_Blueprint',
    RL_B_GorillaBroken_001='CH_M_NA_05/Blueprints/CH_M_NA_05_TypeB_Blueprint',
    RL_B_SawsharkWL_001='CH_M_NA_13/BluePrints/CH_M_NA_13_TypeB_Blueprint',
    RL_B_OpenerWL_001='CH_M_NA_39/Blueprints/CH_M_NA_39_TypeB_Blueprint',
    RL_B_SkullJuggernaut_001='CH_M_NA_15/BluePrints/CH_M_NA_15_Blueprint',
    RL_B_DblGrubShooter_001='CH_M_NA_07/Blueprints/CH_M_NA_07_02_Blueprint',
    RL_B_DblGrubDash_001='CH_M_NA_07/Blueprints/CH_M_NA_07_Blueprint',
    RL_B_Marionette_001='CH_M_NA_26/BluePrints/CH_M_NA_26_Blueprint',
    RL_B_Crawler_001='CH_M_NA_22/BluePrints/CH_M_NA_22_Blueprint',
    WLA_M_RoyalGuardFemale_01='/Game/Art/Character/NPC/CH_NPC_Rael/Blueprints/CH_NPC_Rael_Blueprint',
    RL_B_Tachy_001='CH_M_NA_21/BluePrints/CH_M_NA_21_Blueprint',
    RL_M_Behemoth_001='CH_M_NA_46/BluePrints/CH_M_NA_46_Var01_BluePrint',
    RL_B_WeaponMaster_001='CH_M_NA_31/BluePrints/CH_M_NA_31_Blueprint',
    RL_B_Raven_001='CH_M_NA_53/Blueprints/CH_M_NA_53_Blueprint',
    RL_B_Elder_001='CH_M_NA_56/Blueprints/CH_M_NA_56_Blueprint',
    RL_B_RavenBeast_001='CH_M_NA_42/Blueprints/CH_M_NA_42_Blueprint',
    RL_B_ExoSuit_001='CH_M_NA_54/Blueprints/CH_M_NA_54_Blueprint',
    CHAL_XION_M_Mann_01='CH_M_NA_901/Blueprints/CH_M_NA_901_Blueprint',
    RL_B_Scarlet_001='/Game/DLC_2/Art/Character/Monster/CH_M_NA_961/Blueprints/CH_M_NA_961_Blueprint',
}
-- What raid warm loads besides for every body: SB's large monster warp, its particles and its sound, under which a
-- boss comes into sight and dead Tachy goes away (native/src/world/raids/raid.h's kCoverAssets).
B.WARP={
    '/Game/Art/Show/Despawn/M_Common_WarpLarge.M_Common_WarpLarge',
    '/Game/Art/FX/Char/Monster/Common/Warp/NS_monsterWarp_Large.NS_monsterWarp_Large',
    '/Game/Sound/Skill/Common/M_Warp_L_Cue.M_Warp_L_Cue',
}
-- And for one body: for Tachy the show and the animation with which she goes down at her death (kFallAssets).
B.EXTRA={tachy={
    '/Game/Art/Show/Condition/Result_State_KnockDown_S_Bw_Boss.Result_State_KnockDown_S_Bw_Boss',
    '/Game/Art/Character/Monster/CH_M_NA_21/Animation/Result_State_KnockDown_S_Fw.Result_State_KnockDown_S_Fw',
}}
B.BY={}
for _,b in ipairs(B.LIST) do B.BY[b.key]=b end

-- The body of that key, or nil.
function B.of(key) return B.BY[key] end
-- The object paths raid warm loads for it, separated by spaces: the class of each of its rows, once each,
-- then B.WARP and its B.EXTRA.
function B.warm(key)
    local out,seen={},{}
    for _,r in ipairs(B.BY[key].rows) do
        local path=B.CLASS[r[1]]
        if path:sub(1,1)~='/' then path=B.MONSTER..path end
        if not seen[path] then
            seen[path]=true
            out[#out+1]=path..'.'..path:match('[^/]+$')..'_C'
        end
    end
    for _,path in ipairs(B.WARP) do out[#out+1]=path end
    for _,path in ipairs(B.EXTRA[key] or {}) do out[#out+1]=path end
    return table.concat(out,' ')
end
-- Its title at raid tier t (1-6) in words (a ui/text/ table, M.words()'s; English when nil), or nil.
function B.name(key,t,words)
    local titles=B.BY[key] and (words or T.en).raid_bosses[key]
    return titles and titles[t]
end
return B
