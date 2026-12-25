-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/wiring.lua through main.lua (fixture.lua): the missions page's Start in Online. No class: no_class.
-- A mission without a start in the native part's status line, or a native part without that line: no_instance, nothing
-- asked. One with a start: asked of the SBO server through story.escalation's start at the tier shown, its answer said;
-- another call running: wait. The framing line heard is the server's while story.escalation has the record, the local
-- file's while it does not.
-- Once the server started the run, story.replay's Online start of that mission is asked: it loads, or did not load.
-- Resume: the run's mission save when it is on this PC, else its mission's start again; Give up and Join the host
-- asked, no join of a mission without a start.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['story.adam'],tostring(M.off_modules['story.adam']))
local files,told={},{}
local starts='mission_starts=100000000010000\n' -- Missions 1 and 11.
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..starts end
M.link.read_file=function(n) return files[n] end
M.link.write_file=function(n,t) files[n]=t return true end
M.online=function() return true end
M.tell=function(f) told[#told+1]=f(W) end
local class=nil
M.classes={state=function() return class end}
local asked,answer,refuse={},nil,nil
local framing=nil
local played=0
local open_run,kept,invite,gave,joined=nil,false,nil,nil,nil
M.escalation={top=function() return 2 end,run=function() return open_run end,resumed=function() played=played+1 end,
    resumable=function() return kept end,
    invite=function() return invite end,
    giveup=function() if not open_run then return false,'no_run' end gave=open_run.run return true end,
    join=function() if not invite then return false,'no_invite' end joined=invite.run return true end,open=function() return true end,done_at=function() return false end,
    name=function() return nil end,framing=function() return framing end,
    mark_framing=function() framing=true end,
    start=function(i,t,done)
        if refuse then return false,refuse end
        asked[#asked+1]={i,t}
        answer=done
        return true
    end}
local function rows() return M.adam_page.rows(W) end
local function row(id) for _,r in ipairs(rows()) do if r.id==id then return r end end end
local p=W.adam.page
assert(row('mission1').select()==true)
local ok,why=row('start').select()
assert(ok==false and why==p.no_class,'no class')
class='vitalist'
assert(row('mission2').select()==true)
ok,why=row('start').select()
assert(ok==false and why==p.no_instance and #asked==0,'mission 2 has no start yet')
assert(row('mission1').select()==true)
local had=starts
starts=''
ok,why=row('start').select()
assert(ok==false and why==p.no_instance and #asked==0,'an older native part: no run opened')
starts=had
-- The enemies of a tier above Dawn need fight.tiers: after a fault of it, or with it off, no run is opened.
M.tiers={state=function() return {native='faulted'} end}
ok,why=row('start').select()
assert(ok==false and why==p.no_tier and #asked==0,tostring(why))
M.tiers={state=function() return {native='off'} end}
M.off_modules['fight.tiers']='a fault'
ok,why=row('start').select()
assert(ok==false and why==p.no_tier and #asked==0,tostring(why))
M.off_modules['fight.tiers']=nil
ok,why=row('start').select()
assert(ok==true and why==p.server.asked:format(1) and asked[1][1]==1 and asked[1][2]==2,tostring(why))
-- The run started: story.replay's Online start of that mission is asked; its refusal says it did not load.
local loads,load_ok,loaded=0,true,nil
local later=nil -- on() of a start asked: it reads her state from the server first.
M.story_replay.online=function(i,on)
    loads,loaded,later=loads+1,i,on
    return load_ok,not load_ok and 'no zone' or nil
end
local n=#told
answer('00000000000000aa')
assert(loads==1 and loaded==1 and #told==n,'nothing is said before the start is asked')
later(true,'asked')
assert(#told==n+1 and told[#told]==p.server.started:format(1,W.difficulty[2]),told[#told])
answer('00000000000000aa')
later(false,'the SBO server gave no state (http 0)')
assert(#told==n+2 and told[#told]==p.server.no_load:format(1,W.difficulty[2]),told[#told])
loads=1
load_ok=false
answer('00000000000000ab')
assert(loads==2 and #told==n+3 and told[#told]==p.server.no_load:format(1,W.difficulty[2]),told[#told])
n=#told
answer(nil) -- A refusal: story.escalation says it, nothing loads.
assert(loads==2 and #told==n)
refuse='wait'
ok,why=row('start').select()
assert(ok==false and why==p.server.wait)
refuse=nil
assert(row('mission11').select()==true and row('start').select()==true and asked[#asked][1]==11)
load_ok=true
answer('00000000000000ad')
later(true,'asked')
assert(loads==3 and loaded==11 and told[#told]==p.server.started:format(11,W.difficulty[2]),told[#told])
-- Mid-mission play: Resume plays the run's mission save when it is on this PC, else its mission's start again.
assert(row('resume')==nil and row('join')==nil,'no run, no invite: no such rows')
open_run={run='00000000000000ac',mission=9,tier=2}
local resumes,resumed=0,nil
-- Right after the login the copy of her run is not looked for yet: no start again, it would replace that copy.
kept,open_run.mission=nil,11
ok,why=row('resume').select()
assert(ok==false and why==p.server.wait and loads==3 and resumes==0,tostring(why))
kept,open_run.mission=false,9
M.story_replay.resume=function(i) resumes,resumed=resumes+1,i return true,'asked' end
ok,why=row('resume').select()
assert(ok and why==p.mid.restarted:format(9,W.difficulty[2]) and loads==4 and loaded==9 and resumes==0,tostring(why))
n=#told
later(true,'asked') assert(#told==n)
later(false,'no zone') assert(#told==n+1 and told[#told]==p.mid.no_resume:format(9),'its refusal comes as a notice')
load_ok=false
ok,why=row('resume').select()
assert(not ok and why==p.mid.no_resume:format(9) and #told==n+1)
load_ok=true
kept=true
M.tiers={state=function() return {native='faulted'} end}
ok,why=row('resume').select()
assert(ok==false and why==p.no_tier and resumes==0,tostring(why))
M.tiers={state=function() return {native='on'} end}
ok,why=row('resume').select()
assert(ok and why==p.mid.resumed:format(9,W.difficulty[2]) and resumes==1 and resumed==9,tostring(why))
assert(played==2,'the start again and the resume are told to the record, the refused ones not')
M.story_replay.resume=function() return false,'no zone' end
ok,why=row('resume').select()
assert(not ok and why==p.mid.no_resume:format(9))
ok,why=row('giveup').select()
assert(ok and why==p.mid.giveup_asked:format(9) and gave==open_run.run)
invite={run='00000000000000cc',mission=9,tier=3,host='76561198000000001'}
ok,why=row('join').select()
assert(ok==false and why==p.no_instance and joined==nil,'the host is ahead of this mod: not joined')
invite.mission=11
M.tiers={state=function() return {native='faulted'} end}
ok,why=row('join').select()
assert(ok==false and why==p.no_tier and joined==nil,'no enemies of the host\'s tier here: not joined')
invite.tier=1
ok,why=row('join').select()
assert(ok and joined==invite.run,'Dawn needs no tier')
M.tiers,invite.tier,joined={state=function() return {native='on'} end},3,nil
ok,why=row('join').select()
assert(ok and why==p.mid.join_asked:format(11) and joined==invite.run)
open_run,invite=nil,nil
-- The framing line: the server's when read, the file's otherwise.
framing=false
assert(M.adam.seen()==false)
framing=nil
files['sbo-adam-7656-online.txt']='framing=1\n'
assert(M.adam.seen()==true)
io.stdout:write('story.adam wiring_test ok\n')
