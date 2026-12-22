-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look: SBO's title movie and music on SB's title screen. No game file is replaced.
-- - Movie: SB's title widget opens Movies/EVE_Title.bk2 or Movies/EVE_Title_Fusion.bk2 (by the ending seen) in its
--   player once it has loaded, and again when its menu changes. Each tick that finds one of them playing opens
--   Look.MOVIE there instead. A missing file (o.movie) or one that does not open leaves SB's. While ours plays, SB's
--   picture is fitted to the screen once SB's menu is there, then every SCAN ticks (the window may change).
-- - Music: SB's music classes are muted (a SoundMix, game.mute) and SBO's looping wave (Look.WAVE, the zSBO_Title_P
--   pak, o.pak) plays at the volume of the game's Music and Master sliders. Away from the title it fades out over
--   FADE s and the mute is lifted. A missing pak leaves SB's music.
-- Engine lookups are few (tests/lua/main/idle_test.lua counts them): a missing pak costs none; the wave is looked for
-- at most every RETRY ticks until found, and the engine caches what it found.
-- online/entry/look/engine.lua makes the game calls; the online entry's tick (online/entry/wiring.lua) ticks it each
-- 250 ms. Every log line starts with "look:".
local Look={}
Look.WAVE='/Game/Sound/SBO/Title/Music/Title_loop.Title_loop'
Look.MOVIE='Movies/SBO_Title.bk2' -- under SB/Content, as SB names its own.
Look.FADE=1.5 -- s: the music's fade in and out.
Look.SCAN=8 -- ticks between two volume reads (2 s).
Look.RETRY=40 -- ticks between two looks for the wave while it is not found (10 s).

-- o: game (engine.lua or a fake), log(line), title() (the title screen shown), menu() (SB's live title menu, nil until
-- the entry has it: entry.lua's), pak (the music pak's .utoc path, or nil), movie (the movie file's path, or nil),
-- exists(path).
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
    local movie=o.movie and o.exists(o.movie)
    if not movie then once('movie','look: no SBO_Title.bk2 at '..tostring(o.movie)..': SB\'s title movie stays') end
    local fitted=nil -- The menu whose picture is fitted.
    local function show()
        local url=call('movie_url',g.movie_url)
        if url==Look.MOVIE then
            local menu=o.menu()
            if menu and (menu~=fitted or ticks%Look.SCAN==0) then
                fitted=menu
                call('movie_fit',g.movie_fit,menu,true)
            end
            return
        end
        if type(url)~='string' or not url:find('^Movies/EVE_Title') then return end
        if call('movie_open',g.movie_open,Look.MOVIE) then
            return log('look: movie '..url..' -> '..Look.MOVIE)
        end
        movie=false
        log('look: SBO_Title.bk2 did not open: SB\'s title movie stays')
        call('movie_open',g.movie_open,url)
    end
    local function play()
        if music and call('alive',g.alive,music) then return end
        if not (wave and call('alive',g.alive,wave,Look.WAVE)) then -- The map took it between two visits.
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
        if muted then muted=call('mute',g.mute,false)~=true end -- Asked again at the next tick with no controller yet.
    end
    function self.tick()
        if not o.title() then
            ticks,wave_at=0,nil
            return quiet(Look.FADE)
        end
        ticks=ticks+1
        if movie then show() end
        if pak then play() end
        if music and ticks%Look.SCAN==0 then call('volume',g.set_volume,music,call('volume',g.volume) or 1) end
    end
    -- sbo off or the module off: our music stops, SB's movie plays again.
    function self.stop()
        quiet(0)
        local menu=movie and o.title() and call('movie_url',g.movie_url)==Look.MOVIE and o.menu()
        if menu then
            call('movie_fit',g.movie_fit,menu,false)
            call('movie_stock',g.movie_stock,menu)
        end
        fitted=nil
        ticks,wave_at=0,nil
    end
    return self
end
return Look
