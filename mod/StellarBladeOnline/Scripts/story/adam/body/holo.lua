-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/holo.lua: the hologram look of Adam's body (Schizo, 21 Dec 2026: the Adam in SBO Xion is a hologram).
-- SB has a hologram of Raven: material instances of MA_Holograms for each kind of slot. Each slot of Adam gets the one
-- of its kind as a dynamic instance with the slot's own textures. All slots or none: another mod's Adam, with a
-- material that is not in SLOTS, stays as he is.
--
-- Read from the game's pakchunk0 on 21 Dec 2026 (retoc to-legacy, UAssetGUI):
--   MI_Holograms_03 is the suit's (BaseColor, AORM, Normal). Face_05 is the head's, with the same three. Face_01 is the
--   eye's with an eye picture of its own (T_eye_Map_edit). Face_04 is the teeth's. Face_03 takes its opacity from
--   BaseColor (static switch UseBaseColoToAlpha) and is the brows'. Hair_1 takes its opacity from Alpha. All are
--   translucent and unlit; MA_Holograms is cooked for skinned meshes (bUsedWithSkeletalMesh, bUsedWithMorphTargets).
--   Adam's slots and their textures: the material imports of CH_NPC_Adam_01_Body and CH_NPC_Adam_01_Face_Jali, and
--   those of each material. CH_NPC_Adam_01_Beard_A and _Eyebrow_Alpha hold the same strands at the same places.
-- The engine's calls, read in Ghidra (SB-Win64-Shipping.exe, build 26123051), native entries: GetNumMaterials
-- 0x14662af80, GetMaterial 0x14662af60, SetMaterial 0x14662b380, CreateDynamicMaterialInstance 0x14662ae80 (exec
-- 0x1448f4660: a SourceMaterial is set on the slot first), SetTextureParameterValue 0x1465e0fd0 (exec 0x144883de0 reads
-- a name and an object and calls FUN_14430e910(this, name, texture)), SetScalarParameterValue (name 0x146577870).
-- UPrimitiveComponent's SetRenderCustomDepth (name 0x146624690) and bRenderCustomDepth (name 0x1461462b8).
-- MA_Holograms writes custom depth (AllowTranslucentCustomDepthWrites) and hides what lies behind it. On a mesh without
-- custom depth his eyeballs, teeth and the far side of his head show through his face (film of 23 December 2026).
-- TEAR: cm, how far the bands that run over him tear sideways. SB's 30 tears his head apart in a close shot.
local Holo={TEAR=4}
local RAVEN='/Game/Art/Character/Monster/CH_M_NA_53/Materials/HologramMat/MI_Holograms_'
local ADAM='/Game/Art/Character/NPC/CH_NPC_Adam_01/'
local ORAL='/Game/Art/Character/Generic/GlobalMasterMaterials/Oral/CH_MaleOral_01_'
local function named(path) return path..'.'..path:match('[^/]+$') end
Holo.PARTS={}
for _,l in ipairs({{'cloth','03'},{'head','Face_05'},{'eyes','Face_01'},{'teeth','Face_04'},{'strands','Face_03'},
    {'hair','Hair_1'}}) do
    Holo.PARTS[#Holo.PARTS+1]={key='holo_'..l[1],asset=true,path=named(RAVEN..l[2])}
end
-- look, and its textures: base, a, orm and n are the names a set of SB's textures ends with.
local function set(look,base,a,orm,n)
    return {look='holo_'..look,tex={BaseColor=named(base..a),AORM=orm and named(base..orm),Normal=n and named(base..n)}}
end
local NEW,OLD=ADAM..'Renewal/Textures/',ADAM..'Textures/CH_NPC_Adam_01_'
-- The thin sheets of the face (tears, lashes, the shadow over the eyes and the teeth) are not seen. Raven's Face_02
-- draws them black: a bar over his mouth and his eyes (seen in game on 23 December 2026). Hair_1 with an empty opacity
-- picture draws nothing.
local EMPTY='/Game/Art/FX/Tex/Default/T_A_DefaultBlack.T_A_DefaultBlack'
local none={look='holo_hair',tex={Alpha=EMPTY,AORM=EMPTY}}
Holo.SLOTS={ -- By the name of the material SB has on the slot.
    Adam_1=set('cloth',NEW..'Cloth','_A','_ORM','_N'),
    Adam_2=set('cloth',NEW..'Cross_Backpack','_A','_ORM','_N'),
    Adam_3=set('cloth',NEW..'Neck','_A','_ORM','_N'),
    MI_CH_NPC_Adam_01_Gun=set('cloth',OLD..'Gun','_A','_ORM','_N'),
    MI_CH_NPC_Adam_01_Head_2=set('head',OLD..'Head','_A','_ORSS','_N'),
    MI_CH_NPC_Adam_01_Eyes={look='holo_eyes',tex={}},
    MI_Oral=set('teeth',ORAL,'A',nil,'N'),
    MI_CH_NPC_Adam_01_Beard=set('strands',OLD,'Eyebrow_Alpha'),
    MI_CH_NPC_Adam_01_Eyebrow=set('strands',OLD,'Eyebrow_Alpha'),
    -- Hair_1's own AORM is laid out for Raven's hair.
    MI_CH_NPC_Adam_HR={look='holo_hair',tex={Alpha=named(OLD..'Hair_Alpha'),
        AORM=EMPTY}},
    MI_CH_NPC_Adam_01_Tearline=none,MI_CH_NPC_Zion_Female_01_Eyelashes_4=none,MI_CH_NPC_Adam_01_Eyeshadow=none,
    MA_TeethOcculusion_Adam=none,
}
-- The look on every slot of the components meshes. got: PARTS' objects by key. o: find(path) a texture in memory (his
-- own materials hold them), name(material), fname(text), valid(object). Raises with every slot as it was.
function Holo.dress(meshes,got,o)
    local plan={}
    for _,c in ipairs(meshes) do
        for i=0,c:GetNumMaterials()-1 do
            local was=c:GetMaterial(i)
            local name=o.name(was)
            local s=assert(Holo.SLOTS[name],'no look for his material '..tostring(name))
            local p={c=c,i=i,was=was,look=assert(got[s.look],s.look..' is not loaded'),tex={}}
            for param,path in pairs(s.tex) do
                p.tex[param]=assert(o.find(path),path:match('[^.]+$')..' is not in memory')
            end
            plan[#plan+1]=p
        end
    end
    local ok,why=pcall(function()
        for _,p in ipairs(plan) do
            local mid=assert(o.valid(p.c:CreateDynamicMaterialInstance(p.i,p.look,o.fname('None'))),'no instance')
            for param,t in pairs(p.tex) do mid:SetTextureParameterValue(o.fname(param),t) end
            mid:SetScalarParameterValue(o.fname('WorldPosOffsetStrength'),Holo.TEAR)
        end
        for _,c in ipairs(meshes) do c:SetRenderCustomDepth(true) end
    end)
    if not ok then
        for _,p in ipairs(plan) do pcall(p.c.SetMaterial,p.c,p.i,p.was) end
        for _,c in ipairs(meshes) do pcall(c.SetRenderCustomDepth,c,false) end
        error(why,0)
    end
end
return Holo
