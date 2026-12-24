-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/list.lua: the move, the glow and the lights of each active skill of the starter classes, as they
-- were chosen in the game; no two skills of a class with one move; nothing for the other classes; every asset kept in
-- memory by classes.lua's SHOWS. The rows: the first step and an effect of that skill, with the value the row holds
-- before (native/src/fight/classes/classes_rows.h where it gives one) and no field that the read-back or a step of the
-- skill has too.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local List=require('fight.classes.looks.list')
local Skills=require('fight.classes.burst.skills')
local Classes=require('fight.classes.classes')
local held={}
for _,path in ipairs(Classes.SHOWS) do held[path]=true end
local function short(path) return (path:match('[^/%.]+$')) end
local function asset(path)
    local whole=path:find('%.') and path or path..'.'..short(path)
    assert(held[whole],whole..' is not one of SHOWS')
    return short(path)
end
local function values(t)
    local out={}
    for k,v in pairs(t) do
        out[#out+1]=k..'='..(type(v)=='table' and ('%g,%g,%g'):format(v[1],v[2],v[3]) or tostring(v))
    end
    table.sort(out)
    return table.concat(out,' ')
end
-- One skill as text: its move, its second clip, its glow, then its lights.
local function show(l)
    local out={}
    for _,kind in ipairs({'move','after'}) do
        local m=l[kind]
        if m then
            out[#out+1]=('%s %s %g'):format(kind,asset(m.clip),m.seconds)..(m.at and ' at '..m.at or '')
            assert(m.rate==nil and m.start==nil)
        end
    end
    local g=l.glow
    if g then
        out[#out+1]=('glow %g %g'):format(g.at,g.seconds or List.GLOW)..(g.material and ' '..asset(g.material) or '')
    end
    for _,e in ipairs(l.lights or {}) do
        out[#out+1]=('%g %s %s %g'):format(e.at,asset(e.system),e.socket,e.seconds)
            ..(' '..values(e.colours)..' '..values(e.values)):gsub('%s+$',''):gsub('%s+',' ')
        assert(e.scale==nil)
    end
    return table.concat(out,'; ')
end
local WANT={
    heal_pulse='move P_Eve_Sword_Normal_Buff1 1.2; glow 0.15 0.35; '
        ..'0.3 NS_A_ClothChange FX_CenterofMass 1.5 Color=0.15,1.6,0.35',
    -- Its glow starts with the hit 0.2 s into the clip.
    vital_strike='move Eve_Sword_Beta_Absorption 1; glow 0 0.35; '
        ..'0.2 NS_A_LightningForce FX_WeaponFX_Begin 1 Color=0.5,1.2,0.9',
    purge='move P_Eve_Sword_StanceBurst_E 1.2; glow 0.15 0.35; '
        ..'0.05 NS_A_ClothChange FX_CenterofMass 1.5 Color=0.5,1.2,0.9; '
        ..'0.15 NS_A_LightningForce_radial RootSocket 1.2 Color=0.5,1.2,0.9 UseCustomColor=true',
    revive='move P_Eve_Sword_StanceSB_S 1.6; glow 0.4 0.5; '
        ..'0.4 NS_A_ClothChange FX_CenterofMass 1.5 Color=0.15,1.6,0.35; '
        ..'0.45 NS_A_LightningForce FX_CenterofMass 1.2 Color=0.15,1.6,0.35',
    shield_boost='move Eve_Sword_DoubleParry_Start 1; glow 0.2 0.35; '
        ..'0.2 NS_A_ClothChange FX_CenterofMass 1.5 Color=0.64,1.66,3; '
        ..'0.45 NS_A_LightningForce FX_CenterofMass 1 Color=0.64,1.66,3',
    brace='move P_Eve_Sword_SuitNormal_SuperGuard_S 1; glow 0.2 0.5; '
        ..'0.2 NS_A_CRW_RingDefault_2 RootSocket 1.5 Color=0.64,1.66,3',
    -- Its glow starts with the blow 0.5 s into the clip.
    challenge='move Proto_Battle_start 1.2; glow 0 0.35; 0.45 NS_Lion_RoarShockWv RootSocket 2; '
        ..'0.45 NS_A_LightningForce FX_WeaponFX_Begin 1 Color=0.64,1.66,3; '
        ..'0.5 NS_A_LightningForce_radial RootSocket 1.5 Color=0.64,1.66,3 UseCustomColor=true',
    -- Its glow starts with the shield of the first enemy.
    guard_slam='move P_Eve_Sword_SlotNormal_ShieldCrush 1.5; glow 0 0.35; '
        ..'0.62 NS_C_Juggernaut_ShockWv_02 RootSocket 2.5; '
        ..'0.62 NS_A_LightningForce_radial RootSocket 1.2 Color=0.64,1.66,3 UseCustomColor=true',
    -- Its glow starts with the blast 0.38 s into the clip.
    shockwave='move Proto_Sword_Chargeattack_01_end 1.4; glow 0 0.35; '
        ..'0.38 NS_A_LightningForce_radial RootSocket 1.5 Color=2,0.25,0.2 UseCustomColor=true; '
        ..'0.38 NS_A_LightningForce FX_CenterofMass 0.8 Color=2,0.25,0.2',
    ricochet='move Proto_Sword_Parryattack_01 1.4; glow 0.15 0.35; '
        ..'0.25 NS_A_LightningForce FX_WeaponFX_Begin 1.5 Color=2,0.25,0.2',
    drop_strike='move P_Eve_Sword_SlotNormal_PushBackAttack2 1.4; glow 0.2 0.35; '
        ..'0.77 NS_A_PCBurstFinishImpact_Heavy RootSocket 1.5; '
        ..'0.77 NS_A_LightningForce_radial RootSocket 1.2 Color=2,0.25,0.2 UseCustomColor=true',
    frenzy='move P_Eve_Sword_StanceBurst_S 0.8; after P_Eve_Sword_StanceBurst_E 1 at 0.75; glow 0.2 0.35; '
        ..'0.25 NS_A_LightningForce FX_CenterofMass 1.5 Color=2,0.25,0.2; '
        ..'0.75 NS_A_ClothChange FX_CenterofMass 1.5 Color=2,0.25,0.2',
    counter_window='move P_Eve_Tachy_Skill_ParrySlash1_Parry 1; glow 0.15 0.35; '
        ..'0.2 NS_A_LightningForce FX_WeaponFX_Begin 1 Color=2.4,1.7,0.7',
    surge='move P_Eve_Sword_Beta_ChargeSlash_Charging 1; glow 0.3 0.35 MI_A_ObjDecal_TachyModeSkill; '
        ..'0.3 NS_A_LightningForce FX_CenterofMass 1.2 Color=2.4,1.7,0.7; '
        ..'0.5 NS_A_ClothChange FX_CenterofMass 1.5 Color=2.4,1.7,0.7',
    blink_strike='', -- The game's own show.
    afterimage='move M_Scarlet_CounterMove 1; glow 0.15 0.35; 0.02 NS_PC_ChainStab_Shadow_only RootSocket 1.5; '
        ..'0.1 NS_A_LightningForce FX_CenterofMass 0.8 Color=2.4,1.7,0.7',
}
local STARTERS={'vitalist','exoguard','descender','tachyon'}
local n=0
for _,class in ipairs(STARTERS) do
    local moves={}
    for i=1,4 do
        local id=Skills.ALL[class][i]
        local l=assert(List.LOOKS[id],id)
        assert(show(l)==WANT[id],id..': '..show(l))
        local clip=l.move and l.move.clip or id
        assert(not moves[clip],id..' has the move of '..tostring(moves[clip]))
        moves[clip]=id
        n=n+1
    end
end
assert(n==16)
assert(asset(List.GLOWS.exoguard)=='MI_A_ObjDecal_MassiveAtk_1' and not List.GLOWS.vitalist
    and asset(List.GLOWS.descender)=='MI_A_ObjDecal_RimLight_01_3'
    and asset(List.GLOWS.tachyon)=='MI_A_ObjDecal_ParryMode')
-- A passive: one or two lights on her, never a move. Every entry is a skill of a starter class.
local starters={}
for _,class in ipairs(STARTERS) do
    for i,id in ipairs(Skills.ALL[class]) do
        starters[id]=true
        local l=List.LOOKS[id]
        if i>4 and l then assert(not (l.move or l.after or l.glow or l.rows) and #l.lights>0 and #l.lights<3,id) end
    end
end
for id in pairs(List.LOOKS) do assert(starters[id],id..' is none of a starter class') end
-- What each passive that is built shows.
local LIGHT={second_wind='0 NS_A_ClothChange FX_CenterofMass 1.5 Color=0.15,1.6,0.35',
    triage='0 NS_A_LightningForce FX_CenterofMass 0.8 Color=0.5,1.2,0.9',
    good_timing='0.25 NS_A_LightningForce FX_WeaponFX_Begin 0.5 Color=0.5,1.2,0.9',
    field_medic='0 NS_A_LightningForce_radial RootSocket 1 Color=0.5,1.2,0.9 UseCustomColor=true',
    counter_plate='0.25 NS_A_LightningForce FX_CenterofMass 0.5 Color=0.64,1.66,3',
    stand_together='0 NS_A_CRW_RingDefault_2 RootSocket 1 Color=0.64,1.66,3',
    last_plate='0 NS_A_LightningForce_radial RootSocket 1.2 Color=0.64,1.66,3 UseCustomColor=true; '
        ..'0 NS_A_LightningForce FX_CenterofMass 1 Color=0.64,1.66,3',
    surrounded='0 NS_A_ClothChange FX_CenterofMass 1 Color=0.64,1.66,3',
    chain_reaction='0 NS_A_LightningForce FX_CenterofMass 0.8 Color=2,0.25,0.2',
    executioner='0 NS_A_LightningForce_radial RootSocket 1 Color=2,0.25,0.2 UseCustomColor=true',
    momentum='0.25 NS_A_LightningForce FX_WeaponFX_Begin 0.5 Color=2,0.25,0.2',
    blood_rush='0 NS_A_ClothChange FX_CenterofMass 1 Color=2,0.25,0.2',
    rhythm='0.25 NS_A_LightningForce FX_CenterofMass 0.5 Color=2.4,1.7,0.7',
    quick_hands='0.45 NS_A_LightningForce FX_WeaponFX_Begin 0.5 Color=2.4,1.7,0.7',
    flow='0 NS_A_LightningForce FX_WeaponFX_Begin 0.8 Color=2.4,1.7,0.7',
    even_keel='0 NS_A_ClothChange FX_CenterofMass 1 Color=2.4,1.7,0.7'}
for _,class in ipairs(STARTERS) do
    for _,id in ipairs(Skills.PASSIVE[class] or {}) do
        assert(List.LOOKS[id] and show(List.LOOKS[id])==LIGHT[id],id)
    end
end

-- The rows
local f=assert(io.open('native/src/fight/classes/classes_rows.h'))
local src=f:read('a')
f:close()
local patches={}
for row,body in src:match('constexpr Patch kClassesPatches%[%] = {\n(.-)\n};')
    :gsub('\n    // (SBOClass_%w+)\n','\n@%1\n'):gmatch('@([%w_]+)\n([^@]*)') do
    for value,field in body:gmatch(', ([^,]+), nullptr},%s*// (%w+)') do
        patches[row..'.'..field]=tonumber((value:gsub('f$','')))
    end
    for value,field in body:gmatch('"([^"]*)"},%s*// (%w+)') do patches[row..'.'..field]=value end
end
assert(patches['SBOClass_VitalCast.NextStepAlias']=='SBOClass_VitalBlow' and patches['SBOClass_BurstCast.Duration']==0.7)
-- What the header puts into a field of a row, itself or through the row of ours it copies, nil where the game's row says.
local copies={}
for row,from in src:gmatch('{Table::%w+, "(%w+_%w+)", "([%w_]+)"') do copies[row]=from end
local function held(row,field)
    while row do
        if patches[row..'.'..field]~=nil then return patches[row..'.'..field] end
        row=copies[row]
    end
end
assert(held('SBOClass_VitalHeal','ActiveShowPath')=='' and held('SBOClass_VitalHeal','CalculationValue')==15)
local Steps,Nodes=require('fight.classes.progress.steps'),require('fight.classes.progress.skill_nodes')
local taken,of,first={},{},{}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    of[r[2]]=r[1]
    for _,c in ipairs(r[4]) do
        taken[r[2]..'.'..c[1]]='the read-back'
        if c[1]=='FirstSkillActiveAlias' then first[r[2]]=c[3] end
    end
end
for id in pairs(Nodes) do for _,e in ipairs(Steps.rows(id)) do taken[e[1]..'.'..e[2]]='a step' end end
local STEP={ShowPath='string',Duration='number',NextStepAlias='string',SelfMoveAliasArray='table'}
local EFFECT={ActiveShowPath='string',StartDelayTime='number',bKeepPlayedShowWhenDeactive='boolean'}
local mine={}
for id,l in pairs(List.LOOKS) do
    for row,r in pairs(l.rows or {}) do
        assert(l[r.show],id..' has no '..r.show)
        local table_name=assert(of[row],row..' is no row of ours')
        local kinds=table_name=='EffectTable' and EFFECT or table_name=='SkillActiveStepTable' and STEP or {}
        for field,v in pairs(r.fields) do
            local key=row..'.'..field
            assert(kinds[field] and type(v[1])==kinds[field],key)
            assert(v[2]==nil and (field=='ShowPath' or field=='ActiveShowPath') or type(v[2])==kinds[field],key)
            assert(not taken[key],key..' is '..tostring(taken[key])..'\'s')
            local here=held(row,field)
            assert(here==nil or here==(type(v[1])=='table' and table.concat(v[1],'|') or v[1]),key)
            assert(not mine[key],key..' is written for two skills')
            mine[key]=id
        end
        -- The move is the show of the first step. A later step can only leave its own out.
        if r.show=='move' and r.fields.ShowPath[2]~=nil then assert(r.fields.ShowPath[2]=='None',row)
        elseif r.show=='move' then
            assert(row==(first[Skills.ROW[id]] or Skills.CAST[id]),row..' is not how '..id..' starts')
        end
    end
end
assert(mine['SBOClass_VitalCast.ShowPath']=='vital_strike' and mine['SBOClass_VitalHeal.ActiveShowPath'])
assert(mine['SBOClass_PulseCast.ShowPath']=='heal_pulse' and mine['SBOClass_HealPulse.ActiveShowPath'])
-- The blasts of Shockwave come with its blow
for _,row in ipairs({'SBOClass_Shockwave','SBOClass_Cataclysm'}) do
    assert(List.LOOKS.shockwave.rows[row].fields.StartDelayTime[2]==List.LOOKS.shockwave.lights[1].at,row)
end
-- Frenzy: the second clip is the show of the second step, which starts when that clip is due
local frenzy=List.LOOKS.frenzy
assert(held('SBOClass_FrenzyCast','NextStepAlias')=='SBOClass_FrenzyRise'
    and frenzy.rows.SBOClass_FrenzyRise.show=='after'
    and frenzy.rows.SBOClass_FrenzyCast.fields.Duration[2]==frenzy.after.at)
-- Drop Strike: no later step cuts the clip, and its lights come with the blow
local drop=List.LOOKS.drop_strike
for _,row in ipairs({'SBOClass_DropDive','SBOClass_DropBlow'}) do
    assert(drop.rows[row].fields.ShowPath[2]=='None',row)
end
assert(math.abs(held('SBOClass_DropRise','Duration')+held('SBOClass_DropDive','Duration')-drop.lights[1].at)<1e-6)
print('looks list_test ok')
