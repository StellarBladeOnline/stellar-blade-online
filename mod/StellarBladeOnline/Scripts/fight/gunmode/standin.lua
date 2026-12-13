-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A second drone beside EVE while the game's aim has hers on her arm, where gun mode hides it
-- (fight/gunmode/mode.lua's drone_frame). An actor of its own with the mesh her drone wears and its idle clip, no light
-- and no collision. It starts where her drone flew last, floats to its place and goes back to her drone at the end.
-- Read in the base paks of 26123051: CH_Drone_BP_C's mesh is CharacterMesh0 of CH_NPC_Drone, its clip Drone_Idle is a
-- loop of 5 s. Engine functions by name: SetLifeSpan 0x1464d1260, SetLightingChannels 0x1465bc1c8, SetRenderCustomDepth
-- 0x146624690, SetCustomDepthStencilValue 0x1466246e0.
local Actors=require('core.actors')
local Standin={}

Standin.CLIP='/Game/Art/Character/NPC/CH_NPC_Drone/Animation/Drone_Idle.Drone_Idle'
-- s: the actor's own life span, given again every second. One a Lua reload leaves behind goes by itself.
Standin.LIFE=10

-- Where it floats: at (right, ahead, up; cm) from her place, turned by the camera's yaw.
function Standin.place(her,yaw,at)
    local r=math.rad(yaw)
    local c,s=math.cos(r),math.sin(r)
    return {X=her.X+c*at[2]-s*at[1],Y=her.Y+s*at[2]+c*at[1],Z=her.Z+at[3]}
end
-- A step of dt seconds from a toward b, rate a second: the same path at any frame rate.
function Standin.step(a,b,dt,rate)
    local k=1-math.exp(-rate*dt)
    return {X=a.X+(b.X-a.X)*k,Y=a.Y+(b.Y-a.Y)*k,Z=a.Z+(b.Z-a.Z)*k}
end
function Standin.turn(a,b,dt,rate) return a+((b-a+180)%360-180)*(1-math.exp(-rate*dt)) end

-- g: fight/gunmode/mode.lua's helpers. cfg.drone_at, cfg.drone_rate, cfg.drone_back.
function Standin.new(g,cfg)
    local self={shown=false}
    local d -- {actor, path, mesh (its component), look (the mesh asset's path)}
    local free -- Her drone's place and yaw when it flew last.
    local at,yaw -- Ours now.
    local prev,life,back -- Clocks: the last frame, the last life span, the way back's start.
    local failed -- The look that could not be made: said once, not tried again until the next rifle out.

    local function drop()
        if d then pcall(Actors.remove,d) end
        d,self.shown=nil,false
    end
    local function make(drone)
        local m=drone.Mesh
        local look=g.path(m.SkeletalMesh)
        if d and d.look==look and Actors.same(d.actor,d.path) then return true end
        drop()
        if not look or look==failed then return false end
        local ok,err=pcall(function()
            d=Actors.spawn(g.pawn():GetWorld(),free.at,{Pitch=0,Yaw=free.yaw,Roll=0},{path=look})
            d.look=look
            d.actor:SetLifeSpan(Standin.LIFE)
            local c=d.mesh
            c:SetWorldScale3D(m:K2_GetComponentScale())
            -- Drawn as hers: SB's lights and its post-process go by these. Channel 3 is a field only.
            local l=m.LightingChannels
            c.LightingChannels.bChannel3=l.bChannel3==true
            c:SetLightingChannels(l.bChannel0==true,l.bChannel1==true,l.bChannel2==true)
            c:SetRenderCustomDepth(m.bRenderCustomDepth==true)
            c:SetCustomDepthStencilValue(m.CustomDepthStencilValue)
            Actors.apply(d,{asset=Standin.CLIP,loop=true,rate=1})
        end)
        if not ok then
            drop(); failed=look
            g.log('drone: none floats in the aim ('..tostring(err)..')')
        end
        return ok
    end
    local function show(on)
        if self.shown==on then return end
        self.shown=on
        d.mesh:SetHiddenInGame(not on,false)
    end

    -- Every frame with the rifle out. drone: hers. docked: it is on her arm. gone: SB hides it. cam_yaw: the camera's.
    -- true while hers is to be hidden.
    local function frame(drone,p,docked,gone,cam_yaw,now)
        local dt=math.min(math.max(now-(prev or now),0),0.1)
        prev=now
        if not docked then
            local m=drone.Mesh
            free={at=m:K2_GetComponentLocation(),yaw=m:K2_GetComponentRotation().Yaw}
        end
        if gone or not docked and not self.shown then
            if d then show(false) end
            back=nil
            return docked
        end
        if docked then back=nil else back=back or now end
        free=free or {at=drone:K2_GetActorLocation(),yaw=cam_yaw}
        if not self.shown then
            if not make(drone) then return docked end
            at,yaw=free.at,free.yaw
        elseif not Actors.same(d.actor,d.path) then drop(); return docked end
        local to,to_yaw=free.at,free.yaw
        if docked then
            to=Standin.place(p:K2_GetActorLocation(),cam_yaw,cfg.drone_at)
            to_yaw=cam_yaw+drone.Mesh.RelativeRotation.Yaw
        end
        local rate=docked and cfg.drone_rate or cfg.drone_rate*3
        at,yaw=Standin.step(at,to,dt,rate),Standin.turn(yaw,to_yaw,dt,rate)
        -- Back at her drone: hers shows again in the same frame.
        if back and (now-back>=cfg.drone_back or (at.X-to.X)^2+(at.Y-to.Y)^2+(at.Z-to.Z)^2<25) then
            show(false); back=nil
            return false
        end
        d.mesh:K2_SetWorldLocationAndRotation(at,{Pitch=0,Yaw=yaw,Roll=0},false,{},true)
        show(true)
        if now-(life or -9)>=1 then life=now; d.actor:SetLifeSpan(Standin.LIFE) end
        return true
    end
    function self.frame(drone,p,docked,gone,cam_yaw,now)
        if self.dead then return docked end
        local ok,hide=pcall(frame,drone,p,docked,gone,cam_yaw,now)
        if ok then return hide end
        drop()
        self.dead=true -- None until the next rifle out: one made and dropped each frame would cost more than it shows.
        g.log('drone: the one in the aim stopped ('..tostring(hide)..')')
        return docked
    end
    -- The rifle goes away, a new controller or map.
    function self.stop() drop(); free,prev,back,life,failed,self.dead=nil,nil,nil,nil,nil,nil end
    return self
end

return Standin
