-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/body.lua: each tier's speed and size (SP's table), the time dilation held at 1.08 with the rest in
-- movement (tier 6 at full dilation), never above 1.6, never below 1; the lift when the body grows; the base values
-- saved once and given back by reset(); a boss keeps its own speed and size; a tier change moves from the saved base,
-- never from the last tier's values; SB's own time scale on the actor (its slow stays, a reset never writes over it).
-- A fake actor with neutral names.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Body=require('fight.tiers.body')

local calls
local function actor(address)
    local cm={MaxWalkSpeed=600,MaxAcceleration=2000,RotationRate={Pitch=0,Yaw=360,Roll=0}}
    local a={address=address,CustomTimeDilation=1.0,CharacterMovement=cm,scale=1.0,at={X=0,Y=0,Z=100}}
    a.CapsuleComponent={GetScaledCapsuleHalfHeight=function() return 90*a.scale end}
    function a:GetActorScale3D() return {X=self.scale,Y=self.scale,Z=self.scale} end
    function a:SetActorScale3D(v) calls[#calls+1]={'scale',v.X} self.scale=v.X end
    function a:K2_GetActorLocation() return {X=self.at.X,Y=self.at.Y,Z=self.at.Z} end
    function a:K2_GetActorRotation() return {Pitch=0,Yaw=45,Roll=0} end
    function a:K2_TeleportTo(l,r) calls[#calls+1]={'teleport',l.Z,r.Yaw} self.at=l return true end
    return a
end
local U={valid=function(o) return o end,address=function(o) return o.address end}
local function near(a,b) return math.abs(a-b)<1e-6 end

-- the table: SP's six tiers
assert(#Body.TIERS==6)
local want={{1.30,0.80},{1.55,1.00},{1.45,1.35},{1.65,1.15},{1.40,1.60},{1.60,1.20}}
for t,w in ipairs(want) do assert(Body.TIERS[t].speed==w[1] and Body.TIERS[t].scale==w[2],t) end

-- tier 3: dilation 1.08, movement x 1.45/1.08, size 1.35 lifted by the half height x 0.35 + 5
calls={}
local b=Body.new({U=U})
local a=actor(0x10)
b.apply(a,3,false)
assert(near(a.CustomTimeDilation,1.08))
local k=1.45/1.08
assert(near(a.CharacterMovement.MaxWalkSpeed,600*k) and near(a.CharacterMovement.MaxAcceleration,2000*k))
assert(near(a.CharacterMovement.RotationRate.Yaw,360*k) and a.CharacterMovement.RotationRate.Pitch==0)
assert(a.scale==1.35 and calls[2][1]=='teleport' and near(calls[2][2],100+90*0.35+5) and calls[2][3]==45)
-- the same tier again: no call
calls={}
b.apply(a,3,false)
assert(#calls==0 and a.scale==1.35)
-- tier 1 after tier 3: from the saved base, not from tier 3's values; it shrinks with no lift
b.apply(a,1,false)
assert(near(a.CharacterMovement.MaxWalkSpeed,600*1.30/1.08) and a.scale==0.80)
assert(#calls==1 and calls[1][1]=='scale')
-- reset: every base value back
b.reset(a)
assert(a.CustomTimeDilation==1.0 and a.scale==1.0 and a.CharacterMovement.MaxWalkSpeed==600)
assert(a.CharacterMovement.MaxAcceleration==2000 and a.CharacterMovement.RotationRate.Yaw==360)
-- a reset of an actor never applied: no call
calls={}
b.reset(actor(0x11))
assert(#calls==0)

-- tier 6 (erratic): the full speed as dilation, the movement untouched
local c=actor(0x20)
b.apply(c,6,false)
assert(near(c.CustomTimeDilation,1.60) and c.CharacterMovement.MaxWalkSpeed==600 and c.scale==1.20)

-- a boss keeps its own speed and size (its fight's triggers and arena are SB's)
calls={}
local d=actor(0x30)
b.apply(d,5,true)
assert(#calls==0 and d.CustomTimeDilation==1.0 and d.scale==1.0 and d.CharacterMovement.MaxWalkSpeed==600)

-- never slower than SB's own: a base dilation above the tier's stays; the cap is 1.6
local e=actor(0x40)
e.CustomTimeDilation=1.2
b.apply(e,1,false)
assert(e.CustomTimeDilation==1.2)
b.reset(e)
assert(e.CustomTimeDilation==1.2)
assert(Body.DIL_MAX==1.6 and Body.DIL_SMOOTH==1.08)

-- a call that raises (a freed component): apply returns false and logs nothing here; the rest still holds
local f=actor(0x50)
f.CharacterMovement=nil
assert(b.apply(f,2,false)==true and f.CustomTimeDilation==1.08)

-- speed(actor, mul): another speed from the saved base (frenzy: 1.30 x 1.35, held at 1.6); nil gives the tier's back; an
-- actor never applied: no call
local h=actor(0x60)
b.apply(h,1,false)
assert(b.speed(h,1.30*1.35)==true)
assert(near(h.CustomTimeDilation,1.08) and near(h.CharacterMovement.MaxWalkSpeed,600*1.6/1.08))
b.speed(h,nil)
assert(near(h.CharacterMovement.MaxWalkSpeed,600*1.30/1.08) and h.scale==0.80)
b.speed(h,9)
assert(near(h.CharacterMovement.MaxWalkSpeed,600*1.6/1.08),'capped at 1.6')
assert(b.speed(actor(0x61),1.5)==false)

-- SB's own time scale (FSBChangeTimeScale writes the character's dilation): an actor SB slows keeps SB's slow, a reset
-- gives SB's value back only while the actor still holds ours, a float read back counts as ours
local s=actor(0x70)
s.CustomTimeDilation=0.3 -- SB slows it before its tier comes
b.apply(s,3,false)
assert(s.CustomTimeDilation==0.3 and near(s.CharacterMovement.MaxWalkSpeed,600*1.45/1.08))
s.CustomTimeDilation=1.0 -- SB's slow ends
b.reset(s)
assert(s.CustomTimeDilation==1.0,'never the slow saved at apply')
local w=actor(0x71)
b.apply(w,3,false)
w.CustomTimeDilation=0.25 -- SB slows it after its tier came
b.reset(w)
assert(w.CustomTimeDilation==0.25,'SB\'s slow stays')
local f2=actor(0x72)
b.apply(f2,3,false)
f2.CustomTimeDilation=1.0800000429153442 -- 1.08 as the float SB stores
b.reset(f2)
assert(f2.CustomTimeDilation==1.0)
-- frenzy after SB's slow ended: the tier's dilation comes back from SB's value
local g=actor(0x73)
g.CustomTimeDilation=0.5
b.apply(g,1,false)
assert(g.CustomTimeDilation==0.5)
g.CustomTimeDilation=1.0
b.speed(g,nil)
assert(near(g.CustomTimeDilation,1.08))
b.reset(g)
assert(g.CustomTimeDilation==1.0)
-- hold(actor), paint.lua's look at a listed enemy: nothing while SB slows it, the tier's dilation back once SB wrote
-- its own value (a perfect dodge's slow on a tier 6 enemy)
local i=actor(0x74)
b.apply(i,6,false)
i.CustomTimeDilation=0.1
b.hold(i)
assert(i.CustomTimeDilation==0.1,'SB\'s slow stays')
i.CustomTimeDilation=1.0
b.hold(i)
assert(near(i.CustomTimeDilation,1.6),'the tier\'s speed comes back')
-- a frenzy keeps its own speed through a hold; its end gives the tier's back
b.apply(i,1,false)
b.speed(i,1.30*1.35)
i.CustomTimeDilation=1.0
b.hold(i)
assert(near(i.CustomTimeDilation,1.08) and near(i.CharacterMovement.MaxWalkSpeed,600*1.6/1.08))
b.speed(i,nil)
i.CustomTimeDilation=1.0
b.hold(i)
assert(near(i.CustomTimeDilation,1.08) and near(i.CharacterMovement.MaxWalkSpeed,600*1.30/1.08))
-- a new tier ends the frenzy's speed
b.speed(i,1.30*1.35)
b.apply(i,2,false)
i.CustomTimeDilation=1.0
b.hold(i)
assert(near(i.CharacterMovement.MaxWalkSpeed,600*1.55/1.08))
-- after a reset, and on a boss: nothing
b.reset(i)
b.hold(i)
assert(i.CustomTimeDilation==1.0 and i.CharacterMovement.MaxWalkSpeed==600)
b.apply(d,5,true)
b.hold(d)
assert(d.CustomTimeDilation==1.0)
print('body_test ok')
