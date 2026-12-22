-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow's server calls (online/entry/api.lua): the request line (number, verb, path, the body as hex of its
-- JSON with sorted keys and escapes), one call at a time, the answer file of that number only (decoded, nil when not
-- JSON), no answer in WAIT s as status 0, a refused request, forget(), the numbers wrapping before 10 digits.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Api=require('online.entry.api')

assert(Api.encode({slot=3,name='A"b\\c\n',model='raven'})=='{"model":"raven","name":"A\\"b\\\\c\\u000a","slot":3}')
-- Booleans and Api.null as JSON (Survival Protocol's result and start bodies, SBO-Server docs/api.md).
assert(Api.encode({final=true,subboss=false,guest=Api.null,tier=2})=='{"final":true,"guest":null,"subboss":false,"tier":2}')
-- A list of strings (the SteamIDs of a mission's done) is a JSON array; an empty one is [].
assert(Api.encode({run='aa',with={'7656','76"5'}})=='{"run":"aa","with":["7656","76\\"5"]}')
assert(Api.encode({with={}})=='{"with":[]}')
-- A nested object marked with Api.object, its keys sorted too; an empty one stays an object.
assert(Api.encode({character='c1',look=Api.object({body='SBO_Eve',pieces=Api.object({Chest='CI_Tee',Cape='CI_"S'})})})
    =='{"character":"c1","look":{"body":"SBO_Eve","pieces":{"Cape":"CI_\\"S","Chest":"CI_Tee"}}}')
assert(Api.encode({look=Api.object({pieces=Api.object({})})})=='{"look":{"pieces":{}}}')
assert(Api.hex('{}')=='7b7d')
local lines,files,now,logs,refuse={},{},0,{},nil
local api=Api.new({request=function(l) if refuse then return false,refuse end lines[#lines+1]=l; return true end,
    read=function(name) return files[name] end,clock=function() return now end,
    log=function(l) logs[#logs+1]=l end,first=41})
assert(api.null==Api.null and Api.encode({item=api.null})=='{"item":null}','the client gives JSON null')
local got={}
local function done(status,v) got[#got+1]={status,v} end
assert(api.call('PUT','/v1/me/account',{account_id='Ana'},done))
assert(lines[1]=='entry api 42 PUT /v1/me/account '..Api.hex('{"account_id":"Ana"}'))
assert(api.busy() and select(2,api.call('GET','/v1/me/account',nil,done))=='a call runs' and #lines==1)
-- An older file, then this call's.
files[Api.FILE]='sbo-api 41 200\n{}'
api.tick()
assert(#got==0 and api.busy())
files[Api.FILE]='sbo-api 42 409\n{"error":"account_id_taken"}'
api.tick()
assert(#got==1 and got[1][1]==409 and got[1][2].error=='account_id_taken' and not api.busy())
api.tick()
assert(#got==1,'once')
-- A body that is not JSON; no answer at all.
assert(api.call('GET','/v1/me/characters',nil,done) and lines[2]=='entry api 43 GET /v1/me/characters')
files[Api.FILE]='sbo-api 43 502\n<html>'
api.tick()
assert(got[2][1]==502 and got[2][2]==nil)
api.call('GET','/v1/me/characters',nil,done)
now=Api.WAIT-1
api.tick()
assert(#got==2)
now=Api.WAIT
api.tick()
assert(got[3][1]==0 and got[3][2]==nil and not api.busy())
-- A refused request: no call waits.
refuse='the link is not ready'
local ok,why=api.call('GET','/v1/me/account',nil,done)
assert(ok==false and why=='the link is not ready' and not api.busy())
refuse=nil
assert(logs[#logs]:find('none in 60 s (the server did not answer, or the native part refused the call',1,true))
-- A body over the native part's 960 bytes: refused at once, nothing asked.
local n_lines=#lines
ok,why=api.call('PUT','/v1/me/account',{account_id=string.rep('x',960)},done)
assert(ok==false and why=='the body is 977 bytes: the native part takes 960 at most' and #lines==n_lines,why)
-- forget(): the answer is dropped. The next call says that the forgotten one may still run in the native part, until
-- the forgotten one's answer shows.
api.call('GET','/v1/me/account',nil,done)
api.forget()
api.call('GET','/v1/me/characters',nil,done)
assert(logs[#logs]=='entry: flow: call 47: GET /v1/me/characters (call 46, forgotten at a close, may still run in '
    ..'the native part: it refuses this one until that one ends, so this one may wait 60 s)',logs[#logs])
api.forget()
files[Api.FILE]='sbo-api 46 200\n{}'
api.tick()
assert(#got==3 and not api.busy())
api.call('GET','/v1/me/characters',nil,done)
assert(logs[#logs]=='entry: flow: call 48: GET /v1/me/characters (call 47, forgotten at a close, may still run in '
    ..'the native part: it refuses this one until that one ends, so this one may wait 60 s)',logs[#logs])
files[Api.FILE]='sbo-api 48 200\n{}'
api.tick()
api.call('GET','/v1/me/characters',nil,done)
assert(logs[#logs]=='entry: flow: call 49: GET /v1/me/characters',logs[#logs])
-- A 403 banned to any caller goes to banned() first, then to the caller; another answer does not.
local heard={}
local hb=Api.new({request=function() return true end,read=function(name) return files[name] end,
    clock=function() return 0 end,log=function() end,first=60,banned=function(v) heard[#heard+1]=v end})
hb.call('PUT','/v1/me/equipped',{slot='suit'},function(status) got[#got+1]={status,#heard} end)
files[Api.FILE]='sbo-api 61 403\n{"error":"banned","card":{"kind":"ban"}}'
hb.tick()
assert(#heard==1 and heard[1].card.kind=='ban' and got[#got][1]==403 and got[#got][2]==1)
hb.call('GET','/v1/notices',nil,done)
files[Api.FILE]='sbo-api 62 403\n{"error":"too_late"}'
hb.tick()
assert(#heard==1)
-- The numbers wrap before 10 digits.
local wide=Api.new({request=function(l) lines[#lines+1]=l; return true end,read=function() end,
    clock=function() return 0 end,log=function() end,first=999999999})
wide.call('GET','/v1/me/account',nil,done)
assert(lines[#lines]=='entry api 1 GET /v1/me/account')
print('online.entry api_test ok')
