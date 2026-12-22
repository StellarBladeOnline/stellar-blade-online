-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/watch.lua over a fake export: polled each frame only while a button is the class's or the
-- passives read; a start on one of those starts its skill once, one on EVE's own does nothing, a refusal is one log
-- line; 5 to 17 are the passives' events and start no button; not ready without the export and after a fault; a closed
-- gauge is opened every 2 s at most, never while EVE is away nor once it is open; the test's fill.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Watch=require('fight.classes.burst.watch')
local now,status,answers,polls=0,'',{},0
local ids,starts,refuse={},{},nil
local eve,asks,broken,logs=true,{},false,{}
local missing=false
local reading,events=false,{}
local function new()
    return Watch.new({native=function(name)
            assert(name=='sbo_tool_burst')
            if missing then return nil,'not exported' end
            return function(...)
                assert(select('#',...)==17)
                polls=polls+1
                return table.unpack({...},1,table.remove(answers,1) or 0)
            end
        end,
        status=function() return '\n'..status end,id=function(i) return ids[i] end,
        start=function(id,i) assert(ids[i]==id); starts[#starts+1]=id; return refuse==nil,refuse end,
        eve=function() if eve then return 228,'pc' end end,
        apply=function(pc,guid,row) assert(not broken,'no controller'); asks[#asks+1]=pc..' '..guid..' '..row end,
        event=function(name) events[#events+1]=name end,reading=function() return reading end,
        clock=function() return now end,log=function(m) logs[#logs+1]=m end})
end
local w=new()
-- no button of the class: nothing is polled, a closed gauge stays closed
status='burst=0/1600 open=0 cool=0.0,0.0,-,-\n'
answers={1}; w.frame(); w.tick()
assert(polls==0 and #starts==0 and #asks==0)
-- a start of each button
ids={'heal_pulse','vital_strike'}
status='burst=1600/1600 open=1 cool=0.0,0.0,-,-\n'
answers={2,0,1,3,4}
for _=1,5 do w.frame() end
assert(polls==5 and table.concat(starts,', ')=='vital_strike, heal_pulse',table.concat(starts,', '))
assert(#logs==0)
refuse='eve'; answers={1}; w.frame()
assert(#logs==1 and logs[1]:find('heal_pulse',1,true) and logs[1]:find('eve',1,true),logs[1])
refuse=nil
-- a passive's trigger: its name, no button. Also with no button of the class while the passives read
starts,polls,answers={},0,{5,6,7,8,9,10,11,12,13,14,15,16,17,1}
for _=1,14 do w.frame() end
assert(table.concat(events,' ')
    =='parry dodge kill hit hurt broken potion sip tumbler wind boss_share boss_broken elite',table.concat(events,' '))
assert(polls==14 and #starts==1 and #logs==1)
ids,answers,events={},{7,1},{}; w.frame(); assert(polls==14 and #events==0)
reading=true; w.frame(); w.frame(); assert(polls==16 and events[1]=='kill' and #starts==1)
reading,ids,answers=false,{'heal_pulse','vital_strike'},{}
-- ready: before the first poll too, not after a fault or off the pinned build
for line,ready in pairs({['burst=-']=true,['burst=600/1600 open=1 cool=-,-,-,-']=true,['']=true,['burst=fault']=false,
        ['burst=off']=false}) do
    status=line..'\n'; assert(w.ready()==ready,line)
end
-- the gauge
logs={}
status='burst=0/1600 open=1 cool=0.0,0.0,-,-\n'; w.tick(); assert(#asks==0)
status='burst=-\n'; w.tick(); assert(#asks==0,'not read yet')
status='burst=0/1600 open=0 cool=0.0,0.0,-,-\n'
eve=false; w.tick(); assert(#asks==0,'EVE away')
eve=true; w.tick(); assert(#asks==1 and asks[1]=='pc 228 8000404',asks[1])
for _=1,7 do now=now+0.25; w.tick() end
assert(#asks==1)
now=now+0.25; w.tick(); assert(#asks==2 and #logs==1,'every 2 s, said once')
now=now+5
status='burst=0/1600 open=1 cool=0.0,0.0,-,-\n'; w.tick(); assert(#asks==2)
-- closed again by a load: asked at once and said again
status='burst=0/1600 open=0 cool=0.0,0.0,-,-\n'; w.tick(); assert(#asks==3 and #logs==2)
-- a call that fails is said once and tried again
broken=true
for _=1,3 do now=now+2; w.tick() end
assert(#asks==3 and #logs==3 and logs[3]:find('no controller',1,true),logs[3])
broken=false; now=now+2; w.tick(); assert(#asks==4)
-- the test's fill
assert(w.fill()==true and asks[5]=='pc 228 8000407')
eve=false
local ok,why=w.fill()
assert(ok==false and why=='eve' and #asks==5)
eve=true
assert(w.line()=='burst=0/1600 open=0 cool=0.0,0.0,-,-',w.line())
status=''; assert(w.line()=='no burst line yet')
-- an older native part
missing,logs,polls,reading=true,{},0,true
w=new()
assert(w.ready()==false and #logs==1 and w.line()=='no native part'); w.frame(); assert(polls==0)
print('classes burst watch_test ok')
