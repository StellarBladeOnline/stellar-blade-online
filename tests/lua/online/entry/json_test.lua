-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.entry's copy of tests/lua/closet/json_test.lua, for its copy of the JSON decoder (online/entry/json.lua):
-- values and escapes, null kept apart from missing, errors with their line, comments, decoding in steps, no raise.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Json=require('online.entry.json')
local function same(a,b)
    if type(a)~='table' or type(b)~='table' then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

local v=Json.decode('{"a":[1,-2.5,1e3,true,false,null],"s":"x\\"y\\u00e9\\ud83d\\ude00"}')
assert(v.a[1]==1 and v.a[2]==-2.5 and v.a[3]==1000 and v.a[4]==true and v.a[5]==false)
assert(v.a[6]==Json.null,'null kept apart from missing')
assert(v.s=='x"y\u{e9}\u{1F600}','escapes and a surrogate pair')

local bad,why=Json.decode('{\n"a": 1,\n"b" 2\n}')
assert(bad==nil and why:find('line 3'),why)
assert(select(2,Json.decode('[1, 2'))~=nil,'unclosed array reported')
assert(Json.decode('{"a":1} extra')==nil,'text after the value')

assert(same(Json.decode('\239\187\191/* c */ [1, /* in */ 2,] // end'),{1,2}),'BOM, comments, trailing comma')

local parts={}
for i=1,300 do parts[#parts+1]=('{"id":"x%d","n":[%d,%d.5,true,null],"o":{"k":"v"}}'):format(i,i,i) end
local text='\239\187\191['..table.concat(parts,',')..',]'
local whole=Json.decode(text)
local now=0
local function clock() now=now+0.001; return now end
local step=Json.steps(text)
local steps,done,got=0,false,nil
repeat done,got=step(0.004,clock); steps=steps+1 until done or steps>1000
assert(done and steps>5,'over several calls: '..steps)
assert(same(got,whole) and got[300].n[4]==Json.null)
assert(rawequal(Json.decode(text),got) and not rawequal(Json.decode(text),got),'the next decode takes it, once')
local d,none,why3=Json.steps('[1,\n2,\n{"a" 1}]')(math.huge)
assert(d==true and none==nil and why3:find('line 3'))

for _,b in ipairs({'','{','"\\x"','[01x]','{"a":}',string.rep('[',100)}) do
    local good,val,w=pcall(Json.decode,b)
    assert(good and val==nil and type(w)=='string',b)
end
print('online.entry json_test ok')
