-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/online/record.lua over a fake entry_api: the Class answer read and refused; the key while unread,
-- read and absent (404 not_found); the texts choice.lua and store.lua read, through Choice and Store themselves; a
-- pick asked and answered; a step buy and skill use into the pending file and posted one a call, a refusal dropping
-- its line, no answer keeping it, an answer keeping the steps bought since; a respec asked with the cleared steps; a
-- variant's change refused; met; spent.
-- Idem keys differ between two Lua loads in the same second; the four character refusal words in every language.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Record=require('fight.classes.online.record')
local Choice=require('fight.classes.choice')
local Store=require('fight.classes.progress.store')

-- The answer read.
local CLASS={character='0123456789abcdef',class='vitalist',met=false,day='2026-12-17',got=10,used=4,
    trees={{class='vitalist',earned=6000,xp=5000,resets=0,steps='heal_pulse=1.0.0.0.0.0'}}}
local s=Record.take(CLASS)
assert(s.class=='vitalist' and s.met==false and s.got==10 and s.trees.vitalist.xp==5000)
assert(Record.take({class='wizard',got=0,used=0,trees={}}).class==nil,'an unknown class is none')
assert(Record.take(nil)==nil and Record.take({got=0,used=0})==nil and Record.take({trees={},got='x',used=0})==nil)
assert(Record.store_text(s)=='v2 day=2026-12-17 got=10 used=4 missions=1.0 last=-\n'
    ..'vitalist earned=6000 xp=5000 heal_pulse=1.0.0.0.0.0\n')
assert(Store.parse(Record.store_text(s)),'store.lua reads it')

-- A fake client: each call kept, answered by hand.
local calls,files,told,logs={},{},{},{}
local g={clock=0,ready=true,char='0123456789abcdef'}
local api={busy=function() return #calls>0 and not calls[#calls].answered end,ready=function() return g.ready end,
    character=function() return g.char end,
    call=function(verb,path,body,done) calls[#calls+1]={verb=verb,path=path,body=body,done=done} return true end}
local function answer(status,v)
    local c=calls[#calls]
    assert(c and not c.answered,'a call waits')
    c.answered=true
    c.done(status,v)
end
local r=Record.new({api=function() return g.api end,steamid=function() return '7656' end,
    read=function(n) return files[n] end,write=function(n,t) files[n]=t return true end,
    tell=function(f) told[#told+1]=f(require('ui.text').en) end,log=function(m) logs[#logs+1]=m end,
    clock=function() return g.clock end,now=function() return 1000 end})
-- No entry module: absent.
assert(r.state()=='absent' and select(2,r.key())=='online')
g.api=api
assert(r.state()=='unread' and select(2,r.key())=='server')
r.tick()
assert(#calls==1 and calls[1].verb=='GET' and calls[1].path=='/v1/me/class?character=0123456789abcdef')
local rev=r.rev()
answer(200,CLASS)
assert(r.state()=='open' and r.key()=='7656-online-0123456789abcdef' and r.rev()>rev)
assert(r.met()==false and r.spent()==1000)

-- choice.lua and store.lua over the record, read again at each rev.
local key=r.key()
local choice=Choice.new({save=function() return key end,read=function() return r.choice_text() end,
    write=function(_,text) return r.write_choice(text) end,rev=r.rev,
    cooling=function() end,fighting=function() return false end})
assert(choice.state()=='vitalist')
local ok,why=choice.pick('lancer')
assert(ok==false and why=='asked' and choice.state()=='vitalist','the pick waits for the answer')
assert(told[#told]==require('ui.text').en.classes.why_asked,'asked: a notice, the answer\'s follows')
assert(calls[2].path=='/v1/me/class/pick' and calls[2].body.class=='lancer' and calls[2].body.character==g.char)
ok,why=choice.pick('tachyon')
assert(ok==false and why=='calling','one call at a time')
local picked={} for k,v in pairs(CLASS) do picked[k]=v end
picked.class='lancer'
answer(200,picked)
assert(choice.state()=='lancer' and told[#told]=='Lancer is your class now.',tostring(told[#told]))
-- A refused pick: its words, the class stays.
assert(choice.pick('splicer')==false)
answer(409,{error='unknown_class'})
assert(choice.state()=='lancer' and told[#told]=='The SBO server refused it: unknown class.',told[#told])
calls={}
picked.class='vitalist'
r.tick() g.clock=100 r.tick()
answer(200,picked)

-- A step bought through store.lua: the pending file, then the post; the state has it at once.
local store=Store.new({save=function() return key end,read=function() return r.store_text() end,
    write=function(_,text) return r.write_store(text) end,keep=function() return false end,rev=r.rev,
    tier=function() return 1 end,day=function() return '2026-12-17' end,clock=function() return g.clock end,
    log=function(m) logs[#logs+1]=m end,say=function() end,online_free=function() return true end})
assert(store.state()=='open' and store.of('vitalist').xp==5000)
assert(store.buy('vitalist','heal_pulse',1)==true,'a step bought')
local FILE='sbo-class-online-0123456789abcdef.txt'
local line=files[FILE]
local idem,cost,steps=line:match('^(%S+) steps vitalist (%d+) (heal_pulse=2%.0%.0%.0%.0%.0)\n$')
assert(idem and steps,line)
assert(store.of('vitalist').xp==5000-tonumber(cost) and store.bought('heal_pulse')[1]==2,'counted at once')
g.clock=200 r.tick()
local c=calls[#calls]
assert(c.path=='/v1/me/class/steps' and c.body.idem==idem and c.body.cost==tonumber(cost) and c.body.steps==steps)
local after={} for k,v in pairs(picked) do after[k]=v end
after.trees={{class='vitalist',earned=6000,xp=5000-tonumber(cost),resets=0,steps=steps}}
answer(200,after)
assert(files[FILE]=='','the line is done')
-- Skill use: store.add's used into a use line (2 XP a use), posted; a 409 drops it with its words.
assert(store.add('vitalist',{used=6})==true)
assert(files[FILE]:match('^%S+ use 3\n$'),files[FILE])
g.clock=300 r.tick()
assert(calls[#calls].path=='/v1/me/class/use' and calls[#calls].body.uses==3)
answer(409,{error='no_class'})
assert(files[FILE]=='' and told[#told]=='The SBO server refused it: pick a class first.',told[#told])
-- No answer: the line stays and goes again after POST s.
assert(store.add('vitalist',{used=2})==true)
g.clock=400 r.tick()
answer(0,nil)
assert(files[FILE]:match(' use 1\n$'))
local n=#calls
g.clock=410 r.tick()
assert(#calls==n,'not before POST s')
g.clock=400+Record.POST r.tick()
assert(#calls==n+1 and calls[#calls].path=='/v1/me/class/use')
answer(200,after)
assert(files[FILE]=='')
-- Steps bought faster than the calls go: each answer, of a post or of a read, keeps the steps that still wait.
do
    calls,files={},{}
    local clock=0
    local f=Record.new({api=function() return api end,steamid=function() return '7656' end,
        read=function(x) return files[x] end,write=function(x,s2) files[x]=s2 return true end,tell=function() end,
        log=function() end,clock=function() return clock end})
    f.tick(); answer(200,CLASS)
    local st=Store.new({save=function() return f.key() end,read=function() return f.store_text() end,
        write=function(_,s2) return f.write_store(s2) end,keep=function() return false end,rev=f.rev,
        tier=function() return 6 end,day=function() return '2026-12-17' end,clock=function() return clock end,
        log=function() end,say=function() end,online_free=function() return true end})
    local function now() local p=st.of('vitalist') return p.skills.heal_pulse[1],p.xp end
    clock=Record.REFRESH+1; f.tick(); assert(calls[#calls].verb=='GET') -- A read on its way.
    assert(st.buy('vitalist','heal_pulse',1)==true and st.buy('vitalist','heal_pulse',1)==true)
    local n3,xp3=now(); assert(n3==3 and xp3<5000)
    answer(200,CLASS); local a1,b1=now(); assert(a1==3 and b1==xp3,'the read keeps both')
    clock=clock+Record.EVERY; f.tick(); local first=calls[#calls].body
    local class={}; for k,v in pairs(CLASS) do class[k]=v end
    class.trees={{class='vitalist',earned=6000,xp=5000-first.cost,resets=0,steps=first.steps}}
    answer(200,class); a1,b1=now(); assert(a1==3 and b1==xp3,'the first answer keeps the second step: '..a1)
    assert(st.buy('vitalist','heal_pulse',1)==true and now()==4,'the next click buys the fourth, not the third again')
    clock=clock+Record.EVERY; f.tick(); assert(calls[#calls].body.steps:match('=3%.'))
    answer(409,{error='xp'}); assert(now()==4,'dropped: read again once nothing waits')
    calls,files={},{}
end
-- A variant's on or off costs no XP: the server cannot keep it yet.
local text=r.store_text():gsub('(heal_pulse=[%d.]+)','%1:on')
local wrote,nope=r.write_store(text)
assert(wrote==false and nope=='variants' and not r.store_text():find(':on',1,true))
-- A respec: asked with the cleared steps, the store's own XP back after the answer.
g.clock=500 r.tick()
answer(200,after)
local done,no=store.respec('vitalist',function() return true end)
assert(done==false and no=='asked' and told[#told]==require('ui.text').en.classes.why_asked,tostring(no))
c=calls[#calls]
assert(c.path=='/v1/me/class/respec' and c.body.class=='vitalist' and c.body.steps=='heal_pulse=0.0.0.0.0.0',c.body.steps)
local back={} for k,v in pairs(after) do back[k]=v end
back.trees={{class='vitalist',earned=6000,xp=6000,resets=1,steps='heal_pulse=0.0.0.0.0.0'}}
answer(200,back)
assert(store.of('vitalist').xp==6000 and told[#told]=='The respec is done. Your XP is back.')
-- met: asked once.
r.meet()
assert(r.met()==true and calls[#calls].path=='/v1/me/class/met')
answer(200,back)
-- An SBO server without the routes: absent for this Lua load.
calls={}
local q=Record.new({api=function() return api end,steamid=function() return '7656' end,read=function() end,
    write=function() return true end,tell=function() end,log=function() end,clock=function() return 0 end})
q.tick()
answer(404,{error='not_found'})
assert(q.state()=='absent' and select(2,q.key())=='online')
-- 404 character_unknown is not that: read again later.
calls={}
local u=Record.new({api=function() return api end,steamid=function() return '7656' end,read=function() end,
    write=function() return true end,tell=function() end,log=function() end,clock=function() return 0 end})
u.tick()
answer(404,{error='character_unknown'})
assert(u.state()=='unread')
-- Idem keys: <SteamID>-<now>-<salt>-<count>. Two Lua loads within the same second make different keys, so a reload
-- never sends a key again that the server already took.
assert(idem:match('^7656%-1000%-%x%x%x%x%x%x%x%x%-%d+$'),idem)
local keys={}
for load=1,2 do
    calls={}
    local mine={}
    local l=Record.new({api=function() return api end,steamid=function() return '7656' end,
        read=function(n) return mine[n] end,write=function(n,t) mine[n]=t return true end,tell=function() end,
        log=function() end,clock=function() return 0 end,now=function() return 1000 end})
    l.tick()
    answer(200,CLASS)
    assert(l.write_store((l.store_text():gsub('used=4','used=6')))==true)
    keys[load]=mine[FILE]:match('^(%S+) use 1\n$')
    assert(keys[load],mine[FILE])
end
assert(keys[1]~=keys[2],keys[1])
-- Another call on the shared client at the tick (Survival Protocol's poll, every 2 s too, ticked first): the read goes
-- at the next 250 ms tick, not EVERY later, so two pollers in step never keep the record unread.
calls={}
local t=0
local other=true
local shared={busy=function() return other end,ready=function() return true end,character=function() return g.char end,
    call=api.call}
local q=Record.new({api=function() return shared end,steamid=function() return '7656' end,read=function() end,
    write=function() return true end,tell=function() end,log=function() end,clock=function() return t end})
q.tick()
assert(#calls==0,'busy: no call')
other=false
t=0.25
q.tick()
assert(#calls==1 and calls[1].path=='/v1/me/class?character=0123456789abcdef','the read at the next tick')
-- The server's refusal words of a call made for a character, in every language.
for lang,w in pairs(require('ui.text')) do
    if type(w)=='table' and w.classes then
        for _,k in ipairs({'bad_request','character_unknown','character_deleted','banned'}) do
            assert(type(w.classes.server.words[k])=='string',lang..' '..k)
        end
    end
end
print('fight.classes online/record_test ok')
