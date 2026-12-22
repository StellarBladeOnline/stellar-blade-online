-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The clips EVE plays now by name and what they say of her sword. SB plays her moves in slots of its own, never as a
-- montage, so GetCurrentActiveMontage never names them (native/src/game/anim.h). The native part reads the slots
-- (native/src/fight/gunmode/clip.h's sbo_gun_clip).
local Clip={}

-- An attack of hers with the sword, by the clip names in the base pak's shows of CH_P_EVE_01 (26123051): the takedowns
-- (LinkAttack, BackStab, LinkDropAttack, SkullJuggernaut_Finish), the follow-ups of a perfect dodge or parry
-- (JustEvade_, JustParry_), Tachy mode's (_Skill_), the beta and burst skills (Beta_, Burst_, SlotNormal_,
-- SuitNormal_) and the plain ones. No dodge (Proto_Lockon_Sword_Just_Evade1_Forward, P_Eve_Sword_Normal_Evade1_T), dash or guard.
local ATTACKS={'ttack','Stab','Thrust','_Beta_','_Burst_','_SlotNormal_','_SuitNormal_','_Skill_'}
-- The clips of the class skills (fight/classes/classes.lua's SHOWS): each is a sword move by its whole name. Three have
-- Parry in it and are no parry.
local SKILLS={}
for _,name in ipairs({'P_Eve_Sword_Normal_Buff1','Eve_Sword_Beta_Absorption','P_Eve_Sword_StanceBurst_E',
        'P_Eve_Sword_StanceSB_S','Eve_Sword_DoubleParry_Start','P_Eve_Sword_SuitNormal_SuperGuard_S',
        'Proto_Battle_start','P_Eve_Sword_SlotNormal_ShieldCrush','Proto_Sword_Chargeattack_01_end',
        'Proto_Sword_Parryattack_01','P_Eve_Sword_SlotNormal_PushBackAttack2','P_Eve_Sword_StanceBurst_S',
        'P_Eve_Tachy_Skill_ParrySlash1_Parry','P_Eve_Sword_Beta_ChargeSlash_Charging',
        'P_Eve_Tachy_Normal_DashAttackCombo1','M_Scarlet_CounterMove'}) do SKILLS[name]=true end
function Clip.sword(text)
    for name in (text or ''):gmatch('%S+') do
        if SKILLS[name] or name:find('Juggernaut_Finish',1,true) then return true end
        if name:find('Sword',1,true) or name:find('_Tachy',1,true) then
            for _,w in ipairs(ATTACKS) do if name:find(w,1,true) then return true end end
        end
    end
    return false
end
-- A guard, its end or a parry.
function Clip.guard(text) return text~=nil and (text:find('Guard',1,true) or text:find('Parry',1,true))~=nil end
-- A dodge or a parry: a perfect one allows a follow-up for 1.5 s. A class skill allows none.
function Clip.dodge(text)
    for name in (text or ''):gmatch('%S+') do
        if not SKILLS[name] and (name:find('Evade',1,true) or name:find('Parry',1,true)) then return true end
    end
    return false
end

-- read() -> the names of the clips that play, joined by a space ('-': none), or nil: no native part, one without the
-- export, another game build, sbo off or a fault of the part (said once). The export hands back 1 of its 129 arguments
-- when nothing changed, 1 + a character of the new text a call with 1 at its end, 0 when off.
function Clip.reader(folder,log)
    local ask,why
    if folder and package.loadlib then ask,why=package.loadlib(folder..'\\StellarBladeOnline.dll','sbo_gun_clip')
    else why='mod folder unknown' end
    local said
    local function off(m)
        if not said then said=true; log('input: her clips are not read ('..tostring(m)..')') end
    end
    if type(ask)~='function' then return function() off(why) end end
    local zeros,last={},nil
    for i=1,129 do zeros[i]=0 end
    local function char() return select('#',ask(table.unpack(zeros)))-1 end
    return function()
        local c=char()
        if c<0 then last=nil; return off('sbo_gun_clip is off') end
        if c==0 then return last end
        local out={}
        while c>0 and #out<512 do out[#out+1]=string.char(c); c=char() end
        last=table.concat(out)
        return last
    end
end

return Clip
