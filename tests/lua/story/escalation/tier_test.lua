-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/tier.lua over fake files: tier 1 with no file and nothing written until there is something to keep,
-- the first story run counted, the missions seen not done and then done, the raise once 1 to 12 and one finale are (one ending is enough), a failed write, a
-- file of the raid rule, a file of 14 missions and one of 13 moved to the 15, a broken or unreadable file kept, another save, another New Game+ count, a new game in the slot
-- of a save with a file (the old file kept, two in a row, a story finished on Dawn, a count that has not stood 3 s), a
-- replay save that counts for the save it came from, also one of a save with no file.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Tier=require('story.escalation.tier')
local files,key,now,reads,full,unread,said,logs,wrote={},'a',0,nil,false,false,{},{},{}
local replay -- a replay save of save key is loaded
local count=1 -- the New Game+ count
local base=6 -- the difficulty tier the enemies fight at
local function write(name,text) if full then return false end files[name]=text wrote[#wrote+1]=text return true end
local function new()
    return Tier.new({save=function() return key,replay end,
        read=function(k) if unread then return nil,true end return files[k] end,
        write=write,keep=function(k,text) -- Never over an older one, as the wiring's: .old, then .old+ and so on.
            local name=k..'.old'
            while files[name] do name=name..'+' end
            files[name]=text
            return true
        end,
        cycle=function() return count end,
        low=function(tier) return base<tier end,missions=function() return reads end,clock=function() return now end,
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end})
end
local t=new()
local function pass(s) now=now+(s or 0.25) t.tick() end
local NONE,ALL=('0'):rep(15),('1'):rep(15)
local DONE,START=('2'):rep(15),'1'..('0'):rep(14) -- a finished save; a New Game+ that began
local function line(n,fresh,done,cycle)
    return 'v4 tier='..n..' cycle='..(cycle or 1)..' fresh='..fresh..' done='..done..'\n'
end
local function read(r) reads=r pass() pass(3) end -- a read that stands 3 s
-- the line
for _,bad in ipairs({'',line(0,NONE,NONE),line(7,NONE,NONE),'v2 tier=2 cycle=1 fresh='..NONE,line(2,NONE,NONE..'0'),
    line(2,'0','0'),line(2,NONE,'2'..NONE:sub(2)),line(2,NONE,NONE,'-'),'v2 tier=2 fresh='..NONE..' done='..NONE,
    'v5 tier=2 cycle=1 fresh='..NONE..' done='..NONE,'v3 tier=2 cycle=1 fresh='..NONE..' done='..NONE,'v2 tier=2 cycle=1 fresh='..NONE..' done='..NONE,
    'v4 tier=2 cycle=1 fresh=0'..NONE..' done=0'..NONE,
    'v1 tier=7 last=-','v1 tier=2','v1 ti'}) do
    assert(Tier.parse(bad)==nil,bad)
end
local text=line(2,'110000000000000','010000000000000',12)
local s,old=Tier.parse(text)
assert(Tier.text(s)==text and s.tier==2 and s.cycle==12 and not old and Tier.parse((text:gsub('\n','\r\n'))).done=='010000000000000')
s,old=Tier.parse('v1 tier=4 last=raidzW1t2@2026-12-13#1765650000\n')
assert(old==true and Tier.text(s)==line(1,NONE,NONE,0),'a file of the raid rule starts at tier 1')
-- no file: tier 1 from the first moment, story finished or not. Nothing is written while there is nothing to keep
assert(t.tier()==1 and t.state()=='open' and table.concat(t.missions(),' ')==('open '):rep(14)..'open' and t.open(1)==true and t.open(2)==false)
local ok
count=nil; read(START); pass(9); assert(next(files)==nil and t.missions()[1]=='open','no count: nothing counts')
count=3; read(NONE); pass(9); assert(next(files)==nil and t.tier()==1,'another count, no quest: nothing to keep')
read(DONE); pass(9); assert(next(files)==nil and #said==0,'a story done before it was seen not done: nothing')
-- the count counts once it stood 3 s; an unread pass starts the 3 s anew
count=0; reads=START; pass(); pass(2); count=nil; pass(); count=0; pass(); pass(2.9); assert(next(files)==nil)
-- the first story run (count 0) counts at tier 1: each mission not done is seen not done, then written
pass(0.2); assert(files.a==line(1,ALL,NONE,0) and t.missions()[1]=='fresh' and #said==0 and #wrote==1)
-- a New Game+: not done for 3 s makes each one fresh, the same answer all the while
count=1; pass(); pass(2.9); assert(files.a==line(1,ALL,NONE,0)); pass(0.1); assert(files.a==line(1,ALL,NONE))
assert(t.missions()[1]=='fresh' and #said==0)
-- done for 3 s: ticked, one notice. A read that is not there in between changes nothing
reads='21'..('0'):rep(13); pass(); reads=nil; pass(); pass(9); assert(files.a==line(1,ALL,NONE))
reads='21'..('0'):rep(13); pass(); pass(2.9); assert(files.a==line(1,ALL,NONE)); pass(0.1)
assert(files.a==line(1,ALL,'1'..('0'):rep(14)) and #said==1 and said[1]=='mission 1 1' and t.missions()[1]=='done')
pass(5); assert(#said==1 and #wrote==3,'written once')
-- another save with an open file: the read that still shows this save's missions goes to neither
files.b=line(3,ALL,NONE); key='b'; pass(); pass(1); assert(files.b==line(3,ALL,NONE))
reads=START; pass(); pass(5); assert(files.b==line(3,ALL,NONE) and t.tier()==3)
key='a'; reads='22'..('0'):rep(13); pass(); pass(2.9); key='b'; pass(0.1); key='a'; pass(0.1); pass(2.8)
assert(files.a==line(1,ALL,'1'..('0'):rep(14)),'the other save in between starts the 3 s anew')
pass(0.2); assert(files.a==line(1,ALL,'11'..('0'):rep(13)) and files.b==line(3,ALL,NONE) and said[2]=='mission 1 2')
-- a load cleared the quests: nothing counts without the first one
files.c=line(2,NONE,NONE); key='c'; read(NONE); assert(files.c==line(2,NONE,NONE)); key='a'
-- a failed write: nothing ticked, one log line, then ticked once
read('22'..('0'):rep(13)); full=true; local n=#logs
read('2220'..('0'):rep(11)); pass(); assert(#logs==n+1 and #said==2 and t.missions()[3]=='fresh')
full=false; pass(); assert(t.missions()[3]=='done' and said[3]=='mission 1 3' and #said==3); pass(5); assert(#said==3)
-- the last ones in the same second: all are written before the tier rises, then both lists are empty. The notice
-- counts the clears of 13
read(('2'):rep(11)..'1110'); assert(said[4]=='mission 1 11' and t.tier()==1)
n=#wrote; read(DONE)
assert(wrote[n+1]==line(1,ALL,ALL) and wrote[n+2]==line(2,NONE,NONE) and #wrote==n+2 and t.tier()==2)
assert(said[5]=='mission 1 13' and said[6]=='raised 2' and #said==6)
pass(9); assert(t.tier()==2 and files.a==line(2,NONE,NONE),'done at tier 1 is not done at tier 2')
-- the ticks written and the raise not (the game closed, or a failed write): raised later, with no read too
files.a=line(2,ALL,ALL); t=new(); reads=nil; full=true; pass(); pass(3); pass(); assert(t.tier()==2 and #said==6)
full=false; pass(); assert(t.tier()==3 and files.a==line(3,NONE,NONE) and said[7]=='raised 3' and #said==7)
-- tier 6 is the top: its lists stay full
files.a=line(6,ALL,'1'..('0'):rep(14)); t=new(); read(DONE); pass(9)
assert(t.tier()==6 and files.a==line(6,ALL,ALL) and said[8]=='mission 6 13' and #said==8)
read(START); assert(files.a==line(6,ALL,ALL) and select(2,t.state())==6)
-- a file of the raid rule: tier 1, the old file kept beside it first, once though the write fails, one log line each
files.d='v1 tier=5 last=k\n'; key='d'; reads=nil; pass(); assert(t.tier()==1 and t.state()=='open' and not files['d.old'])
full=true; pass(3); n=#logs; pass(); assert(files.d=='v1 tier=5 last=k\n' and t.tier()==1 and logs[n-1]:find('save d',1,true))
full=false; pass()
assert(files['d.old']=='v1 tier=5 last=k\n' and not files['d.old+'] and files.d==line(1,NONE,NONE) and #logs==n)
read(START); assert(files.d==line(1,ALL,NONE) and #logs==n)
-- a file of 14 missions: its marks go to the 15 (Quest_Epic_02 gives 1 to 3, Quest_Epic_06 5 to 7), nothing done
-- is lost. The old file is kept beside the new one first
local V2='v2 tier=3 cycle=1 fresh=11111111111111 done=01000001010000\n'
files.v=V2; key='v'; reads=nil; pass()
assert(t.tier()==3 and table.concat(t.missions(),' ',1,9)=='done done done fresh open open fresh done open' and files.v==V2)
pass(3); assert(files['v.old']==V2 and files.v==line(3,'111100110111111','111000010110000'))
-- a file of 13: Matrix 11 done is its three parts done. Seen not done, only its last part was
local V3='v3 tier=2 cycle=1 fresh=1111111111111 done=1111100000000\n'
files.v3=V3; key='v3'; reads=nil; pass()
assert(t.tier()==2 and t.missions()[7]=='done' and t.missions()[8]=='fresh' and files.v3==V3)
pass(3); assert(files['v3.old']==V3 and files.v3==line(2,ALL,'111111100000000'))
V3='v3 tier=2 cycle=1 fresh=1111100000000 done=1111000000000\n'
files.v3b=V3; key='v3b'; pass(); pass(3); assert(files.v3b==line(2,'111100100000000','111100000000000'),files.v3b)
-- off a coop save: nothing
key=nil; assert(t.tier()==nil and t.missions()==nil and t.state()=='nosave'); pass(5)
-- a file that does not parse: no tier, kept and not read again
files.e='v2 tier=9\n'; key='e'; read(START)
assert(t.state()=='broken' and t.tier()==nil and t.missions()==nil)
read(DONE); assert(files.e=='v2 tier=9\n' and logs[#logs]:find('save e',1,true))
files.e=line(5,NONE,NONE); pass(5); assert(t.state()=='broken' and t.tier()==nil)
-- a file that cannot be read now (another program holds it): no tier and kept, one log line; read again once a second
-- until it opens
key=nil; pass(); unread=true; key='a'; n=#logs; pass(); pass(3); assert(t.state()=='broken')
assert(t.tier()==nil and #logs==n+1 and files.a==line(6,ALL,ALL))
unread=false; pass(1); assert(t.tier()==6)
-- or is gone: tier 1 as without a file
key=nil; pass(); unread=true; key='f'; pass(); unread=false; pass(1); assert(t.state()=='open' and t.tier()==1)
-- or opens and does not parse: never read again
key=nil; pass(); unread=true; key='e'; pass(); unread=false; files.e='v2 ti'; pass(1)
assert(t.state()=='broken'); files.e=line(5,NONE,NONE); pass(5); assert(t.tier()==nil)
-- a new game in the slot of a save with a file: count 0, mission 1 held and not done without mission 3 (Quest_Epic_01
-- without 02), the file at tier 2 or more, with a count above 0 or with a mission after 1 done. Once all stood 3 s: tier
-- 1 again, the old file kept beside it first
local FIRST,TWO='1'..('0'):rep(14),'11'..('0'):rep(13)
for k,text in pairs({g=line(4,ALL,NONE),h=line(1,TWO,'01'..('0'):rep(13),0),i=line(1,NONE,NONE,2)}) do
    files[k]=text; key=nil; pass(); key=k; count=0; reads=START; pass(); pass(2.9)
    assert(files[k]==text and not files[k..'.old'] and t.tier()==(k=='g' and 4 or 1)); n=#logs; pass(0.1)
    assert(files[k..'.old']==text and files[k]==line(1,ALL,NONE,0) and t.tier()==1,k)
    assert(logs[n+1]:find('a new game on save '..k,1,true) and logs[n+2]:find('kept',1,true))
end
-- two in a row: the second old file is kept beside the first, which stays
key=nil; pass(); key='h'; read('22'..('1'):rep(13)); assert(files.h==line(1,ALL,TWO,0))
read(START); assert(files['h.old+']==line(1,ALL,TWO,0) and files['h.old']==line(1,TWO,'01'..('0'):rep(13),0))
assert(files.h==line(1,ALL,NONE,0))
-- not a new game: a first run whose mission 1 is not done yet, a New Game+, mission 1 done, a replay save
files.j=line(1,ALL,NONE,0); key='j'; read(START); assert(files.j==line(1,ALL,NONE,0) and not files['j.old'])
files.j=line(3,ALL,NONE); key=nil; pass(); key='j'; count=1; read(START); assert(files.j==line(3,ALL,NONE))
count=0; read('2'..('1'):rep(14)); assert(files.j==line(3,'0'..('1'):rep(14),NONE,0) and not files['j.old'])
replay=true; key=nil; pass(); key='j'; read(START); assert(t.tier()==3 and not files['j.old']); replay=nil
-- not a new game either: a load of a save past Abaddon fills the kills after the quests, so missions 1 and 2 read held
-- and not done for a while. Quest_Epic_02 is held then (mission 3): the file stays
files.w=line(2,ALL,('1'):rep(11)..'0110',0); key=nil; pass(); key='w'; count=0; read('111000000000000'); pass(9)
assert(files.w==line(2,ALL,('1'):rep(11)..'0110',0) and not files['w.old'] and t.tier()==2)
files.x=line(1,FIRST,FIRST,0); key=nil; pass(); key='x'; read(START); pass(9)
assert(files.x==line(1,ALL,FIRST,0) and not files['x.old'],'Abaddon alone done: maybe a save in Quest_Epic_01 past him')
-- no count: no step. It stands 3 s as the other reads do. The missions done stay over a change of it
n=#said; files.g=line(4,ALL,START,3); key=nil; pass(); key='g'; count=nil; read('22'..('0'):rep(13))
assert(files.g==line(4,ALL,START,3) and t.tier()==4)
count=4; pass(); pass(2.9); assert(files.g==line(4,ALL,START,3)); pass(0.1)
assert(files.g==line(4,'1011'..('1'):rep(11),START,4) and #said==n,'place 2 reads done: not seen not done in this one')
-- New Game+ again: each mission starts anew there. One begun without the story's end gives no tick for that end: the
-- game offers New Game+ on any save whose count is above 0
files.g=line(4,ALL,('1'):rep(12)..'000',4); key=nil; pass(); key='g'; count=5; read(START)
assert(files.g==line(4,ALL,('1'):rep(12)..'000',5) and t.tier()==4 and #said==n)
read(DONE); assert(t.tier()==5 and files.g==line(5,NONE,NONE,5) and said[n+1]=='mission 4 13')
-- a finished save put in the slot of one whose New Game+ had begun: nothing was played
files.g=line(2,ALL,NONE,5); key=nil; pass(); key='g'; count=1; n=#said; read(DONE); pass(9)
assert(files.g==line(2,NONE,NONE) and t.tier()==2 and #said==n)
-- a replay save: the file and the tier of the save it came from, though its own story reads unfinished. It holds
-- missions 1 to 3 (Eidos 7) once Quest_Epic_02 is held. What was seen not done in it stays in memory: the file changes
-- only with a mission done, without those marks. Its New Game+ count is not asked
count=0
files.r=line(2,NONE,NONE); key='r'; replay=true; reads=NONE
assert(t.tier()==2); pass(); pass(9); assert(files.r==line(2,NONE,NONE) and t.state()=='open' and t.missions()[1]=='open')
n=#said; read('111000000000000')
assert(files.r==line(2,NONE,NONE) and t.missions()[1]=='fresh' and t.missions()[3]=='fresh' and #said==n)
read('211100000000000'); assert(files.r==line(2,'100000000000000','100000000000000') and said[n+1]=='mission 2 1')
assert(t.missions()[2]=='fresh' and t.missions()[3]=='fresh' and t.missions()[4]=='open','marks of 2 and 3 in memory')
read('221100000000000'); assert(files.r==line(2,'110000000000000','110000000000000') and said[n+2]=='mission 2 2')
-- that save itself right after it, with no title seen between them: its reads start their 3 s anew
replay=nil; count=1; pass(); pass(2.9)
reads='111100000000000'; pass(); pass(3)
assert(files.r==line(2,ALL,'110000000000000'))
-- the same the other way round
files.r=line(2,NONE,NONE); key=nil; pass(); key='r'; reads='111000000000000'; pass(); pass(2); replay=true; pass(1); pass(2.8)
assert(t.missions()[1]=='open'); pass(0.2); assert(t.missions()[1]=='fresh' and files.r==line(2,NONE,NONE))
-- a replay left undone gives that save no tick, which holds the missions done
n=#said; replay=nil; read(DONE); pass(9); assert(files.r==line(2,NONE,NONE) and #said==n)
-- nor does a replay save whose missions were done before: that a New Game+ saw them not done counts there only
files.r=line(2,ALL,NONE); key=nil; pass(); key='r'; replay=true; read('222000000000000')
assert(files.r==line(2,ALL,NONE) and #said==n and t.missions()[1]=='open' and t.missions()[3]=='open')
assert(t.missions()[4]=='fresh')
replay=nil; read('12'..('0'):rep(13)); assert(files.r==line(2,ALL,'010000000000000') and #said==n+1)
-- a v1 file stays until a mission is done
replay=true; files.r='v1 tier=4 last=-\n'; key=nil; pass(); key='r'; read('111000000000000')
assert(files.r=='v1 tier=4 last=-\n' and t.missions()[1]=='fresh'); read('211000000000000')
assert(files['r.old']=='v1 tier=4 last=-\n' and files.r==line(1,'100000000000000','100000000000000',0))
-- the last mission done in a replay opens the next tier; the same replay then ticks nothing there
files.r=line(2,ALL,'110111111111111'); key=nil; pass(); key='r'; read('221000000000000'); read('222000000000000')
assert(t.tier()==3 and files.r==line(3,NONE,NONE)); pass(9); assert(files.r==line(3,NONE,NONE))
-- nothing counts before the replay save's world is read (no count)
count=nil; read('111000000000000'); assert(t.missions()[1]=='open'); count=1; pass(); pass(3)
assert(t.missions()[1]=='fresh')
-- a replay of a save with no file: tier 1. Its mission done writes that save's first file
key='q'; n=#said; read('111000000000000'); assert(t.tier()==1 and t.missions()[1]=='fresh' and not files.q)
read('211000000000000'); assert(files.q==line(1,'100000000000000','100000000000000',0) and said[n+1]=='mission 1 1')
files.p='v2 ti'; key='p'; pass(); assert(t.state()=='broken' and t.tier()==nil)
-- the enemies fight below the tier (a guest of a host with a lower one, or no group of world tiers runs): a mission done
-- there is not ticked. Neither after it. One not done yet is seen again once they are at the tier
replay=nil; count=1; files.l=line(5,ALL,START); key='l'; read('21'..('0'):rep(13)); n,wrote=#said,{}
base=0; pass(); pass(2.9); assert(files.l==line(5,ALL,START)); pass(0.1); assert(files.l==line(5,START,START))
assert(logs[#logs]:find('below tier 5',1,true),logs[#logs]); ok=#logs
read('22'..('0'):rep(13)); pass(9); assert(files.l==line(5,START,START) and #wrote==1 and #logs==ok and t.tier()==5)
base=4; pass(9); assert(files.l==line(5,START,START),'a lower tier is not this one')
base=5; pass(); assert(files.l==line(5,'10'..('1'):rep(13),START)); pass(9); assert(#said==n and t.missions()[2]=='open')
read('222'..('0'):rep(12)); assert(files.l==line(5,'10'..('1'):rep(13),'101'..('0'):rep(12)) and said[n+1]=='mission 5 2')
-- a short stop (a shop of Survival Protocol) takes no tick of a mission done just before it
reads='2222'..('0'):rep(11); pass(); pass(1); base=0; pass(2); assert(said[n+2]=='mission 5 3'); base=5; pass()
assert(files.l==line(5,'10'..('1'):rep(13),'1011'..('0'):rep(11)))
-- all done and the raise not written: it waits for nothing but the tier
files.l=line(5,ALL,ALL); key=nil; pass(); key='l'; base=0; read(DONE); assert(t.tier()==5); base=6; pass(); assert(t.tier()==6)
-- a new game in the slot of a save whose story was finished on Dawn, before its New Game+: tier 2, count 0, nothing
-- done there. Each read stands 3 s: a New Game+ count that reads 0 now is no new game before that
replay=nil; base=6; count=0; files.k=line(2,NONE,NONE,0); key=nil; pass(); key='k'; read(DONE); assert(t.tier()==2)
reads=START; pass(); pass(2.9); assert(files.k==line(2,NONE,NONE,0) and not files['k.old']); pass(0.2)
assert(files['k.old']==line(2,NONE,NONE,0) and files.k==line(1,ALL,NONE,0) and t.tier()==1)
files.m=line(2,ALL,NONE); key=nil; pass(); key='m'; count=1; read(START); assert(files.m==line(2,ALL,NONE))
count=0; pass(); pass(2.9); assert(files.m==line(2,ALL,NONE) and not files['m.old'] and t.tier()==2); pass(0.2)
assert(files['m.old']==line(2,ALL,NONE) and t.tier()==1)
-- the exports: the current tier's own marks, a tier below it cleared (the v4 file keeps the current tier's only), one
-- above it none. Mission i opens once mission i-1 was done at any tier, the finales once mission 12 was
files.n=line(3,ALL,'000100000000000'); key=nil; pass(); key='n'
assert(t.top()==3 and t.done_at(4,3) and not t.done_at(1,3) and t.done_at(1,2) and t.done_at(15,1) and not t.done_at(4,4))
assert(t.ever_done(15) and t.open(15) and t.done_at(1,7)==nil)
files.o=line(1,ALL,'001000000000000'); key='o'
assert(t.top()==1 and t.ever_done(3) and not t.ever_done(4) and t.open(1) and t.open(3) and t.open(4))
local shut,why=t.open(5); assert(shut==false and why=='previous' and t.open(13)==false)
key=nil; assert(t.top()==nil and t.open(1)==nil and t.done_at(1,1)==nil and t.ever_done(1)==nil)
print('escalation_tier_test ok')
