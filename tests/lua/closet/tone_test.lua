-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- closet/tone.lua over fakes: each part's mesh, each slot's parent chain and the values set along it; a missing part
-- or studio is said, never raised; sbo closet tone answers its summary.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayer=function() return nil end}
local Tone=require('closet.tone')

local function obj(name,fields)
    local o=fields or {}
    function o:IsValid() return true end
    function o:GetFullName() return 'Class '..name end
    o.type=function() return 'UObject' end
    return o
end
-- A UE4SS array of values: ForEach(f) with (index, element) where element:get() is the struct.
local function arr(list)
    return {ForEach=function(_,f) for i,v in ipairs(list) do f(i,{get=function() return v end}) end end}
end
local function vec(name,r,g,b,a) return {ParameterInfo={Name=name},ParameterValue={R=r,G=g,B=b,A=a}} end
local function sca(name,x) return {ParameterInfo={Name=name},ParameterValue=x} end

local base=obj('/Game/MA_Skin_EVE')
local mi=obj('/Game/MI_ESK2',{Parent=base,ScalarParameterValues=arr({sca('Roughness',0.5)})})
local mid=obj('/Game/Body.MID_1',{Parent=mi,VectorParameterValues=arr({vec('ML_STK_SkinTint',1,0.8,0.7,1)})})
local function comp(name,mesh,mats)
    return obj(name,{SkeletalMesh=mesh and obj(mesh) or nil,GetNumMaterials=function() return #mats end,
        LightingChannels=name=='Mesh' and {bChannel0=true,bChannel1=false,bChannel2=false} or nil,
        GetMaterial=function(_,i) return mats[i+1] end})
end
local pawn=obj('eve',{Mesh=comp('Mesh','/Game/CH_P_EVE_09',{mid}),Mesh_Face=comp('Face','/Game/SK_HEX_Face',{})})
local logs={}
local ok,line=Tone.report({log=function(l) logs[#logs+1]=l end,pawn=function() return pawn end,
    studio=function() return nil end})
assert(ok and line=='closet: tone of world EVE and no studio in UE4SS.log (5 lines)',line)
assert(logs[1]=='tone world Mesh: mesh /Game/CH_P_EVE_09, lighting 100',logs[1])
assert(logs[2]=='  slot 0: /Game/Body.MID_1 < /Game/MI_ESK2 < /Game/MA_Skin_EVE | vec ML_STK_SkinTint=1.000,0.800,'
    ..'0.700,1.000; sca Roughness=0.500',logs[2])
assert(logs[3]=='tone world Mesh_Face: mesh /Game/SK_HEX_Face, lighting ?',logs[3])
assert(logs[4]=='tone studio MeshBody: none' and logs[5]=='tone studio Mesh_Face_Jali: none',logs[4])
-- A component whose material read raises still gives its mesh line and the slot as none.
local bad=comp('Bad','/Game/X',{})
bad.GetNumMaterials=function() return 1 end
bad.GetMaterial=function() error('gone') end
local l=Tone.lines('tone x',bad)
assert(#l==2 and l[2]=='  slot 0: none',l[2])
-- sbo closet tone runs the report; another word after it is refused.
local Cmd=require('closet.commands').new({log=function() end})
local fine,said=Cmd.closet('tone','extra')
assert(not fine and said:find('|tone]',1,true),said)
print('tone_test ok')
