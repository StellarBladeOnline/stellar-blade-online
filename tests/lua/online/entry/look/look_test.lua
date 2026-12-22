-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look (online/entry/look/look.lua) over a fake engine: nothing away from the title; at the title SB's
-- music is muted and ours plays; a dead music component plays again; the volume follows every SCAN ticks; leaving the
-- title fades ours and lifts the mute; stop does the same at once. A missing pak or wave leaves SB's music with one
-- log line. A raising engine call costs one log line and never raises out. The lookups stay few: no pak, no wave
-- look; the wave every RETRY ticks until found. The title movie is the native part's (tests/native/online/entry/).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Look=require('online.entry.look.look')

local PAK='C:\\SB\\Content\\Paks\\~mods\\zSBO_Title_P.utoc'
local function setup(o)
    o=o or {}
    local env={title=false,lines={},muted=false,plays=0,fades=0,vol=0.6,wave=o.wave~=false,raise=nil,assets=0}
    local g={}
    function g.alive(x) return x.alive==true end
    function g.asset(path)
        env.assets=env.assets+1
        if env.raise=='asset' then error('boom') end
        return env.wave and {path=path,alive=true} or nil
    end
    function g.mute(on) env.muted=on return true end
    function g.play(wave,vol) env.plays=env.plays+1 env.music={alive=true,vol=vol,wave=wave} return env.music end
    function g.fade(c) env.fades=env.fades+1 c.alive=false end
    function g.set_volume(c,v) c.vol=v end
    function g.volume() return env.vol end
    local look=Look.new({game=g,log=function(l) env.lines[#env.lines+1]=l end,title=function() return env.title end,
        pak=PAK,exists=function(path) return o.pak~=false and path==PAK end})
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
print('look_test ok')
