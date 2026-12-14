-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/tier.lua over fake files: closed, opened at 0 only with the story finished for 3 s, one tier up a
-- kill, the same key twice, a broken or unreadable file kept, a failed write, another save.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Tier=require('story.escalation.tier')
local files,key,now,finished,full,unread,said,logs={},'a',0,nil,false,false,{},{}
local function new()
    return Tier.new({save=function() return key end,
        read=function(k) if unread then return nil,true end return files[k] end,
        write=function(k,text) if full then return false end files[k]=text return true end,
        finished=function() return finished end,clock=function() return now end,
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end})
end
local t=new()
local function pass(s) now=now+(s or 0.25) t.tick() end
-- the line
for _,bad in ipairs({'','v1 tier=7 last=-','v1 tier=2','v2 tier=2 last=-','v1 tier=2 last=- x','v1 ti'}) do
    assert(Tier.parse(bad)==nil,bad)
end
local line='v1 tier=2 last=raidzW1t2@2026-12-13#1765650000\n'
assert(Tier.text(Tier.parse(line))==line and Tier.parse('v1 tier=0 last=-\r\n').last==nil)
assert(Tier.text({tier=0})=='v1 tier=0 last=-\n')
-- closed: no tier, a kill does nothing
pass(); assert(t.tier()==nil and t.beaten(3,'k')==nil and t.state()=='wait' and next(files)==nil)
local ok,why=t.open(); assert(ok==false and why=='wait')
finished=false; pass(); pass(2.9); assert(t.state()=='wait'); pass(0.1); assert(t.state()=='unfinished')
ok,why=t.open(); assert(not ok and why=='unfinished')
-- the answer counts once it stood 3 s; an unread pass starts the 3 s anew
finished=true; pass(); pass(2); finished=nil; pass(); finished=true; pass(); pass(2.9); assert(t.state()=='wait')
pass(0.2); assert(t.state()=='ready' and t.tier()==nil)
-- another save: the old answer does not stay
key='b'; assert(t.state()=='wait'); pass(); pass(2.9); assert(t.state()=='wait'); key='a'; pass(); pass(3)
-- a failed write opens nothing
full=true; ok,why=t.open(); assert(not ok and why=='unwritten' and t.tier()==nil); full=false
assert(t.open() and t.tier()==0 and files.a=='v1 tier=0 last=-\n')
ok,why=t.open(); assert(not ok and why=='open')
-- up by one only, the same key once, no raise at or below the tier
assert(t.beaten(5,'k1')==1 and files.a=='v1 tier=1 last=k1\n' and said[1]=='raised 1')
assert(t.beaten(5,'k1')==1 and t.beaten(1,'k2')==1 and #said==1 and files.a=='v1 tier=1 last=k1\n')
-- a failed raise: false, the tier stays, the retry with the same key raises it once; one log line
full=true; local n=#logs
assert(t.beaten(2,'k3')==false and t.beaten(2,'k3')==false and t.tier()==1 and #logs==n+1 and #said==1)
full=false; assert(t.beaten(2,'k3')==2 and t.beaten(2,'k3')==2 and #said==2)
-- a reload reads it back; 6 is the top
t=new(); assert(t.tier()==2 and select(2,t.state())==2)
for i=3,6 do assert(t.beaten(6,'g'..i)==i) end
assert(t.beaten(6,'g7')==6)
-- off a coop save: nothing
key=nil; assert(t.tier()==nil and t.beaten(6,'x')==nil and t.state()=='nosave')
ok,why=t.open(); assert(not ok and why=='nosave')
-- a file that does not parse: closed, kept and not read again
files.c='v1 tier=9 last=-\n'; key='c'; finished=true; pass(); pass(3)
ok,why=t.open(); assert(t.state()=='broken' and not ok and why=='broken' and t.beaten(1,'k')==nil)
assert(files.c=='v1 tier=9 last=-\n' and logs[#logs]:find('save c',1,true))
files.c='v1 tier=5 last=-\n'; pass(5); assert(t.state()=='broken' and t.tier()==nil)
-- a file that cannot be read now (another program holds it): closed and kept, a kill waits, one log line; read again
-- once a second until it opens
key=nil; pass(); unread=true; key='a'; n=#logs; pass(); pass(3); assert(t.state()=='broken' and not t.open())
assert(t.tier()==nil and t.beaten(6,'h')==false and #logs==n+1 and files.a=='v1 tier=6 last=g6\n')
files.a='v1 tier=2 last=-\n'; unread=false; pass(1); assert(t.tier()==2 and t.beaten(6,'h')==3)
-- or is gone: closed as without a file
key=nil; pass(); unread=true; key='d'; pass(); assert(t.beaten(1,'k')==false); unread=false; pass(1)
assert(t.beaten(1,'k')==nil and t.state()=='wait'); pass(3); assert(t.state()=='ready')
-- or opens and does not parse: never read again
key=nil; pass(); unread=true; key='c'; pass(); unread=false; files.c='v1 ti'; pass(1)
assert(t.state()=='broken' and t.beaten(1,'k')==nil); files.c='v1 tier=5 last=-\n'; pass(5); assert(t.tier()==nil)
-- a new game in the slot of an open save: closed once the story reads unfinished for 3 s, the file kept; a kill begun
-- before that ends as a closed one's. Not read or false for a moment (a load): open as the file says
files.e='v1 tier=4 last=-\n'; key=nil; pass(); key='e'; finished=nil; pass(); pass(5); assert(t.tier()==4)
finished=false; pass(); pass(2.9); assert(t.tier()==4 and t.state()=='open'); pass(0.1)
assert(t.tier()==nil and t.state()=='unfinished' and not t.open())
local after,closed=t.beaten(6,'n'); assert(after==nil and closed==true and files.e=='v1 tier=4 last=-\n')
finished=true; pass(); assert(t.tier()==4 and t.beaten(6,'n')==5)
print('escalation_tier_test ok')
