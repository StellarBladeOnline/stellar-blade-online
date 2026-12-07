-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online map's rows (online/entry/map/data.lua) against native/src/online/entry/map/map_rows.h's kOnlinemapRecipe
-- and kOnlinemapPatches: names, templates, IDs, each patched field's kind and value, no field more. The IDs are 7132,
-- 1000132 and 4000000001, outside the hall lobbies' blocks and SBO Xion's pair. No name ends in _<digits>. The shell's
-- camp is the arrival row.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local D=require('online.entry.map.data')
local f=assert(io.open('native/src/online/entry/map/map_rows.h'))
local src=f:read('a')
f:close()
local patches={}
for at,kind,value,text,field in assert(src:match('constexpr Patch kOnlinemapPatches%[%] = {\n(.-)\n};'))
    :gmatch('{(0x%x+), Kind::(%w+), ([%d%.%-]+),%s*([^}]-)},%s*// (%w+)') do
    patches[#patches+1]={at=tonumber(at),kind=kind,f=tonumber(value),text=text:match('^"(.*)"$'),field=field}
end
local TABLES={world='WorldTable',zone='ZoneTable',env='ZoneEnvSpawnTable'}
local DONORS={world='CombatTestMapMk2',zone='Zone_NK_Boss_Scarlet',env='TrainTest_EnvS_104'}
local KINDS={name='n',string='s',u8='e',names='N'}
local n=0
for t,name,donor,id,first,count in assert(src:match('constexpr Row kOnlinemapRecipe%[%] = {\n(.-)\n};'))
    :gmatch('{Table::(%a+), "([%w_]+)", "([%w_]+)", (%d+)u?,%s*(%d+),%s*(%d+)}') do
    n=n+1
    local r=assert(D.ROWS[n],'Lua lacks '..name)
    assert(r[1]==TABLES[t] and r[2]==name and r[3]==tonumber(id) and donor==DONORS[t],name)
    assert(#r[4]==tonumber(count),name..': '..#r[4]..' checks, '..count..' patches')
    for p=tonumber(first)+1,tonumber(first)+tonumber(count) do
        local pt,found=patches[p],nil
        for _,c in ipairs(r[4]) do if c[1]==pt.field then found=c end end
        assert(found and found[2]==KINDS[pt.kind],name..' lacks '..pt.field)
        assert(found[3]==(pt.text or pt.f),name..' '..pt.field)
    end
    assert(not name:find('_%d+$'),name..' ends in _<digits>')
end
assert(n==3 and #D.ROWS==3 and #patches==7,n..' rows, '..#patches..' patches')
assert(D.ROWS[1][2]==D.WORLD and D.WORLD_ID==7132 and D.ROWS[2][2]==D.ZONE and D.ZONE_ID==1000132,'world and zone')
assert(D.ROWS[3][2]==D.ARRIVAL and D.ARRIVAL_ID==4000000001,'the arrival row')
assert(D.ROWS[1][4][1][3]=='/Game/SBO_Online/Online_Studio.Online_Studio' and D.UMAP:lower()==D.MAP,'the level')
-- The halls' generator gives hall i the pair (7121 + i, 1000121 + i), five more kept free; SBO Xion holds 7131.
assert(D.WORLD_ID>7131 and D.ZONE_ID>1000131,'an ID the halls or SBO Xion hold')
assert(D.SHELL.camp==D.ARRIVAL and D.SHELL.map:find('^[%w_]+$'),'the shell names the arrival row')
local x,y,z,yaw=D.SHELL.at:match('^(%S+) (%S+) (%S+) (%S+)$')
assert(tonumber(x)==58200.15 and tonumber(y)==-13961.312 and tonumber(z)==42.7 and tonumber(yaw)==0,'the spot')
print('onlinemap_rows_test ok')
