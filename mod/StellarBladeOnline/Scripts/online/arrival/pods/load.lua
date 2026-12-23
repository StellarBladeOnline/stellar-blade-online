-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.arrival's copy of story/adam/body/load.lua, cut to assets without a skeleton. Load.engine is its copy of the
-- calls in story/adam/body/game.lua.
-- online/arrival/pods/load.lua: the pods' meshes and effects loaded off the game thread. A load on it stalls the game.
-- Nothing here holds an asset between two passes (core/keep.lua does, unless it is off). Who asks
-- makes its actor in the pass that gets the object.
local U=require('core.unreal')
-- WAIT: s until an asset asked for counts as not on this PC. Its load may wait behind a map's. IDLE: s without a call
-- after which it is asked for again.
local Load={WAIT=10,IDLE=2}
-- One async load of path, EVE as world context and callback target.
function Load.ask(path,eve,uuid)
    local k=U.find('/Script/Engine.Default__KismetSystemLibrary')
    local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path))
    k:LoadAsset(eve,soft,{},{Linkage=-1,UUID=uuid,ExecutionFunction=FName('None'),CallbackTarget=eve})
end
-- Whether obj is loaded through. A find may give one that still loads.
function Load.loaded(obj)
    return not obj:HasAnyInternalFlags(EInternalObjectFlags.AsyncLoading) and not obj:HasAnyFlags(EObjectFlags.RF_NeedLoad)
end
-- o: find(path) the object in memory or nil, ask(path), loaded(obj), clock() in seconds. Gives load(path): the object,
-- false while it loads, nil when it is not on this PC.
function Load.new(o)
    local asked={}
    return function(path)
        local a=o.find(path)
        if a and o.loaded(a) then
            asked[path]=nil
            return a
        end
        local now=o.clock()
        local was=asked[path]
        if not was or now-was.called>Load.IDLE then
            asked[path]={at=now,called=now}
            o.ask(path)
            return false
        end
        was.called=now
        if now-was.at<Load.WAIT then return false end
        asked[path]=nil
        return nil
    end
end
-- load(path) on the engine. Found by core/unreal.lua's object_at: no walk of the object array.
function Load.engine(player)
    local uuid=3400000 -- LatentInfo UUIDs of their own (the closet's from 1, 1000000 and 2000000; then 3000000 Lily,
    -- 3100000 Aria, 3200000 Adam, 3300000 the residents).
    return Load.new({loaded=Load.loaded,clock=os.clock,
        find=function(path) return (U.object_at(path,assert(U.controller(),'no controller'))) end,
        ask=function(path)
            uuid=uuid+1
            Load.ask(path,assert(player.her(),'no EVE in the world'),uuid)
        end})
end
return Load
