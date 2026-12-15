-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/paint.lua: navy and teal exact; a slot's colour by its material's name and parents (skin and
-- hair none, a trim name teal, the rest navy); apply on a fake mesh: a dynamic instance a painted slot, every tint name
-- set, the values before logged on the first paint of a session only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
_G.FName=function(s) return 'F:'..s end
local Paint=require('fight.classes.trainer.paint')
local N,T=Paint.NAVY,Paint.TEAL
assert(N.R==0.02 and N.G==0.035 and N.B==0.10 and N.A==1)
assert(T.R==0.0 and T.G==0.50 and T.B==0.50 and T.A==1)
assert(Paint.colour({'MI_Rael_Armor'})==N)
assert(Paint.colour({'MI_Rael_Face','MA_Skin_EVE'})==nil)
assert(Paint.colour({'MI_Rael_Hair','MA_CH_Hair'})==nil)
assert(Paint.colour({'MI_Body_SkinTone'})==nil,'skin in the name')
Paint.TRIM={'MI_Rael_Trim'}
assert(Paint.colour({'MI_Rael_Trim_01','MA_CH_Standard_Ver03'})==T)
Paint.TRIM={}
assert(#Paint.NAMES==3 and Paint.NAMES[1]=='BaseTint' and Paint.NAMES[2]=='Base Color Tint' and Paint.NAMES[3]=='Tint')
-- apply on a fake mesh: slot 0 armour, slot 1 skin
local set,made,logs={},{},{}
local function mat(name,parent) return {name=name,Parent=parent,GetFullName=function(s) return 'Material '..s.name end} end
local slots={[0]=mat('MI_Rael_Armor',mat('MA_CH_Standard_Ver03')),[1]=mat('MI_Rael_Face',mat('MA_Skin_EVE'))}
local mesh={GetNumMaterials=function() return 2 end,GetMaterial=function(_,i) return slots[i] end,
    CreateDynamicMaterialInstance=function(_,i,m,name)
        assert(m==slots[i] and name=='F:None')
        local inst={SetVectorParameterValue=function(_,n,v) set[#set+1]=i..' '..n..' '..v.R end,
            K2_GetVectorParameterValue=function() return {R=0,G=0,B=0,A=1} end}
        made[#made+1]=i
        return inst
    end}
local U={valid=function(x) return x end,text=function(x) return x end}
local paint=Paint.new({U=U,log=function(m) logs[#logs+1]=m end})
assert(paint.apply(mesh)==1)
assert(#made==1 and made[1]==0 and #set==3 and set[2]=='0 F:Base Color Tint 0.02',set[2])
assert(#logs==2 and logs[1]:find('slot 0 Material MI_Rael_Armor',1,true) and logs[1]:find('BaseTint=0,0,0,1',1,true)
    and logs[2]:find('slot 1 Material MI_Rael_Face: skin or hair, left',1,true),table.concat(logs,'\n'))
-- the next spawn of the session paints without the log lines
assert(paint.apply(mesh)==1 and #logs==2 and #set==6)
print('classes trainer paint_test ok')
