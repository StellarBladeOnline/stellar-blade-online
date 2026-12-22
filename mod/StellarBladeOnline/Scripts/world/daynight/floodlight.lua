-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The drone's floodlight at night (tests/lua/world/daynight/floodlight_test.lua): SB's own spot light on EVE's drone,
-- made stronger, so the night keeps its sky, moon and exposure. No light is added. CH_Drone_BP_C's tick (its bytecode
-- read in the paks of build 26123051) sets that light each frame, out of photo mode, to DroneLightIntensity * 375 +
-- lightAddByVol + LightPower, and its reach to min(that factor * 1500 + radiusAddByVol, 1500) cm. SB's factor follows the
-- scene's luminance (EVE's actor tick 0x141a59970: 1.0 at 0.01 and under, 0.15 at 0.06 and over). Only the Blueprint's
-- event LightAdd writes the two added fields and no cooked asset of SB calls it, so they rest at 0: we write them, and 0
-- again after.
-- The light is unitless (ULocalLightComponent's IntensityUnits 0, read by the brightness function 0x144141a20).
-- SB masks that light with the light profile Capped2 (+0x330): half its brightness is gone 5 degrees off the centre and
-- nearly all past 25 (its 256 texels, read in the paks), so no power and no cone lights more than a patch. While it
-- shines the mask is off (SetIESTexture, native exec 0x144840e90), which also takes the profile's factor of 50.48 away,
-- and the cone is wide (SetInnerConeAngle 0x1449569f0 writes +0x408, SetOuterConeAngle 0x1449568f0 +0x40C). It hangs
-- right above the drone, turned where the player looks, for an even light on the ground, on a wall close ahead and on
-- EVE's back. The Blueprint writes the light's place only with its mesh, its gun and the bullet, the turn, the cone and
-- the mask never. Its tick runs after our frame: a post hook on it aims the light again before that frame is drawn.
-- It adds no haze while it shines: SetVolumetricScatteringIntensity (native exec 0x144841f10, its setter 0x1440d7b00)
-- writes +0x288. EVE's actor tick writes the map's value there each frame, so the hook writes 0 again after it.
-- Its shadow is off while it shines (SetCastShadows, native exec 0x144843870, bit 2 of the flags at +0x27C): the drone
-- flies behind EVE, so hers would lie across the lit ground.
-- Gun mode (fight/gunmode/mode.lua) hides every component of the drone with bHiddenInGame, which SB's Blueprint never
-- writes: the lens flare's says the parts are hidden. The light alone is shown meanwhile, and hidden again after. Its
-- visibility is never taken away: the Blueprint gives that back only as the drone's gun goes up or down.
-- o: log, drones() -> the CH_Drone_BP_C actors of EVE's world and true when every object was walked for them,
-- view() -> where the player looks, a rotation, or nil, cutscene() -> true while one plays, clock (os.clock).
local U=require('core.unreal')
local Floodlight={
    POWER=300000, -- Added to the drone light's intensity. SB's own reaches 375 here and about 1100 under water.
    REACH=1500, -- cm, the Blueprint's own cap.
    MOST=2000000, -- The most sbo daynight light takes.
    INNER=45,OUTER=80, -- Degrees from the beam's centre: full to the first, dark at the second.
    ABOVE=300,PITCH=-25, -- cm over the drone, and degrees.
}
-- The drone's tick, hooked once a Lua load with the first beam: RegisterHook is slow for a class not in memory.
local HOOK='/Game/Art/Character/NPC/CH_NPC_Drone/Blueprints/CH_Drone_BP.CH_Drone_BP_C:ReceiveTick'
-- SB's own beam, for what an earlier Lua load left on: the component's template in CH_Drone_BP_C.
local MASK,INNER,OUTER='/Game/Art/BG/Common/Light/Capped2.Capped2',30,40
local HAZE=1 -- ULightComponentBase's constructor 0x1440d72e0.
local NO_TURN={Pitch=0,Yaw=0,Roll=0}
local FADE=2 -- s from dark to full.
local NEAR=30 -- m: a drone farther from EVE is not hers.
local LOOK_EVERY=20 -- Passes of 250 ms between looks for a drone while there is none (5 s).
local WALK_EVERY=240 -- The same after a look that walked every object, a long frame (60 s).

function Floodlight.new(o)
    local self={}
    local power=Floodlight.POWER
    local d=nil -- The drone: {actor, at (its address), light, flare, class (its address), beam, shadow, shown (what
    -- we changed on the light), mask, haze, inner, outer (what the light had before our beam)}.
    local level,goal=0,0 -- The light now and where it fades to, 0 to 1.
    local at=nil -- The clock at the last frame of a fade.
    local hold=false -- Photo mode or a frozen world: nothing is written.
    local wait=0 -- Passes to the next look for the drone.
    local owed=true -- One look even with no light asked: an earlier Lua load may have left its light on.
    local hooked=false -- The hook on the drone's tick was tried in this Lua load.
    local said=nil -- The last word logged: 'on', or why it is off.
    local dead=false -- A read or a write raised in this world: all given back, nothing more done in it.

    local function say(word)
        if word==said then return end
        if said or word~='no night here' then
            o.log('daynight: drone light '..(word=='on' and word or 'off: '..word))
        end
        said=word
    end
    -- The drone held, while it is still that actor: a freed address may hold another object.
    local function held()
        local ok=d and U.valid(d.actor) and U.address(d.actor:GetClass())==d.class and U.valid(d.light)
            and U.valid(d.flare)
        if not ok then d=nil end
        return d
    end
    local function write()
        d.actor.lightAddByVol=power*level
        d.actor.radiusAddByVol=Floodlight.REACH*level
    end
    local function look(her)
        local best,best_m=nil,NEAR
        local here=her:K2_GetActorLocation()
        local drones,walked=o.drones()
        if walked then wait=WALK_EVERY-1 end
        for _,a in ipairs(drones) do
            if U.valid(a) then
                local m=U.metres(a:K2_GetActorLocation(),here)
                if m<best_m then best,best_m=a,m end
            end
        end
        if not best then return end
        d={actor=best,at=U.address(best),light=assert(U.valid(best.SpotLight),'the drone has no SpotLight'),
            flare=assert(U.valid(best.FX_Lensflare),'the drone has no FX_Lensflare'),class=U.address(best:GetClass())}
        -- A light already on is an earlier load's: it goes on from there, with its shadow and gun mode's hiding owed.
        level=math.min(1,best.lightAddByVol/power)
        if best.lightAddByVol>power then write() end -- That load's sbo daynight light.
        d.beam=d.light.OuterConeAngle==Floodlight.OUTER
        d.shadow=(level>0 or d.beam) and d.light.CastShadows==false
        d.shown=d.flare.bHiddenInGame==true and d.light.bHiddenInGame==false
    end
    -- What goes with the light, on or off: its beam, its shadow, and gun mode's hiding.
    local function beam(on)
        local l=d.light
        if on then
            if not d.beam then
                d.mask,d.haze,d.beam=l.IESTexture,l.VolumetricScatteringIntensity,true
                l:SetIESTexture(nil)
                l:SetVolumetricScatteringIntensity(0)
            end
            -- Not our cone: SB's, or the one Matrix XIII gives this light, also while ours shines. Back after ours.
            if l.OuterConeAngle~=Floodlight.OUTER then
                d.inner,d.outer=l.InnerConeAngle,l.OuterConeAngle
                l:SetInnerConeAngle(Floodlight.INNER)
                l:SetOuterConeAngle(Floodlight.OUTER)
            end
            return
        end
        if not d.beam then return end
        -- The mask is 50 times our light: SB's intensity first, as its Blueprint's tick writes it, so that nothing
        -- flashes before that tick. In photo mode the tick writes none.
        l:SetIntensity(d.actor.AdaptiveLightPower*375+d.actor.LightPower)
        -- Back on the lens, where the Blueprint puts it.
        local from,by=d.actor.SpotLight_OriginLocation,d.actor.SpotLight_OffsetLocation
        l:K2_SetRelativeLocationAndRotation({X=from.X+by.X,Y=from.Y+by.Y,Z=from.Z+by.Z},NO_TURN,false,{},true)
        l:SetVolumetricScatteringIntensity(d.haze or HAZE)
        l:SetIESTexture(U.valid(d.mask) or U.find(MASK))
        if l.OuterConeAngle==Floodlight.OUTER then -- Else Matrix XIII has just given SB's back.
            l:SetInnerConeAngle(d.inner or INNER)
            l:SetOuterConeAngle(d.outer or OUTER) -- Last: what a later Lua load knows our beam by.
        end
        d.beam=false
    end
    local function aim()
        local look_to=o.view()
        if not look_to then return end
        local at=d.actor:K2_GetActorLocation()
        d.light:K2_SetWorldLocationAndRotation({X=at.X,Y=at.Y,Z=at.Z+Floodlight.ABOVE},
            {Pitch=Floodlight.PITCH,Yaw=look_to.Yaw,Roll=0},false,{},true)
    end
    local function shadow(on)
        if on and d.light.CastShadows==true then
            d.light:SetCastShadows(false)
            d.shadow=true
        elseif not on and d.shadow then
            d.light:SetCastShadows(true)
            d.shadow=false
        end
    end
    local function hiding(on)
        local hidden=d.flare.bHiddenInGame==true
        if on and hidden and d.light.bHiddenInGame==true then
            d.light:SetHiddenInGame(false,false)
            d.shown=true
        elseif not on and hidden and d.shown then
            d.light:SetHiddenInGame(true,false)
        end
        if on and d.light.bVisible==false then d.light:SetVisibility(true,false) end
        if not on or not hidden then d.shown=false end
    end
    local function parts(on) beam(on); shadow(on); hiding(on) end
    local function dark()
        goal=0
        if level>0 then level=0; write() end
        parts(false)
    end
    local function try(f,...)
        if dead then return end
        local ok,e=pcall(f,...)
        if ok then return end
        level,goal=0,0
        local sure,there=pcall(held)
        if sure and there then -- Each alone: one of them may be what raised.
            pcall(write); pcall(beam,false); pcall(shadow,false); pcall(hiding,false)
        end
        d,dead=nil,true
        o.log('daynight: drone light: '..U.why(e)..'; given back, left alone in this world')
    end

    local function follow(ctx)
        if U.address(ctx)~=d.at or not U.valid(d.light) then return end
        aim()
        if d.light.VolumetricScatteringIntensity~=0 then d.light:SetVolumetricScatteringIntensity(0) end
    end
    -- After each tick of any CH_Drone_BP_C.
    local function ticked(ctx)
        if d and d.beam and not hold then try(follow,ctx) end
    end
    local function hook()
        if hooked or not (d and d.beam) then return end
        hooked=true
        local ok,e=pcall(RegisterHook,HOOK,ticked)
        if not ok then o.log('daynight: drone light: no hook on its tick: '..U.why(e)) end
    end

    -- A new EVE, none, or a new world: a drone that still lives gets SB's light back, a dead one no write.
    function self.forget()
        try(function() if held() then dark() end end)
        d,level,goal,at,hold,wait,owed,dead,said=nil,0,0,nil,false,0,true,false,nil
    end
    -- Every 250 ms. t: goal (0 to 1), her (EVE or nil), hold (photo mode, a frozen world).
    function self.pass(t)
        hold=t.hold==true
        if hold or not t.her then return end
        try(function()
            if not held() then
                level=0
                goal=0
                if t.goal<=0 and not owed then return end
                if wait>0 then wait=wait-1; return end
                if o.cutscene() then return end -- It may hold a drone of its own.
                wait,owed=LOOK_EVERY-1,false
                look(t.her)
                if not d then
                    if t.goal>0 then say('no drone within '..NEAR..' m') end
                    return
                end
            end
            if t.goal>0 or level>0 then
                if o.cutscene() then say('a cutscene'); return dark() end
                if U.metres(d.actor:K2_GetActorLocation(),t.her:K2_GetActorLocation())>NEAR then
                    dark()
                    d,wait=nil,0
                    say('the drone is more than '..NEAR..' m away')
                    return
                end
            end
            goal=t.goal
            if goal>0 then say('on') elseif level==0 then say('no night here') end
            parts(goal>0 or level>0)
            hook()
        end)
    end
    -- Gun mode hides the light with the drone in the frame the rifle comes out: waiting for the pass would blink it.
    local function lit()
        if not held() then return end
        if d.light.bHiddenInGame==true or d.light.bVisible==false then hiding(true) end
        if d.beam then aim() end
    end
    -- Every frame: the light kept shown and aimed while it shines, and a step of the fade.
    function self.frame()
        if hold or not d then at=nil; return end
        if level>0 then try(lit) end
        if not d or level==goal then at=nil; return end
        local now=o.clock()
        local step=(now-(at or now))/FADE
        at=now
        if step<=0 then return end
        level=level<goal and math.min(goal,level+step) or math.max(goal,level-step)
        try(function()
            if not held() then return end
            write()
            if level==0 then parts(false) end -- Before a Lua reload can lose what is owed.
        end)
    end
    -- sbo off: SB's light in this call.
    function self.stop(her)
        hold=false
        try(function()
            if not held() and owed and her then owed=false; look(her) end
            if d then dark() end
            if said=='on' then say('sbo off') end
        end)
    end
    -- sbo daynight light <n>: the intensity added, until a Lua reload. ok and the line to show.
    function self.power(text)
        local n=type(text)=='string' and text:match('^%d+$') and tonumber(text)
        if not n or n<1 or n>Floodlight.MOST then
            return false,'sbo daynight light: a whole number from 1 to '..Floodlight.MOST
        end
        power=n
        if level>0 and not hold then try(function() if held() then write() end end) end
        return true,'daynight: the drone light adds '..n..' until a Lua reload'
    end
    function self.status()
        if dead then return 'drone light left alone' end
        if level==0 and goal==0 then return 'drone light off' end
        return string.format('drone light %d %%, %d',math.floor(level*100+0.5),power)
    end
    return self
end
return Floodlight
