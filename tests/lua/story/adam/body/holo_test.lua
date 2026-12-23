-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/holo.lua with fake components: every slot of SB's Adam body and face gets SB's hologram material with
-- the slot's own textures; a slot with another material or a missing texture leaves them all as they were; a call that
-- fails half way gives every slot its own material back.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Holo=require('story.adam.body.holo')
-- The slots in their order, read from the cooked meshes (material imports of CH_NPC_Adam_01_Body and _Face_Jali).
local BODY={'Adam_2','Adam_1','MI_CH_NPC_Adam_01_Gun','Adam_3'}
local FACE={'MI_CH_NPC_Adam_01_Head_2','MI_CH_NPC_Adam_01_Eyes','MI_Oral','MI_CH_NPC_Adam_01_Beard','MI_CH_NPC_Adam_HR',
    'MI_CH_NPC_Adam_HR','MI_CH_NPC_Adam_01_Tearline','MI_CH_NPC_Zion_Female_01_Eyelashes_4',
    'MI_CH_NPC_Adam_01_Eyeshadow','MI_CH_NPC_Adam_01_Eyebrow','MA_TeethOcculusion_Adam'}
local got={}
for _,p in ipairs(Holo.PARTS) do
    assert(p.asset and p.path:find('/HologramMat/MI_Holograms_',1,true) and p.path:match('/([^/.]+)%.')==p.path:match('[^.]+$'))
    got[p.key]=p.path:match('[^.]+$')
end
local broken
local function component(slots)
    local c={slots={},own={}}
    for i,name in ipairs(slots) do c.slots[i],c.own[i]=name,name end
    function c:GetNumMaterials() return #self.slots end
    function c:GetMaterial(i) return self.slots[i+1] end
    function c:SetMaterial(i,m) self.slots[i+1]=m end
    function c:SetRenderCustomDepth(on) self.depth=on end
    function c:CreateDynamicMaterialInstance(i,parent,name)
        assert(name=='None' and parent)
        if broken==parent then self.slots[i+1]=parent; return nil end
        local mid={parent=parent,tex={}}
        function mid:SetTextureParameterValue(n,t) self.tex[n]=t end
        function mid:SetScalarParameterValue(n,v) self[n]=v end
        self.slots[i+1]=mid
        return mid
    end
    return c
end
local gone
local o={find=function(path) return path~=gone and path or nil end,name=function(m) return m end,
    fname=function(n) return n end,valid=function(x) return x end}
local function dress() local b,f=component(BODY),component(FACE); return b,f,pcall(Holo.dress,{b,f},got,o) end
local function own(c) for i,m in ipairs(c.slots) do if m~=c.own[i] then return false end end return true end
local b,f,ok,why=dress()
assert(ok,why)
local function tex(c,i,n) return (c.slots[i+1].tex[n] or ''):match('[^.]+$') end
assert(b.slots[2].parent=='MI_Holograms_03' and tex(b,1,'BaseColor')=='Cloth_A' and tex(b,1,'AORM')=='Cloth_ORM'
    and tex(b,1,'Normal')=='Cloth_N','his clothes')
assert(tex(b,0,'BaseColor')=='Cross_Backpack_A' and tex(b,2,'BaseColor')=='CH_NPC_Adam_01_Gun_A' and tex(b,3,'BaseColor')=='Neck_A')
assert(f.slots[1].parent=='MI_Holograms_Face_05' and tex(f,0,'BaseColor')=='CH_NPC_Adam_01_Head_A','his face')
assert(f.slots[2].parent=='MI_Holograms_Face_01' and next(f.slots[2].tex)==nil,'SB\'s hologram eye as it is')
assert(f.slots[5].parent=='MI_Holograms_Hair_1' and tex(f,4,'Alpha')=='CH_NPC_Adam_01_Hair_Alpha' and f.slots[6].parent==f.slots[5].parent)
assert(f.slots[4].parent=='MI_Holograms_Face_03' and tex(f,3,'BaseColor')=='CH_NPC_Adam_01_Eyebrow_Alpha','beard and brows share one sheet')
assert(Holo.SLOTS.MA_TeethOcculusion_Adam.tex.Alpha:find('T_A_DefaultBlack',1,true),'a thin sheet is not seen: an empty opacity picture')
for _,c in ipairs({b,f}) do for i,m in ipairs(c.slots) do assert(type(m)=='table','slot '..(i-1)..' kept its own material') end end
for _,c in ipairs({b,f}) do
    assert(c.depth==true,'nothing behind his face shows through it')
    for _,m in ipairs(c.slots) do assert(m.WorldPosOffsetStrength==Holo.TEAR and Holo.TEAR<10,'small tears') end
end
-- another mod's Adam: its material is no slot of ours, nothing changes
local was=BODY[2]; BODY[2]='MI_Other'
b,f,ok,why=dress(); assert(not ok and why:find('MI_Other',1,true) and own(b) and own(f)); BODY[2]=was
gone=Holo.SLOTS.MI_CH_NPC_Adam_01_Eyebrow.tex.BaseColor
b,f,ok,why=dress(); assert(not ok and why:find('CH_NPC_Adam_01_Eyebrow_Alpha',1,true) and own(b) and own(f)); gone=nil
broken='MI_Holograms_Hair_1'
b,f,ok,why=dress(); assert(not ok and own(b) and own(f),'every slot has its own material back')
assert(not b.depth and not f.depth)
print('story.adam body holo_test ok')
