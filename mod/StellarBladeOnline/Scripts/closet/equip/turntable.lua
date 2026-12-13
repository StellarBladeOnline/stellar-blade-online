-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons page's turntable (Schizo 8 Dec 2026: "weapon selection is an absolute mess", the weapon on her back socket
-- out of frame or sideways, each mod's own pivot and axis). While the page shows, the studio sword stands between the
-- camera and EVE: its mesh bounds' centre on the line from the camera to her middle (FRAC of the way), its longest side
-- upright and sized to FILL of her height as seen from there, turning SPEED degrees a second. It stays attached to her
-- (world setters each tick, so her idle sway does not carry it); off the page its relative place goes back as read.
-- Game check of 8 Dec 2026: the studio sword itself never moved: something writes Mesh_Weapon's place each frame (it
-- read back at her thigh a second later; taking it off its socket or making it Movable changed nothing). So SB's
-- sword is hidden on the page and a component of ours, drawing the same mesh and materials, turns instead; off the
-- page ours goes and SB's is unhidden (closet/equip/page.lua hides it off the page, and shows it if ours cannot stand).
local U=require('core.unreal')
local Turntable={}
Turntable.FRAC=0.55 -- Of the way from the camera to her middle: in front of her, so she never hides it.
Turntable.MID=95 -- cm above her body component's place (her feet): her middle.
Turntable.HEIGHT=170 -- cm, EVE's height: the weapon looks FILL of it.
Turntable.FILL=0.8
Turntable.SPEED=40 -- degrees a second.
-- The weapon stands once the camera read within STILL cm of the last tick's place (recording of 13 Dec 2026: placed from a
-- camera that moved in the same frame it showed far to her left). It waits WAIT s at most, so a held turn never hides it.
Turntable.STILL,Turntable.WAIT=0.5,1

-- Our own lights on the weapon: at, cm from its middle toward the camera, to the right and up as the camera sees it;
-- cd, candelas. SB's only studio lights on lighting channel 0, our copy's channel, are three fixed SpotLight_Item_*
-- spots [R the cooked BP_Studio_GameMenu]. They light this place at the unturned view and miss it once the view turns
-- (playtest of 11 Dec 2026: weapons black or lit from one side). REACH, cm: her middle is farther than that from both
-- at the whole-body view.
Turntable.LIGHTS={{at={90,-70,60},cd=40},{at={80,80,-10},cd=15}}
Turntable.REACH=250

-- v turned by the rotator rot, as FRotationMatrix does (degrees; Pitch about Y, Yaw about Z, Roll about X).
function Turntable.rotate(v,rot)
    local p,y,r=math.rad(rot.Pitch or 0),math.rad(rot.Yaw or 0),math.rad(rot.Roll or 0)
    local SP,CP,SY,CY,SR,CR=math.sin(p),math.cos(p),math.sin(y),math.cos(y),math.sin(r),math.cos(r)
    local x={CP*CY,CP*SY,SP}
    local yy={SR*SP*CY-CR*SY,SR*SP*SY+CR*CY,-SR*CP}
    local z={-(CR*SP*CY+SR*SY),CY*SR-CR*SP*SY,CR*CP}
    return {X=v.X*x[1]+v.Y*yy[1]+v.Z*z[1],Y=v.X*x[2]+v.Y*yy[2]+v.Z*z[2],Z=v.X*x[3]+v.Y*yy[3]+v.Z*z[3]}
end

-- The world place, rotation and scale that put bounds b (mesh space: Origin, BoxExtent) upright and centred on spot,
-- turned yaw degrees about the vertical.
function Turntable.place(b,spot,yaw)
    local e=b.BoxExtent
    local long=math.max(e.X,e.Y,e.Z)
    local rot={Pitch=0,Yaw=yaw,Roll=0}
    if long==e.X and e.X>e.Z then rot.Pitch=90 elseif long==e.Y and e.Y>e.Z then rot.Roll=90 end
    local s=long>0 and Turntable.FILL*Turntable.HEIGHT*Turntable.FRAC/(2*long) or 1
    local o=Turntable.rotate({X=b.Origin.X*s,Y=b.Origin.Y*s,Z=b.Origin.Z*s},rot)
    return {X=spot.X-o.X,Y=spot.Y-o.Y,Z=spot.Z-o.Z},rot,s
end

-- SB's blade edge material: Masked, OpacityMaskClipValue 0.3333 and the scalar Opacity 0 [R the cooked asset], so none of
-- its pixels is drawn. Three packs (Red Queen, Yamato, Cybernetic Sword) draw their whole sword with their copy of it.
Turntable.EDGE='CH_W_Sword_02_Blade_Edge'
-- The materials of SB's sword c on ours, a blade edge as an instance of ours with Opacity 1. stock: SB's own Blood Edge,
-- its materials as they are. UFunction tables read in Ghidra, build 26123051: GetMaterial 0x14662af60, SetMaterial
-- 0x14662b380, CreateDynamicMaterialInstance 0x14662ae80, SetScalarParameterValue 0x1465e0fb0.
function Turntable.materials(c,ours,stock,log)
    for i=0,c:GetNumMaterials()-1 do
        local m=c:GetMaterial(i)
        ours:SetMaterial(i,m)
        if not stock and U.valid(m) and U.text(m:GetFName())==Turntable.EDGE then
            local ran,why=pcall(function()
                ours:CreateDynamicMaterialInstance(i,m,FName('None')):SetScalarParameterValue(FName('Opacity'),1)
            end)
            if not ran then log('turntable: blade edge of slot '..i..' not shown: '..tostring(why)) end
        end
    end
end

-- One of LIGHTS (def) made on the studio actor of SB's sword c, or nil with no actor; one that fails half made is taken
-- off. As closet/equip/camera.lua's lights: deferred, Movable before the setters, finished on the actor's root.
-- UFunction params read in Ghidra, build 26123051: AddComponentByClass 0x146e19150, FinishAddComponent 0x146e193d0,
-- SetMobility 0x146e68870, SetIntensityUnits 0x146e53700, SetIntensity 0x146e52ca0, SetSourceRadius 0x146e62140,
-- SetCastShadows 0x146e53350, SetAttenuationRadius 0x146e536b0, K2_DestroyComponent 0x146e1be50.
function Turntable.light(c,def)
    local a=U.valid(c:GetOwner())
    if not a then return nil end
    local id=U.find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},{Pitch=0,Yaw=0,Roll=0},
        {X=1,Y=1,Z=1})
    local l=U.valid(a:AddComponentByClass(U.find('/Script/Engine.PointLightComponent'),false,id,true))
    if not l then return nil end
    local ran,why=pcall(function()
        l:SetMobility(2) -- Movable.
        l:SetIntensityUnits(1) -- Candelas.
        l:SetIntensity(def.cd)
        l:SetSourceRadius(20)
        l:SetCastShadows(false)
        a:FinishAddComponent(l,false,id)
        l:SetAttenuationRadius(Turntable.REACH) -- Movable and registered.
    end)
    if not ran then
        pcall(function() l:K2_DestroyComponent(l) end)
        error(why,0)
    end
    return l
end

-- o: sword (fn -> the studio sword component or nil), stand (fn(sword) -> a new component of ours drawing its mesh
-- and materials), light (fn(sword, def) -> a light of ours, def one of LIGHTS; optional),
-- dress (fn(sword, ours): its mesh and materials on ours again), key (fn(sword) -> its mesh's path),
-- drop (fn(ours): destroyed), valid (fn(x) -> x while it lives, else nil), full (fn(x) -> its full name), shot (fn -> closet/equip/camera.lua's shot: at, rot), body (fn
-- -> her body component's world place or nil), bounds (fn(mesh) -> its FBoxSphereBounds: Origin, BoxExtent), clock
-- (default os.clock), log. where (fn(component) -> a line on its place and state; optional): said once a weapon, a
-- second after it stood, for ours and SB's sword (test-all 9 Dec: a second copy fell from high up on some weapons).
function Turntable.new(o)
    local self={}
    local clock=o.clock or os.clock
    -- {c, ours, key, lights}: SB's sword, the component that turns in its place, the mesh it draws, our lights on it.
    local kept
    local start -- The clock at the turn's start.
    -- {since, at, done}: the page's start, the camera's last place, the view still (done), until ours stands.
    local wait
    local said=false
    local function fail(why)
        if not said then said=true; o.log('turntable: '..tostring(why)) end
    end
    local told={}
    local function tell(key,line) if not told[key] then told[key]=true; o.log('turntable: '..line) end end
    local function v3(v) return v and ('%.0f,%.0f,%.0f'):format(v.X or 0,v.Y or 0,v.Z or 0) or '?' end
    -- x still the object kept under name: valid and the same full name (a freed object's place taken by another
    -- reads another name).
    local function live(x,name)
        if not o.valid(x) then return false end
        local read,now=pcall(o.full,x)
        return read and now==name
    end
    -- Review of PR 65 (F5): the studio goes with its level (a map change after the menu closed on this page). A kept
    -- component that no longer lives is dropped from kept with no engine call.
    local function back()
        if not kept then return end
        local k=kept
        kept,start=nil,nil
        if live(k.ours,k.ours_name) then pcall(o.drop,k.ours) end
        for _,l in ipairs(k.lights) do if live(l.c,l.name) then pcall(o.drop,l.c) end end
        if not live(k.c,k.name) then return end
        local ran,why=pcall(function() k.c:SetHiddenInGame(false,true) end)
        if not ran then fail(why) end
    end
    -- Our lights made once with ours. The weapon stands without one that cannot be made.
    local function make_lights()
        for _,def in ipairs(o.light and Turntable.LIGHTS or {}) do
            local ran,l=pcall(o.light,kept.c,def)
            if ran and l then kept.lights[#kept.lights+1]={c=l,name=o.full(l),at=def.at}
            else tell('light','a light not made: '..tostring(not ran and l or 'no component')) end
        end
    end
    -- Each light at its place from spot, the weapon's middle, for a camera looking along yaw.
    local function place_lights(spot,yaw)
        for _,l in ipairs(kept.lights) do
            if o.valid(l.c) then
                local d=Turntable.rotate({X=-l.at[1],Y=l.at[2],Z=l.at[3]},{Yaw=yaw})
                l.c:K2_SetWorldLocationAndRotation({X=spot.X+d.X,Y=spot.Y+d.Y,Z=spot.Z+d.Z},{Pitch=0,Yaw=0,Roll=0},
                    false,{},false)
            end
        end
    end
    -- on: a sword of ours turns in front of her, SB's hidden; off: ours gone, SB's shown again (once).
    function self.tick(on)
        if not on then
            if next(told) then told={} end -- No new table a tick off the page.
            wait=nil
            return back()
        end
        local c=o.sword()
        if kept and not rawequal(kept.c,c) then back() end -- Another studio's sword.
        if not c then return end
        local ran,why=pcall(function()
            local cam,her=o.shot(),o.body()
            if not (cam and her and c.SkeletalMesh) then
                return tell('skip',('waits: camera %s, her place %s, mesh %s'):format(tostring(cam~=nil),
                    tostring(her~=nil),tostring(c.SkeletalMesh~=nil)))
            end
            local key=o.key(c)
            if not kept then
                wait=wait or {since=clock()}
                local was=wait.at
                wait.at=cam.at
                wait.done=wait.done or clock()-wait.since>=Turntable.WAIT or was~=nil and math.abs(was.X-cam.at.X)
                    +math.abs(was.Y-cam.at.Y)+math.abs(was.Z-cam.at.Z)<=Turntable.STILL
                if not wait.done then return end
                local ours=o.stand(c)
                if not ours then return tell('stand','no component of ours made') end
                kept={c=c,ours=ours,key=key,since=clock(),name=o.full(c),ours_name=o.full(ours),lights={}}
                c:SetHiddenInGame(true,true)
                make_lights()
                wait=nil
            elseif kept.key~=key then -- Another weapon picked: its mesh and materials on ours.
                o.dress(c,kept.ours)
                kept.key,kept.since=key,clock()
            end
            local b=o.bounds(c.SkeletalMesh)
            if not b then return tell('bounds','no bounds read on the sword mesh') end
            start=start or clock()
            local F=Turntable.FRAC
            local spot={X=cam.at.X+(her.X-cam.at.X)*F,Y=cam.at.Y+(her.Y-cam.at.Y)*F,
                Z=cam.at.Z+(her.Z+Turntable.MID-cam.at.Z)*F}
            local view=cam.rot and cam.rot.Yaw or 0
            local yaw=view+(clock()-start)*Turntable.SPEED
            local l,rot,s=Turntable.place(b,spot,yaw)
            kept.ours:K2_SetWorldLocationAndRotation(l,rot,false,{},false)
            kept.ours:SetWorldScale3D({X=s,Y=s,Z=s})
            local lit,dark=pcall(place_lights,spot,view)
            if not lit then tell('light place','a light not placed: '..tostring(dark)) end
            tell('placed',('%s put at %s (extent %s, scale %.2f), camera %s, her %s'):format(tostring(key),v3(l),
                v3(b.BoxExtent),s,v3(cam.at),v3(her)))
            local later='later '..tostring(key)
            if o.where and not told[later] and clock()-kept.since>1 then
                local function at(x) local ran2,line=pcall(o.where,x); return ran2 and tostring(line) or '?' end
                tell(later,("a second after %s stood: ours %s; SB's sword %s; %d lights of ours around %s"):format(
                    tostring(key),at(kept.ours),at(c),#kept.lights,v3(spot)))
            end
        end)
        if not ran then fail(why) end
    end
    -- true while a component of ours turns in SB's sword's place (SB's hidden by us) or waits for a still view.
    function self.turning() return kept~=nil or wait~=nil and not wait.done end
    -- The pause menu closed or on another tab, or sbo off (closet/equip/page.lua forget and stop; review of PR 65, F4):
    -- ours gone, SB's shown again, as off the page.
    function self.stop() return self.tick(false) end
    return self
end

return Turntable
