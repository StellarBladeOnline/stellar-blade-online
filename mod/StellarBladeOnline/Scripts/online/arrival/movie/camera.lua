-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its camera calls (take and give back the view, the sweep) are a copy of online/tour/intro/pan.lua's.
-- online/arrival/movie/camera.lua: the camera of the arrival's movie. play(points) takes this player's view and moves
-- along a path (movie/path.lua). The last point is held until stop(). Only this player's camera moves. Nothing is
-- paused.
-- The view is taken only from EVE or from our own camera, so a cutscene keeps its own. When something else takes the
-- view, or the camera went with its map, the play ends and nothing is touched. After stop() the view goes back to EVE.
-- The camera is removed only once the view is hers. Its path stays in the store, so the next Lua load gives the view
-- back and removes a camera this one left.
-- shortcut: one camera for every shot, so the engine may blend a few frames over a cut. The movie is black over each
-- cut between two shots (movie.lua). The cut inside shot 13 is open: a second camera when that shows in the game.
local Path=require('online.arrival.movie.path')
local Camera={}
-- o: actors (core/actors.lua), player (core/player.lua), unreal (core/unreal.lua), store (core/link.lua's store),
-- log(m), now() in s.
function Camera.new(o)
    local self={}
    local U,actors,player=o.unreal,o.actors,o.player
    local cam=nil -- core/actors.lua's spawn.
    local points,began,fov,bias=nil,0,nil,nil -- The path that plays, its start, the camera's field of view and light.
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
        local at,rot,wide,_,light=Path.at(points,t)
        cam.mesh:K2_SetWorldLocationAndRotation(at,rot,false,{},true)
        if wide~=fov then fov=wide cam.mesh:SetFieldOfView(wide) end
        -- UCameraComponent's PostProcessSettings (+0x320, record 0x14650cfc0; the fields' names at 0x14663ad38 and
        -- 0x145f94fe0). Without it the map's own bias shows the city too dark from far off.
        if light~=bias then
            local look=cam.mesh.PostProcessSettings
            look.bOverride_AutoExposureBias,look.AutoExposureBias,bias=true,light,light
        end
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
    -- True once the path plays; nil and why.
    function self.play(list)
        local why='the camera did not start (UE4SS.log says why)'
        local ok=guard(function()
            local pc,eve,view=engine()
            if not (pc and sweep()) then why='EVE is not there yet' return false end
            if not (U.address(view)==U.address(eve) or ours(view)) then
                why='another camera has the view'
                return false
            end
            if not alive() then
                local at,rot=Path.at(list,0)
                cam,fov,bias=actors.spawn(eve:GetWorld(),at,rot,{camera=true}),nil,nil
                o.store.save(cam.path)
            end
            points,began=list,o.now()
            put(0)
            if not ours(view) then pc:SetViewTargetWithBlend(cam.actor,0,0,0,false) end
            return true
        end)
        if ok then return true end
        points=nil -- tick() gives the view back when the camera has it.
        return nil,why
    end
    function self.is_on() return points~=nil end
    -- Each frame: the camera along its path.
    function self.frame()
        if not points then return end
        local on=guard(function()
            local _,_,view=engine()
            if not (view and ours(view)) then return false end
            put(o.now()-began)
            return true
        end)
        if on then return end
        points=nil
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
        points,hers_at=nil,0
        guard(function() give(blend) end)
    end
    -- Every 250 ms, after sbo off too. True in the pass that looked an earlier load's camera up: that may cost a walk.
    function self.tick()
        looked=false
        if guard(sweep) and not points then guard(give) end
        return looked
    end
    return self
end
return Camera
