-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online map (online/entry/map/map.lua) over fakes: the status text (the onlinemap line as the native part writes
-- it), the three tables with the rows as written, the pak folder and the clock. Covered: the pak gate (found, missing,
-- read once a Lua load); the rows asked with only their three tables and no EVE, then read back by name, ID and patched
-- field before done(true); rows that read back other than written; a refusal that stays (a taken ID) ends at once; a
-- shut gate asked again RETRY s later, TRIES asks at most; rows already in only read back; one ask at a time; stop()
-- ends the wait with no done.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local clock=100
os.clock=function() return clock end
local next_address=0x70000
local function object(t)
    next_address=next_address+0x100
    local at=next_address
    t.type=t.type or function() return 'UObject' end
    t.IsValid=t.IsValid or function() return true end
    t.GetAddress=t.GetAddress or function() return at end
    return t
end
package.loaded.UEHelpers={}
package.loaded['core.player']={her=function() return nil end} -- At the title: no EVE.
local Map=require('online.entry.map.map')
local D=require('online.entry.map.data')

-- The rows as the native part writes them (FName fields as their text, lists as a table).
local function written()
    return {
        WorldTable={SBO_Online={ID=7132,UMapPath='/Game/SBO_Online/Online_Studio.Online_Studio'}},
        ZoneTable={Zone_SBO_Online={ID=1000132,WorldAlias='SBO_Online',ZoneType=5,StartPointAlias='SBO_OnlineStudio'}},
        ZoneEnvSpawnTable={SBO_Online_Arrival={ID=4000000001,ZoneList={'Zone_SBO_Online'},
            EnvActorName='SBO_Online_Arrival',SaveType=0}},
    }
end
local tables={}
local function load(rows)
    for t,list in pairs(rows) do
        tables[t]=tables[t] or object({IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
            FindRow=function(self,name) return self.rows[name] end})
        tables[t].rows=list
    end
end
load({WorldTable={},ZoneTable={},ZoneEnvSpawnTable={}})
local classes={}
StaticFindObject=function(path)
    local t=path:match('^/Game/Local/Data/(%a+)%.%a+$')
    if t then return tables[t] end
    if path:find('^/Script/') then
        classes[path]=classes[path] or object({path=path})
        return classes[path]
    end
end
local words=string.format('onlinemap rows ZoneEnvSpawnTable=0x%x WorldTable=0x%x ZoneTable=0x%x',
    tables.ZoneEnvSpawnTable:GetAddress(),tables.WorldTable:GetAddress(),tables.ZoneTable:GetAddress())

local line='onlinemap=off'
local logs,asked,reads={},{},0
local files={}
local function new()
    logs,asked,reads={},{},0
    return Map.new({log=function(m) logs[#logs+1]=m end,status=function() return 'mod=v\n'..line..'\n' end,
        ask=function(l) asked[#asked+1]=l; return true,'asked' end,paks='C:\\SB\\Content\\Paks',
        read=function(path) reads=reads+1; return files[path] end})
end
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return l end end end
local IN='onlinemap=rows added=3/3 asks=%d spawns=? char=0/0 skills=0/0 stance=0/0'

-- map_gate: no pak, nothing found and why; the answer is kept for the Lua load.
local m=new()
local v,why=m.gate()
assert(v==nil and why:find('zSBO_Online',1,true),tostring(why))
local before=reads
assert(m.gate()==nil and reads==before,'read once a Lua load')
-- With the pak: its .utoc names SBO_Online and Online_Studio.umap, its .pak and .ucas beside it.
local utoc='-==--==--==--==-'..string.pack('<I4I4I4I4I4',0,144,1,1,12)..string.rep('\0',144-36)
    ..string.rep('\0',12)..string.rep('\0',10)..string.pack('<I5I3I4',0,100,0)..'SBO_Online Online_Studio.umap'
local base='C:\\SB\\Content\\Paks\\~mods\\zSBO_Online'
files[base..'.utoc'],files[base..'.pak'],files[base..'.ucas']=utoc,'p','c'
m=new()
v=m.gate()
assert(v==#utoc..'_100',tostring(v))

-- map_rows: asked with its three tables only, then read back; done(true) once.
local done={}
local function hear(ok,w) done[#done+1]={ok,w} end
m=new()
assert(m.rows(hear)==true and #asked==1 and asked[1]==words,tostring(asked[1]))
assert(m.rows(hear)==false,'one ask at a time')
load(written())
line=IN:format(1)
clock=clock+0.5
m.tick()
assert(#done==1 and done[1][1]==true and logged('onlinemap rows: 3/3 in and read back'),logs[#logs])
-- map_rows_in: a later ask reads the rows back and asks nothing.
done={}
m=new()
m.rows(hear)
assert(#asked==0 and #done==1 and done[1][1]==true)
-- map_rows_differ: a field other than written ends the ask with false.
local t=written()
t.ZoneEnvSpawnTable.SBO_Online_Arrival.ZoneList={'Zone_Xion_10'}
load(t)
done={}
m=new()
m.rows(hear)
assert(#done==1 and done[1][1]==false and done[1][2]:find('ZoneList',1,true),tostring(done[1] and done[1][2]))
-- map_rows_refused: a taken ID stays refused: false at once, nothing asked again.
load({WorldTable={},ZoneTable={},ZoneEnvSpawnTable={}})
line='onlinemap=off'
done={}
m=new()
m.rows(hear)
line='onlinemap=refused added=2/3 asks=1 spawns=? why=id table=ZoneEnvSpawnTable row=SBO_Online_Arrival'
clock=clock+0.5
m.tick()
assert(#done==1 and done[1][1]==false and #asked==1,tostring(#done))
clock=clock+10
m.tick()
assert(#asked==1)
-- map_rows_shut_gate: a shut gate is asked again RETRY s later, TRIES asks in all, then false.
line='onlinemap=off'
done={}
m=new()
m.rows(hear)
for k=1,Map.TRIES do
    assert(#asked==k,k..' asks, not '..#asked)
    line=('onlinemap=refused added=0/3 asks=%d spawns=? why=busy table=- row=-'):format(k)
    clock=clock+0.5
    m.tick()
    if k<Map.TRIES then
        assert(#done==0 and logged('the gate stayed shut'))
        m.tick()
        assert(#asked==k,'not before RETRY s')
        clock=clock+Map.RETRY
        m.tick()
    end
end
assert(#done==1 and done[1][1]==false and #asked==Map.TRIES)
-- map_stop: stop() ends the wait with no done; a new ask may follow.
line='onlinemap=off'
done={}
m=new()
m.rows(hear)
m.stop()
line=IN:format(1)
load(written())
clock=clock+0.5
m.tick()
assert(#done==0 and m.rows(hear)==true)
assert(D.MAP=='/game/sbo_online/online_studio')
print('onlinemap map_test ok')
