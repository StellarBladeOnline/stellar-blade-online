-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/card.lua, pure: the rcard= and acard= lines read (each field, the count 0, a broken line), the okick=
-- line; the card's texts for a kick, a ban with its rule, end, appeal and case, a permanent ban, a ban of the license
-- owner (never its rule, case or appeal), in every language with each format filled; < and > dropped for SB's rich
-- text; watch(): the hold's card while the hold shows (again after a Lua load), never again once its button was
-- pressed, hidden once it ends, a refused sign-in's card once per new count (none from the first read), waiting while
-- the hold's card shows, a realm card the hold did not show (a realm join refused for a ban) once at the title with no
-- pause; a reason the server's cleaning left empty read as no_reason; the rmute= line read, mute_watch() saying each
-- new message once (none from the first read); the notice of a live mute's card; the mute notice of a chat sanction.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Card=require('online.notices.card')
local T=require('ui.text')
local w=T.en.card

-- The lines, as online/mmo/card.h and online/auth/card.h write them.
local ban='rcard=2 ban 1 1764724800000 12 342e32 5370656564206861636b20696e206120507650206d61746368'
local c=Card.read('x=1\n'..ban..'\nokick=shown 3\n','rcard')
assert(c.n==2 and c.kind=='ban' and c.appeal and c['until']==1764724800000 and c.case==12 and c.rule=='4.2' and
    c.reason=='Speed hack in a PvP match')
assert(Card.read('rcard=0','rcard').n==0 and Card.read('acard=0','rcard')==nil and Card.read(nil,'rcard')==nil)
local owner=Card.read('acard=1 ban_owner 0 -1 0 - 78','acard')
assert(owner.kind=='ban_owner' and owner['until']==-1 and owner.rule=='' and owner.reason=='x')
-- A reason the server's cleaning left empty: - on the line.
assert(Card.read('rcard=1 kick 0 0 0 - -','rcard').reason=='')
for _,bad in ipairs({'rcard=1 warn 0 0 0 - 78','rcard=1 kick 2 0 0 - 78','rcard=1 mute 0 -1 0 - 78','rcard=1 kick 0 0 0 - 7',
        'rcard=1 kick 0 0 0 4 78','rcard=x kick 0 0 0 - 78','rcard=1 kick 0 0 0 - 78 9','rcard=1 kick 0 0.5 0 - 78'}) do
    assert(Card.read(bad,'rcard')==nil,bad)
end
assert(Card.hold('okick=shown 3').stage=='shown' and Card.hold('a\nokick=wait 7\n').n==7 and Card.hold('x')==nil)
assert(Card.hold('okick=shown 3 1').dimmed and not Card.hold('okick=shown 3 0').dimmed and Card.hold('okick=shown 3 1').n==3)

-- The texts. A kick: its reason and rule, SBO staff alone (no case). < and > dropped.
local kick={kind='kick',appeal=false,['until']=0,case=0,rule='4.2',reason='Spam <b>here</b>'}
local t=Card.texts(w,kick)
assert(t.title==w.title_kick and t.sign==w.signed and t.desc==w.reason:format('Spam bhere/b')..'\n'..w.rule:format('4.2'))
-- A ban with an end, an appeal and a case.
t=Card.texts(w,c)
assert(t.title==w.title_ban and t.sign==w.signed_case:format(12))
assert(t.desc==table.concat({w.reason:format(c.reason),w.rule:format('4.2'),
    w.ends:format(os.date('%Y-%m-%d %H:%M',1764724800)),w.appeal},'\n'),t.desc)
-- A permanent ban: no appeal line, Permanent in place of the end.
t=Card.texts(w,{kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='x'})
assert(t.desc==w.reason:format('x')..'\n'..w.permanent and t.sign==w.signed)
-- A ban of the license owner: the owner's lines, never its reason, rule, case or appeal.
t=Card.texts(w,{kind='ban_owner',appeal=true,['until']=1764724800000,case=9,rule='4.2',reason='Secret'})
assert(t.title==w.title_ban and t.sign==w.signed and not t.desc:find('Secret') and not t.desc:find('4.2'))
assert(t.desc==w.owner_body..'\n'..w.ends:format(os.date('%Y-%m-%d %H:%M',1764724800))..'\n'..w.owner_wait)
t=Card.texts(w,owner)
assert(t.desc==w.owner_body..'\n'..w.permanent)
-- No reason left after the server's cleaning: the words' own.
t=Card.texts(w,{kind='ban',appeal=false,['until']=-1,case=0,rule='',reason=''})
assert(t.desc==w.reason:format(w.no_reason)..'\n'..w.permanent)
-- Every language fills each format.
for lang,tw in pairs(T) do
    if type(tw)=='table' and tw.card then
        for _,card in ipairs({kick,c,owner}) do
            local x=Card.texts(tw.card,card)
            assert(x.title~='' and x.desc~='' and x.sign~='' and not x.desc:find('%%s'),lang)
        end
        assert(Card.mute(tw.card,{{scope='chat',['until']=1,reason='r'}},nil).text:find('r',1,true),lang)
        for _,live in ipairs({{['until']=1795651200000,case=31,rule='2.1',reason=''},
                {['until']=-1,case=0,rule='',reason='r'}}) do
            local x=Card.muted(tw.card,live)
            assert(x.head~='' and x.text~='' and not (x.head..x.text):find('%%s'),lang)
        end
        assert(tw.card.chat_open~='' and tw.card.no_reason~='',lang)
    end
end

-- watch(): the hold's card while the hold shows, again when the view lost it; hidden once the hold ends.
local step=Card.watch()
local rc='rcard=1 kick 0 0 0 - 5370616d\n'
assert(step(rc..'okick=wait 1\nacard=0\n',nil)==nil)
local a=step(rc..'okick=shown 1\nacard=0\n',nil)
assert(a.hold==true and a.id=='kick 1' and a.show.reason=='Spam')
assert(step(rc..'okick=shown 1\nacard=0\n','kick 1')==nil)
assert(step(rc..'okick=shown 1\nacard=0\n',nil).id=='kick 1','again after a Lua load or a lost view')
assert(step(rc..'okick=shown 1 1\nacard=0\n',nil).dimmed==true,'its dim made by an earlier Lua load')
assert(step(rc..'okick=none 1\nacard=0\n','kick 1')=='hide')
assert(step(rc..'okick=none 1\nacard=0\n',nil)==nil)
-- Pressed: never shown again while the native part has not ended the hold yet (no second popup, no second dim).
assert(step(rc..'okick=shown 1\nacard=0\n',nil,false,'kick 1')==nil)
assert(step(rc..'okick=shown 1\nacard=0\n',nil,false,'kick 0').id=='kick 1','another kick pressed: shown')
-- A realm card the hold did not show: a realm join refused for a ban. It waits for the title and the hold's end, then
-- shows once with no pause, asked until it is on screen. None from the first read (a Lua load).
step=Card.watch()
assert(step(rc..'okick=none 0\n',nil,true)==nil,'the first read only remembers')
local rb='rcard=2 ban 0 -1 0 - 78\n'
assert(step(rb..'okick=wait 1\n',nil,false)==nil,'in the world: none')
assert(step(rb..'okick=wait 1\n',nil,true)==nil,'the return still held: none')
assert(step(rb..'okick=none 1\n',nil,false)==nil,'not at the title yet: none')
a=step(rb..'okick=none 1\n',nil,true)
assert(a.hold==false and a.id=='realm 2' and a.show.kind=='ban')
assert(step(rb..'okick=none 1\n',nil,true).id=='realm 2','not on screen yet: asked again')
assert(step(rb..'okick=none 1\n','realm 2',true)==nil)
assert(step(rb..'okick=none 1\n',nil,true)==nil,'closed: never again')
-- A bye kicked card the hold showed never shows again at the title.
local rk='rcard=3 kick 0 0 0 - 78\n'
assert(step(rk..'okick=shown 2\n',nil,false).id=='kick 2')
assert(step(rk..'okick=none 2\n','kick 2',true)=='hide')
assert(step(rk..'okick=none 2\n',nil,true)==nil)
-- A refused sign-in's card: none from the first read (a Lua load), then once per new count, asked until it shows.
step=Card.watch()
assert(step('acard=2 ban 0 -1 0 - 78\nokick=none 0\n',nil)==nil,'the first read only remembers')
a=step('acard=3 ban 0 -1 0 - 78\nokick=none 0\n',nil)
assert(a.hold==false and a.id=='signin 3')
assert(step('acard=3 ban 0 -1 0 - 78\nokick=none 0\n',nil).id=='signin 3','not on screen yet: asked again')
assert(step('acard=3 ban 0 -1 0 - 78\nokick=none 0\n','signin 3')==nil)
assert(step('acard=3 ban 0 -1 0 - 78\nokick=none 0\n',nil)==nil,'closed: never again')
-- It waits while the hold's card shows; the hold's card takes the place of a sign-in's.
assert(step(rc..'acard=4 ban 0 -1 0 - 78\nokick=shown 2\n','signin 3').id=='kick 2')
assert(step(rc..'acard=4 ban 0 -1 0 - 78\nokick=shown 2\n','kick 2')==nil)
assert(step(rc..'acard=4 ban 0 -1 0 - 78\nokick=none 2\n','kick 2')=='hide')
assert(step(rc..'acard=4 ban 0 -1 0 - 78\nokick=none 2\n',nil).id=='signin 4')
-- A call of the Online flow refused for a ban (online.entry's entry_card): once per new count from the first (the
-- count starts with the Lua load), asked until it shows, waiting while another card shows.
step=Card.watch()
local ec={n=1,kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='x'}
assert(step('okick=none 0\n',nil,true,nil,nil)==nil)
a=step('okick=none 0\n',nil,true,nil,ec)
assert(a.hold==false and a.id=='entry 1' and a.show==ec)
assert(step('okick=none 0\n',nil,true,nil,ec).id=='entry 1','not on screen yet: asked again')
assert(step('okick=none 0\n','entry 1',true,nil,ec)==nil)
assert(step('okick=none 0\n',nil,true,nil,ec)==nil,'closed: never again')
local ec2={n=2,kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='y'}
assert(step('okick=none 0\n','signin 3',true,nil,ec2)==nil,'another card shows: it waits')
assert(step('okick=none 0\n',nil,true,nil,ec2).id=='entry 2')
-- An older DLL: no line, nothing.
step=Card.watch()
assert(step('realm=on\n',nil)==nil and step('realm=on\n',nil)==nil)

-- The rmute= line: none yet, a mute's card, its end; a card of another kind, an appeal, until 0 or a broken line: none.
assert(Card.mute_read('rmute=0').n==0 and Card.mute_read('x=1')==nil)
local live=Card.mute_read('a=1\nrmute=2 mute 0 1795651200000 31 322e31 5370616d\n')
assert(live.n==2 and live.kind=='mute' and live['until']==1795651200000 and live.case==31 and live.rule=='2.1' and
    live.reason=='Spam')
assert(Card.mute_read('rmute=3 end').ended and Card.mute_read('rmute=3 end').n==3)
for _,bad in ipairs({'rmute=1 ban 0 -1 0 - 78','rmute=1 mute 1 5 0 - 78','rmute=1 mute 0 0 0 - 78','rmute=0 end',
        'rmute=x end','rmute=1 ended'}) do
    assert(Card.mute_read(bad)==nil,bad)
end
-- mute_watch(): each new message once; none from the first read.
local hear=Card.mute_watch()
assert(hear('rmute=2 mute 0 -1 0 - 78')==nil,'the first read only remembers')
assert(hear('rmute=2 mute 0 -1 0 - 78')==nil)
assert(hear('rmute=3 end').ended and hear('rmute=3 end')==nil)
assert(hear('rmute=4 mute 0 -1 0 - 78').reason=='x' and hear('x=1')==nil)
-- A live mute's notice: its end, its reason, rule and case; its key the end in s, as mute()'s.
local note=Card.muted(w,live)
local stop=os.date('%Y-%m-%d %H:%M',1795651200)
assert(note.head==w.mute_head:format(stop) and note.key=='1795651200')
assert(note.text==w.reason:format('Spam')..'\n'..w.rule:format('2.1')..' · '..w.signed_case:format(31),note.text)
note=Card.muted(w,{['until']=-1,case=0,rule='',reason='<i>'})
assert(note.head==w.mute_head_permanent and note.text==w.reason:format('i')..'\n'..w.signed and note.key=='-1')
assert(Card.mute_head(w,nil)==w.mute_head_permanent and Card.mute_head(w,1795651200)==w.mute_head:format(stop))

-- The mute: the first chat sanction with its end or none and its reason; another scope, a bad end or no reason: none.
local NULL={}
local m=Card.mute(w,{{scope='play',['until']=NULL,reason='x'},{scope='chat',['until']=1764206400,reason='a<b>'}},NULL)
assert(m.head==w.mute_head:format(os.date('%Y-%m-%d %H:%M',1764206400)) and m.text==w.reason:format('ab')..'\n'..
    w.signed)
assert(m.key==Card.mute(w,{{scope='chat',['until']=1764206400,reason='a<b>'}},NULL).key and m.key=='1764206400')
assert(m.key==Card.muted(w,{['until']=1764206400000,case=0,rule='',reason='other'}).key,'one key either way')
m=Card.mute(w,{{scope='chat',['until']=NULL,reason='Spam'}},NULL)
assert(m.head==w.mute_head_permanent and m.text==w.reason:format('Spam')..'\n'..w.signed and
    m.key~=Card.mute(w,{{scope='chat',['until']=1,reason='Spam'}},NULL).key)
assert(Card.mute(w,nil,NULL)==nil and Card.mute(w,{{scope='chat',['until']='soon',reason='x'}},NULL)==nil)
assert(Card.mute(w,{{scope='chat',['until']=1}},NULL)==nil and Card.mute(w,{{scope='build',['until']=1,reason='x'}},NULL)==nil)
print('notices_card_test ok')
