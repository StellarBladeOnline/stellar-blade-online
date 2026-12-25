-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/replay/commands.lua over a fake native part: sbo replay eidos7 is asked once the same slot came twice within
-- 10 s, with a notice each time. Each refusal asks nothing and forgets the first of the two. A mission's start on the
-- Online save with its number: only one the native part has a start for. The mission save's words (keep, keep off,
-- resume) and its status line read.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local W=require('ui.text').en
local asked,told,now,online,session,coop,state,answer={},{},100,false,false,true,nil,true
local zone,zone_number=nil,0
local saved=nil -- The status line's mission_save= line.
local starts=nil -- The digits of its mission_starts= line.
local fresh,read=true,nil -- Whether her state is asked of the server, and the answer to give.
local R=require('story.replay.commands').new({saved=function() return saved end,starts=function() return starts end,
    ask=function(line) return function() asked[#asked+1]=line; return answer,'said' end end,
    tell=function(build) told[#told+1]=build(W) end,clock=function() return now end,online=function() return online end,
    session=function() return session end,coop=function() return coop end,state=function() return state end,
    zone=function() return zone,zone_number end,
    fresh=function(on) if not fresh then return false,'another call runs' end read=on return true end})
local function says(want,ok,why) assert(ok==false and why:find(want,1,true),tostring(why)) end
-- Twice, then asked once; a third starts again.
local ok,why=R.eidos7('2')
says('again within 10 s',ok,why)
assert(why:find('replaces coop slot 5',1,true) and why:find('StellarBladeCoop04.sav',1,true) and #asked==0)
assert(#told==1 and told[1]==W.story_replay.again)
now=109
ok,why=R.eidos7('2')
assert(ok and #asked==1 and asked[1]=='replay eidos7 2' and told[2]==W.story_replay.asked,why)
says('again within 10 s',R.eidos7('2'))
-- Another slot, or over 10 s later: the first of two again.
says('again within 10 s',R.eidos7('0'))
now=119.5; says('again within 10 s',R.eidos7('0'))
assert(#asked==1)
now=120; assert(R.eidos7('0') and asked[2]=='replay eidos7 0')
-- What is no slot: the usage, or why slot 5 is none.
for _,bad in ipairs({{'5'},{'-1'},{'01'},{''},{'x'},{'1','now'}}) do says('Use: sbo replay eidos7 <0-3>',R.eidos7(table.unpack(bad))) end
says('is the one the replay save replaces',R.eidos7('4'))
-- Online, a session and the player's own saves, also between the two.
for _,case in ipairs({{'Online',function(v) online=v end},{'leave the session first',function(v) session=v end},
    {'your own saves',function(v) coop=not v end}}) do
    R.eidos7('1'); case[2](true)
    says(case[1],R.eidos7('1'))
    case[2](false)
    says('again within 10 s',R.eidos7('1')); now=now+11
end
assert(#asked==2)
-- The native part's refusal comes back as it is, with no notice of a write.
R.eidos7('3'); answer=false; local n=#told
ok,why=R.eidos7('3'); assert(ok==false and why=='said' and #told==n and #asked==3)
-- No slot: the status line, nothing asked.
assert(select(2,R.eidos7()):find('no status line yet',1,true))
state='replay=ready quest=off asks=0'
assert(select(2,R.eidos7())=='replay save: '..state and #asked==3)
-- A mission's start on the Online save: only there, only with the zone EVE stands in, its whole FName; no second word.
-- Her state is read from the server first, since the file the start is made from holds the last Play's. Without that
-- answer nothing starts.
local n=#asked
local went,word
local function on(...) went,word=... end
-- Asked, answered: what on() heard.
local RUN='5be07a91c3d2f460'
local function start(mission)
    went,word=nil,nil
    assert(R.online(mission,on,RUN)==true and went==nil)
    read(true)
    return went,word
end
zone=70123
says('not on the Online save',R.online(1))
online=true
-- Which missions have a start is the native part's word. One that says nothing (an older one) has none.
assert(R.has_start(1)==false)
says('mission 1 in Online: the native part has no start for it',R.online(1))
starts='100000000010000'
for i=0,16 do assert(R.has_start(i)==(i==1 or i==11),i) end
says('mission 9 in Online: the native part has no start for it',R.online(9))
says('mission 9 in Online: the native part has no start for it',R.resume(9))
zone=nil
says('the zone EVE stands in is not known',R.online(1))
assert(#asked==n and read==nil,'a start refused at once reads nothing')
zone=70123; answer=true
fresh=false says('another call runs',R.online(1,on,RUN)) fresh=true
says('a run not 16 hex digits',R.online(1,on))
assert(R.online(1,on,RUN)==true and #asked==n and went==nil,'nothing is asked before the state is there')
read(false,'the SBO server gave no state (http 0)')
assert(went==false and word:find('gave no state',1,true) and #asked==n)
assert(R.online(1,on,RUN)==true) zone=nil read(true) -- She left the zone while the server answered.
says('the zone EVE stands in is not known',went,word)
assert(#asked==n)
zone=70123
ok,why=start(1)
assert(ok==true and why=='said' and #asked==n+1 and asked[n+1]=='replay eidos7 online 70123 0 1 '..RUN,tostring(why))
zone_number=11
assert(start(11) and #asked==n+2 and asked[n+2]=='replay eidos7 online 70123 11 11 '..RUN)
answer=false
ok,why=start(1); assert(ok==false and why=='said' and #asked==n+3)
-- The mission save of an Online run: armed with the SBO server's step, off, resumed from the zone EVE stands in.
answer=true
n=#asked
assert(R.keep('00000000000000e1','5be07a91c3d2f460',4,11)==true)
assert(asked[n+1]=='replay eidos7 keep 00000000000000e1 5be07a91c3d2f460 4 11')
assert(R.keep_off()==true and asked[n+2]=='replay eidos7 keep off')
says('not 16 hex digits',R.keep('E1','5be07a91c3d2f460',4,1))
says('not 16 hex digits',R.keep('00000000000000e1','5be07a91c3d2f460',-1,1))
zone=nil; says('the zone EVE stands in is not known',R.resume(11))
zone=70123
assert(R.resume(11)==true and asked[n+3]=='replay eidos7 resume 70123 11 11')
online=false; says('not on the Online save',R.resume(11)); online=true
assert(#asked==n+3)
-- The mission_save= line read: nil before one, the run, its step, whether its copy resumes and whether its mission
-- plays.
assert(R.saved()==nil)
saved='mission_save=5be07a91c3d2f460 7 1 0'
local m=R.saved()
assert(m.run=='5be07a91c3d2f460' and m.step==7 and m.resumable==true and m.playing==false)
saved='mission_save=- 0 0 1'
m=R.saved()
assert(m.run==nil and m.step==0 and m.resumable==false and m.playing==true)
saved='mission_save=junk'
assert(R.saved()==nil)
print('story.replay_commands_test ok')
