-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/glow/sword.lua on a fake EVE whose engine calls are counted: none while Off; the colour and power on SB's
-- own instances, PER_PASS slots a pass, nothing written again; the exact old values back on Off, a new tier and a raise;
-- again after a mesh swap (the closet), new instances (SB's reset) and a lost value; a slot with no instance gets one of
-- ours and loses it again; a weapon's own glow recoloured only where it has power; a dead component gets no call.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(s) return s end
local Sword=require('world.raids.glow.sword')
local COLOURS=require('world.raids.zones.paint').COLOURS

local calls,writes,fail=0,0,nil
local next_address=0x1000
local function object(t) next_address=next_address+0x10 t.address=next_address return t end
-- A material: dynamic (SB's instance) or not, its parameters by name.
local function material(dynamic,values)
    local m=object({dynamic=dynamic,v=values or {}})
    function m:IsA(c) calls=calls+1 assert(c.path=='/Script/Engine.MaterialInstanceDynamic') return self.dynamic end
    function m:K2_GetVectorParameterValue(n)
        calls=calls+1
        if fail==n then error('raised at '..n) end
        assert(self.dynamic)
        return self.v[n] or {R=0,G=0,B=0,A=1}
    end
    function m:K2_GetScalarParameterValue(n) calls=calls+1 assert(self.dynamic) return self.v[n] or 0 end
    function m:SetVectorParameterValue(n,x) calls,writes=calls+1,writes+1 self.v[n]=x end
    function m:SetScalarParameterValue(n,x)
        calls,writes=calls+1,writes+1
        if fail=='set '..n and x~=0 then error('raised at set '..n) end
        self.v[n]=x
    end
    return m
end
local function mesh(name) return object({GetFullName=function() return 'SkeletalMesh '..name end}) end
-- over: the component's override materials by slot; mesh.own: the mesh's materials.
local function component(m,n)
    local c=object({SkeletalMesh=m,n=n,over={}})
    for i=0,n-1 do c.over[i]=material(true) end
    c.OverrideMaterials={ForEach=function(self,f)
        for i=1,c.n do f(i,{get=function() return c.over[i-1] end}) end
    end}
    function c:GetNumMaterials() calls=calls+1 return self.n end
    function c:GetMaterial(i) calls=calls+1 return self.over[i] or (self.SkeletalMesh.own or {})[i] end
    function c:SetMaterial(i,x) calls,writes=calls+1,writes+1 self.over[i]=x end
    function c:CreateDynamicMaterialInstance(i,source,name)
        calls=calls+1
        assert(name=='None' and not source.dynamic)
        local mid=material(true,{EmissivePower=source.v.EmissivePower,EmissiveColor=source.v.EmissiveColor})
        mid.Parent=source
        self.over[i]=mid
        return mid
    end
    return c
end
local U={valid=function(o) return o~=nil and not o.gone and o or nil end,address=function(o) return o.address end,
    find=function(p) return {path=p} end,text=function(s) return s end,
    each=function(a,f) a:ForEach(function(i,e) f(i,e:get()) end) end}
local pawn,t,logs
local function new(c)
    pawn,t,logs,calls,writes,fail={WeaponComponent=c},0,{},0,0,nil
    return Sword.new({U=U,pawn=function() calls=calls+1 return pawn end,clock=function() return t end,
        log=function(m) logs[#logs+1]=m end})
end
local function run(s,tier,n) for _=1,n or 12 do t=t+0.25 s.tick(tier) end end
local function lit(m,tier)
    local c,x=COLOURS[tier],m.v.Emissive_Color
    return x and x.R==c[1] and x.G==c[2] and x.B==c[3] and x.A==1 and m.v.Emissive_Intensity==Sword.POWER
end
local function dark(m)
    local x=m.v.Emissive_Color
    return (not x or x.R==0 and x.G==0 and x.B==0 and x.A==1) and (m.v.Emissive_Intensity or 0)==0
end

-- Off: not one engine call, before any glow and after one was given back
local blood=mesh('/Game/Sword.Sword')
local c=component(blood,3)
local s=new(c)
run(s,nil,20); assert(calls==0)
-- tier 3 on Blood Edge: PER_PASS slots in a pass, then all three, only the two parameters its master has
s.tick(3); assert(lit(c.over[0],3) and lit(c.over[1],3) and dark(c.over[2]) and Sword.PER_PASS==2)
s.tick(3); assert(lit(c.over[2],3))
for i=0,2 do assert(c.over[i].v.EmissiveColor==nil and c.over[i].v.EmissivePower==nil) end
assert(#logs==1 and logs[1]=='glow: tier 3 on SkeletalMesh /Game/Sword.Sword: 3 of 3 slots, 0 with an instance of ours, '
    ..'0 glowed already',logs[1])
-- nothing is written again while it holds; its names are known for its instances only
writes,calls=0,0; run(s,3,20); assert(writes==0 and calls/20<=12,calls/20)
local names=s.names(c.over[1].address)
assert(names.Emissive_Color and names.Emissive_Intensity and not names.EmissiveColor and s.names(1)==nil)
-- another tier, then Off: the values from before, then no call
run(s,6); assert(lit(c.over[0],6) and lit(c.over[2],6))
s.tick(nil); for i=0,2 do assert(dark(c.over[i])) end
assert(s.names(c.over[1].address)==nil)
calls=0; run(s,nil); assert(calls==0)

-- values another hand set before us come back as they were
c.over[0].v.Emissive_Color,c.over[0].v.Emissive_Intensity={R=0.2,G=0.3,B=0.4,A=0.5},7
run(s,1); assert(lit(c.over[0],1)); s.tick(nil)
local x=c.over[0].v.Emissive_Color
assert(x.R==0.2 and x.G==0.3 and x.B==0.4 and x.A==0.5 and c.over[0].v.Emissive_Intensity==7)
-- ours, left by an earlier Lua load, are no values to give back
c.over[0].v.Emissive_Color,c.over[0].v.Emissive_Intensity={R=1,G=0.0500000007,B=0.0500000007,A=1},Sword.POWER
run(s,2); assert(lit(c.over[0],2)); s.tick(nil); assert(dark(c.over[0]))

-- SB's reset: new instances on the same mesh; then a new instance at an old one's address
run(s,4)
local old=c.over[1]
for i=0,2 do c.over[i]=material(true) end
run(s,4); for i=0,2 do assert(lit(c.over[i],4)) end
assert(lit(old,4),'An instance that left its slot is not written to')
for i=0,2 do c.over[i].v={} end
run(s,4); for i=0,2 do assert(lit(c.over[i],4)) end

-- SB's reset right before Off: its new instance keeps its own values
c.over[0]=material(true,{Emissive_Intensity=5}); s.tick(nil)
assert(c.over[0].v.Emissive_Intensity==5 and dark(c.over[1]) and dark(c.over[2]))
c.over[0]=material(true)

-- the closet's swap to a weapon with more slots and a glow of its own: SB's three instances stay; slot 3 has no power and
-- keeps its colour; slot 4 takes the tier's colour at its own brightness and keeps its power. The raid glow wins.
local saber=mesh('/Game/Saber.Saber')
saber.own={[3]=material(false,{EmissiveColor={R=1,G=1,B=1,A=1}}),
    [4]=material(false,{EmissivePower=30,EmissiveColor={R=30,G=9,B=0,A=1}})}
c.SkeletalMesh,c.n=saber,5
run(s,2)
assert(lit(c.over[0],2) and lit(c.over[3],2) and lit(c.over[4],2))
x=c.over[4].v.EmissiveColor
assert(math.abs(x.R-3)<1e-9 and math.abs(x.G-10.5)<1e-9 and x.B==30 and c.over[4].v.EmissivePower==30)
assert(c.over[3].v.EmissiveColor.R==1 and s.names(c.over[4].address).EmissiveColor and not
    s.names(c.over[3].address).EmissiveColor)
-- back to Blood Edge: the pack's two instances of ours are off, so they do not stay over the next mesh
c.SkeletalMesh,c.n=blood,3
run(s,2); assert(c.over[3]==nil and c.over[4]==nil and lit(c.over[0],2))
c.SkeletalMesh,c.n=saber,5; run(s,2); s.tick(nil)
assert(c.over[3]==nil and c.over[4]==nil and dark(c.over[0]),'Off gives the weapon its own glow back')
-- SB's instance with a power of its own gets its colour back too
c.over[3]=material(true,{EmissivePower=2,EmissiveColor={R=4,G=0,B=0,A=1}})
run(s,2); assert(c.over[3].v.EmissiveColor.B==4); s.tick(nil); assert(c.over[3].v.EmissiveColor.R==4)
-- a fixed material another mod put on a slot comes back
local fixed=material(false)
c.over[4]=fixed; run(s,2); assert(lit(c.over[4],2)); s.tick(nil); assert(c.over[4]==fixed)

-- a Lua reload with the glow on a weapon of five slots: the instances an earlier load made past SB's three are ours.
-- They go at Off and at the swap to the next weapon, whose own material is drawn then
for _,off in ipairs({true,false}) do
    c=component(saber,5); c.over[3],c.over[4]=nil,nil
    run(new(c),2); local left=c.over[3]
    s=new(c); run(s,2); assert(left and c.over[3]==left and lit(left,2))
    if off then s.tick(nil)
    else
        local other=mesh('/Game/Other.Other')
        other.own={[3]=material(false),[4]=material(false)}
        c.SkeletalMesh=other; run(s,2); assert(c.over[3].Parent==other.own[3] and lit(c.over[3],2))
        s.tick(nil)
    end
    assert(c.over[3]==nil and c.over[4]==nil and dark(c.over[0]) and c.over[0].dynamic)
end

-- the world left: the component is gone, no call on it
c=component(blood,3); s=new(c); run(s,5)
c.gone,pawn=true,nil; calls=0; s.tick(nil); assert(calls==0)
-- a new world's EVE is coloured; no EVE for a while is no fault and no log line
c=component(blood,3); pawn=nil; logs={}; run(s,5,100); assert(#logs==0)
pawn={WeaponComponent=c}; run(s,5); assert(lit(c.over[2],5))
-- an EVE with no sword is said once, after 10 s
pawn={}; run(s,5,39); assert(#logs==0); run(s,5,60); assert(#logs==1 and logs[1]:find('WeaponComponent',1,true))

-- a raise in a write: what was written goes back, one log line, no new try on that sword until Off or another one
c=component(blood,3); s=new(c); fail='set Emissive_Intensity'
s.tick(3); assert(dark(c.over[0]) and #logs==1 and logs[1]:find('raised at set Emissive_Intensity',1,true),logs[1])
writes=0; run(s,3,20); assert(writes==0 and #logs==1)
fail=nil; run(s,3); assert(writes==0,'Not tried again by itself')
s.tick(nil); run(s,3); assert(lit(c.over[0],3) and lit(c.over[2],3))
-- a raise in the reads of an instance just made takes it off
saber.own[0]=material(false)
c=component(saber,1); c.over[0]=nil; s=new(c); fail='Emissive_Color'
run(s,1); assert(c.over[0]==nil and #logs==1)
fail=nil; s.tick(nil); run(s,1); assert(lit(c.over[0],1))
print('raids sword_test ok')
