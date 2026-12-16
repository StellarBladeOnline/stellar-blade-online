-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look: SBO's title music on SB's title screen. No game file is replaced. SBO's title movie is the native
-- part's (online/entry/movie.h): SB plays it with UE's Bink movie streamer, which no Lua look finds.
-- - Music: SB's music classes are muted (a SoundMix, game.mute) and SBO's looping wave (Look.WAVE, the zSBO_Title_P
--   pak, o.pak) plays at the volume of the game's Music and Master sliders. Away from the title it fades out over
--   FADE s and the mute is lifted. A missing pak leaves SB's music.
-- Engine lookups are few (tests/lua/main/idle_test.lua counts them): a missing pak costs none; the wave is looked for
-- at most every RETRY ticks until found, and the engine caches what it found.
-- online/entry/look/engine.lua makes the game calls; the online entry's tick (online/entry/wiring.lua) ticks it each
-- 250 ms. Every log line starts with "look:".
local Look={}
Look.WAVE='/Game/Sound/SBO/Title/Music/Title_loop.Title_loop'
Look.FADE=1.5 -- s: the music's fade in and out.
Look.SCAN=8 -- ticks between two volume reads (2 s).
Look.RETRY=40 -- ticks between two looks for the wave while it is not found (10 s).

-- o: game (engine.lua or a fake), log(line), title() (the title screen shown), pak (the music pak's .utoc path, or
-- nil), exists(path).
function Look.new(o)
    local g,log=o.game,o.log or function() end
    local self={}
    local music=nil -- our audio component.
    local wave=nil
    local muted,ticks,wave_at,said=false,0,nil,{}
    local function once(key,line) if not said[key] then said[key]=true log(line) end end
    local pak=o.pak and o.exists(o.pak)
    if not pak then once('pak','look: no zSBO_Title_P at '..tostring(o.pak)..': SB\'s music stays') end
    local function call(what,fn,...)
        local ok,r=pcall(fn,...)
        if not ok then once(what,'look: '..what..' failed: '..tostring(r)) return nil end
        return r
    end
    local function play()
        if music and call('alive',g.alive,music) then return end
        if not (wave and call('alive',g.alive,wave)) then
            if wave_at and ticks<wave_at then return end
            wave=call('asset',g.asset,Look.WAVE)
            if not wave then
                wave_at=ticks+Look.RETRY
                return once('wave','look: '..Look.WAVE..' not found: SB\'s music stays')
            end
        end
        if not muted then muted=call('mute',g.mute,true)==true end
        music=call('play',g.play,wave,call('volume',g.volume) or 1,Look.FADE)
        if music then log('look: music on') end
    end
    local function quiet(fade)
        if music then call('fade',g.fade,music,fade) music=nil log('look: music off') end
        if muted then call('mute',g.mute,false) muted=false end
    end
    function self.tick()
        if not o.title() then
            ticks,wave_at=0,nil
            return quiet(Look.FADE)
        end
        ticks=ticks+1
        if pak then play() end
        if music and ticks%Look.SCAN==0 then call('volume',g.set_volume,music,call('volume',g.volume) or 1) end
    end
    -- sbo off or the module off: our music stops.
    function self.stop()
        quiet(0)
        ticks,wave_at=0,nil
    end
    return self
end
return Look
