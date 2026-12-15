-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/paint.lua: navy and teal exact; a slot's colour by its material's name and parents (skin and
-- hair none, a trim name teal, the rest navy); apply on a fake mesh with Aria's slots: a dynamic instance a painted slot,
-- Base Color Tint navy, her glow and the cape's logo teal at their old strength, a glow name left where it is 0, the
-- values before logged on the first paint of a session only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
_G.FName=function(s) return 'F:'..s end
local Paint=require('fight.classes.trainer.paint')
local N,T=Paint.NAVY,Paint.TEAL
assert(N.R==0.10 and N.G==0.16 and N.B==0.45 and N.A==1)
assert(T.R==0.0 and T.G==0.50 and T.B==0.50 and T.A==1)
assert(Paint.colour({'MI_Rael_Armor'})==N)
assert(Paint.colour({'MI_Rael_Face','MA_Skin_EVE'})==nil)
assert(Paint.colour({'MI_Rael_Hair','MA_CH_Hair'})==nil)
assert(Paint.colour({'MI_Body_SkinTone'})==nil,'skin in the name')
Paint.TRIM={'MI_Rael_Trim'}
assert(Paint.colour({'MI_Rael_Trim_01','MA_CH_Standard_Ver03'})==T)
Paint.TRIM={}
-- the names her materials have (extracted assets of build 26123051)
assert(#Paint.BODY==1 and Paint.BODY[1]=='Base Color Tint')
assert(#Paint.GLOW==2 and Paint.GLOW[1]=='EmissiveColor' and Paint.GLOW[2]=='LogoTint')
-- apply on a fake mesh with her slots: 0 the suit with its orange glow, 1 the mask without a glow, 2 skin, 3 the cape
local set,made,logs={},{},{}
local function mat(name,parent) return {name=name,Parent=parent,GetFullName=function(s) return 'Material '..s.name end} end
local slots={[0]=mat('CH_NPC_Guard_Female_01_01',mat('MA_CH_Monster_Normal')),
    [1]=mat('CH_NPC_Guard_Female_01_Mask',mat('MA_CH_Standard')),
    [2]=mat('CH_NPC_Guard_Female_01_03',mat('MA_Skin_NPC')),
    [3]=mat('MI_CH_NPC_Rael_Cape',mat('MA_CH_NPC_Rael_Cape'))}
local had={[0]={['F:Base Color Tint']={R=1,G=0.61,B=0.57,A=1},['F:EmissiveColor']={R=3,G=1,B=0,A=0}},
    [1]={['F:Base Color Tint']={R=1,G=0.72,B=0.47,A=1},['F:EmissiveColor']={R=0,G=0,B=0,A=0}},
    [3]={['F:LogoTint']={R=1.350836,G=0.275918,B=0,A=1}}}
local function got(i,n) for _,w in ipairs(set) do if w.i==i and w.n==n then return w.v end end end
local mesh={GetNumMaterials=function() return 4 end,GetMaterial=function(_,i) return slots[i] end,
    CreateDynamicMaterialInstance=function(_,i,m,name)
        assert(m==slots[i] and name=='F:None')
        local inst={SetVectorParameterValue=function(_,n,v) set[#set+1]={i=i,n=n,v=v} end,
            K2_GetVectorParameterValue=function(_,n) return had[i][n] or {R=0,G=0,B=0,A=1} end}
        made[#made+1]=i
        return inst
    end}
local U={valid=function(x) return x end,text=function(x) return x end}
local paint=Paint.new({U=U,log=function(m) logs[#logs+1]=m end})
assert(paint.apply(mesh)==3)
assert(#made==3 and made[1]==0 and made[2]==1 and made[3]==3)
assert(got(0,'F:Base Color Tint')==N and got(1,'F:Base Color Tint')==N,'the suit and the mask navy')
local g=got(0,'F:EmissiveColor')
assert(g and g.R==0 and g.G==1.5 and g.B==1.5 and g.A==0,'the suit glows teal at its old strength (3), its own A (0)')
assert(got(1,'F:EmissiveColor')==nil,'no glow where there was none')
local c=got(3,'F:LogoTint')
assert(c and c.R==0 and math.abs(c.G-0.675418)<1e-6 and math.abs(c.B-0.675418)<1e-6,'the cape logo teal')
assert(got(0,'F:LogoTint')==nil and got(3,'F:EmissiveColor')==nil,'a name the material lacks is left')
assert(got(2,'F:Base Color Tint')==nil,'skin left')
assert(#logs==4 and logs[1]:find('slot 0 Material CH_NPC_Guard_Female_01_01',1,true)
    and logs[1]:find('Base Color Tint=1,0.61,0.57,1',1,true) and logs[1]:find('EmissiveColor=3,1,0,0',1,true)
    and logs[3]:find('slot 2 Material CH_NPC_Guard_Female_01_03: skin or hair, left',1,true)
    and logs[4]:find('LogoTint=1.35084,0.275918,0,1',1,true),table.concat(logs,'\n'))
-- the next spawn of the session paints without the log lines
local n=#set
assert(paint.apply(mesh)==3 and #logs==4 and #set==2*n)
print('classes trainer paint_test ok')
