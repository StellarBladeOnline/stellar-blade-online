-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/paint.lua: the colour per tier (bosses as their tier), the body tint of the listed classes, the glow of
-- the others, 4 paints a pass, one actor scan a second, held makes no call, off and stop() give the saved materials
-- back, the 8 s restore after an actor leaves the list, the slot-0 repaint and the invalid actor forgotten. A fake U
-- with actors, meshes, materials and a call log; neutral names. As UE4SS, each read of an actor's Mesh gives a new
-- object for the same component (its address is the same); a status with no tiers state makes no call; a mesh made
-- again is saved anew.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(s) return s end
local Paint=require('fight.tiers.paint')

local calls -- every engine call, in order: {what, mesh id, ...}
local next_address=0x1000
local function material(name)
    next_address=next_address+0x10
    return {name=name,address=next_address}
end
local function mesh(id,n)
    next_address=next_address+0x10
    local m={id=id,slots={},address=next_address}
    for i=0,n-1 do m.slots[i]=material(id..'.m'..i) end
    function m:GetNumMaterials() calls[#calls+1]={'num',self.id} return n end
    function m:GetMaterial(i) calls[#calls+1]={'get',self.id,i} return self.slots[i] end
    function m:SetMaterial(i,x) calls[#calls+1]={'set',self.id,i,x} self.slots[i]=x end
    -- As SB's body: a slot that is no instance yet gets a new one.
    local function mids(self)
        for i,x in pairs(self.slots) do if not x.mid then self.slots[i]={name=x.name..'.mid',mid=true,
            address=x.address+1} end end
    end
    function m:SetVectorParameterValueOnMaterials(name,v)
        calls[#calls+1]={'vector',self.id,name,v}
        mids(self)
    end
    function m:SetScalarParameterValueOnMaterials(name,v)
        calls[#calls+1]={'scalar',self.id,name,v}
        mids(self)
    end
    return m
end
local function actor(address,class)
    -- a.mesh is the component; a.Mesh a new object over it at each read.
    local a=setmetatable({address=address,class=class,mesh=mesh('mesh'..address,2)},
        {__index=function(self,k) if k=='Mesh' then return setmetatable({},{__index=rawget(self,'mesh')}) end end})
    function a:GetClass()
        return {GetFName=function() return {ToString=function() return class end} end}
    end
    return a
end

local actors,scans
local U={
    valid=function(o) return o~=nil and o.gone~=true and o or nil end,
    address=function(o) return o.address end,
    find=function(path) return {path=path} end,
    actors_of=function(cls,name,ctx)
        assert(cls.path=='/Script/SB.SBCharacter' and name=='SBCharacter' and ctx=='pawn')
        scans=scans+1
        return actors,'class hash'
    end,
}
local t
local logs
local function new()
    calls,actors,scans,t,logs={},{},0,100,{}
    return Paint.new({U=U,ctx=function() return 'pawn' end,clock=function() return t end,
        log=function(m) logs[#logs+1]=m end})
end
local function count(what,id)
    local n=0
    for _,c in ipairs(calls) do if c[1]==what and (not id or c[2]==id) then n=n+1 end end
    return n
end
local function find(what,id,name)
    for _,c in ipairs(calls) do if c[1]==what and c[2]==id and c[3]==name then return c[4] end end
end
local function near(v,x,y,z) return math.abs(v.X-x)<1e-6 and math.abs(v.Y-y)<1e-6 and math.abs(v.Z-z)<1e-6 end

-- tier 1 on a class with a body tint: Base Color Tint at 1+(colour-1)*0.35, the full glow colour and glow power 8
-- (Schizo, 2026-12-22)
local p=new()
local a=actor(0xa1,'CH_M_NA_03_BP_C')
actors={a}
p.tick('on',{{tier=1,boss=false,addr=0xa1}})
assert(near(find('vector','mesh161','Base Color Tint'),0.685,1.0,0.7025))
assert(near(find('vector','mesh161','EmissiveColor'),0.10,1.00,0.15))
assert(count('scalar')==1 and find('scalar','mesh161','EmissivePower')==8)
-- the first colour of a class is logged once, with its path
assert(#logs==1 and logs[1]=='world tiers: CH_M_NA_03_BP_C coloured (tier 1, base tint and glow)',logs[1])
-- painted once: the next passes (each Mesh read a new object) make no paint call
calls={}
for _=1,8 do t=t+0.25 p.tick('on',{{tier=1,boss=false,addr=0xa1}}) end
assert(count('vector')==0 and count('scalar')==0)
-- a status with no tiers state (a refused read): no call, the colour stays
calls={}
p.tick(nil,{})
assert(#calls==0 and a.mesh.slots[0].mid)

-- tier 3 on another class: red glow and glow power 8; a boss of tier 2: blue
p=new()
local b,c=actor(0xb1,'CH_M_NA_99_BP_C'),actor(0xc1,'CH_M_NA_98_BP_C')
actors={b,c}
p.tick('on',{{tier=3,boss=false,addr=0xb1},{tier=2,boss=true,addr=0xc1}})
assert(near(find('vector','mesh177','EmissiveColor'),1.00,0.05,0.05) and find('scalar','mesh177','EmissivePower')==8)
assert(near(find('vector','mesh193','EmissiveColor'),0.10,0.35,1.00))
assert(find('vector','mesh177','Base Color Tint')==nil)
assert(logs[1]=='world tiers: CH_M_NA_99_BP_C coloured (tier 3, glow)' or logs[2]=='world tiers: CH_M_NA_99_BP_C coloured (tier 3, glow)')

-- tiers 4-6: SP's purple, gold and omega orange
p=new()
local d,e,g=actor(0xd4,'CH_M_NA_97_BP_C'),actor(0xd5,'CH_M_NA_96_BP_C'),actor(0xd6,'CH_M_NA_95_BP_C')
actors={d,e,g}
p.tick('on',{{tier=4,boss=false,addr=0xd4},{tier=5,boss=false,addr=0xd5},{tier=6,boss=true,addr=0xd6}})
local function glow(x) return find('vector','mesh'..x.address,'EmissiveColor') end
assert(near(glow(d),0.70,0.05,1.00) and near(glow(e),1.00,0.70,0.05) and near(glow(g),1.00,0.38,0.00))

-- an address not among the actors: no call; an actor not in the list: no call
p=new()
actors={actor(0xd1,'X_C')}
p.tick('on',{{tier=1,boss=false,addr=0xee}})
assert(#calls==0 and scans==1)
-- a scan that matches none of the listed is logged, at most once a minute
assert(#logs==1 and logs[1]:find('matched none of the 1 listed',1,true),logs[1])
p.tick('on',{})
assert(#calls==0)

-- six wanted: 4 this pass, 2 the next without a new scan
p=new()
local list={}
for i=1,6 do actors[i]=actor(0x100+i,'X_C') list[i]={tier=1,boss=false,addr=0x100+i} end
p.tick('on',list)
assert(count('vector')==4 and scans==1)
t=t+0.25
p.tick('on',list)
assert(count('vector')==6 and scans==1)

-- one scan a second while a wanted address is missing
p=new()
actors={}
for i=1,4 do t=t+0.25 p.tick('on',{{tier=1,boss=false,addr=0xf1}}) end
assert(scans==1)
t=t+0.25
p.tick('on',{{tier=1,boss=false,addr=0xf1}})
assert(scans==2)

-- held: no engine call at all, the colour stays; off: each saved material back
p=new()
a=actor(0xa1,'X_C')
local first0,first1=a.Mesh.slots[0],a.Mesh.slots[1]
actors={a}
p.tick('on',{{tier=1,boss=false,addr=0xa1}})
calls={}
for _=1,8 do t=t+1 p.tick('held',{}) end
assert(#calls==0 and a.Mesh.slots[0].mid)
p.tick('off',{})
assert(count('set')==2 and a.Mesh.slots[0]==first0 and a.Mesh.slots[1]==first1)
calls={}
p.tick('off',{})
p.tick(nil,{})
assert(#calls==0)

-- left the list: nothing before 8 s, the saved materials after; back before 8 s: no restore
p=new()
a=actor(0xa1,'X_C')
first0=a.Mesh.slots[0]
actors={a}
local one={{tier=2,boss=false,addr=0xa1}}
p.tick('on',one)
calls={}
t=t+1
p.tick('on',{})
t=t+7.5
p.tick('on',{})
assert(count('set')==0)
p.tick('on',one)
t=t+9
p.tick('on',one)
assert(count('set')==0)
p.tick('on',{})
t=t+8
p.tick('on',{})
assert(count('set')==2 and a.Mesh.slots[0]==first0)

-- a dead one keeps its look while its body lies there (tb=), however long; the 8 s start once the body is gone
p=new()
a=actor(0xa1,'X_C')
first0=a.Mesh.slots[0]
actors={a}
p.tick('on',one)
calls={}
for _=1,60 do t=t+1 p.tick('on',{},{[0xa1]=true}) end
assert(count('set')==0,'the body keeps its colour')
assert(p.records()[1].listed==false,'a body is not a listed enemy')
t=t+7.5
p.tick('on',{},{})
assert(count('set')==0)
t=t+0.5
p.tick('on',{},{})
assert(count('set')==2 and a.Mesh.slots[0]==first0)

-- a dead boss whose slots SB swapped for its death materials (Tachy's MI_DeadMaterial_Tachy_1-4) before the 8 s
-- restore: slot 0 is no longer our instance, so the saved ones are not set back (her fade stays)
p=new()
a=actor(0xa1,'X_C')
actors={a}
local boss={{tier=3,boss=true,addr=0xa1}}
p.tick('on',boss)
local dead=material('MI_DeadMaterial_Tachy_1')
a.Mesh.slots[0]=dead
calls={}
p.tick('on',{})
t=t+8.5
p.tick('on',{})
assert(count('set')==0 and a.Mesh.slots[0]==dead,'the death material kept')

-- a retint (another tier) keeps the first originals
p=new()
a=actor(0xa1,'X_C')
first0=a.Mesh.slots[0]
actors={a}
p.tick('on',{{tier=1,boss=false,addr=0xa1}})
t=t+0.25
calls={}
p.tick('on',{{tier=3,boss=false,addr=0xa1}})
assert(near(find('vector','mesh161','EmissiveColor'),1.00,0.05,0.05) and count('num')==0)
p.stop()
assert(a.Mesh.slots[0]==first0)

-- slot 0 changed (SB set its own material): painted again within the round robin; invalid actor: forgotten, no call
p=new()
a=actor(0xa1,'X_C')
actors={a}
one={{tier=1,boss=false,addr=0xa1}}
p.tick('on',one)
a.Mesh.slots[0]=material('sb')
calls={}
t=t+0.25
p.tick('on',one)
assert(count('vector')==1)
a.gone=true
calls={}
t=t+0.25
p.tick('on',one)
p.stop()
assert(count('vector')==0 and count('set')==0)

-- an engine error: logged once per class, the actor left unpainted until it leaves the list
p=new()
a=actor(0xa1,'Y_C')
a.mesh.SetScalarParameterValueOnMaterials=function() error('no such parameter') end
actors={a}
one={{tier=1,boss=false,addr=0xa1}}
for _=1,8 do t=t+1.25 p.tick('on',one) end
assert(#logs==1 and logs[1]:find('Y_C',1,true),logs[1])

-- an engine error after the glow colour made the slots instances: off still gives the saved materials back
p=new()
a=actor(0xa1,'Y_C')
first0,first1=a.Mesh.slots[0],a.Mesh.slots[1]
a.mesh.SetScalarParameterValueOnMaterials=function() error('no such parameter') end
actors={a}
p.tick('on',{{tier=1,boss=false,addr=0xa1}})
assert(a.Mesh.slots[0].mid,'the glow colour made instances')
p.tick('off',{})
assert(a.Mesh.slots[0]==first0 and a.Mesh.slots[1]==first1,'the saved materials back after a failed paint')

-- a mesh made again: painted again, its own materials saved; stop() gives those back and leaves the old mesh alone
p=new()
a=actor(0xa1,'X_C')
actors={a}
one={{tier=1,boss=false,addr=0xa1}}
p.tick('on',one)
local old=a.mesh
a.mesh=mesh('again',2)
first0=a.mesh.slots[0]
calls={}
t=t+0.25
p.tick('on',one)
assert(count('vector','again')==1 and count('num','again')==1)
calls={}
p.stop()
assert(count('set','again')==2 and count('set',old.id)==0 and a.mesh.slots[0]==first0)

-- a mesh no longer valid at a restore: no call on it
p=new()
a=actor(0xa1,'X_C')
actors={a}
p.tick('on',one)
a.mesh.gone=true
calls={}
p.stop()
assert(count('set')==0)

-- stop() gives every record back
p=new()
a,b=actor(0xa1,'X_C'),actor(0xb1,'CH_M_NA_43_Blueprint_C')
actors={a,b}
p.tick('on',{{tier=1,boss=false,addr=0xa1},{tier=2,boss=true,addr=0xb1}})
calls={}
p.stop()
assert(count('set')==4)
calls={}
p.stop()
assert(#calls==0)
-- body: each paint applies its tier's speed and size (bosses as marked); the look given back resets it; an actor gone
-- is forgotten with no call.
do
    local seen={}
    local body={apply=function(x,t,boss) seen[#seen+1]={'apply',x.address,t,boss} end,
        reset=function(x) seen[#seen+1]={'reset',x.address} end,
        forget=function(addr) seen[#seen+1]={'forget',addr} end,
        hold=function(x) seen[#seen+1]={'hold',x.address} end}
    calls,actors,scans,t,logs={},{},0,100,{}
    p=Paint.new({U=U,ctx=function() return 'pawn' end,clock=function() return t end,log=function(m) logs[#logs+1]=m end,
        body=body})
    a,b=actor(0xa1,'X_C'),actor(0xb1,'Y_C')
    actors={a,b}
    p.tick('on',{{tier=4,boss=false,addr=0xa1},{tier=2,boss=true,addr=0xb1}})
    local applied={}
    for _,x in ipairs(seen) do if x[1]=='apply' then applied[x[2]]=x end end
    assert(applied[0xa1][3]==4 and applied[0xa1][4]==false and applied[0xb1][3]==2 and applied[0xb1][4]==true)
    -- the look at each listed record holds its tier's speed; one that left the list is not held
    seen={}
    t=t+0.25 p.tick('on',{{tier=4,boss=false,addr=0xa1}})
    assert(#seen==1 and seen[1][1]=='hold' and seen[1][2]==0xa1,#seen)
    seen={}
    p.tick('off',{})
    local n=0
    for _,x in ipairs(seen) do if x[1]=='reset' then n=n+1 end end
    assert(n==2,#seen)
    -- painted again, then the actor is freed: forgotten with no reset
    t=t+2 p.tick('on',{{tier=4,boss=false,addr=0xa1}})
    assert(seen[#seen-1][1]=='apply' and seen[#seen][1]=='hold')
    a.gone=true
    seen={}
    for _=1,40 do t=t+0.25 p.tick('on',{}) end
    assert(#seen>=1 and seen[1][1]=='forget' and seen[1][2]==0xa1)
    for _,x in ipairs(seen) do assert(x[1]~='reset') end
    -- a paint that fails before its record (no materials read): no speed or size either, since no restore would come
    local m=actor(0xc1,'X_C')
    rawset(m,'mesh',nil)
    actors={m}
    seen={}
    t=t+2 p.tick('on',{{tier=4,boss=false,addr=0xc1}})
    assert(#seen==0 and logs[#logs]:find('X_C not coloured',1,true),logs[#logs])
    -- a paint that fails after its record: it has its tier's speed, so each look holds it
    m=actor(0xd1,'Z_C')
    m.mesh.SetScalarParameterValueOnMaterials=function() error('no such parameter') end
    actors={m}
    seen={}
    for _=1,2 do t=t+2 p.tick('on',{{tier=4,boss=false,addr=0xd1}}) end
    assert(logs[#logs]:find('Z_C not coloured',1,true),logs[#logs])
    assert(#seen==3 and seen[1][1]=='apply' and seen[2][1]=='hold' and seen[3][1]=='hold',#seen)
end
-- records(): each painted enemy with its tier, boss and whether it is still listed
p=new()
a,b=actor(0xa1,'X_C'),actor(0xb1,'Y_C')
actors={a,b}
p.tick('on',{{tier=1,boss=false,addr=0xa1},{tier=3,boss=true,addr=0xb1}})
local rs=p.records()
assert(#rs==2 and rs[1].address==0xa1 and rs[1].tier==1 and rs[1].boss==false and rs[1].listed==true)
assert(rs[2].tier==3 and rs[2].boss==true and rs[2].actor==b)
t=t+0.25 p.tick('on',{{tier=3,boss=true,addr=0xb1}})
rs=p.records()
assert(rs[1].listed==false and rs[2].listed==true)

-- a slot on the placeholder mask: no glow, the body tint; a slot with its own mask keeps the glow; a slot with no mask
-- is left alone (a null texture is never asked for its name)
p=new()
a=actor(0xa1,'CH_M_NA_39_Blueprint_C')
local null_named=false
local function masked(mask)
    local m=material(mask or 'fur')
    m.mid,m.set=true,{}
    function m:K2_GetTextureParameterValue(n)
        assert(n=='Emissive')
        return {gone=not mask,GetFName=function()
            null_named=null_named or not mask
            return {ToString=function() return mask or 'None' end}
        end}
    end
    function m:SetScalarParameterValue(n,v) self.set[n]=v end
    function m:SetVectorParameterValue(n,v) self.set[n]=v end
    return m
end
local own,words,fur=masked('CH_M_39_Upper_Mask01'),masked('DefaultTexture_RGB'),masked(nil)
a.mesh=mesh('mesh161',3)
a.mesh.slots[0],a.mesh.slots[1],a.mesh.slots[2]=own,words,fur
actors={a}
p.tick('on',{{tier=1,boss=false,addr=0xa1}})
assert(find('scalar','mesh161','EmissivePower')==8 )
local upper=own.set['Base Color Tint'] -- beside a placeholder slot: the body tint too, its glow kept
assert(upper and near({X=upper.R,Y=upper.G,Z=upper.B},0.685,1.0,0.7025) and own.set.EmissivePower==nil
    and own.set.EmissiveColor==nil)
assert(next(fur.set)==nil and not null_named)
local dark,tint=words.set.EmissiveColor,words.set['Base Color Tint']
assert(words.set.EmissivePower==0 and dark.R==0 and dark.G==0 and dark.B==0)
assert(near({X=tint.R,Y=tint.G,Z=tint.B},0.685,1.0,0.7025))
assert(logs[1]=='world tiers: CH_M_NA_39_Blueprint_C coloured (tier 1, glow, placeholder slots tinted: 1)',logs[1])
-- a body with placeholder slots alone glows nowhere: 5 times the colour as body tint on a floor tentacle, the usual
-- body tint on any other
for class,want in pairs({CH_M_NA_14_Blueprint_C={0.5,5.0,0.75},CH_M_NA_14_Blueprint_Test_C={0.5,5.0,0.75},
        CH_M_NA_05_Blueprint_C={0.685,1.0,0.7025},CH_M_NA_13_TypeB_Blueprint_C={0.685,1.0,0.7025}}) do
    p=new()
    a=actor(0xa1,class)
    words,fur=masked('DefaultTexture_RGB'),masked(nil)
    a.mesh=mesh('mesh162',2)
    a.mesh.slots[0],a.mesh.slots[1]=words,fur
    actors={a}
    p.tick('on',{{tier=1,boss=false,addr=0xa1}})
    tint=words.set['Base Color Tint']
    assert(near({X=tint.R,Y=tint.G,Z=tint.B},want[1],want[2],want[3]),class..' '..tint.R)
    assert(words.set.EmissivePower==0 and next(fur.set)==nil)
end
print('paint_test ok')
