-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' data (world/maps/outlands/outlands.lua): the test pak, its level, the three table rows, the staff's test
-- points, the arrival hold, the recovery's numbers and the SB classes switched off in Online. Level facts are read
-- from the paks of build 26123051. Units: cm and degrees, in the Wasteland's frame (the Great Desert sits at
-- +541800, -12600, 0 in it, past Exile's Road's 3 km).
local D={}
D.PAK='zSBO_Outlands' -- The container: zSBO_Outlands.utoc, .ucas and .pak, built outside the repository.
D.UMAP='/Game/SBO_World/Outlands_P' -- Its one package: the world map's persistent level, World object Outlands_P.
-- One pak per region: each region pak and the level of it the gate asks for. Outlands_P lists the levels of every
-- region pak, so the gate stays shut while one of them is missing.
D.REGION_PAKS={
    {'zSBO_Outlands_Desert','/Game/SBO_World/Outlands/Desert_P'}, -- The Great Desert's levels.
    {'zSBO_Outlands_ExilesRoad','/Game/SBO_World/Outlands/Land/ExilesRoad_x0_y0'}, -- Exile's Road's 48 ground tiles.
}
D.MAP='/game/sbo_world/outlands_p' -- The same as core/unreal.lua's map_of gives it.
D.WORLD,D.WORLD_ID='SBO_Outlands',7133
-- The two zones: the Wasteland part with Exile's Road (X under 441000) and the Great Desert part, both of type 5
-- (native/src/world/maps/outlands/outlands_rows.h). A point names the one it warps into.
D.WL,D.WL_ID='Zone_SBO_Outlands_WL',1000133
D.GD,D.GD_ID='Zone_SBO_Outlands_GD',1000134
D.ZONES={[D.WL]=true,[D.GD]=true}
-- The rows as core/enemy.lua reads them back (rows_test.lua checks them against outlands_rows.h): the world row with
-- the level's UMapPath, then each zone row naming it with ZoneType 5, NpcTransitType 0 (ESBZoneObjectTransitType
-- None), no EnterEvents and no ActiveEvents. Every value differs from the donors' (Zone_Public 1, TargetEnemy 1, SB's
-- events), so their read-back proves the patches.
local function zone(name,id)
    return {'ZoneTable',name,id,{{'WorldAlias','n',D.WORLD,true},{'ZoneType','e',5,true},
        {'NpcTransitType','e',0,true},{'EnterEvents','N','',true},{'ActiveEvents','N','',true}}}
end
D.ROWS={
    {'WorldTable',D.WORLD,D.WORLD_ID,{{'UMapPath','s',D.UMAP..'.Outlands_P',true}}},
    zone(D.WL,D.WL_ID),
    zone(D.GD,D.GD_ID),
}
-- The staff's test points of the first build (sbo outlands <name>), in the order the usage line gives them. Each
-- holds its zone, its place, its yaw and where its numbers come from.
-- SB's own spawn points (the root of their CapsuleComponent CollisionCapsule, a capsule's centre): camp is
-- SBSpawnPoint_WLA40_Camp_01 of E03_LD_Respawn (Central Scrap Plains). passage, oasis and labgate are E05_LD_Respawn's
-- spawn points WLB10_Camp_01 (Exile's Passage), WLB10_Camp_02 (Oasis) and WLB10_Camp_02_SV (the save point Abyss
-- Levoire Entrance, the one SB's TeleportPoint_AYLEntrance shares: 56 m east of the lab gate BP_Env_ATL_Gate_C at
-- Desert (649, 117, -230), facing it), each moved by the Desert's offset.
-- Landscape ground (the 8 m height grid of the Wasteland and Desert landscape tiles of the paks, World Composition
-- positions applied), 2 m above it: rim, the notch of the north rim at (650, 0) m, ground 3302; x7, the x7 strip at
-- (1000, -80) m, ground 1763 since the second pak filled its holes (it was -3170 on SB's hidden ground).
-- Exile's Road's generated tiles of the second pak (48 tiles, X 1386..4410 m), 2 m above their ground: plana at
-- (1890, -300) m on the road, ground 4662; planb at (1890, 1000) m east of it, ground 4988; outer at (2450, -400) m
-- by the road, ground 2922. All three stand in the Wasteland's zone, as the road does. The arrival hold puts EVE on
-- the ground found there (Arrival, D.HOLD). xion: SBO Xion's city point, outlands' copy of
-- world/maps/sboxion/data.lua's D.ARRIVALS.city (SBSpawnPoint_Xion_Camp_10_02), the staff's way back into
-- Zone_SBO_Xion.
-- Phase 1 of the Online continent (one rewritten tile in Road_A_y4, X 1386..1890 m, Y -1008..-504 m, beside the
-- control copy Road_B_y2, X 1890..2394 m, Y 0..504 m; both stream within 1.5 km): proof, the start of its test, on
-- Exile's Road's generated ground at (3450, -1250) m, ground -1182 (the proof tile's place is Exile's Road's ground
-- since the second pak, in the Wasteland's zone), 1579 m from Road_A_y4 and 1636 m from Road_B_y2, facing south;
-- north, the float test at (8298, -379) m in the Desert's north (X past 5.24 km, where a float steps by 0.0625 cm),
-- ground -4770, on its flattest 30 m (slopes under 4 degrees), facing south into the Desert, away from the north edge
-- 144 m behind: the place of the first build's (6282, -379), moved with the Desert. Both 2 m above the landscape
-- ground of the paks' tiles.
D.POINTS={
    camp={zone=D.WL,X=13150.161,Y=12276.364,Z=103.43188,Yaw=-10.0004},
    rim={zone=D.WL,X=65000,Y=0,Z=3502,Yaw=0},
    x7={zone=D.WL,X=100000,Y=-8000,Z=1963,Yaw=0},
    plana={zone=D.WL,X=189000,Y=-30000,Z=4862,Yaw=0},
    planb={zone=D.WL,X=189000,Y=100000,Z=5188,Yaw=0},
    outer={zone=D.WL,X=245000,Y=-40000,Z=3122,Yaw=0},
    passage={zone=D.GD,X=521803.69,Y=-52039.957,Z=-18209.725,Yaw=-30.937521},
    oasis={zone=D.GD,X=588013.36,Y=-10687.783,Z=-20355.562,Yaw=-16.840046},
    labgate={zone=D.GD,X=612365.04,Y=-680.293,Z=-22556.793,Yaw=-179.3603},
    proof={zone=D.WL,X=345000,Y=-125000,Z=-982,Yaw=180},
    north={zone=D.GD,X=829800,Y=-37900,Z=-4570,Yaw=180},
    xion={zone='Zone_SBO_Xion',map='/game/sbo_world/xion_p',X=-8303.969,Y=7201.06,Z=225.0,Yaw=-233.43753},
}
D.ORDER={'camp','rim','x7','plana','planb','outer','passage','oasis','labgate','proof','north','xion'}
-- The arrival hold (world/maps/outlands/arrival.lua): after each warp or put her move input is held and she is held in
-- the air. It ends HOLD s after the arrival, or once MIN s passed and, on SETTLED passes in a row, no streaming level
-- of the world reads IsStreamingStatePending. EVE then stands on the ground or is put on it: the first hit of a line
-- traced straight down from ABOVE cm over the point to the floor, plus her capsule's half height and LIFT. With no hit
-- she stays held in the air; after CAP s one line names the way back.
D.HOLD,D.MIN,D.SETTLED,D.ABOVE,D.CAP=8,1,2,10000,30
-- Falls and deaths (world/maps/outlands/recover.lua). FLOOR: EVE under this Z has fallen out of the world map. The
-- lowest landscape ground of the two parts lies at -207 m (Wasteland) and -256 m (Great Desert); the first build has
-- no fall volume of its own.
D.FLOOR=-26000
-- sbo outlands water: SB's water height at EVE's place. NO_WATER, cm: what USBBlueprintLibrary::GetWorldWaterHeight
-- returns with no water there (exec 0x14266b3d0 on build 26123051: -1048576 when SB's water sector object is null).
D.NO_WATER=-1048576
-- The rest, as world/maps/sboxion/data.lua holds them (its copy's numbers): LIFT, cm over a capsule centre a put-back
-- places EVE; STREAK, JUMP: a ground point is the oldest of STREAK walking passes, two passes JUMP cm apart start the
-- streak again; CHECK, TRY, AFTER, SCREEN, FRIEND: s of the check, the respawn's tries, its result, the death
-- screen's wait and a friend's revive; BLACK_IN, BLACK, BLACK_OUT, LEAD: SB's black over a put-back and the passes
-- before the move.
D.LIFT=10
D.STREAK,D.JUMP=4,1500
D.CHECK,D.TRY,D.AFTER,D.SCREEN=3,10,2,5
D.FRIEND=10
D.BLACK_IN,D.BLACK,D.BLACK_OUT,D.LEAD=0.3,1,0.5,2
-- The switch-off (world/maps/outlands/switchoff.lua): SB's actors of these classes are hidden, with no collision and
-- no tick, while EVE stands in Outlands on the Online save. SB's logic in the kept tiles would otherwise run under
-- SBO's world row: warps to SB's maps, shops, loot written to the Online shell, battle areas and quest markers. Each
-- class is found by its path once its level is in (StaticFindObject finds no class before). The names and packages
-- are SB's, read in the level dumps of E03's level-design tiles, the scan of E05's levels (build 26123051) and, for
-- the five Desert battle areas, the paks' file list.
local ZONE_ENV,AREA='/Game/GameDesign/Level/ZoneEnv/','/Game/GameDesign/Level/AreaControlVolume/'
local function bp(folder,name) return folder..name..'.'..name..'_C' end
D.SWITCH_OFF={
    -- SB's zone and world-transition triggers and the spawn points left in the kept tiles.
    {kind='trigger',path='/Script/SB.SBZoneTriggerActor'},
    {kind='spawn point',path='/Script/SB.SBSpawnPoint'},
    -- Vending machines (each an env row of ZoneEnvSpawnTable) and their reward collision.
    {kind='vending machine',path=bp(ZONE_ENV,'Env_VendingMachine')},
    {kind='vending machine',path=bp(ZONE_ENV,'Env_VendingMachine_Simple')},
    {kind='vending machine',path=bp(ZONE_ENV,'Env_VendingMachine_Fake02')},
    {kind='vending machine',path=bp(ZONE_ENV,'Env_VendingMachine_NewsPaper')},
    {kind='vending machine',
        path=bp('/Game/GameDesign/Level/ZoneEventActor/','BP_EventActor_VendingMachineRewardCollision')},
    -- Supply boxes.
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox01')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox01_2')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox02')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox02_2')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox03')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox04')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox05')},
    {kind='supply box',path=bp(ZONE_ENV,'BP_Env_SupplyBox06')},
    -- Teleport machines and Tetrapods.
    {kind='teleport machine',path=bp(ZONE_ENV,'Env_Camp_TeleportMachine')},
    {kind='teleport machine',path=bp(ZONE_ENV,'Env_Camp_TeleportMachine_Standalone')},
    {kind='teleport machine',path=bp(ZONE_ENV,'Env_Camp_TeleportMachine_Tetrapod')},
    {kind='tetrapod',path=bp('/Game/GameDesign/Level/BluePrintActor/WasteLandA/','BP_Env_WLA10_Tetrapod')},
    {kind='tetrapod',path=bp('/Game/Art/Character/ETC/TETRAPOD/Blueprints/','BP_Env_TetraPod_StaticMesh')},
    -- Skill machines and storage.
    {kind='skill machine',path=bp(ZONE_ENV,'Env_Camp_SkillMachine')},
    {kind='storage',path=bp(ZONE_ENV,'Env_Camp_Storage')},
    -- Lootable corpses, can boxes and angel remains.
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_CitizenFemale')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_CitizenMale')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_CitizenMale_C')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_ScavengerFemale')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_ScavengerMale')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_Soldier01')},
    {kind='corpse',path=bp(ZONE_ENV,'BP_Env_Corpse_XionGuard')},
    {kind='can box',path=bp(ZONE_ENV,'BP_Env_CanBox')},
    {kind='angel remains',path=bp(ZONE_ENV,'BP_Env_AngelRemains')},
    {kind='angel remains',path=bp('/Game/GameDesign/Level/BluePrintActor/WasteLandB/','BP_WLB20_AngelRemains')},
    -- Battle areas.
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_Wave_BattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_Brute_BattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_Gigas_BattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_GrubShooter_BattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_RavenBattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandA/','BP_WLA_RoyalGuardBattle')},
    {kind='battle area',path=bp(AREA..'WasteLandB/','BP_WLB10_BetaNativeBattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandB/','BP_WLB30_BetaNativeBattleArea')},
    {kind='battle area',path=bp(AREA..'WasteLandB/','BP_WLB30_BetaNativeBattleArea3')},
    {kind='battle area',path=bp(AREA..'WasteLandB/','BP_WLB50_SQ38Wavve_BattleArea')},
    {kind='battle area',path=bp(AREA..'DrownedEidosDistrict/','BP_DED01_GrubDashBattleArea')},
    {kind='battle area',path=bp(AREA..'DrownedEidosDistrict/','BP_DED02_GrubShooterBattleArea')},
    -- Quest markers and level sequences.
    {kind='quest marker',path=bp(ZONE_ENV,'Env_QuestMarker')},
    {kind='level sequence',path='/Script/LevelSequence.LevelSequenceActor'},
    -- IED cars.
    {kind='IED car',path=bp('/Game/GameDesign/Level/ZoneEventActor/','BP_CarSedan_01_IED_Type1')},
    {kind='IED car',path=bp(ZONE_ENV,'BP_Car_IED_Env01')},
}
-- How often the switch-off looks again, s of real time: World Composition streams tiles in as EVE moves.
D.SWEEP=2
return D
