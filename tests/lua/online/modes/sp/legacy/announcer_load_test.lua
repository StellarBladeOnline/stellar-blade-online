-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/announcer.lua at a map load: the notice Tachy's reset clears while she is down builds no new
-- HUD in the map that goes away, and forget() calls nothing on a HUD that died with its map (game crash 12-25).
local env=setmetatable({},{__index=_G})
local A=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/announcer.lua','t',env))()
local calls=0
local function part(alive)
    return {alive=alive,SetRenderOpacity=function(self) assert(self.alive,'a call on a dead widget'); calls=calls+1 end}
end
local function upvalue(f,name)
    for i=1,99 do
        local n,v=debug.getupvalue(f,i)
        if n==name then return i,v end
        if not n then error('no upvalue '..name) end
    end
end
local function set(f,name,v) debug.setupvalue(f,(upvalue(f,name)),v) end
local _,getHud=upvalue(A.tachyNotice,'getHud')
set(A.forget,'valid',function(o) return o~=nil and o.alive==true end)
env.pcall=function(f,...) return true,f(...) end -- (a call on a dead widget crashes the game, pcall or not)
-- forget: a living HUD fades its veil and hint, a dead one is left alone.
set(A.forget,'hud',{w=part(true),veil=part(true),hint=part(true)})
A.forget()
assert(calls==2,'the veil and the hint stay on screen')
set(A.forget,'hud',{w=part(false),veil=part(false),hint=part(false)})
A.forget()
assert(calls==2)
-- getHud: none is built during a map load, one is built outside it.
local built=0
set(getHud,'buildHud',function() built=built+1 return {w=part(true),big=part(true)} end)
env.rlLoadInProgress=true
A.tachyNotice('','')
assert(built==0,'a HUD is built in the map that goes away')
env.rlLoadInProgress=false
assert(getHud() and built==1)
print('announcer_load_test: ok')
