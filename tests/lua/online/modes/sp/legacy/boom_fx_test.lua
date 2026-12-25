-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/hazards.lua: the explosion effect is chosen once a map. Looking for the ones that are not
-- loaded took about 50 ms each, again every 120 s of a run. The functions come from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/hazards.lua','r'))
local s=f:read('a')
f:close()
local function part(first)
    local at=assert(s:find('\n'..first,1,true),first)
    local stop=assert(s:find('\nend\n',at+1,true),first..' end')
    return s:sub(at+1,stop+4)
end

local now,loaded,misses=0,{},0
local env=setmetatable({},{__index=_G})
env.H={BOOM_FX='/G/barrel.barrel',BOOM_LIST={'/G/missile1.missile1','/G/missile2.missile2'}}
env.os={clock=function() return now end}
env.log=function() end
env.valid=function(o) return o~=nil end
env.StaticFindObject=function(p) if loaded[p] then return {} end misses=misses+1 end
env.missAt,env.picked,env.fxGen,env.RESIDENT_ONLY={},{},0,{['/G/barrel.barrel']=true,['/G/missile1.missile1']=true}
assert(load(part('local function findObj(')..part('local function pickFx(')..part('function H.boomFx('),'boomFx','t',env))()
local function boom() return env.H.boomFx() end

-- 1. the second missile is the first one loaded: found once, not looked for again in the run
loaded['/G/missile2.missile2']=true
assert(boom()=='/G/missile2.missile2' and misses==2)
now=1000
assert(boom()=='/G/missile2.missile2' and misses==2,'missing effects looked up again in a run: '..misses)
-- 2. a new map chooses again, the barrel's explosion first
env.fxGen,loaded['/G/barrel.barrel']=1,true
assert(boom()=='/G/barrel.barrel')
-- 3. the kept one left memory: the next loaded one takes over
loaded['/G/barrel.barrel']=nil
assert(boom()=='/G/missile2.missile2')
-- 4. none loaded: nothing, looked up again later
loaded['/G/missile2.missile2']=nil
assert(boom()==nil)
now,loaded['/G/missile1.missile1']=2000,true
assert(boom()=='/G/missile1.missile1')
-- 5. the choice is made at the prewarm, one search a step. No other place searches for the barrel's explosion.
local steps=part('function H.prewarm(')
local first=assert(steps:find('findObj(H.BOOM_LIST[1])',1,true),'the first missile has no step')
assert(steps:find('H.boomFx()',first,true),'the explosion is not chosen at the prewarm')
local _,searches=s:gsub('findObj%(H%.BOOM_FX%)','')
assert(searches==1,'the barrel is searched for in '..searches..' places')
print('online/modes/sp/legacy/boom_fx_test ok')
