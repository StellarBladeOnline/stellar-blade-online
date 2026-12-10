-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/bodies.lua: the 22 raid zone bosses. Each: key, home (the raid tier it fits best, 1-6; Scarlet
-- none: the same small weight at every tier, draw.lua's FLAT), rows (its CharacterTable rows {name, ID}: two for a pair
-- fight) and names (its title at raid tier 1-6). The rows are Survival Protocol's (online/modes/sp/rows/list.lua's
-- CharacterTable batch), so SP's tuning of each boss carries over, except three of the game's own rows: the Royal
-- Guard (WLA_M_RoyalGuardFemale_01, SP's Royal Guard Pair) and Mann's Boss Challenge row (CHAL_XION_M_Mann_01). Their
-- IDs are those of the game's CharacterTable of build 26123051 (exported for SP's data build).
-- The first row is the one spawned (zones/flow.lua), so it must have ActorType 4 (CharacterTable +0x41c): SB's HUD
-- binds its boss bar (FUN_141e4ea60, from FUN_141e4cb30) only to the actor FUN_141a76b90 picks, the first in its list
-- whose row has ActorType 4. RL_B_DblGrubDash_001 sets 3 (native/src/online/modes/sp/sp_rows.h), so the Corrupter
-- Pair spawns RL_B_DblGrubShooter_001 (4, from RL_M_GorillaB_001).
-- The names of the 14 SP bosses are SP's BOSS_NAMES (online/modes/sp/legacy/main.lua) at tiers 1-6; the other 8 sets
-- were approved by Schizo on 2026-12-09. Proper names: they are not translated.
local B={}
B.LIST={
    {key='brute',home=1,rows={{'RL_B_HedgeBoarBrute_001',985040106}},
        names={'Relentless Savage Brute','Thunderfist Brute','Bloodrage Brute','Voidmaw Brute','Godking Brute',
            'Worldbreaker Brute'}},
    {key='abaddon',home=1,rows={{'RL_B_Opener_001',985040104}},
        names={'Plague-Winged Abaddon','Stormcaller Abaddon','Crimson Herald Abaddon','Abyss Lord Abaddon',
            'Sun-Eater Abaddon','Endbringer Abaddon'}},
    {key='corrupter',home=1,rows={{'RL_B_GrubShooter_001',985040105}},
        names={'Venomspine Corrupter','Frostbite Corrupter','Bloodletter Corrupter','Hollow-Eyed Corrupter',
            'Supreme Corrupter','Omega Corrupter'}},
    {key='gigas',home=1,rows={{'RL_M_GorillaB_001',985040102}},
        names={'Wild-Hearted Gigas','Thunderclap Gigas','Warbringer Gigas','Void Titan Gigas','Colossus King Gigas',
            'Titanfall Gigas'}},
    {key='stalker',home=1,rows={{'RL_B_Sawshark_001',985040108}},
        names={'Viper-Fang Stalker','Shiver-Blade Stalker','Red Reaper Stalker','Shadowstep Stalker',
            'Golden Phantom Stalker','Phantom Revenant Stalker'}},
    {key='gigas_wl',home=2,rows={{'RL_B_GorillaBroken_001',985040107}},
        names={'Wildland Gigas','Sandstorm Gigas','Bloodhorn Gigas','Void-Scar Gigas','Wasteland King Gigas',
            'Skullbreaker Gigas'}},
    {key='stalker_wl',home=2,rows={{'RL_B_SawsharkWL_001',985040111}},
        names={'Sand-Viper Stalker','Dune-Storm Stalker','Red Dune Stalker','Mirage Stalker','Golden Dune Stalker',
            'Sandstorm Revenant Stalker'}},
    {key='abaddon_wl',home=2,rows={{'RL_B_OpenerWL_001',985040112}},
        names={'Ash-Winged Abaddon','Dust Devil Abaddon','Blood Sun Abaddon','Void Desert Abaddon','Sun-King Abaddon',
            'Last Dawn Abaddon'}},
    {key='juggernaut',home=2,rows={{'RL_B_SkullJuggernaut_001',985040109}},
        names={'Overgrown Juggernaut','Glacier Juggernaut','Molten Juggernaut','Doom Juggernaut','Emperor Juggernaut',
            'Unstoppable Juggernaut'}},
    {key='corrupter_pack',home=2,rows={{'RL_B_DblGrubShooter_001',985040114},{'RL_B_DblGrubDash_001',985040113}},
        names={'Feral Corrupter Swarm','Stormlink Corrupter Pair','Blood-Twin Corrupters','Nightmare Corrupter Twins',
            'Gilded Corrupter Twins','Revenant Corrupter Legion'}},
    {key='karakuri',home=3,rows={{'RL_B_Marionette_001',985040116}},
        names={'Spring-Coiled Karakuri','Tempest Karakuri','Bloodgear Karakuri','Void Puppet Karakuri','Shogun Karakuri',
            'Deus Ex Karakuri'}},
    {key='democrawler',home=3,rows={{'RL_B_Crawler_001',985040115}},
        names={'Acid-Leg Democrawler','Arc-Charged Democrawler','Siege-Red Democrawler','Abyssal Democrawler',
            'Overlord Democrawler','Doomsday Democrawler'}},
    {key='royal_guards',home=3,rows={{'WLA_M_RoyalGuardFemale_01',45050001},{'WLA_M_RoyalGuardFemale_01',45050001}},
        names={'Thornsworn Royal Guards','Stormward Royal Guards','Bloodoath Royal Guards','Voidsworn Royal Guards',
            'Gilded Royal Guards','Last Oath Royal Guards'}},
    {key='tachy',home=4,rows={{'RL_B_Tachy_001',985040110}},
        names={'Emerald Fury Tachy','Azure Edge Tachy','Crimson Blade Tachy','Void Dancer Tachy','Blade Queen Tachy',
            'Last Blade Tachy'}},
    {key='behemoth',home=4,rows={{'RL_M_Behemoth_001',985040103}},
        names={'Ravager Behemoth','Avalanche Behemoth','Hellfire Behemoth','Void-Born Behemoth',
            'Wasteland Godking Behemoth','Extinction Behemoth'}},
    {key='belial',home=4,rows={{'RL_B_WeaponMaster_001',985040117}},
        names={'Thornblade Belial','Stormsteel Belial','Bloodsword Belial','Void Blade Belial','Gilded Duelist Belial',
            'Greatsword Sovereign Belial'}},
    {key='raven',home=5,rows={{'RL_B_Raven_001',985040119}},
        names={'Venomwing Raven','Stormwing Raven','Bloodfeather Raven','Abyss-Wing Raven','Gilded Valkyrie Raven',
            'Eclipse Wing Raven'}},
    {key='elder',home=5,rows={{'RL_B_Elder_001',985040121}},
        names={'Overgrown Elder Naytiba','Frozen Elder Naytiba','Blood Elder Naytiba','Nightmare Elder Naytiba',
            'God-Mind Elder Naytiba','Primordial Elder Naytiba'}},
    {key='unidentified',home=5,rows={{'RL_B_RavenBeast_001',985040118}},
        names={'Thorn-Sickle Naytiba','Storm-Sickle Naytiba','Blood Reaper Naytiba','Void Sickle Naytiba',
            'Golden Orb Naytiba','Unknown Apex Naytiba'}},
    {key='providence',home=6,rows={{'RL_B_ExoSuit_001',985040120}},
        names={'Overgrown Providence','Storm-Array Providence','Crimson Protocol Providence','Void Engine Providence',
            'Gilded Ark Providence','Judgement Providence'}},
    {key='mann',home=6,rows={{'CHAL_XION_M_Mann_01',205901000}},
        names={'Venom-Edge Mann','Thunder-Hammer Mann','Bloodsworn Mann','Shadow Guard Mann','Golden Bodyguard Mann',
            'Last Guard Mann'}},
    {key='scarlet',home=nil,rows={{'RL_B_Scarlet_001',985040122}},
        names={'Thorned Scarlet','Storm-Veiled Scarlet','True Scarlet','Eclipse Scarlet','Gold-Crowned Scarlet',
            'Blood Moon Empress Scarlet'}},
}
B.BY={}
for _,b in ipairs(B.LIST) do B.BY[b.key]=b end

-- The body of that key, or nil.
function B.of(key) return B.BY[key] end
-- Its title at raid tier t (1-6), or nil.
function B.name(key,t)
    local b=B.BY[key]
    return b and b.names[t]
end
return B
