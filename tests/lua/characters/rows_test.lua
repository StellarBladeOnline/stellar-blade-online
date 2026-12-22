-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters batch at the title (characters/rows/rows.lua) over fakes: the status text, the clock, EquipmentTable
-- and ItemTable with the rows as the native part writes them. Covered: asked on the coop save files only, never on
-- SB's own saves or the Online save; its request names its two tables; main/pass.lua runs the characters tick before
-- every other title ask; rows in before the load: nothing given; rows after the load with slot 5 on SB's fallback or
-- empty: one give then one equip of the kept item; slot 5 on another suit, or no kept item: nothing given.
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
package.loaded['core.player']={her=function() return nil end}
local List=require('characters.rows.list')
local Rows=require('characters.rows.rows')

local tables={}
for _,t in ipairs({'EquipmentTable','ItemTable'}) do
    local rows={}
    for _,r in ipairs(List.ROWS) do
        if r[1]==t then
            local x={ID=r[3]}
            for _,c in ipairs(r[4]) do x[c[1]]=c[3] end
            rows[r[2]]=x
        end
    end
    tables[t]=object({rows=rows,IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
        FindRow=function(self,name) return self.rows[name] end})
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
local ROWS_IN='characters=rows added=36/36 asks=1 spawns=? char=0/0 skills=0/0 stance=0/0'

local logs,asked,calls,line,kept,slot5={},{},{},'characters=off',nil,nil
local function new()
    logs,asked,calls,line={},{},{},'characters=off'
    return Rows.new({log=function(m) logs[#logs+1]=m end,status=function() return 'mod=v\n'..line..'\n' end,
        ask=function(l) asked[#asked+1]=l; return true,'asked' end,kept=function() return kept end,
        slot5=function() return slot5 end,give=function(a) calls[#calls+1]='give '..a; return true end,
        equip=function(a) calls[#calls+1]='equip '..a; return true end})
end
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return l end end end

-- Not on SB's own saves nor on the Online save (coop false), not outside the title; once on the coop save files.
local x=new()
x.title(true,false)
x.title(false,true)
assert(#asked==0,'Coop save files at the title only')
x.title(true,true)
assert(#asked==1 and asked[1]==string.format('characters rows ItemTable=0x%x EquipmentTable=0x%x',
    tables.ItemTable:GetAddress(),tables.EquipmentTable:GetAddress()),asked[1])
assert(logged('title: the coop save files: the rows asked before any save loads (try 1 of 4)'),logs[#logs])
-- The rows before the load: in, read back, nothing given.
kept,slot5='SBOChar_lily_stargazer',nil
line=ROWS_IN
clock=clock+0.5
x.tick(function() return {} end)
assert(x.ok()==true and logged('the rows are in, before any save loads') and #calls==0,logs[#logs])

-- The rows after the load (the title closed before the answer), slot 5 on SB's fallback: one give, then one equip.
local function late(worn)
    x=new()
    x.title(true,true)
    x.title(false,true) -- A save loads: the title closes.
    slot5=worn
    line=ROWS_IN
    clock=clock+0.5
    x.tick(function() return nil end)
    assert(#calls==0,'Nothing before EVE is in the world')
    x.tick(function() return {} end)
    x.tick(function() return {} end)
end
late('BS_Green_Suit')
assert(#calls==2 and calls[1]=='give SBOChar_lily_stargazer' and calls[2]=='equip SBOChar_lily_stargazer',
    table.concat(calls,', '))
assert(logged('SBOChar_lily_stargazer given back (true) and equipped (true) over BS_Green_Suit'),logs[#logs])
-- The same with slot 5 empty.
late(nil)
assert(#calls==2 and calls[1]=='give SBOChar_lily_stargazer' and calls[2]=='equip SBOChar_lily_stargazer')
-- Slot 5 on another suit: nothing given. No kept item: nothing given.
late('BS_37')
assert(#calls==0 and logged('slot 5 holds BS_37'))
kept=nil
late('BS_Green_Suit')
assert(#calls==0 and logged('no SBOChar_ item kept'))

-- A Lua reload with the rows in from an earlier load: this load asks nothing, so the status line answers. Before that
-- answer, and while this load's own ask waits for its read-back, nothing is decided.
x=new()
assert(x.ok()==nil,'No rows yet')
line=ROWS_IN
assert(x.ok()==true,'The rows of an earlier Lua load')
x.title(true,true)
assert(#asked==0 and logged('title: the rows are in already') and x.ok()==true,logs[#logs])
x.tick(function() return {} end)
assert(#calls==0,'Nothing given')
x=new()
x.title(true,true)
line=ROWS_IN
assert(#asked==1 and x.ok()==nil,'Its own ask waits for the read-back')
clock=clock+0.5
x.tick(function() return {} end)
assert(x.ok()==true,'Read back')

-- main/pass.lua runs the characters tick (which asks the batch) before every other title ask.
do
    local f=assert(io.open('mod/StellarBladeOnline/Scripts/main/pass.lua'))
    local src=f:read('a')
    f:close()
    local tick=assert(src:find('M.guarded(\'characters\',M.characters.tick)',1,true))
    for _,w in ipairs({'mxiii','lily','halls','teamshop','sboxion'}) do
        assert(tick<assert(src:find('M.guarded(\''..w..'\',M.'..w..'.title',1,true)),w)
    end
end
print('characters rows_test: ok')
