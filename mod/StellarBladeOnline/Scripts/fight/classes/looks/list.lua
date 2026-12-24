-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/list.lua: how the skills of the starter classes look, data only. shows.lua builds the shows,
-- lights.lua starts the lights. Every asset here is one of classes.lua's SHOWS, which core/keep.lua holds. LOOKS, by
-- the skill's id:
--   move    the clip EVE plays: clip its path, seconds of it, from start (0 without one) at rate (1 without one)
--   after   a second clip that follows at seconds after the first, for a cast with a step of its own for it
--   glow    her body in the colour of the class: at seconds after its row starts, for seconds (GLOW without). material:
--           another one than the class's in GLOWS. The Vitalist has none there: the show it is built from is green
--   lights  what lights up on her: at seconds after the skill started, for seconds. system on socket with scale (1
--           without one). colours and values are the parameters it starts with. One without colours takes none
--   rows    by row of rows/list.lua, what Lua writes there once the shows are made: show, which of the three above, and
--           fields. A field has what the row holds and what stands there beside our show. The field with one value
--           alone names the show. shows.lua's stop writes the first values back
-- A skill with a cast row of its own gets rows with it. Without rows it looks as the game's shows in its row do, with
-- no show and no light of ours. The read-back of rows/list.lua must not check a field that stands here: it would differ
-- after a Lua reload. A passive has lights alone. passives/list.lua's x.p.look starts them.
local EVE='/Game/Art/Character/PC/CH_P_EVE_01/Animation/'
local function clip(name) return EVE..name end -- As a show's key names one: without the object's name.
local function fx(path) return '/Game/Art/FX/'..path..'.'..path:match('[^/]+$') end
-- Linear colours. The class's, then the green that NS_A_ClothChange shows as such.
local GREEN,BLUE,RED,GOLD={0.5,1.2,0.9},{0.64,1.66,3},{2,0.25,0.2},{2.4,1.7,0.7}
local CLOTH_GREEN={0.15,1.6,0.35}
local BODY,FEET,BLADE='FX_CenterofMass','RootSocket','FX_WeaponFX_Begin'
local CLOTH=fx('Char/PC/Common/Cloth/NS_A_ClothChange')
local BOLTS=fx('Char/PC/Common/ExMode/NS_A_LightningForce')
local RADIAL=fx('Char/PC/Common/SkillFX/Lightning/NS_A_LightningForce_radial')
local RING=fx('Char/Monster/Crawler/NS_A_CRW_RingDefault_2') -- Blue alone: it turns cyan in green.
local CUSTOM={UseCustomColor=true} -- RADIAL takes its colour with it alone.
local function light(at,system,socket,colour,seconds,values)
    return {at=at,system=system,socket=socket,colours=colour and {Color=colour} or {},values=values or {},
        seconds=seconds}
end
local List={GLOW=0.35}
List.GLOWS={
    exoguard=fx('Char/PC/Skill/BurstStance/MI_A_ObjDecal_MassiveAtk_1'),
    descender=fx('Char/PC/Skill/Buff/MI_A_ObjDecal_RimLight_01_3'),
    tachyon=fx('Char/PC/Common/ExMode/MI_A_ObjDecal_ParryMode'),
}
List.LOOKS={
    -- Vitalist
    heal_pulse={move={clip=clip('P_Eve_Sword_Normal_Buff1'),seconds=1.2},glow={at=0.15},
        lights={light(0.3,CLOTH,BODY,CLOTH_GREEN,1.5)},
        rows={
            SBOClass_PulseCast={show='move',fields={ShowPath={'Test/T_Eve_Sword_Normal_TestBuff'}}},
            SBOClass_HealPulse={show='glow',fields={ActiveShowPath={'Item/P_Item_Potion_Common'},
                bKeepPlayedShowWhenDeactive={false,true}}},
        }},
    -- Its glow comes with the heal, which starts with the hit, 0.2 s into the clip.
    vital_strike={move={clip=clip('Eve_Sword_Beta_Absorption'),seconds=1},glow={at=0},
        lights={light(0.2,BOLTS,BLADE,GREEN,1)},
        rows={
            SBOClass_VitalCast={show='move',fields={ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack10'},
                Duration={0.9,0.2},SelfMoveAliasArray={{'P_Eve_Sword_Normal_StrongAttack10_Move1_RM'},
                    {'P_Eve_Sword_Beta_ChainStab1_Ex_Move1'}}}},
            SBOClass_VitalHeal={show='glow',fields={ActiveShowPath={''},
                bKeepPlayedShowWhenDeactive={false,true}}},
        }},
    purge={move={clip=clip('P_Eve_Sword_StanceBurst_E'),seconds=1.2},glow={at=0.15},
        lights={light(0.05,CLOTH,BODY,GREEN,1.5),light(0.15,RADIAL,FEET,GREEN,1.2,CUSTOM)},
        rows={
            SBOClass_PurgeCast={show='move',fields={ShowPath={'CH_P_EVE_01/Basic/P_EVE_SWORD_USE_Buff'}}},
            SBOClass_Purge={show='glow',fields={ActiveShowPath={''}}},
        }},
    revive={move={clip=clip('P_Eve_Sword_StanceSB_S'),seconds=1.6},glow={at=0.4,seconds=0.5},
        lights={light(0.4,CLOTH,BODY,CLOTH_GREEN,1.5),light(0.45,BOLTS,BODY,CLOTH_GREEN,1.2)},
        rows={
            SBOClass_ReviveCast={show='move',fields={ShowPath={'CH_P_EVE_01/Basic/P_Eve_Sword_Use_HealGrenade'}}},
            SBOClass_Revive={show='glow',fields={ActiveShowPath={''}}},
        }},
    second_wind={lights={light(0,CLOTH,BODY,CLOTH_GREEN,1.5)}},
    triage={lights={light(0,BOLTS,BODY,GREEN,0.8)}},
    good_timing={lights={light(0.25,BOLTS,BLADE,GREEN,0.5)}}, -- After SB's own flash of a perfect parry.
    field_medic={lights={light(0,RADIAL,FEET,GREEN,1,CUSTOM)}},
    -- Exoguard
    shield_boost={move={clip=clip('Eve_Sword_DoubleParry_Start'),seconds=1},glow={at=0.2},
        lights={light(0.2,CLOTH,BODY,BLUE,1.5),light(0.45,BOLTS,BODY,BLUE,1)},
        rows={
            SBOClass_ShieldBoostCast={show='move',fields={ShowPath={'Test/T_Eve_Sword_Normal_TestBuff'}}},
            SBOClass_ShieldUp={show='glow',fields={ActiveShowPath={'Item/P_Item_Potion_Common'}}},
        }},
    brace={move={clip=clip('P_Eve_Sword_SuitNormal_SuperGuard_S'),seconds=1},glow={at=0.2,seconds=0.5},
        lights={light(0.2,RING,FEET,BLUE,1.5)},
        rows={
            SBOClass_BraceCast={show='move',fields={ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Normal_Guard1'}}},
            SBOClass_Brace={show='glow',fields={ActiveShowPath={''}}},
        }},
    -- Its glow comes with what guards her, which starts with the blow, 0.5 s into the clip.
    challenge={move={clip=clip('Proto_Battle_start'),seconds=1.2},glow={at=0},
        lights={light(0.45,fx('Char/Monster/Lion/NS_Lion_RoarShockWv'),FEET,nil,2),
            light(0.45,BOLTS,BLADE,BLUE,1),light(0.5,RADIAL,FEET,BLUE,1.5,CUSTOM)},
        rows={
            SBOClass_DareCast={show='move',fields={ShowPath={'CH_P_EVE_01/Basic/Eve_Drawing'},Duration={0.7,0.5}}},
            SBOClass_DareGuard={show='glow',fields={ActiveShowPath={''}}},
        }},
    -- Its glow comes with the shield of the first enemy, 0.1 s after the hit, which is 0.62 s into the clip.
    guard_slam={move={clip=clip('P_Eve_Sword_SlotNormal_ShieldCrush'),seconds=1.5},glow={at=0},
        lights={light(0.62,fx('Char/Monster/Juggernaut/NS_C_Juggernaut_ShockWv_02'),FEET,nil,2.5),
            light(0.62,RADIAL,FEET,BLUE,1.2,CUSTOM)},
        rows={
            SBOClass_SlamCast={show='move',fields={
                ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack1_Lfront'},Duration={0.25,0.62},
                SelfMoveAliasArray={{'P_Eve_Sword_Normal_StrongAttack1_Move1_RM'},{}}}},
            SBOClass_Slam1={show='glow',fields={ActiveShowPath={''},bKeepPlayedShowWhenDeactive={false,true}}},
        }},
    counter_plate={lights={light(0.25,BOLTS,BODY,BLUE,0.5)}}, -- After SB's own flash of a perfect parry.
    stand_together={lights={light(0,RING,FEET,BLUE,1)}},
    last_plate={lights={light(0,RADIAL,FEET,BLUE,1.2,CUSTOM),light(0,BOLTS,BODY,BLUE,1)}},
    surrounded={lights={light(0,CLOTH,BODY,BLUE,1)}},
    -- Descender
    -- The blow comes 0.38 s into the clip. The blast waits for it. Its glow comes with it.
    shockwave={move={clip=clip('Proto_Sword_Chargeattack_01_end'),seconds=1.4},glow={at=0},
        lights={light(0.38,RADIAL,FEET,RED,1.5,CUSTOM),light(0.38,BOLTS,BODY,RED,0.8)},
        rows={
            SBOClass_ShockwaveCast={show='move',fields={ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1'}}},
            SBOClass_Shockwave={show='glow',fields={ActiveShowPath={''},StartDelayTime={0,0.38},
                bKeepPlayedShowWhenDeactive={false,true}}},
            SBOClass_Cataclysm={show='glow',fields={StartDelayTime={0,0.38}}}, -- No show: the glow above is for both.
        }},
    ricochet={move={clip=clip('Proto_Sword_Parryattack_01'),seconds=1.4},glow={at=0.15},
        lights={light(0.25,BOLTS,BLADE,RED,1.5)},
        rows={
            SBOClass_RicochetCast={show='move',fields={
                ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1_Charge'}}},
            SBOClass_Ricochet={show='glow',fields={
                ActiveShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX'}}},
        }},
    -- The clip plays over all three steps, so the later ones have no show. The lights come with the blow at 0.77 s.
    drop_strike={move={clip=clip('P_Eve_Sword_SlotNormal_PushBackAttack2'),seconds=1.4},glow={at=0.2},
        lights={light(0.77,fx('Char/PC/Skill/BurstStance/NS_A_PCBurstFinishImpact_Heavy'),FEET,nil,1.5),
            light(0.77,RADIAL,FEET,RED,1.2,CUSTOM)},
        rows={
            SBOClass_DropRise={show='move',fields={ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_S'}}},
            SBOClass_DropDive={show='move',fields={
                ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_L','None'}}},
            SBOClass_DropBlow={show='move',fields={
                ShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_E','None'}}},
            SBOClass_DropGlow={show='glow',fields={ActiveShowPath={''}}},
        }},
    -- The second clip puts the sword back into her right hand. It is the show of the step after the cast.
    frenzy={move={clip=clip('P_Eve_Sword_StanceBurst_S'),seconds=0.8},
        after={at=0.75,clip=clip('P_Eve_Sword_StanceBurst_E'),seconds=1},glow={at=0.2},
        lights={light(0.25,BOLTS,BODY,RED,1.5),light(0.75,CLOTH,BODY,RED,1.5)},
        rows={
            SBOClass_FrenzyCast={show='move',fields={ShowPath={'Test/T_Eve_Sword_Normal_TestBuff'},
                Duration={0.7,0.75}}},
            SBOClass_FrenzyRise={show='after',fields={ShowPath={'None'}}},
            SBOClass_Frenzy={show='glow',fields={
                ActiveShowPath={'CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX'}}},
        }},
    chain_reaction={lights={light(0,BOLTS,BODY,RED,0.8)}},
    executioner={lights={light(0,RADIAL,FEET,RED,1,CUSTOM)}},
    momentum={lights={light(0.25,BOLTS,BLADE,RED,0.5)}}, -- After SB's own flash of a perfect parry.
    blood_rush={lights={light(0,CLOTH,BODY,RED,1)}},
    -- Tachyon
    counter_window={move={clip=clip('P_Eve_Tachy_Skill_ParrySlash1_Parry'),seconds=1},glow={at=0.15},
        lights={light(0.2,BOLTS,BLADE,GOLD,1)},
        rows={
            SBOClass_CounterCast={show='move',fields={
                ShowPath={'CH_P_EVE_01/Skill/P_Eve_Tachy_Skill_ParrySlash1_Parry'}}},
            SBOClass_Counter={show='glow',fields={ActiveShowPath={''}}},
        }},
    surge={move={clip=clip('P_Eve_Sword_Beta_ChargeSlash_Charging'),seconds=1},
        glow={at=0.3,material=fx('Char/PC/Common/ExMode/MI_A_ObjDecal_TachyModeSkill')},
        lights={light(0.3,BOLTS,BODY,GOLD,1.2),light(0.5,CLOTH,BODY,GOLD,1.5)},
        rows={
            SBOClass_SurgeCast={show='move',fields={ShowPath={'Test/T_Eve_Sword_Normal_TestBuff'}}},
            SBOClass_Surge={show='glow',fields={ActiveShowPath={'CH_P_EVE_01/Skill/P_Eve_FusionMode_FX'}}},
        }},
    blink_strike={}, -- The game's own show: CH_P_EVE_01/Skill/P_Eve_Tachy_Normal_DashAttackCombo1.
    afterimage={move={clip='/Game/DLC_2/Art/Character/Monster/CH_M_NA_961/Animation/M_Scarlet_CounterMove',seconds=1},
        glow={at=0.15},
        lights={light(0.02,fx('Char/PC/Skill/ChainStab/NS_PC_ChainStab_Shadow_only'),FEET,nil,1.5),
            light(0.1,BOLTS,BODY,GOLD,0.8)},
        rows={
            SBOClass_AfterCast={show='move',fields={ShowPath={'CH_M_NA_961_Scarlet/Skill/M_Scarlet_CounterMove'}}},
            SBOClass_Afterimage={show='glow',fields={ActiveShowPath={''}}},
        }},
    rhythm={lights={light(0.25,BOLTS,BODY,GOLD,0.5)}}, -- After SB's own flash of a perfect parry.
    quick_hands={lights={light(0.45,BOLTS,BLADE,GOLD,0.5)}}, -- After Rhythm's, which comes at the same trigger.
    flow={lights={light(0,BOLTS,BLADE,GOLD,0.8)}},
    even_keel={lights={light(0,CLOTH,BODY,GOLD,1)}},
}
return List
