-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/daynight/floodlight.lua over a fake drone: the light fades in and out over two seconds through the two fields
-- the drone's Blueprint adds; a cutscene and sbo off end it at once; photo mode writes nothing; its shadow is off only
-- while it shines; gun mode's hidden light shows again and is hidden again after; a new EVE, a Lua reload and a drone
-- gone are met without a write on a dead object and without taking our own value for SB's. Its beam is aimed again after
-- the drone's own tick and adds no haze. Matrix XIII's cone is kept for after ours. What the light had is given back
-- with no look for the mask.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Floodlight=require('world.daynight.floodlight')
local U=require('core.unreal')
local find,finds=U.find,0
U.find=function(path) finds=finds+1; return find(path) end

local function near(a,b) return math.abs(a-b)<1e-3*math.max(1,math.abs(b)) end
local next_at=0x1000
-- A fake engine object: its reflected fields are the table's own, its methods come from the second table.
local function object(fields,methods)
    next_at=next_at+0x100
    local at=next_at
    fields.alive,fields.writes=true,0
    local store={}
    for _,k in ipairs({'lightAddByVol','radiusAddByVol'}) do store[k],fields[k]=fields[k],nil end
    return setmetatable(fields,{
        __index=function(me,k)
            if k=='type' then return function() return 'UObject' end end
            if k=='IsValid' then return function() return rawget(me,'alive') end end
            if k=='GetAddress' then return function() return at end end
            assert(rawget(me,'alive'),'read of '..tostring(k)..' on a dead object')
            if store[k]~=nil then return store[k] end
            return methods[k]
        end,
        __newindex=function(me,k,v)
            assert(rawget(me,'alive'),'write of '..tostring(k)..' on a dead object')
            assert(store[k]~=nil,'no field '..tostring(k))
            store[k]=v
            rawset(me,'writes',rawget(me,'writes')+1)
        end})
end
local hooks,hook_raises={},false
RegisterHook=function(path,f)
    if hook_raises then error('no such function') end
    hooks[#hooks+1]={path=path,f=f}
end
local SB=0.15*375+20 -- The intensity CH_Drone_BP_C writes for the fake drone's two fields, with nothing added.
-- SB's own beam: the mask of Capped2, the cone of 30 and 40 degrees, the place on the drone's lens.
local MASK=object({},{})
StaticFindObject=function(path)
    assert(path=='/Game/Art/BG/Common/Light/Capped2.Capped2',path)
    return MASK
end
local function component(shadows)
    return object({bHiddenInGame=false,bVisible=true,CastShadows=shadows,shadow_writes=0,InnerConeAngle=30,
        OuterConeAngle=40,IESTexture=MASK,VolumetricScatteringIntensity=0.7,at=nil,turn=nil,moves=0},{
        SetInnerConeAngle=function(me,v) rawset(me,'InnerConeAngle',v) end,
        SetOuterConeAngle=function(me,v) rawset(me,'OuterConeAngle',v) end,
        SetVolumetricScatteringIntensity=function(me,v) rawset(me,'VolumetricScatteringIntensity',v) end,
        SetIntensity=function(me,v) rawset(me,'Intensity',v) end,
        SetIESTexture=function(me,v)
            -- The mask makes the light 50 times as strong: never over the intensity we added, for one frame even.
            assert(v==nil or near(me.Intensity,SB),'a flash')
            assert(v==nil or me.at==nil or me.at=='lens 3.5 0 1','the mask before the place')
            rawset(me,'IESTexture',v)
        end,
        K2_SetWorldLocationAndRotation=function(me,at,turn,sweep,_,teleport)
            assert(sweep==false and teleport==true)
            rawset(me,'at',at); rawset(me,'turn',turn); rawset(me,'moves',me.moves+1)
        end,
        K2_SetRelativeLocationAndRotation=function(me,at,turn,sweep,_,teleport)
            assert(sweep==false and teleport==true and turn.Pitch==0 and turn.Yaw==0 and turn.Roll==0)
            rawset(me,'at','lens '..at.X..' '..at.Y..' '..at.Z); rawset(me,'turn',nil)
        end,
        SetHiddenInGame=function(me,v,children) assert(children==false); rawset(me,'bHiddenInGame',v) end,
        SetVisibility=function(me,v,children) assert(children==false); rawset(me,'bVisible',v) end,
        SetCastShadows=function(me,v) rawset(me,'CastShadows',v); rawset(me,'shadow_writes',me.shadow_writes+1) end})
end
local class=object({},{})
local function drone(x,fields)
    local d={x=x,lightAddByVol=0,radiusAddByVol=0,AdaptiveLightPower=0.15,LightPower=20,
        SpotLight_OriginLocation={X=0,Y=0,Z=1},SpotLight_OffsetLocation={X=3.5,Y=0,Z=0},
        SpotLight=component(true),FX_Lensflare=component(true)}
    for k,v in pairs(fields or {}) do d[k]=v end
    return object(d,{K2_GetActorLocation=function(me) return {X=me.x,Y=0,Z=0} end,GetClass=function() return class end})
end
local eve=object({},{K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end})
local printed,now,looks,all,cut,cut_reads,walked
local view={Pitch=5,Yaw=90,Roll=0}
local function world(list)
    printed,now,looks,all,cut,cut_reads,walked={},100,0,list,false,0,false
    return Floodlight.new({log=function(m) printed[#printed+1]=m end,clock=function() return now end,
        view=function() return view end,
        cutscene=function() cut_reads=cut_reads+1; assert(cut~='raises','no EVE'); return cut end,
        drones=function() looks=looks+1; return all,walked end})
end
local function frames(light,seconds)
    for _=1,math.floor(seconds*50+0.5) do now=now+0.02; light.frame() end
end
local function pass(light,t) t.her=eve; light.pass(t) end
local POWER,REACH=Floodlight.POWER,Floodlight.REACH

-- 1. Dusk: the nearest drone within 30 m of EVE, faded in over two seconds, then not written again.
local far,mine=drone(2900),drone(150)
local light=world({far,mine})
pass(light,{goal=1})
assert(mine.lightAddByVol==0,'the light must not pop')
frames(light,1)
assert(mine.lightAddByVol>POWER*0.4 and mine.lightAddByVol<POWER*0.6,mine.lightAddByVol)
frames(light,1.2)
assert(near(mine.lightAddByVol,POWER) and near(mine.radiusAddByVol,REACH))
assert(far.writes==0 and far.SpotLight.shadow_writes==0)
assert(mine.SpotLight.CastShadows==false and mine.SpotLight.shadow_writes==1)
local writes=mine.writes
for _=1,40 do pass(light,{goal=1}); frames(light,0.25) end
assert(mine.writes==writes and looks==1,'a steady light must cost no write and no look')

-- 2. Dawn: faded out, SB's values and shadow back.
pass(light,{goal=0}); frames(light,1)
assert(mine.lightAddByVol>0)
frames(light,1.2); pass(light,{goal=0})
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.CastShadows==true)

-- 3. A cutscene ends it in that pass; it fades in again after.
pass(light,{goal=1}); frames(light,3)
cut=true; pass(light,{goal=1})
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.CastShadows==true)
frames(light,1)
assert(mine.lightAddByVol==0)
cut=false; pass(light,{goal=1})
assert(mine.lightAddByVol==0)
frames(light,3)
assert(near(mine.lightAddByVol,POWER))

-- 4. Photo mode: no write, in a fade too, whatever is asked meanwhile.
pass(light,{goal=0}); frames(light,1)
local kept=mine.lightAddByVol
assert(kept>0 and kept<POWER)
pass(light,{goal=0,hold=true}); frames(light,5)
assert(mine.lightAddByVol==kept and mine.SpotLight.CastShadows==false)
pass(light,{goal=1}); frames(light,3)
assert(near(mine.lightAddByVol,POWER))

-- 5. sbo off: gone in that call; a second one writes nothing.
light.stop(eve)
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.CastShadows==true)
writes=mine.writes
light.stop(eve); frames(light,1)
assert(mine.writes==writes)

-- 6. Gun mode hides every part of the drone: the light alone shows again at night, and is hidden again at dawn. Its
-- visibility is the Blueprint's: gun mode writes none and gives none back.
local function gun(d,hidden)
    for _,c in ipairs({d.SpotLight,d.FX_Lensflare}) do c:SetHiddenInGame(hidden,false) end
end
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3)
gun(mine,true); pass(light,{goal=1})
assert(mine.SpotLight.bHiddenInGame==false and mine.SpotLight.bVisible==true)
assert(mine.FX_Lensflare.bHiddenInGame==true)
pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(mine.SpotLight.bHiddenInGame==true and mine.SpotLight.bVisible==true)
-- The rifle away by day: gun mode's own restore is left alone.
gun(mine,false); pass(light,{goal=0})
assert(mine.SpotLight.bHiddenInGame==false and mine.SpotLight.bVisible==true)
-- The rifle away at night, then dawn: the light is not hidden.
pass(light,{goal=1}); frames(light,3); gun(mine,true); pass(light,{goal=1}); gun(mine,false); pass(light,{goal=1})
pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(mine.SpotLight.bHiddenInGame==false and mine.SpotLight.bVisible==true)
-- sbo off with the rifle out: hidden again as gun mode left it.
pass(light,{goal=1}); gun(mine,true); pass(light,{goal=1}); light.stop(eve)
assert(mine.SpotLight.bHiddenInGame==true)

-- The rifle out at night: the light is back in the next frame, not at the next pass. Not in photo mode, nor by day.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); gun(mine,true); frames(light,0.02)
assert(mine.SpotLight.bHiddenInGame==false and mine.SpotLight.bVisible==true and near(mine.lightAddByVol,POWER))
gun(mine,false); pass(light,{goal=1,hold=true}); gun(mine,true); frames(light,0.02)
assert(mine.SpotLight.bHiddenInGame==true)
gun(mine,false); pass(light,{goal=0}); frames(light,3); gun(mine,true); frames(light,0.02)
assert(mine.SpotLight.bHiddenInGame==true)
-- A cutscene while the rifle's aim hides the drone, then the aim over and the cutscene too: the light is seen again.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); gun(mine,true); frames(light,0.02)
cut=true; pass(light,{goal=1}); gun(mine,false); cut=false
pass(light,{goal=1}); frames(light,3)
assert(near(mine.lightAddByVol,POWER) and mine.SpotLight.bHiddenInGame==false and mine.SpotLight.bVisible==true)
-- Made invisible by something else while it shines: seen again in the next frame.
mine.SpotLight:SetVisibility(false,false); frames(light,0.02)
assert(mine.SpotLight.bVisible==true)

-- 6b. The log says when the light comes on and why it goes out, once each.
mine=drone(0); light=world({mine})
for _=1,3 do pass(light,{goal=1}); frames(light,1) end
assert(#printed==1 and printed[1]=='daynight: drone light on',table.concat(printed,' | '))
cut=true; pass(light,{goal=1}); pass(light,{goal=1}); cut=false
assert(#printed==2 and printed[2]=='daynight: drone light off: a cutscene',table.concat(printed,' | '))
pass(light,{goal=1}); frames(light,3); pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(#printed==4 and printed[4]=='daynight: drone light off: no night here',table.concat(printed,' | '))
pass(light,{goal=1}); light.stop(eve); pass(light,{goal=1})
assert(#printed==7 and printed[6]=='daynight: drone light off: sbo off' and printed[7]=='daynight: drone light on',
    table.concat(printed,' | '))
light=world({})
for _=1,60 do pass(light,{goal=1}) end
assert(#printed==1 and printed[1]=='daynight: drone light off: no drone within 30 m',table.concat(printed,' | '))

-- 7. A Lua reload at night: the next load goes on from the light it finds, and its shadow comes back at dawn.
mine=drone(0,{lightAddByVol=POWER,radiusAddByVol=REACH,SpotLight=component(false)})
light=world({mine})
pass(light,{goal=1}); frames(light,1)
assert(near(mine.lightAddByVol,POWER) and mine.writes==0)
pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(mine.lightAddByVol==0 and mine.SpotLight.CastShadows==true)
-- By day, or with the setting off, what an earlier load left goes out too: one look a load.
mine=drone(0,{lightAddByVol=POWER,radiusAddByVol=REACH,SpotLight=component(false)})
light=world({mine})
pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(mine.lightAddByVol==0 and mine.SpotLight.CastShadows==true and looks==1)
-- A reload just after the fade ends finds nothing owed: the last frame of the fade gave the shadow back.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); pass(light,{goal=0}); frames(light,3)
assert(mine.lightAddByVol==0 and mine.SpotLight.CastShadows==true)
-- A reload with the rifle out: the light shown alone is hidden again at dawn.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); gun(mine,true); pass(light,{goal=1})
light=world({mine})
pass(light,{goal=0}); frames(light,3)
assert(mine.lightAddByVol==0 and mine.SpotLight.bHiddenInGame==true and mine.SpotLight.bVisible==true)
-- The test brightness of an earlier load does not outlive it.
mine=drone(0,{lightAddByVol=POWER*2,radiusAddByVol=REACH,SpotLight=component(false)})
light=world({mine})
pass(light,{goal=1}); frames(light,1)
assert(near(mine.lightAddByVol,POWER))
-- A shadow SB itself turned off stays off.
mine=drone(0,{SpotLight=component(false)})
light=world({mine})
pass(light,{goal=1}); frames(light,3); pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(mine.SpotLight.CastShadows==false and mine.SpotLight.shadow_writes==0)

-- 8. No drone yet: looked for every 5 s, not each pass; by day, after the load's one look, never.
light=world({})
for _=1,40 do pass(light,{goal=1}) end
assert(looks==2,looks)
mine=drone(0); all={mine}
for _=1,20 do pass(light,{goal=1}) end
frames(light,3)
assert(near(mine.lightAddByVol,POWER))
light=world({})
for _=1,100 do pass(light,{goal=0}) end
assert(looks==1 and cut_reads==1,'a day pass after that look must read nothing')

-- A look that walked every object is made once a minute, as it is a long frame.
light=world({}); walked=true
for _=1,480 do pass(light,{goal=1}) end
assert(looks==2,looks)

-- 9. The drone dies with its world (its address may hold another object): no call on it, the next one lit.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,1)
rawset(mine,'alive',false); frames(light,1)
light.forget()
local after=drone(0); all={after}
pass(light,{goal=1}); frames(light,3)
assert(near(after.lightAddByVol,POWER))
-- EVE gone or new while the drone lives: SB's light at once, as no pass may come before sbo off.
gun(after,true); pass(light,{goal=1})
assert(after.SpotLight.bHiddenInGame==false)
light.forget()
assert(after.lightAddByVol==0 and after.radiusAddByVol==0 and after.SpotLight.CastShadows==true)
assert(after.SpotLight.bHiddenInGame==true)
gun(after,false); pass(light,{goal=1}); frames(light,3)
assert(near(after.lightAddByVol,POWER))
-- Another actor at the address: let go without a write.
rawset(after,'alive',true)
local other=object({},{})
getmetatable(after).__index=(function(was)
    return function(me,k) if k=='GetClass' then return function() return other end end return was(me,k) end
end)(getmetatable(after).__index)
writes=after.writes
pass(light,{goal=0}); frames(light,3)
assert(after.writes==writes)

-- 10. A read that raises is logged once and the light left alone in this world.
mine=drone(0,{FX_Lensflare=false}); light=world({mine})
for _=1,60 do pass(light,{goal=1}); frames(light,0.1) end
local said=0
for _,m in ipairs(printed) do if m:find('left alone in this world',1,true) then said=said+1 end end
assert(said==1,table.concat(printed,'\n'))
-- One raise on a lit drone gives back all that was written, then and not at sbo off only: the fields, the shadow and
-- gun mode's hiding.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); gun(mine,true); pass(light,{goal=1})
assert(near(mine.lightAddByVol,POWER) and mine.SpotLight.bHiddenInGame==false)
cut='raises'; pass(light,{goal=1})
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.CastShadows==true)
assert(mine.SpotLight.bHiddenInGame==true and light.status()=='drone light left alone')
-- The shadow's own call raises: the rest is given back all the same.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); gun(mine,true); pass(light,{goal=1})
rawset(mine.SpotLight,'SetCastShadows',function() error('no such call') end)
light.stop(eve)
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.bHiddenInGame==true)

-- 11. A cutscene may bring a drone of its own: EVE's is looked for only after it. One held that is left more than 30 m
-- behind gets SB's light back, and the one beside her is taken.
local scene=drone(50)
mine=drone(300); light=world({scene,mine}); cut=true
for _=1,30 do pass(light,{goal=1}) end
assert(looks==0)
cut,all=false,{mine}
pass(light,{goal=1}); frames(light,3)
assert(near(mine.lightAddByVol,POWER) and scene.writes==0)
local beside=drone(100)
all={mine,beside}; rawset(mine,'x',20000)
for _=1,2 do pass(light,{goal=1}) end
frames(light,3)
assert(mine.lightAddByVol==0 and mine.radiusAddByVol==0 and mine.SpotLight.CastShadows==true)
assert(near(beside.lightAddByVol,POWER))

-- 12. The brightness of sbo daynight light <n>, at once on a lit drone, and the status words.
mine=drone(0); light=world({mine})
assert(light.status()=='drone light off')
pass(light,{goal=1})
assert(light.power('x')==false and light.power('-1')==false and light.power('3000000')==false)
frames(light,3)
assert(light.power('1200')==true)
assert(near(mine.lightAddByVol,1200) and light.status()=='drone light 100 %, 1200')

-- 13. A wide beam: no mask, a wide cone, above the drone, turned where the player looks, each frame while it shines.
-- SB's own beam again with each way the light ends.
local function wide(d)
    local l=d.SpotLight
    return l.IESTexture==nil and l.OuterConeAngle==Floodlight.OUTER and l.InnerConeAngle==Floodlight.INNER
end
local function shipped(d)
    local l=d.SpotLight
    return l.IESTexture==MASK and l.OuterConeAngle==40 and l.InnerConeAngle==30 and (l.at==nil or l.at=='lens 3.5 0 1')
end
mine=drone(100); light=world({mine})
pass(light,{goal=0}); frames(light,1)
assert(shipped(mine) and mine.SpotLight.moves==0,'nothing moves by day')
pass(light,{goal=1}); frames(light,3)
assert(wide(mine))
local l=mine.SpotLight
-- Right above the drone, so a wall close ahead of it is lit too.
assert(near(l.at.X,100) and l.at.Y==0 and near(l.at.Z,Floodlight.ABOVE))
assert(l.turn.Yaw==90 and l.turn.Pitch==Floodlight.PITCH and l.turn.Roll==0)
view={Pitch=0,Yaw=180,Roll=0}; frames(light,0.02)
assert(near(l.at.X,100) and l.turn.Yaw==180)
local moves=l.moves
pass(light,{goal=1,hold=true}); frames(light,1)
assert(l.moves==moves,'photo mode moves nothing')
pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(shipped(mine) and mine.SpotLight.at=='lens 3.5 0 1')
pass(light,{goal=1}); frames(light,3); light.stop(eve)
assert(shipped(mine))
pass(light,{goal=1}); frames(light,3); cut=true; pass(light,{goal=1})
assert(shipped(mine)); cut=false
pass(light,{goal=1}); frames(light,3); light.forget()
assert(shipped(mine))
-- A Lua reload at night, then dawn: the next load gives SB's beam back.
-- The mask in hand died with that load: it is looked up by its path then only.
pass(light,{goal=1}); frames(light,3); assert(wide(mine))
finds=0
light=world({mine}); pass(light,{goal=0}); frames(light,3); pass(light,{goal=0})
assert(shipped(mine) and finds==1,finds)
pass(light,{goal=1}); frames(light,3); light.stop(eve)
assert(shipped(mine) and finds==1,finds)
-- No controller for a moment: the light stays where it was.
pass(light,{goal=1}); frames(light,3); view=nil; moves=mine.SpotLight.moves; frames(light,0.1)
assert(mine.SpotLight.moves==moves and light.status()~='drone light left alone')
view={Pitch=0,Yaw=0,Roll=0}
-- A raise gives it back too.
cut='raises'; pass(light,{goal=1})
assert(shipped(mine))
cut=false

-- 14. Matrix XIII gives the light a cone of 36 and 48 degrees. On it before ours, it is back after ours.
local function cone(d,inner,outer)
    d.SpotLight:SetInnerConeAngle(inner); d.SpotLight:SetOuterConeAngle(outer)
end
local function coned(d,inner,outer)
    return d.SpotLight.IESTexture==MASK and d.SpotLight.InnerConeAngle==inner and d.SpotLight.OuterConeAngle==outer
end
mine=drone(0); light=world({mine}); cone(mine,36,48)
pass(light,{goal=1}); frames(light,3)
assert(wide(mine))
light.stop(eve)
assert(coned(mine,36,48))
-- Set while ours shines: ours is back at the next pass, and theirs after.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); cone(mine,36,48); pass(light,{goal=1})
assert(wide(mine))
light.stop(eve)
assert(coned(mine,36,48))
-- sbo off with that module first: the cone it has just given back stays.
pass(light,{goal=1}); frames(light,3); cone(mine,30,40); light.stop(eve)
assert(coned(mine,30,40))

-- 15. sbo off in photo mode: the Blueprint writes no intensity there, so the light gets SB's and not darkness.
mine=drone(0); light=world({mine})
pass(light,{goal=1}); frames(light,3); pass(light,{goal=1,hold=true}); light.stop(eve)
assert(near(mine.SpotLight.Intensity,SB))

-- 16. A reload in the first 250 ms of the night: the shadow is off with the beam, and no light was added yet.
mine=drone(0); light=world({mine})
pass(light,{goal=1})
assert(mine.lightAddByVol==0 and wide(mine) and mine.SpotLight.CastShadows==false)
light=world({mine}); pass(light,{goal=0})
assert(mine.SpotLight.CastShadows==true and shipped(mine))

-- 17. The drone's own tick runs after our frame and puts the light back beside EVE's hand as its gun goes up or down: a
-- post hook on it, registered once a load, aims the light again in that frame.
local function tick(d)
    for _,h in ipairs(hooks) do
        h.f({type=function() return 'RemoteUnrealParam' end,get=function() return d end})
    end
end
hooks={}; mine=drone(100); light=world({mine})
pass(light,{goal=0}); frames(light,1)
assert(#hooks==0,'no hook before the first night')
for _=1,2 do pass(light,{goal=1}); frames(light,3); pass(light,{goal=0}); frames(light,3) end
pass(light,{goal=1}); frames(light,3)
assert(#hooks==1 and hooks[1].path:find('CH_Drone_BP_C:ReceiveTick',1,true))
l=mine.SpotLight
rawset(l,'at','the gun'); tick(mine)
assert(l.at~='the gun' and near(l.at.X,100) and near(l.at.Z,Floodlight.ABOVE))
-- Another drone, photo mode, the day, sbo off and a dead light: nothing.
local friends=drone(50)
moves=l.moves; tick(friends)
assert(l.moves==moves and friends.SpotLight.moves==0)
pass(light,{goal=1,hold=true}); tick(mine)
assert(l.moves==moves)
pass(light,{goal=0}); frames(light,3); moves=l.moves; tick(mine)
assert(l.moves==moves and shipped(mine))
pass(light,{goal=1}); frames(light,3); light.stop(eve); moves=l.moves; tick(mine)
assert(l.moves==moves and shipped(mine))
pass(light,{goal=1}); frames(light,3); rawset(l,'alive',false); tick(mine)
assert(light.status()~='drone light left alone')
-- No hook: said once, and the light shines all the same.
hooks,hook_raises={},true; mine=drone(100); light=world({mine})
for _=1,2 do pass(light,{goal=0}); frames(light,3); pass(light,{goal=1}); frames(light,3) end
said=0
for _,m in ipairs(printed) do if m:find('no such function',1,true) then said=said+1 end end
assert(said==1 and wide(mine) and near(mine.lightAddByVol,POWER),table.concat(printed,'\n'))
hook_raises=false

-- 18. The light adds no haze to the fog. EVE's tick writes the map's value each frame: 0 again after the drone's tick.
-- What it had is back with SB's beam, the engine's own 1 after a Lua reload.
hooks={}; mine=drone(100); light=world({mine}); l=mine.SpotLight
pass(light,{goal=1}); frames(light,3)
assert(l.VolumetricScatteringIntensity==0)
l:SetVolumetricScatteringIntensity(0.4); tick(friends)
assert(l.VolumetricScatteringIntensity==0.4)
tick(mine)
assert(l.VolumetricScatteringIntensity==0)
light.stop(eve)
assert(l.VolumetricScatteringIntensity==0.7)
pass(light,{goal=1}); frames(light,3)
light=world({mine}); light.stop(eve)
assert(l.VolumetricScatteringIntensity==1 and shipped(mine))
print('floodlight: PASS')
