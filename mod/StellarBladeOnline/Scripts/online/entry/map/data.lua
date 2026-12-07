-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online map's data (online/entry/map/map.lua): the zSBO_Online pak, its level, the three table rows and the
-- arrival the Online shell names. Level facts are read from the pak of 2026-12-07 (route H: SB's NK_MiniGame_02_P
-- renamed, SB's menu studio BP_Studio_GameMenu and its light volume UIStudio_NEW_ENV kept, nothing else). Units: cm
-- and degrees.
local D={}
D.PAK='zSBO_Online' -- The container: zSBO_Online.utoc, .ucas and .pak, built outside the repository.
D.UMAP='/Game/SBO_Online/Online_Studio' -- The persistent level, World object Online_Studio.
D.MAP='/game/sbo_online/online_studio' -- The same as core/unreal.lua's map_of gives it.
D.WORLD,D.WORLD_ID='SBO_Online',7132
D.ZONE,D.ZONE_ID='Zone_SBO_Online',1000132
D.ARRIVAL,D.ARRIVAL_ID='SBO_Online_Arrival',4000000001
-- The pak's one SBSpawnPoint (its sublevel /Game/SBO_Online/Online_Studio_SBO): label and SpawnPointName.
D.POINT='SBO_OnlineStudio'
-- The rows as core/enemy.lua reads them back (tests/lua/online/entry/map/rows_test.lua checks them against
-- native/src/online/entry/map/map_rows.h): the world row with the level's UMapPath, the zone row naming it and the
-- spawn point, then the arrival env row whose ZoneList is the zone. ZoneType 5 and SaveType None (0) are the donors'
-- values, so their read-back proves no patch.
D.ROWS={
    {'WorldTable',D.WORLD,D.WORLD_ID,{{'UMapPath','s',D.UMAP..'.Online_Studio',true}}},
    {'ZoneTable',D.ZONE,D.ZONE_ID,{{'WorldAlias','n',D.WORLD,true},{'ZoneType','e',5,false},
        {'StartPointAlias','s',D.POINT,true}}},
    {'ZoneEnvSpawnTable',D.ARRIVAL,D.ARRIVAL_ID,{{'ZoneList','N',D.ZONE,true},{'EnvActorName','n',D.ARRIVAL,true},
        {'SaveType','e',0,false}}},
}
-- The arrival as online/saves/shell.h's lines take it: map (MapName; SB does not choose the level by it), camp (the
-- env row: the load takes its ZoneList[0] as the zone) and at (the spawn point's place and yaw: the studio root
-- (59100.15, -13961.312, 42.70215) less 900 on X, behind the studio camera).
D.SHELL={map='Online_Studio',camp=D.ARRIVAL,at='58200.15 -13961.312 42.7 0'}
return D
