-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters' copy of closet/equip/studio.lua's load_async and done_loading: assets asked through the engine's async
-- load before characters/stage.lua puts them on, so no frame waits for a load.
-- Measured in game (2026-12-21): LoadAsset, then the registry's GetAsset, held a frame for about 80 ms an asset of
-- SBO's own pak. The closet's async loads of meshes of the same pak took 11 to 50 ms, with SB's menu open, and held
-- none.
-- UKismetSystemLibrary::LoadAsset (exec 0x14482ba40) makes an action whose base constructor 0x1442bfcb0 calls
-- RequestAsyncLoad 0x1445c5440: the load starts inside the call. StreamInternal 0x1445c4fc0 asks the package loader
-- 0x1429c3970 by the package's name, so an asset the cooked registry does not list loads too. The exec adds an action at
-- each call (0x1442c57f0) and looks for no earlier one of the same UUID. Build 26123051.
local U=require('core.unreal')
local Ahead={}
-- s an asset not in memory is waited for. Past it the caller loads it itself, which says what is missing.
-- shortcut: a slow disk holds that frame, wait longer while the package is in memory (Studio.SLOW_WAIT) if a log shows it
Ahead.WAIT=1
Ahead.UUID=3000000 -- LatentInfo UUIDs of their own (the closet's start at 0, 1000000 and 2000000).
local KISMET='/Script/Engine.Default__KismetSystemLibrary'
local function load_async(path,actor,uuid)
    local k=U.find(KISMET)
    local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path))
    k:LoadAsset(actor,soft,{},{Linkage=-1,UUID=uuid,ExecutionFunction=FName('None'),CallbackTarget=actor})
end
-- Whether x is loaded through: a find can give an object the loader still works on. true when UE4SS has no flag table.
local function done(x)
    local i,f=rawget(_G,'EInternalObjectFlags'),rawget(_G,'EObjectFlags')
    if not (i and f and i.AsyncLoading and f.RF_NeedLoad) then return true end
    return not x:HasAnyInternalFlags(i.AsyncLoading) and not x:HasAnyFlags(f.RF_NeedLoad)
end
-- o: log, actor() the world context and callback target of a load (nil: none now), clock.
function Ahead.new(o)
    local clock=o.clock or os.clock
    local asked,uuid,off={},Ahead.UUID,false -- asked: the clock of a path's ask, false once its wait is out.
    local function ready(path)
        if off or path==nil or path=='' then return true end
        local ok,x,told=pcall(function() return U.object_at(path,U.controller()) end)
        if not (ok and told) then return true end -- No way to see it come in: loaded in its frame, as before.
        x=U.valid(x)
        if x then
            asked[path]=nil
            local read,in_now=pcall(done,x)
            return not read or in_now
        end
        if asked[path]==false then return true end
        if asked[path] then
            if clock()-asked[path]<Ahead.WAIT then return false end
            asked[path]=false
            return true
        end
        local actor=U.valid(o.actor())
        if not actor then return true end
        uuid=uuid+1
        local went,why=pcall(load_async,path,actor,uuid)
        if not went then
            off=true
            o.log('stage: no async load ('..U.why(why)..'): assets load in their frame')
            return true
        end
        asked[path]=clock()
        return false
    end
    local self={}
    -- True once each of paths is loaded through or no longer waited for. Each other one is asked at the first call.
    function self.ready(paths)
        local all=true
        for _,p in ipairs(paths) do if not ready(p) then all=false end end
        return all
    end
    return self
end
return Ahead
