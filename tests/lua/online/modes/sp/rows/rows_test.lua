-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's rows (online/modes/sp/rows/rows.lua) over fakes: the status text (the sp1 to sp7 lines as the
-- native part writes them), the 12 tables with the rows as written and the clock. Covered: the Lua list against
-- native/src/online/modes/sp/sp_rows.h (each batch's word, its rows' tables, names and IDs, in order); SP not
-- installed: nothing asked at the title; installed: nothing on your own saves, then the batches one at a time on the
-- coop save files, each with only the tables its rows use, the next one asked only once the one before is in and read
-- back; ready() false with the first batch's line that is not in, true once all seven are; a shut gate's refusal asked
-- again later; sbo off ends the wait. Then the aggro order's batch spaggro (rows/aggro.lua against aggro_rows.h): asked
-- after sp7, never part of ready(), a refusal of it stops no run. Then the strains' batch strains (rows/strains.lua
-- against strain_rows.h): asked next, also after a refused spaggro, never part of ready(). Then the arrivals' batch
-- arrive (rows/arrive.lua against arrive_rows.h) in the same way after the strains.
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
local Rows=require('online.modes.sp.rows.rows')

-- The Lua list against the native header.
local TABLES={effect='EffectTable',aeffect='EventActorEffectTable',item='ItemTable',boss='BossChallengeTable',
    condition='ConditionTable',iaction='EventItemActionTable',cgroup='ConditionGroupTable',
    turntable='TurntableSoundTable',spawn='EventSpawnTable',zevent='ZoneEventTable',phase='ZonePhaseEventTable',
    character='CharacterTable'}
do
    local f=assert(io.open('native/src/online/modes/sp/sp_rows.h'))
    local src=f:read('a')
    f:close()
    local b=0
    for i,body,word in src:gmatch('constexpr Row kSp(%d)Recipe%[%] = {\n(.-)\n};.-constexpr Batch kSp%d{"(%w+)"') do
        b=b+1
        assert(tonumber(i)==b and Rows.LIST[b].word==word and word=='sp'..b,word)
        local n=0
        for t,name,id in body:gmatch('{Table::(%a+), "([%w_]+)", [^,]+, (%d+)u,') do
            n=n+1
            local r=Rows.LIST[b].rows[n]
            assert(r[1]==TABLES[t] and r[2]==name and r[3]==tonumber(id) and #r[4]==0,name)
        end
        assert(n==#Rows.LIST[b].rows and n>0 and n<=255,word)
    end
    assert(b==7 and #Rows.LIST==7)
    f=assert(io.open('native/src/online/modes/sp/aggro_rows.h'))
    src=f:read('a')
    f:close()
    local function same(k,list,count)
        assert(src:match('constexpr Batch k'..k..'{"(%w+)"')==list.word)
        local n=0
        for t,name,id in src:match('k'..k..'Recipe%[%] = {\n(.-)\n};'):gmatch('{Table::(%a+), "([%w_]+)", [^,]+, (%d+)u,') do
            n=n+1
            local r=list.rows[n]
            assert(r[1]==TABLES[t] and r[2]==name and r[3]==tonumber(id) and #r[4]==0,name)
        end
        assert(n==count and #list.rows==count)
    end
    same('Spaggro',Rows.AGGRO,2)
    f=assert(io.open('native/src/online/modes/sp/strain_rows.h'))
    src=f:read('a')
    f:close()
    same('Strains',Rows.STRAINS,6)
    f=assert(io.open('native/src/online/modes/sp/arrive_rows.h'))
    src=f:read('a')
    f:close()
    same('Arrive',Rows.ARRIVE,5)
end

-- The tables, each row as the native part writes it (the read-back checks names and IDs only).
local tables={}
local ALL={table.unpack(Rows.LIST)}
ALL[#ALL+1]=Rows.AGGRO
ALL[#ALL+1]=Rows.STRAINS
ALL[#ALL+1]=Rows.ARRIVE
for _,b in ipairs(ALL) do
    for _,r in ipairs(b.rows) do
        tables[r[1]]=tables[r[1]] or object({rows={},IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
            FindRow=function(self,name) return self.rows[name] end})
        tables[r[1]].rows[r[2]]={ID=r[3]}
    end
end
local classes={}
StaticFindObject=function(path)
    local t=path:match('^/Game/Local/Data/(%a+)%.%a+$')
    if t then return tables[t] end
    if path:find('^/Script/') then
        classes[path]=classes[path] or object({path=path})
        return classes[path]
    end
end
local function words_of(b)
    local seen,out={},{}
    for _,r in ipairs(b.rows) do seen[r[1]]=true end
    for _,t in ipairs(require('core.enemy').TABLES) do
        if seen[t] then out[#out+1]=string.format('%s=0x%x',t,tables[t]:GetAddress()) end
    end
    return b.word..' rows '..table.concat(out,' ')
end
local function chars(b) local n=0; for _,r in ipairs(b.rows) do n=n+(r[1]=='CharacterTable' and 1 or 0) end; return n end
local function line_in(i,asks)
    local b=ALL[i]
    local c=chars(b)
    return string.format('%s=rows added=%d/%d asks=%d spawns=? char=%d/%d skills=0/0 stance=0/0',b.word,#b.rows,
        #b.rows,asks,c,c)
end

local logs,asked={},{}
local lines={}
local installed=false
local function status()
    local out={'mod=v'}
    for i,b in ipairs(ALL) do out[#out+1]=lines[i] or b.word..'=off' end
    return table.concat(out,'\n')..'\n'
end
local function new()
    logs,asked={},{}
    return Rows.new({log=function(m) logs[#logs+1]=m end,status=status,
        ask=function(l) asked[#asked+1]=l; return true,'asked the native part: '..l end,
        installed=function() return installed end})
end
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return l end end end

-- sp_rows_not_installed: nothing asked or said at the title.
local r=new()
for _=1,3 do r.title(true,true) end
assert(#asked==0 and #logs==0)
local ok,why=r.ready()
assert(ok==false and why=='sp1=off',tostring(why))
-- sp_rows_one_at_a_time: not on your own saves; then sp1 alone, sp2 once sp1 is in and read back, up to sp7.
installed=true
r=new()
r.title(true,false)
assert(#asked==0,'Not on your own saves')
for i,b in ipairs(Rows.LIST) do
    r.title(true,true)
    assert(#asked==i and asked[i]==words_of(b),tostring(asked[i]))
    r.title(true,true)
    assert(#asked==i,'One batch at a time')
    lines[i]=line_in(i,1)
    clock=clock+0.5
    r.tick()
    assert(logged('sp'..i..' rows read back through FindRow: '..#b.rows..'/'..#b.rows..' authored rows'),logs[#logs])
    ok,why=r.ready()
    assert(ok==(i==#Rows.LIST),tostring(why))
end
assert(logged('sp1 title: the coop save files and Survival Protocol installed: the rows asked before any save loads'))
assert(r.ready()==true and r.aggro_ready()==false)
-- sp_rows_aggro: the aggro order's batch after the last one. A refusal leaves ready() true and is not asked again.
r.title(true,true)
assert(#asked==8 and asked[8]==words_of(Rows.AGGRO),tostring(asked[8]))
lines[8]='spaggro=refused added=0/2 asks=1 spawns=? why=id table=EffectTable row=RL_E_Aggro'
clock=clock+0.5
r.tick()
assert(r.ready()==true and r.aggro_ready()==false,'A refused aggro batch stops the runs')
clock=clock+20
r.title(true,true)
assert(#asked==9 and asked[9]==words_of(Rows.STRAINS),'The strains wait for a refused aggro batch: '..tostring(asked[9]))
lines[9]='strains=refused added=0/6 asks=1 spawns=? why=id table=EffectTable row=SBOStrain_Frost'
clock=clock+0.5
r.tick()
assert(r.ready()==true and r.strains_ready()==false,'A refused strains batch stops the runs')
r.title(true,true)
assert(#asked==10 and asked[10]==words_of(Rows.ARRIVE),'The arrivals wait for a refused strains batch: '..tostring(asked[10]))
lines[10]='arrive=refused added=0/5 asks=1 spawns=? why=id table=EffectTable row=SBOArrive_Antlion'
clock=clock+0.5
r.tick()
assert(r.ready()==true and r.arrive_ready()==false,'A refused arrivals batch stops the runs')
r.title(true,true)
assert(#asked==10,'A taken ID comes back the same')
-- Rows in: read back, aggro_ready() true.
lines[8],lines[9],lines[10]=nil,nil,nil
r=new()
r.title(true,true)
assert(#asked==1 and asked[1]==words_of(Rows.AGGRO))
lines[8]=line_in(8,1)
clock=clock+0.5
r.tick()
assert(r.aggro_ready()==true and logged('spaggro rows read back through FindRow: 2/2 authored rows'),logs[#logs])
assert(r.strains_ready()==false)
r.title(true,true)
assert(#asked==2 and asked[2]==words_of(Rows.STRAINS),'The strains after the aggro order')
lines[9]=line_in(9,1)
clock=clock+0.5
r.tick()
assert(r.strains_ready()==true and logged('strains rows read back through FindRow: 6/6 authored rows'),logs[#logs])
assert(r.arrive_ready()==false)
r.title(true,true)
assert(#asked==3 and asked[3]==words_of(Rows.ARRIVE),'The arrivals after the strains')
lines[10]=line_in(10,1)
clock=clock+0.5
r.tick()
assert(r.arrive_ready()==true and logged('arrive rows read back through FindRow: 5/5 authored rows'),logs[#logs])
r.title(true,true)
assert(#asked==3,'Once a game run')
-- A Lua reload with the rows in: ready() from the lines, nothing asked.
r=new()
r.title(true,true)
assert(r.ready()==true and #asked==0)
-- sp_rows_shut_gate: a refusal of a gate that stayed shut is asked again 10 s later; ready() names the line.
lines={line_in(1,1)}
r=new()
r.title(true,true)
assert(#asked==1 and asked[1]==words_of(Rows.LIST[2]))
lines[2]='sp2=refused added=0/'..#Rows.LIST[2].rows..' asks=1 spawns=? why=busy table=- row=-'
clock=clock+0.5
r.tick()
ok,why=r.ready()
assert(ok==false and why==lines[2],tostring(why))
r.title(true,true)
assert(#asked==1,'Not before 10 s')
clock=clock+10
r.title(true,true)
assert(#asked==2 and asked[2]==words_of(Rows.LIST[2]) and logged('(try 2 of 4)'))
-- sbo off: the wait ends, nothing more is asked by this flow.
r.stop()
lines[2]=nil
print('sp rows_test: ok')
