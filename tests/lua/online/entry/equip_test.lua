-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/equip.lua over a fake API client: her worn pieces read from the realm_outfit line; nothing out of
-- Online, before a Play or while the client is busy; at each Online entry her whole outfit goes once (every slot, also
-- the pieces the server already holds), then a piece that differs from the server's goes with PUT /v1/me/equipped
-- (null for none), one call at a time; a 200 is kept; a refusal is told once and not sent again while she wears that
-- piece; no answer sends it again after AGAIN s; a new Play starts from its server map once its GET answered, from a
-- realm_outfit line with a newer gen than the one of before its load.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Equip=require('online.entry.equip')
local T=require('ui.text').en
local NULL=setmetatable({},{__tostring=function() return 'null' end})

local function line(suit,hair,ear,face,gen)
    return 'mod=x\nrealm_outfit gen='..(gen or 3)..' suit='..suit..' hair='..hair..' ear='..ear..' face='..face
        ..' colours=0,0,-1,-1 pony=0 player=1\n'
end
-- the line read
local w,gen=Equip.worn(line('BS_05','HR_Default','-','-'))
assert(w.suit=='BS_05' and w.hair=='HR_Default' and w.ear=='-' and w.face=='-' and gen==3)
assert(Equip.worn('mod=x\n')==nil and Equip.worn('realm_outfit gen=x suit=a hair=b ear=c face=d\n')==nil)
assert(Equip.worn('realm_outfit gen=1 suit=a b hair=b ear=c face=d\n')~=nil) -- a word after a field is no field
assert(Equip.worn('realm_outfit gen=1 suit=a"b hair=b ear=c face=d\n')==nil)

local f={calls={},told={},logs={},t=0,online=true,char='c1',known={suit='BS_05',hair='HR_Default'},
    status='mod=x\n',ready=true}
f.api={null=NULL,busy=function() return f.pending~=nil end,
    call=function(verb,path,body,done)
        if f.pending then return false,'a call runs' end
        f.calls[#f.calls+1]={verb=verb,path=path,body=body}
        f.pending=done
        return true
    end}
local function answer(status,v)
    local done=assert(f.pending,'no call waits')
    f.pending=nil
    done(status,v)
end
local e=Equip.new({api=function() return f.api end,ready=function() return f.ready end,
    online=function() return f.online end,character=function() return f.char end,known=function() return f.known end,
    status=function() return f.status end,tell=function(b) f.told[#f.told+1]=b(T) end,
    log=function(m) f.logs[#f.logs+1]=m end,clock=function() return f.t end})
local function tick(dt) f.t=f.t+(dt or Equip.EVERY) e.tick() end

-- the Online entry: her whole outfit goes once, every slot in order, also the pieces the server already holds
tick(0)
f.status=line('BS_05','HR_Default','-','-')
tick()
assert(#f.calls==1 and f.calls[1].body.slot=='suit' and f.calls[1].body.item=='BS_05')
answer(200,{})
tick()
assert(#f.calls==2 and f.calls[2].body.slot=='hair' and f.calls[2].body.item=='HR_Default')
answer(200,{})
tick()
assert(#f.calls==3 and f.calls[3].body.slot=='ear' and f.calls[3].body.item==NULL)
answer(200,{})
tick()
assert(#f.calls==4 and f.calls[4].body.slot=='face' and f.calls[4].body.item==NULL)
answer(200,{})
tick() tick()
assert(#f.calls==4,'her whole outfit goes once a Play')
local whole_said=0
for _,m in ipairs(f.logs) do if m:find('her whole outfit goes',1,true) then whole_said=whole_said+1 end end
assert(whole_said==1)
f.calls={}
-- a new suit: one PUT, the next piece waits for its answer
f.status=line('BS_07','HR_Short','-','-')
tick()
local c=f.calls[1]
assert(#f.calls==1 and c.verb=='PUT' and c.path=='/v1/me/equipped')
assert(c.body.character=='c1' and c.body.slot=='suit' and c.body.item=='BS_07')
tick()
assert(#f.calls==1,'one call at a time')
answer(200,{character='c1',slot='suit',item='BS_07',version=4})
tick()
assert(#f.calls==2 and f.calls[2].body.slot=='hair' and f.calls[2].body.item=='HR_Short')
-- a refusal: told once, not sent again while she wears it; the server's item stays what others see
answer(409,{error='not_held'})
assert(f.told[1]==T.entry.equip_refused and #f.told==1)
tick() tick()
assert(#f.calls==2,'a refused piece is not sent again while she wears it')
-- another piece in that slot goes; taking it off sends null
f.status=line('BS_07','HR_Long','-','-')
tick()
assert(#f.calls==3 and f.calls[3].body.item=='HR_Long')
answer(400,{error='unknown_item'})
assert(#f.told==2)
f.status=line('BS_07','HR_Long','ER_01','-')
tick()
assert(f.calls[4].body.slot=='ear' and f.calls[4].body.item=='ER_01')
-- no answer: sent again after AGAIN s only
answer(0,nil)
tick()
assert(#f.calls==4)
tick(Equip.AGAIN)
assert(#f.calls==5 and f.calls[5].body.slot=='ear')
answer(503,{error='world_unreachable',retry_after=60})
tick(Equip.AGAIN)
assert(#f.calls==6)
answer(200,{})
f.status=line('BS_07','HR_Long','-','-')
tick()
assert(f.calls[7].body.slot=='ear' and f.calls[7].body.item==NULL)
answer(200,{})
tick()
assert(#f.calls==7)
-- out of Online, without a sign-in, while the client is busy or before a Play: nothing
f.status=line('BS_09','HR_Long','-','-')
for _,off in ipairs({function() f.online=false end,function() f.ready=false end,function() f.char=nil end,
        function() f.pending=function() end end}) do
    f.online,f.ready,f.char,f.pending=true,true,'c1',nil
    off()
    tick()
    assert(#f.calls==7)
end
-- a new Play: nothing until its GET answers (the server map of the last Play is not this character's)
f.online,f.ready,f.pending,f.char=true,true,nil,'c2'
f.known=nil
tick() tick()
assert(#f.calls==7,'no map of this Play yet')
-- its map came: the realm_outfit line of before its load is not hers, nothing goes
f.known={suit='BS_09',hair='HR_Default'}
tick() tick()
assert(#f.calls==7,'the outfit line of before the load is the old EVE')
-- the line of her loaded EVE (a newer gen: realm on publishes one even when nothing changed): her whole outfit once,
-- from the new map; the piece the old Play refused goes again
f.status=line('BS_09','HR_Long','-','-',4)
tick()
assert(#f.calls==8 and f.calls[8].body.character=='c2' and f.calls[8].body.slot=='suit'
    and f.calls[8].body.item=='BS_09')
-- no answer: that piece goes again after AGAIN s although the server holds it; the other slots go meanwhile
answer(0,nil)
tick()
assert(#f.calls==9 and f.calls[9].body.slot=='hair' and f.calls[9].body.item=='HR_Long')
answer(409,{error='not_held'})
tick()
assert(#f.calls==10 and f.calls[10].body.slot=='ear' and f.calls[10].body.item==NULL)
answer(200,{})
tick()
assert(#f.calls==11 and f.calls[11].body.slot=='face')
answer(200,{})
tick()
assert(#f.calls==11,'the suit waits AGAIN s')
tick(Equip.AGAIN)
assert(#f.calls==12 and f.calls[12].body.slot=='suit' and f.calls[12].body.item=='BS_09')
answer(200,{})
tick() tick()
assert(#f.calls==12,'her whole outfit went once; the refused hair is not sent again while she wears it')
-- an answer of the old Play changes nothing of the new one
f.status=line('BS_09','HR_Short','-','-',5)
tick()
assert(#f.calls==13 and f.calls[13].body.slot=='hair' and f.calls[13].body.item=='HR_Short')
local done=f.pending
f.pending=nil
f.char='c3'
f.known={}
tick()
f.status=line('BS_09','HR_Short','-','-',6)
tick()
assert(#f.calls==13,'the old call still runs')
done(409,{error='not_held'})
tick()
assert(f.calls[14].body.character=='c3' and f.calls[14].body.slot=='suit')
answer(200,{})
tick()
assert(f.calls[15].body.slot=='hair' and f.calls[15].body.item=='HR_Short','the old refusal did not touch the new Play')
print('online.entry equip_test ok')
