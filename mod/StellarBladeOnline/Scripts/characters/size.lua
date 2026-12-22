-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character's real size: while a roster row with resize=true is worn, characters holds a claim on
-- core/skeleton_size.lua. That file sets TranslationRetargetingMode AnimationScaled (2) on the body bones of EVE's
-- skeleton. The bytes, the slots, the refusals and the kept old bytes are its own. apply claims, restore releases.
-- Another module's claim keeps the bytes on after restore.
local Skel=require('core.skeleton_size')
local Size={}
local WHO='characters'
local function mine()
    for _,who in ipairs(Skel.claims()) do if who==WHO then return true end end
    return false
end

function Size.new()
    local self={}
    local swept=false -- The first restore of this object with no claim has looked for bytes left at 2.
    -- Sets AnimationScaled on the body bones of sk. Returns ok, line.
    function self.apply(sk)
        local ok,line=Skel.claim(WHO,{Skeleton=sk})
        if ok then swept=true end
        return ok,line
    end
    -- Drops the claim; the last claim puts the kept bytes back. Returns ok, line.
    function self.restore()
        if not mine() and swept then return true,'real size was not on' end
        swept=true
        return Skel.release(WHO)
    end
    -- The skeleton the size is on while characters holds a claim, or nil.
    function self.on() return mine() and Skel.on() or nil end
    return self
end
-- Plan C's claim in SB's dress (her D9: size as today, only while a character body is worn): at each slot 0 event of
-- the face hook (characters/face.lua) the body SB put on decides. A Lily cut (o.cut(path) gives its roster id), Lily's
-- own body (a roster row of='lily') or the body of a roster row with resize=true takes the claim on that body's
-- skeleton (a new skeleton object at a new address takes it again, as apply does); any other body releases it. Tachy
-- mode fires no slot 0 event, so the claim stays. Each event logs the claim state. No tick takes it.
-- o: size (Size.new()'s object), log(line), cut(path) (the roster id of a Lily cut, or nil).
function Size.dress(o)
    local self={}
    local Roster=require('characters.roster')
    local function owner(path)
        local id=o.cut and o.cut(path)
        if id then return id,'cut' end
        for _,r in ipairs(Roster.list) do
            local row=Roster.get(r)
            if row.body==path and (row.of=='lily' or row.resize) then return r,'body' end
        end
    end
    -- slot: the event's slot; path: the body's mesh path; skeleton: that mesh's skeleton (nil when unread).
    function self.event(slot,path,skeleton)
        if slot~=0 then return end
        local id,kind=owner(path)
        local ok,line
        if id and skeleton then ok,line=o.size.apply(skeleton)
        else ok,line=o.size.restore() end
        o.log(string.format('size at slot 0 %s: %s %s (%s)',tostring(path),id and 'claim for '..id..' '..kind
            or 'release',ok and 'ok' or 'refused',tostring(line)))
        return ok,line
    end
    return self
end
-- SKELETON, BONES and the byte constants are core/skeleton_size.lua's: reads and writes go there.
return setmetatable(Size,{__index=Skel,__newindex=Skel})
