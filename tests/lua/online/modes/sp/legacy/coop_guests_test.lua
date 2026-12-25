-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/coop.lua and sbonet.lua with three guests: the link file's lines carry their sender
-- (<seq>|<steamid>|<text>). The host keeps each guest's newest line and counts the ones in his run with a fresh line. A
-- guest reads the host's line only. One who leaves takes no other guest with her. The host's state line goes out once a
-- change and once for each guest who comes in. A guest runs a phase event she missed from it.
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local C=dofile(DIR..'coop.lua')
local SN=dofile(DIR..'sbonet.lua')
local IN='SBO\\'..SN.IN

-- One game: her own bridge over a link file. hear(from, text) is a line SBO's relay writes; step(dt) one C.step.
local function game(role)
    local files,now,seq,lines={},100,0,{}
    local fs={read=function(p) return files[p] end,write=function(p,t) files[p]=t return true end,
        remove=function(p) files[p]=nil end,rename=function(a,b) files[b]=files[a] files[a]=nil return true end}
    local g={logs={},run=false,arena=false,wave=0,ended=nil,notes={},linked=true,mods={},phases={},files={}}
    local log=function(m) g.logs[#g.logs+1]=m end
    local clock=function() return now end
    g.coop=C.new({net=SN.new({dir='SP',sbo_dir='SBO',log=log,io=fs,clock=clock}),clock=clock,log=log})
    local env={inRun=function() return g.run end,arena=function() return g.arena end,wave=function() return g.wave end,
        runDiff=function() return 2 end,over=function() return g.ended~=nil or g.won==true end,
        won=function() return g.won==true end,followOn=function() return true end,
        mods=function() return g.mods end,runPhase=function(t,a) g.phases[#g.phases+1]=t..' '..a return true end,
        joinAtWave=function(w) g.joined={w,g.coop.hostMod(5)} return 22,'join_phase' end,
        held=function(w) g.files[#g.files+1]='hold '..w end,back=function() g.files[#g.files+1]='run' end,
        hostEnded=function(won) g.ended=won and 'won' or 'lost' end,
        notice=function(big,_,key) g.notes[#g.notes+1]=tostring(key):match('%a+$')..' '..big end}
    function g.hear(from,text) seq=seq+1 lines[#lines+1]=seq..'|'..from..'|'..text end
    function g.step(dt)
        now=now+(dt or 0.25)
        files[IN]=(g.linked and 'link=up role='..role..' n=2' or 'link=down role='..(g.kept or 'none')..' n=1')
            ..(g.wait and ' wait=1' or '')..'\n'..table.concat(lines,'\n')
            ..'\n'
        C.step(g.coop,env)
    end
    function g.out() return (files['SP\\'..SN.OUT] or ''):match('([^|\n]*)\n$') end
    -- The state lines she sent so far.
    function g.states()
        local t={}
        for _,l in ipairs(g.logs) do t[#t+1]=l:match('^COOP out: (h spst .+)$') end
        return t
    end
    g.step(0) -- The first read of a load takes no line.
    return g
end
local function guest(state,run,wave) return C.encodeGuest({state=state,run=run,diff=2,wave=wave or 0}) end
local function said(g,what) local n=0 for _,l in ipairs(g.notes) do if l:find(what,1,true) then n=n+1 end end return n end

assert(C.VERSION=='021','an older Survival Protocol would play along')

-- three_guests_mixed: one in the run, one loading, one in the arena. The host counts 3 players.
local h=game('host')
h.run,h.arena,h.wave=true,true,1
h.step()
assert(h.coop.run==1 and h.coop.players()==1,'alone in his run')
h.hear('11',guest('run',1,1)); h.hear('22',guest('loading',1)); h.hear('33',guest('arena',1)); h.step()
assert(h.coop.players()==3,'counted '..h.coop.players())
-- A later line of one guest replaces no other guest's.
h.hear('22',guest('run',1,1)); h.step()
assert(h.coop.players()==4,'counted '..h.coop.players())
assert(h.coop.guests['11'].state=='run' and h.coop.guests['33'].state=='arena')
-- The host's own line tells the count to all.
h.step(); h.step()
assert(C.decode(h.out()).players==4,h.out())
-- one_leaves_two_stay: 22's lines stop. The others' heartbeats are the same text again and keep them counted.
for _=1,5 do h.hear('11',guest('run',1,1)); h.hear('33',guest('arena',1)); h.step(C.HEARTBEAT_S) end
assert(h.coop.players()==3,'counted '..h.coop.players())
-- One who left his run, or is in another run of his, does not count.
h.hear('33',guest('end',1)); h.step()
assert(h.coop.players()==2,'counted '..h.coop.players())
h.hear('33',guest('run',9)); h.step()
assert(h.coop.players()==2,'counted '..h.coop.players())
-- An h line is no guest's.
h.hear('33',C.encodeHost({state='run',run=1,diff=2,wave=1,players=4})); h.step()
assert(h.coop.guests['33'].role=='g' and h.coop.players()==2)
-- wrong_version: one guest with an older Survival Protocol is not counted. The others still are.
h.hear('33','g sp 019 0 run 1 2 1 -'); h.step()
assert(h.coop.players()==2 and said(h,'ver CO-OP: VERSION MISMATCH')==1,table.concat(h.notes,' / '))
-- The link ends: no guest is kept.
h.linked=false; h.step()
assert(h.coop.players()==1 and next(h.coop.guests)==nil)
h.linked=true; h.step()
assert(h.coop.players()==1,'old lines are not read again')

-- notices: waiting until the first guest is in the arena, each notice once for the run.
h=game('host')
h.run,h.arena=true,true
h.hear('11',guest('loading',1)); h.step(); h.step()
assert(said(h,'wait ')==1 and said(h,'ready ')==0,table.concat(h.notes,' / '))
h.hear('22',guest('arena',1)); h.step(); h.step()
assert(said(h,'wait ')==1 and said(h,'ready ')==1,table.concat(h.notes,' / '))

-- guest_reads_the_host_only: the other guests' g lines, newest or not, never stand in for the host's line.
local host=function(state,players,wave) return C.encodeHost({state=state,run=3,diff=2,wave=wave or 1,players=players}) end
local g=game('guest')
g.run,g.arena=true,true
g.hear('7',host('arena',2,0)); g.step()
g.hear('7',host('run',3)); g.hear('22',guest('run',3,1)); g.step()
assert(g.coop.host.state=='run' and g.coop.players()==3 and g.coop.follower,'the host line was replaced')
g.hear('22',guest('end',3)); g.hear('33','g sp 019 0 run 1 2 1 -'); g.step()
assert(g.coop.host.state=='run' and g.ended==nil,'another guest ended her run')
assert(said(g,'ver ')==0,'another guest\'s version stops her')
g.hear('7',host('win',3,20)); g.hear('22',guest('run',3,20)); g.step()
assert(g.ended=='won','the host\'s win was not read')
-- The host with another version: she is told and joins no run of his.
g=game('guest')
g.hear('7','h sp 019 0 run 3 2 0 - - 1 0 0 - 2 -'); g.step()
assert(said(g,'ver ')==1 and C.decode(g.out() or guest('idle',0)).run==0)

-- the_state_line: nobody in the run, none sent. Then one for each guest who comes in and one at each change.
h=game('host')
h.run,h.arena,h.wave=true,true,4
h.step(); h.step()
assert(#h.states()==0,'a state line for nobody')
h.hear('11',guest('loading',1)); h.step()
assert(#h.states()==1 and h.states()[1]=='h spst 021 1 - -',h.states()[1])
for _=1,8 do h.hear('11',guest('run',1,4)); h.step(1) end
assert(#h.states()==1,'sent again without a change')
h.mods={[5]=12}; h.coop.mark(22,'RL_Phase_005'); h.step(); h.step()
assert(#h.states()==2 and h.states()[2]=='h spst 021 1 5:12 1:22:rl_phase_005',h.states()[2])
-- a guest who comes later gets it once, also one who was gone for a while
h.hear('22',guest('arena',1)); h.step(); h.step()
assert(#h.states()==3 and h.states()[3]==h.states()[2])
for _=1,5 do h.hear('22',guest('run',1,5)); h.step(2) end -- 11 is silent for 10 s.
assert(#h.states()==3)
h.hear('11',guest('loading',1)); h.step(); h.step()
assert(#h.states()==4,'the guest who came back got no state')
-- a guest in no run of his or with another version gets none
h.hear('33',guest('run',9)); h.hear('44','g sp 019 0 run 1 2 1 -'); h.step()
assert(#h.states()==4)
-- the newest events only, each modifier, no modifier that had no pool (true)
h.mods={[5]=12,[15]=50,[7]=true}
for k=6,9 do h.coop.mark(22,'RL_Phase_00'..k) end
h.step()
assert(h.states()[5]=='h spst 021 1 15:50/5:12 3:22:rl_phase_007 4:22:rl_phase_008 5:22:rl_phase_009',h.states()[5])
-- both lines leave in one step, the state first
assert(#h.states()==5)
local at,first=nil,nil
for i,l in ipairs(h.logs) do if l=='COOP out: '..h.states()[5] then at=i end if at and not first and l:find('^COOP out: h sp 021 0 run 1 .* 5 22 rl_phase_009') then first=i end end
assert(at and first and at<first,'the host line went out before the state line')
-- a new run starts with no event
h.run,h.mods=false,{}; h.step(); h.run=true; h.hear('11',guest('loading',2)); h.step()
assert(h.states()[6]=='h spst 021 2 - -',h.states()[6])

-- a_missed_event: two events between two reads. She runs both in order, each once. Without the state line the newest.
local function hosts(mk,alias,wave,run)
    return C.encodeHost({state='run',run=run or 3,diff=2,wave=wave,mk=mk,mtype=22,malias=alias,players=2})
end
g=game('guest')
g.run,g.arena=true,true
g.hear('7',hosts(0,nil,0)); g.step()
g.hear('7','h spst 021 3 5:12 1:22:a 2:23:b 3:22:c'); g.hear('7',hosts(3,'c',2)); g.step(); g.step()
assert(table.concat(g.phases,', ')=='22 a, 23 b, 22 c',table.concat(g.phases,', '))
g.hear('7',hosts(5,'e',3)); g.step(); g.step()
assert(table.concat(g.phases,', ')=='22 a, 23 b, 22 c, 22 e',table.concat(g.phases,', '))
assert(g.coop.hostMod(5)==12 and g.coop.hostMod(15)==nil)
-- another version's or another guest's state is not read, another run's not used
g.hear('7','h spst 019 3 5:13 -'); g.step()
assert(g.coop.hostMod(5)==12)
g.hear('7','h spst 021 4 5:13 -'); g.step()
assert(g.coop.hostMod(5)==nil,'a state of another run is used')
g.linked=false; g.step(); g.linked=true; g.step()
assert(g.coop.shared==nil,'a state of the old link is kept')

-- a_late_joiner: held at wave 6, she joins at wave 7 and knows the modifier of wave 5. No old event runs again.
g=game('guest')
g.run,g.arena=true,true
g.hear('7',hosts(5,'e',6)); g.hear('7','h spst 021 3 5:12 3:22:c 4:22:d 5:22:e'); g.step(); g.step()
assert(#g.phases==0 and g.joined==nil)
g.hear('7',hosts(6,'f',7)); g.step(); g.step()
assert(g.joined[1]==7 and g.joined[2]==12,'she does not know the modifier of wave 5')
assert(table.concat(g.phases,', ')=='22 join_phase',table.concat(g.phases,', '))
assert(C.decodeState('h spst 021 0 - -')==nil and C.decodeState('h spst 021 3')==nil)

-- the_wait_word: read with the head's other words. An unknown word still refuses the head.
assert(SN.parse('link=down role=none n=1 wait=1').wait==true and SN.parse('link=up role=guest n=2 rev=1 wait=1').linked)
assert(SN.parse('link=up role=guest n=2').wait==nil and SN.parse('link=up role=guest n=2 wait=2').linked==false)
-- A guest in the host's run 3, both in wave w. lose(s): the link lost for s seconds. gone(s): so, then back up with no
-- line of his yet.
local function playing(w)
    local x=game('guest')
    x.run,x.arena,x.wave=true,true,0
    x.hear('7',hosts(0,nil,0)); x.step()
    x.wave=w; x.hear('7',hosts(w,'p'..w,w)); x.step()
    assert(x.coop.hold==nil and x.ended==nil and x.coop.follower)
    x.phases={}
    return x
end
local function lose(x,s) x.linked,x.wait=false,true; for _=1,s*4 do x.step() end end
local function back(x) x.linked,x.wait=true,nil; x.step(); x.step() end
-- lost_5_same_wave: held at her wave meanwhile. The link alone does not end the wait: his next line does. She plays on
-- with nothing missed.
g=playing(6); lose(g,5)
assert(g.coop.hold==6 and g.ended==nil and g.files[1]=='hold 6','she is not held at her wave')
back(g); assert(g.coop.hold==6 and g.ended==nil,'the link alone ended the wait')
g.hear('7',hosts(6,'p6',6)); g.step()
assert(g.coop.hold==nil and g.joined==nil and g.files[#g.files]=='run' and g.coop.follower and #g.phases==0)
g.hear('7',hosts(7,'p7',7)); g.step(); assert(table.concat(g.phases)=='22 p7',table.concat(g.phases))
-- lost_45_two_waves_on: she is held at his wave and joins at his next one. The phases she missed do not run.
g=playing(6); lose(g,45); assert(g.ended==nil); back(g)
g.hear('7',hosts(8,'p8',8)); g.step(); g.step()
assert(g.coop.hold==8 and g.joined==nil and #g.phases==0)
g.hear('7',hosts(9,'p9',9)); g.step()
assert(g.joined[1]==9 and g.coop.hold==nil and table.concat(g.phases)=='22 join_phase',table.concat(g.phases,','))
-- lost_61: no rejoin came. Her run ends as the host's, once.
g=playing(6); lose(g,59); assert(g.ended==nil); lose(g,2); assert(g.ended=='lost','she waits for ever')
-- the_rejoin_failed: the native part gave up, he left or removed her. The run ends at once.
g=playing(6); lose(g,5); g.wait=nil; g.step(); assert(g.ended=='lost')
g=playing(6); g.linked=false; g.step(); assert(g.ended=='lost','a host who left ends the run at once')
-- the_host_is_silent: still linked. The same wait, his old line counts for nothing.
g=playing(6); g.wait=true; for _=1,40 do g.step() end
assert(g.coop.hold==6 and g.ended==nil)
g.wait=nil; g.step(); g.step(); assert(g.coop.hold==6,'his old line ended the wait')
g.hear('7',hosts(6,'p6',6)); g.step(); assert(g.coop.hold==nil and g.ended==nil)
-- back after the link, and no line of his in 60 s: the run ends.
g=playing(6); lose(g,5); back(g); for _=1,60 do g.step(1) end; assert(g.ended=='lost')
-- his_run_ended_meanwhile: won, lost, idle or another run.
local function after(line) local x=playing(19); lose(x,10); back(x); x.hear('7',line); x.step(); return x.ended,x.coop.hold end
local function hostline(state,run,w) return C.encodeHost({state=state,run=run,diff=2,wave=w or 20,players=1}) end
assert(after(hostline('win',3))=='won'); assert(after(hostline('end',3))=='lost')
assert(after(hostline('idle',0,0))=='lost'); assert(after(hostline('run',4,1))=='lost')
-- lost_in_19_back_in_20: held through the boss fight, the team's win is hers.
g=playing(19); lose(g,10); back(g); g.hear('7',hosts(20,'pb1',20)); g.step(); g.step()
assert(g.coop.hold==20 and g.joined==nil and g.ended==nil)
g.hear('7',hostline('win',3)); g.step(); assert(g.ended=='won')
-- held_when_lost: a late joiner who has not played stays held, also in the same wave.
g=game('guest'); g.run,g.arena=true,true; g.hear('7',hosts(5,'e',6)); g.step(); assert(g.coop.hold==6)
lose(g,5); back(g); g.hear('7',hosts(5,'e',6)); g.step(); assert(g.coop.hold==6 and g.ended==nil)
g.hear('7',hosts(6,'f',7)); g.step(); assert(g.joined[1]==7)
-- not_in_his_run: her own run is not held by a lost link.
g=game('guest'); g.run,g.arena,g.wave=true,true,3; lose(g,5); assert(g.coop.hold==nil and #g.files==0)
-- the_host_alone: his only guest drops out and comes back. The run keeps its number, the phases of the time between
-- count. The next run has a new number.
h=game('host'); h.kept='host'
h.run,h.arena,h.wave=true,true,4; h.hear('11',guest('run',1,4)); h.step(); h.coop.mark(22,'a')
h.linked=false; h.step(); h.coop.mark(22,'b'); for _=1,20 do h.step() end
h.linked=true; h.wave=5; h.step(1.1); h.step(); h.step() -- With no one linked SP reads the file once a second.
assert(h.coop.run==1 and h.coop.mk==2 and C.decode(h.out()).wave==5,h.out())
h.linked=false; h.step(); h.run=false; h.step(1.1); h.run=true; h.linked=true; h.step(1.1); h.step()
assert(h.coop.run==2 and h.coop.mk==0,'a new run keeps the old number')
-- the_win_waits_for_her: his only guest is away when he wins. He goes home. His line says win for C.WAIT_S, with the
-- run's number, difficulty and wave. Back in 45 s she has the team's win.
local function won_alone(away)
    local x=game('host'); x.kept='host'; x.coop.run=2
    x.run,x.arena,x.wave=true,true,20; x.hear('11',guest('run',3,20)); x.step(); x.hear('11',guest('run',3,20)); x.step()
    assert(x.coop.run==3 and x.coop.state=='run')
    if away then x.linked=false; x.step() end
    x.won=true; x.step(); x.step()
    x.run,x.won,x.arena,x.wave=false,nil,false,0; x.step(1.1)
    return x
end
for _,away in ipairs({true,false}) do
    h=won_alone(away); for _=1,30 do h.step(1.1) end
    h.linked=true; h.step(1.1); h.step(C.HEARTBEAT_S)
    local l=C.decode(h.out()); assert(l.state=='win' and l.run==3 and l.diff==2 and l.wave==20,h.out())
    assert(#h.notes==1,table.concat(h.notes,' / ')) -- PARTNER READY. Nothing of the won run at home.
    g=playing(19); lose(g,45); back(g); g.hear('7',h.out()); g.step(); assert(g.ended=='won','her team\'s win is lost')
    for _=1,30 do h.step(1.1) end
    l=C.decode(h.out()); assert(l.state=='idle' and l.run==0,h.out())
end
-- His next run ends it at once and has a new number.
h=won_alone(true); h.run=true; h.step(1.1); h.linked=true; h.step(1.1); h.step()
assert(h.coop.run==4 and C.decode(h.out()).state=='ask',h.out())
h=won_alone(false); h.run=true; h.step(); h.step(); assert(h.coop.run==4 and C.decode(h.out()).run==4,h.out())
-- The session is gone: nothing of it is kept.
h=won_alone(true); h.kept=nil; h.step(1.1); h.kept='host'; h.linked=true; h.step(1.1); h.step()
assert(C.decode(h.out()).state=='idle',h.out())
print('online/modes/sp/legacy/coop_guests_test ok')
