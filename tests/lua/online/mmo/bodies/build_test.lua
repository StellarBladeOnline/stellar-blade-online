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
-- The sword's two places (#240): one component, in hand for bit 1, folded at SC_SwordingPoint for bit 8, moved between
-- them with no second component; single node on the unfold or the fold clip from where SB's clip stands at the attach
-- key, or from the clip's end when it was not shown; its edge material's Opacity 1 in hand, 0 in the hair; no hair
-- sword on a body without that socket or under SB's NonPonyTail rule (hide_pony), nor before the fold clip loaded.
-- Their UFunctions' parameters (Ghidra, build 26123051, FFunctionParams): USkeletalMeshComponent PlayAnimation 2
-- (0x146e6a5b0), SetPosition 2 (0x146e6b280); USceneComponent DoesSocketExist 1 (0x146e67790); UPrimitiveComponent
-- CreateDynamicMaterialInstance 3 (0x146e63420); UMaterialInstanceDynamic SetScalarParameterValue 2 (0x146e56970).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(s) return s end
local Build=require('online.mmo.bodies.build')

local function want(name,n,got)
    if got~=n then error('UFunction expected '..n..' parameters, received '..got,0) end
end
local refuse={} -- UFunction names that raise as a UE4SS that cannot call them.
local missing_socket -- A socket name the body meshes do not have.
local function component(name)
    local c={name=name,calls={},st={}, -- st: what the sword's calls set (#240).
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
    function c:K2_AttachToComponent(...)
        want('K2_AttachToComponent',6,select('#',...))
        local parent,socket=...
        self.st.parent,self.st.socket,self.st.attaches=parent,socket,(self.st.attaches or 0)+1
    end
    function c:SetVisibility(v) self.st.visible=v end
    function c:SetComponentTickEnabled(on) self.st.tick=on end
    function c:PlayAnimation(...)
        want('PlayAnimation',2,select('#',...))
        self.st.clip,self.st.loop=...
    end
    function c:SetPosition(...)
        want('SetPosition',2,select('#',...))
        self.st.pos,self.st.notifies=...
    end
    function c:DoesSocketExist(...)
        want('DoesSocketExist',1,select('#',...))
        self.st.socket_asks=(self.st.socket_asks or 0)+1
        return (...)~=missing_socket
    end
    function c:CreateDynamicMaterialInstance(...)
        want('CreateDynamicMaterialInstance',3,select('#',...))
        if refuse.CreateDynamicMaterialInstance then error('CreateDynamicMaterialInstance refused',0) end
        local index=...
        local m={index=index,params={}}
        function m:SetScalarParameterValue(...)
            want('SetScalarParameterValue',2,select('#',...))
            local name,value=...
            self.params[name]=value
        end
        self.st.mids=(self.st.mids or 0)+1
        self.st.mid=m
        return m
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

-- #240: the sword folded in her hair (bit 8): one component at SC_SwordingPoint, shown, ticking, on the fold clip from
-- its end (made in its place), played once, its edge Opacity 0.
local M={sword='S',draw='Draw',fold='Fold'}
local HAIR='SC_SwordingPoint'
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
local comps=#spawned.comps
B.gear(h,Build.HAIR,M,'hand',HAIR)
local s=assert(h.gear.sword,'the sword made for the hair').c
assert(s.st.socket==HAIR and s.st.visible==true and s.st.tick==true,'in the hair, shown, ticking')
assert(s.st.clip=='Fold' and s.st.loop==false and s.st.pos==Build.FOLD_END and s.st.notifies==false,
    'the fold clip from its end')
assert(s.st.mid and s.st.mid.index==Build.EDGE and s.st.mid.params.Opacity==0,'the edge out in the hair')
-- Bit 1: the same component to the hand socket, the unfold clip from 0.337 s, Opacity 1.
B.gear(h,Build.SWORD,M,'hand',HAIR)
assert(h.gear.sword.c==s and s.st.socket=='hand' and s.st.visible==true,'the same sword in hand')
assert(s.st.clip=='Draw' and s.st.pos==Build.DRAW_AT and Build.DRAW_AT==0.337 and s.st.mid.params.Opacity==1)
-- Bit 8 again: back in the hair, the fold clip from 0.363 s, Opacity 0. One component, one material instance, the
-- socket asked once.
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(s.st.socket==HAIR and s.st.clip=='Fold' and s.st.pos==Build.FOLD_AT and Build.FOLD_AT==0.363 and
    s.st.mid.params.Opacity==0)
assert(#spawned.comps==comps+1 and s.st.mids==1 and s.st.attaches==3 and h.body.st.socket_asks==1)
-- The same place again: nothing played again.
s.st.pos=nil
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(s.st.pos==nil and s.st.attaches==3)
-- Hidden (the rifle), then the hair again: from the fold clip's end.
B.gear(h,Build.RIFLE,{sword='S',draw='Draw',fold='Fold',rifle='R'},'hand',HAIR)
assert(s.st.visible==false)
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(s.st.visible==true and s.st.pos==Build.FOLD_END)
-- The simple tier: no sword anywhere.
h.tier='s'
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(s.st.visible==false)

-- A body mesh without SC_SwordingPoint: no sword in the hair (h.hair_socket false, for the log); in hand it shows.
missing_socket=HAIR
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(not (h.gear.sword and h.gear.sword.on) and h.hair_socket==false,'no socket: no hair sword')
B.gear(h,Build.SWORD,M,'hand',HAIR)
assert(h.gear.sword.on and h.gear.sword.c.st.socket=='hand' and h.gear.sword.c.st.visible==true)
missing_socket=nil

-- SB's NonPonyTail rule: with hide_pony no sword in the hair; in hand it shows.
local pony_off={body='Body',face='Face',pieces=SPEC.pieces,hide_pony=true}
h=B.spawn(pony_off,eve(her_mesh(true,true,false,true)))
assert(h.hide_pony==true)
B.gear(h,Build.HAIR,M,'hand',HAIR)
assert(not (h.gear.sword and h.gear.sword.on),'hide_pony: no hair sword')
B.gear(h,Build.SWORD,M,'hand',HAIR)
assert(h.gear.sword.on and h.gear.sword.c.st.socket=='hand')

-- The fold clip not loaded yet: no sword in the hair (its reference pose would be the open blade). In hand without the
-- unfold clip: its reference pose; the clip once loaded poses it from the clip's end.
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
B.gear(h,Build.HAIR,{sword='S'},'hand',HAIR)
assert(not (h.gear.sword and h.gear.sword.on),'no fold clip: no hair sword')
B.gear(h,Build.SWORD,{sword='S'},'hand',HAIR)
s=h.gear.sword.c
assert(h.gear.sword.on and s.st.clip==nil and s.st.mid.params.Opacity==1)
B.gear(h,Build.SWORD,{sword='S',draw='Draw'},'hand',HAIR)
assert(s.st.clip=='Draw' and s.st.pos==Build.DRAW_END)
-- A refused material call raises once (bodies.lua says it once) with the sword shown on its clip; the next pass does
-- not pose it again.
refuse.CreateDynamicMaterialInstance=true
h=B.spawn(SPEC,eve(her_mesh(true,true,false,true)))
assert(not pcall(B.gear,h,Build.SWORD,M,'hand',HAIR),'the refusal reaches the caller')
s=h.gear.sword.c
assert(h.gear.sword.on and s.st.visible==true and s.st.clip=='Draw' and s.st.pos==Build.DRAW_END)
assert(pcall(B.gear,h,Build.SWORD,M,'hand',HAIR),'not posed again')
refuse.CreateDynamicMaterialInstance=nil
print('build_test ok')
