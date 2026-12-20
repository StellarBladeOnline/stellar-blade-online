-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo adam probe: logs SB's own Adam actors on this map for the research of his body at his talk spot (Schizo,
-- 2026-12-20: Adam has no body at the Tetrapod). The closet saw one in the Online map: CH_NPC_Adam_01_Blueprint_C in
-- E04's PersistentLevel, body CharacterMesh0 (UE4SS.log, 2026-12-20). For each actor of that class it logs its full
-- name, place, distance to EVE and to his talk spot, bHidden, and each SkeletalMeshComponent with its mesh, AnimClass,
-- AnimationMode, attach socket and whether it is visible. Reads only, each behind a pcall: nothing is written.
local Probe={CLASS='CH_NPC_Adam_01_Blueprint_C'}
-- o: find_all(name) (UE4SS's FindAllOf), each(array, f(i, v)) and text(name) (core.unreal's), her() EVE's pawn or
-- nil, spot() his talk spot's feet {X,Y,Z} or nil, log(line). Returns the number of actors logged.
function Probe.run(o)
    local function read(f) local ok,v=pcall(f); if ok then return v end return nil end
    local function name(obj) return obj and read(function() return o.text(obj:GetFullName()) end) or 'none' end
    local function at(v) return v and string.format('%.0f,%.0f,%.0f',v.X,v.Y,v.Z) or '?' end
    local function metres(a,b)
        if not (a and b) then return '?' end
        return string.format('%.1f m',math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)/100)
    end
    local her=o.her()
    local eve=her and read(function() return her:K2_GetActorLocation() end)
    local spot=o.spot()
    o.log('probe: EVE at '..at(eve)..', talk spot at '..at(spot))
    local n=0
    o.each(o.find_all(Probe.CLASS),function(_,a)
        n=n+1
        local where=read(function() return a:K2_GetActorLocation() end)
        o.log(string.format('probe: actor %d %s at %s, %s from EVE, %s from the spot, bHidden=%s',n,name(a),at(where),
            metres(where,eve),metres(where,spot),tostring(read(function() return a.bHidden end))))
        local cls=read(function() return a.Mesh and a.Mesh:GetClass() end)
        local comps=cls and read(function() return a:K2_GetComponentsByClass(cls) end)
        local listed=0
        o.each(comps,function(_,c)
            listed=listed+1
            o.log(string.format('probe:   component %s mesh=%s anim=%s mode=%s socket=%s visible=%s hiddeningame=%s',
                name(c),name(read(function() return c.SkeletalMesh end)),name(read(function() return c.AnimClass end)),
                tostring(read(function() return c.AnimationMode end)),
                tostring(read(function() return o.text(c.AttachSocketName) end)),
                tostring(read(function() return c:IsVisible() end)),
                tostring(read(function() return c.bHiddenInGame end))))
        end)
        if listed==0 then o.log('probe:   no SkeletalMeshComponent listed') end
    end)
    if n==0 then o.log('probe: no '..Probe.CLASS..' on this map') end
    return n
end
return Probe
