-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons page's turntable (Schizo 8 Dec 2026: "weapon selection is an absolute mess", the weapon on her back socket
-- out of frame or sideways, each mod's own pivot and axis). While the page shows, the studio sword stands between the
-- camera and EVE: its mesh bounds' centre on the camera's look axis (FRAC of the way to her middle), its longest side
-- upright and FILL of the view's height there, turning SPEED degrees a second. It stays attached to her
-- (world setters each tick, so her idle sway does not carry it); off the page its relative place goes back as read.
-- Game check of 8 Dec 2026: the studio sword itself never moved: something writes Mesh_Weapon's place each frame (it
-- read back at her thigh a second later; taking it off its socket or making it Movable changed nothing). So SB's
-- sword is hidden on the page and a component of ours, drawing the same mesh and materials, turns instead; off the
-- page ours goes and SB's shows again.
-- Game check (test-all, 9 Dec 2026): a second after the page opened SB's UIStudio_Accessory_Start sequence moved the
-- camera to her head (relative -645 to -130 cm, 'camera: probe weapons open +1 s'); the sword, put toward her middle
-- and sized for her whole body, fell below that frame and overfilled it. So it is framed in the camera's own view: on
-- its look axis, FRAC of the way to her middle, its longest side FILL of the view's height there (shot's tanv).
local Turntable={}
Turntable.FRAC=0.55 -- Of the way from the camera to her middle: in front of her, so she never hides it.
Turntable.MID=95 -- cm above her body component's place (her feet): her middle.
Turntable.FILL=0.8 -- Of the view's height the weapon's longest side spans.
Turntable.SPEED=40 -- degrees a second.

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
-- turned yaw degrees about the vertical, its longest side size cm.
function Turntable.place(b,spot,yaw,size)
    local e=b.BoxExtent
    local long=math.max(e.X,e.Y,e.Z)
    local rot={Pitch=0,Yaw=yaw,Roll=0}
    if long==e.X and e.X>e.Z then rot.Pitch=90 elseif long==e.Y and e.Y>e.Z then rot.Roll=90 end
    local s=long>0 and size/(2*long) or 1
    local o=Turntable.rotate({X=b.Origin.X*s,Y=b.Origin.Y*s,Z=b.Origin.Z*s},rot)
    return {X=spot.X-o.X,Y=spot.Y-o.Y,Z=spot.Z-o.Z},rot,s
end

-- o: sword (fn -> the studio sword component or nil), stand (fn(sword) -> a new component of ours drawing its mesh
-- and materials), dress (fn(sword, ours): its mesh and materials on ours again), key (fn(sword) -> its mesh's path),
-- drop (fn(ours): destroyed), shot (fn -> closet/equip/camera.lua's shot: at, look, tanv, rot), body (fn
-- -> her body component's world place or nil), bounds (fn(mesh) -> its FBoxSphereBounds: Origin, BoxExtent), clock
-- (default os.clock), log.
function Turntable.new(o)
    local self={}
    local clock=o.clock or os.clock
    local kept -- {c, ours, key}: SB's sword, the component that turns in its place, the mesh it draws.
    local start -- The clock at the turn's start.
    local said=false
    local function fail(why)
        if not said then said=true; o.log('turntable: '..tostring(why)) end
    end
    local told={}
    local function tell(key,line) if not told[key] then told[key]=true; o.log('turntable: '..line) end end
    local function v3(v) return v and ('%.0f,%.0f,%.0f'):format(v.X or 0,v.Y or 0,v.Z or 0) or '?' end
    local function back()
        if not kept then return end
        local k=kept
        kept,start=nil,nil
        pcall(o.drop,k.ours)
        local ran,why=pcall(function() k.c:SetHiddenInGame(false,true) end)
        if not ran then fail(why) end
    end
    -- on: a sword of ours turns in front of her, SB's hidden; off: ours gone, SB's shown again (once).
    function self.tick(on)
        if not on then told={}; return back() end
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
                local ours=o.stand(c)
                if not ours then return tell('stand','no component of ours made') end
                kept={c=c,ours=ours,key=key}
                c:SetHiddenInGame(true,true)
            elseif kept.key~=key then -- Another weapon picked: its mesh and materials on ours.
                o.dress(c,kept.ours)
                kept.key=key
            end
            local b=o.bounds(c.SkeletalMesh)
            if not b then return tell('bounds','no bounds read on the sword mesh') end
            start=start or clock()
            local a=cam.at
            local f={X=cam.look.X-a.X,Y=cam.look.Y-a.Y,Z=cam.look.Z-a.Z}
            local n=math.sqrt(f.X^2+f.Y^2+f.Z^2)
            local d=Turntable.FRAC*math.sqrt((her.X-a.X)^2+(her.Y-a.Y)^2+(her.Z+Turntable.MID-a.Z)^2)
            local spot={X=a.X+f.X/n*d,Y=a.Y+f.Y/n*d,Z=a.Z+f.Z/n*d}
            local yaw=((cam.rot and cam.rot.Yaw or 0)+(clock()-start)*Turntable.SPEED)
            local l,rot,s=Turntable.place(b,spot,yaw,Turntable.FILL*2*d*cam.tanv)
            kept.ours:K2_SetWorldLocationAndRotation(l,rot,false,{},false)
            kept.ours:SetWorldScale3D({X=s,Y=s,Z=s})
            tell('placed',('%s put at %s (extent %s, scale %.2f), camera %s, her %s'):format(tostring(key),v3(l),
                v3(b.BoxExtent),s,v3(cam.at),v3(her)))
            if clock()-start>1 and o.where then
                local ran2,at=pcall(o.where,kept.ours)
                if ran2 then tell('later',('a second later ours is at %s'):format(v3(at))) end
            end
        end)
        if not ran then fail(why) end
    end
    return self
end

return Turntable
