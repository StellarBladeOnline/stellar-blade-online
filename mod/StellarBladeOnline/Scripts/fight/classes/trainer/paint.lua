-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of closet/colour.lua's tint calls (CreateDynamicMaterialInstance with the slot's own material and
-- FName('None'), then SetVectorParameterValue with {R,G,B,A}) and of closet/tints.lua's tint names and skin and hair
-- parents.
-- fight/classes/trainer/paint.lua: Lieutenant Aria's colours, dark navy with teal trim (Schizo, 15 December), on each
-- material slot of her body once a spawn. Every tint name in NAMES is set: a material without one keeps its look. Slots
-- whose material or parent is skin or hair keep theirs. Which slots are trim is not read yet: TRIM is empty until the
-- game test, so all of her is navy. The first paint of a session logs one line a slot (its index, its material, the
-- value of each tint name before the paint, (0,0,0,1) where the material lacks it), so that test can fill TRIM.
-- About ten slots once a spawn: well inside the 8 ms of a frame.
--
-- The game's parts, read again in Ghidra (SB-Win64-Shipping.exe, build 26123051) on 14 Dec 2026, as closet/colour.lua
-- names them (native entry: name pointer, exec pointer):
--   UPrimitiveComponent.CreateDynamicMaterialInstance(ElementIndex int32, SourceMaterial, OptionalName FName) ->
--     MaterialInstanceDynamic: native entry 0x14662ae80 (name 0x146527a58, exec 0x1448f4660). An instance already on
--     the slot is given back; else a new one of the slot's material is made and set on the slot.
--   UPrimitiveComponent.SetMaterial(ElementIndex int32, Material): native entry 0x14662b380 (name 0x1466244c8, exec
--     0x1448f4c20). GetMaterial(ElementIndex int32): native entry 0x14662af60 (name 0x146623118, exec 0x1448f4d90).
--   UMaterialInstanceDynamic.SetVectorParameterValue(ParameterName FName, Value FLinearColor): native entry 0x1465e0ff0
--     (name 0x146578140, exec 0x144883770). It never asks whether the material has the parameter.
--   UMaterialInstanceDynamic.K2_GetVectorParameterValue(ParameterName FName) -> FLinearColor: native entry 0x1465e0f80
--     (name 0x1465dd478, exec 0x144883460). A parameter the material lacks answers (0,0,0,1).
local Paint={}
-- Linear colours. Schizo checks the look in game.
Paint.NAVY={R=0.02,G=0.035,B=0.10,A=1}
Paint.TEAL={R=0.0,G=0.50,B=0.50,A=1}
-- Copy of closet/tints.lua's TINTS: the tint parameters of SB's own materials.
Paint.NAMES={'BaseTint','Base Color Tint','Tint'}
-- Copy of closet/tints.lua's SKIP: the parents of skin and hair. A name with skin in it is left too.
Paint.SKIP={'MA_Skin','MA_CH_Hair'}
-- Parts of material names that get teal. Empty until the game test reads her slots.
Paint.TRIM={}
-- A slot's colour by its material's name and its parents' names (chain): nil for skin or hair, TEAL for trim, else
-- NAVY.
function Paint.colour(chain)
    for _,name in ipairs(chain) do
        if name:lower():find('skin',1,true) then return nil end
        for _,s in ipairs(Paint.SKIP) do if name:find(s,1,true) then return nil end end
    end
    for _,name in ipairs(chain) do
        for _,s in ipairs(Paint.TRIM) do if name:find(s,1,true) then return Paint.TEAL end end
    end
    return Paint.NAVY
end
-- o: U (core/unreal.lua), log(m). apply(mesh) paints a component's slots, gives how many.
function Paint.new(o)
    local U=o.U
    local self={}
    local said=false -- The slots were logged in this session.
    local function name(x)
        local ok,n=pcall(function() return U.text(x:GetFullName()) end)
        return ok and n or '?'
    end
    function self.apply(mesh)
        local count,first=0,not said
        said=true
        local n=0
        pcall(function() n=mesh:GetNumMaterials() or 0 end)
        for i=0,n-1 do
            local mat=U.valid(mesh:GetMaterial(i))
            if mat then
                local chain,p={name(mat)},mat
                for _=1,8 do -- At most 8 materials down the parent chain, as closet/tints.lua reads.
                    local ok,up=pcall(function() return U.valid(p.Parent) end)
                    if not (ok and up) then break end
                    p=up
                    chain[#chain+1]=name(p)
                end
                local colour=Paint.colour(chain)
                if not colour then
                    if first then o.log(('aria paint: slot %d %s: skin or hair, left'):format(i,chain[1])) end
                else
                    local inst=U.valid(mesh:CreateDynamicMaterialInstance(i,mat,FName('None')))
                    if inst then
                        if first then
                            local was={}
                            for _,t in ipairs(Paint.NAMES) do
                                local ok,v=pcall(function() return inst:K2_GetVectorParameterValue(FName(t)) end)
                                was[#was+1]=ok and type(v)=='table' and tonumber(v.R)
                                    and ('%s=%g,%g,%g,%g'):format(t,v.R,v.G,v.B,v.A) or t..'=?'
                            end
                            o.log(('aria paint: slot %d %s (%s): %s'):format(i,chain[1],
                                table.concat(chain,' < ',2),table.concat(was,' ')))
                        end
                        for _,t in ipairs(Paint.NAMES) do inst:SetVectorParameterValue(FName(t),colour) end
                        count=count+1
                    end
                end
            end
        end
        return count
    end
    return self
end
return Paint
