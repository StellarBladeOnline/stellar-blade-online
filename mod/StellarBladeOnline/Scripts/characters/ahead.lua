-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters' copy of closet/equip/studio.lua's load_async and done_loading: assets asked through the engine's async
-- load before characters/stage.lua puts them on the menu stage or characters/wear.lua puts them on the pawn, so no
-- frame waits for a load. On the pawn (153 changes between Raven's outfits, loaded in the frame of the change, measured
-- in game on 2026-12-21) that wait was 129 ms at the median and 284 ms at most.
-- Measured in game (2026-12-21): LoadAsset, then the registry's GetAsset, held a frame for about 80 ms an asset of
-- SBO's own pak. The closet's async loads of meshes of the same pak took 11 to 50 ms with SB's menu open. They held no
-- frame.
-- UKismetSystemLibrary::LoadAsset (exec 0x14482ba40) makes an action whose base constructor 0x1442bfcb0 calls
-- RequestAsyncLoad 0x1445c5440: the load starts inside the call. StreamInternal 0x1445c4fc0 asks the package loader
-- 0x1429c3970 by the package's name, so an asset the cooked registry does not list loads too. The exec adds an action at
-- each call (0x1442c57f0) and looks for no earlier one of the same UUID. Build 26123051.
local U=require('core.unreal')
local Ahead={}
-- s an asset not in memory is waited for. Past it the asset is late: the caller goes on without it and never loads it
-- on the game thread (the closet's rule for Dress.LATE, whose paths these may be).
-- shortcut: an asset a slow disk brings in later shows at the next preview only, wait longer while the package is in
-- memory (Studio.SLOW_WAIT) if a log shows one
Ahead.WAIT=1
-- s without a poll after which an ask past its wait is dropped: its look went. The next need asks and waits anew. A
-- late asset is asked again by a need that many s after its ask, with no wait.
Ahead.DROP=1
Ahead.UUID=3400000 -- LatentInfo UUIDs of their own (the closet's start at 0, 1000000 and 2000000; Lily's 3000000; Aria's
-- 3100000; Adam's 3200000; characters/wear.lua's 3300000).
local KISMET='/Script/Engine.Default__KismetSystemLibrary'
-- A class (..._C) is asked for by its Blueprint.
local function load_async(path,actor,uuid)
    local k=U.find(KISMET)
    local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path:match('^(.+)_C$') or path))
    k:LoadAsset(actor,soft,{},{Linkage=-1,UUID=uuid,ExecutionFunction=FName('None'),CallbackTarget=actor})
end
-- Whether x is loaded through: a find can give an object the loader still works on. true when UE4SS has no flag table.
local function done(x)
    local i,f=rawget(_G,'EInternalObjectFlags'),rawget(_G,'EObjectFlags')
    if not (i and f and i.AsyncLoading and f.RF_NeedLoad) then return true end
    return not x:HasAnyInternalFlags(i.AsyncLoading) and not x:HasAnyFlags(f.RF_NeedLoad)
end
Ahead.done=done
-- o: log, actor() the world context and callback target of a load (nil: none now), clock. wait (optional, the pawn's:
-- characters/wear.lua): the s waited in place of WAIT by a caller that loads what is late itself, since only that load
-- tells a file that is not on this PC. An object that still loads is late then too. A late asset is waited for anew by a
-- need that comes DROP s after the last poll. uuid (optional): in place of UUID.
function Ahead.new(o)
    local clock=o.clock or os.clock
    local asked={} -- By path: {at=, seen= (the clocks of the ask and the last poll), late=}.
    local uuid,off=o.uuid or Ahead.UUID,false
    -- The object at path, and whether that can be told.
    local function find(path)
        local ok,x,told=pcall(function() return U.object_at(path,U.controller()) end)
        return ok and U.valid(x) or nil,ok and told==true
    end
    -- path asked now. False when no load can be asked.
    local function ask(path)
        local actor=U.valid(o.actor())
        if not actor then return false end
        uuid=uuid+1
        local went,why=pcall(load_async,path,actor,uuid)
        if not went then
            off=true
            o.log((o.wait and '' or 'stage: ')..'no async load ('..U.why(why)..'): assets load in their frame')
        end
        return went
    end
    local function ready(path)
        if off or path==nil or path=='' then return true end
        local x,told=find(path)
        if not told then return true end -- No way to see it come in: loaded in its frame, as before.
        if x then
            local read,in_now=pcall(done,x)
            in_now=not read or in_now
            if in_now or not o.wait then asked[path]=nil; return in_now end
        end
        local a,now=asked[path],clock()
        if a and a.late and not o.wait then
            if now-a.at>Ahead.DROP and ask(path) then a.at=now end
            return true
        end
        if a and now-a.at<(o.wait or Ahead.WAIT) then a.seen=now; return false end
        if a and now-a.seen<=Ahead.DROP then a.late,a.seen=true,now; return true end
        if not ask(path) then return true end
        asked[path]={at=now,seen=now}
        return false
    end
    local self={}
    -- Whether path is late: not in after its wait, nor since.
    function self.late(path)
        if not (asked[path] and asked[path].late) then return false end
        if find(path) then asked[path]=nil end
        return asked[path]~=nil
    end
    -- True once each of paths is loaded through or no longer waited for. Each other one is asked at the first call.
    function self.ready(paths)
        local all=true
        for _,p in ipairs(paths) do if not ready(p) then all=false end end
        return all
    end
    return self
end
return Ahead
