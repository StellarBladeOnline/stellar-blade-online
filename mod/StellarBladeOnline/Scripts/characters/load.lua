-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters' copy of online/tour/load.lua's ask and loaded, its own from then on (closet/equip/studio.lua says what
-- was read of the engine's route). characters/load.lua: a character's files loaded off the game thread. Measured in
-- game on 21 December 2026 (153 changes between Raven's outfits, loaded in the frame of the change): median 129 ms, at
-- most 284 ms. About 50 ms went to the body and 65 ms to each skin material not in memory, 14 ms to the rest.
local U=require('core.unreal')
-- WAIT: s until a file asked for is left to the load on the game thread, which also tells a file that is not on this
-- PC. IDLE: s without a call after which a file is asked for again (EVE left the map before it was in).
local Load={WAIT=3,IDLE=2}
-- The object at path while it is in memory, never a load: core/unreal.lua's object_at (a name-hash find) once it can
-- tell, else UE4SS's StaticFindObject. That one walks every object: 25 to 35 ms in game for a path not in memory.
function Load.find(path)
    local ok,x,told=pcall(function() return U.object_at(path,U.controller()) end)
    if ok and told then return x end
    return U.valid(StaticFindObject(path))
end
-- Whether obj is loaded through. A find may give one that still loads. true when UE4SS has no flag tables to tell.
function Load.loaded(obj)
    local i,f=rawget(_G,'EInternalObjectFlags'),rawget(_G,'EObjectFlags')
    if not (i and f and i.AsyncLoading and f.RF_NeedLoad) then return true end
    return not obj:HasAnyInternalFlags(i.AsyncLoading) and not obj:HasAnyFlags(f.RF_NeedLoad)
end
-- One async load of path, EVE as world context and callback target. A class (..._C) is asked for by its Blueprint.
-- Raises when UE4SS cannot make the call.
function Load.ask(path,eve,uuid)
    local k=U.find('/Script/Engine.Default__KismetSystemLibrary')
    local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path:match('^(.+)_C$') or path))
    k:LoadAsset(eve,soft,{},{Linkage=-1,UUID=uuid,ExecutionFunction=FName('None'),CallbackTarget=eve})
end
-- o: ask(path), clock() in seconds, log(line). Gives ready(paths): false while one of them loads, each asked for once.
-- true once all are loaded through, when an ask raises, or when the rest are not in after WAIT s: the caller's own
-- load on the game thread takes what is missing.
function Load.new(o)
    local asked={} -- path -> {at=<clock of its ask>, called=<clock of the last call that named it>}
    return function(paths)
        local now,wait,late=o.clock(),false,{}
        for _,path in ipairs(paths) do
            local x,a=Load.find(path),asked[path]
            if x and Load.loaded(x) then asked[path]=nil
            else
                if not a or now-a.called>Load.IDLE then
                    if not pcall(o.ask,path) then return true end
                    a={at=now}
                    asked[path]=a
                end
                a.called=now
                if now-a.at<Load.WAIT then wait=true else late[#late+1]=path:match('[^./]+$') end
            end
        end
        if wait then return false end
        for _,path in ipairs(paths) do asked[path]=nil end
        if late[1] then
            o.log('not in after '..Load.WAIT..' s, loaded on the game thread: '..table.concat(late,', '))
        end
        return true
    end
end
return Load
