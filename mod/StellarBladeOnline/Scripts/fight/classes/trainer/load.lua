-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/tour/load.lua.
-- fight/classes/trainer/load.lua: the parts of Lieutenant Aria's body loaded off the game thread. A synchronous load of
-- Lily's meshes stalled the game 160 to 250 ms a part (game log of 13 December 2026). ask and loaded are online.tour's
-- copy of closet/equip/studio.lua's load_async and done_loading, which say what was read of the engine's route.
local U=require('core.unreal')
-- WAIT: s until a part asked for counts as not on this PC. Its load may wait behind a map's. IDLE: s without a call
-- after which the part is asked for again (EVE left the map before it was in).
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
-- o: find(path) the object in memory or nil, ask(path), loaded(obj), clock() in seconds. Gives load(part): the part's
-- object, false while it loads, nil when it is not on this PC. A mesh with no Skeleton counts as missing:
-- SetSkeletalMesh reads it unchecked.
function Load.new(o)
    local asked={}
    return function(part)
        local a=o.find(part.path)
        if a and o.loaded(a) then
            asked[part.path]=nil
            if not part.class and not part.asset and not U.valid(a.Skeleton) then return nil end
            return a
        end
        local now=o.clock()
        local was=asked[part.path]
        if not was or now-was.called>Load.IDLE then
            asked[part.path]={at=now,called=now}
            o.ask(part.class and part.path:sub(1,-3) or part.path)
            return false
        end
        was.called=now
        if now-was.at<Load.WAIT then return false end
        asked[part.path]=nil
        return nil
    end
end
return Load
