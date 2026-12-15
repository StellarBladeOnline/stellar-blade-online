-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look (online/entry/look/look.lua) over a fake engine: nothing away from the title; at the title SB's
-- EVE_Title players open SBO's movie once (another URL is left), SB's music is muted and ours plays; a dead music
-- component plays again; the volume follows every SCAN ticks; leaving the title fades ours and lifts the mute;
-- stop gives SB's players their own URL back. A missing movie file or wave leaves SB's movie or music with one log
-- line. A raising engine call costs one log line and never raises out. The lookups stay few: no movie file, no player
-- look; no pak, no wave look; players looked for at most LOOKS times a visit until one is ours; the wave every RETRY.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Look=require('online.entry.look.look')

local MOVIE='C:\\SB\\Content\\Movies\\SBO_Title.bk2'
local PAK='C:\\SB\\Content\\Paks\\~mods\\zSBO_Title_P.utoc'
local function setup(o)
    o=o or {}
    local env={title=false,lines={},opened={},muted=false,plays=0,fades=0,vol=0.6,wave=o.wave~=false,raise=nil,
        looks=0,assets=0}
    local title_p={url='./Movies/EVE_Title.bk2',alive=true}
    local other_p={url='./Movies/Opening.bk2',alive=true}
    env.players={title_p,other_p}
    env.title_p,env.other_p=title_p,other_p
    local g={}
    function g.players() env.looks=env.looks+1 if env.raise=='players' then error('boom') end return env.players end
    function g.url(p) return p.url end
    function g.open(p,url) p.url=url env.opened[#env.opened+1]=url return true end
    function g.alive(x) return x.alive==true end
    function g.asset(path) env.assets=env.assets+1 return env.wave and {path=path,alive=true} or nil end
    function g.mute(on) env.muted=on return true end
    function g.play(wave,vol) env.plays=env.plays+1 env.music={alive=true,vol=vol,wave=wave} return env.music end
    function g.fade(c) env.fades=env.fades+1 c.alive=false end
    function g.set_volume(c,v) c.vol=v end
    function g.volume() return env.vol end
    function g.probe() env.probes=(env.probes or 0)+1 return 'MediaPlayer X url=./Movies/TITLE_mov_L.mp4' end
    local look=Look.new({game=g,log=function(l) env.lines[#env.lines+1]=l end,title=function() return env.title end,
        movie=MOVIE,pak=PAK,exists=function(path)
            return (o.movie~=false and path==MOVIE) or (o.pak~=false and path==PAK)
        end})
    return look,env
end
local function has(env,pattern)
    for _,l in ipairs(env.lines) do if l:find(pattern,1,true) then return true end end
    return false
end

-- Away from the title: nothing.
local look,env=setup()
look.tick()
assert(#env.opened==0 and env.plays==0 and not env.muted)
-- At the title: SB's title player opens ours, the other player is left; music muted and ours plays.
env.title=true
look.tick()
assert(env.title_p.url==MOVIE and env.other_p.url=='./Movies/Opening.bk2',env.title_p.url)
assert(#env.opened==1 and env.muted and env.plays==1 and env.music.vol==0.6)
assert(env.music.wave.path==Look.WAVE)
-- Next ticks: no second open, no second play, no second look for players or the wave.
look.tick()
assert(#env.opened==1 and env.plays==1 and env.looks==1 and env.assets==1)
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
-- Back at the title and stop: SB's player gets its own URL back.
env.title=true
look.tick()
assert(env.muted and env.plays==3)
look.stop()
assert(env.title_p.url=='./Movies/EVE_Title.bk2' and not env.muted and env.fades==2)

-- Back at the title after a load: one look finds the player already ours, no second open.
look,env=setup()
env.title=true look.tick()
env.title=false look.tick()
env.title=true
for _=1,40 do look.tick() end
assert(env.looks==2 and #env.opened==1,env.looks)
-- No stock player at the title: LOOKS looks a visit, then none.
look,env=setup()
env.players={env.other_p}
env.title=true
for _=1,200 do look.tick() end
assert(env.looks==#Look.LOOKS and #env.opened==0,env.looks)
assert(has(env,'look: look at tick 1: 1 Bink players, none plays EVE_Title (./Movies/Opening.bk2)'))
assert(env.probes==1 and has(env,'look: probe: MediaPlayer X url=./Movies/TITLE_mov_L.mp4'))
env.players={}
env.title=false look.tick() env.title=true look.tick()
assert(has(env,'look: look at tick 1: 0 Bink players, none plays EVE_Title'),env.lines[#env.lines])
-- No movie file: SB's movie stays (no look), the music still plays.
look,env=setup({movie=false})
env.title=true
look.tick()
assert(#env.opened==0 and env.looks==0 and env.plays==1 and has(env,'no SBO title movie'))
-- No pak: SB's music stays, the wave is never looked for.
look,env=setup({pak=false})
env.title=true
for _=1,100 do look.tick() end
assert(env.assets==0 and env.plays==0 and not env.muted and has(env,'no zSBO_Title_P'))
-- The wave not found: SB's music stays unmuted, one log line, a look every RETRY ticks.
look,env=setup({wave=false})
env.title=true
for _=1,Look.RETRY*2 do look.tick() end
assert(env.plays==0 and not env.muted and #env.opened==1 and env.assets==2,env.assets)
local n=0
for _,l in ipairs(env.lines) do if l:find('not found',1,true) then n=n+1 end end
assert(n==1,n)
-- A raising call: one log line, no raise out.
look,env=setup()
env.title=true env.raise='players'
for _=1,10 do look.tick() end
assert(has(env,'look: players failed') and env.plays==1 and env.looks==2)
print('look_test ok')
