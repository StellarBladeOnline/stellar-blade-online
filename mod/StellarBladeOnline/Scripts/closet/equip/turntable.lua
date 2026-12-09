-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons page's turntable (Schizo 8 Dec 2026: "weapon selection is an absolute mess", the weapon on her back socket
-- out of frame or sideways, each mod's own pivot and axis). While the page shows, the studio sword stands between the
-- camera and EVE: its mesh bounds' centre on the line from the camera to her middle (FRAC of the way), its longest side
-- upright and sized to FILL of her height as seen from there, turning SPEED degrees a second. It stays attached to her
-- (world setters each tick, so her idle sway does not carry it); off the page its relative place goes back as read.
local Turntable={}
Turntable.FRAC=0.55 -- Of the way from the camera to her middle: in front of her, so she never hides it.
Turntable.MID=95 -- cm above her body component's place (her feet): her middle.
Turntable.HEIGHT=170 -- cm, EVE's height: the weapon looks FILL of it.
Turntable.FILL=0.8
Turntable.SPEED=40 -- degrees a second.
Turntable.REF_MODE=1 -- EAnimationMode::AnimationSingleNode: with no asset, the mesh's reference pose.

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

-- o: sword (fn -> the studio sword component or nil), shot (fn -> closet/equip/camera.lua's shot: at, rot), body (fn
-- -> her body component's world place or nil), bounds (fn(mesh) -> its FBoxSphereBounds: Origin, BoxExtent), clock
-- (default os.clock), log.
function Turntable.new(o)
    local self={}
    local clock=o.clock or os.clock
    local kept -- {c, l, r, s}: the sword's relative place read before the first turn.
    local start -- The clock at the turn's start.
    local said=false
    local function fail(why)
        if not said then said=true; o.log('turntable: '..tostring(why)) end
    end
    -- Game check (8 Dec 2026: the sword stayed sideways at her hip, no turntable line): each skip's reason, where it
    -- put the sword and where the sword is a second later, said once a page open.
    local told={}
    local function tell(key,line) if not told[key] then told[key]=true; o.log('turntable: '..line) end end
    local function v3(v) return v and ('%.0f,%.0f,%.0f'):format(v.X or 0,v.Y or 0,v.Z or 0) or '?' end
    local function copy(v) return v and {X=v.X,Y=v.Y,Z=v.Z} end
    local function back()
        if not kept then return end
        local k=kept
        kept,start=nil,nil
        local ran,why=pcall(function()
            if k.mode~=nil then k.c:SetAnimationMode(k.mode) end
            if k.mobility~=nil then k.c:SetMobility(k.mobility) end
            if k.parent then k.c:K2_AttachToComponent(k.parent,k.socket,0,0,0,false) end -- KeepRelative.
            k.c:K2_SetRelativeLocationAndRotation(k.l,k.r,false,{},false)
            k.c:SetRelativeScale3D(k.s)
        end)
        if not ran then fail(why) end
    end
    -- on: the sword turns in front of her; off: its place on her back again (once).
    function self.tick(on)
        if not on then told={}; return back() end
        local c=o.sword()
        if kept and not rawequal(kept.c,c) then kept=nil end -- Another studio's sword: the old one went with it.
        if not c then return end
        local ran,why=pcall(function()
            local cam,her=o.shot(),o.body()
            if not (cam and her and c.SkeletalMesh) then
                return tell('skip',('waits: camera %s, her place %s, mesh %s'):format(tostring(cam~=nil),
                    tostring(her~=nil),tostring(c.SkeletalMesh~=nil)))
            end
            local b=o.bounds(c.SkeletalMesh)
            if not b then return tell('bounds','no bounds read on the sword mesh') end
            if not kept then
                local r=c.RelativeRotation
                kept={c=c,l=copy(c.RelativeLocation),r={Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll},s=copy(c.RelativeScale3D)}
                -- In game (8 Dec 2026): SB's studio sword AnimBP (CH_W_Sword_01_AnimBP_Studio) drew the blade sideways at
                -- her thigh wherever the component was put. On the page it draws in its reference pose (one node, no
                -- asset); its own mode comes back off the page.
                -- In game (8 Dec 2026): the world setters left the studio sword where it was (read back at once): it is
                -- made Movable for the page (EComponentMobility 2), its own mobility back off the page.
                -- In game (8 Dec 2026): even Movable, the world setters left it on its socket (read back at once): it
                -- comes off its parent for the page (world kept), and goes back on the same socket off it.
                local gotp,parent=pcall(function() return c:GetAttachParent() end)
                if gotp and parent and parent.IsValid and parent:IsValid() then
                    kept.parent,kept.socket=parent,c:GetAttachSocketName()
                    c:K2_DetachFromComponent(1,1,1,false) -- KeepWorld.
                end
                local gotm,mob=pcall(function() return c.Mobility end)
                if gotm and type(mob)=='number' and mob~=2 then kept.mobility=mob; c:SetMobility(2) end
                local got,mode=pcall(function() return c.AnimationMode end)
                if got and type(mode)=='number' and mode~=Turntable.REF_MODE then
                    kept.mode=mode
                    c:SetAnimationMode(Turntable.REF_MODE)
                end
            end
            start=start or clock()
            local F=Turntable.FRAC
            local spot={X=cam.at.X+(her.X-cam.at.X)*F,Y=cam.at.Y+(her.Y-cam.at.Y)*F,
                Z=cam.at.Z+(her.Z+Turntable.MID-cam.at.Z)*F}
            local yaw=((cam.rot and cam.rot.Yaw or 0)+(clock()-start)*Turntable.SPEED)
            local l,rot,s=Turntable.place(b,spot,yaw)
            c:K2_SetWorldLocationAndRotation(l,rot,false,{},false)
            c:SetWorldScale3D({X=s,Y=s,Z=s})
            if not told.placed then
                local _,mode=pcall(function() return c.AnimationMode end)
                local _,class=pcall(function() return c.AnimClass and c.AnimClass:GetFullName() end)
                local _,mob=pcall(function() return c.Mobility end)
                tell('placed',('sword put at %s (extent %s, scale %.2f), camera %s, her %s; anim mode %s, mobility %s'
                    ..' (was %s), detached from %s at %s, AnimClass %s'):format(v3(l),v3(b.BoxExtent),s,v3(cam.at),
                    v3(her),tostring(mode),tostring(mob),tostring(kept.mobility),
                    tostring(kept.parent and kept.parent:GetFullName()),tostring(kept.socket),tostring(class)))
            end
            if clock()-start>1 and o.where then
                local ran2,at,drawn=pcall(o.where,c)
                if ran2 then tell('later',('a second later the sword is at %s, its root bone at %s'):format(v3(at),v3(drawn))) end
            end
        end)
        if not ran then fail(why) end
    end
    return self
end

return Turntable
