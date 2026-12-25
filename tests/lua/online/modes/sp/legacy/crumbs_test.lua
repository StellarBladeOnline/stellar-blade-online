-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the crash crumbs of each callback, hook and safe() block (crumbs.txt) are written
-- only while SP's run is on. Outside a run they made 117 flushed writes and about 15 KB of garbage a second.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local crumbs,tags={},0
local env=setmetatable({},{__index=_G})
env.print=function() end
env.os=setmetatable({clock=function() return 0 end},{__index=os})
env.rlCrumb=function(t) crumbs[#crumbs+1]=t end
for _,name in ipairs({'rlCbTag','rlCbIn','rlCbOut','rlGuard','rlCrumbWrap'}) do assert(load(fn(name),name,'t',env))() end
local realTag=env.rlCbTag
env.rlCbTag=function(...) tags=tags+1 return realTag(...) end
-- safe() is local to main.lua: load it with its upvalues
local a=assert(s:find('\nlocal safeDepth = 0\n',1,true),'safe upvalues')
local b=assert(s:find('\nlocal function safe(label, fn)',a,true),'safe')
local c=assert(s:find('\nend\n',b,true),'safe end')
env.rlLuaTime,env.rlLuaBy=0,{}
local safe=assert(load(s:sub(a+1,c+4)..'return safe\n','safe','t',env))()
env.rlCrumbAll=true

-- no run: a timer callback, a hook and a safe() block run, write no crumb and build no tag
env.rlRunActive=false
local runs=0
local g=env.rlGuard(function() runs=runs+1 end,'timer')
g()
env.rlCrumbWrap(function() runs=runs+1 end,'hook x')()
safe('block',function() runs=runs+1 end)
assert(runs==3,'the callbacks ran')
assert(#crumbs==0,'no crumb outside a run: '..#crumbs)
assert(tags==0,'no tag built outside a run')

-- a run: each one writes its crumbs
env.rlRunActive=true
g()
env.rlCrumbWrap(function() end,'hook x')()
safe('block',function() end)
assert(#crumbs==5,'crumbs in a run: '..#crumbs)
assert(crumbs[1]:match('^> tm ') and crumbs[2]=='<' and crumbs[3]=='> hook x' and crumbs[4]=='<' and crumbs[5]=='. block')

-- the run ends inside a callback: its closing crumb is still written, so the crumbs stay paired
crumbs={}
env.rlGuard(function() env.rlRunActive=false end,'timer')()
assert(#crumbs==2 and crumbs[2]=='<','the closing crumb follows the opening one')
-- the run starts inside a callback: no closing crumb without an opening one
crumbs={}
env.rlCrumbWrap(function() env.rlRunActive=true end,'hook y')()
assert(#crumbs==0,'no closing crumb without an opening one')

-- crumbs off (rlCrumbAll false): none in a run either
env.rlCrumbAll=false
env.rlRunActive=true
crumbs={}
g()
safe('block',function() end)
assert(#crumbs==0,'rlCrumbAll false writes none')

-- a crumb write that held the frame is named
local said,wall={},0
env.print=function(l) said[#said+1]=l end
env.os=setmetatable({clock=function() return wall end},{__index=os})
env.RL_CRUMB_N,env.RL_CRUMB_ROT=0,40000
local cost=0.001
env.RL_CRUMB_F={write=function() end,flush=function() wall=wall+cost end}
for _,name in ipairs({'rlWriteSlow','rlCrumb'}) do assert(load(fn(name),name,'t',env))() end
env.rlCrumb('fast')
assert(#said==0)
cost=0.121
env.rlCrumb('slow')
assert(#said==1 and said[1]:find('HITCH crumb write 121 ms',1,true),tostring(said[1]))
print('crumbs_test: ok')
