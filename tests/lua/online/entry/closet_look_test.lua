-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/closet_look.lua over a fake API client: nothing out of Online, before a Play, off a world, while the
-- closet module is off, while the client is busy or not ready; nothing until EVE is seen in the server's look of the
-- Play (armed); a changed look goes once it held HOLD s, with PUT /v1/me/look {character, look} (the look as a nested
-- object; JSON null only for the closet's word 'none', never for 'other' or no word); a 200 is held; a 400 is not sent
-- again until the look changes; a 503 closet_closed and a 404 wait CLOSED s; no answer sends it again after AGAIN s;
-- a new Play starts again from its own look (armed, refused and the wait reset); an older Play's late answer is dropped.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Send=require('online.entry.closet_look')
local Api=require('online.entry.api')

-- The client Api.new builds gives both null and object.
local client=Api.new({request=function() return true end,read=function() end,clock=function() return 0 end,
    log=function() end})
assert(client.null==Api.null and client.object==Api.object)

local TEE={body='SBO_Eve',pieces={Chest='CI_Tee'}}
local SCARF={body='SBO_Eve',pieces={Chest='CI_Tee',Cape='CI_Scarf'}}
local CAPE={body='SBO_Eve',pieces={Cape='CI_Scarf'}}
local f={calls={},logs={},t=0,online=true,char='c1',known={look=TEE},worn=TEE,word=nil,world=true,ready=true}
f.api={null=Api.null,object=Api.object,busy=function() return f.pending~=nil or f.busy==true end,
    call=function(verb,path,body,done)
        if f.pending then return false,'a call runs' end
        f.calls[#f.calls+1]={verb=verb,path=path,body=body,json=Api.encode(body)}
        f.pending=done
        return true
    end}
local function answer(status,v)
    local done=assert(f.pending,'no call waits')
    f.pending=nil
    done(status,v)
end
local s=Send.new({api=function() return f.api end,ready=function() return f.ready end,
    online=function() return f.online end,character=function() return f.char end,known=function() return f.known end,
    worn=function() return f.worn,f.word end,world=function() return f.world end,
    log=function(m) f.logs[#f.logs+1]=m end,clock=function() return f.t end})
local function tick(dt) f.t=f.t+(dt or Send.EVERY) s.tick() end
local function has(p) for _,l in ipairs(f.logs) do if l:find(p,1,true) then return true end end return false end
local function hold() for _=1,Send.HOLD//Send.EVERY+1 do tick() end end

-- Before EVE wears the server's look: nothing, also for a look that held long (the look of before the Play).
f.worn=SCARF
hold(); hold()
assert(#f.calls==0 and not has('changes go to the server'))
-- Off a world she counts as nothing: the server's look worn there does not arm.
f.world,f.worn=false,TEE
tick()
f.world,f.worn=true,SCARF
hold()
assert(#f.calls==0)
-- In the server's look: armed. A change goes once it held HOLD s, the whole look as a nested object.
f.worn=TEE
tick()
assert(has('EVE wears the SBO server\'s look SBO_Eve Chest=CI_Tee: changes go to the server'))
f.worn=SCARF
tick()
assert(#f.calls==0,'a change waits HOLD s')
f.worn=TEE; tick(); f.worn=SCARF -- Browsing back and forth starts the hold again.
for _=1,Send.HOLD//Send.EVERY-1 do tick() end
assert(#f.calls==0)
hold()
assert(#f.calls==1 and f.calls[1].verb=='PUT' and f.calls[1].path=='/v1/me/look')
assert(f.calls[1].json=='{"character":"c1","look":{"body":"SBO_Eve","pieces":{"Cape":"CI_Scarf","Chest":"CI_Tee"}}}',
    f.calls[1].json)
tick()
assert(#f.calls==1,'one call at a time')
answer(200,{character='c1'})
hold()
assert(#f.calls==1 and has('SBO_Eve Cape=CI_Scarf Chest=CI_Tee taken by the SBO server for c1'))
-- No Online look: no word or 'other' sends nothing. 'none' (the closet wears nothing) sends JSON null.
f.worn,f.word=nil,nil
hold()
f.word='other'
hold()
assert(#f.calls==1,'a null never goes without the closet\'s word none')
-- A look read only between other reads does not count as held: SCARF, then 'other', then SCARF again waits HOLD s.
f.worn,f.word=SCARF,nil
f.worn=TEE; tick(); f.worn=nil; f.word='other'; for _=1,Send.HOLD//Send.EVERY+1 do tick() end
f.worn,f.word=TEE,nil; tick()
assert(#f.calls==1,'the hold starts again after an other look')
f.worn,f.word=nil,'other'
f.word='none'
hold()
assert(#f.calls==2 and f.calls[2].json=='{"character":"c1","look":null}',f.calls[2].json)
-- Refused: not sent again until the look changes.
answer(400,{error='bad_look',why='unknown_body'})
hold()
assert(#f.calls==2 and has('the SBO server refused - (bad_look unknown_body)'))
f.worn,f.word=TEE,nil
hold()
assert(#f.calls==3)
-- No answer: again after AGAIN s. closet_closed and a 404: after CLOSED s.
answer(0,nil)
tick()
assert(#f.calls==3 and has('waits for the SBO server (no answer): sent again in 30 s'))
tick(Send.AGAIN)
assert(#f.calls==4)
answer(503,{error='closet_closed'})
tick(Send.AGAIN)
assert(#f.calls==4 and has('keeps no looks now (closet_closed)'))
tick(Send.CLOSED)
assert(#f.calls==5)
answer(404,{error='not_found'})
tick(Send.AGAIN)
assert(#f.calls==5 and has('keeps no looks now (not_found)'))
tick(Send.CLOSED)
assert(#f.calls==6)
answer(200,{})
-- The closet module off, out of Online, the client busy or not ready: nothing.
f.worn=SCARF
f.worn=false; hold(); f.worn=SCARF
f.online=false; hold(); f.online=true
f.ready=false; hold(); f.ready=true
f.busy=true; hold(); f.busy=false
assert(#f.calls==6)
tick()
assert(#f.calls==7,'it goes once nothing holds it')
answer(200,{})
-- A new Play: armed again only in its server's look. A refusal and a wait of the old Play do not hold it.
f.worn=TEE; hold()
assert(#f.calls==8); answer(400,{error='bad_look',why='overlap'})
f.worn=CAPE; hold()
assert(#f.calls==9); answer(503,{error='closet_closed'})
f.known={look=SCARF} -- The new Play's server look is SCARF. EVE wears TEE (refused under the old Play).
f.worn=TEE
hold()
assert(#f.calls==9,'not armed: EVE does not wear the new Play\'s server look')
f.worn=SCARF; tick()
f.worn=TEE; hold()
assert(#f.calls==10,'armed in SCARF: TEE goes, the old refusal and wait gone')
-- An older Play's late answer is dropped.
f.known={look=nil}
tick()
local said=#f.logs
answer(500,{error='server_error'})
assert(#f.logs==said,'an answer of an older Play is dropped')
-- No Play known (before a select, or a server with no look route): nothing.
f.known=nil
f.worn=TEE; hold(); f.worn=SCARF; hold()
assert(#f.calls==10)
-- SB stock pieces over the suit of her save (Schizo's rule of 2026-12-20): no body, sent as body null.
f.known={look={pieces={Hair='SB.Hair_01'}}}
f.worn={pieces={Hair='SB.Hair_01'}}; tick()
assert(has('EVE wears the SBO server\'s look - Hair=SB.Hair_01: changes go to the server'))
f.worn={pieces={Hair='SB.Hair_02',Glasses='SB.Glasses_None'}}; hold()
assert(#f.calls==11 and f.calls[11].json==
    '{"character":"c1","look":{"body":null,"pieces":{"Glasses":"SB.Glasses_None","Hair":"SB.Hair_02"}}}',
    f.calls[11].json)
answer(200,{})
-- A stock suit is a body like a curated one.
f.worn={body='SB.BS_Nikke_06',pieces={}}; hold()
assert(#f.calls==12 and f.calls[12].json=='{"character":"c1","look":{"body":"SB.BS_Nikke_06","pieces":{}}}',
    f.calls[12].json)
print('online.entry closet_look_test ok')
