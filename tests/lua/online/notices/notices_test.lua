-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/notices.lua on fakes, ticked each 0.25 s: GET /v1/notices once a sign-in, then GET /v1/announcements
-- every 60 s while signed in, not seated, the API client ready and free; the banner shows one announcement at a time,
-- the lowest id first, for 8, 12 or 20 s from when it shows, with one sound; a lost or new view shows it again from the
-- start; an announcement that ends while shown goes at once; sbo off hides it and calls nothing; a failure is logged
-- once. The Notices block: none before a sign-in, then Read again (its value says the last answer) and the notices;
-- Read again asks them at the next tick. New notices at a sign-in: the banner says how many after the live
-- announcements. The Appeal row of a sanction that keeps the sign-in: a second Select within 3 s posts the appeal
-- first at the next free tick; its pane then says the server's answer. A chat sanction in the notices' answer: the
-- banner says the mute once, as a warning, with its end or none and its reason. The relay's mute (the rmute= line): at
-- once on the banner in front of an announcement, its reason, rule and case, a line in the chat's feed; its end said
-- only after a mute was said; none from the first read; one mute said once whichever way it came. The sanction card:
-- each tick hands the status to the card's view (show, hide, slow); sbo off stops it.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Notices=require('online.notices.notices')
local T=require('ui.text')
local FAR=9e15//1 -- A to far ahead of the fake PC clock.
local NULL=setmetatable({},{__tostring=function() return 'null' end}) -- The API client's JSON null.

-- A world of fakes: s.t the clock, s.ms the PC's ms, s.calls the GETs asked, s.done the answer that waits, s.up the
-- banner shown, s.head and s.text its words, s.shows its shows, s.sounds, s.logs.
local function setup(status)
    local s={t=0,ms=1000000,status=status or 'auth=off 0 0 0\n',relay=nil,seated=false,ready=true,busy=false,
        calls={},sounds={},logs={},up=false,shows=0,view={},feed={}}
    s.api={call=function(verb,path,body,done)
            assert(verb~='GET' or body==nil)
            s.calls[#s.calls+1]=verb..' '..path
            s.body=body
            s.done=done
            return true
        end,
        ready=function() return s.ready end,
        busy=function() return s.busy or s.done~=nil end,null=NULL}
    s.banner={up=function() return s.view end,
        put=function(head,text,level) s.head,s.text,s.level=head,text,level end,
        show=function(now) assert(now==s.t); s.up=true; s.shows=s.shows+1 end,
        hide=function() s.up=false end}
    s.n=Notices.new({api=function() return s.api end,relay=function() return s.relay end,
        seated=function() return s.seated end,status=function() return s.status end,title=function() return s.title end,
        banner=function() return s.banner end,sound=function(name) s.sounds[#s.sounds+1]=name end,
        words=function() return T.en end,clock=function() return s.t end,now_ms=function() return s.ms end,
        log=function(line) s.logs[#s.logs+1]=line end,card=function() return s.card end,
        flow_card=function() return s.flow_card end,
        tell=function(build) s.feed[#s.feed+1]=build(T.en) end})
    -- n ticks (1 by default), the clock 0.25 s further before each.
    function s.tick(n,off)
        for _=1,n or 1 do
            s.t,s.ms=s.t+0.25,s.ms+250
            s.n.tick(off)
        end
    end
    function s.answer(status,v)
        local done=s.done
        s.done=nil
        done(status,v)
    end
    return s
end
local function ann(id,level,text,to) return {id=id,level=level or 'info',text=text or 'Hi',from=0,to=to or FAR} end

-- Calls: none before the sign-in; the notices first, then the announcements every 60 s.
local s=setup('auth=signing 0 0 0\n')
s.tick(8)
assert(#s.calls==0)
s.status='auth=ok 0 0 0\n'
s.tick()
assert(#s.calls==1 and s.calls[1]=='GET /v1/notices')
s.tick(4)
assert(#s.calls==1,'one call at a time')
s.answer(200,{notices={}})
s.tick()
assert(#s.calls==2 and s.calls[2]=='GET /v1/announcements')
s.answer(200,{announcements={}})
s.tick(239)
assert(#s.calls==2,'none before 60 s')
s.tick()
assert(#s.calls==3 and s.calls[3]=='GET /v1/announcements')
assert(s.n.state().signed and #s.logs==0)
-- The owner's local test build writes auth=local ok: signed in too.
s=setup('auth=local ok 0 0 0\n')
s.tick()
assert(s.calls[1]=='GET /v1/notices' and s.n.state().signed)
-- A failed notices call is asked again 60 s later; its failure is logged once.
s.answer(0,nil)
s.tick(240)
assert(#s.calls==2 and s.calls[2]=='GET /v1/announcements','the announcements while the notices wait')
s.answer(200,{announcements={}})
s.tick()
assert(#s.calls==3 and s.calls[3]=='GET /v1/notices')
s.answer(0,nil)
assert(#s.logs==1 and s.logs[1]=='/v1/notices: no answer, asked again in 60 s',s.logs[1])
-- Seated on the relay: the notices only. Not ready or busy: no call.
s=setup('auth=ok 0 0 0\n')
s.seated=true
s.tick()
s.answer(200,{notices={}})
s.tick(480)
assert(#s.calls==1)
s=setup('auth=ok 0 0 0\n')
s.ready=false
s.tick(8)
assert(#s.calls==0)
s.ready,s.busy=true,true
s.tick(8)
assert(#s.calls==0)
s.busy=false
s.tick()
assert(#s.calls==1)
-- No API client (online.entry off): no call.
s=setup('auth=ok 0 0 0\n')
s.api=nil
s.tick(8)
assert(#s.calls==0)

-- The banner: a warning for 12 s from its show, its head and text, one sound.
s=setup()
s.relay={ann(1,'warn','Restart in 10 minutes')}
s.tick()
assert(s.up and s.head=='Warning' and s.text=='Restart in 10 minutes' and s.level=='warn' and s.shows==1)
assert(#s.sounds==1 and s.sounds[1]=='alert')
s.tick(47)
assert(s.up,'shown at 11.75 s')
s.tick()
assert(not s.up,'hidden at 12 s')
s.tick(400)
assert(not s.up and s.shows==1 and #s.sounds==1,'shown to the end: not again while the relay still lists it')
local st=s.n.state()
assert(st.live==1 and st.done==1 and st.notices==0 and st.new==0 and not st.signed)
-- Info for 8 s with the chat sound, urgent for 20 s.
for level,secs in pairs({info=8,urgent=20}) do
    s=setup()
    s.relay={ann(1,level)}
    s.tick()
    assert(s.up and s.head==T.en.notices.levels[level] and s.sounds[1]==Notices.SOUND[level])
    s.tick(secs*4-1)
    assert(s.up,level)
    s.tick()
    assert(not s.up,level)
end
-- Two at once: the lowest id first, the next once it hid.
s=setup()
s.relay={ann(2,'info','Two'),ann(1,'info','One')}
s.tick()
assert(s.text=='One' and s.shows==1)
s.tick(31)
assert(s.text=='One' and s.up)
s.tick()
assert(s.text=='Two' and s.up and s.shows==2 and #s.sounds==2)
s.tick(32)
assert(not s.up and s.shows==2)
-- No view yet: nothing shows until the banner is up.
s=setup()
s.view=nil
s.relay={ann(1,'warn')}
s.tick(8)
assert(s.shows==0 and #s.sounds==0)
s.view={}
s.tick()
assert(s.up and s.shows==1)
-- The view replaced at 5 s: shown again, for 12 s from then; no second sound.
s=setup()
s.relay={ann(1,'warn')}
s.tick()
s.tick(19)
s.view={}
s.tick()
assert(s.up and s.shows==2 and #s.sounds==1)
s.tick(47)
assert(s.up)
s.tick()
assert(not s.up)
-- The view lost at 5 s: hidden; back at 9 s: shown 12 s more; no second sound.
s=setup()
s.relay={ann(1,'warn')}
s.tick()
s.tick(19)
s.view=nil
s.tick()
assert(not s.up)
s.tick(15)
s.view={}
s.tick()
assert(s.up and s.shows==2 and #s.sounds==1)
s.tick(47)
assert(s.up)
s.tick()
assert(not s.up)
-- The relay's list drops the shown one: hidden at the next tick, not shown again.
s=setup()
s.relay={ann(1,'urgent')}
s.tick(4)
assert(s.up)
s.relay={}
s.tick()
assert(not s.up)
s.relay={ann(1,'urgent')}
s.tick(100)
assert(not s.up and s.shows==1)
-- The server's answer drops it: the same.
s=setup('auth=ok 0 0 0\n')
s.view=nil
s.tick()
s.answer(200,{notices={}})
s.tick()
assert(s.calls[2]=='GET /v1/announcements')
s.answer(200,{announcements={ann(7,'warn','From the server')}})
s.tick(218)
s.view={}
s.tick()
assert(s.up and s.text=='From the server')
s.tick(21)
assert(#s.calls==3 and s.up)
s.answer(200,{announcements={}})
s.tick()
assert(not s.up and s.shows==1)
-- Past its to: never shown.
s=setup()
s.relay={ann(1,'info','Old',s.ms)}
s.tick(8)
assert(s.shows==0)
-- sbo off: hidden, no call.
s=setup('auth=ok 0 0 0\n')
s.relay={ann(1,'urgent')}
s.tick()
assert(s.up and #s.calls==1)
s.answer(200,{notices={}})
s.tick(8,true)
assert(not s.up and #s.calls==1)
-- The announcements answer 404 twice: one log line.
s=setup('auth=ok 0 0 0\n')
s.tick()
s.answer(200,{notices={}})
s.tick()
s.answer(404,nil)
s.tick(240)
assert(#s.calls==3)
s.answer(404,nil)
assert(#s.logs==1 and s.logs[1]=='/v1/announcements: http 404, asked again in 60 s',s.logs[1])
-- A refused call is logged once a route; each is asked again 60 s later.
s=setup('auth=ok 0 0 0\n')
local call,asks=s.api.call,0
s.api.call=function() asks=asks+1; return false,'a call runs' end
s.tick(8)
assert(asks==2 and #s.logs==2 and s.logs[1]=='/v1/notices: not asked: a call runs',s.logs[1])
assert(s.logs[2]=='/v1/announcements: not asked: a call runs',s.logs[2])
s.tick(232)
assert(asks==2)
s.tick(4)
assert(asks==4 and #s.logs==2)
s.api.call=call
s.tick(240)
assert(#s.calls==1 and s.calls[1]=='GET /v1/notices')

-- The Notices block: none before the first sign-in; then Read again first, Not read yet until the first answer.
local w=T.en.notices
s=setup('auth=signing 0 0 0\n')
s.tick()
assert(s.n.block(T.en)==nil)
s.status='auth=ok 0 0 0\n'
s.tick()
local b=s.n.block(T.en)
assert(b.id=='notices' and b.label=='Notices' and #b.rows==1)
local r=b.rows[1]
assert(r.id=='refresh' and r.text=='Read again' and r.shown=='Not read yet' and r.desc==w.about and r.press==s.n.ask)
-- Two notices, one new: the count, then the notices newest first.
s.answer(200,{notices={{id=4,kind='message',sanction_id=NULL,at=1764120000,read_at=NULL,body={text='Hello'}},
    {id=3,kind='message',sanction_id=NULL,at=1764000000,read_at=1764000100,body={text='Older'}}}})
b=s.n.block(T.en)
assert(#b.rows==3 and b.rows[1].shown=='2' and b.rows[2].id=='4' and b.rows[2].shown=='New' and b.rows[3].id=='3')
assert(b.rows[2].desc=='Hello Written on 2025-11-26.',b.rows[2].desc)
local st=s.n.state()
assert(st.notices==2 and st.new==1)
-- Read again while signed in: the notices at the next tick.
s.tick()
assert(s.calls[2]=='GET /v1/announcements')
s.answer(200,{announcements={}})
local ok,why=b.rows[1].press()
assert(ok==true and why=='Reading your notices from the SBO server.',why)
s.tick()
assert(#s.calls==3 and s.calls[3]=='GET /v1/notices')
-- A failed answer: its words, the notices kept.
s.answer(500,nil)
b=s.n.block(T.en)
assert(b.rows[1].shown==w.failed and #b.rows==3)
-- Asked again 60 s later (the announcements answered meanwhile); an empty answer: None.
for _=1,240 do
    s.tick()
    if s.done and s.calls[#s.calls]=='GET /v1/announcements' then s.answer(200,{announcements={}}) end
end
assert(s.calls[#s.calls]=='GET /v1/notices' and s.done)
s.answer(200,{notices={}})
b=s.n.block(T.en)
assert(b.rows[1].shown=='None' and #b.rows==1)
-- Signed out: Read again refuses with the way to sign in; the block stays for this Lua load.
s.status='auth=off 0 0 0\n'
s.tick()
ok,why=s.n.ask()
assert(ok==false and why==w.signed_out)
assert(s.n.block(T.en).id=='notices')

-- New notices at a sign-in: after the announcement shown, Notices with how many for 8 s, the chat sound.
local function unread(n)
    local list={}
    for k=1,n do list[k]={id=k,kind='message',sanction_id=NULL,at=1764120000,read_at=NULL,body={text='m'}} end
    list[#list+1]={id=99,kind='message',sanction_id=NULL,at=1764000000,read_at=1764000100,body={text='old'}}
    return {notices=list}
end
s=setup('auth=ok 0 0 0\n')
s.relay={ann(1,'warn','Restart')}
s.tick()
assert(s.text=='Restart' and s.calls[1]=='GET /v1/notices')
s.answer(200,unread(2))
s.tick(47)
assert(s.text=='Restart' and s.up)
s.tick()
assert(s.up and s.head=='Notices' and s.text=='2 new notices. Read them on the Online tab of the pause menu.'
    and s.level=='info' and s.shows==2 and s.sounds[2]=='chat',s.text)
s.tick(31)
assert(s.up)
s.tick()
assert(not s.up and s.shows==2)
s.tick(400)
assert(not s.up and s.shows==2,'said once')
-- One new: its own words. None new: no banner.
s=setup('auth=ok 0 0 0\n')
s.tick()
s.answer(200,unread(1))
s.tick()
assert(s.up and s.text=='1 new notice. Read it on the Online tab of the pause menu.')
s=setup('auth=ok 0 0 0\n')
s.tick()
s.answer(200,unread(0))
s.tick(40)
assert(s.shows==0)
-- Read again with new notices: no banner. A second sign-in asks again and says them.
s.tick()
if s.done then s.answer(200,{announcements={}}) end
assert(s.n.ask())
s.tick()
assert(s.calls[#s.calls]=='GET /v1/notices')
s.answer(200,unread(3))
s.tick(40)
assert(s.shows==0,'a press: no banner')
s.status='auth=signing 0 0 0\n'
s.tick()
s.status='auth=ok 0 0 0\n'
s.tick()
if s.done and s.calls[#s.calls]=='GET /v1/announcements' then s.answer(200,{announcements={}}); s.tick() end
assert(s.calls[#s.calls]=='GET /v1/notices' and s.done,s.calls[#s.calls])
s.answer(200,unread(2))
s.tick()
assert(s.up and s.text=='2 new notices. Read them on the Online tab of the pause menu.')
-- A lost view hides it; it shows again from the start, with no second sound.
s.view=nil
s.tick()
assert(not s.up)
s.view={}
s.tick()
assert(s.up and s.shows==2 and #s.sounds==1)
s.tick(31)
assert(s.up)
s.tick()
assert(not s.up)

-- The Appeal row: under a chat sanction that offers an appeal, none under a play sanction with no end.
local APPEAL='One appeal within 6 months, from the Notices page in game.'
local function sanctions()
    return {notices={{id=12,kind='sanction',sanction_id=7,at=1764120000,read_at=1764120100,
            body={decision='sanction',scope='chat',starts=1764120000,ends=1764206400,reason='Insults',appeal=APPEAL}},
        {id=11,kind='sanction',sanction_id=6,at=1764000000,read_at=1764000100,
            body={decision='sanction',scope='play',starts=1764000000,ends=NULL,reason='Speed hack',
                appeal='No appeal from the game: you cannot sign in while this suspension lasts.'}}}}
end
-- A world signed in, seated (no announcements call), its notices read; the Appeal row's press.
local function appealing()
    local x=setup('auth=ok 0 0 0\n')
    x.seated=true
    x.tick()
    x.answer(200,sanctions())
    function x.row() return x.n.block(T.en).rows[3] end
    return x
end
s=appealing()
b=s.n.block(T.en)
assert(#b.rows==4 and b.rows[2].id=='12' and b.rows[3].id=='appeal 12' and b.rows[4].id=='11')
r=b.rows[3]
assert(r.text=='Appeal' and r.shown=='' and r.desc==w.appeal_about)
-- One Select: the confirm, no call. A second within 3 s: sending, then the POST with the body of the contract.
ok,why=r.press()
assert(ok==true and why=='Select again within 3 s to send your appeal.',why)
s.tick(4)
assert(#s.calls==1)
ok,why=s.row().press()
assert(ok==true and why==nil and s.row().desc==w.appeal_sending)
s.tick()
assert(#s.calls==2 and s.calls[2]=='POST /v1/appeals',s.calls[2])
local keys=0
for _ in pairs(s.body) do keys=keys+1 end
assert(keys==2 and math.type(s.body.sanction_id)=='integer' and s.body.sanction_id==7
    and s.body.text==Notices.APPEAL_TEXT and #s.body.text>=1 and #s.body.text<=1000)
assert(s.row().desc==w.appeal_sending)
ok,why=s.row().press()
assert(ok==false and why==w.appeal_sending,'no second appeal while one runs')
-- Accepted: its words; Select then only says them again.
s.answer(200,{appeal=31})
assert(s.row().desc=='Appeal sent. The staff answer comes as a notice.')
assert(s.logs[#s.logs]=='/v1/appeals for sanction 7: http 200: sent',s.logs[#s.logs])
ok,why=s.row().press()
assert(ok==false and why==w.appeal_sent)
ok,why=s.row().press()
s.tick(40)
assert(#s.calls==2)
-- Already appealed, too late: their words, no other call.
for status,v in pairs({[409]={{error='already_appealed'},'This sanction was already appealed.'},
        [403]={{error='too_late'},'Too late to appeal: more than 6 months passed since the decision.'}}) do
    s=appealing()
    s.row().press(); s.row().press()
    s.tick()
    s.answer(status,v[1])
    assert(s.row().desc==v[2],status)
    ok,why=s.row().press()
    assert(ok==false and why==v[2])
    s.row().press()
    s.tick(40)
    assert(#s.calls==2,status)
end
-- Any other answer: failed; Select twice sends it again.
for _,a in ipairs({{404,{error='unknown_sanction'},'/v1/appeals for sanction 7: http 404 unknown_sanction: failed'},
        {500,{error='server_error'},'/v1/appeals for sanction 7: http 500 server_error: failed'},
        {0,nil,'/v1/appeals for sanction 7: no answer: failed'},{403,{error='banned'}},{409,{error='other'}},
        {200,{appeal='x'}},{400,{error='bad_request'}}}) do
    s=appealing()
    s.row().press(); s.row().press()
    s.tick()
    s.answer(a[1],a[2])
    assert(s.row().desc=='The SBO server did not take your appeal. Select to try again.',a[1])
    if a[3] then assert(s.logs[#s.logs]==a[3],s.logs[#s.logs]) end
    ok,why=s.row().press()
    assert(ok==true and why==w.appeal_confirm)
    s.row().press()
    s.tick()
    assert(#s.calls==3 and s.calls[3]=='POST /v1/appeals')
end
-- The call refused: failed, logged.
s=appealing()
s.api.call=function() return false,'a call runs' end
s.row().press(); s.row().press()
s.tick()
assert(s.row().desc==w.appeal_failed and s.logs[#s.logs]=='/v1/appeals for sanction 7: not asked: a call runs')
-- A second Select after 3 s only asks again.
s=appealing()
s.row().press()
s.tick(13)
ok,why=s.row().press()
assert(ok==true and why==w.appeal_confirm)
s.tick()
assert(#s.calls==1)
-- The client busy or not ready: the appeal waits; once free it goes before the notices asked again.
s=appealing()
s.busy=true
s.row().press(); s.row().press()
assert(s.n.ask())
s.tick(8)
assert(#s.calls==1 and s.row().desc==w.appeal_sending)
s.busy,s.ready=false,false
s.tick(8)
assert(#s.calls==1)
s.ready=true
s.tick()
assert(#s.calls==2 and s.calls[2]=='POST /v1/appeals')
s.answer(200,{appeal=1})
s.tick()
assert(#s.calls==3 and s.calls[3]=='GET /v1/notices')
-- Signed out: Select refuses with the way to sign in. No API client (online.entry off): refused as failed.
s=appealing()
s.status='auth=off 0 0 0\n'
ok,why=s.row().press()
assert(ok==false and why==w.signed_out)
s=appealing()
s.api=nil
ok,why=s.row().press()
assert(ok==false and why==w.appeal_failed)

-- The mute: the first chat sanction of the answer on the banner once, as a warning, after the live announcements.
s=setup('auth=ok 0 0 0\n')
s.tick()
s.answer(200,{notices={},sanctions={{scope='play',['until']=NULL,reason='x'},
    {scope='chat',['until']=1764206400,reason='Insults <b>in</b> chat'}}})
s.tick()
local c=T.en.card
local function until_s(t) return c.mute_head:format(os.date('%Y-%m-%d %H:%M',t)) end
assert(s.up and s.level=='warn' and s.head==until_s(1764206400) and
    s.text==c.reason:format('Insults bin/b chat')..'\n'..c.signed,s.text)
s.tick(48)
assert(not s.up,'gone after 12 s')
-- The same mute in a later answer: never said again this Lua load. Another end or reason: said.
local function again(sanctions)
    if s.done then s.answer(200,{announcements={}}) end -- The announcements call the free ticks asked.
    assert(s.n.ask())
    s.tick()
    assert(s.calls[#s.calls]=='GET /v1/notices' and s.done)
    s.answer(200,{notices={},sanctions=sanctions})
    s.tick()
end
again({{scope='chat',['until']=1764206400,reason='Insults <b>in</b> chat'}})
assert(not s.up,'the same mute is said once a Lua load')
again({{scope='chat',['until']=1764300000,reason='Insults <b>in</b> chat'}})
assert(s.up and s.head==until_s(1764300000) and s.text==c.reason:format('Insults bin/b chat')..'\n'..c.signed)
s.tick(48)
again({{scope='chat',['until']=NULL,reason='Spam'}})
assert(s.up and s.head==c.mute_head_permanent and s.text==c.reason:format('Spam')..'\n'..c.signed)
assert(#s.feed==0,'the sign-in\'s mute goes on the banner only')

-- The relay's mute (realm wire 8): the first read only remembers the count (a Lua load says none again).
local SPAM='5370616d'
local function muted(n,stop,rule,case,reason)
    return 'auth=ok 0 0 0\nrmute='..n..' mute 0 '..stop..' '..case..' '..rule..' '..reason..'\n'
end
s=setup(muted(1,1795651200000,'322e31',31,SPAM))
s.tick()
s.answer(200,{notices={}})
s.tick(2)
assert(not s.up and #s.feed==0)
-- An announcement on the banner. A new mute: at once, in front of it, as a warning with its reason, rule and case;
-- one line in the chat's feed with its end.
s.relay={ann(1,'info','Maintenance')}
s.tick()
assert(s.up and s.text=='Maintenance')
s.status=muted(2,1795651200000,'322e31',31,SPAM)
s.tick()
assert(s.up and s.level=='warn' and s.head==until_s(1795651200) and
    s.text==c.reason:format('Spam')..'\n'..c.rule:format('2.1')..' · '..c.signed_case:format(31),s.text)
assert(#s.feed==1 and s.feed[1]==until_s(1795651200) and s.sounds[#s.sounds]=='alert')
s.tick(48)
assert(s.up and s.text=='Maintenance','the announcement cut short shows again from the start')
s.tick(32)
assert(not s.up)
-- Its end: the chat is open again, on the banner as an info and in the feed.
s.status='auth=ok 0 0 0\nrmute=3 end\n'
s.tick()
assert(s.up and s.level=='info' and s.head==c.chat_open and s.text=='' and s.feed[2]==c.chat_open)
s.tick(40)
assert(not s.up)
-- A mute with no end, no rule, no case and a reason the server's cleaning left empty.
s.status=muted(4,-1,'-',0,'-')
s.tick()
assert(s.up and s.head==c.mute_head_permanent and s.text==c.reason:format(c.no_reason)..'\n'..c.signed)
assert(s.feed[3]==c.mute_head_permanent)
-- An end with no mute said since the Lua load: nothing. The fallback's mute said: its end is said.
s=setup(muted(5,1795651200000,'-',0,SPAM))
s.tick()
s.status='auth=ok 0 0 0\nrmute=6 end\n'
s.tick()
s.answer(200,{notices={}})
s.tick(2)
assert(not s.up and #s.feed==0,'never said muted: no end said')
s=setup(muted(5,1795651200000,'-',0,SPAM))
s.tick()
s.answer(200,{notices={},sanctions={{scope='chat',['until']=1795651200,reason='Spam'}}})
s.tick()
assert(s.up and s.head==until_s(1795651200))
s.tick(48)
-- The same mute from the relay after the sign-in said it: not said again.
s.status=muted(6,1795651200000,'-',0,SPAM)
s.tick()
assert(not s.up and #s.feed==0)
s.status='auth=ok 0 0 0\nrmute=7 end\n'
s.tick()
assert(s.up and s.head==c.chat_open and s.feed[1]==c.chat_open)
-- The other way round: the relay's mute said while seated, then a Read again's answer naming the same end: not said
-- again, on the banner or in the feed.
s=setup(muted(8,1795651200000,'-',0,SPAM))
s.tick()
s.answer(200,{notices={}})
s.tick(2)
s.status=muted(9,1795651200000,'-',0,SPAM)
s.tick()
assert(s.up and s.head==until_s(1795651200) and #s.feed==1)
s.tick(48)
assert(not s.up)
again({{scope='chat',['until']=1795651200,reason='Spam'}})
assert(not s.up and #s.feed==1,'the relay said it: the answer does not say it again')

-- The sanction card: each tick hands the status to its view; the shown hold's card shows, then hides once the hold
-- ended; sbo off stops the view.
s=setup('auth=ok 0 0 0\nrcard=1 kick 0 0 0 - 5370616d\nokick=wait 1\n')
local seen={}
s.card={shown=function() return seen.id end,pressed=function() return seen.pressed end,
    show=function(card,hold,id) seen.card,seen.hold,seen.id,seen.shows=card,hold,id,(seen.shows or 0)+1 end,
    hide=function(how) seen.id,seen.how=nil,how end,slow=function() seen.slows=(seen.slows or 0)+1 end,
    stop=function() seen.stopped=true end}
s.tick()
assert(seen.id==nil and seen.slows==1)
s.status='auth=ok 0 0 0\nrcard=1 kick 0 0 0 - 5370616d\nokick=shown 1\n'
s.tick()
assert(seen.id=='kick 1' and seen.hold==true and seen.card.reason=='Spam' and seen.slows==2)
s.tick()
assert(seen.id=='kick 1' and seen.slows==3,'shown once')
-- Return to title pressed: the status still says shown until the native part ends the hold; never shown again.
seen.id,seen.pressed=nil,'kick 1'
s.tick(3)
assert(seen.id==nil and seen.shows==1,'not shown again after the press')
s.status='auth=ok 0 0 0\nrcard=1 kick 0 0 0 - 5370616d\nokick=none 1\n'
s.tick()
assert(seen.id==nil and seen.shows==1)
seen.id='kick 1'
s.tick()
assert(seen.id==nil and seen.how=='close')
-- A realm join refused for a ban: its card at the title, with no pause, once the return ended.
s.status='auth=ok 0 0 0\nrcard=2 ban 0 -1 0 - 78\nokick=wait 2\n'
s.tick()
assert(seen.id==nil)
s.status,s.title='auth=ok 0 0 0\nrcard=2 ban 0 -1 0 - 78\nokick=none 2\n',true
s.tick()
assert(seen.id=='realm 2' and seen.hold==false)
-- A call of the Online flow refused for a ban (online.entry's entry_card): its card once closed the other, no pause.
s.flow_card={n=1,kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='x'}
s.tick()
assert(seen.id=='realm 2')
seen.id=nil
s.tick()
assert(seen.id=='entry 1' and seen.hold==false and seen.card==s.flow_card)
s.tick(1,true)
assert(seen.stopped)
print('notices_test ok')
