-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/gunmode/clip.lua: which of EVE's clips are a sword move (clip names of the base pak's shows on 26123051), and
-- the clips of the class skills: sword moves that open no follow-up of a dodge or a parry. Then
-- the read of sbo_gun_clip over a fake DLL: a text once, nothing new, off, an older DLL.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Clip=require('fight.gunmode.clip')

for _,n in ipairs({'P_Eve_Sword_Normal_LinkAttack1','P_Eve_Sword_Normal_LinkAttack1_Raven_E','P_Eve_Sword_Normal_BackStab1_S',
        'P_Eve_Sword_Normal_BackStab1_Animal','P_Eve_Sword_Air_LinkDropAttack_Loop','Eve_SkullJuggernaut_Finish',
        'P_Eve_Sword_JustEvade_LightAttack1','P_Eve_Sword_JustEvade_StrongAttackCombo1','P_Eve_Sword_JustParry_LightAttack1_S',
        'P_Eve_Sword_JustParry_StrongAttack1','P_Eve_Sword_Normal_FlashBehindAttack_E','P_Eve_Sword_Normal_MoveBackAttack1_S',
        'P_Eve_Sword_Beta_ChargeSlash_ChargingLoop','P_Eve_Sword_Beta_ShieldBreak1_Ex_S','P_Eve_Sword_Beta_SwordAura1',
        'P_Eve_Sword_Burst_MeleeCombatBuff1','P_Eve_Sword_Burst_SpinAttack1','P_Eve_Sword_SlotNormal_ChainStab',
        'P_Eve_Sword_SlotNormal_ShieldBreak2_S','P_Eve_Sword_SuitNormal_MassiveAttack_E','P_Eve_Sword_StanceBurst_JumpAttack2_1',
        'Proto_Sword_Thrust','Sword_Thrust_Combo','Sword_Finish_Attack_3_Root','Proto_Sword_Strongattack_01_Root',
        'P_Eve_Tachy_Skill_ChainStab1','P_Eve_TachyWing_Skill_SwordAura1','P_Eve_Tachy_Normal_StrongAttack1',
        'Proto_Guard_End P_Eve_Sword_Normal_LinkAttack1'}) do
    assert(Clip.sword(n),n)
end
for _,n in ipairs({'-','','Proto_Lockon_Evade2_Forward','Proto_Lockon_Sword_Just_Evade1_Forward_3','P_Eve_Sword_Normal_Evade1_T',
        'P_Eve_Sword_Evade_Evade1_T','P_Eve_Sword_Swim_Dash','Proto_Guard_Parry','P_Eve_Sword_Normal_JustParryLeft',
        'P_Eve_GunNikke_Shoot','P_Eve_GunNikke_evade_L','P_Eve_Gun_ShootNormal1','EVE_ItemUse_Grenade_P',
        'P_Eve_Tachy_Normal_Guard1_S','P_Eve_Tachy_S','P_Eve_Peaceful_Idle01','Getup_Forward','Weapon_Start_BS'}) do
    assert(not Clip.sword(n),n)
end
-- the moves of the class skills. A real dodge or parry beside one still counts
for _,n in ipairs({'P_Eve_Sword_Normal_Buff1','Eve_Sword_Beta_Absorption','P_Eve_Sword_StanceBurst_E',
        'P_Eve_Sword_StanceSB_S','Eve_Sword_DoubleParry_Start','P_Eve_Sword_SuitNormal_SuperGuard_S','Proto_Battle_start',
        'P_Eve_Sword_SlotNormal_ShieldCrush','Proto_Sword_Chargeattack_01_end','Proto_Sword_Parryattack_01',
        'P_Eve_Sword_SlotNormal_PushBackAttack2','P_Eve_Sword_StanceBurst_S','P_Eve_Tachy_Skill_ParrySlash1_Parry',
        'P_Eve_Sword_Beta_ChargeSlash_Charging','P_Eve_Tachy_Normal_DashAttackCombo1','M_Scarlet_CounterMove'}) do
    assert(Clip.sword(n) and Clip.sword('Weapon_Start_BS '..n),n)
    assert(not Clip.dodge(n) and Clip.dodge(n..' Proto_Guard_Parry') and Clip.dodge('Proto_Lockon_Evade2_Forward '..n),n)
end
assert(not Clip.sword(nil) and not Clip.guard(nil) and not Clip.dodge(nil))
assert(Clip.guard('Proto_Guard_End') and Clip.guard('P_Eve_Sword_Normal_JustParryLeft') and not Clip.guard('-'))
assert(Clip.dodge('Proto_Jump_Evade_Forward') and Clip.dodge('Proto_Guard_Parry') and not Clip.dodge('Proto_Guard_End'))

local said,dll={},{}
local function log(m) said[#said+1]=m end
package.loadlib=function(path,name)
    assert(path=='X\\StellarBladeOnline.dll' and name=='sbo_gun_clip')
    if dll.missing then return nil,'not exported' end
    return function(...)
        assert(select('#',...)==129,'129 arguments, the most it hands back')
        return table.unpack({...},1,table.remove(dll,1) or 1)
    end
end
local function says(text) for i=1,#text do dll[#dll+1]=1+text:byte(i) end dll[#dll+1]=1 end
local read=Clip.reader('X',log)
says('-'); assert(read()=='-')
assert(read()=='-' and read()=='-','nothing new: the last text')
says('P_Eve_Sword_Normal_LinkAttack1'); assert(read()=='P_Eve_Sword_Normal_LinkAttack1' and #dll==0)
dll[1],dll[2]=0,0
assert(read()==nil and read()==nil and #said==1 and said[1]:find('sbo_gun_clip is off',1,true),'off: said once')
assert(read()==nil,'the last text is not kept past an off')
says('-'); assert(read()=='-')
said,dll={},{missing=true}
read=Clip.reader('X',log)
assert(read()==nil and read()==nil and #said==1 and said[1]:find('not exported',1,true),'an older DLL: said once')
said={}; read=Clip.reader(nil,log)
assert(read()==nil and #said==1 and said[1]:find('mod folder unknown',1,true))
print('clip_test ok')
