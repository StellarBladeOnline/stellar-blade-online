-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/ban.lua, pure: the acard= and rcard= lines read; a 403 banned answer's card (each field checked, an
-- older server's body as a ban of its reason alone); the sign-in's ban from the auth= line (its acard= card, the
-- reason alone, the test build's auth=local, none while the sign-in holds); the banned pane's text for a ban with its
-- rule, end, case and appeal, a permanent one, an empty reason, a ban of the license owner (never its reason, rule or
-- case), one with no end known, < and > dropped; every language fills each format.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Ban=require('online.entry.ban')
local T=require('ui.text')
local w=T.en

-- The lines, as online/auth/card.h and online/mmo/card.h write them.
local c=Ban.read('x=1\nacard=2 ban 1 1764724800000 12 342e32 5370656564206861636b\n','acard')
assert(c.n==2 and c.kind=='ban' and c.appeal and c['until']==1764724800000 and c.case==12 and c.rule=='4.2'
    and c.reason=='Speed hack')
assert(Ban.read('rcard=0','rcard').n==0 and Ban.read('acard=0','rcard')==nil and Ban.read(nil,'rcard')==nil)
assert(Ban.read('rcard=1 kick 0 0 0 - -','rcard').kind=='kick' and Ban.read('rcard=1 warn 0 0 0 - 78','rcard')==nil)

-- A 403 banned answer's card: the server's own, or its reason alone.
local CARD={kind='ban',reason='Speed hack in a PvP match',rule='4.2',case=12,['until']=1764724800000,appeal=true}
local got,whole=Ban.answer({error='banned',reason='x',['until']=1764724800,card=CARD})
assert(whole and got.kind=='ban' and got.reason==CARD.reason and got.rule=='4.2' and got.case==12
    and got['until']==1764724800000 and got.appeal)
got,whole=Ban.answer({error='banned',card={kind='ban_owner',reason='o',rule='',case=0,['until']=-1,appeal=false}})
assert(whole and got.kind=='ban_owner' and got['until']==-1)
for _,bad in ipairs({{kind='kick'},{kind='ban',reason='r',rule='4 2',case=0,['until']=-1,appeal=false},
        {kind='ban',reason='r',rule='',case=-1,['until']=-1,appeal=false},
        {kind='ban',reason='r',rule='',case=0,['until']=0,appeal=false},
        {kind='ban',reason=string.rep('r',201),rule='',case=0,['until']=-1,appeal=false},
        {kind='ban',reason='r',rule='',case=0,['until']=-1,appeal='yes'}}) do
    got,whole=Ban.answer({error='banned',reason='cheating',card=bad})
    assert(not whole and got.kind=='ban' and got.reason=='cheating' and got['until']==nil and got.case==0)
end
got,whole=Ban.answer({error='banned'})
assert(not whole and got.reason=='' and Ban.answer(nil).reason=='')
-- A broken card of a license borrower: her ban with no reason, never the server's English one.
got,whole=Ban.answer({error='banned',reason='The owner of the Steam license',card={kind='ban_owner'}})
assert(not whole and got.kind=='ban_owner' and got.reason=='' and got['until']==nil)

-- The sign-in's ban: none while it holds or before it ran; its card; its reason alone; the test build's line.
assert(Ban.signin('auth=ok 0 0 0\nacard=1 ban 0 -1 0 - 78\n')==nil and Ban.signin(nil)==nil)
local s=Ban.signin('auth=banned 1 0 0 cheating\nacard=3 ban_owner 0 -1 0 - 78\n')
assert(s.n==3 and s.kind=='ban_owner')
s=Ban.signin('auth=banned 1 0 0 cheating\nacard=0\n')
assert(s.kind=='ban' and s.reason=='cheating' and s['until']==nil and s.case==0 and s.rule=='')
assert(Ban.signin('auth=local banned 0 0 0\n').reason=='')

-- The pane's text. A ban with its rule, end, case and appeal: the order of the sanction card, then solo.
local k=w.card
local text=Ban.lines(w,(Ban.answer({card=CARD})))
assert(text==table.concat({k.reason:format(CARD.reason),k.rule:format('4.2'),
    k.ends:format(os.date('%Y-%m-%d %H:%M',1764724800)),k.signed_case:format(12),k.appeal,w.entry.solo_open},'\n'),text)
-- A permanent ban with no rule, case or appeal; an empty reason; < and > dropped.
text=Ban.lines(w,{kind='ban',appeal=false,['until']=-1,case=0,rule='',reason=''})
assert(text==table.concat({k.reason:format(k.no_reason),k.permanent,k.signed,w.entry.solo_open},'\n'),text)
assert(Ban.lines(w,{kind='ban',appeal=false,['until']=-1,case=0,rule='',reason='<b>x</b>'}):find('bx/b',1,true))
-- A ban of the license owner: the owner's lines, never its reason, rule or case.
text=Ban.lines(w,{kind='ban_owner',appeal=true,['until']=1764724800000,case=9,rule='4.2',reason='Secret'})
assert(text==table.concat({k.owner_body,k.ends:format(os.date('%Y-%m-%d %H:%M',1764724800)),k.owner_wait,k.signed,
    w.entry.solo_open},'\n'),text)
-- No end known (an older server): no end line.
text=Ban.lines(w,{kind='ban',appeal=false,case=0,rule='',reason='cheating'})
assert(text==table.concat({k.reason:format('cheating'),k.signed,w.entry.solo_open},'\n'),text)
-- Every language fills each format.
for lang,tw in pairs(T) do
    if type(tw)=='table' and tw.entry then
        for _,card in ipairs({Ban.answer({card=CARD}),{kind='ban_owner',appeal=false,['until']=-1,case=0,rule='',
                reason=''}}) do
            local x=Ban.lines(tw,card)
            assert(type(tw.entry.solo_open)=='string' and tw.entry.solo_open~='' and not x:find('%%'),lang)
        end
    end
end
print('online.entry ban_test ok')
