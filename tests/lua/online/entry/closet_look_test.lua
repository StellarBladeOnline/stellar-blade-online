-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/closet_look.lua over a fake API client: nothing out of Online, before a Play, off a world or before
-- SETTLE s in one, while the closet module is off or while the client is busy; the server's look of the Play is the
-- start (nothing sent while EVE wears it); a look that differs goes with PUT /v1/me/look {character, look} (JSON null
-- for none, the look as a nested object); a 200 is held; a 400 is not sent again until the look changes; a 503
-- closet_closed waits CLOSED s; no answer sends it again after AGAIN s; a new Play starts from its own look.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Send=require('online.entry.closet_look')
local Api=require('online.entry.api')

local TEE={body='SBO_Eve',pieces={Chest='CI_Tee'}}
local SCARF={body='SBO_Eve',pieces={Chest='CI_Tee',Cape='CI_Scarf'}}
local f={calls={},logs={},t=0,online=true,char='c1',known={look=TEE},worn=TEE,on=true,world=true,ready=true}
f.api={null=Api.null,object=Api.object,busy=function() return f.pending~=nil end,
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
    worn=function() return f.worn,f.on end,world=function() return f.world end,
    log=function(m) f.logs[#f.logs+1]=m end,clock=function() return f.t end})
local function tick(dt) f.t=f.t+(dt or Send.EVERY) s.tick() end
local function has(p) for _,l in ipairs(f.logs) do if l:find(p,1,true) then return true end end return false end
local function settle() for _=1,Send.SETTLE//Send.EVERY+1 do tick() end end

-- The server's look worn: nothing goes.
settle()
assert(#f.calls==0)
-- A new piece: nothing before SETTLE s in a world; then the whole look as a nested object.
f.worn=SCARF
f.world=false
tick()
f.world=true
tick()
assert(#f.calls==0,'SETTLE starts again after a time off a world')
settle()
assert(#f.calls==1 and f.calls[1].verb=='PUT' and f.calls[1].path=='/v1/me/look')
assert(f.calls[1].json=='{"character":"c1","look":{"body":"SBO_Eve","pieces":{"Cape":"CI_Scarf","Chest":"CI_Tee"}}}',
    f.calls[1].json)
tick()
assert(#f.calls==1,'one call at a time')
answer(200,{character='c1'})
tick()
assert(#f.calls==1 and has('SBO_Eve Cape=CI_Scarf Chest=CI_Tee taken by the SBO server for c1'))
-- A stock suit: JSON null. Refused: not sent again until the look changes.
f.worn=nil
tick()
assert(#f.calls==2 and f.calls[2].json=='{"character":"c1","look":null}',f.calls[2].json)
answer(400,{error='bad_look',why='unknown_body'})
tick(); tick()
assert(#f.calls==2 and has('the SBO server refused - (bad_look unknown_body)'))
f.worn=TEE
tick()
assert(#f.calls==3)
-- No answer: again after AGAIN s. closet_closed: after CLOSED s.
answer(0,nil)
tick()
assert(#f.calls==3 and has('waits for the SBO server (no answer): sent again in 30 s'))
tick(Send.AGAIN)
assert(#f.calls==4)
answer(503,{error='closet_closed'})
tick(Send.AGAIN)
assert(#f.calls==4 and has('no curated list (closet_closed)'))
tick(Send.CLOSED)
assert(#f.calls==5)
answer(200,{})
-- The closet module off, out of Online, no Play, the client busy or not ready: nothing.
f.worn=SCARF
f.on=false; tick(); f.on=true
f.online=false; tick(); f.online=true
f.ready=false; tick(); f.ready=true
assert(#f.calls==5)
-- A new Play whose server look is SCARF: nothing to send; the old Play's late answer is dropped.
f.known={look=SCARF}
tick()
assert(#f.calls==5,'a new Play waits SETTLE s again')
settle()
assert(#f.calls==5,'EVE wears the new Play\'s server look')
f.known={look=nil}
settle()
assert(#f.calls==6 and f.calls[6].body.look.body=='SBO_Eve')
f.known={look=SCARF}
tick() -- The next Play seen before the late answer.
local said=#f.logs
answer(500,{error='server_error'})
assert(#f.logs==said,'an answer of an older Play is dropped')
print('online.entry closet_look_test ok')
