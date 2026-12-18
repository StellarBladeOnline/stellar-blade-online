-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The weather regions of the maps, for every module to read (the precedent: core/worlds.lua). A region's index is its
-- row in native/src/game/worldclock.h's kRegionTable, the number the sky and weather requests carry;
-- tests/tools/regions_test.py checks both lists name the same regions in the same order. A map with no row (the Nest,
-- the labs, the ending, the beach, the FFA arena, the title world) has no region: it never gets weather.
local Regions={}

-- Index to name, from 0.
Regions.NAMES={[0]='wasteland','desert','eidos7','eidos9','xion','matrix11','spire4','nikke','matrix13','halls'}
local INDEX={}
for i=0,#Regions.NAMES do INDEX[Regions.NAMES[i]]=i end

-- Keys: the world's package path lowercased, as U.map_of gives it. precip: rain and snow fall there (false in the
-- closed halls). engine: SBO's own map with no SB env settings (world/daynight/rule.lua's sky='engine' rows). dry: a
-- storm there brings no rain.
Regions.MAPS={}
local function region(name,maps,flags)
    for _,map in ipairs(maps) do
        local f=flags[map] or flags
        Regions.MAPS[map]={name=name,index=INDEX[name],precip=f.precip~=false,engine=f.engine==true,
            dry=f.dry==true}
    end
end
local LOBBY='/game/sbo_lobby/'
-- Outlands (world/maps/outlands), the Online world map of the Wasteland, Exile's Road and the Great Desert: the
-- Wasteland's row, its own region; Regions.PLACES gives the Great Desert's north of Exile's Road's sky band.
region('wasteland',{'/game/art/bg/worldmap/e03_wasteland_p/e03_wasteland_p','/game/sbo_world/outlands_p'},{})
region('desert',{'/game/art/bg/worldmap/e05_greatdesert_p/e05_greatdesert_p'},{})
region('eidos7',{'/game/art/bg/worldmap/level_p/f02'},{})
region('eidos9',{'/game/art/bg/worldmap/level_p/f01'},{})
region('xion',{'/game/art/bg/worldmap/level_p/e04','/game/sbo_world/xion_p'},{})
region('matrix11',{'/game/art/bg/worldmap/dungeon_p/matrix_xi'},{})
region('spire4',{'/game/art/bg/worldmap/level_p/b07'},{dry=true})
region('nikke',{'/game/dlc_2/art/bg/worldmap_nk_minigame/nk_minigame_p',
    '/game/dlc_2/art/bg/worldmap_nk_minigame/nk_minigame_02_p'},{})
region('matrix13',{'/game/art/bg/worldmap_dlc_01/level_p/mxiii_p'},{engine=true})
region('halls',{LOBBY..'lobby_hotel',LOBBY..'lobby_station',LOBBY..'lobby_cloister',LOBBY..'lobby_foyer',
    LOBBY..'lobby_terrace'},{[LOBBY..'lobby_hotel']={engine=true},
    [LOBBY..'lobby_station']={engine=true,precip=false},[LOBBY..'lobby_cloister']={engine=true},
    [LOBBY..'lobby_foyer']={engine=true,precip=false},[LOBBY..'lobby_terrace']={engine=true}})

-- The region of a map: {name=, index=, precip=, engine=, dry=}, or nil.
function Regions.of(map) return map and Regions.MAPS[map] or nil end

-- Weather regions by place, on a map whose region follows the player (a map that holds several regions: each env
-- volume draws the weather of the region at its own position; the player's region is the one at EVE's place). place:
-- the map's number in native/src/game/worldclock.h's kPlaces, which holds the same rows in the same order
-- (tests/tools/regions_test.py compares them): the sky pass draws each env volume with the region of its own place.
-- The first row whose box (cm, the map's frame: X north, Y east) holds a place gives its region, else the map's own
-- (MAPS). band (cm): the width of the crossfade centred on the row's low-X edge, where the map's env volumes
-- cross-fade the sky; Regions.at gives the weight of the region on each side.
Regions.PLACES={
    -- Outlands: north of X 2900 m, the middle of Exile's Road's 1 km sky band X 2400..3400 m around the Solar Tower,
    -- the Great Desert.
    ['/game/sbo_world/outlands_p']={place=1,rows={{name='desert',x0=290000,x1=1048576,y0=-1048576,y1=1048576,
        band=100000}}},
}
local placed={} -- map -> region name -> its row on that map: the region's flags and the map's place number.
local function placed_row(map,name)
    placed[map]=placed[map] or {}
    if not placed[map][name] then
        local own=Regions.MAPS[map]
        local r=own.name==name and own or {name=name,index=INDEX[name],precip=true,engine=false,dry=false}
        placed[map][name]={name=r.name,index=r.index,precip=r.precip,engine=r.engine,dry=r.dry,
            place=Regions.PLACES[map].place}
    end
    return placed[map][name]
end

-- The region at (x, y) cm on map and its weight there: on a map of PLACES the row that holds the place (place= its
-- number), weight 1, or 0.5 to 1 inside a band, where the other side's region holds the rest; elsewhere Regions.of(map)
-- and 1; nil for a map with no region.
function Regions.at(map,x,y)
    local p=map and Regions.PLACES[map]
    if not p then
        local own=Regions.of(map)
        return own,own and 1 or nil
    end
    for _,r in ipairs(p.rows) do
        if y>=r.y0 and y<r.y1 and x<r.x1 then
            local half=(r.band or 0)/2
            if x>=r.x0 then return placed_row(map,r.name),x<r.x0+half and 0.5+(x-r.x0)/r.band or 1 end
            if x>=r.x0-half then return placed_row(map,Regions.MAPS[map].name),0.5+(r.x0-x)/r.band end
        end
    end
    return placed_row(map,Regions.MAPS[map].name),1
end

return Regions
