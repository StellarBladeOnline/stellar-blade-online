-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/economy/online.lua over a fake API client (online.entry's entry_api), fake files and a fake clock:
-- each call's route and body (no amount ever), the outbox pending before the post and done after, a result sent again
-- while the server does not answer, a crash's open run closed with quit, the start and the join, a refusal, the
-- request's Online fields, the buy, the server's state for SP's menu.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Online=require('online.modes.sp.economy.online')
local Contract=require('online.modes.sp.economy.contract')
local T=require('ui.text').en

local R,Q,S='S\\sbo-result.txt','F\\sbo-sp-request.txt','F\\sbo-sp-online.txt'
local NULL=setmetatable({},{__tostring=function() return 'null' end}) -- entry_api's null (online/entry/api.lua's).
local OUT='F\\sbo-sp-online-7656.txt'
local TIERS={{tier=1,open=true,stage='BC_RL_D1',name='One'},{tier=2,open=true,stage='BC_RL_D2',name='Two'}}
local CAT={items={{id='d1_c1',tier=1,kind='colour',name='Colour 1',owned=true,needs={}},
    {id='d2_a1',tier=2,kind='accessory',name='Acc 1',owned=false,needs={'d1_c1'}}},cleared={[1]=9,[2]=9},tiers=TIERS}
local STATE={seeds=40,tiers={{tier=1,open=true,clears=1,subwins=0,best=20},{tier=2,open=true,clears=0,subwins=0,best=7}},
    owned={}}

local function fake()
    local f={files={},calls={},told={},logs={},now=0,ready=true,char='c1',trip=false}
    f.api={call=function(verb,path,body,done)
            if f.pending then return false,'a call runs' end
            f.pending={verb=verb,path=path,body=body,done=done}
            f.calls[#f.calls+1]=f.pending
            return true
        end,
        busy=function() return f.pending~=nil end,
        ready=function() return f.ready end,
        character=function() return f.char end,null=NULL}
    f.answer=function(status,v)
        local p=assert(f.pending,'no call waits')
        f.pending=nil
        p.done(status,v)
    end
    f.e=Online.new({api=function() return f.api end,
        local_={tiers=function() return TIERS end,catalogue=function() return CAT end,installed=function() return true end,
            requested=function() end,ended=function() end,unrequest=function() return true end,
            paid_up=function(id)
                assert(id=='7656')
                if f.unpaid then return false,f.unpaid end
                return true
            end},
        files={read=function(p) return f.files[p] end,
            write=function(p,t) f.files[p]=t return true end,
            remove=function(p)
                if f.files[p]==nil then return nil,'no file',2 end
                f.files[p]=nil
                return true
            end,
            rename=function(a,b) f.files[b],f.files[a]=f.files[a],nil return true end},
        folder='F',sp_folder='S',status=function() return 'mod=x steamid=7656\nslot=online index=0\n' end,
        trip=function() return f.trip end,tell=function(b) f.told[#f.told+1]=b(T) end,
        log=function(m) f.logs[#f.logs+1]=m end,clock=function() return f.now end,now=function() return 1000 end})
    return f
end
local function result(t)
    local kv={run='sp-3',steamid='7656',slot='0',tier='1',waves='20',subboss='1',final='1',ended='clear',role='solo',
        open='1'}
    for k,v in pairs(t or {}) do kv[k]=v end
    local out={'version=1'}
    for _,k in ipairs({'run','steamid','slot','tier','waves','subboss','final','ended','role','open'}) do
        out[#out+1]=k..'='..kv[k]
    end
    return table.concat(out,'\n')..'\n'
end
-- No body of any call names an amount: the server decides every one.
local function no_amount(f)
    for _,c in ipairs(f.calls) do
        for k in pairs(c.body or {}) do
            assert(k~='seeds' and k~='paid' and k~='price' and k~='amount',c.path..' sends '..k)
        end
    end
end
local f,ok,why

-- the state: read once signed in, kept for SP's menu, the tiers' open from it, the offers on its clears and owned set
f=fake()
assert(f.e.tiers()==nil and select(2,f.e.list())~=nil)
f.e.tick()
assert(f.calls[1].verb=='GET' and f.calls[1].path=='/v1/me/sp' and f.calls[1].body==nil)
f.answer(200,STATE)
assert(f.files[S]=='version=1\ntier=1|1|1|0|20\ntier=2|1|0|0|7\n',f.files[S])
local tiers=f.e.tiers()
assert(tiers[1].stage=='BC_RL_D1' and tiers[1].open==true and tiers[2].open==true)
local v
ok,v=f.e.list()
assert(ok and v.points==40 and v.cleared[1]==1 and v.cleared[2]==0)
-- SP's local owned mark (d1_c1 owned in the catalogue) counts for nothing in Online; tier 2 has no clear: locked.
assert(v.offers[1].id=='d1_c1' and v.offers[1].owned==false and v.offers[2].locked==true)
assert(f.e.seeds()==true and select(2,f.e.seeds()):find('40 Beta Seeds',1,true))
f.now=1 f.e.tick()
assert(#f.calls==1,'the state is read again before REFRESH')
f.now=Online.REFRESH f.e.tick()
assert(#f.calls==2 and f.calls[2].path=='/v1/me/sp')
f.answer(0,nil)
assert(f.e.tiers(),'a failed read keeps the last state')
-- forget(): out of Online the file goes and the state with it
f.e.forget()
assert(f.files[S]==nil and f.e.tiers()==nil)

-- a result: into the outbox (pending) before its post, done once the server took it; the paid notice
f=fake()
f.e.tick() f.answer(200,STATE)
f.files[R]=result()
f.now=2 f.e.tick()
assert(f.files[OUT]=='sp-3 pending solo clear 20 1 1 1\n',f.files[OUT])
local c=f.calls[2]
assert(c.verb=='POST' and c.path=='/v1/me/sp/runs/sp-3/result',c.path)
assert(c.body.ended=='clear' and c.body.waves==20 and c.body.subboss==true and c.body.final==true and c.body.joined==1)
f.answer(200,{verdict='ok',paid=40,seeds=80,unlocked={2}})
assert(f.files[OUT]=='sp-3 done solo clear 20 1 1 1\n',f.files[OUT])
assert(f.told[1]==T.spseeds.paid:format(40,80),tostring(f.told[1]))
f.now=4 f.e.tick()
assert(f.calls[3].path=='/v1/me/sp','after a result the state is read again (unlocks)')
f.answer(200,STATE)
f.now=6 f.e.tick()
assert(#f.calls==3,'a done result is never sent again')
no_amount(f)

-- won: the end page's summary of SP's result, also of a lost run: her own loss, or a guest's whose host's run ended with
-- no win. None for a leave or another run.
f=fake()
for _,c in ipairs({{ended='clear',lost=false},{ended='host',lost=false,role='guest'},{ended='fail',lost=true,final='0',waves='7',subboss='0'},
        {ended='host',lost=true,final='0',waves='7',subboss='0',role='guest'}}) do
    f.files[R]=result({ended=c.ended,final=c.final,waves=c.waves,subboss=c.subboss,role=c.role})
    local w=f.e.won('sp-3')
    assert(w and w.lost==c.lost and w.waves==tonumber(c.waves or 20) and w.name=='One',c.ended..' has no right page')
end
f.files[R]=result({ended='left',final='0'}); assert(f.e.won('sp-3')==nil)
f.files[R]=result(); assert(f.e.won('sp-4')==nil)

-- invites: a server that says so gets one ask for each guest of the run. Her place is sure once it said yes. A refusal
-- that a retry cannot change is never asked again. No answer, a busy one or a 429 is asked again after INVITE s.
f=fake()
assert(f.e.invites()==false)
f.e.tick() f.answer(200,STATE)
assert(f.e.invites()==false,'an older server takes no invite')
f=fake()
f.e.tick()
f.answer(200,{seeds=40,tiers=STATE.tiers,owned={},invites=true})
assert(f.e.invites()==true)
f.trip=true
assert(f.e.invite('sp-5','22')==nil)
c=f.calls[2]
assert(c.verb=='POST' and c.path=='/v1/me/sp/runs/sp-5/invite' and c.body.character=='c1' and c.body.steamid=='22')
assert(f.e.invite('sp-5','22')==nil and f.e.invite('sp-5','33')==nil and #f.calls==2,'two calls at a time')
f.answer(200,{run='sp-5',steamid='22'})
assert(f.e.invite('sp-5','22')==true and #f.calls==2,'an invited guest is asked again')
f.e.invite('sp-5','33') f.answer(409,{error='full'})
assert(f.e.invite('sp-5','33')==false and #f.calls==3)
for i,status in ipairs({0,503,429}) do
    f.e.invite('sp-5','44') assert(#f.calls==3+i)
    f.answer(status,nil)
    f.now=f.now+Online.INVITE-1 assert(f.e.invite('sp-5','44')==nil and #f.calls==3+i)
    f.now=f.now+1
end
f.e.invite('sp-6','22') assert(f.calls[#f.calls].path=='/v1/me/sp/runs/sp-6/invite','an invite counts for one run')
f.answer(200,{})
f.char=nil assert(f.e.invite('sp-7','22')==nil and f.pending==nil,'an invite with no character')

-- the server down: the result waits and goes again every POST s; a 404 ends it as refused
f=fake()
f.e.tick() f.answer(200,STATE)
f.files[R]=result({run='sp-9',ended='fail',waves='7',final='0',subboss='0'})
f.now=2 f.e.tick()
f.answer(0,nil)
assert(f.files[OUT]:find('^sp%-9 pending'))
local n0=#f.calls
f.now=4 f.e.tick()
assert(#f.calls==n0,'a waiting result is not sent before POST s')
f.now=2+Online.POST f.e.tick()
assert(f.calls[#f.calls].path=='/v1/me/sp/runs/sp-9/result')
f.answer(404,{error='no_run'})
assert(f.files[OUT]:find('^sp%-9 refused'),f.files[OUT])
-- a 409 away (stage 2: she is not seated in the run's region when she posts) keeps the line pending; it goes again
-- after POST s and is taken once she is back
f=fake()
f.e.tick() f.answer(200,STATE)
f.files[R]=result({run='sp-8'})
f.now=2 f.e.tick()
f.answer(409,{error='away'})
assert(f.files[OUT]:find('^sp%-8 pending'),f.files[OUT])
n0=#f.calls
f.now=4 f.e.tick()
assert(#f.calls==n0,'an away result is not sent again before POST s')
f.now=2+Online.POST f.e.tick()
assert(f.calls[#f.calls].path=='/v1/me/sp/runs/sp-8/result')
f.answer(200,{verdict='ok',paid=40,seeds=80})
assert(f.files[OUT]:find('^sp%-8 done'),f.files[OUT])
-- a Coop result (no sp- id) never reaches the outbox
f.files[R]=result({run='7656-0-5-1'})
f.now=100 f.e.tick()
assert(not f.files[OUT]:find('7656%-0'),f.files[OUT])

-- a crash: the server's open run with no result here is closed with quit (left for a guest); not while a trip is on
f=fake()
f.trip=true
f.e.tick() f.answer(200,{seeds=0,tiers=STATE.tiers,owned={},open_run={run='sp-5',tier=1,role='host'}})
assert(f.files[OUT]==nil,'a trip on: the open run is ours')
f.trip=false
f.now=Online.REFRESH f.e.tick() f.answer(200,{seeds=0,tiers=STATE.tiers,owned={},open_run={run='sp-5',tier=1,role='guest'}})
assert(f.files[OUT]=='sp-5 pending guest left 0 0 0 1\n',f.files[OUT])
-- a guest's game that crashed in wave 7 after she joined at wave 4: the waves SP's wave file names go with left. The file
-- of another run, or of a host's, counts for nothing.
for _,case in ipairs({{'run=sp-5 wave=7 seq=4 state=run joined=4','guest','guest left 7 0 0 4'},
    {'run=sp-5 wave=0 seq=0 state=hold joined=1','guest','guest left 0 0 0 1'},
    {'run=sp-4 wave=7 seq=4 state=run joined=4','guest','guest left 0 0 0 1'},
    {'run=sp-5 wave=7 seq=4 state=run joined=1','host','solo quit 0 0 0 1'}}) do
    f=fake()
    f.files['S\\sbo-wave.txt']=case[1]..'\n'
    f.e.tick() f.answer(200,{seeds=0,tiers=STATE.tiers,owned={},open_run={run='sp-5',tier=1,role=case[2]}})
    assert(f.files[OUT]=='sp-5 pending '..case[3]..'\n',case[1]..': '..f.files[OUT])
end
-- with SP's result of that run on disk the result goes, not quit
f=fake()
f.files[R]=result({run='sp-6',ended='fail',waves='3',final='0'})
f.e.tick()
assert(f.calls[1].path=='/v1/me/sp/runs/sp-6/result')

-- the start: solo and host name the character, the tier and the guest; the answer's run id; no amount
f=fake()
f.e.tick() f.answer(200,STATE)
f.trip=true -- run/run.lua's ask phase: wiring.lua's trip() is true from the start on.
local got
ok=f.e.ask(2,'host',nil,'76561',function(run,o2,w) got={run=run,open=o2,word=w} end)
assert(ok==true)
c=f.calls[#f.calls]
assert(c.path=='/v1/me/sp/runs' and c.body.character=='c1' and c.body.tier==2 and c.body.guest=='76561')
f.answer(201,{run='sp-14',tier=2,expires_at=7200})
assert(got.run=='sp-14' and got.open==true)
-- solo: guest null (the server takes exactly character, guest and tier)
f.e.ask(1,'solo',nil,nil,function(run) got={run=run} end)
assert(f.calls[#f.calls].body.guest==NULL)
f.answer(201,{run='sp-15',tier=1})
-- guest: the join of the host's run; open is the server's
f.e.ask(2,'guest','sp-14',nil,function(run,o2) got={run=run,open=o2} end)
c=f.calls[#f.calls]
assert(c.path=='/v1/me/sp/runs/sp-14/join' and c.body.character=='c1' and c.body.tier==nil)
f.answer(200,{run='sp-14',tier=2,open=false})
assert(got.run=='sp-14' and got.open==false)
-- refusals: the server's word; no answer; a lost start's open run closed with quit
f.e.ask(3,'solo',nil,nil,function(run,w2,word) got={run=run,why=w2,word=word} end)
f.answer(403,{error='locked'})
assert(got.run==nil and got.word=='locked' and got.why:find('this tier is locked',1,true),tostring(got.why))
-- stage 2's seat check of a solo start (her server in enforce): the log names it
f.e.ask(1,'solo',nil,nil,function(run,w2,word) got={run=run,why=w2,word=word} end)
f.answer(409,{error='not_seated'})
assert(got.word=='not_seated' and got.why:find('not seated in the shared world',1,true),tostring(got.why))
f.e.ask(1,'solo',nil,nil,function(run,w2) got={run=run,why=w2} end)
f.answer(0,nil)
assert(got.run==nil and got.why=='the SBO server does not answer')
f.e.ask(1,'solo',nil,nil,function(run,w2,word) got={word=word} end)
f.answer(409,{error='run_open',run='sp-11'})
assert(got.word=='run_open' and f.files[OUT]:find('sp%-11 pending solo quit 0 0 0 1'),tostring(f.files[OUT]))
-- once the trip ended, the next work posts that quit at once and reads the state again
f.trip=false
local n1=#f.calls
f.now=f.now+Online.EVERY f.e.tick()
assert(#f.calls==n1+1 and f.calls[#f.calls].path=='/v1/me/sp/runs/sp-11/result',f.calls[#f.calls].path)
f.answer(200,{verdict='quit',paid=0,seeds=40})
f.now=f.now+Online.EVERY f.e.tick()
assert(f.calls[#f.calls].path=='/v1/me/sp','the state is read again after a run_open')
f.answer(200,STATE)
f.trip=true
f.e.ask(1,'solo',nil,nil,function(run,w2) got={why=w2} end)
f.answer(429,{error='rate_limited',retry_after=42})
assert(got.why:find('try again in 42 s',1,true),got.why)
-- not asked: the client busy or not signed in (asked again), no character (not)
f.api.call('GET','/x',nil,function() end)
local again
ok,why,again=f.e.ask(1,'solo',nil,nil,function() end)
assert(ok==false and again==true,tostring(why))
f.answer(200,{})
f.ready=false
ok,why,again=f.e.ask(1,'solo',nil,nil,function() end)
assert(ok==false and again==true and why:find('sign-in',1,true))
f.ready=true f.char=nil
ok,why,again=f.e.ask(1,'solo',nil,nil,function() end)
assert(ok==false and again==false and why:find('Play again',1,true))
assert(f.e.check()==false)
f.char='c1'
assert(f.e.check()==true)
no_amount(f)

-- a result left pending by a server stop goes before the start, in the ask phase (no tick runs then); the start after it
f=fake()
f.e.tick() f.answer(200,STATE)
f.files[R]=result({run='sp-8',ended='fail',waves='4',final='0',subboss='0'})
f.now=2 f.e.tick()
f.answer(0,nil)
f.trip=true
f.now=2+Online.POST
ok,why,again=f.e.ask(1,'solo',nil,nil,function(run) got={run=run} end)
assert(ok==false and again==true and f.calls[#f.calls].path=='/v1/me/sp/runs/sp-8/result',f.calls[#f.calls].path)
ok,why,again=f.e.ask(1,'solo',nil,nil,function(run) got={run=run} end)
assert(ok==false and again==true,'asked again while the post waits')
f.answer(200,{verdict='ok',paid=4,seeds=44})
assert(f.files[OUT]:find('^sp%-8 done'),f.files[OUT])
ok=f.e.ask(1,'solo',nil,nil,function(run) got={run=run} end)
assert(ok==true and f.calls[#f.calls].path=='/v1/me/sp/runs')
f.answer(201,{run='sp-12',tier=1})
assert(got.run=='sp-12')

-- the request: online=1, the server's open, slot 0; a raid is not in Online
f=fake()
ok,why=f.e.request(2,'guest',nil,'sp-14','sp-14',false)
assert(ok and why=='sp-14')
local rq=assert(Contract.request(f.files[Q]))
assert(rq.online==true and rq.open==false and rq.slot==0 and rq.steamid=='7656' and rq.party==nil and rq.role=='guest')
ok,why=f.e.request(1,'solo','raid','sp-1',nil,true)
assert(ok==false and why:find('not in Online',1,true))
-- a Coop result the local ledger does not hold yet: no start, no request over it (SP would write over that result)
f.files[Q]=nil
f.unpaid='the last Coop run of Survival Protocol is not paid yet'
ok,why=f.e.check()
assert(ok==false and why==f.unpaid,tostring(why))
ok,why=f.e.request(1,'solo',nil,'sp-2',nil,true)
assert(ok==false and why==f.unpaid and f.files[Q]==nil,tostring(why))
f.unpaid=nil
assert(f.e.check()==true and f.e.request(1,'solo',nil,'sp-2',nil,true))
-- abandon: a run the server made that no trip plays
f.e.abandon('sp-20','host')
assert(f.files[OUT]:find('sp%-20 pending host quit 0 0 0 1'),f.files[OUT])
-- done: a run the outbox names, posted or not
assert(f.e.done('sp-20') and not f.e.done('sp-2'))

-- the buy: the item and an idem key, never a price; the answer's seeds and owned set; a refusal's notice
f=fake()
f.e.tick() f.answer(200,{seeds=100,tiers=STATE.tiers,owned={}})
ok,why=f.e.buy(1)
assert(ok and why:find('Colour 1',1,true),tostring(why))
c=f.calls[#f.calls]
assert(c.path=='/v1/me/sp/buy' and c.body.item=='d1_c1' and c.body.idem=='7656-1000-1')
f.answer(200,{seeds=85,owned={'d1_c1'}})
assert(f.told[#f.told]==T.sp.online.bought:format('Colour 1',85),f.told[#f.told])
assert(f.files[S]:find('owned=d1_c1',1,true) and select(2,f.e.list()).offers[1].owned==true)
ok,why=f.e.buy('d1_c1')
assert(ok==false and why=='already owned')
-- d2_a1: tier 2 has no clear on the server: refused here, nothing asked
local n=#f.calls
ok,why=f.e.buy('d2_a1')
assert(ok==false and #f.calls==n,tostring(why))
no_amount(f)
-- the server refuses the buy: its word on screen, the state unchanged
f=fake()
f.e.tick() f.answer(200,{seeds=100,tiers=STATE.tiers,owned={}})
assert(f.e.buy(1))
f.answer(402,{error='seeds'})
assert(f.told[#f.told]==T.sp.online.buy_refused:format('seeds') and select(2,f.e.list()).points==100)
print('online.modes.sp economy/online_test ok')
