-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look (online/entry/look/look.lua) over a fake engine: nothing away from the title; at the title SB's
-- EVE_Title players open SBO's movie once (another URL is left), SB's music is muted and ours plays; a dead music
-- component plays again; the volume follows every SCAN ticks; leaving the title fades ours and lifts the mute;
-- stop gives SB's players their own URL back. A missing movie file or wave leaves SB's movie or music with one log
-- line. A raising engine call costs one log line and never raises out.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Look=require('online.entry.look.look')

local MOVIE='C:\\SB\\Content\\Movies\\SBO_Title.bk2'
local function setup(o)
    o=o or {}
    local env={title=false,lines={},opened={},muted=false,plays=0,fades=0,vol=0.6,wave=o.wave~=false,raise=nil}
    local title_p={url='./Movies/EVE_Title.bk2',alive=true}
    local other_p={url='./Movies/Opening.bk2',alive=true}
    env.players={title_p,other_p}
    env.title_p,env.other_p=title_p,other_p
    local g={}
    function g.players() if env.raise=='players' then error('boom') end return env.players end
    function g.url(p) return p.url end
    function g.open(p,url) p.url=url env.opened[#env.opened+1]=url return true end
    function g.alive(x) return x.alive==true end
    function g.asset(path) return env.wave and {path=path} or nil end
    function g.mute(on) env.muted=on return true end
    function g.play(wave,vol) env.plays=env.plays+1 env.music={alive=true,vol=vol,wave=wave} return env.music end
    function g.fade(c) env.fades=env.fades+1 c.alive=false end
    function g.set_volume(c,v) c.vol=v end
    function g.volume() return env.vol end
    local look=Look.new({game=g,log=function(l) env.lines[#env.lines+1]=l end,title=function() return env.title end,
        movie=MOVIE,exists=function(path) return o.movie~=false and path==MOVIE end})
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
-- Next ticks: no second open, no second play.
look.tick()
assert(#env.opened==1 and env.plays==1)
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

-- No movie file: SB's movie stays, the music still plays.
look,env=setup({movie=false})
env.title=true
look.tick()
assert(#env.opened==0 and env.plays==1 and has(env,'no SBO title movie'))
-- No wave (the pak missing): SB's music stays unmuted, one log line.
look,env=setup({wave=false})
env.title=true
look.tick() look.tick()
assert(env.plays==0 and not env.muted and #env.opened==1)
local n=0
for _,l in ipairs(env.lines) do if l:find('zSBO_Title_P missing',1,true) then n=n+1 end end
assert(n==1,n)
-- A raising call: one log line, no raise out.
look,env=setup()
env.title=true env.raise='players'
look.tick() look.tick()
assert(has(env,'look: players failed') and env.plays==1)
print('look_test ok')
