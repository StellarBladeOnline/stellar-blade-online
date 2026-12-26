-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/coop.lua, the relay of SP's lines, over a fake Link and in-memory files: SP's out file to mode line
-- sp (the first read sends none, each later line once in seq order, 2 a pass, a bad line dropped, nothing while no one
-- is linked, the .tmp while the file is missing, SP's seq kept while neither is there, SP's seq starting over, no out
-- file at the first pass); mode line sp to sbo-sp-link-in.txt (the link line, a seq that goes on after the old
-- file's, the newest 64, link=down at the first pass, at the session's end and at sbo off, a failed write tried
-- again); the host's offer on mode word spoffer (every 2 s, who it names, when it stops) and the guest's start and her
-- answers on spstate; no session request of its own (the Coop session is SBO's). The lines here are made up.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local C=require('online.modes.sp.coop')

local disk={}
local fail_write=false
local files={
    read=function(p) if disk[p] then return disk[p] end return nil,p..': No such file or directory',2 end,
    write=function(p,text) if fail_write then return false end disk[p]=text return true end,
    remove=function(p) if disk[p] then disk[p]=nil return true end return nil,p..': No such file or directory',2 end,
    rename=function(a,b) if not disk[a] then return nil,'no file',2 end disk[b],disk[a]=disk[a],nil return true end,
}
local IN,OUT='SBO\\sbo-sp-link-in.txt','SP\\sbo-link-out.txt'
local function lines(text)
    local t={}
    for l in tostring(text or ''):gmatch('[^\n]+') do t[#t+1]=l end
    return t
end
local function out(from,to)
    local t={}
    for n=from,to do t[#t+1]=n..'|g sp line '..n end
    disk[OUT]=table.concat(t,'\n')..'\n'
end

local L={_mode='none',_linked=false,_reqs={},_sent={},_inbox={},_refuse=false}
function L.mode() return L._mode end
function L.friend() return L._linked and 'Ada' or nil,L._linked end
function L.loopback() return false end
-- The Coop session's host: '7' on a guest (every heard line comes from '7'), us ('1') on the host.
function L.host()
    if L._mode=='guest' then return {id=L._host or '7'} elseif L._mode=='host' then return {id='1'} end
end
function L.members() return L._members or {} end
function L.changes() return {} end
function L.request(word) L._reqs[#L._reqs+1]=word return true end
function L.mode_line(word,text)
    if L._refuse then return false end
    L._sent[#L._sent+1]=word..' '..text
    return true
end
function L.take_mode(word)
    local t=L._inbox[word] or {}
    L._inbox[word]=nil
    return t
end
local function hear(word,text,from)
    L._inbox[word]=L._inbox[word] or {}
    table.insert(L._inbox[word],{from=from or '7',text=text})
end

local V=require('online.modes.sp.legacy.coop').VERSION
local trip={phase='idle'}
local starts,backs={},0
local refuse=nil -- The next starts are refused with this.
local closed=nil -- ready() refuses with this: a locked tier, an unpaid result.
local run={
    ready=function() if closed then return false,closed end return true end,
    start=function(tier,role,_,party,guest)
        starts[#starts+1]=tier..' '..role..(party and ' '..party or '')..(guest and ' with '..guest or '')
        if role=='solo' and L._mode~='none' then return false,'solo only' end
        if refuse then return false,refuse end
        trip={phase='start',tier=tier,run='R'..tier,role=role,party=party or 'R'..tier,guest=guest}
        return true,'started'
    end,
    back=function() backs=backs+1 trip={phase='idle'} return true end,
    state=function() return trip end,
}
local logs={}
local invites,asked=nil,{} -- Online's server: its answer for each guest (true, false, nil while it is asked); the asks.
local off=false
local afters=0
local function has(text)
    local n=0
    for _,l in ipairs(logs) do if l:find(text,1,true) then n=n+1 end end
    return n>0 and n
end
-- The old session's in file: linked as host, seq up to 7. A crash left it.
disk[IN]='link=up role=host\n5|h sp old 5\n6|h sp old 6\n7|h sp old 7\n'
out(1,3) -- SP's lines from before this Lua load.
local said={} -- The on-screen lines (o.tell), built over made-up words.
local R=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,off=function() return off end,
    log=function(m) logs[#logs+1]=m end,after=function() afters=afters+1 end,
    me=function() return '1' end,
    invites=function() return invites~=nil end,
    invite=function(run,id) asked[#asked+1]=run..' '..id return invites[id] end,
    tell=function(build) said[#said+1]=build({sp={start={wait='WAIT',wait_theater='THEATER',wait_photo='PHOTO',
        version='VERSION',over='OVER',next='NEXT',first='FIRST',not_open='NOT OPEN'}}}) end,
    online=function() return true end})
-- n passes. offers(): the offers sent so far.
local function pass(n) for _=1,n do R.tick() end end
local function offers()
    local t={}
    for _,l in ipairs(L._sent) do t[#t+1]=l:match('^spoffer (.+)$') end
    return t
end
local function wave(run,n,state) disk['SP\\sbo-wave.txt']=string.format('run=%s wave=%d seq=1 state=%s\n',run,n,state) end

-- First pass: link=down, the old lines kept, nothing of SP's old lines sent.
R.tick()
local f=lines(disk[IN])
assert(f[1]=='link=down role=none n=1' and f[#f]=='7|h sp old 7' and #f==4,disk[IN])
assert(#L._sent==0 and afters==1)
-- Lines SP writes while no one is linked are not sent, not even later.
out(1,4); R.tick()
assert(#L._sent==0)
-- The session: link=up role=guest. The host's sp line goes on at seq 8 with his SteamID.
L._mode,L._linked='guest',true
hear('sp','h sp hello')
R.tick()
f=lines(disk[IN])
assert(f[1]=='link=up role=guest n=2' and f[#f]=='8|7|h sp hello',disk[IN])
-- SP's new lines go once, in seq order. A line not h/g, with a byte the link refuses, or too long, is dropped and
-- logged.
disk[OUT]='4|g sp line 4\n9|g sp line 9\n5|g sp line 5\n6|x not ours\n7|g sp \1bad\n8|g '..('a'):rep(C.MAX)..'\n'
R.tick()
assert(#L._sent==2 and L._sent[1]=='sp g sp line 5' and L._sent[2]=='sp g sp line 9',table.concat(L._sent,','))
assert(has('SP line 6 not sent') and has('SP line 7 not sent') and has('SP line 8 not sent'),table.concat(logs,'\n'))
R.tick()
assert(#L._sent==2)
-- 2 a pass at most; the rest at the next passes.
out(1,14)
R.tick(); assert(#L._sent==4 and L._sent[4]=='sp g sp line 11',tostring(L._sent[4]))
R.tick(); assert(#L._sent==6 and L._sent[6]=='sp g sp line 13',tostring(L._sent[6]))
R.tick(); R.tick(); assert(#L._sent==7 and L._sent[7]=='sp g sp line 14',tostring(L._sent[7]))
-- A refused send is tried again at the next pass.
out(1,15); L._refuse=true; R.tick()
assert(#L._sent==7)
L._refuse=false; R.tick()
assert(#L._sent==8 and L._sent[8]=='sp g sp line 15')
-- While SP renames, its .tmp is read.
disk[OUT..'.tmp'],disk[OUT]='16|g sp line 16\n',nil
R.tick()
assert(L._sent[9]=='sp g sp line 16',tostring(L._sent[9]))
disk[OUT..'.tmp']=nil
-- A read between SP's remove and rename finds neither file: SP's seq is kept. Only the next new line goes.
R.tick()
out(1,17); R.tick()
assert(#L._sent==10 and L._sent[10]=='sp g sp line 17',table.concat(L._sent,','))
-- SP's seq starts over: every line of its file counts.
disk[OUT]='1|g sp again\n'
R.tick()
assert(L._sent[11]=='sp g sp again',tostring(L._sent[11]))
-- The in file keeps the newest 64, seq rising.
for n=1,70 do hear('sp','h sp n '..n) end
R.tick()
f=lines(disk[IN])
assert(#f==65 and f[2]=='15|7|h sp n 7' and f[65]=='78|7|h sp n 70',f[2]..' '..f[65])
-- A failed write is tried again at the next pass, logged once.
fail_write=true; hear('sp','h sp kept'); R.tick(); R.tick()
assert(not disk[IN]:find('kept') and has('not written')==1)
fail_write=false; R.tick()
assert(disk[IN]:find('79|7|h sp kept',1,true),disk[IN])
-- The session ends: link=down. A partner's line with no one linked is dropped.
L._mode,L._linked='none',false
hear('sp','h sp late')
R.tick()
f=lines(disk[IN])
assert(f[1]=='link=down role=none n=1' and not disk[IN]:find('late'),disk[IN])

-- The start: solo with no session, the host's with a guest linked, refused for a guest.
local ok,why=R.start(2)
assert(ok and starts[1]=='2 solo')
trip={phase='idle'}
L._mode,L._linked,L._members='host',true,{{id='11',linked=true}}
R.tick()
ok,why=R.start(3)
assert(ok and starts[2]=='3 host with 11',why)
pass(20)
assert(#offers()==0,'not offered before SB entered the run')
-- offer_repeats: the guest's name goes at once and again every C.EVERY passes, with SP's version, the tier, the run and
-- the wave.
trip.phase='run'
R.tick()
assert(L._sent[#L._sent]=='spoffer '..V..' 3 R3 0 11',L._sent[#L._sent])
pass(C.EVERY-1); assert(#offers()==1)
wave('R3',4,'run')
R.tick(); assert(#offers()==2 and offers()[2]==V..' 3 R3 4 11',offers()[2])
-- A host start that ends before the run offers nothing.
local sent=#offers()
trip={phase='idle'}
ok=R.start(4)
assert(ok)
trip={phase='idle'}
pass(10)
assert(#offers()==sent)
L._mode='guest'
local n=#starts
ok,why=R.start(5)
assert(not ok and why:find('host starts') and #starts==n,why)
-- The guest hears an offer that names her: her own run, role guest. One that names someone else, a bad line or one heard
-- as host starts nothing.
disk['SP\\sbo-wave.txt']=nil
hear('spoffer',V..' 6 R6 0 11,12'); R.tick()
assert(#starts==n,'an offer for others started a run')
hear('spoffer',V..' 6 R6 3 11,1'); R.tick()
assert(starts[#starts]=='6 guest R6' and has('the host offers tier 6 (run R6, wave 3)'),table.concat(logs,'\n'))
hear('spoffer',V..' 6 R6 3 1'); R.tick()
n=#starts
assert(starts[n-1]~='6 guest R6','a repeated offer started a second run')
-- A tier no run has and a line of another shape.
trip={phase='idle'}
hear('spoffer',V..' 7 R7 0 1'); hear('spoffer','x'); R.tick()
assert(#starts==n and has('not read'))
L._mode='host'
hear('spoffer',V..' 2 R2 0 1'); R.tick()
assert(#starts==n and has('SP offer line from 7 refused: only the host'),table.concat(logs,'\n'))
-- host_only_offer: on a guest, an offer or an h line from a member who is not her host is refused and logged once; a g
-- line from that member still goes to SP.
L._mode,L._linked,L._host='guest',true,'9'
hear('spoffer',V..' 3 F3 0 1'); hear('spoffer',V..' 3 F3 0 1'); hear('sp','h sp forged'); hear('sp','g sp fine'); R.tick()
assert(#starts==n and has('SP offer line from 7 refused')==1 and has('SP host line from 7 refused')==1,
    table.concat(logs,'\n'))
assert(not disk[IN]:find('forged') and disk[IN]:find('|7|g sp fine',1,true),disk[IN])
L._host=nil
hear('spoffer',V..' 3 F3 0 1'); R.tick()
assert(starts[#starts]=='3 guest F3',tostring(starts[#starts]))
n=#starts
L._mode='host'

-- start_from_normal_session: a host session opened by the normal session path (sbo host's line), one guest linked:
-- the run is offered once SB's entry returned 1. In a match lobby (link.match()) the start is refused.
trip={phase='idle'}
L._mode,L._linked,L._members='none',false,nil
R.tick()
assert(L.request('host public 4'))
L._mode,L._linked,L._members='host',true,{{id='11',linked=true}}
R.tick()
n=#starts
ok,why=R.start(2)
-- The host's start names the linked guest's SteamID (Online's start route lists her for the join; run.lua leaves it
-- out of a Coop run).
assert(ok and starts[#starts]=='2 host with 11',tostring(starts[#starts]))
trip.phase='run'
R.tick()
assert(L._sent[#L._sent]=='spoffer '..V..' 2 R2 0 11',L._sent[#L._sent])
trip={phase='idle'}
R.tick()
L.match=function() return {state='open',mode='race'} end
n=#starts
ok,why=R.start(2)
assert(not ok and why:find('match lobby') and #starts==n,why)
L.match=nil

-- two_guests_one_starts: with C.CAP 2 the start goes with two guests linked. The offer names the first one only.
L._members={{id='11',linked=true},{id='22',linked=true},{id='33',linked=true}}
trip={phase='idle'}
R.tick()
assert(R.start(3) and starts[#starts]=='3 host with 11')
trip.phase='run'
pass(3*C.EVERY)
for _,o in ipairs({table.unpack(offers(),#offers()-2)}) do assert(o==V..' 3 R3 0 11',o) end
-- She is on her way, then waits: named still. In the run: her place is taken, no one is named.
local function names() -- The next offer's names, '' for none.
    local before=#offers()
    pass(C.EVERY)
    local t=offers()
    assert(#t<=before+1,'more than one offer in '..C.EVERY..' passes')
    return #t>before and t[#t]:match('(%S+)$') or ''
end
hear('spstate','R3 coming','11'); assert(names()=='11')
hear('spstate','R3 wait theater','11'); assert(names()=='11')
hear('spstate','R3 hold','11'); assert(names()=='')
hear('spstate','R3 play','11'); assert(names()=='')
hear('spstate','R3 away','11'); assert(names()=='')
assert(has('guest 11: R3 wait theater'),table.concat(logs,'\n'))
-- Only her own word counts, for this run, and only a word of the list.
hear('spstate','R2 no','11'); hear('spstate','R3 asleep','11'); hear('spstate','R3 no','44'); assert(names()=='')
-- She is out: the next one gets the place. The one who said no is not asked again.
hear('spstate','R3 no','11'); assert(names()=='22')
hear('spstate','R3 no version','22'); assert(names()=='33')
hear('spstate','R3 no','33'); assert(names()=='')
-- One who links again is asked anew. The one on her way keeps her turn before an earlier member.
L._members={{id='11',linked=true},{id='22',linked=true}}; names()
L._members={{id='11',linked=true},{id='22',linked=true},{id='33',linked=true}}
assert(names()=='33')
hear('spstate','R3 coming','33')
L._members={{id='22',linked=true},{id='33',linked=true}}; names()
L._members={{id='11',linked=true},{id='22',linked=true},{id='33',linked=true}}
assert(names()=='33')
-- A silent or lost member is not named.
L._members={{id='11',linked=true},{id='22',linked=true},{id='33',linked=true,lost=true}}
assert(names()=='11')
-- cap_three: with a cap of 3 two are named, then the one place left.
C.CAP=3
L._members={{id='11',linked=true},{id='22',linked=true},{id='33',linked=true}}
trip={phase='run',tier=3,run='R8'}
assert(names()=='11,22')
hear('spstate','R8 play','22'); assert(names()=='11')
C.CAP=2
-- door_closes: offered in wave C.LAST_JOIN, not from the next one, nor after SP's result (the phase is run still).
trip={phase='run',tier=3,run='R9'}
wave('R9',C.LAST_JOIN,'run'); assert(names()=='11')
wave('R9',C.LAST_JOIN+1,'run'); assert(names()=='')
wave('R9',5,'run'); assert(names()=='11')
wave('R9',5,'end'); assert(names()=='')
wave('R3',19,'end'); assert(names()=='11','the wave file of an earlier run closed the door')
-- online_listed_guest: in Online the server knows the guest the start named, no other.
trip={phase='run',tier=3,run='sp-4',online=true,guest='22'}
assert(names()=='22')
hear('spstate','sp-4 no','22'); assert(names()=='')
trip={phase='run',tier=3,run='sp-5',online=true}
assert(names()=='')
-- online_invites: a server with invites is asked for each guest a place is free for. She is offered the run after its
-- yes only. One it is still asked about keeps the place. One it never lets in leaves it to the next. The start names
-- no guest then.
invites={}
trip={phase='run',tier=3,run='sp-6',online=true}
assert(names()=='' and asked[#asked]=='sp-6 11',tostring(asked[#asked]))
for _,a in ipairs(asked) do assert(a=='sp-6 11','a guest without a place was invited: '..a) end
invites['11']=true; assert(names()=='11')
invites['11']=false; assert(names()=='' and asked[#asked]=='sp-6 22')
invites['22']=true; assert(names()=='22')
hear('spstate','sp-6 play','22'); names()
local before_asks=#asked; assert(names()=='' and #asked==before_asks,'invited with no place free')
trip={phase='idle'}
assert(R.start(3) and starts[#starts]=='3 host',starts[#starts])
invites=nil
trip={phase='run',tier=3,run='R10'}
assert(names()=='11','a Coop run asks no server')
trip={phase='idle'}
disk['SP\\sbo-wave.txt']=nil
L._members=nil
pass(C.SILENT)

-- The guest's half. states(): her spstate lines so far.
local function states()
    local t={}
    for _,l in ipairs(L._sent) do t[#t+1]=l:match('^spstate (.+)$') end
    return t
end
local function last() local t=states() return t[#t] end
L._mode,L._linked='guest',true
R.tick()
said={}
n=#starts
-- guest_words: each change once: on her way, why she waits (on screen once a reason), held, in the run, out.
hear('spoffer',V..' 2 G1 0 1'); pass(2)
assert(#starts==n+1 and last()=='G1 coming',last())
local count=#states()
pass(3); assert(#states()==count)
trip.wait='theater'; pass(2); assert(last()=='G1 wait theater' and said[#said]=='THEATER')
trip.wait='logic'; pass(2); assert(last()=='G1 wait logic' and said[#said]=='WAIT')
trip.wait='theater'; pass(2); assert(#said==2,table.concat(said,' '))
trip.wait='server'; pass(2); assert(last()=='G1 wait server' and #said==2)
trip.wait,trip.phase=nil,'run'; pass(2); assert(last()=='G1 coming')
wave('R2',5,'hold'); pass(2); assert(last()=='G1 hold',last())
wave('R2',6,'run'); pass(2); assert(last()=='G1 play')
-- A host who names a guest in the run has not heard her: she says it again.
count=#states(); hear('spoffer',V..' 2 G1 6 1'); pass(2)
assert(#states()==count+1 and last()=='G1 play' and #starts==n+1)
wave('R2',6,'end'); pass(2); assert(last()=='G1 no')
trip={phase='idle'}; pass(2)
assert(#said==2,'SP\'s own screens end a run she played')
-- left_run_not_taken_again: a later offer of that run starts nothing. It is told once and the host hears no again.
count=#states()
hear('spoffer',V..' 2 G1 7 1'); pass(2); hear('spoffer',V..' 2 G1 7 1'); pass(2)
assert(#starts==n+1 and #said==3 and said[3]=='OVER' and #states()==count+2 and last()=='G1 no')
-- silent_host: she waits and no offer names her for C.SILENT passes: her trip ends. An offer starts the count again.
hear('spoffer',V..' 2 G2 0 1'); R.tick()
trip.wait='theater'
pass(C.SILENT-2); hear('spoffer',V..' 2 G2 0 1'); pass(C.SILENT-1)
assert(backs==0 and trip.phase=='start')
pass(3); assert(backs==1 and trip.phase=='idle' and last()=='G2 no' and said[#said]=='OVER',last())
-- ended_trip_is_over: the offer of the pass after a trip's end (a refusal that does not pass) starts no second one.
hear('spoffer',V..' 2 G3 0 1'); pass(2)
n=#starts
trip={phase='idle'}
hear('spoffer',V..' 2 G3 0 1'); pass(2)
assert(#starts==n and last()=='G3 no')
-- other_version: one notice, the answer no, no start.
local before=#said
hear('spoffer','019 2 G4 0 1'); pass(2); hear('spoffer','019 2 G4 0 1'); pass(2)
assert(#starts==n and #said==before+1 and said[#said]=='VERSION' and last()=='G4 no')
hear('spoffer','019 2 G5 0 11'); pass(2)
assert(#said==before+1 and last()=='G4 no','another guest\'s offer was answered')
-- refused_start: her own start refused (Night Operation runs): tried again C.AGAIN passes later, told once.
refuse='busy'
hear('spoffer',V..' 2 G6 0 1'); pass(2)
assert(#starts==n+1 and said[#said]=='WAIT' and trip.phase=='idle')
hear('spoffer',V..' 2 G6 0 1'); pass(2); assert(#starts==n+1)
refuse=nil
pass(C.AGAIN); hear('spoffer',V..' 2 G6 0 1'); pass(2)
assert(#starts==n+2 and trip.phase=='start' and last()=='G6 coming')
-- pause_is_away: SP's away=1 (her pause menu open for over 30 s) is her word until it goes.
trip.phase='run'
disk['SP\\sbo-wave.txt']='run=R2 wave=6 seq=1 state=run joined=1 away=1\n'
pass(2); assert(last()=='G6 away',last())
wave('R2',6,'run'); pass(2); assert(last()=='G6 play')
-- back_after_a_loss: the host dropped her word with the link. She says it again. His spnext to her, sent before he read
-- it, shows no notice in her own run.
do
    local k,told=#states(),#said
    pass(4); assert(#states()==k)
    L._linked=false; pass(2); L._linked=true; pass(2)
    assert(#states()==k+1 and last()=='G6 play','her word is not said again')
    hear('spnext','G6 1'); pass(2); assert(#states()==k+2 and #said==told,'she reads that she waits for the next run')
end
-- closed_door_word: a run with no place for her is told once.
trip={phase='idle'}; pass(1)
before=#said
hear('spnext','G7 11,1'); hear('spnext','G7 1'); hear('spnext','G8 11'); hear('spnext','G9 1','9'); pass(2)
assert(#said==before+1 and said[#said]=='NEXT',table.concat(said,' '))
disk['SP\\sbo-wave.txt']=nil

-- who_can_join: the host's half. nexts(): the spnext lines so far.
local function nexts()
    local t={}
    for _,l in ipairs(L._sent) do t[#t+1]=l:match('^spnext (.+)$') end
    return t
end
local function idle(mode,members)
    trip={phase='idle'}
    L._mode,L._linked,L._members=mode,members~=nil,members
    pass(2)
end
idle('none')
-- The menu's row: her last choice is kept in a file. Without one friends while we host, else me. No Anyone.
assert(C.PUBLIC==false and table.concat(C.choices(),' ')=='me friends')
disk['SBO\\'..C.WHO]=nil
assert(R.who()=='me')
idle('host'); assert(R.who()=='friends')
R.step_who(1); assert(R.who()=='me' and disk['SBO\\'..C.WHO]=='me\n')
R.step_who(-1); assert(R.who()=='friends')
idle('none'); assert(R.who()=='friends')
local function reload(text)
    disk['SBO\\'..C.WHO]=text
    return C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function() end}).who()
end
assert(reload('friends\n')=='friends' and reload('public\n')=='me' and reload('x')=='me')
-- public_is_off: no such run, no request, nothing in the list, no one let in.
local asks=#L._reqs
n=#starts
ok,why=R.start(2,'public')
assert(not ok and why:find('me or friends') and #starts==n and #L._reqs==asks,why)
-- only_me: with no session a solo run. In a session the host's run, offered to no one, with no guest named.
assert(R.start(2,'me') and starts[#starts]=='2 solo' and #L._reqs==asks)
idle('host',{{id='11',linked=true}})
assert(R.start(2,'me') and starts[#starts]=='2 host',starts[#starts])
trip.phase='run'
sent=#offers(); local told=#nexts(); pass(3*C.EVERY)
assert(#offers()==sent and not R.open() and #nexts()==told)
-- SP reads no one linked in it, so it waits for no partner. Its lines stay here. The guest's go nowhere.
assert(lines(disk[IN])[1]=='link=down role=host n=1' and R.n()==1,lines(disk[IN])[1])
do
    local k=#L._sent
    disk[OUT]='900|h sp alone\n'; hear('sp','g sp to a run for him alone','11'); pass(3)
    assert(#L._sent==k and not disk[IN]:find('alone\n'),L._sent[#L._sent])
end
-- The next run has a word of its own.
idle('host',{{id='11',linked=true}})
assert(lines(disk[IN])[1]=='link=up role=host n=2',lines(disk[IN])[1])
assert(R.start(2,'friends') and starts[#starts]=='2 host with 11')
trip.phase='run'; pass(C.EVERY); assert(#offers()>sent and R.open() and not R.public())
-- friends_opens_a_session: with none open the run waits for it. A refusal comes before the session opens. The server
-- takes invites.
idle('none')
invites={}
closed='tier 2 is locked'; ok,why=R.start(2,'friends')
assert(not ok and why==closed and #L._reqs==asks)
closed=nil; n=#starts
assert(R.start(2,'friends') and L._reqs[#L._reqs]=='host friends '..C.CAP and #starts==n)
ok=R.start(2,'friends'); assert(not ok)
pass(5); assert(#starts==n)
L._mode='host'; pass(2)
assert(#starts==n+1 and starts[#starts]=='2 host')
trip.phase='run'; pass(1); assert(R.open(),'the door is open before a friend is linked')
sent=#offers()
L._linked,L._members=true,{{id='11',linked=true}}
R.tick(); assert(#offers()==sent+1,'a friend who links waits for the beat')
-- no_session: said once, no run starts later.
idle('none'); n=#starts; before=#said
assert(R.start(2,'friends')); pass(C.OPENING+1)
assert(#starts==n and #said==before+1 and said[#said]=='NOT OPEN')
idle('host'); assert(#starts==n)
-- first_guest: Online's server takes no invites, so the run waits for the guest it names. The host reads that once. The
-- screen says open to join meanwhile. The guest who links is named by the start and offered the run.
invites=nil
idle('none'); n,before=#starts,#said
assert(R.start(2,'friends') and L._reqs[#L._reqs]=='host friends '..C.CAP and not R.open())
L._mode='host'; pass(C.OPENING+5)
assert(#starts==n and #said==before+1 and said[#said]=='FIRST' and R.open(),table.concat(said,' '))
L._linked,L._members=true,{{id='11',linked=true}}; pass(1)
assert(#starts==n+1 and starts[#starts]=='2 host with 11',starts[#starts])
trip.phase,trip.online='run',true; sent=#offers(); pass(C.EVERY)
assert(offers()[sent+1]==V..' 2 R2 0 11','the friend who joined is not offered the run')
-- The same in a session that is open with no one in it. The session's end or Only me ends the wait.
idle('host'); n,before=#starts,#said
closed='tier 2 is locked'; ok,why=R.start(2,'friends'); assert(not ok and why==closed); closed=nil
assert(R.start(2,'friends') and not L._reqs[#L._reqs]:find('leave')); pass(5); assert(#starts==n and said[#said]=='FIRST')
assert(R.start(2,'me') and #starts==n+1 and starts[#starts]=='2 host' and not R.opening())
idle('host'); assert(R.start(2,'friends')); pass(5); before=#said; L._mode='none'; pass(1)
assert(#starts==n+1 and not R.opening() and not R.open() and #said==before,'her own leave is no failure')
-- no_false_door: a run that named no guest there is open to no one. A friend who links reads that she plays in the next.
idle('host'); assert(R.start(2)); trip.phase,trip.online='run',true; pass(C.EVERY); assert(not R.open())
told=#nexts(); sent=#offers(); L._linked,L._members=true,{{id='11',linked=true}}; pass(3*C.EVERY)
assert(#offers()==sent and #nexts()==told+1 and nexts()[told+1]=='R2 11',table.concat(nexts(),' '))
invites={}
-- close_opening (Quick join's cancel): the run and its session are given up. With none on its way nothing is asked.
idle('none'); n=#starts; assert(R.start(2,'friends') and R.opening())
R.close_opening(); assert(not R.opening() and L._reqs[#L._reqs]=='leave')
before=#L._reqs; R.close_opening(); assert(#L._reqs==before)
table.remove(L._reqs) -- The leaves are counted below.
L._mode='host'; pass(5); assert(#starts==n)
idle('host')
invites,told=nil,#nexts()
-- closed_door: a guest who links past the last wave to join in, or to a full run, reads it once.
idle('host',{{id='11',linked=true}})
trip={phase='run',tier=3,run='R20'}
wave('R20',C.LAST_JOIN+1,'run'); pass(3*C.EVERY)
assert(#nexts()==told+1 and nexts()[told+1]=='R20 11' and not R.open(),table.concat(nexts(),' '))
trip={phase='run',tier=3,run='R21'}
wave('R21',2,'run'); pass(1); hear('spstate','R21 play','11'); pass(C.EVERY)
L._members={{id='11',linked=true},{id='22',linked=true}}; pass(3*C.EVERY)
assert(#nexts()==told+2 and nexts()[told+2]=='R21 22')
-- her_place_is_kept: a guest of the run drops out. Nobody else is offered the run for C.STAY passes, also when no one
-- was linked for a while. She is back within them, says her word again and is the only one in it. A guest who links with
-- no word (her game is new) is asked before the other one.
local A,B={id='11',linked=true},{id='22',linked=true}
trip={phase='run',tier=3,run='R24'}
L._linked,L._members=true,{A}; wave('R24',2,'run'); pass(1); hear('spstate','R24 play','11'); pass(C.EVERY)
sent=#offers(); told=#nexts()
L._linked,L._members=false,{}; pass(60)
L._linked,L._members=true,{B}; pass(C.STAY-60-C.EVERY)
assert(#offers()==sent and #nexts()==told,'her place went to another: '..tostring(offers()[#offers()]))
L._members={B,A}; hear('spstate','R24 hold','11'); pass(2*C.EVERY)
assert(#offers()==sent and #nexts()==told+1 and nexts()[told+1]=='R24 22')
L._members={B}; pass(5*C.EVERY); assert(#offers()==sent)
L._members={B,A}; pass(C.EVERY); assert(offers()[#offers()]==V..' 3 R24 2 11',offers()[#offers()])
hear('spstate','R24 play','11'); pass(C.EVERY)
-- After that time the other one gets the place.
L._members={B}; pass(C.STAY-C.EVERY); assert(not offers()[#offers()]:find(' 22$'))
pass(3*C.EVERY); assert(offers()[#offers()]==V..' 3 R24 2 22',offers()[#offers()])
L._members={A}; wave('R21',2,'run'); trip={phase='run',tier=3,run='R21'}; pass(2)
L._members={A,B}
-- absent: the host's last word of a guest, for the all-down.
assert(not R.absent('11') and not R.absent('22'))
hear('spstate','R21 away','11'); pass(1); assert(R.absent('11'))
hear('spstate','R21 hold','11'); pass(1); assert(R.absent('11'))
hear('spstate','R21 play','11'); pass(1); assert(not R.absent('11'))

-- the_group: each member's last word for a run, whoever is host. The host sends his own: once at each change, again when
-- a member links, none in a run for him alone. It never answers for a guest's.
trip={phase='run',tier=3,run='R22',party='R22'}
wave('R22',2,'run'); L._members={{id='11',linked=true}}; pass(2)
local k=#states()
assert(last()=='R22 play',last()); pass(3); assert(#states()==k)
disk['SP\\sbo-wave.txt']='run=R22 wave=2 seq=1 state=run joined=1 away=1\n'; pass(1); assert(last()=='R22 away' and #states()==k+1)
L._members={{id='11',linked=true},{id='22',linked=true}}; pass(1); assert(#states()==k+2 and last()=='R22 away')
hear('spstate','R22 hold','22'); hear('spstate','R22 dance','11'); pass(1)
assert(R.word('22','R22')=='hold' and R.word('22','R9')==nil and R.word('11','R22')==nil)
idle('host',{{id='11',linked=true}}); k=#states()
assert(R.start(2,'me')); trip.phase='run'; pass(3); assert(#states()==k,'he speaks in a run for him alone')
idle('guest',{{id='7',linked=true},{id='22',linked=true}})
hear('spstate','R23 play','22'); hear('spstate','R23 away','7'); pass(1)
assert(R.word('22','R23')=='play' and R.word('7','R23')=='away','a guest does not hear the others')
-- the_host_left: her session is over at once. After a lost link that did not come back it is not told as that.
assert(not R.host_left()); L._mode,L._linked='none',false; pass(1); assert(R.host_left())
idle('guest',{{id='7',linked=true}}); L.rejoining=function() return L._mode=='none' end
L._mode,L._linked='none',false; pass(1); assert(not R.host_left())
L.rejoining=nil; pass(1); assert(not R.host_left(),'a lost link reads as a host who left')
-- the_host_leaves_the_run: the session stays open. He says no before SP's result, so she reads that he left. Not after a
-- result, not for another run of his.
idle('guest',{{id='7',linked=true}}); trip={phase='run',tier=3,run='G25',party='R25',role='guest'}
hear('spstate','R25 play','7'); pass(1); assert(not R.host_left())
hear('spstate','R24 no','7'); pass(1); assert(not R.host_left())
hear('spstate','R25 no','7'); pass(1); assert(R.host_left(),'she reads only RUN OVER')
idle('host',{{id='11',linked=true}}); trip={phase='run',tier=3,run='R26'}; pass(1); assert(last()=='R26 coming',last())
trip.phase='back'; k=#states(); pass(3); assert(last()=='R26 no' and #states()==k+1,last())
trip={phase='run',tier=3,run='R27'}; pass(1); trip.ended='fail'; trip.phase='back'; pass(3); assert(last()=='R27 coming',last())
idle('host')

-- anyone: the same with C.PUBLIC on. The lobby is public, the players at the door are let in unasked and the offer
-- says public. The list word holds the tier and the wave while the door is open.
C.PUBLIC,invites=true,{}
L.pendings=function() return L._pending or {} end
L.who=function() return L._who end
local function allows() local k=0 for _,r in ipairs(L._reqs) do if r=='allow 55' then k=k+1 end end return k end
L._who='friends'
idle('host'); n=#starts
ok,why=R.start(4,'public'); assert(not ok and why:find('not public') and #starts==n,why)
idle('none')
L._pending={{id='55'}}; pass(3); assert(allows()==0,'let in with no public run')
assert(R.start(4,'public') and L._reqs[#L._reqs]=='host public '..C.CAP and R.public())
L._mode,L._who='host','public'; pass(2)
assert(starts[#starts]=='4 host' and allows()==1 and R.list_word()==nil)
pass(C.EVERY); assert(allows()==2)
L._pending=nil
trip.phase='run'; pass(1); assert(R.list_word()=='_sp400',R.list_word())
wave('R4',7,'run'); pass(C.EVERY); assert(R.list_word()=='_sp407',R.list_word())
L._linked,L._members=true,{{id='55',linked=true}}; pass(1)
assert(offers()[#offers()]==V..' 4 R4 7 55 public',offers()[#offers()])
wave('R4',C.LAST_JOIN+1,'run'); pass(C.EVERY); assert(R.list_word()==nil and R.public())
idle('host'); assert(not R.public())
-- stranger_frees_the_place: she found the lobby in the session list. leaves(): her sbo leave requests.
local function leaves() local k=0 for _,r in ipairs(L._reqs) do if r=='leave' then k=k+1 end end return k end
L.lobby=function() return '900' end
L.list=function() return {state='done'},{{lobby='900',pal=L._pal==true}} end
local function offer(id,open) hear('spoffer',V..' 2 '..id..' 0 1'..(open and ' public' or '')); pass(2) end
disk['SP\\sbo-wave.txt']=nil
idle('guest',{{id='7',linked=true}})
offer('P1',true); trip.phase='run'; pass(2); trip.ended='left'; pass(1); trip={phase='idle'}; pass(2)
assert(leaves()==1,'she left the run and kept the place')
pass(5); assert(leaves()==1)
-- A run that ended for everyone keeps her there.
offer('P2',true); trip.phase='run'; pass(2); trip.ended='fail'; pass(1); trip={phase='idle'}; pass(C.IDLE)
assert(leaves()==1)
-- Not in the arena C.IDLE passes after the offer. The time she cannot travel counts, the travel does not.
local function idling() for _=1,C.IDLE//C.EVERY+1 do hear('spoffer',V..' 2 P3 0 1 public'); pass(C.EVERY) end end
idling(); assert(leaves()==1 and trip.phase=='start')
trip.wait='theater'
idling()
assert(leaves()==2 and trip.phase=='idle')
-- Her Steam friend's run, or one that is not public: she stays.
L._pal=true
offer('P4',true); trip.phase='run'; pass(2); trip.ended='left'; pass(1); trip={phase='idle'}; pass(5)
L._pal=false
offer('P5',false); trip.phase='run'; pass(2); trip.ended='left'; pass(1); trip={phase='idle'}; pass(5)
assert(leaves()==2)
C.PUBLIC,invites=false,nil
L.pendings,L.who,L.lobby,L.list=nil,nil,nil,nil
L._members,L._linked=nil,true
trip={phase='idle'}; pass(1)
disk['SP\\sbo-wave.txt']=nil
L._mode='host'
R.tick()

-- sbo off: link=down role=none, nothing relayed, the run's tick not called.
L._mode,L._linked='guest',true
R.tick()
assert(lines(disk[IN])[1]=='link=up role=guest n=2')
off=true
local a=afters
sent=#L._sent
out(1,40)
hear('sp','h sp after off')
R.tick()
assert(lines(disk[IN])[1]=='link=down role=none n=1' and afters==a and #L._sent==sent and not disk[IN]:find('after off'))

-- No in file, SP's lines from before a Lua load in a session that is linked at the first pass: none sent, seq from 1.
disk={}
L._inbox={} -- A new game run: the link holds no line.
off=false
out(1,3)
local S=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function() end})
L._mode,L._linked='host',true
sent=#L._sent
S.tick()
assert(#L._sent==sent and disk[IN]=='link=up role=host n=2\n',disk[IN])
hear('sp','g sp one'); S.tick()
assert(disk[IN]=='link=up role=host n=2\n1|7|g sp one\n',disk[IN])
assert(S.status_line():find('sp: host linked with Ada') and S.status_line():find('1 in'),S.status_line())
-- lines_name_their_sender: three guests, each line with the SteamID the link gives. SP's own reader (legacy/sbonet.lua)
-- hands both on. A line without a sender is not read.
hear('sp','g sp a','11'); hear('sp','g sp b','22'); hear('sp','g sp c','33'); S.tick()
assert(disk[IN]=='link=up role=host n=2\n1|7|g sp one\n2|11|g sp a\n3|22|g sp b\n4|33|g sp c\n',disk[IN])
do
    local said={}
    local net=dofile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/sbonet.lua').new({dir='SP2',sbo_dir='SBO',
        io=files,clock=function() return 0 end,log=function(m) said[#said+1]=m end})
    net.tick()
    assert(#net.take()==0,'the lines of before the load')
    hear('sp','g sp d','22'); hear('sp','g sp e|f','33'); S.tick()
    net.tick()
    local t=net.take()
    assert(#t==2 and t[1].from=='22' and t[1].text=='g sp d' and t[2].from=='33' and t[2].text=='g sp e|f' and t[1].reliable)
    disk[IN]=disk[IN]..'99|g sp nobody\n'
    net.tick()
    assert(#net.take()==0 and table.concat(said,' '):find('line 99 has no sender',1,true),table.concat(said,' '))
end
-- No out file at the first pass: SP has not written one in this game run. Its first lines are new and go.
disk[OUT]=nil
local T=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function() end})
sent=#L._sent
T.tick()
assert(#L._sent==sent)
out(1,1); T.tick()
assert(#L._sent==sent+1 and L._sent[#L._sent]=='sp g sp line 1',tostring(L._sent[#L._sent]))
-- Linked with no role (no host or guest): down for SP.
L._mode='none'; S.tick()
assert(lines(disk[IN])[1]=='link=down role=none n=1',disk[IN])

-- no_session_request: the relay hosts, joins, invites and leaves nothing (the Coop session is SBO's own): it has no
-- request of its own.
L._mode,L._linked='none',false
assert(S.request==nil,'coop.lua still has a session request')
L._mode=nil
local dead=C.new({link=nil})
dead.poll(); assert(not dead.status.online)
assert(dead.request==nil)
dead.tick()

-- Without SP installed nothing is opened or written: no in file, no read of SP's out file, linked or not, after sbo
-- off too. The pass still goes on to after(). Once SP is there, the first pass writes the link line and sends none of
-- SP's old lines.
disk={}
out(1,3)
local opened=0
local spy={read=function(p) opened=opened+1 return files.read(p) end,write=files.write,remove=files.remove,
    rename=files.rename}
local sp_here=false
L._mode,L._linked='host',true
local before_after=afters
local D=C.new({link=L,files=spy,folder='SBO',sp_folder='SP',run=run,log=function() end,
    installed=function() return sp_here end,after=function() afters=afters+1 end})
hear('sp','g sp dormant')
D.tick(); D.tick()
assert(opened==0 and disk[IN]==nil and afters==before_after+2,opened)
off=true; D.tick(); off=false
assert(opened==0 and disk[IN]==nil)
sent=#L._sent
sp_here=true
D.tick()
assert(disk[IN]=='link=up role=host n=2\n' and #L._sent==sent,tostring(disk[IN]))
out(1,4); D.tick()
assert(#L._sent==sent+1 and L._sent[#L._sent]=='sp g sp line 4',tostring(L._sent[#L._sent]))
L._mode,L._linked='none',false

-- after_off: the passes after sbo off call it (not after()), also with SP not installed; normal passes do not.
local offs=0
local OFF=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function() end,off=function() return off end,
    installed=function() return false end,after=function() afters=afters+1 end,after_off=function() offs=offs+1 end})
local a_before=afters
OFF.tick(); assert(offs==0 and afters==a_before+1)
off=true; OFF.tick(); off=false
assert(offs==1 and afters==a_before+1,offs)

-- n: the head line carries the player count; a fake count counts only while no one is linked (sbo sp players).
L._mode,L._linked='none',false
local P=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function() end})
disk={}
P.tick()
-- head_line_has_n
assert(lines(disk[IN])[1]=='link=down role=none n=1',disk[IN])
assert(P.n()==1)
-- fake_count_only_unlinked
assert(P.set_fake(3)==3 and P.n()==3)
P.tick(); assert(lines(disk[IN])[1]=='link=down role=none n=3',disk[IN])
assert(P.status_line():find('n=3 (fake)',1,true),P.status_line())
L._mode,L._linked='host',true
P.tick(); assert(P.n()==2 and lines(disk[IN])[1]=='link=up role=host n=2',disk[IN])
-- head_fail_alldown: all_down(true) adds fail=alldown to the head (online.group's all-down on the host), false
-- drops it.
P.all_down(true); P.tick(); assert(lines(disk[IN])[1]=='link=up role=host n=2 fail=alldown',disk[IN])
P.all_down(false); P.tick(); assert(lines(disk[IN])[1]=='link=up role=host n=2',disk[IN])
assert(P.status_line():find('n=2',1,true) and not P.status_line():find('fake'),P.status_line())
L._mode,L._linked='none',false
P.poll(); assert(P.n()==3) -- the fake count is kept for the next unlinked time
P.set_fake(nil); assert(P.n()==1 and not P.status_line():find('fake'))
-- n_in_run_counts_run_members: in a run (run.party() not 0) n is 1 + the linked members whose vitals carry our party
-- id. A member who left the run (party 0) but stays in the session no longer counts. Out of a run each
-- linked member counts. A link with no member (the loopback) is 2.
local party,vits=0,{}
run.party=function() return party end
L.vitals=function(id) return vits[id] end
L.mate=function() return vits.host end
L._mode,L._linked,L._members='host',true,{{id='11',slot=1,linked=true},{id='22',slot=2,linked=false}}
P.poll(); assert(P.n()==2)
-- n_out_of_run: every linked member counts.
L._members={{id='11',slot=1,linked=true},{id='22',slot=2,linked=true},{id='33',slot=3,linked=true}}
assert(P.n()==4,P.n())
L._members={{id='11',slot=1,linked=true},{id='22',slot=2,linked=false}}
party,vits['11'],vits['22']=77,{party=77},{party=77}
assert(P.n()==2,P.n()) -- 22 is not linked.
vits['11'].party=0
assert(P.n()==1,P.n())
P.tick(); assert(lines(disk[IN])[1]=='link=up role=host n=1',disk[IN])
L._mode,L._members='guest',{{id='9',slot=0,linked=true}} -- On a guest the host is slot 0: link.mate()'s vitals.
vits.host={party=77}
assert(P.n()==2,P.n())
party=0; assert(P.n()==2)
-- head_rev: each revived() (online.group: a teammate revived us) in the run adds 1 to rev=<k> on the head. None while
-- k is 0. A new run (run.party() changes) starts it at 0 again, also when the revive comes before the next pass.
party=77
P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2',disk[IN])
P.revived(); P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2 rev=1',disk[IN])
P.revived(); P.all_down(true); P.tick()
assert(lines(disk[IN])[1]=='link=up role=guest n=2 rev=2 fail=alldown',disk[IN])
P.all_down(false)
party=88; vits.host.party=88; P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2',disk[IN])
party=99; vits.host.party=99; P.revived(); P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2 rev=1',disk[IN])
party=0; P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2',disk[IN])
run.party,L.vitals,L.mate,L._members=nil,nil,nil,nil
L._mode,L._linked='none',false
P.poll()
-- head_wait: a guest whose link is lost for now reads wait=1: a rejoin is under way (no lobby then) or the host is
-- silent. A host never waits.
L.rejoining=function() return L._rejoin==true end
L._mode,L._linked,L._rejoin='none',false,true
P.tick(); assert(lines(disk[IN])[1]=='link=down role=none n=1 wait=1',disk[IN])
L._mode='guest'; P.tick(); assert(lines(disk[IN])[1]=='link=down role=guest n=1 wait=1',disk[IN])
L._linked,L._rejoin=true,false; P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2',disk[IN])
local friend=L.friend
L.friend=function() local name,linked=friend() return name,linked,true end
P.tick(); assert(lines(disk[IN])[1]=='link=up role=guest n=2 wait=1',disk[IN])
L._mode='host'; P.tick(); assert(lines(disk[IN])[1]=='link=up role=host n=2',disk[IN])
L.friend,L.rejoining=friend,nil
L._mode,L._linked='none',false
P.poll()
-- card_vote: the host's offer and result reach the cards, no other member's do. Votes come from everyone. The players who
-- may vote: linked and in the waves of our run (a down one says play), not one who waits, is on her way or left.
do
    local got,said={},{}
    local V=C.new({link=L,files=files,folder='SBO',sp_folder='SP',run=run,log=function(m) said[#said+1]=m end,
        card_line=function(word,from,text) got[#got+1]=word..' '..from..' '..text end})
    local was=trip
    trip={phase='run',run='own',party='R7',role='guest'}
    L._mode,L._linked='guest',true
    hear('spvote','R7 10 3 14 50'); hear('spvote','R7 10 1 2 3','22'); hear('spvoted','R7 10 2','22')
    hear('spchosen','R7 10 14'); hear('spchosen','R7 10 1','22'); hear('spchosen','R7 10 1','22')
    V.poll()
    assert(table.concat(got,',')=='spvote 7 R7 10 3 14 50,spvoted 22 R7 10 2,spchosen 7 R7 10 14',table.concat(got,','))
    local n=0
    for _,m in ipairs(said) do if m:find('card line from 22 refused',1,true) then n=n+1 end end
    assert(n==1,'a forged card line is logged '..n..' times')
    L._mode='host'; hear('spvote','R7 10 1 2 3','22'); hear('spchosen','R7 10 1','22'); V.poll()
    assert(#got==3,'a guest offers cards to the host')
    L._mode='guest'
    L._members={{id='7',linked=true},{id='22',linked=true},{id='33',linked=true},{id='44',linked=true},
        {id='55',linked=false},{id='66',linked=true}}
    for id,word in pairs({['7']='play',['22']='away',['33']='hold',['44']='coming',['55']='play'}) do
        hear('spstate','R7 '..word,id)
    end
    hear('spstate','R6 play','66') -- Another run.
    V.poll()
    assert(table.concat(V.voters(),',')=='7,22',table.concat(V.voters(),','))
    hear('spstate','R7 no','22'); V.poll()
    assert(table.concat(V.voters(),',')=='7')
    trip={phase='back',run='own',party='R7',role='guest'}
    assert(#V.voters()==0)
    trip,L._mode,L._linked,L._members=was,'none',false,nil
end
-- wave_file_parse
local w=C.parse_wave('run=R9 wave=4 seq=7 state=run down=1\n')
assert(w.run=='R9' and w.wave==4 and w.seq==7 and w.state=='run' and w.down==true)
w=C.parse_wave('run=R9 wave=10 seq=8 state=hold')
assert(w.wave==10 and w.state=='hold' and w.down==false)
assert(C.parse_wave('')==nil and C.parse_wave(nil)==nil and C.parse_wave('wave=3 seq=1 state=run')==nil)
assert(C.parse_wave('run=R wave=x seq=1 state=run')==nil and C.parse_wave('run=R wave=1 seq=1 state=bad')==nil)
disk['SP\\sbo-wave.txt']='run=R1 wave=2 seq=3 state=end\n'
w=P.wave(); assert(w and w.run=='R1' and w.wave==2 and w.state=='end',tostring(w))
disk['SP\\sbo-wave.txt']=nil
assert(P.wave()==nil)
disk['SP\\sbo-wave.txt.tmp']='run=R2 wave=1 seq=1 state=run\n' -- the .tmp while the file is missing
assert(P.wave().run=='R2')
print('sp_coop_test ok')
