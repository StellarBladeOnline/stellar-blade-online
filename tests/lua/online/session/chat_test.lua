-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The session chat's model: a line is cleaned (well-formed UTF-8 only, C0, DEL, C1, bidi and zero-width controls
-- dropped, trimmed, at most 200 bytes and never cut inside a character); sent lines show at once and leave at most two
-- a second, four waiting at most; received lines need a session and chat on; the history keeps its last 50 lines (or
-- fewer) in memory only and is cleared when the session ends, by sbo off (clear) and by a reload (a new model); and
-- no chat text ever reaches a log, a file or the console: the model has no way to write one.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
-- Any write the model could make is trapped: print, io and os file calls fail the test.
local function trap(what) return function() error('chat text could leak through '..what,2) end end
print,io.write,io.open,io.lines,io.popen,io.output=trap('print'),trap('io.write'),trap('io.open'),trap('io.lines'),
    trap('io.popen'),trap('io.output')
os.remove,os.rename,os.execute,os.tmpname=trap('os.remove'),trap('os.rename'),trap('os.execute'),trap('os.tmpname')
local stdout=io.stdout
local date=os.date
os.date=function(format) assert(format=='%H:%M'); return '21:04' end
local Chat=require('online.session.chat')
local Quick=require('online.session.chat.quick')

-- clean(): what the text box gives, as the line both players see.
local clean=Chat.clean
assert(clean('Bonjour é à ç')=='Bonjour é à ç' and clean('  hi  ')=='hi' and clean('😀 ok')=='😀 ok')
assert(clean('a\tb\nc\rd\0e')=='abcde','C0 controls dropped, not turned into spaces')
assert(clean('\27[31mred\127')=='[31mred','ESC and DEL dropped: the rest is plain text')
assert(clean('a\194\133b\194\160c')=='ab\194\160c','C1 (NEL) dropped, a no-break space kept')
for _,mark in ipairs({'\216\156','\226\128\139','\226\128\140','\226\128\141','\226\128\142','\226\128\143',
    '\226\128\168','\226\128\169','\226\128\170','\226\128\174','\226\129\160','\226\129\166','\226\129\169',
    '\239\187\191'}) do
    assert(clean('a'..mark..'b')=='ab',string.format('%q',mark)) -- ALM, ZW*, LRM/RLM, LS/PS, LRE..RLO, WJ, LRI..PDI, BOM.
end
assert(clean('a\255b\192\175c\237\160\128d\244\144\128\128e\226\130')=='abcde',
    'Invalid UTF-8 dropped: a stray byte, an overlong, a surrogate, past U+10FFFF, a cut character')
assert(clean('\0 \226\128\174 ')=='' and clean('')=='','Nothing left: empty')
-- 200 bytes at most, cut on a character boundary, then trimmed again.
local a=string.rep('a',199)
assert(clean(a..'é')==a,'é on bytes 200-201: dropped whole')
assert(clean(a:sub(2)..'é')==a:sub(2)..'é' and #clean(a:sub(2)..'é')==200,'é on bytes 199-200: kept')
assert(clean(string.rep('a',197)..'😀')==string.rep('a',197),'A 4-byte emoji across the cut: dropped whole')
assert(clean(a..' b')==a,'A space left at the cut: trimmed')
assert(clean(string.rep('\0',50)..string.rep('a',250))==string.rep('a',200),'Controls go before the cut')
-- Long runs of spaces cost no more than other text (a pasted line runs on the game thread): well under a second.
local start=os.clock()
assert(clean('a'..string.rep(' ',32000)..'b')=='a' and clean(string.rep(' ',32000))=='')
assert(os.clock()-start<0.5,os.clock()-start)
-- Whatever bytes come in, what comes out is well-formed, short, trimmed and free of controls.
math.randomseed(7)
for _=1,3000 do
    local bytes={}
    for i=1,math.random(0,320) do bytes[i]=string.char(math.random(0,255)) end
    local out=clean(table.concat(bytes))
    assert(utf8.len(out) and #out<=200 and not out:find('^%s') and not out:find('%s$'),out)
    for _,c in utf8.codes(out) do assert(c>=0x20 and c~=0x7F and not (c>=0x80 and c<=0x9F),c) end
end
-- The native part cleans her lines the same way (link/protocol.h's chat_clean): tests/native/link/protocol_test.cpp
-- makes these 20,000 lines with the same generator and asserts the same digest (FNV-1a over each result and a 0xFF).
do
    local TOKENS={' ','a','A','\0','\t','\n','\27','\127','\194\133','\194\160','\195\169','\226\130\172',
        '\240\159\152\128','\226\128\141','\226\128\174','\216\156','\239\187\191','\237\160\128','\192\175',
        '\244\144\128\128','\128','\191','\194','\226\130','\240\159','\248','\255'}
    local x=12345
    local function next_rand() x=(x*1103515245+12345)&0x7fffffff return x>>8 end
    local digest,total=2166136261,0
    for n=1,20000 do
        local longer=n%16==0
        local parts={longer and string.rep('a',170+next_rand()%40) or ''}
        for _=1,(longer and 12 or next_rand()%24) do
            parts[#parts+1]=next_rand()%8==0 and string.char(next_rand()%256) or TOKENS[next_rand()%#TOKENS+1]
        end
        local out=clean(table.concat(parts))..'\255'
        total=total+#out
        for i=1,#out do digest=((digest~out:byte(i))*16777619)&0xffffffff end
    end
    assert(digest==0xb5b7514c and total==368115,string.format('0x%08x %d',digest,total))
end

-- No session: nothing to send, nothing received.
local chat=Chat.new()
assert(select(2,chat.send('hi',0))=='no_session' and chat.receive('Kaanta','salut',0)==nil and #chat.lines()==0)
-- System notices go in the same feed, with or without a session.
local notice=chat.system('Kaanta joined.',0)
assert(notice.who=='system' and notice.text=='Kaanta joined.' and notice.time=='21:04' and chat.lines()[1]==notice)
chat.session(true)
local ok,line=chat.send('  hi ',1)
assert(ok and line.who=='you' and line.text=='hi' and line.time=='21:04' and line.at==1 and chat.lines()[2]==line,
    'Shown at once, cleaned')
local why
ok,why=chat.send(' \0 ',1)
assert(not ok and why=='empty' and #chat.lines()==2,'An empty line is no line (the box closes)')
assert(chat.take(1)=='hi' and chat.take(1)==nil,'Taken once')

-- Two a second at most, four waiting at most: the fifth is refused, never queued.
for _,text in ipairs({'a','b','c','d'}) do assert(chat.send(text,2)) end
ok,why=chat.send('e',2)
assert(not ok and why=='too_fast' and #chat.lines()==6,'The refused line is not shown')
assert(chat.take(1.2)==nil,'Half a second after the last one taken at the soonest')
assert(chat.take(1.5)=='a' and chat.take(1.9)==nil and chat.take(2)=='b' and chat.take(2.5)=='c')
assert(chat.send('e',2.5),'Room again')
assert(chat.take(3)=='d')
-- A line the native part could not send is marked on screen: the last one taken.
chat.fail()
local lines=chat.lines()
assert(lines[6].text=='d' and lines[6].unsent and not lines[5].unsent and not lines[7].unsent)
assert(chat.take(3.5)=='e' and chat.take(9)==nil)

-- Received: cleaned, name too; empty after cleaning, nothing.
local got=chat.receive('Ka\0anta\226\128\174','  salut é ',4)
assert(got.who=='partner' and got.name=='Kaanta' and got.text=='salut é' and got.at==4 and chat.lines()[8]==got)
assert(chat.receive('Kaanta','\226\128\139',4)==nil and #chat.lines()==8)

-- The session ends: history and waiting lines go; the next session starts empty.
chat.send('waiting',5)
chat.session(true) -- Still on: nothing cleared.
assert(#chat.lines()==9)
chat.session(false)
assert(#chat.lines()==0 and chat.take(10)==nil,'Cleared, the waiting line too')
assert(select(2,chat.send('x',10))=='no_session' and chat.receive('Kaanta','x',10)==nil)
chat.session(true)
assert(#chat.lines()==0 and chat.send('again',11) and chat.take(11)=='again')
-- sbo off clears too.
chat.clear()
assert(#chat.lines()==0 and chat.take(12)==nil)
-- A pasted megabyte costs the game thread no more than a line: only its first 4 KB is cleaned.
local paste=string.rep('é',1<<20)
start=os.clock()
ok,line=chat.send(paste,13)
assert(ok and line.text==string.rep('é',100) and os.clock()-start<0.05,os.clock()-start)
assert(chat.take(13)==line.text)

-- 50 lines by default, or the chat_lines setting's count: the oldest go first.
chat=Chat.new()
for i=1,60 do chat.system('n'..i,i) end
assert(#chat.lines()==50 and chat.lines()[1].text=='n11' and chat.lines()[50].text=='n60')
chat=Chat.new(20)
for i=1,25 do chat.system('n'..i,i) end
assert(#chat.lines()==20 and chat.lines()[1].text=='n6')
-- A reload is a new model: nothing kept at the module's level.
assert(#Chat.new().lines()==0)

-- chat=off: nothing sent, nothing received is shown; notices still are.
chat=Chat.new(50,false)
chat.session(true)
assert(select(2,chat.send('hi',0))=='off' and chat.receive('Kaanta','hi',0)==nil and chat.system('x',0))
assert(#chat.lines()==1 and chat.take(1)==nil)
-- The settings as ui_model.read gives them: text.
chat=Chat.new('20','off')
chat.session(true)
assert(select(2,chat.send('hi',0))=='off' and chat.receive('Kaanta','hi',0)==nil)
for i=1,25 do chat.system('n'..i,i) end
assert(#chat.lines()==20 and chat.lines()[1].text=='n6')
chat=Chat.new('50','on')
chat.session(true)
assert(chat.send('hi',0) and chat.receive('Kaanta','hi',0))

-- active() and enable(): a session holds; chat turned off and on again while the mod runs (the menu's Options).
chat=Chat.new()
assert(chat.active()==false)
chat.session(true)
assert(chat.active()==true)
chat.enable(false)
assert(select(2,chat.send('hi',0))=='off' and chat.receive('Kaanta','hi',0)==nil)
chat.enable(true)
assert(chat.send('hi',0) and chat.receive('Kaanta','hi',0))
chat.enable('off'); assert(select(2,chat.send('hi',0))=='off')
-- A notice is cleaned like a line (a Steam name may hold anything): nothing at all, no line.
assert(chat.system('Ka\0anta\226\128\174 joined.',0).text=='Kaanta joined.' and chat.system(' \0 ',0)==nil)

-- Online (the SBO realm): session(true, true) gives each line a scope for the realm, say (the players within 60 m)
-- unless it starts with /c or /g (either case) and a space (global, every player of the server; the prefix dropped).
-- /c or /g with nothing after is no line. /cool or /good is a say line. Received lines keep a say, channel or global
-- scope, never another word. Without the realm a /c line goes as typed with no scope; no session, no realm.
do
    chat=Chat.new()
    assert(chat.realm()==false)
    chat.session(true,true)
    assert(chat.realm()==true)
    local sent,said=chat.send('/c  Hello all ',0)
    assert(sent and said.text=='Hello all' and said.scope=='global' and chat.lines()[1]==said)
    local text,scope=chat.take(0)
    assert(said.id==1 and text=='Hello all' and scope=='global 1','Its scope and id for the native part')
    sent,said=chat.send('near',1)
    text,scope=chat.take(1)
    assert(sent and said.scope=='say' and said.id==nil and text=='near' and scope=='say')
    for i,typed in ipairs({'/C up','/g up','/G up'}) do
        sent,said=chat.send(typed,10*i)
        text,scope=chat.take(10*i)
        assert(sent and said.text=='up' and text=='up' and scope=='global '..(i+1),typed)
    end
    for _,typed in ipairs({'/c',' /C   ','/g','/G '}) do
        assert(select(2,chat.send(typed,35))=='empty',typed..': no line')
    end
    for i,typed in ipairs({'/cool','/good','/x hi','/channel hi'}) do
        chat.send(typed,35+i)
        text,scope=chat.take(35+i)
        assert(text==typed and scope=='say',typed)
    end
    assert(chat.receive('Lily','hi all',40,'global').scope=='global')
    assert(chat.receive('Lily','hi map',40,'channel').scope=='channel')
    assert(chat.receive('Lily','hi',40,'say').scope=='say')
    assert(chat.receive('Lily','odd',40,'whisper').scope==nil and chat.receive('Kaanta','coop',40).scope==nil)
    chat.session(true) -- A Coop session holds alone: the Steam link's lines.
    assert(chat.realm()==false)
    chat.send('/c hi',41)
    text,scope=chat.take(41)
    assert(text=='/c hi' and scope==nil,'The Steam link: as typed, no scope')
    chat.session(false,true)
    assert(chat.realm()==false and chat.active()==false,'No session: no realm')
end

-- The slowmode (SBO-Server's relay.md "Limits", wire 9): slowmode(n) sets N from the native part's lines; 0, the start,
-- never waits. A global line sooner than N s after the last one typed is not shown or queued: 'wait' and the whole
-- seconds left, as wait() gives them. Say lines and the Steam link are not slowed. A new N counts from the last global
-- line at once. A new session keeps the countdown. slowed(s,id) marks the global line with that id not sent with s,
-- never a say line taken after it. The countdown then starts from s.
do
    chat=Chat.new()
    chat.session(true,true)
    assert(chat.send('/g a',100) and chat.send('/g b',100) and chat.wait(100)==nil,'N = 0: no wait')
    chat.slowmode(5)
    local ok,why,left=chat.send('/g c',100)
    assert(not ok and why=='wait' and left==5 and #chat.lines()==2 and chat.wait(100)==5,'5 s from b')
    assert(chat.send('near',100) and chat.send('/x near',100) and #chat.lines()==4,'say is not slowed')
    for t=100,103 do assert(chat.take(t)) end
    ok,why,left=chat.send('/g c',102.25)
    assert(not ok and why=='wait' and left==3 and chat.wait(102.25)==3,'2.75 s left: 3')
    assert(chat.send('/G c',105) and chat.wait(105)==5,'At 0 it goes: the next 5 s from it')
    chat.slowmode(2); assert(chat.wait(105.5)==2,'A new N counts from the last line at once')
    chat.slowmode(0); assert(chat.wait(105.5)==nil and chat.send('/g d',105.5),'0: off')
    chat.slowmode(10)
    chat.session(false); chat.session(true,true)
    ok,why,left=chat.send('/g e',106)
    assert(not ok and why=='wait' and left==10 and chat.wait(115)==1,'A new session keeps it')
    assert(chat.send('/g e',115.5) and chat.send('later',115.5))
    local text,scope=chat.take(116)
    assert(text=='e' and scope=='global 5' and chat.take(117)=='later')
    chat.slowed(7,5,117)
    local lines=chat.lines()
    assert(lines[#lines-1].text=='e' and lines[#lines-1].unsent and lines[#lines-1].slowed==7
        and not lines[#lines].unsent,'The global line taken last, not the say line after it')
    assert(chat.wait(117)==7 and select(2,chat.send('/g f',123.5))=='wait' and chat.send('/g f',124),
        'The countdown from the relay\'s seconds')
    chat.clear(); chat.slowed(3,5,200); assert(chat.wait(200)==3,'A cleared feed: the countdown only')
    chat.session(true) -- The Steam link: no scope, no wait.
    assert(chat.send('/g g',200))
end
-- A refusal marks the line with the id the native part hands back, never the newest global line (CHECK-SLOWMODE
-- finding 2): the relay refused "one" while "two" still waited in the native part's queue. An id no line holds (0: no
-- global line in the native part's session) marks none. The countdown runs all the same.
do
    chat=Chat.new()
    chat.session(true,true)
    assert(chat.send('/g one',300) and chat.send('/g two',300))
    local t1,s1=chat.take(300)
    local t2,s2=chat.take(301)
    assert(t1=='one' and s1=='global 1' and t2=='two' and s2=='global 2')
    chat.slowed(4,1,302)
    local lines=chat.lines()
    assert(lines[1].unsent and lines[1].slowed==4 and not lines[2].unsent,'The line the relay refused, not the newest')
    assert(chat.wait(302)==4)
    chat.slowed(3,0,303); chat.slowed(3,nil,303)
    assert(not lines[2].unsent and chat.wait(303)==3,'No line holds id 0')
    chat.clear(); assert(chat.send('/g three',310) and chat.lines()[1].id==3,'A cleared feed keeps counting the ids')
end
-- The SBO realm sends one line a second (online/mmo/session.h kChatMs): take hands its lines on one a second, never
-- two, so the native part never refuses a line for its pace once the feed showed it (CHECK-SLOWMODE finding 8). The
-- Steam link keeps two a second.
do
    chat=Chat.new()
    chat.session(true,true)
    for _,typed in ipairs({'a','/g b','c','d'}) do assert(chat.send(typed,400)) end
    assert(select(2,chat.send('e',400))=='too_fast','A fifth stays in the box')
    assert(chat.take(400)=='a' and chat.take(400.5)==nil and chat.take(400.99)==nil and chat.take(401)=='b')
    assert(chat.take(401.75)==nil and chat.take(402)=='c' and chat.take(403)=='d')
    chat.session(true)
    assert(chat.send('x',404) and chat.send('y',404) and chat.take(404)=='x' and chat.take(404.5)=='y',
        'The Steam link: two a second')
end
-- Staff (SBO-Server relay.md "join" s=1): the relay gives a staff session 0 in the welcome and in each live change,
-- whatever N the others get. 0 never waits: her global lines go back to back, before and after a change.
do
    chat=Chat.new()
    chat.session(true,true)
    chat.slowmode(0) -- The welcome's.
    for i=1,4 do assert(chat.send('/g staff '..i,500) and chat.wait(500)==nil,'staff '..i) end
    for i=1,4 do assert(select(2,chat.take(500+i))=='global '..i) end
    chat.slowmode(0) -- Staff set 30 for the others: 0 for her.
    for i=1,4 do assert(chat.send('/g again '..i,505) and chat.wait(505)==nil,'again '..i) end
end

-- The view (Chat.view): the feed and the box on a fake kit (ui_kit_test tests the kit itself: the field, its focus and
-- who holds the game's input). Enter opens the box in a session only, with the game's input on the box and its
-- keyboard focus again 50 ms later; Enter sends (shown at once, queued, the box emptied and focused again), an empty
-- line closes, a line too fast stays in the box; Esc cancels and empties it; the game's input comes back 150 ms after
-- a close, once, and not when the box opens again before. The feed: chat lines and notices, newest at the bottom, the
-- last 6 rows of lines under 8 s old while closed, the last 12 while open, long lines wrapped at a space; her lines in
-- teal with a sound, ours white, notices grey, a line not sent red. It closes and empties when the session ends, chat
-- turns off (her lines hidden, Enter refused), our HUD hides or the kit turns off. No log function is given: nothing
-- can be logged (print and io are trapped above).
local clock=0
os.clock=function() return clock end
local calls,state,box,built,placed={},{ready=true,off=false,paused=false},{text='',focuses=0},{},{}
local holder,inputting=nil,false
local kit={}
function kit.add(name,place,build)
    placed[#placed+1]=name
    local b={panel=function() end}
    function b.text(_,_,s,_,color)
        local t={s=s,c=color,on=true}
        t.set,t.color,t.show=function(v) t.s=v end,function(c) t.c=c end,function(on) t.on=on end
        return t
    end
    function b.field(_,_,_,_,hint)
        box.hint=hint
        return {text=function() return box.text end,set=function(s) box.text=s end,
            focus=function() box.focuses=box.focuses+1 end,hint=function(s) box.hint=s end}
    end
    function b.row() local r={}; r.set=function(l,_,st) r.l,r.st=l,st end; r.hovered=function() return r.hover end; return r end
    function b.image()
        local i={on=true}
        i.show=function(on) i.on=on end
        i.texture=function(t) i.tex=t; return true end
        return i
    end
    built[name]={place=place,view=build(b)}
end
function kit.ready() return state.ready and not state.off end
function kit.view(name) return kit.ready() and built[name].view or nil end
function kit.off() return state.off end
function kit.paused() return state.paused end
function kit.language() return state.language end
function kit.show(name,on) calls[#calls+1]='show '..name..' '..tostring(on) end
function kit.sound(name) calls[#calls+1]='sound '..name end
function kit.input(on,who,mouse) -- As the kit: each once, and off only from the one who holds it.
    if on then
        if inputting and holder==who then return end
        holder,inputting=who,true
        calls[#calls+1]='input true '..tostring(who)..(mouse and ' mouse' or '')
    elseif inputting and holder==who then
        inputting=false
        calls[#calls+1]='input false '..tostring(who)
    end
end
local TH={text='white',grey='grey',teal='teal',error='red'}
local settings,menu_open={chat=true,ui_language='game'},false
local model=Chat.new()
-- SB's PlayStation glyphs for the pad keyboard's L1, Triangle and Circle keys: none found until glyphs_found.
local glyphs_found=false
local function texture(path) return glyphs_found and {path=path} or nil end
local view=Chat.view({kit=kit,model=model,settings=settings,theme=TH,covered=function() return menu_open end,
    texture=texture})
assert(placed[1]=='chat' and placed[2]=='feed' and placed[3]=='chat_quick' and placed[4]=='chat_keys'
    and built.chat.place.hit and not built.chat.place.shown
    and built.feed.place.shown and not built.feed.place.hit,
    'The glass and the box under the feed; only the box takes the mouse')
local rows=built.feed.view.rows
assert(#rows==12)
local function shown()
    local out={}
    for _,r in ipairs(rows) do if r.on then out[#out+1]=r.s end end
    return table.concat(out,'\n')
end
local function since(n) return table.concat(calls,'|',n+1) end

-- No session: Enter says so, once per 10 s; nothing opens and the kit is not touched.
view.slow(0)
assert(shown()=='' and #calls==0)
local ok,why=view.open()
assert(ok==false and why=='Chat needs a session or the PvP lobby.' and #calls==0)
assert(select(2,view.open())==nil,'Once per 10 s')
view.slow(9.75); assert(select(2,view.open())==nil)
view.slow(10); assert(select(2,view.open())=='Chat needs a session or the PvP lobby.')
-- No root up (a map loads, warming), the game paused or on one of its screens: nothing, quietly.
model.session(true)
state.ready=false; assert(view.open()==false and select(2,view.open())==nil and not view.can())
state.ready,state.paused=true,true; assert(view.open()==false and select(2,view.open())==nil and #calls==0)
state.paused=false
assert(view.can(),"The menu's Chat row")

-- Open: the box shown, the game's input on it, the hint in the game's language, an old draft gone; its keyboard focus
-- again 50 ms later.
box.text='old draft'
assert(view.open()==true and view.is_open() and since(0)=='show chat true|input true chat')
assert(box.text=='' and box.hint=='Message · Enter to send · Tab: replies · Esc to close')
clock=0.04; view.tick(clock); assert(box.focuses==0)
clock=0.06; view.tick(clock); assert(box.focuses==1)
view.tick(clock); assert(box.focuses==1,'Once')
-- The counter at the box's right, read each 250 ms while open: from 160 bytes, red past the 200 a line keeps.
local count=built.chat.view.count
box.text=('é'):rep(79)..'a'; view.slow(10); assert(count.s=='' and count.c=='grey','159 bytes: none')
box.text=('é'):rep(80); view.slow(10); assert(count.s=='160/200' and count.c=='grey')
box.text=('a'):rep(205); view.slow(10); assert(count.s=='205/200' and count.c=='red','Past 200: the end is cut')
-- Enter: what Slate typed (any layout, accents) goes as one cleaned line, shown at once and queued; the box empties and
-- has the keys again 50 ms later.
box.text='  Bonjour é à ç  '
view.send()
assert(box.text=='' and shown()=='[21:04] You: Bonjour é à ç' and rows[12].c=='white' and view.is_open())
assert(count.s=='','Sent: the counter goes with the line')
assert(model.take(10)=='Bonjour é à ç','Queued for the native part')
clock=0.12; view.tick(clock); assert(box.focuses==2)
-- Her line: teal, after ours, with the game's chat sound; a notice grey.
model.receive('Kaanta','salut',10)
view.slow(10.25)
assert(shown()=='[21:04] You: Bonjour é à ç\n[21:04] Kaanta: salut' and rows[12].c=='teal'
    and calls[#calls]=='sound chat')
local n=#calls
view.slow(10.5); assert(#calls==n,'The sound once a line')
assert(view.say('Kaanta: connection lost.')==true and rows[12].s=='[21:04] Kaanta: connection lost.'
    and rows[12].c=='grey')
-- Four waiting at most: the fifth stays in the box to send again.
for _,t in ipairs({'a','b','c','d'}) do box.text=t; view.send() end
box.text='e'; view.send()
assert(box.text=='e' and view.is_open() and not shown():find('] You: e',1,true))
-- A line the native part could not send: red, marked.
assert(model.take(10.5)=='a')
model.fail()
view.slow(10.5)
assert(rows[9].s=='[21:04] You: a (not sent)' and rows[9].c=='red',rows[9].s)
-- An empty line closes the box; the game's input comes back 150 ms later, once (asked again each 250 ms till given).
box.text='   '
n=#calls
view.send()
assert(not view.is_open() and since(n)=='show chat false' and box.text=='')
clock=0.22; view.tick(clock); assert(since(n)=='show chat false')
clock=0.28; view.tick(clock); assert(since(n)=='show chat false|input false chat')
view.slow(10.75); view.tick(1); assert(since(n)=='show chat false|input false chat')
-- Esc: the draft goes with the box.
view.open(); box.text='brouillon'
view.cancel()
assert(not view.is_open() and box.text=='')
-- Opened again within the 150 ms: the input stays on the box, never given back under it.
n=#calls
clock=1.1; view.open()
clock=1.5; view.tick(clock); view.slow(11)
assert(view.is_open() and since(n)=='show chat true')
view.cancel(); clock=2; view.tick(clock)
assert(since(n)=='show chat true|show chat false|input false chat')

-- Closed, the feed shows the lines under 8 s old, 6 rows at most; open, the last 12, wrapped at a space.
model.session(false); model.session(true)
for i=1,8 do model.system('n'..i,20) end
view.slow(20)
assert(shown()=='[21:04] n3\n[21:04] n4\n[21:04] n5\n[21:04] n6\n[21:04] n7\n[21:04] n8' and not rows[6].on)
view.slow(27.75); assert(select(2,shown():gsub('\n',''))==5)
view.slow(28); assert(shown()=='','Faded 8 s after')
view.open()
assert(shown():find('^%[21:04%] n1\n') and select(2,shown():gsub('\n',''))==7,'Open: all of them')
local long=string.rep('word ',38)..'end'
model.receive('Kaanta',long,28)
view.slow(28)
assert(rows[10].s=='[21:04] Kaanta: '..string.rep('word ',10)..'word'
    and rows[11].s==string.rep('word ',13)..'word' and rows[12].s==string.rep('word ',13)..'end'
    and rows[11].c=='teal',rows[10].s..'|'..rows[11].s..'|'..rows[12].s)
model.receive('Kaanta',string.rep('x',150),28)
view.slow(28)
assert(rows[9].s=='[21:04] Kaanta:' and rows[10].s==string.rep('x',70) and rows[11].s==string.rep('x',70)
    and rows[12].s==string.rep('x',10),'A word longer than a row: on rows of its own, cut between characters')
model.receive('Kaanta',string.rep('敵',40),28)
view.slow(28)
assert(rows[10].s=='[21:04] Kaanta:' and rows[11].s==string.rep('敵',35) and rows[12].s==string.rep('敵',5),
    'A Chinese or Japanese character takes two of the 70 columns')
-- Thai and Arabic vowel and tone marks (Thai U+0E31, U+0E34 to U+0E3A, U+0E47 to U+0E4E; Arabic U+064B to U+065F,
-- U+0670) take no column: never the first thing on a row, they stay with the letter before them, the 70th's too.
-- Thai text with no space breaks between two letters; one with a space, at the space.
local function wrapped(text,wide) return table.concat(Chat.wrap(text,wide),'|') end
local THI,KO='ที่','กิ้' -- A letter and two marks each: one column.
assert(wrapped(THI:rep(75),70)==THI:rep(70)..'|'..THI:rep(5),'Thai, no space: 70 letters a row, marks and all')
assert(wrapped(('ก'):rep(69)..KO..'ข',70)==('ก'):rep(69)..KO..'|ข','The 70th letter keeps its marks')
assert(wrapped(('ก'):rep(40)..' '..('ข'):rep(40),70)==('ก'):rep(40)..'|'..('ข'):rep(40),'At the space')
assert(wrapped(('بَ'):rep(72),70)==('بَ'):rep(70)..'|'..('بَ'):rep(2),'Arabic: the fatha stays with its letter')
assert(wrapped(('ب'):rep(69)..'ىٰ'..'ب',70)==('ب'):rep(69)..'ىٰ|ب','And the superscript alef (U+0670)')
assert(Chat.columns('Ab 日本'..KO..'بَ')==9,'Columns as wrap counts them (the status strip measures with it)')
-- A Thai leading vowel (U+0E40 to U+0E44), written before the consonant it follows in speech, never ends a row cut
-- between letters: it goes to the next row with its consonant. A row it would leave empty keeps today's cut.
for _,v in ipairs({'เ','แ','โ','ใ','ไ'}) do
    assert(wrapped(('ก'):rep(69)..v..'ข',70)==('ก'):rep(69)..'|'..v..'ข',v..' moves to the next row')
    assert(wrapped(('ก'):rep(68)..v..v..'ข',70)==('ก'):rep(68)..'|'..v..v..'ข',v..' twice: both move')
    assert(wrapped(v..'ข',1)==v..'|ข',v..' alone on its row: kept there')
end
assert(wrapped(('ก'):rep(69)..'เ'..KO..'ข',70)==('ก'):rep(69)..'|เ'..KO..'ข','Marks still stay with their letter')
assert(wrapped(('ก'):rep(68)..KO..'เ'..'ข',70)==('ก'):rep(68)..KO..'|เข','After a letter with its marks')
assert(wrapped(('ก'):rep(40)..'เ '..('ข'):rep(40),70)==('ก'):rep(40)..'เ|'..('ข'):rep(40),'At a space: as before')

-- The session ends: the box closes and empties, the history goes (the notice that says so comes after).
box.text='half typed'
n=#calls
model.session(false)
view.slow(28.25)
assert(not view.is_open() and box.text=='' and shown()=='' and since(n)=='show chat false')
clock=3; view.tick(clock); assert(calls[#calls]=='input false chat')
-- chat=off (the menu's Options, at once): her lines and ours hidden, notices shown, Enter says it is off; the box
-- closes if open.
model.session(true)
view.open()
model.receive('Kaanta','secret',30)
view.slow(30)
assert(shown()=='[21:04] Kaanta: secret')
settings.chat=false
view.slow(30.25)
assert(not view.is_open() and shown()=='' and not view.can())
view.say('Kaanta left.')
assert(shown()=='[21:04] Kaanta left.')
assert(model.receive('Kaanta','hidden',30.25)==nil and select(2,model.send('x',30.25))=='off','The model off too')
view.slow(30.5); assert(shown()=='[21:04] Kaanta left.')
assert(select(2,view.open())=='Chat is off (SBO menu, Settings, Chat).')
settings.chat=true
view.slow(41)
-- The menu open over the feed: the feed hides, once, and comes back after.
n=#calls
menu_open=true; view.slow(41); view.slow(41.25)
assert(since(n)=='show feed false')
menu_open=false; view.slow(41.5); assert(since(n)=='show feed false|show feed true')
-- SB's pause menu (or one of its screens, SBO's Online and Shop tabs among them) over the feed: hidden the same way.
n=#calls
state.paused=true; view.slow(41.5); view.slow(41.5)
assert(since(n)=='show feed false','Paused: the feed hides, once')
state.paused=false; view.slow(41.5); assert(since(n)=='show feed false|show feed true')
-- Meanwhile the menu shows the newest notice under 8 s old (UI-DESIGN 4.4), past a chat line after it.
assert(view.notice()==nil,'The last notice is older than 8 s')
view.say('Kaanta joined.'); model.receive('Kaanta','hi',41.5)
assert(view.notice()=='Kaanta joined.')
view.slow(49.25); assert(view.notice()=='Kaanta joined.')
view.slow(49.5); assert(view.notice()==nil,'Faded with it')
-- The kit off (a fault, which gives the input back) or our HUD hidden: the box closes; notices go back to the line
-- above EVE (say is false).
view.open()
state.off=true
view.slow(50)
assert(not view.is_open() and view.say('x')==false)
assert(select(2,view.open())=='The chat box is off (the UI stopped, see UE4SS.log).','Said, not silent')
state.off=false
view.open()
state.ready=false
view.send()
assert(not view.is_open(),'Enter with no root: closed, nothing read')
assert(view.say('x')==false)
state.ready=true
-- The game pauses or shows the mouse cursor while open (a death screen, the friend's photo pause): closed, the draft
-- gone, so that screen's Enter and Esc are its own.
view.open(); box.text='draft'
state.paused=true; view.slow(50.25)
assert(not view.is_open() and box.text=='')
view.send(); assert(model.take(99)==nil,'Nothing sent')
state.paused=false
-- French: the hint and our name.
state.language='fr-FR'
clock=10; view.tick(clock)
view.open()
assert(box.hint=='Message · Entrée : envoyer · Tab : réponses · Échap : fermer')
box.text='salut'
view.send()
assert(rows[12].s=='[21:04] Vous : salut',rows[12].s)
-- Her line while our root is down (a map load, our photo mode): its sound once the feed can show it, unless it waited
-- out its 8 s.
n=#calls
state.ready=false
model.receive('Kaanta','late',51); view.slow(51.25)
state.ready=true; view.slow(59)
assert(not since(n):find('sound chat',1,true),'8 s later: no sound')
state.ready=false
model.receive('Kaanta','soon',59); view.slow(59.25)
state.ready=true; view.slow(66.75)
assert(since(n):find('sound chat',1,true),'Under 8 s: its sound')
-- Enter with the kit off, in French: why in French, and in English for the line above EVE (Latin-1 only).
state.off=true; view.slow(67)
local _,why_fr,why_en=view.open()
assert(why_fr==require('ui.text').fr.chat.ui_off and why_en=='The chat box is off (the UI stopped, see UE4SS.log).')
state.off=false
-- The pad: open_pad opens on the quick strip, a 3x3 grid; Left/Right pick (wrap over 9), Up/Down move a row, A sends
-- the id, Down past the last row or the Keyboard chip opens the keyboard; A types, LB shift, RB accents, Y space, B
-- deletes one character and closes on an empty line.
view.close(); clock=40; view.tick(clock); state.language=nil
assert(model.take(59)=='salut','the French line still waits: taken here')
local chips,keys=built.chat_quick.view.chips,built.chat_keys.view.keys
n=#calls
assert(view.open_pad()==true and since(n):find('show chat_quick true',1,true)
    and since(n):find('input true chat mouse',1,true),'open_pad: the input with the mouse cursor, for the chips')
assert(chips[1].l=='Follow me' and chips[1].st=='focus' and chips[9].l=='Keyboard')
view.pad('left'); assert(chips[9].st=='focus'); for _=1,3 do view.pad('right') end; assert(chips[3].st=='focus')
view.pad('select'); assert(model.take(60)=='\u{E000}3 Ready' and rows[12].s=='[21:04] You: Ready' and view.is_open())
view.pad('up'); assert(chips[3].st=='focus','up on the top row stays')
view.pad('down'); assert(chips[6].st=='focus'); view.pad('down'); assert(chips[9].st=='focus' and view.is_open())
view.pad('down'); assert(calls[#calls]=='show chat_quick false' and since(n):find('show chat_keys true',1,true))
-- The pad buttons are named the PlayStation way on every pad (one scheme, Schizo 3 Dec 2026): SB's glyph images, or
-- their names while a glyph texture is missing (game run of 4 Dec 2026: "LB Shift", "Y Space" on a DualSense).
local glyphs=built.chat_keys.view.glyphs
assert(keys[1][1].l=='1' and keys[5][1].l=='L1 Shift' and keys[5][4].l=='Circle Delete'
    and keys[5][3].l=='Triangle Space','no glyph texture: the PlayStation names')
assert(not glyphs[1].on and not glyphs[3].on and not glyphs[4].on and not glyphs[2].on,'no glyph shown')
assert(keys[1][1].st=='focus' and keys[5][2].l=='àé¿' and keys[5][5].l=='Send' and keys[5][6].l=='Replies')
view.pad('down'); view.pad('select'); assert(box.text=='q')
view.pad('tab_left'); view.pad('right'); view.pad('select'); assert(box.text=='qW')
view.pad('refresh'); assert(box.text=='qW ')
view.pad('tab_right'); view.pad('select'); assert(box.text=='qW ë' and keys[5][2].l=='abc')
view.pad('back'); assert(box.text=='qW ' and view.is_open())
box.text=('a'):rep(200); view.pad('select'); assert(box.text==('a'):rep(200),'200 bytes: nothing typed')
box.text='hi'; for _=1,3 do view.pad('down') end; for _=1,3 do view.pad('right') end   -- row 5, the Send key
assert(keys[5][5].st=='focus')
view.pad('select'); assert(model.take(61)=='hi' and box.text=='')
view.pad('back'); assert(not view.is_open() and calls[#calls]:find('chat',1,true),'B on an empty line closes')
clock=41; view.tick(clock)
view.open_pad(); chips[2].hover=true; view.pad('click'); chips[2].hover=nil
assert(model.take(62)=='\u{E000}2 Wait here','a click sends the chip')
view.pad('down'); view.pad('down'); view.pad('down'); keys[5][6].hover=true; view.pad('click'); keys[5][6].hover=nil
assert(chips[2].st=='normal' and chips[8].st=='focus','a click on Replies: the strip again')
view.pad('back'); assert(not view.is_open(),'B on the strip closes')
clock=43; view.tick(clock); n=#calls
assert(view.open_pad('keys')==true and since(n):find('show chat_keys true',1,true)
    and not since(n):find('show chat_quick true',1,true),'open_pad keys: straight on the keyboard')
-- The glyph textures found later: the keyboard shown again looks for them again; the words alone beside them.
glyphs_found=true
keys[5][6].hover=true; view.pad('click'); keys[5][6].hover=nil -- Replies: the strip.
for _=1,3 do view.pad('down') end -- Past the strip's last row: the keyboard again.
local DS='/Game/Art/UI/Texture/Interaction/DualSense/KeyIcon_DualSense_Gamepad_'
assert(keys[5][1].l=='Shift' and keys[5][3].l=='Space' and keys[5][4].l=='Delete','glyphs found: the words alone')
assert(glyphs[1].on and glyphs[1].tex.path==DS..'LeftShoulder.KeyIcon_DualSense_Gamepad_LeftShoulder'
    and glyphs[3].on and glyphs[3].tex.path==DS..'FaceButton_Top.KeyIcon_DualSense_Gamepad_FaceButton_Top'
    and glyphs[4].on and glyphs[4].tex.path==DS..'FaceButton_Right.KeyIcon_DualSense_Gamepad_FaceButton_Right'
    and not glyphs[2].on and not glyphs[5].on and not glyphs[6].on,'L1, Triangle and Circle drawn')
n=#calls
keys[5][6].hover=true; view.pad('click'); keys[5][6].hover=nil
assert(since(n):find('show chat_quick true',1,true),'its Replies key: the strip')
view.pad('back'); assert(not view.is_open())
clock=42; view.tick(clock)
box.text=''; view.open(); n=#calls
view.pad('select'); assert(model.take(63)==nil and since(n):find('show chat_quick true',1,true),
    'opened by Enter: the first pad word shows the strip and does nothing else')
view.close()
-- The keyboard and the mouse on the box opened by Enter (no pad): Tab (replies) shows the strip with the mouse
-- cursor, its chip sent as the pad's A sends it; Tab again hides it, the typing and the draft kept. A click shows it
-- the same way, a click on a chip sends that chip.
clock=43; view.tick(clock)
view.open(); box.text='draft'; view.tick(clock+1); n=#calls
assert(not view.strip(),'opened by Enter: no strip')
view.replies()
assert(view.strip() and since(n):find('show chat_quick true',1,true)
    and since(n):find('input false chat',1,true) and since(n):find('input true chat mouse',1,true),
    'Tab: the strip, the input taken again with the mouse cursor')
assert(chips[1].st=='focus' and view.is_open())
view.pad('right'); view.pad('select'); assert(model.take(64)=='\u{E000}2 Wait here' and box.text=='draft' and view.is_open(),
    'Tab, Right, Enter (select): the second chip sent, the draft kept')
box.text='hi'; n=#calls; view.replies()
assert(not view.strip() and since(n):find('show chat_quick false',1,true) and box.text=='hi' and view.is_open()
    and not since(n):find('input',1,true),'Tab again: back to typing, the draft kept, the input not taken again')
n=#calls; view.replies(); assert(view.strip() and not since(n):find('input',1,true),'The cursor already shown')
view.close(); clock=45; view.tick(clock)
box.text=''; view.open(); view.tick(clock+1); n=#calls
view.pad('click')
assert(view.strip() and since(n):find('show chat_quick true',1,true) and since(n):find('input true chat mouse',1,true),
    'A click on the box opened by Enter: the strip with the mouse cursor')
chips[4].hover=true; view.pad('click'); chips[4].hover=nil
assert(model.take(65)=='\u{E000}4 Thanks!' and view.is_open(),'A click on a chip sends it')
view.close(); assert(not view.strip(),'closed: no strip')
-- Quick replies: the wire keeps the English line; the feed shows the reader's language, hers and ours, again
-- after a language change. An unknown id shows its English text without the marker.
view.close(); state.language=nil; clock=30; view.tick(clock); view.open(); view.close()
local got=model.receive('Kaanta',Quick.encode(4),70); view.slow(70)
assert(got.quick==4 and got.plain=='Thanks!' and rows[12].s=='[21:04] Kaanta: Thanks!',rows[12].s)
while model.take(1e9) do end -- Lines waiting from the French test above.
assert(model.send(Quick.encode(1),70))
view.slow(70.25); assert(rows[12].s=='[21:04] You: Follow me' and rows[11].s=='[21:04] Kaanta: Thanks!')
local out=model.take(2e9); assert(out=='\u{E000}1 Follow me','English on the wire: '..tostring(out))
got=model.receive('Kaanta','\u{E000}9 x',71); view.slow(71)
assert(got.quick==nil and got.plain=='x' and rows[12].s=='[21:04] Kaanta: x','unknown id: the plain text')
state.language='fr-FR'; view.open()
assert(rows[11].s=='[21:04] Vous : Suis-moi' and rows[10].s=='[21:04] Kaanta : Merci !')
view.close()
-- Online (the SBO realm): the box's hint names /c and /g; a line typed with /c or /g shows the global mark in front,
-- as a player's line to the whole server does; a line without it goes to the players near with no mark, as does a
-- player's channel line. Back in a Coop session, its hint.
model.session(true,true)
view.open()
assert(box.hint=='À proximité · /c ou /g : tout le serveur · Tab : réponses',box.hint)
box.text='/c  à tous'; view.send()
assert(rows[12].s=='[21:04] [Global] Vous : à tous',rows[12].s)
box.text='/G  salut'; view.send()
assert(rows[12].s=='[21:04] [Global] Vous : salut',rows[12].s)
-- The slowmode at 5 s (wire 9): a third to the whole server at once stays in the box. The feed gets nothing. The box's
-- right end shows the global mark and the seconds left in place of the byte counter, down to nothing at 0. Then
-- Enter sends it.
local slow=built.chat.view.slow
model.slowmode(5)
box.text='/g encore'; view.send()
assert(view.is_open() and box.text=='/g encore' and rows[12].s=='[21:04] [Global] Vous : salut',box.text)
assert(slow.s=='[Global] 5 s' and slow.c=='grey' and count.s=='',slow.s)
box.text=('a'):rep(205); view.slow(73.25); assert(slow.s=='[Global] 3 s' and count.s=='','The countdown wins the slot')
view.slow(76); assert(slow.s=='' and count.s=='205/200','At 0: the counter back')
box.text='/g encore'; view.send()
assert(box.text=='' and rows[12].s=='[21:04] [Global] Vous : encore' and slow.s=='[Global] 5 s',rows[12].s)
box.text='près'; view.send()
assert(rows[12].s=='[21:04] Vous : près',rows[12].s)
model.receive('Kaanta','loin',80,'global'); view.slow(80)
assert(rows[12].s=='[21:04] [Global] Kaanta : loin' and rows[12].c=='teal',rows[12].s)
model.receive('Kaanta','carte',80,'channel'); view.slow(80)
assert(rows[12].s=='[21:04] Kaanta : carte',rows[12].s)
do
    local t1,s1=model.take(3e9)
    local t2,s2=model.take(4e9)
    local t3,s3=model.take(5e9)
    local t4,s4=model.take(6e9)
    assert(t1=='à tous' and s1=='global 1' and t2=='salut' and s2=='global 2' and t3=='encore' and s3=='global 3'
        and t4=='près' and s4=='say')
end
-- The relay refused "encore" (its slowed): red with the seconds it gave, the countdown from them. "près" came after.
model.slowed(9,3,80); view.slow(80)
assert(rows[9].s=='[21:04] [Global] Vous : encore (non envoyé : attendez 9 s)' and rows[9].c=='red',rows[9].s)
assert(rows[10].s=='[21:04] Vous : près' and rows[10].c=='white' and slow.s=='[Global] 9 s',rows[10].s)
model.slowmode(0); view.slow(80.25); assert(slow.s=='','Off: no countdown')
view.close(); model.session(true)
view.open(); assert(box.hint=='Message · Entrée : envoyer · Tab : réponses · Échap : fermer','A Coop session: its hint')
view.close()
-- sbo off: closed, nothing more asked of the kit (kit.stop gives the input back).
n=#calls
view.stop()
clock=20; view.tick(clock)
assert(not view.is_open() and #calls==n)

os.date=date
-- The line helpers live in core/line.lua: these names are its functions.
local Line=require('core.line')
assert(Chat.clean==Line.clean and Chat.wrap==Line.wrap and Chat.columns==Line.columns)
-- Chat.entry: M.chat_wheel, run by the function wheel's Chat (main/functions.lua) and LB + D-pad Left (main/input.lua).
-- Its title is the menu's Chat row word; run with no device opens the box on its keyboard (open_pad('keys')), a
-- refusal's words shown, no box a refusal.
do
    local T=require('ui.text')
    local asked
    local box={open_pad=function(m) asked=m; return true end}
    local e=Chat.entry(function() return box end)
    assert(e.title(T.en)==T.en.row.chat)
    local ok,message,shown=e.run()
    assert(ok==true and asked=='keys' and shown==nil,'opened on its keyboard')
    box.open_pad=function() return false,'Pas de session','No session' end
    ok,message,shown=e.run()
    assert(ok==false and message=='chat: No session' and shown=='Pas de session','a refusal: its words shown')
    box=nil
    ok,message=e.run()
    assert(ok==false and message=='chat: no chat box','no box: refused')
end
-- The device that asked (main/functions.lua's wheel: 'key' for the closet key, 'pad' for D-pad Right; main/input.lua's
-- LB + D-pad Left: 'pad'): a key gets the box for typing (open(), the Enter path), no pad keyboard; a pad or no device
-- open_pad('keys'). A quiet refusal of the box (no words: again within 10 s, the root not up) gives shown false, so
-- nothing is said.
do
    local how
    local box={open=function(m) how='open:'..tostring(m); return true end,
        open_pad=function(m) how='pad:'..m; return true end}
    local e=Chat.entry(function() return box end)
    local ok,message=e.run('key')
    assert(ok==true and message=='chat: opened' and how=='open:nil','a key: the box for typing, no pad keyboard')
    ok=e.run('pad')
    assert(ok==true and how=='pad:keys','a pad: the pad keyboard')
    box.open=function() return false,'Pas de session','No session' end
    local shown
    ok,message,shown=e.run('key')
    assert(ok==false and message=='chat: No session' and shown=='Pas de session','a key refusal: its words shown')
    box.open_pad=function() return false end
    ok,message,shown=e.run('pad')
    assert(ok==false and message=='chat: not opened' and shown==false,'a quiet refusal: nothing to say')
end
stdout:write('chat_test ok\n')
