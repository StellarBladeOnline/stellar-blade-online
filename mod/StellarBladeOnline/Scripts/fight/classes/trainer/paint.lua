-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of closet/colour.lua's tint calls (CreateDynamicMaterialInstance with the slot's own material and
-- FName('None'), then SetVectorParameterValue with {R,G,B,A}) and of closet/tints.lua's skin and hair parents.
-- fight/classes/trainer/paint.lua: Lieutenant Aria's colours, dark navy with teal trim (Schizo, 15 December), on each
-- material slot of her body once a spawn. Slots whose material or parent is skin or hair are never navy.
-- Her materials' parameters, read in the extracted assets of build 26123051 (base paks, 15 Dec 2026):
--   CH_NPC_Guard_Female_01_01 and _02 (parent MA_CH_Monster_Normal) and _Mask (parent MA_CH_Standard): 'Base Color
--     Tint', a multiplier of the Basecolor texture, near white in SB's own values ((1,0.61,0.57) on _01). Both masters
--     also have 'EmissiveColor' and 'EmissivePower'. _01 sets EmissiveColor (3,1,0,0) at EmissivePower 50: her
--     orange glow.
--   Both masters also have the scalar 'Desaturation' (0 by default, no MI sets it). Her red parts are red in the
--     Basecolor textures: _02's chest panel and lace (CH_NPC_Guard_Female_02_A) and the whole mask
--     (CH_NPC_Guard_Female_Mask_A) are orange-red. A tint multiplies: navy times red is dark red, never blue. So every
--     body slot gets Desaturation GREY too (an experiment: if the master greys before the tint, the red turns navy).
--   MI_CH_NPC_Rael_Cape (parent MA_CH_NPC_Rael_Cape): no tint of the body. 'LogoTint' (1.35,0.28,0) is its orange.
--   _03 (parent MA_Skin_NPC) is skin: vector 'BaseTint' (0.92,0.68,0.69,0). It renders cold blue-grey on her body
--     before any paint, so it gets WARM (an experiment: not navy, Paint.SKIP still keeps navy off every skin).
--   MI_CH_NPC_Rael_Cape: its gold honeycomb is a lookup in T_ThinFilm_Spectrum_COLOR (U 16/256 gold, 96/256 teal). The
--     MI sets scalar 'UOffset' 0, the likely shift of that U; also 'CapeIntensity' 0.5, 'Intensity' 0.34,
--     'HDR_Intensity' 0.3. The slot whose parent is MA_CH_NPC_Rael_Cape gets UOffset CAPE_UOFFSET.
-- BODY names get NAVY (TEAL on a TRIM slot): a material without one keeps its look. GLOW names are recoloured to TEAL
-- times the largest of their old R, G and B, so the glow keeps its strength, with their old A (0 on _01's
-- EmissiveColor); a GLOW name whose old R, G and B are all 0 (the material lacks it, or it does not glow) is left.
-- TRIM is empty: the glow and the cape's logo are her trim. The first paint of a session logs one line a slot (its
-- index, its material, the value of each name before the paint, (0,0,0,1) where the material lacks it), the cape's
-- scalars and the skin's BaseTint. cape(u, name) (a cape scalar of CAPE_TUNE, UOffset without a name), grey(v) and
-- skin(on) (sbo class aria) change her body at once and her next spawns.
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
-- Read again in Ghidra on 15 Dec 2026 (native entries at 0x1465e0f40..0x1465e0ff0, 16 bytes each):
--   UMaterialInstanceDynamic.SetScalarParameterValue(ParameterName FName, Value float): native entry 0x1465e0fb0 (name
--     0x146577870, exec 0x144884430: reads the name and the float, calls FUN_14430d4a0).
--   UMaterialInstanceDynamic.SetVectorParameterValue: native entry 0x1465e0ff0 (name 0x146578140, exec 0x144883770:
--     reads the name and the FLinearColor, calls FUN_14430d370).
--   UMaterialInstanceDynamic.K2_GetScalarParameterValue(ParameterName FName) -> float: native entry 0x1465e0f40 (name
--     0x1465dc748, exec 0x144884120): its own ScalarParameterValues (+0xe0, count +0xe8, 36 bytes each, value at
--     +0x10), else its Parent's (+0xd0, vtable +0x3b8), else 0.
local Paint={}
-- Linear colours. NAVY multiplies her near white Basecolor (0.02,0.035,0.10 read as black in the 15 December test).
-- Schizo checks the look in game.
Paint.NAVY={R=0.10,G=0.16,B=0.45,A=1}
Paint.TEAL={R=0.0,G=0.50,B=0.50,A=1}
Paint.BODY={'Base Color Tint'}
Paint.GLOW={'EmissiveColor','LogoTint'}
-- Copy of closet/tints.lua's SKIP: the parents of skin and hair. A name with skin in it is left too.
Paint.SKIP={'MA_Skin','MA_CH_Hair'}
-- Parts of material names that get teal. Empty until the game test reads her slots.
Paint.TRIM={}
Paint.CAPE='MA_CH_NPC_Rael_Cape' -- The cape's parent.
Paint.CAPE_SCALARS={'UOffset','CapeIntensity','Intensity','HDR_Intensity'} -- Logged once.
Paint.CAPE_UOFFSET=0.375 -- game test picks the value (sbo class aria cape <u>)
-- The cape's scalars sbo class aria cape <name> <v> sets (MA_CH_NPC_Rael_Cape's; which spreads the honeycomb's
-- spectrum is not known: the game test tries them).
Paint.CAPE_TUNE={'UOffset','scale','Exponet','Intensity','CapeIntensity','HDR_Intensity','Noise_UV'}
Paint.GREY=1 -- Desaturation on her body slots (not the cape, never skin): game test picks the value (aria grey <v>)
Paint.SKIN='MA_Skin_NPC' -- The parent of her skin slot.
Paint.WARM={R=1,G=0.8,B=0.7} -- Her skin's BaseTint; A stays as read.
local function under(chain,s) -- One of the parents' names has s.
    for i=2,#chain do if chain[i]:find(s,1,true) then return true end end
    return false
end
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
    local tune,grey,warm={UOffset=Paint.CAPE_UOFFSET},Paint.GREY,true -- sbo class aria's values.
    local cape,skin,was=nil,nil,nil -- The last body's cape and skin instances, the skin's BaseTint as read.
    local body={} -- The last body's other painted instances.
    local rgb=Paint.WARM -- The skin's BaseTint while warm: Paint.WARM, or the one sbo class aria skin <r,g,b> set.
    local function tint() return warm and {R=rgb.R,G=rgb.G,B=rgb.B,A=was.A} or was end
    -- A cape scalar (UOffset without a name): true when set on her body now, false for her next spawn.
    function self.cape(v,name)
        name=name or 'UOffset'
        tune[name]=v
        local inst=cape and U.valid(cape)
        if inst then inst:SetScalarParameterValue(FName(name),v) end
        return inst~=nil
    end
    -- Desaturation on her body slots: true when set on her body now, false for her next spawn.
    function self.grey(v)
        grey=v
        local now=false
        for _,b in ipairs(body) do
            local inst=U.valid(b)
            if inst then inst:SetScalarParameterValue(FName('Desaturation'),v) now=true end
        end
        return now
    end
    -- Her skin warm (on, with the BaseTint colour {R,G,B} when given) or as the game has it: true when set on her body
    -- now, false for her next spawn.
    function self.skin(on,colour)
        warm=on
        if colour then rgb=colour end
        local inst=skin and U.valid(skin)
        if inst then inst:SetVectorParameterValue(FName('BaseTint'),tint()) end
        return inst~=nil
    end
    local function name(x)
        local ok,n=pcall(function() return U.text(x:GetFullName()) end)
        return ok and n or '?'
    end
    function self.apply(mesh)
        local count,first=0,not said
        said=true
        cape,skin,body=nil,nil,{}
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
                if not colour and under(chain,Paint.SKIN) then
                    skin=U.valid(mesh:CreateDynamicMaterialInstance(i,mat,FName('None')))
                    if skin then
                        local ok,v=pcall(function() return skin:K2_GetVectorParameterValue(FName('BaseTint')) end)
                        v=ok and type(v)=='table' and v or {}
                        was={R=tonumber(v.R) or 0,G=tonumber(v.G) or 0,B=tonumber(v.B) or 0,A=tonumber(v.A) or 0}
                        if warm then skin:SetVectorParameterValue(FName('BaseTint'),tint()) end
                        if first then
                            local w=tint()
                            o.log(('aria paint: slot %d %s: skin, BaseTint=%g,%g,%g,%g %s %g,%g,%g,%g'):format(i,
                                chain[1],was.R,was.G,was.B,was.A,warm and 'warmed to' or 'left',w.R,w.G,w.B,w.A))
                        end
                        count=count+1
                    end
                elseif not colour then
                    if first then o.log(('aria paint: slot %d %s: skin or hair, left'):format(i,chain[1])) end
                else
                    local inst=U.valid(mesh:CreateDynamicMaterialInstance(i,mat,FName('None')))
                    if inst then
                        local was,glow={},{}
                        for _,t in ipairs(Paint.GLOW) do
                            local ok,v=pcall(function() return inst:K2_GetVectorParameterValue(FName(t)) end)
                            local top=ok and type(v)=='table' and math.max(tonumber(v.R) or 0,tonumber(v.G) or 0,
                                tonumber(v.B) or 0) or 0
                            if top>0 then
                                glow[t]={R=Paint.TEAL.R*top,G=Paint.TEAL.G*top,B=Paint.TEAL.B*top,A=tonumber(v.A) or 0}
                            end
                        end
                        if first then
                            for _,list in ipairs({Paint.BODY,Paint.GLOW}) do
                                for _,t in ipairs(list) do
                                    local ok,v=pcall(function() return inst:K2_GetVectorParameterValue(FName(t)) end)
                                    was[#was+1]=ok and type(v)=='table' and tonumber(v.R)
                                        and ('%s=%g,%g,%g,%g'):format(t,v.R,v.G,v.B,v.A) or t..'=?'
                                end
                            end
                            if under(chain,Paint.CAPE) then
                                for _,t in ipairs(Paint.CAPE_SCALARS) do
                                    local ok,v=pcall(function() return inst:K2_GetScalarParameterValue(FName(t)) end)
                                    was[#was+1]=ok and tonumber(v) and ('%s=%g'):format(t,v) or t..'=?'
                                end
                                was[#was]=was[#was]..(', UOffset now %g'):format(tune.UOffset)
                            end
                            o.log(('aria paint: slot %d %s (%s): %s'):format(i,chain[1],
                                table.concat(chain,' < ',2),table.concat(was,' ')))
                        end
                        if under(chain,Paint.CAPE) then
                            cape=inst
                            for _,t in ipairs(Paint.CAPE_TUNE) do
                                if tune[t] then inst:SetScalarParameterValue(FName(t),tune[t]) end
                            end
                        else
                            body[#body+1]=inst
                            inst:SetScalarParameterValue(FName('Desaturation'),grey)
                        end
                        for _,t in ipairs(Paint.BODY) do inst:SetVectorParameterValue(FName(t),colour) end
                        for _,t in ipairs(Paint.GLOW) do
                            if glow[t] then inst:SetVectorParameterValue(FName(t),glow[t]) end
                        end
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
