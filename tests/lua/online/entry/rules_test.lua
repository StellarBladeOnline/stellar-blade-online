-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/rules.lua over a fake API client: GET /v1/rules once the sign-in holds and nothing else may call, the
-- answer kept, asked again after REFRESH s, a failed call retried after RETRY s with the last answer kept, nothing
-- while the flow is busy, the title shows or a call runs.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Rules=require('online.entry.rules')

local calls,pending,refuse={},nil,nil
local api={
    busy=function() return pending~=nil end,
    call=function(verb,path,body,done)
        if refuse then return false,refuse end
        calls[#calls+1]=verb..' '..path..(body and ' body' or '')
        pending=done
        return true
    end,
}
local function answer(status,v)
    local done=pending
    pending=nil
    done(status,v)
end
local t,signed,idle,logs=0,nil,true,{}
local r=Rules.new({api=api,signin=function() return signed end,idle=function() return idle end,
    clock=function() return t end,log=function(m) logs[#logs+1]=m end})

-- No sign-in yet (nil: the status not read; false: a build without it): no call.
r.tick()
signed=false
r.tick()
assert(#calls==0 and r.get()==nil)
-- Signed in, but the flow may call (idle false): no call.
signed,idle=true,false
r.tick()
assert(#calls==0)
-- Idle: one GET, none again while it runs.
idle=true
r.tick()
r.tick()
assert(#calls==1 and calls[1]=='GET /v1/rules',calls[1])
-- The answer: kept with its version.
answer(200,{rules={enemy_hp_scale=1.5,bosses=false},version=7})
local got=r.get()
assert(got and got.version==7 and got.values.enemy_hp_scale==1.5 and got.values.bosses==false)
assert(logs[#logs]=='entry: rules: version 7 from the SBO server',logs[#logs])
-- Not again before REFRESH s.
t=Rules.REFRESH-1
r.tick()
assert(#calls==1)
t=Rules.REFRESH
r.tick()
assert(#calls==2)
-- A failed call (no answer, an error or not the rules' shape) keeps the last answer, retried after RETRY s.
answer(0,nil)
assert(r.get().version==7 and logs[#logs]=='entry: rules: no answer: version 7 kept',logs[#logs])
t=t+Rules.RETRY-1
r.tick()
assert(#calls==2)
t=t+1
r.tick()
assert(#calls==3)
answer(200,{rules='x',version=8})
assert(r.get().version==7 and logs[#logs]:find('http 200, not the rules',1,true),logs[#logs])
t=t+Rules.RETRY
r.tick()
answer(200,{rules={},version=1.5})
assert(r.get().version==7,'A version that is no whole number is no answer')
t=t+Rules.RETRY
r.tick()
answer(500,{error='x'})
assert(r.get().version==7)
-- A call the client refuses: retried after RETRY s.
refuse='a call runs'
t=t+Rules.RETRY
r.tick()
assert(logs[#logs]=='entry: rules: not asked: a call runs',logs[#logs])
refuse=nil
local n=#calls
r.tick()
assert(#calls==n)
t=t+Rules.RETRY
r.tick()
assert(#calls==n+1)
answer(200,{rules={revive=false},version=9})
assert(r.get().version==9 and r.get().values.revive==false)
-- Before any answer, a failure says the fixed rules stay, once while the same failure comes again (a server without the
-- route answers 404 each minute).
local r2=Rules.new({api=api,signin=function() return true end,idle=function() return true end,
    clock=function() return t end,log=function(m) logs[#logs+1]=m end})
r2.tick()
answer(404,nil)
assert(r2.get()==nil and logs[#logs]=='entry: rules: http 404, not the rules: the fixed rules stay',logs[#logs])
n=#logs
t=t+Rules.RETRY
r2.tick()
answer(404,nil)
assert(#calls>0 and #logs==n,'The same failure is not logged again')
print('entry rules_test ok')
