-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/city.lua: the blocks of the city stay loaded while the arrival's movie needs them. SB loads some
-- blocks only while the camera is near and drops them 10 s later. A cut to such a block stalled the picture for up to
-- 525 ms in the game on 23 December 2026. movie.lua shows the camera each view under its first black. With the drop
-- held no frame of the movie took longer than 73 ms.
-- MinTimeBetweenVolumeUnloadRequests is ULevelStreaming's float at +0xE0 (record 0x1465bdfb8, build 26123051): the
-- seconds between two drops of a level.
local City={KEEP=1e6}
-- o: player (core/player.lua), unreal (core/unreal.lua).
function City.new(o)
    local held={} -- {level=, was= its seconds}.
    -- on: no block that is loaded goes. off: each has the seconds it had.
    -- shortcut: a Lua reload in the movie forgets them, so the blocks stay until the next map. Store them if that costs.
    return function(on)
        local list=held
        held={}
        for _,h in ipairs(list) do
            local level=o.unreal.valid(h.level)
            if level then level.MinTimeBetweenVolumeUnloadRequests=h.was end
        end
        local eve=on and o.player.her()
        if not eve then return end
        o.unreal.each(eve:GetWorld().StreamingLevels,function(_,level)
            level=o.unreal.valid(level)
            if not level or #level.EditorStreamingVolumes==0 then return end
            local was=level.MinTimeBetweenVolumeUnloadRequests
            if was==City.KEEP then return end
            held[#held+1]={level=level,was=was}
            level.MinTimeBetweenVolumeUnloadRequests=City.KEEP
        end)
    end
end
return City
