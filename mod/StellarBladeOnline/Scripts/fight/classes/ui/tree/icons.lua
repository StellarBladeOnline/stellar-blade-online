-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/icons.lua: the art of the class tree screen (view.lua), data only. Every texture is SB's own,
-- under /Game/Art/UI/Texture/Skill/ (SB/Content/Art/UI/Texture/Skill/ in the pak listing of build 26123051).
-- SKILL: the icon of each skill (progress/skill_nodes.lua), one of SB's skill icons (skill_icon/SI_*). These are
-- placeholders: each class skill gets an icon drawn after SB's own later. A drawn icon replaces a name here only.
-- FRAME: SB's node frames and lock marks and the skill page's background ('forcus' is SB's spelling).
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
    back='BG_Skilltree_Base'}
local ORDER={'normal','get','focus','closed','locked','back'}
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
