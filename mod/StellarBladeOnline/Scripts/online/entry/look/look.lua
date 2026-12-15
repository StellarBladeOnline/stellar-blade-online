-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look: SBO's title movie and title music on SB's title screen. No game file is replaced.
-- - Movie: each of SB's Bink players whose URL names EVE_Title (EVE_Title.bk2, EVE_Title_Fusion.bk2) opens SBO's
--   movie (o.movie, SB/Content/Movies/SBO_Title.bk2, an absolute path) instead, looping. Its own URL is kept and given
--   back at stop. A missing movie file leaves SB's movie.
-- - Music: SB's music classes are muted (a SoundMix, game.mute) and SBO's looping wave (Look.WAVE, the zSBO_Title_P
--   pak) plays at the volume of the game's Music and Master sliders. Away from the title it fades out over FADE s
--   and the mute is lifted. A missing pak leaves SB's music.
-- online/entry/look/engine.lua makes the game calls; the online entry's tick (online/entry/wiring.lua) ticks it each
-- 250 ms. Every log line starts with "look:".
local Look={}
Look.WAVE='/Game/Sound/SBO/Title/Music/Title_loop.Title_loop'
Look.FADE=1.5 -- s: the music's fade in and out.
Look.SCAN=8 -- ticks between two looks for SB's Bink players once ours plays (2 s).
-- Whether a Bink player's URL is one of SB's title movies.
function Look.stock(url) return type(url)=='string' and url:find('EVE_Title',1,true)~=nil end

-- o: game (engine.lua or a fake), log(line), title() (the title screen shown), movie (the movie's absolute path, or
-- nil), exists(path).
function Look.new(o)
    local g,log=o.game,o.log or function() end
    local self={}
    local kept={} -- {player, url}: SB's players we opened ours on, with their own URL.
    local music=nil -- our audio component.
    local muted,ticks,said=false,0,{}
    local movie=o.movie and o.exists(o.movie) and o.movie or nil
    local function once(key,line) if not said[key] then said[key]=true log(line) end end
    if not movie then once('movie','look: no SBO title movie at '..tostring(o.movie)..': SB\'s movie stays') end
    local function call(what,fn,...)
        local ok,r=pcall(fn,...)
        if not ok then once(what,'look: '..what..' failed: '..tostring(r)) return nil end
        return r
    end
    local function swap()
        for _,p in ipairs(call('players',g.players) or {}) do
            local url=call('url',g.url,p)
            if url~=movie and Look.stock(url) then
                if call('open',g.open,p,movie)~=nil then
                    kept[#kept+1]={player=p,url=url}
                    log('look: movie '..url..' -> SBO_Title.bk2')
                end
            end
        end
    end
    local function play()
        if music and call('alive',g.alive,music) then return end
        local wave=call('asset',g.asset,Look.WAVE)
        if not wave then return once('wave','look: no '..Look.WAVE..' (zSBO_Title_P missing): SB\'s music stays') end
        if not muted then muted=call('mute',g.mute,true)==true end
        music=call('play',g.play,wave,call('volume',g.volume) or 1,Look.FADE)
        if music then log('look: music on') end
    end
    local function quiet(fade)
        if music then call('fade',g.fade,music,fade) music=nil log('look: music off') end
        if muted then call('mute',g.mute,false) muted=false end
    end
    function self.tick()
        if not o.title() then ticks=0 return quiet(Look.FADE) end
        ticks=ticks+1
        if movie and (#kept==0 or ticks%Look.SCAN==0) then swap() end
        play()
        if music and ticks%Look.SCAN==0 then call('volume',g.set_volume,music,call('volume',g.volume) or 1) end
    end
    -- sbo off or the module off: our music stops, SB's players get their own URL back.
    function self.stop()
        quiet(0)
        for _,k in ipairs(kept) do
            if call('alive',g.alive,k.player) then call('open',g.open,k.player,k.url) end
        end
        kept={}
        ticks=0
    end
    return self
end
return Look
