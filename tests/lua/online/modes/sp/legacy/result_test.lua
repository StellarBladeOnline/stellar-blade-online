-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua and sbo.lua: the result of a run with more than one player is one the SBO server takes.
-- The server takes one result for each player and run. A refused one is lost. Each case plays its waves with main.lua's
-- own functions (rlWaveFile, rlJoinAtWave, rlSboResult), reads the written sbo-result.txt with the mod's own reader and
-- checks it against fits(), a copy of the server's rule (SBO-Server api/src/sp.ts). main.lua runs only in game, so this
-- test loads the functions it needs from the source with fakes.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Contract=require('online.modes.sp.economy.contract')
local Rules=require('online.modes.sp.economy.rules')
local Coop=require('online.modes.sp.coop')
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local f=assert(io.open(DIR..'main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local line=s:match('^[^\n]*',at+1)
    if line:find(' end$') then return line end
    return s:sub(at+1,assert(s:find('\nend\n',at+1,true),name..' end')+4)
end

-- SBO-Server api/src/sp.ts, fits(): role solo, host or guest.
local function fits(role,r)
    local ends=role=='guest' and {fail=true,left=true,host=true} or {clear=true,fail=true,quit=true}
    if not ends[r.ended] then return false end
    if role~='guest' and r.joined~=1 then return false end
    if r.subboss and r.waves<10 then return false end
    if r.ended=='clear' and not (r.waves==20 and r.final) then return false end
    return not r.final or (r.waves==20 and (r.ended=='clear' or r.ended=='host'))
end

local files={}
local fs={read=function(p) return files[p] end,exists=function(p) return files[p]~=nil end,
    write=function(p,t) files[p]=t return true end,remove=function(p) files[p]=nil end,
    rename=function(a,b) files[b]=files[a] files[a]=nil return true end}
local env,players
-- The new run of a map load: main.lua's own reset line, then the armed run.
local reset=assert(s:match('\n    (rlJoined[^\n]*= nil[^\n]*)'),'the reset of the run marks')
local function run(role,kind)
    files,players={},1
    env=setmetatable({log=function() end,WAVES_TO_WIN=20,wave=0,rlLoadCount=1,rlRunActive=true,
        rlOnlinePlayers=function() return players end,rlPh=function(p) return p end,rlRefilled=false},{__index=_G})
    env.RL_SBO=dofile(DIR..'sbo.lua')
    env.RL_SBO.init({dir='SP',io=fs})
    for _,name in ipairs({'rlSboResult','rlJoinHeld','rlJoinAtWave','rlJoinedNow','rlWaveFile','rlAwayWatch'}) do assert(load(fn(name),name,'t',env))() end
    env.safe,env.rlJoinCatchUp=function(_,run) run() end,function() end -- Checked in shared_picks_test.lua.
    env.rlPlayed,env.rlShared,env.rlJoined,env.rlMissed=true,true,9,3 -- The last run's marks.
    assert(load(reset,'reset','t',env))()
    env.rlSbo={run='sp-3',steamid='7656',slot=0,tier=1,role=role,open=true,kind=kind}
end
-- Waves from..to counted with n players in the run, as main.lua's wave count calls it.
local function waves(from,to,n)
    players=n
    for w=from,to do
        env.wave=w
        if w>10 then env.rlRefilled=true end
        env.rlWaveFile('run',true)
    end
end
-- The run ends: what the server gets, checked against its rule for that role.
local function result(...)
    env.rlSboResult(...)
    local r=assert(Contract.result(files['SP/sbo-result.txt']))
    assert(fits(r.role,r),string.format('the server refuses %s of a %s: %d waves, final=%s, joined=%d',r.ended,r.role,
        r.waves,tostring(r.final),r.joined))
    return r
end
local function is(r,ended,n,final,joined)
    assert(r.ended==ended and r.waves==n and r.final==final and r.joined==joined,string.format('%s %d %s %d',r.ended,
        r.waves,tostring(r.final),r.joined))
end

-- guest_own_clear: her own game sees the final boss die first and says clear.
run('guest'); waves(1,20,2)
is(result('clear',20,env.rlRefilled),'host',20,true,1)
-- host_won_guest_behind: she was one wave behind at the host's win.
run('guest'); waves(1,19,2)
local r=result('host',19,env.rlRefilled,true)
is(r,'host',20,true,1)
assert(r.subboss,'the sub-boss bonus is lost')
-- host_won_late_guest: she joined at wave 4 and played.
run('guest'); env.rlJoinAtWave(4); waves(4,19,2)
is(result('host',19,env.rlRefilled,true),'host',20,true,4)
-- host_won_never_played: she waited from her arrival to the host's win.
run('guest'); env.rlCoop={hold=19}; env.rlWaveFile('hold')
r=result('host',0,false,true)
is(r,'host',0,false,1)
assert(Rules.earned(r)==0,'a player who played no wave is paid')
-- host_won_never_counted: the host won before her first wave was counted.
run('guest'); env.rlJoinAtWave(19)
is(result('host',18,true,true),'host',0,false,19)
-- back_after_a_loss: she played 1 to 6, was gone for 7 to 9 and played 10 to 20. The three missed waves are not paid. The
-- sub-boss bonus goes once the sum passes 10 (known cost).
run('guest'); waves(1,6,2); env.rlJoinAtWave(10); waves(10,19,2)
r=result('host',19,env.rlRefilled,true)
is(r,'host',20,true,4)
assert(Rules.earned(r)==Rules.earned({tier=1,waves=20,subboss=true,final=true,joined=4,ended='host'}))
-- after_two_losses: 4 and 5 missed, then 8 to 10. Also a late joiner's first wave stays.
run('guest'); waves(1,3,2); env.rlJoinAtWave(6); waves(6,7,2); env.rlJoinAtWave(11); waves(11,12,2)
is(result('host',12,true),'host',12,false,6)
run('guest'); env.rlJoinAtWave(4); waves(4,5,2); env.rlJoinAtWave(8); waves(8,9,2)
assert(files['SP/sbo-wave.txt']:find('joined=6',1,true),files['SP/sbo-wave.txt'])
is(result('host',9,false),'host',9,false,6)
-- nothing_missed: back in the wave she left.
run('guest'); waves(1,6,2); env.rlJoinAtWave(7); waves(7,8,2)
is(result('left',8,false),'left',8,false,1)
-- lost_in_19_back_in_20: held through the boss fight. The team's win is hers, wave 20 is not paid. A lost team pays her
-- the waves she played.
run('guest'); waves(1,19,2); env.rlCoop={hold=20}
is(result('host',19,true,true),'host',20,true,2)
run('guest'); waves(1,19,2); env.rlCoop={hold=20}
is(result('host',19,true),'host',19,false,1)
-- lost_before_her_first_wave: she joined at 4, dropped out before it counted and joins again at 7.
run('guest'); env.rlJoinAtWave(4); env.rlJoinAtWave(7); waves(7,8,2)
is(result('host',8,false),'host',8,false,7)
-- guest_quit
run('guest'); waves(1,7,2)
is(result('quit',7,false),'left',7,false,1)
-- host_quit_shared: a guest was in the run at some wave. That she left before the end changes nothing.
run('host'); waves(1,3,1); waves(4,6,2); waves(7,8,1)
is(result('quit',8,false),env.RL_SBO.HOST_LEFT,8,false,1)
assert(env.RL_SBO.HOST_LEFT=='fail','the host who leaves a shared run is not paid for the cleared waves')
-- host_quit_alone and solo_quit: no second player at any wave.
run('host'); waves(1,8,1)
is(result('quit',8,false),'quit',8,false,1)
run('solo'); waves(1,8,1)
is(result('quit',8,false),'quit',8,false,1)
-- All else as before: the host's clear, a lost run, the host's lost run on a guest, a solo clear.
run('host'); waves(1,20,2)
is(result('clear',20,true),'clear',20,true,1)
run('host'); waves(1,12,2)
is(result('fail',12,true),'fail',12,false,1)
run('guest'); waves(1,12,2)
is(result('host',12,true),'host',12,false,1)
run('solo'); waves(1,20,1)
is(result('clear',20,true),'clear',20,true,1)
-- raid: world.raids reads its own results, a guest's too.
run('guest','raid')
env.rlSboResult('clear',20,true)
is(assert(Contract.result(files['SP/sbo-result.txt'])),'clear',20,true,1)

-- wave_file_joined: the wave file names the first wave she plays, 1 from the start. SBO's reader takes it.
run('guest'); waves(1,2,2)
assert(files['SP/sbo-wave.txt']=='run=sp-3 wave=2 seq=2 state=run joined=1\n',files['SP/sbo-wave.txt'])
run('guest'); env.rlJoinAtWave(4); waves(4,7,2); env.rlDownAsk=true; env.rlWaveFile('run')
assert(files['SP/sbo-wave.txt']=='run=sp-3 wave=7 seq=4 state=run joined=4 down=1\n',files['SP/sbo-wave.txt'])
local w=Coop.parse_wave(files['SP/sbo-wave.txt'])
assert(w.wave==7 and w.joined==4 and w.down)
assert(Coop.parse_wave('run=a wave=1 seq=1 state=run').joined==1)
-- wave_file_away: her pause menu open for over 30 s writes away=1 with the last state, its close takes it away. A
-- shorter pause writes nothing. An ended run's line stays.
run('guest'); waves(1,2,2)
local clock,at=os.clock,100
os.clock=function() return at end
local function text() return files['SP/sbo-wave.txt'] end
local kept=text()
env.rlAwayWatch(true); at=130; env.rlAwayWatch(true); assert(text()==kept)
env.rlAwayWatch(false); at=140; env.rlAwayWatch(true); at=170; env.rlAwayWatch(true); assert(text()==kept)
at=170.5; env.rlAwayWatch(true)
assert(text()=='run=sp-3 wave=2 seq=2 state=run joined=1 away=1\n' and Coop.parse_wave(text()).away,text())
env.rlAwayWatch(false)
assert(text()==kept and not Coop.parse_wave(text()).away,text())
env.rlWaveFile('end'); kept=text()
env.rlAwayWatch(true); at=300; env.rlAwayWatch(true); assert(text()==kept,text())
os.clock=clock
print('online/modes/sp/legacy/result_test ok')
