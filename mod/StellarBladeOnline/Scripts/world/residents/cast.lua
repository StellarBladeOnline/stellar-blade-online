-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/residents/cast.lua: who and what stands in SBO Xion for its places (Schizo, 22 December 2026): Kaya behind
-- the counter of her shop (the Beta Seeds shop, online/modes/sp/xion/spots.lua), Kasim in front of his hair salon,
-- Nova by the raid post near the Tetrapod (world/raids/spots.lua's KIOSK). SBO Xion holds none of SB's own people.
-- key: its name in the log. mesh: an object path, static for a StaticMesh. at: its foot in world cm. yaw: degrees.
-- idle: its looped clip. hello: the clip when EVE comes close. talk: the clips while its talk is open. online: on the
-- Online save only, as Adam. light: an own point light, at in world cm, cd candelas, reach cm.
-- parts: more meshes and lights on the same actor (post.lua). solid: EVE cannot walk through it.
local Post=require('world.residents.post')
local Cast={}
Cast.MAP='/game/sbo_world/xion_p' -- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Cast.FOOT=97 -- cm from the capsule centre to the feet: the Z of EVE's Mesh and of SB's SBSpawnPoint actors.
local function named(path) return path..'.'..path:match('[^/]+$') end
local function npc(folder,clips)
    return named('/Game/Art/Character/NPC/'..folder..'/'..folder),function(name)
        return named('/Game/Art/Character/NPC/'..folder..'/Animation/'..clips..name)
    end
end
local kaya,kaya_clip=npc('CH_NPC_Kaya','Social/N_Kaya_')
local kasim,kasim_clip=npc('CH_NPC_CitizenFatMan_A','N_Kasim_')
local nova,nova_clip=npc('CH_NPC_ScavengerFemale_A','N_Scavenger_')
-- The places of Kaya and Kasim are SB's own: the SBSpawnPoint actors Xion_10_E_CharS_054 and Xion_10_E_CharS_083, read
-- in the running game (build 26123051) on 22 December 2026 with their yaw, less FOOT. The raid post, Nova's place and
-- the lights were set in game that day. Nova is SB's masked scavenger. shortcut: Schizo has not decided her look yet;
-- another one changes the line of npc() above and her clips.
Cast.LIST={
    {key='kaya',mesh=kaya,at={X=-8178.9,Y=-2105.1,Z=-85.7},yaw=90,idle=kaya_clip('Idle'),hello=kaya_clip('Wavehand'),
        light={at={X=-8130,Y=-1990,Z=150},cd=25,reach=350,color={R=1,G=0.78,B=0.5,A=1}}},
    {key='kasim',online=true,mesh=kasim,at={X=-4368.2,Y=2802.2,Z=109},yaw=-47.8,idle=kasim_clip('Idle'),
        hello=kasim_clip('Proud')},
    {key='raid desk',static=true,mesh=Post.ROOT.mesh,at=Post.ROOT.at,yaw=Post.ROOT.yaw,solid=true,parts=Post.PARTS},
    {key='raid terminal',static=true,mesh=named('/Game/Art/BG/Actor/Interaction/ControlMachine/002_A_SM'),
        at={X=-12416,Y=19187,Z=-12},yaw=210,solid=true}, -- clear of the Tetrapod's landing leg
    {key='nova',online=true,mesh=nova,at={X=-12475,Y=18965,Z=-10},yaw=204,idle=nova_clip('Idle1'),
        hello=nova_clip('Stand_WaveHand'),talk={nova_clip('Stand_Give'),nova_clip('Stand_Affirm')}},
}
-- The clips core/keep.lua holds: a gesture's clip is in no component until it plays.
function Cast.clips()
    local out={}
    for _,r in ipairs(Cast.LIST) do
        if r.hello then out[#out+1]=r.hello end
        for _,p in ipairs(r.talk or {}) do out[#out+1]=p end
    end
    return out
end
function Cast.of(key) for _,r in ipairs(Cast.LIST) do if r.key==key then return r end end end
return Cast
