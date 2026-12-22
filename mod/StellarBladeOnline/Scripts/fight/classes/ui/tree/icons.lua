-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/icons.lua: the art of the class tree screen (view.lua), data only. Every texture is SB's own,
-- under /Game/Art/UI/Texture/Skill/ (SB/Content/Art/UI/Texture/Skill/ in the pak listing of build 26123051).
-- SKILL: the fallback icon of each skill (progress/skill_nodes.lua), one of SB's skill icons (skill_icon/SI_*). The
-- nodes show SBO's drawn icon (Scripts/fight/classes/icons/<skill>.png, wiring.lua's import) and these only until it
-- imported or when it failed.
-- FRAME: SB's node frames and lock marks and the skill page's background ('forcus' is SB's spelling), then the ring
-- of SB's tree (WB_TreeCircle's and WB_TreeCircle_Glow's 2574 squares: its dark sphere, its rim, its glow), the focus
-- wedge (WB_TreeFocus's Img_Sector_1: sector_whole in a 2574 square) and the middle (frame_center).
-- shortcut: which of SB's circle textures is the rim (circle_set) and the sphere (Skill_sphere_bg) is read from their
-- names only (the widgets' brushes are in unversioned data UAssetGUI does not parse), check at the game check.
local Icons={}
local DIR='/Game/Art/UI/Texture/Skill/'
Icons.SKILL={
    heal_pulse='SI_MeleeAttackBuff1',
    vital_strike='SI_BackStab1',
    second_wind='SI_FastGetup1',
    mending_field='SI_MeleeAttackBuff1Upgrade1_1',
    sentry='SI_SwordAura1',
    shield_boost='SI_ParryUpgrade2_1',
    brace='SI_JustParry1',
    barrier='SI_TachyMode_Guard1',
    beta_battery='SI_BurstFinishAttack1',
    shockwave='SI_MassiveAttack1',
    ricochet='SI_Triplet1',
    scanner='SI_ShieldBreak1Ex',
    long_shot='SI_SwordAura1Ex',
    counter_window='SI_JustEvade1',
    surge='SI_TachyMode1',
    stasis='SI_TachyMode_AdditiveTime1',
    shield_breaker='SI_ShieldBreak1',
    slow_field='SI_Evade2',
}
Icons.FRAME={normal='frame_normal',get='frame_get',focus='frame_forcus',closed='Skill_Lock2',locked='Skill_Lock3',
    back='BG_Skilltree_Base',sphere='Skill_sphere_bg',ring='circle_set',glow='cicle_glow',wedge='sector_whole',
    middle='frame_center'}
local ORDER={'normal','get','focus','closed','locked','back','sphere','ring','glow','wedge','middle'}
local function object(dir,n) return dir..n..'.'..n end
-- The object path of a skill's icon.
function Icons.icon(id) return object(DIR..'skill_icon/',Icons.SKILL[id]) end
-- The object path of a FRAME by its key.
function Icons.art(key) return object(DIR,Icons.FRAME[key]) end
-- Every path a screen of these skills needs: their icons, then the FRAME ones.
function Icons.paths(ids)
    local out={}
    for _,id in ipairs(ids) do out[#out+1]=Icons.icon(id) end
    for _,key in ipairs(ORDER) do out[#out+1]=Icons.art(key) end
    return out
end
return Icons
