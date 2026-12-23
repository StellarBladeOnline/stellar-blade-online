-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its camera calls (take and give back the view, the sweep) are a copy of online/tour/intro/pan.lua's.
-- online/arrival/movie/camera.lua: the camera of the arrival's movie. play(cuts) takes this player's view and moves
-- along a path (movie/path.lua), with the colours, the focus and the light of each cut. The last picture is held until
-- stop(). Only this player's camera moves and only this camera has the look, so it ends with it. Nothing is paused.
-- The view is taken only from EVE or from our own camera, so a cutscene keeps its own. When something else takes the
-- view, or the camera went with its map, the play ends and nothing is touched. After stop() the view goes back to EVE.
-- The camera is removed only once the view is hers. Its path stays in the store, so the next Lua load gives the view
-- back and removes a camera this one left.
-- shortcut: one camera for every cut, so the engine may blend a few frames over one. In the game it looked right (22
-- December 2026): a second camera when that changes.
local Path=require('online.arrival.movie.path')
local Camera={}
-- o: actors (core/actors.lua), player (core/player.lua), unreal (core/unreal.lua), store (core/link.lua's store),
-- log(m), now() in s.
function Camera.new(o)
    local self={}
    local U,actors,player=o.unreal,o.actors,o.player
    local cam=nil -- core/actors.lua's spawn.
    local cuts,began,last=nil,0,nil -- The path that plays, when its second 0 was, the second its picture is held at.
    local fov,look=nil,{} -- The camera's field of view and the post process fields it has, each as last written.
    local swept,looked,failed=false,false,nil -- looked: this pass looked the earlier camera up.
    local hers_at=0 -- When the last blend back to EVE is over: the camera stays until then.
    local function alive()
        if cam and not actors.same(cam.actor,cam.path) then cam=nil end -- Gone with its map.
        return cam
    end
    local function ours(view) return alive()~=nil and U.address(cam.actor)==U.address(view) end
    local function engine() -- The controller, EVE and what this player sees; nil while one is missing (a map loads).
        local pc,eve=player.controller(),player.her()
        local view=pc and U.valid(pc:GetViewTarget())
        if eve and view then return pc,eve,view end
    end
    -- What f gives, or nil after an error (said once in a row).
    local function guard(f)
        local ok,why=pcall(f)
        if ok then return why end
        if why~=failed then failed=why o.log('camera: '..tostring(why)) end
    end
    local function put(t)
        local held=last~=nil and t>=last
        local at,rot,wide,post=Path.at(cuts,held and last or t,held)
        cam.mesh:K2_SetWorldLocationAndRotation(at,rot,false,{},true)
        if wide~=fov then fov=wide cam.mesh:SetFieldOfView(wide) end
        -- UCameraComponent's PostProcessSettings (+0x320, record 0x14650cfc0). The fields' records are in shots.lua.
        -- Without AutoExposureBias the map's own bias shows the city too dark from far off.
        local s=nil
        local function write(field,v)
            s=s or cam.mesh.PostProcessSettings
            look[field],s['bOverride_'..field]=v,v~=nil
            if type(v)=='table' then
                local to=s[field]
                for axis,x in pairs(v) do to[axis]=x end
            elseif v~=nil then s[field]=v end
        end
        for field in pairs(look) do if post[field]==nil then write(field,nil) end end
        for field,v in pairs(post) do if look[field]~=v then write(field,v) end end
    end
    -- The camera an earlier Lua load left: the view back on EVE if it had it, then removed. True once done.
    local function sweep()
        if swept then return true end
        local path=o.store.load()
        if path then
            local pc,eve,view=engine()
            if not pc then return false end
            if actors.same(view,path) then pc:SetViewTargetWithBlend(eve,0,0,0,false) end
            looked=true
            actors.sweep(path,'camera')
            o.store.clear()
        end
        swept=true
        return true
    end
    -- list: the cuts. from: the second it starts with, 0 without one. hold: the second whose picture stays, the end of
    -- the cut before it; nil plays to the end. True once the path plays; nil and why.
    function self.play(list,from,hold)
        local why='the camera did not start (UE4SS.log says why)'
        local ok=guard(function()
            local pc,eve,view=engine()
            if not (pc and sweep()) then why='EVE is not there yet' return false end
            if not (U.address(view)==U.address(eve) or ours(view)) then
                why='another camera has the view'
                return false
            end
            if not alive() then
                local at,rot=Path.at(list,from or 0)
                cam,fov,look=actors.spawn(eve:GetWorld(),at,rot,{camera=true}),nil,{}
                o.store.save(cam.path)
            end
            cuts,began,last=list,o.now()-(from or 0),hold
            put(from or 0)
            if not ours(view) then pc:SetViewTargetWithBlend(cam.actor,0,0,0,false) end
            return true
        end)
        if ok then return true end
        cuts=nil -- tick() gives the view back when the camera has it.
        return nil,why
    end
    function self.is_on() return cuts~=nil end
    -- Each frame: the camera along its path.
    function self.frame()
        if not cuts then return end
        local on=guard(function()
            local _,_,view=engine()
            if not (view and ours(view)) then return false end
            put(o.now()-began)
            return true
        end)
        if on then return end
        cuts=nil
        o.log('camera: the view is not ours any more: stopped')
    end
    -- The view back to EVE while our camera has it, over blend s, then the camera gone.
    local function give(blend)
        if o.now()<hers_at or not alive() then return end
        local pc,eve,view=engine()
        if not pc then return end
        if ours(view) then
            hers_at=o.now()+(blend or 0)
            return pc:SetViewTargetWithBlend(eve,blend or 0,0,0,false)
        end
        if U.address(view)~=U.address(eve) then return end -- A cutscene's: it may give the view back to our camera.
        local gone=cam
        cam=nil
        actors.remove(gone)
        o.store.clear()
    end
    -- blend: s, or nil for a cut, also in the middle of a blend.
    function self.stop(blend)
        cuts,hers_at=nil,0
        guard(function() give(blend) end)
    end
    -- Every 250 ms, after sbo off too. True in the pass that looked an earlier load's camera up: that may cost a walk.
    function self.tick()
        looked=false
        if guard(sweep) and not cuts then guard(give) end
        return looked
    end
    return self
end
return Camera
