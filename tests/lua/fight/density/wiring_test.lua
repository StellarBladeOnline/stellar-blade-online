-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/density/wiring.lua through main.lua (fixture.lua): the module is on, its export is set, sbo density is a word,
-- its loop is set up from the game thread's queue after the runtime's two loops. Its tick holds off a coop save.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['fight.density'],'fight.density is off')
assert(M.density~=Loader.STUB)
for _,k in ipairs({'tick','line','set','on'}) do
    assert(type(rawget(M.density,k))=='function','density.'..k..' is not a function')
end
assert(type(M.commands.density)=='function','sbo density is not a word')
local before=#loops
for _,f in ipairs(queued) do f() end
assert(#loops==before+1 and loops[#loops].ms==250 and before>=2,'its 250 ms loop comes after the runtime\'s')
loops[#loops].f()
assert(M.density.line():find('^density=held why=nosave '),M.density.line())
-- On Dusk the game side holds: a guest, an SP trip or Night Operation, a solo area, photo mode, a cutscene; then no
-- EVE in the fixture's world.
local tick=loops[#loops].f
local online=M.online
local function dusk() -- The Online save with her run of a mission on Dusk in play.
    M.online=function() return true end
    M.escalation={tier=function() return nil end,in_play=function() return {run='a',mission=4,tier=2} end,
        member=function() return nil end}
end
dusk()
local function why(w) tick(); assert(M.density.line():find('^density=held why='..w..' '),w..': '..M.density.line()) end
local zone_type=0
rawset(M.link,'zone',function() return zone_type,'Zone_WLAN_10' end)
link_mode='guest'
why('guest')
link_mode='none'
M.sp_world={busy=function() return true end}
why('busy')
M.sp_world={busy=function() return false end}
zone_type=3
why('solo')
zone_type=0
photo_mode=true
why('photo')
photo_mode=false
local status=status_text
status_text=status..'theater=play\n'
loops[2].f()
why('cutscene')
status_text=status
loops[2].f() -- The link's 250 ms pass reads the status again.
local UE=require('UEHelpers')
UE.GetPlayer=UE.GetPlayer or function() return nil end -- No EVE in the fixture's world.
why('load')
-- On the Online save the tier is that of the run in play, the host's run before her own. With none it holds.
local own,joined
M.escalation={tier=function() return 6 end,in_play=function() return own end,member=function() return joined end}
why('nosave')
own={run='a',mission=4,tier=1}
why('dawn')
own.tier=3
why('load')
assert(M.density.line():find(' tier=3 ',1,true),M.density.line())
joined={run='b',mission=4,tier=2}
link_mode='guest'
why('guest')
assert(M.density.line():find(' tier=2 ',1,true),M.density.line())
link_mode='none'
-- A coop save gets none, whatever its tier.
M.online=online
why('nosave')
dusk()
-- sbo off or the module off: no tick.
local real,n=M.density.tick,0
M.density.tick=function(...) n=n+1 return real(...) end
M.off=true
tick()
M.off=nil
M.off_modules['fight.density']='test'
tick()
M.off_modules['fight.density']=nil
assert(n==0,'ticked while off')
tick()
assert(n==1,'ticks again')
-- A spawn point its level took away since the scan listed it: no call on it.
local g
M.density.tick=function(x) g=x end
tick()
local called=false
local gone={type=function() return 'AActor' end,IsValid=function() return false end,
    K2_GetActorLocation=function() called=true return {X=0,Y=0,Z=0} end,SpawnPointName='P1'}
assert(g.point(gone,{X=0,Y=0,Z=0})==nil and not called,'a call on an object that went')
-- A load builds a new world: another reset word at the same zone and count. No world yet: none.
local function object(address,world)
    return {type=function() return 'AActor' end,IsValid=function() return true end,GetAddress=function() return address end,
        GetWorld=function() return world end}
end
local Player=require('core.player')
local her=Player.her
Player.her=function() return object(1,object(0xA0)) end
local first=g.epoch()
assert(first and first:find('^a0:Zone_WLAN_10:%d+$'),tostring(first))
assert(g.epoch()==first,'the same world, the same word')
Player.her=function() return object(1,object(0xB0)) end
assert(g.epoch()~=first,'a new world')
Player.her=function() return object(1,nil) end
assert(g.epoch()==nil,'no world yet')
Player.her=her
io.stdout:write('fight.density wiring_test ok\n')
