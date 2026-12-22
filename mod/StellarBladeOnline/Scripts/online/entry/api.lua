-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow's calls to the SBO server, one at a time, through the native part (native/src/online/entry/api.h):
-- "entry api <n> <verb> <path> [<body as hex>]" in sbo-request.txt; the answer comes in sbo-entry-api.txt as
-- "sbo-api <n> <status>\n<body>" (status 0: no answer). The API token stays in the native part. A call with no answer
-- in WAIT s ends as status 0 (a native part that refused the words, or an older one). The body is decoded as JSON
-- (online/entry/json.lua); nil when it is not JSON. The native part refuses a body over MAX_BODY bytes and any call
-- while an earlier one runs (a call forgotten at a close keeps running there): Lua refuses the first itself and logs
-- why a call may wait for the second.
local Json=require('online.entry.json')
local Api={WAIT=60,FILE='sbo-entry-api.txt',MAX_BODY=960} -- MAX_BODY: native/src/online/entry/api.h's kMaxApiBody.
Api.null=Json.null

-- An object of strings, integers, booleans, Api.null, lists of strings and objects marked with Api.object as JSON,
-- its keys sorted (a body of the routes). An unmarked table is a list: {} stays [].
local OBJECT={}
function Api.object(t) return setmetatable(t,OBJECT) end
local function quote(v)
    return '"'..tostring(v):gsub('[%c"\\]',function(c)
        if c=='"' or c=='\\' then return '\\'..c end
        return ('\\u%04x'):format(c:byte())
    end)..'"'
end
function Api.encode(t)
    local keys={}
    for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys)
    local parts={}
    for _,k in ipairs(keys) do
        local v=t[k]
        if math.type(v)=='integer' or type(v)=='boolean' then v=tostring(v)
        elseif v==Api.null then v='null'
        elseif type(v)=='table' and getmetatable(v)==OBJECT then v=Api.encode(v)
        elseif type(v)=='table' then
            local items={}
            for i,s in ipairs(v) do items[i]=quote(s) end
            v='['..table.concat(items,',')..']'
        else v=quote(v) end
        parts[#parts+1]='"'..k..'":'..v
    end
    return '{'..table.concat(parts,',')..'}'
end
function Api.hex(s) return (s:gsub('.',function(c) return ('%02x'):format(c:byte()) end)) end

-- o: request(line) -> ok, why (the native part's request); read(name) -> text or nil (a file beside it); clock() -> s;
-- log(line); first (the first call's number; os.time's by default, so a file of an earlier Lua load never matches);
-- banned(value) (optional): each 403 banned answer, whoever called, before its caller has it (the Online flow holds
-- the ban: online/entry/flow.lua).
function Api.new(o)
    -- null: Api.null, for a body's JSON null. online/entry/equip.lua sends a slot's none with it; without it the key
    -- was left out and SBO-Server answered 400 bad_request (game log of 2026-12-20, the ear and face slots).
    -- object: Api.object, for a body's nested object (online/entry/closet_look.lua's look).
    local self={null=Api.null,object=Api.object}
    local n=o.first or (os.time()%100000)*1000
    local pending=nil -- {n=, done=, at=}
    local forgotten=nil -- The number of a call forgotten before its answer: the native part may still run it.
    function self.busy() return pending~=nil end
    -- done(status, value) once: the answer, or 0 and nil. False and why when a call runs, the body is too long or the
    -- request failed.
    function self.call(verb,path,body,done)
        if pending then return false,'a call runs' end
        local json=body and Api.encode(body)
        if json and #json>Api.MAX_BODY then
            return false,'the body is '..#json..' bytes: the native part takes '..Api.MAX_BODY..' at most'
        end
        n=n%999999999+1
        local line='entry api '..n..' '..verb..' '..path..(json and ' '..Api.hex(json) or '')
        local ok,why=o.request(line)
        if not ok then return false,why end
        pending={n=n,done=done,at=o.clock()}
        o.log('entry: flow: call '..n..': '..verb..' '..path..(forgotten and ' (call '..forgotten..', forgotten at '
            ..'a close, may still run in the native part: it refuses this one until that one ends, so this one may '
            ..'wait '..Api.WAIT..' s)' or ''))
        return true
    end
    -- Each pass: the answer file read while a call waits.
    function self.tick()
        if not pending and not forgotten then return end
        local text=o.read(Api.FILE)
        local seq,status,body=(text or ''):match('^sbo%-api (%d+) (%d+)\n(.*)$')
        if forgotten and tonumber(seq)==forgotten then forgotten=nil end -- The native part is free again.
        if not pending then return end
        local p=pending
        if tonumber(seq)==p.n then
            pending,forgotten=nil,nil -- One call at a time: the native part ran this one, so it is free.
            status=tonumber(status)
            o.log('entry: flow: answer '..p.n..': '..(status==0 and 'no answer' or 'http '..status))
            local v=Json.decode(body)
            if status==403 and type(v)=='table' and v.error=='banned' and o.banned then o.banned(v) end
            p.done(status,v)
        elseif o.clock()-p.at>=Api.WAIT then
            pending=nil
            o.log('entry: flow: answer '..p.n..': none in '..Api.WAIT..' s (the server did not answer, or the native '
                ..'part refused the call: sbo-link.log says why)')
            p.done(0,nil)
        end
    end
    -- Forget the call that waits: its answer is dropped.
    function self.forget()
        if pending then forgotten=pending.n end
        pending=nil
    end
    return self
end
return Api
