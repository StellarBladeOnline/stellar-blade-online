-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/mmo/bodies/build.lua's spawn lights every mesh of a realm body (body, face, a socket piece, a follower piece)
-- as her own Mesh (#223): her four lighting channels, her custom depth and its stencil. The shadow stays the tier's
-- (on for a full body, even when hers is off). When only channel 3 differs, channel 0 is turned over and back. Channels
-- that do not read leave the meshes on the engine's. A refused call leaves the body built, said in h.lit. The gear
-- (sword, bike) that gear() makes later is lit as her Mesh too; a refused call leaves it made and shown. The fake
-- components refuse a call with another number of parameters than SB's UFunction has (UPrimitiveComponent,
-- build 26123051: SetLightingChannels 3, SetCastShadow 1, SetRenderCustomDepth 1, SetCustomDepthStencilValue 1).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(s) return s end
local Build=require('online.mmo.bodies.build')

local function want(name,n,got)
    if got~=n then error('UFunction expected '..n..' parameters, received '..got,0) end
end
local refuse={} -- UFunction names that raise as a UE4SS that cannot call them.
local function component(name)
    local c={name=name,calls={},
        -- The engine's defaults on a new component: channel 0 only, no custom depth, stencil 0.
        LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false},
        bRenderCustomDepth=false,CustomDepthStencilValue=0}
    function c:SetLightingChannels(...)
        want('SetLightingChannels',3,select('#',...))
        if refuse.SetLightingChannels then error('SetLightingChannels refused',0) end
        local a,b,d=...
        self.calls[#self.calls+1]=('channels %s %s %s'):format(tostring(a),tostring(b),tostring(d))
        self.LightingChannels.bChannel0,self.LightingChannels.bChannel1,self.LightingChannels.bChannel2=a,b,d
    end
    function c:SetCastShadow(...)
        want('SetCastShadow',1,select('#',...))
        self.shadow=...
    end
    function c:SetRenderCustomDepth(...)
        want('SetRenderCustomDepth',1,select('#',...))
        self.bRenderCustomDepth=...
    end
    function c:SetCustomDepthStencilValue(...)
        want('SetCustomDepthStencilValue',1,select('#',...))
        self.CustomDepthStencilValue=...
    end
    function c:GetAnimInstance() return self.anim end
    function c:SetAnimationMode() self.anim=self.anim or {IsA=function() return false end} end
    return setmetatable(c,{__index=function() return function() end end})
end
local function actor()
    local n=0
    local a={comps={}}
    function a:AddComponentByClass()
        n=n+1
        local c=component('C'..n)
        self.comps[#self.comps+1]=c
        return c
    end
    function a:SetActorEnableCollision(...) want('SetActorEnableCollision',2,select('#',...)) end
    function a:GetFullName() return 'Actor /Game/Map.Map:PersistentLevel.Actor_1' end
    return a
end
local spawned
local function eve(mesh)
    return {Mesh=mesh,K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,
        GetWorld=function() return {SpawnActor=function() spawned=actor(); return spawned end} end}
end
local function her_mesh(c0,c1,c2,c3)
    return {RelativeLocation={X=0,Y=0,Z=-90},RelativeRotation={Pitch=0,Yaw=-90,Roll=0},CastShadow=false,
        LightingChannels={bChannel0=c0,bChannel1=c1,bChannel2=c2,bChannel3=c3},bRenderCustomDepth=true,
        CustomDepthStencilValue=10}
end
local B=Build.new({find=function(p) return p end,valid=function(o) return o end,value=function(v) return v end,
    identity=function() return {} end})
local SPEC={body='Body',face='Face',pieces={{mesh='Hair',socket='Bip001-Head',anim='HairAnim'},{mesh='Cloth'}}}
local function bits(c)
    local l=c.LightingChannels
    local out=''
    for i=0,3 do out=out..(l['bChannel'..i] and '1' or '0') end
    return out
end

-- SB's characters (channels 0, 1 and 3): every mesh on hers, custom depth on with her stencil, the full body's shadow
-- on although hers is off.
local h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
assert(#h.meshes==4,'body, face and two pieces')
for _,m in ipairs(h.meshes) do
    assert(bits(m.c)=='1101',m.c.name..' channels '..bits(m.c))
    assert(m.c.bRenderCustomDepth==true and m.c.CustomDepthStencilValue==10,m.c.name..' custom depth')
    assert(m.c.shadow~=false,m.c.name..': her shadow off reached a full body')
end
assert(h.body.shadow==true,'the full body casts a shadow')
assert(h.lit=='lit as her mesh: channels 1101, custom depth 1 stencil 10',tostring(h.lit))

-- Only channel 3 differs from the engine's: channel 0 turned over and back.
h=B.spawn(SPEC,eve(her_mesh(true,false,false,true)))
assert(table.concat(h.body.calls,'; ')=='channels false false false; channels true false false',
    table.concat(h.body.calls,'; '))
assert(bits(h.body)=='1001')

-- Her channels do not read: the meshes stay on the engine's, custom depth still hers.
local odd=her_mesh(true,true,false,true)
odd.LightingChannels={bChannel0=true}
h=B.spawn(SPEC,eve(odd))
assert(bits(h.body)=='1000' and #h.body.calls==0 and h.body.CustomDepthStencilValue==10)
assert(h.lit=='lit as her mesh: channels left 1000 (hers did not read), custom depth 1 stencil 10',tostring(h.lit))

-- A refused call: the body is still built and drawn, the words say why.
refuse.SetLightingChannels=true
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
refuse.SetLightingChannels=nil
assert(h.body and #h.meshes==4,'the body is built')
assert(h.lit=='not lit as her mesh: SetLightingChannels refused',tostring(h.lit))

-- No Mesh of hers: nothing to copy, no words.
h=B.spawn(SPEC,eve(nil))
assert(bits(h.body)=='1000' and h.lit==nil)

-- Gear made after the spawn (sword in the hand, bike under her) is lit as her Mesh too.
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
B.gear(h,Build.SWORD|Build.BIKE,{sword='S',bike='K'},'hand')
for _,key in ipairs({'sword','bike'}) do
    local c=assert(h.gear[key],key..' made').c
    assert(bits(c)=='1101',key..' channels '..bits(c))
    assert(c.bRenderCustomDepth==true and c.CustomDepthStencilValue==10,key..' custom depth')
end
-- A refused call leaves the gear made and drawn.
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
refuse.SetLightingChannels=true
B.gear(h,Build.SWORD,{sword='S'},'hand')
refuse.SetLightingChannels=nil
assert(h.gear.sword and h.gear.sword.on==true,'the sword is made and shown')
-- No Mesh of hers: the gear keeps the engine's.
h=B.spawn(SPEC,eve(nil))
B.gear(h,Build.SWORD,{sword='S'},'hand')
assert(bits(h.gear.sword.c)=='1000')
print('build_test ok')
