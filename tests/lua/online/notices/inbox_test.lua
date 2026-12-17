-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/inbox.lua over the bodies of SBO-Server docs/api.md (GET /v1/notices): each kind's row in English, a
-- missing field, New until the Lua load ends, the newest 20 first, invalid notices left out; an Appeal row under each
-- sanction that offers an appeal and keeps the sign-in or gives it back, none under a play sanction with no end.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Inbox=require('online.notices.inbox')
local T=require('ui.text')
local w=T.en
local null=setmetatable({},{__tostring=function() return 'null' end}) -- The API client's JSON null.
local AT=1764120000 -- 2025-11-26.

local function one(kind,body,read_at)
    local i=Inbox.new()
    local unread=i.take({{id=1,kind=kind,sanction_id=null,at=AT,read_at=read_at or null,body=body}},null)
    return i.rows(w)[1],unread,i
end
local function desc(kind,body) return one(kind,body).desc end
local written=' Written on 2025-11-26.'

-- A sanction: its scope, start, end and reason; no end; a scope this SBO does not know shows as it is.
local r,unread=one('sanction',{decision='sanction',scope='play',starts=AT,ends=1764724800,reason='Speed hack'})
assert(unread==1 and r.id=='1' and r.text=='Sanction' and r.shown=='New' and r.press==nil)
assert(r.desc=='Play sanction from 2025-11-26 to 2025-12-03. Reason: Speed hack'..written,r.desc)
assert(desc('sanction',{scope='chat',starts=AT,ends=null,reason='Insults'})
    =='Chat sanction from 2025-11-26 to no end. Reason: Insults'..written)
assert(desc('sanction',{scope='voice',starts=AT,ends=null,reason='x'})
    =='voice sanction from 2025-11-26 to no end. Reason: x'..written)
-- A missing field reads None; a null body is an empty one.
assert(desc('sanction',{scope='chat',ends=null})=='Chat sanction from None to no end. Reason: None'..written)
assert(desc('lift',null)=='None sanction lifted. Reason: None'..written)
-- The other kinds.
assert(desc('lift',{decision='lift',scope='build',starts=AT,ends=null,reason='Fixed'})
    =='Building sanction lifted. Reason: Fixed'..written)
assert(one('lift',{}).text=='Sanction lifted')
r=one('appeal_answer',{answer='keep',reason='The logs show it.'})
assert(r.text=='Appeal answer' and r.desc=='Staff kept the sanction after your appeal. Their answer: The logs show it.'
    ..written,r.desc)
assert(desc('appeal_answer',{answer='lift',reason='Our mistake.'})
    =='Staff lifted the sanction after your appeal. Their answer: Our mistake.'..written)
assert(desc('appeal_answer',{answer='later',reason='x'})=='This notice needs a newer SBO to show.'..written)
r=one('report_outcome',{outcome='action_taken',reports={42,57}})
assert(r.text=='Report outcome' and r.desc=='Staff acted on the case your report joined.'..written)
assert(desc('report_outcome',{outcome='no_action',reports={42}})
    =='Staff closed the case your report joined with no action.'..written)
r=one('message',{text='Hello'})
assert(r.text=='Staff message' and r.desc=='Hello'..written)
assert(desc('name_reset',{decision='name_reset',reason='Rule 3'})=='Staff reset your SBO name. Reason: Rule 3'..written)
assert(desc('removal',{decision='removal',check='speed'})
    =='An SBO check took you out of the shared world for one session.'..written)
r=one('character_rename',{old='Fia',new='Lyra',reason='Offensive character name'})
assert(r.text=='Character renamed'
    and r.desc=='Staff renamed your character Fia to Lyra. Reason: Offensive character name'..written,r.desc)
-- A kind this SBO does not know.
r=one('hide',{})
assert(r.text=='Notice' and r.desc=='This notice needs a newer SBO to show.'..written)
-- Read before: the day, not New.
r,unread=one('message',{text='Hi'},AT+60)
assert(unread==0 and r.shown=='2025-11-26')

-- Two unread: take says 2. The next answer has their read_at set: both stay New this Lua load.
local i=Inbox.new()
local a={id=1,kind='message',at=AT,read_at=null,body={text='A'}}
local b={id=2,kind='message',at=AT+1,read_at=null,body={text='B'}}
assert(i.take({a,b},null)==2)
local n,new=i.counts()
assert(n==2 and new==2)
a.read_at,b.read_at=AT+5,AT+5
assert(i.take({a,b},null)==0)
local rows=i.rows(w)
assert(rows[1].shown=='New' and rows[2].shown=='New')
n,new=i.counts()
assert(n==2 and new==2)
-- An answer replaces the list.
assert(i.take({a},null)==0)
n,new=i.counts()
assert(n==1 and new==1 and #i.rows(w)==1)

-- 25 notices: the newest 20 first (the latest at, then the highest id); invalid ones left out.
i=Inbox.new()
local list={}
for k=1,25 do list[#list+1]={id=k,kind='message',at=AT+(k-1)//2,read_at=AT,body={text='n'..k}} end
list[#list+1]={id='x',kind='message',at=AT,read_at=null,body={}}
list[#list+1]={id=30,kind=5,at=AT,read_at=null,body={}}
list[#list+1]={id=31,kind='Message',at=AT,read_at=null,body={}}
list[#list+1]={id=32,kind=('a'):rep(33),at=AT,read_at=null,body={}}
list[#list+1]={id=33,kind='message',at='now',read_at=null,body={}}
list[#list+1]={id=34,kind='message',at=AT,read_at='never',body={}}
list[#list+1]={id=35,kind='message',at=AT,read_at=null,body='text'}
list[#list+1]='not a notice'
assert(i.take(list,null)==0)
rows=i.rows(w)
assert(#rows==20 and rows[1].id=='25' and rows[2].id=='24' and rows[3].id=='23' and rows[20].id=='6',rows[20].id)
n,new=i.counts()
assert(n==25 and new==0)

-- Appeal rows: under a sanction with the appeal text, its sanction id; under a play sanction with an end (appealed
-- once she signs in again after it); none under a play sanction with no end (the sign-in refused for good), one with no
-- sanction id, one with no appeal text or another kind. None without appeal.
local APPEAL='One appeal within 6 months, from the Notices page in game.'
local function sanction(id,sid,scope,appeal,kind,ends)
    return {id=id,kind=kind or 'sanction',sanction_id=sid,at=AT+id,read_at=AT,
        body={decision='sanction',scope=scope,starts=AT,ends=ends or null,reason='r',appeal=appeal}}
end
i=Inbox.new()
i.take({sanction(1,7,'chat',APPEAL),
    sanction(2,8,'play','One appeal within 6 months, from the Notices page in game. You cannot sign in during the '
        ..'suspension, so appeal after it ends.',nil,AT+259200),
    sanction(3,9,'play','No appeal from the game: you cannot sign in while this suspension lasts.'),
    sanction(4,null,'chat',APPEAL),sanction(5,10,'build',nil),sanction(6,11,'build',APPEAL,'lift'),
    sanction(7,12,'warning',APPEAL),sanction(8,0,'note',APPEAL)},null)
local asked={}
rows=i.rows(w,function(n) asked[#asked+1]=n; return {id='appeal '..n.id} end)
local ids={}
for k,row in ipairs(rows) do ids[k]=row.id end
assert(table.concat(ids,' ')=='8 7 appeal 7 6 5 4 3 2 appeal 2 1 appeal 1',table.concat(ids,' '))
assert(#asked==3 and asked[1].id==7 and asked[1].sanction==12 and asked[2].id==2 and asked[2].sanction==8
    and asked[3].id==1 and asked[3].sanction==7)
assert(#i.rows(w)==8,'no appeal maker: the notices only')
assert(Inbox.appealable({kind='sanction',sanction=7,body={scope='name',appeal=APPEAL}}))
assert(Inbox.appealable({kind='sanction',sanction=7,body={scope='play',ends=AT,appeal=APPEAL}}))
assert(not Inbox.appealable({kind='sanction',sanction=7,body={scope='play',appeal=APPEAL}}))
assert(not Inbox.appealable({kind='sanction',sanction=7,body={scope='play',ends=null,appeal=APPEAL}}))
print('notices_inbox_test ok')
