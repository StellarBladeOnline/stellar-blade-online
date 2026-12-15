-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Copies Survival Protocol's tier speed and size (SurvivalProtocol, here online/modes/sp/legacy/main.lua: TIERS speed
-- and scale, RL_MOB_DIL_SMOOTH, RL_MOB_DIL_MAX, rlSetMobSpeed, rlResetMobSpeed, applyTier's size block and resetLook).
-- Schizo decided the port (2026-12-10); it falls under the SBO License.
-- fight/tiers/body.lua: the speed and size of world tiers' raised enemies. paint.lua calls apply() when it colours an
-- actor and reset() when it gives its look back (off, a fault, sbo off, 8 s after the actor left the list). As SP:
-- the speed goes through the actor's own time dilation up to 1.08 (a faster animation waits at SB's hit frames, run
-- on world time) and the rest through movement (MaxWalkSpeed, MaxAcceleration and the yaw of RotationRate). Tier 6,
-- SP's erratic Revenant, takes its whole speed as dilation. No enemy runs past 1.6. Only the actor's dilation changes,
-- never the world's, and never below its own: nothing slows (the multiplayer rule). The size scales the actor; a body
-- that grows is lifted by its capsule's half height x the growth + 5 cm, so its feet stay above the ground. A boss
-- keeps its own speed and size: its arena and its fight's triggers are SB's. Each actor's base values are saved at its
-- first apply and a later tier starts from them.
-- SB sets an actor's dilation too: FSBChangeTimeScale::Execute 0x141b1e390 stores a time scale in FSBActor +0x27c4
-- (0x141b1e4bc) and in the character's CustomTimeDilation (AActor +0xb0, params 0x1464ca5c8) at 0x141b1e50e, only when
-- the scale changes. So the dilation the actor holds is SB's own unless it still holds ours. While SB slows the actor
-- (below 1) the tier leaves the dilation alone. paint.lua calls hold() at its look at a listed actor: once SB's slow
-- ended, the tier's speed is set again. A reset gives SB's value back only while the actor still holds ours.
-- The game's parts are reflection names UE4SS resolves (SB-Win64-Shipping.exe, build 26123051, strings): AActor
-- CustomTimeDilation 0x1459acbc0, SetActorScale3D 0x1464d1370, GetActorScale3D 0x1464d16d0, K2_TeleportTo
-- 0x1464d10e8, K2_GetActorLocation 0x1464d1560, K2_GetActorRotation 0x1464d1578; ACharacter CharacterMovement
-- 0x1463dea80, CapsuleComponent 0x145cff9a8; UCharacterMovementComponent MaxWalkSpeed 0x146516fd8, MaxAcceleration
-- 0x146516f70, RotationRate 0x145fbfd90; UCapsuleComponent GetScaledCapsuleHalfHeight 0x146510968.
local Body={
    -- SP's six tiers: 1 Swarmer, 2 Rusher, 3 Brute, 4 Splitter, 5 Juggernaut, 6 Revenant.
    TIERS={{speed=1.30,scale=0.80},{speed=1.55,scale=1.00},{speed=1.45,scale=1.35},{speed=1.65,scale=1.15},
        {speed=1.40,scale=1.60},{speed=1.60,scale=1.20,erratic=true}},
    DIL_SMOOTH=1.08, -- the most dilation a smooth tier takes
    DIL_MAX=1.6,     -- no enemy runs faster
    LIFT_CM=5,
}

-- o: {U=core.unreal}.
function Body.new(o)
    local U=o.U
    local self={}
    local base={} -- by address: {dil (SB's own), set (the dilation we wrote or nil), walk, acc, rot, scale, tier,
    -- mul (a trait's speed, nil: the tier's)}
    local function movement(actor)
        local ok,m=pcall(function() return U.valid(actor.CharacterMovement) end)
        return ok and m or nil
    end
    local function save(actor)
        local b={}
        pcall(function() b.scale=actor:GetActorScale3D().X end)
        local cm=movement(actor)
        if cm then
            pcall(function() b.walk=cm.MaxWalkSpeed end)
            pcall(function() b.acc=cm.MaxAcceleration end)
            pcall(function() local r=cm.RotationRate b.rot={Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll} end)
        end
        return b
    end
    -- Speed k on the movement from the saved base.
    local function move(actor,b,k)
        local cm=movement(actor)
        if not cm then return end
        pcall(function() if b.walk then cm.MaxWalkSpeed=b.walk*k end end)
        pcall(function() if b.acc then cm.MaxAcceleration=b.acc*k end end)
        pcall(function() if b.rot then cm.RotationRate={Pitch=b.rot.Pitch,Yaw=b.rot.Yaw*k,Roll=b.rot.Roll} end end)
    end
    local function size(actor,from,to)
        if math.abs(to-from)<1e-6 then return end
        pcall(function()
            local hh=actor.CapsuleComponent:GetScaledCapsuleHalfHeight()
            actor:SetActorScale3D({X=to,Y=to,Z=to})
            if to>from then -- grown: lift it by the capsule's growth so its feet stay above the ground
                local l=actor:K2_GetActorLocation()
                local yaw=actor:K2_GetActorRotation().Yaw
                actor:K2_TeleportTo({X=l.X,Y=l.Y,Z=l.Z+hh*(to/from-1)+Body.LIFT_CM},{Pitch=0.0,Yaw=yaw,Roll=0.0})
            end
        end)
    end
    -- Whether the actor still holds the dilation we wrote (a float read back: a margin).
    local function ours(actor,b)
        return b.set~=nil and math.abs(actor.CustomTimeDilation-b.set)<1e-4
    end
    -- The dilation and movement for the actor's speed (a trait's or its tier's) from the saved base, held at DIL_MAX.
    local function run(actor,b)
        local T=Body.TIERS[b.tier]
        local mul=math.min(Body.DIL_MAX,b.mul or T.speed)
        local dil=T.erratic and mul or math.min(mul,Body.DIL_SMOOTH)
        pcall(function()
            if not ours(actor,b) then b.dil=actor.CustomTimeDilation end
            if b.dil<1 then b.set=nil return end -- SB slows it: its time scale stays
            b.set=math.max(b.dil,dil)
            actor.CustomTimeDilation=b.set
        end)
        move(actor,b,mul/dil)
    end
    -- Another speed on an actor that holds its tier (a trait's: frenzy); nil gives the tier's speed back. False for an
    -- actor never applied.
    function self.speed(actor,mul)
        local b=base[U.address(actor)]
        if not (b and b.tier) then return false end
        b.mul=mul
        run(actor,b)
        return true
    end
    -- The actor's speed again once SB wrote its own dilation over ours and its slow ended.
    function self.hold(actor)
        local b=base[U.address(actor)]
        if not (b and b.tier) or ours(actor,b) or actor.CustomTimeDilation<1 then return end
        run(actor,b)
    end
    -- Tier t's speed and size on actor; a boss keeps its own. True once it holds the tier.
    function self.apply(actor,t,boss)
        local T=Body.TIERS[t]
        if not T or boss then return false end
        local address=U.address(actor)
        local b=base[address]
        if b and b.tier==t then return true end
        if not b then b=save(actor) base[address]=b end
        local was=b.tier and Body.TIERS[b.tier].scale*(b.scale or 1) or (b.scale or 1)
        b.tier,b.mul=t,nil
        run(actor,b)
        size(actor,was,T.scale*(b.scale or 1))
        return true
    end
    -- The base values back; an actor never applied makes no call.
    function self.reset(actor)
        local address=U.address(actor)
        local b=base[address]
        if not b then return end
        base[address]=nil
        pcall(function() if ours(actor,b) then actor.CustomTimeDilation=b.dil end end)
        move(actor,b,1)
        local now=b.tier and Body.TIERS[b.tier].scale*(b.scale or 1) or (b.scale or 1)
        if math.abs(now-(b.scale or 1))>1e-6 then
            pcall(function() local s=b.scale or 1 actor:SetActorScale3D({X=s,Y=s,Z=s}) end)
        end
    end
    -- An actor gone (freed): its saved values go with no call.
    function self.forget(address) base[address]=nil end
    return self
end

return Body
