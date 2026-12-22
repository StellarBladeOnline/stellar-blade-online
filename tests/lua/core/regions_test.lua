-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- core/regions.lua: the weather regions of the maps, their index, the closed halls and the fixed maps without one; the
-- regions by place on Outlands with their weights over Exile's Road's band.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Regions=require('core.regions')

assert(#Regions.NAMES==9 and Regions.NAMES[0]=='wasteland' and Regions.NAMES[9]=='halls')
for map,row in pairs(Regions.MAPS) do
    assert(map==map:lower(),map)
    assert(Regions.NAMES[row.index]==row.name,map)
    assert(type(row.precip)=='boolean' and type(row.engine)=='boolean' and type(row.dry)=='boolean',map)
end
assert(Regions.of(nil)==nil)
local x=Regions.of('/game/sbo_world/xion_p')
assert(x.name=='xion' and x.index==4 and x.precip and not x.engine and not x.dry)
assert(Regions.of('/game/art/bg/worldmap/level_p/e04').index==4,'Vanilla Xion and SBO Xion share a region')
local o=Regions.of('/game/sbo_world/outlands_p')
assert(o.name=='wasteland' and o.index==0 and o.precip and not o.engine and not o.dry,'Outlands: the Wasteland\'s row')
assert(Regions.of('/game/sbo_lobby/lobby_station').precip==false and Regions.of('/game/sbo_lobby/lobby_foyer').precip==false)
assert(Regions.of('/game/sbo_lobby/lobby_hotel').precip==true and Regions.of('/game/sbo_lobby/lobby_terrace').name=='halls')
assert(Regions.of('/game/art/bg/worldmap/level_p/b07').dry==true and Regions.of('/game/art/bg/worldmap/level_p/b07').name=='spire4')
assert(Regions.of('/game/art/bg/worldmap_dlc_01/level_p/mxiii_p').name=='matrix13')
assert(Regions.of('/game/dlc_2/art/bg/worldmap_nk_minigame/nk_minigame_02_p').name=='nikke')
for _,fixed in ipairs({'/game/dlc_2/art/bg/worldmap_nk/nk_p','/game/art/bg/worldmap/level_p/g03',
    '/game/art/bg/worldmap/level_p/c05','/game/art/bg/worldmap/dungeon_p/alteslab_p',
    '/game/art/bg/worldmap/dungeon_p/abysslab_p','/game/art/bg/worldmap/dungeon_p/ending_p',
    '/game/art/bg/worldmap/dungeon_p/epilogue_p','/game/lobby/lobby','/game/somewhere/else'}) do
    assert(Regions.of(fixed)==nil,fixed)
end
-- Regions by place on Outlands: the Wasteland's row south of X 2900 m, the Great Desert's north of it, both with
-- place 1; their weights over the band X 2400..3400 m: 1 out of it, 0.5 on its middle line.
local OL='/game/sbo_world/outlands_p'
local function at(x,y) local r,w=Regions.at(OL,x,y); return r.name,w,r end
local name,w,r=at(0,0)
assert(name=='wasteland' and w==1 and r.index==0 and r.place==1 and r.precip and not r.dry and not r.engine)
name,w,r=at(592100,-50400)
assert(name=='desert' and w==1 and r.index==1 and r.place==1 and r.precip and not r.dry and not r.engine)
for _,c in ipairs({{240000,'wasteland',1},{265000,'wasteland',0.75},{289999,'wasteland',0.50001},
        {290000,'desert',0.5},{315000,'desert',0.75},{340000,'desert',1},{230000,'wasteland',1}}) do
    name,w=at(c[1],-40000)
    assert(name==c[2] and math.abs(w-c[3])<1e-9,c[1]..' '..name..' '..w)
end
assert(select(3,at(0,0))==select(3,at(100,100)),'One row object per region and map')
assert(Regions.at(OL,0,0)~=Regions.of(OL) and Regions.of(OL).place==nil,'Regions.of stays the map\'s own row')
local x2,w2=Regions.at('/game/sbo_world/xion_p',300000,0)
assert(x2==Regions.of('/game/sbo_world/xion_p') and w2==1 and x2.place==nil,'A map without places')
assert(Regions.at(nil,0,0)==nil and Regions.at('/game/somewhere/else',0,0)==nil)
for map,p in pairs(Regions.PLACES) do
    assert(Regions.MAPS[map] and math.type(p.place)=='integer' and p.place>=1,map)
    for _,row in ipairs(p.rows) do
        assert(row.name~=Regions.of(map).name,map)
        assert(not row.band or select(2,Regions.at(map,row.x0,row.y0))==0.5,map)
        assert(row.x0<row.x1 and row.y0<row.y1 and (row.band or 0)>=0,map)
    end
end
print('core regions_test ok')
