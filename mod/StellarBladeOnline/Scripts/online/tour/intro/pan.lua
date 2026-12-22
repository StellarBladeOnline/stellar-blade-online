-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its camera calls (take and give back the view, the sweep) are a copy of fight/enemies/spectate.lua's.
-- online/tour/intro/pan.lua: the camera of Lily's intro (LILY-03). look('adam'), look('aria') or look('lily') blends
-- this player's view to a fixed shot before that NPC (Schizo, 17 December: a blend to a fixed shot near each, the pans
-- always play in full). look(nil) blends it back to EVE. busy() is true while a pan plays (its BLEND, then HOLD) and for
-- the BLEND back to EVE, so her input never comes back before her view. Only this player's camera moves and nothing is paused.
-- The view is taken only from EVE's pawn or from a camera of ours, so a cutscene keeps its own. An NPC past REACH of
-- EVE has no body (story/adam/body/stand.lua's and fight/classes/trainer/aria.lua's NEAR), so there is no pan. A pan
-- that fails is logged and the intro goes on.
-- One camera an NPC (core/actors.lua), so the engine blends from one to the other. They go GONE s after the view is
-- back, never while it is not EVE's: a cutscene that held it may give it back to the camera it took it from. Their
-- paths stay in the stores, so the next Lua load removes the cameras this one left.
local Pan={BLEND=1.2,HOLD=3,GONE=1, -- s
    BACK=260,UP=150,AIM=120,REACH=15000} -- cm: before the NPC, over their floor, the height it looks at.
-- Lily speaks, so her shot is close: her mouth and her hands. SIDE: degrees round her to her right, where her gestures
-- look (seen in game on 21 December 2026), or to her left while EVE stands within NEAR cm on her right. No hold: a press
-- goes on once the blend is over.
Pan.SHOTS={lily={BACK=160,UP=145,AIM=128,SIDE=30,NEAR=300,HOLD=0}}
local IDS={'adam','aria','lily'}
-- Where the camera stands and how it turns: BACK before place p ({feet, yaw}), looking back at them. Without a yaw (no
-- body stands there) it is on the side of eve. id: SHOTS' numbers in place of Pan's.
function Pan.shot(p,eve,id)
    local f,s=p.feet,Pan.SHOTS[id] or Pan
    local dx,dy=eve.X-f.X,eve.Y-f.Y
    local toward=math.deg(math.atan(dy,dx)) -- EVE's side.
    local yaw=p.yaw or toward
    if s.SIDE then
        local theirs=dx*dx+dy*dy<s.NEAR*s.NEAR and (toward-yaw)%360<180
        yaw=yaw+(theirs and -s.SIDE or s.SIDE)
    end
    local r=math.rad(yaw)
    return {X=f.X+math.cos(r)*s.BACK,Y=f.Y+math.sin(r)*s.BACK,Z=f.Z+s.UP},
        {Pitch=math.deg(math.atan(s.AIM-s.UP,s.BACK)),Yaw=yaw+180,Roll=0}
end
-- o: place(id) ({feet, yaw or nil} or nil), me() (core/where.lua's), store(id) (core/link.lua's store), log(m), now()
-- in s, actors (core/actors.lua), player (core/player.lua), unreal (core/unreal.lua).
function Pan.new(o)
    local self={}
    local U,actors,player=o.unreal,o.actors,o.player
    local cams={} -- By id: core/actors.lua's spawn.
    local shown,till,gone_at=nil,0,nil -- The NPC in view, the end of its pan or of the blend back, when the cameras go.
    local swept,failed=false,nil
    local function alive(id)
        local c=cams[id]
        if c and not actors.same(c.actor,c.path) then cams[id],c=nil,nil end -- Gone with its map.
        return c
    end
    local function ours(view)
        for _,id in ipairs(IDS) do
            local c=alive(id)
            if c and U.address(c.actor)==U.address(view) then return true end
        end
        return false
    end
    local function take(id,cut)
        local pc,eve,m,p=player.controller(),player.her(),o.me(),o.place(id)
        if not (pc and eve and m and p) then return false end
        local dx,dy=m.at.X-p.feet.X,m.at.Y-p.feet.Y
        if dx*dx+dy*dy>Pan.REACH*Pan.REACH then return false end
        local view=U.valid(pc:GetViewTarget())
        if not view or not (U.address(view)==U.address(eve) or ours(view)) then return false end
        local c=alive(id)
        if not c then
            local at,rot=Pan.shot(p,m.at,id)
            c=actors.spawn(eve:GetWorld(),at,rot,{camera=true})
            cams[id]=c
            o.store(id).save(c.path)
            c.mesh:SetFieldOfView(U.value_of(pc.PlayerCameraManager:GetFOVAngle()))
        end
        local blend=cut and 0 or Pan.BLEND
        pc:SetViewTargetWithBlend(c.actor,blend,0,0,false)
        shown,till,gone_at=id,o.now()+blend+(Pan.SHOTS[id] or Pan).HOLD,nil
        o.log('intro: camera on '..id)
        return true
    end
    local function guard(f)
        local ok,why=pcall(f)
        if not ok and why~=failed then failed=why o.log('intro: camera: '..tostring(why)) end
        return ok and why
    end
    -- The view back to EVE when a camera of ours has it. True once it is hers.
    local function back()
        local pc,eve=player.controller(),player.her()
        local view=pc and U.valid(pc:GetViewTarget())
        if not (eve and view) then return false end
        if ours(view) then
            pc:SetViewTargetWithBlend(eve,Pan.BLEND,0,0,false)
            till=o.now()+Pan.BLEND
            return false
        end
        return U.address(view)==U.address(eve)
    end
    local function give()
        if next(cams) then gone_at=o.now()+Pan.BLEND+Pan.GONE end
        if not shown then return end
        shown,till=nil,0
        back()
    end
    local function leave()
        gone_at=o.now()+Pan.BLEND+Pan.GONE
        if not back() then return end
        gone_at=nil
        for _,id in ipairs(IDS) do
            local c=cams[id]
            if c then
                cams[id]=nil
                guard(function() actors.remove(c) o.store(id).clear() end)
            end
        end
    end
    -- id: 'adam', 'aria', 'lily' or nil (EVE). One that cannot be shown gives the view back. cut: no blend.
    function self.look(id,cut)
        if id and id==shown then return end
        if not (id and guard(function() return take(id,cut) end)) then guard(give) end
    end
    function self.busy() return o.now()<till end
    -- The cameras an earlier Lua load left: the view back on EVE if one had it, then swept.
    local function sweep()
        for _,id in ipairs(IDS) do
            local path=o.store(id).load()
            if path then
                local pc,eve=player.controller(),player.her()
                local view=pc and U.valid(pc:GetViewTarget())
                if view and eve and actors.same(view,path) then pc:SetViewTargetWithBlend(eve,0,0,0,false) end
                actors.sweep(path,'camera')
                o.store(id).clear()
            end
        end
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then swept=true guard(sweep) end
        if gone_at and o.now()>=gone_at then guard(leave) end
    end
    return self
end
return Pan
