-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/equip.lua over a fake API client: her worn pieces read from the realm_outfit line; nothing out of
-- Online, before a Play or while the client is busy; a piece that differs from the server's goes with PUT
-- /v1/me/equipped (null for none), one call at a time; a 200 is kept; a refusal is told once and not sent again while
-- she wears that piece; no answer sends it again after AGAIN s; a new Play starts from its server map.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Equip=require('online.entry.equip')
local T=require('ui.text').en
local NULL=setmetatable({},{__tostring=function() return 'null' end})

local function line(suit,hair,ear,face)
    return 'mod=x\nrealm_outfit gen=3 suit='..suit..' hair='..hair..' ear='..ear..' face='..face
        ..' colours=0,0,-1,-1 pony=0 player=1\n'
end
-- the line read
local w=Equip.worn(line('BS_05','HR_Default','-','-'))
assert(w.suit=='BS_05' and w.hair=='HR_Default' and w.ear=='-' and w.face=='-')
assert(Equip.worn('mod=x\n')==nil and Equip.worn('realm_outfit gen=x suit=a hair=b ear=c face=d\n')==nil)
assert(Equip.worn('realm_outfit gen=1 suit=a b hair=b ear=c face=d\n')~=nil) -- a word after a field is no field
assert(Equip.worn('realm_outfit gen=1 suit=a"b hair=b ear=c face=d\n')==nil)

local f={calls={},told={},logs={},t=0,online=true,char='c1',known={equip_5='BS_05',equip_8='HR_Default'},
    status=line('BS_05','HR_Default','-','-'),ready=true}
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

-- she wears what the server holds: nothing goes
tick(0)
assert(#f.calls==0)
-- a new suit: one PUT, the next piece waits for its answer
f.status=line('BS_07','HR_Short','-','-')
tick()
local c=f.calls[1]
assert(#f.calls==1 and c.verb=='PUT' and c.path=='/v1/me/equipped')
assert(c.body.character=='c1' and c.body.slot=='equip_5' and c.body.item=='BS_07')
tick()
assert(#f.calls==1,'one call at a time')
answer(200,{character='c1',slot='equip_5',item='BS_07',version=4})
tick()
assert(#f.calls==2 and f.calls[2].body.slot=='equip_8' and f.calls[2].body.item=='HR_Short')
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
assert(f.calls[4].body.slot=='equip_10' and f.calls[4].body.item=='ER_01')
-- no answer: sent again after AGAIN s only
answer(0,nil)
tick()
assert(#f.calls==4)
tick(Equip.AGAIN)
assert(#f.calls==5 and f.calls[5].body.slot=='equip_10')
answer(503,{error='world_unreachable',retry_after=60})
tick(Equip.AGAIN)
assert(#f.calls==6)
answer(200,{})
f.status=line('BS_07','HR_Long','-','-')
tick()
assert(f.calls[7].body.slot=='equip_10' and f.calls[7].body.item==NULL)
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
-- a new Play: its server map; the refused piece of the old one may go again
f.online,f.ready,f.pending,f.char=true,true,nil,'c2'
f.known={equip_5='BS_09',equip_8='HR_Default'}
tick()
assert(#f.calls==8 and f.calls[8].body.character=='c2' and f.calls[8].body.slot=='equip_8')
-- an answer of the old Play changes nothing of the new one
local done=f.pending
f.pending=nil
f.char='c3'
f.known={}
tick()
assert(#f.calls==8,'the old call still runs')
done(200,{})
tick()
assert(f.calls[9].body.character=='c3' and f.calls[9].body.slot=='equip_5')
print('online.entry equip_test ok')
