-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look (online/entry/look/look.lua) over a fake engine: nothing away from the title; at the title SB's
-- music is muted and ours plays; a dead music component plays again; the volume follows every SCAN ticks; leaving the
-- title fades ours and lifts the mute; stop does the same at once. A missing pak or wave leaves SB's music with one
-- log line. A raising engine call costs one log line and never raises out. The lookups stay few: no pak, no wave
-- look; the wave every RETRY ticks until found. SB's title movie is opened as ours whenever SB's player holds it, in
-- each visit however late the player loads; stop gives SB's back; a movie that will not open leaves SB's. Ours has no
-- spare edge, so SB's picture is fitted to the screen while it plays (engine.lua's fit) and set back with SB's movie.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Look=require('online.entry.look.look')

local PAK='C:\\SB\\Content\\Paks\\~mods\\zSBO_Title_P.utoc'
local MOVIE='C:\\SB\\Content\\Movies\\SBO_Title.bk2'
local function setup(o)
    o=o or {}
    local env={title=false,lines={},muted=false,plays=0,fades=0,vol=0.6,wave=o.wave~=false,raise=nil,assets=0}
    local g={}
    function g.alive(x,path) return x.alive==true and (path==nil or x.path==path) end
    function g.asset(path)
        env.assets=env.assets+1
        if env.raise=='asset' then error('boom') end
        return env.wave and {path=path,alive=true} or nil
    end
    function g.mute(on)
        if env.raise=='mute' then error('no player controller') end
        env.muted=on
        return true
    end
    function g.play(wave,vol) env.plays=env.plays+1 env.music={alive=true,vol=vol,wave=wave} return env.music end
    function g.fade(c) env.fades=env.fades+1 c.alive=false end
    function g.set_volume(c,v) c.vol=v end
    function g.volume() return env.vol end
    env.opens={}
    function g.movie_url() if env.raise=='movie' then error('boom') end return env.url end
    function g.movie_open(url)
        env.opens[#env.opens+1]=url
        if url==Look.MOVIE and env.broken then env.url='' return false end
        env.url=url
        return true
    end
    env.fits,env.stock=0,0
    function g.movie_fit(menu,on)
        assert(menu==env.menu)
        if env.raise=='fit' then error('boom') end
        env.fits,env.fit=env.fits+1,on
    end
    function g.movie_stock(menu) assert(menu==env.menu) env.stock=env.stock+1 env.url='Movies/EVE_Title_Fusion.bk2' end
    local look=Look.new({game=g,log=function(l) env.lines[#env.lines+1]=l end,title=function() return env.title end,
        menu=function() return env.menu end,pak=PAK,movie=MOVIE,
        exists=function(path) return o.pak~=false and path==PAK or o.movie~=false and path==MOVIE end})
    return look,env
end
local function has(env,pattern)
    for _,l in ipairs(env.lines) do if l:find(pattern,1,true) then return true end end
    return false
end

-- Away from the title: nothing.
local look,env=setup()
look.tick()
assert(env.plays==0 and not env.muted and env.assets==0)
-- At the title: music muted and ours plays.
env.title=true
look.tick()
assert(env.muted and env.plays==1 and env.music.vol==0.6 and env.music.wave.path==Look.WAVE)
-- Next tick: no second play, no second look for the wave.
look.tick()
assert(env.plays==1 and env.assets==1)
-- A dead component plays again.
env.music.alive=false
look.tick()
assert(env.plays==2)
-- The volume follows every SCAN ticks.
env.vol=0.3
for _=1,Look.SCAN do look.tick() end
assert(env.music.vol==0.3,env.music.vol)
-- Leaving the title: ours fades, the mute is lifted.
env.title=false
look.tick()
assert(env.fades==1 and not env.muted)
-- Back at the title, then stop: ours stops, the mute is lifted.
env.title=true
look.tick()
assert(env.muted and env.plays==3)
look.stop()
assert(not env.muted and env.fades==2)
-- The wave went with the map between two visits and another object sits there: found again, never played.
look,env=setup()
env.title=true
look.tick()
env.music.wave.path='/Game/Map/WB_Other.WB_Other'
env.title=false look.tick()
env.title=true look.tick()
assert(env.assets==2 and env.music.wave.path==Look.WAVE,env.music.wave.path)
-- The mute that could not be lifted (no player controller while the map loads) is lifted at a later tick.
env.title,env.raise=false,'mute'
look.tick()
assert(env.muted)
env.raise=nil
look.tick()
assert(not env.muted,'SB\'s music stays muted')
-- No pak: SB's music stays, the wave is never looked for.
look,env=setup({pak=false})
env.title=true
for _=1,100 do look.tick() end
assert(env.assets==0 and env.plays==0 and not env.muted and has(env,'no zSBO_Title_P'))
-- The wave not found: SB's music stays unmuted, one log line, a look every RETRY ticks.
look,env=setup({wave=false})
env.title=true
for _=1,Look.RETRY*2 do look.tick() end
assert(env.plays==0 and not env.muted and env.assets==2,env.assets)
local n=0
for _,l in ipairs(env.lines) do if l:find('not found',1,true) then n=n+1 end end
assert(n==1,n)
-- A raising call: one log line, no raise out, the next look after RETRY ticks.
look,env=setup()
env.title=true env.raise='asset'
for _=1,10 do look.tick() end
assert(has(env,'look: asset failed') and env.plays==0 and env.assets==1)
-- The movie: SB's player loads long after the title shows (the 2026-12-15 probe looked too early), then SB's movie is
-- opened as ours once.
look,env=setup()
env.title=true
for _=1,200 do look.tick() end
assert(#env.opens==0)
env.url='Movies/EVE_Title.bk2'
look.tick() look.tick()
assert(#env.opens==1 and env.url==Look.MOVIE and has(env,'look: movie Movies/EVE_Title.bk2 -> Movies/SBO_Title.bk2'))
-- SB opens its own again (WB_Lobby's RefreshTitleMovie, the other ending's movie): ours again.
env.url='Movies/EVE_Title_Fusion.bk2'
look.tick()
assert(#env.opens==2 and env.url==Look.MOVIE)
-- The picture is fitted as soon as the title's menu is there, then again every SCAN ticks (the window may change).
assert(env.fits==0)
env.menu={}
look.tick()
assert(env.fits==1 and env.fit==true)
for _=1,Look.SCAN do look.tick() end
assert(env.fits==2)
-- SB builds its menu anew (the next title visit): fitted at once.
env.menu={}
look.tick()
assert(env.fits==3)
-- stop: SB opens its own (it knows which of the two), its picture as SB has it.
look.stop()
assert(env.stock==1 and env.fit==false and #env.opens==2)
-- After a Lua reload ours plays already: fitted, and stop gives SB's back all the same.
local menu=env.menu
look,env=setup()
env.title,env.menu,env.url=true,menu,Look.MOVIE
look.tick()
assert(#env.opens==0 and env.fits==1)
look.stop()
assert(env.stock==1 and env.fit==false)
-- Away from the title or closed by SB: nothing is opened or fitted.
env.title,env.fits=false,0
look.tick() look.stop()
env.title,env.url=true,''
look.tick()
assert(#env.opens==0 and env.stock==1 and env.fits==0)
-- A fit that fails is said once; the movie plays on.
look,env=setup()
env.title,env.menu,env.url,env.raise=true,{},'Movies/EVE_Title.bk2','fit'
for _=1,20 do look.tick() end
assert(env.url==Look.MOVIE and has(env,'look: movie_fit failed'))
-- Another movie in SB's player is left alone.
look,env=setup()
env.title,env.menu,env.url=true,{},'Movies/Other.bk2'
look.tick()
assert(#env.opens==0 and env.fits==0)
-- Ours does not open: SB's is opened again, one log line, no second try.
look,env=setup()
env.title,env.url,env.broken=true,'Movies/EVE_Title.bk2',true
look.tick() look.tick()
assert(#env.opens==2 and env.url=='Movies/EVE_Title.bk2' and has(env,'look: SBO_Title.bk2 did not open'))
-- No movie file: SB's player is never read.
look,env=setup({movie=false})
env.title,env.url,env.raise=true,'Movies/EVE_Title.bk2','movie'
look.tick()
assert(#env.opens==0 and not has(env,'movie_url failed') and has(env,'look: no SBO_Title.bk2'))
print('look_test ok')
