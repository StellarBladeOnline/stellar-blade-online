-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' rows (world/maps/outlands/data.lua) against native/src/world/maps/outlands/outlands_rows.h's
-- kOutlandsRecipe and kOutlandsPatches: names, templates, IDs, each patched field's kind and value, no field more. The
-- IDs are 7133, 1000133 and 1000134, past SBO Xion's and the Online map's. No name ends in _<digits>: the warp sends
-- FName number 0. Every check proves a patch (its value differs from the donors'). Then the test points: each names
-- one of the two zones (or SBO Xion's, with its map), lies inside the world map's playable bounds and the actor bound,
-- and the usage order lists each once. The switch-off lists each class path once, every one a class object path.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local D=require('world.maps.outlands.data')
local f=assert(io.open('native/src/world/maps/outlands/outlands_rows.h'))
local src=f:read('a')
f:close()
local patches={}
for at,kind,value,text,field in assert(src:match('constexpr Patch kOutlandsPatches%[%] = {\n(.-)\n};'))
    :gmatch('{(0x%x+), Kind::(%w+), ([%d%.%-]+),%s*([^}]-)},%s*// (%w+)') do
    patches[#patches+1]={at=tonumber(at),kind=kind,f=tonumber(value),text=text:match('^"(.*)"$'),field=field}
end
local TABLES={world='WorldTable',zone='ZoneTable'}
local DONORS={SBO_Outlands='CombatTestMapMk2',Zone_SBO_Outlands_WL='Zone_WLA_10',Zone_SBO_Outlands_GD='Zone_WLB_10'}
local KINDS={name='n',string='s',u8='e',names='N'}
local n=0
for t,name,donor,id,first,count in assert(src:match('constexpr Row kOutlandsRecipe%[%] = {\n(.-)\n};'))
    :gmatch('{Table::(%a+), "([%w_]+)", "([%w_]+)", (%d+)u?,%s*(%d+),%s*(%d+)}') do
    n=n+1
    local r=assert(D.ROWS[n],'Lua lacks '..name)
    assert(r[1]==TABLES[t] and r[2]==name and r[3]==tonumber(id) and donor==DONORS[name],name)
    assert(#r[4]==tonumber(count),name..': '..#r[4]..' checks, '..count..' patches')
    for p=tonumber(first)+1,tonumber(first)+tonumber(count) do
        local pt,found=patches[p],nil
        for _,c in ipairs(r[4]) do if c[1]==pt.field then found=c end end
        assert(found and found[2]==KINDS[pt.kind],name..' lacks '..pt.field)
        assert(found[3]==(pt.text or pt.f),name..' '..pt.field)
        assert(found[4]==true,name..' '..pt.field..': every patch here changes the donor')
    end
    assert(not name:find('_%d+$'),name..' ends in _<digits>')
end
assert(n==3 and #D.ROWS==3 and #patches==11,n..' rows, '..#patches..' patches')
assert(D.ROWS[1][2]==D.WORLD and D.ROWS[1][3]==7133 and D.WORLD_ID==7133,'the world row')
assert(D.ROWS[2][2]==D.WL and D.ROWS[2][3]==1000133 and D.ROWS[3][2]==D.GD and D.ROWS[3][3]==1000134,'the zone rows')
assert(D.ROWS[1][4][1][3]=='/Game/SBO_World/Outlands_P.Outlands_P' and D.UMAP:lower()==D.MAP,'the level')
assert(D.ZONES[D.WL] and D.ZONES[D.GD] and not D.ZONES.Zone_SBO_Xion,'the two zones')
-- The points.
local seen=0
for _,name in ipairs(D.ORDER) do
    local p=assert(D.POINTS[name],name)
    seen=seen+1
    for _,k in ipairs({'X','Y','Z','Yaw'}) do assert(type(p[k])=='number',name..' '..k) end
    assert(math.abs(p.X)<1048576 and math.abs(p.Y)<1048576 and math.abs(p.Yaw)<=360,name..': past the actor bound')
    if p.map then
        assert(p.zone=='Zone_SBO_Xion' and p.map=='/game/sbo_world/xion_p',name)
    else
        assert(D.ZONES[p.zone],name..': no zone of Outlands')
        -- The world map's playable bounds (X -2646..8442 m, Y -4032..1512 m) and its floor.
        assert(p.X>=-264600 and p.X<=844200 and p.Y>=-403200 and p.Y<=151200 and p.Z>D.FLOOR,name..': out of bounds')
        -- The Desert from the Desert's south edge (4410 m) on: its zone; the Wasteland and Exile's Road: theirs.
        assert((p.X>=441000)==(p.zone==D.GD),name..': the zone of the other part')
    end
end
local listed=0
for _ in pairs(D.POINTS) do listed=listed+1 end
assert(seen==12 and listed==12,'each point once in the usage order')
-- proof: more than 1.5 km (the copies' FullLevelStream distance) from the proof tile Road_A_y4 and its control
-- Road_B_y2, so neither is loaded where her test starts. Their boxes, cm, from the tile set of the pak's build.
local function off_box(p,x0,x1,y0,y1)
    local dx,dy=math.max(x0-p.X,0,p.X-x1),math.max(y0-p.Y,0,p.Y-y1)
    return math.sqrt(dx*dx+dy*dy)
end
local proof=D.POINTS.proof
assert(off_box(proof,138600,189000,-100800,-50400)>150000 and off_box(proof,189000,239400,0,50400)>150000,
    'proof within 1.5 km of a proof tile')
-- north: past 5.24 km on X, where a float steps by 0.0625 cm.
assert(D.POINTS.north.X>524288,'north under 5.24 km')
-- The switch-off's classes.
local paths=0
local kinds={}
for _,s in ipairs(D.SWITCH_OFF) do
    assert(not kinds[s.path],s.path..' twice')
    kinds[s.path]=true
    paths=paths+1
    assert(s.path:match('^/Script/%w+%.%w+$') or s.path:match('^/Game/[%w_/]+/([%w_]+)%.([%w_]+)_C$'),s.path)
    local asset,class=s.path:match('/([%w_]+)%.([%w_]+)$')
    assert(s.path:find('^/Script/') or class==asset..'_C',s.path..': the class is not its asset\'s')
end
assert(paths==48,paths..' classes')
print('outlands_rows_test ok')
