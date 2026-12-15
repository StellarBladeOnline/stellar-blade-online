-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look: SBO's title movie and title music on SB's title screen. No game file is replaced.
-- - Movie: each of SB's Bink players whose URL names EVE_Title (EVE_Title.bk2, EVE_Title_Fusion.bk2) opens SBO's
--   movie (o.movie, SB/Content/Movies/SBO_Title.bk2, an absolute path) instead, looping. Its own URL is kept and given
--   back at stop. A missing movie file leaves SB's movie.
-- - Music: SB's music classes are muted (a SoundMix, game.mute) and SBO's looping wave (Look.WAVE, the zSBO_Title_P
--   pak, o.pak) plays at the volume of the game's Music and Master sliders. Away from the title it fades out over
--   FADE s and the mute is lifted. A missing pak leaves SB's music.
-- Engine lookups are few (tests/lua/main/idle_test.lua counts them): a missing file costs none; the Bink players are
-- looked for at most LOOKS times a title visit until one shows ours (FindAllOf walks every object), the wave at
-- most every RETRY ticks until found, and the engine caches what it found.
-- online/entry/look/engine.lua makes the game calls; the online entry's tick (online/entry/wiring.lua) ticks it each
-- 250 ms. Every log line starts with "look:".
local Look={}
Look.WAVE='/Game/Sound/SBO/Title/Music/Title_loop.Title_loop'
Look.FADE=1.5 -- s: the music's fade in and out.
Look.SCAN=8 -- ticks between two volume reads (2 s).
Look.LOOKS={1,9,33} -- the title visit's ticks that look for SB's Bink players until one is ours (0, 2 and 8 s).
Look.RETRY=40 -- ticks between two looks for the wave while it is not found (10 s).
-- Whether a Bink player's URL is one of SB's title movies.
function Look.stock(url) return type(url)=='string' and url:find('EVE_Title',1,true)~=nil end

-- o: game (engine.lua or a fake), log(line), title() (the title screen shown), movie (the movie's absolute path, or
-- nil), pak (the music pak's .utoc path, or nil), exists(path).
function Look.new(o)
    local g,log=o.game,o.log or function() end
    local self={}
    local kept={} -- {player, url}: SB's players we opened ours on, with their own URL.
    local music=nil -- our audio component.
    local wave=nil
    local muted,ticks,wave_at,found,said=false,0,nil,false,{}
    local function once(key,line) if not said[key] then said[key]=true log(line) end end
    local movie=o.movie and o.exists(o.movie) and o.movie or nil
    if not movie then once('movie','look: no SBO title movie at '..tostring(o.movie)..': SB\'s movie stays') end
    local pak=o.pak and o.exists(o.pak)
    if not pak then once('pak','look: no zSBO_Title_P at '..tostring(o.pak)..': SB\'s music stays') end
    local function call(what,fn,...)
        local ok,r=pcall(fn,...)
        if not ok then once(what,'look: '..what..' failed: '..tostring(r)) return nil end
        return r
    end
    local function swap()
        local seen={}
        for _,p in ipairs(call('players',g.players) or {}) do
            local url=call('url',g.url,p)
            seen[#seen+1]=tostring(url)
            if url==movie then found=true
            elseif Look.stock(url) and call('open',g.open,p,movie)~=nil then
                found=true
                kept[#kept+1]={player=p,url=url}
                log('look: movie '..url..' -> SBO_Title.bk2')
            end
        end
        -- Each look that finds none of SB's title players says what it found (LOOKS lines a visit at most).
        if not found then
            log(('look: look at tick %d: %d Bink players, none plays EVE_Title%s'):format(ticks,#seen,
                #seen>0 and ' ('..table.concat(seen,', ')..')' or ''))
            -- shortcut: a one-shot probe of SB's other movie objects on the visit's last look, to learn what plays
            -- the title (2026-12-15 test: no line, so no BinkMediaPlayer with EVE_Title); drop it once known.
            if g.probe and ticks==Look.LOOKS[#Look.LOOKS] then
                log('look: probe: '..tostring(call('probe',g.probe)))
            end
        end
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
            ticks,wave_at,found=0,nil,false
            return quiet(Look.FADE)
        end
        ticks=ticks+1
        if movie and not found then
            for _,t in ipairs(Look.LOOKS) do if ticks==t then swap() end end
        end
        if pak then play() end
        if music and ticks%Look.SCAN==0 then call('volume',g.set_volume,music,call('volume',g.volume) or 1) end
    end
    -- sbo off or the module off: our music stops, SB's players get their own URL back.
    function self.stop()
        quiet(0)
        for _,k in ipairs(kept) do
            if call('alive',g.alive,k.player) then call('open',g.open,k.player,k.url) end
        end
        kept={}
        ticks,wave_at,found=0,nil,false
    end
    return self
end
return Look
