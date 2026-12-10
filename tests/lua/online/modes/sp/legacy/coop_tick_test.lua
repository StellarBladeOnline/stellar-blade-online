-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/coopmenu.lua: inside SBO, while no partner is linked, no run is on, SP's menu is down and no
-- co-op popup or lock is up, the coop tick runs its step (C.step and menuTag) at most once a second. sbonet.lua reads
-- the link file at most once a second then anyway; the other ticks only reschedule. Any of those conditions brings
-- the 250 ms step back at the next tick.
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local SN=dofile(DIR..'sbonet.lua')

local files={}
local fs={read=function(p) return files[p] end,exists=function(p) return files[p]~=nil end,
    write=function(p,t) files[p]=t return true end,remove=function(p) files[p]=nil end,
    rename=function(a,b) files[b]=files[a] files[a]=nil end}
local SBO_DIR='C:\\G\\Mods\\StellarBladeOnline'
local realDofile=dofile
dofile=function(p)
    if p:match('spnet%.lua$') then
        return {new=function() return {available=function() return false end,tick=function() return {loaded=false} end,
            take=function() return {} end,cmd=function() end} end}
    end
    if p:match('sbonet%.lua$') then
        local S=realDofile(p)
        local new=S.new
        S.new=function(o) o.io=fs return new(o) end
        return S
    end
    return realDofile(p)
end
local now=10
os.clock=function() return now end
local delays,hops={},{}
ExecuteWithDelay=function(ms,cb) delays[#delays+1]={ms,cb} end
ExecuteInGameThread=function(cb) hops[#hops+1]=cb end
RegisterKeyBind=function() end
Key={}
RL_SBO={sbo_dir=function() return SBO_DIR end}
rlSboInstalled=function() return true end
RL_MOD_DIR='C:\\G\\Mods\\StellarBladeOnline\\SurvivalProtocol'
local shown=false
local L={log=function() end,safe=function(_,f) local ok,e=pcall(f) assert(ok,e) end,
    try=function(f) local ok,r=pcall(f) return ok and r or nil end,valid=function(o) return o~=nil end,dir=DIR,
    menu=function() return {visible=function() return shown end} end,wave=function() return 0 end}
local M=realDofile(DIR..'coopmenu.lua')
M.init(L)
assert(rlCoopSbo==true,'SBO mode')
local C=rlCoopC
-- the coop tick is the second callback queued at 3000 ms (padLoop is the first)
local tick
for _,d in ipairs(delays) do if d[1]==3000 and d[2]~=delays[1][2] then tick=d[2] end end
assert(tick,'the coop tick was not scheduled')

local function step(dt)
    now=now+dt
    delays,hops={},{}
    tick()
    assert(#delays==1 and delays[1][1]==C.TICK_MS and delays[1][2]==tick,'the tick reschedules every C.TICK_MS')
    for _,h in ipairs(hops) do h() end
    return #hops
end
-- the first tick steps; with no link, no run and the menu down the next ticks in that second do not
assert(step(0)==1,'the first tick steps')
assert(step(0.25)==0,'no step 0.25 s later with no link, no run and the menu down')
assert(step(0.25)==0 and step(0.25)==0,'no step within the second')
assert(step(0.3)==1,'a step once a second')
-- SP's menu up: a step each tick
shown=true
assert(step(0.25)==1 and step(0.25)==1,'a step each tick with the menu up')
shown=false
-- a run on: a step each tick
rlRunActive=true
assert(step(0.25)==1 and step(0.25)==1,'a step each tick in a run')
rlRunActive=nil
-- a popup up: a step each tick (its 3 s close runs there)
rlCoopPop={kind='hub'}
assert(step(0.25)==1 and step(0.25)==1,'a step each tick with a popup up')
rlCoopPop=nil
-- linked: a step each tick
assert(step(1.1)==1,'the step after a second')
files[SBO_DIR..'\\'..SN.IN]='link=up role=host\n'
assert(step(1.1)==1 and rlCoop.status.linked==true,'the link is seen at the once-a-second step')
assert(step(0.25)==1 and step(0.25)==1,'a step each tick while linked')
dofile=realDofile
print('coop_tick_test: ok')
