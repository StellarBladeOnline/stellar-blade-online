-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/paint.lua: navy and teal exact; a slot's colour by its material's name and parents (skin and
-- hair none, a trim name teal, the rest navy); apply on a fake mesh with Aria's slots: a dynamic instance a painted slot,
-- Base Color Tint navy, her glow and the cape's logo teal at their old strength, a glow name left where it is 0, the
-- values before logged on the first paint of a session only. The cape (parent MA_CH_NPC_Rael_Cape) gets UOffset
-- CAPE_UOFFSET and logs its scalars; the NPC skin (parent MA_Skin_NPC) gets BaseTint warm with its own A, never navy;
-- cape(u) and skin(on) change both on the last body at once, or for the next spawn.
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
assert(Paint.CAPE_UOFFSET==0.375 and Paint.CAPE=='MA_CH_NPC_Rael_Cape' and Paint.SKIN=='MA_Skin_NPC')
assert(Paint.WARM.R==1 and Paint.WARM.G==0.8 and Paint.WARM.B==0.7)
local had={[0]={['F:Base Color Tint']={R=1,G=0.61,B=0.57,A=1},['F:EmissiveColor']={R=3,G=1,B=0,A=0}},
    [1]={['F:Base Color Tint']={R=1,G=0.72,B=0.47,A=1},['F:EmissiveColor']={R=0,G=0,B=0,A=0}},
    [2]={['F:BaseTint']={R=0.92,G=0.68,B=0.69,A=0}},
    [3]={['F:LogoTint']={R=1.350836,G=0.275918,B=0,A=1}}}
local scalars={[3]={['F:UOffset']=0,['F:CapeIntensity']=0.5,['F:Intensity']=0.34,['F:HDR_Intensity']=0.3}}
local function got(i,n) for _,w in ipairs(set) do if w.i==i and w.n==n then return w.v end end end
local mesh={GetNumMaterials=function() return 4 end,GetMaterial=function(_,i) return slots[i] end,
    CreateDynamicMaterialInstance=function(_,i,m,name)
        assert(m==slots[i] and name=='F:None')
        local inst={SetVectorParameterValue=function(_,n,v) set[#set+1]={i=i,n=n,v=v} end,
            SetScalarParameterValue=function(_,n,v) set[#set+1]={i=i,n=n,v=v} end,
            K2_GetVectorParameterValue=function(_,n) return had[i][n] or {R=0,G=0,B=0,A=1} end,
            K2_GetScalarParameterValue=function(_,n) return (scalars[i] or {})[n] or 0 end}
        made[#made+1]=i
        return inst
    end}
local U={valid=function(x) return x end,text=function(x) return x end}
local paint=Paint.new({U=U,log=function(m) logs[#logs+1]=m end})
assert(paint.cape(0.5)==false and paint.skin(true)==false,'no body yet: for the next spawn')
paint.cape(Paint.CAPE_UOFFSET)
assert(paint.apply(mesh)==4)
assert(#made==4 and made[1]==0 and made[2]==1 and made[3]==2 and made[4]==3)
assert(got(0,'F:Base Color Tint')==N and got(1,'F:Base Color Tint')==N,'the suit and the mask navy')
local g=got(0,'F:EmissiveColor')
assert(g and g.R==0 and g.G==1.5 and g.B==1.5 and g.A==0,'the suit glows teal at its old strength (3), its own A (0)')
assert(got(1,'F:EmissiveColor')==nil,'no glow where there was none')
local c=got(3,'F:LogoTint')
assert(c and c.R==0 and math.abs(c.G-0.675418)<1e-6 and math.abs(c.B-0.675418)<1e-6,'the cape logo teal')
assert(got(0,'F:LogoTint')==nil and got(3,'F:EmissiveColor')==nil,'a name the material lacks is left')
assert(got(2,'F:Base Color Tint')==nil,'skin never navy')
local w=got(2,'F:BaseTint')
assert(w and w.R==1 and w.G==0.8 and w.B==0.7 and w.A==0,'skin warm, its own A')
assert(got(3,'F:UOffset')==0.375 and got(0,'F:UOffset')==nil and got(2,'F:UOffset')==nil,'UOffset on the cape only')
-- her red Basecolor parts: Desaturation (a scalar of MA_CH_Monster_Normal and MA_CH_Standard) greys the navy slots
assert(Paint.GREY==1)
assert(got(0,'F:Desaturation')==1 and got(1,'F:Desaturation')==1,'the suit and the mask grey under the navy')
assert(got(2,'F:Desaturation')==nil and got(3,'F:Desaturation')==nil,'not the skin, not the cape')
assert(#logs==4 and logs[1]:find('slot 0 Material CH_NPC_Guard_Female_01_01',1,true)
    and logs[1]:find('Base Color Tint=1,0.61,0.57,1',1,true) and logs[1]:find('EmissiveColor=3,1,0,0',1,true)
    and logs[3]:find('slot 2 Material CH_NPC_Guard_Female_01_03: skin, BaseTint=0.92,0.68,0.69,0 warmed to 1,0.8,0.7,0',
        1,true)
    and logs[4]:find('LogoTint=1.35084,0.275918,0,1',1,true)
    and logs[4]:find('UOffset=0 CapeIntensity=0.5 Intensity=0.34 HDR_Intensity=0.3, UOffset now 0.375',1,true),
    table.concat(logs,'\n'))
-- live: the cape's UOffset and the skin's warmth change on the body at once
local n=#set
assert(paint.cape(0.1)==true and got(3,'F:UOffset')==0.375 and set[#set].n=='F:UOffset' and set[#set].v==0.1)
assert(paint.skin(false)==true)
w=set[#set]
assert(w.i==2 and w.n=='F:BaseTint' and w.R==nil and w.v.R==0.92 and w.v.B==0.69 and w.v.A==0,'skin off: its own tint')
assert(paint.skin(true)==true and set[#set].v.R==1 and set[#set].v.G==0.8)
-- live: Desaturation on every body slot of her last spawn; a cape scalar by its name
assert(paint.grey(0.5)==true and got(0,'F:Desaturation')==1 and set[#set].v==0.5 and set[#set-1].v==0.5)
assert(set[#set-1].i==0 and set[#set].i==1 and set[#set].n=='F:Desaturation')
assert(paint.cape(0.2,'scale')==true and set[#set].i==3 and set[#set].n=='F:scale' and set[#set].v==0.2)
for _,s in ipairs({'UOffset','scale','Exponet','Intensity','CapeIntensity','HDR_Intensity','Noise_UV'}) do
    local found=false
    for _,t in ipairs(Paint.CAPE_TUNE) do found=found or t==s end
    assert(found,s)
end
-- the next spawn of the session paints without the log lines, with the values set live
paint.skin(false)
n=#set
assert(paint.apply(mesh)==4 and #logs==4)
local last={}
for k=n+1,#set do last[set[k].i..set[k].n]=set[k].v end
assert(last['3F:UOffset']==0.1 and last['2F:BaseTint']==nil,'skin off: left as it was, cape at the live value')
assert(last['3F:scale']==0.2 and last['0F:Desaturation']==0.5 and last['1F:Desaturation']==0.5,'the live values')
print('classes trainer paint_test ok')
