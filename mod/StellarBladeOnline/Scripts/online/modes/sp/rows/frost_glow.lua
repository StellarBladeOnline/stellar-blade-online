-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The half second of blue light on EVE's body at each new slow from a Rusher (the row SBOStrain_Frost): a copy of the
-- potion's glow Show in its own package, in the root set, with a blue material and without its particles, sound and
-- rumble. The row's ActiveShowPath names it, so the game plays it when the slow starts. SB adds "/Game/Art/Show/"
-- before that path. The Show and the material come from the keep (core/keep.lua): nothing is loaded here.
local U=require('core.unreal')
local Keep=require('core.keep')
local Glow={SECONDS=0.5,NAME='SBOStrainFrost',ROW='SBOStrain_Frost'}
local PACKAGE='CH_P_EVE_01/Basic/P_Eve_GunNikke_Potion'
Glow.SHOW='/Game/Art/Show/'..PACKAGE..'.P_Eve_GunNikke_Potion'
Glow.MATERIAL='/Game/Art/FX/Char/PC/Skill/BurstStance/MI_A_ObjDecal_MassiveAtk_1.MI_A_ObjDecal_MassiveAtk_1'
Glow.PATH=PACKAGE..'.'..Glow.NAME
local PUBLIC,ROOT_SET=0x1,0x40000000 -- RF_Public; EInternalObjectFlags::RootSet: the game never collects it.

local function build(template,material)
    local full='/Game/Art/Show/'..Glow.PATH
    -- A Lua reload finds the one it built. A miss can raise.
    local ok,show=pcall(StaticFindObject,full)
    show=ok and U.valid(show) or assert(U.valid(StaticConstructObject(template:GetClass(),template:GetOuter(),
        FName(Glow.NAME,1),PUBLIC,ROOT_SET,false,false,template)),'not made')
    local function key(name)
        local k=assert(U.valid(StaticFindObject(full..':'..name)),name..' is missing')
        assert(U.address(k:GetOuter())==U.address(show),name..' is not its own')
        return k
    end
    local decal=key('SBShowDecalKey_0')
    decal.DecalMaterial=material
    decal.LifeTime=Glow.SECONDS
    decal.Duration=Glow.SECONDS
    for _,name in ipairs({'SBShowParticleKey_2','SBShowSoundKey_1','SBShowVibrationKey_1'}) do key(name).bEnable=false end
    show.EndTime=Glow.SECONDS
    local row=assert(U.value_of(U.find('/Game/Local/Data/EffectTable.EffectTable'):FindRow(Glow.ROW)),'no row')
    row.ActiveShowPath=Glow.PATH
    assert(U.text(row.ActiveShowPath)==Glow.PATH,'the row reads '..U.text(row.ActiveShowPath))
end

-- log(line). tick(): each 250 ms pass once the strains' rows are in. One try: a failed one leaves the slow without it.
function Glow.new(log)
    Keep.want({Glow.SHOW,Glow.MATERIAL})
    local done=false
    return {tick=function()
        if done then return end
        local template,material=Keep.get(Glow.SHOW),Keep.get(Glow.MATERIAL)
        if not template or not material then return end
        done=true
        local ok,e=pcall(build,template,material)
        log(ok and 'strains: the frost glow is ready' or 'strains: no frost glow: '..U.why(e))
    end}
end
return Glow
