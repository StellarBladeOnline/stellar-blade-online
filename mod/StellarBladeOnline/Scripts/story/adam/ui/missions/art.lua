-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/missions/art.lua: which of SB's pictures the missions screen (view.lua) shows, by object path. Read in
-- the pak listing of build 26123051. Two kinds. FRAME and the boss icons are small and in the keep (core/keep.lua):
-- paths(). A mission's painting and its boss's cut-out are up to 3840 x 2160: they are loaded off the game thread while
-- the screen shows them and are kept by nothing else. EMBLEMS: SBO's own drawings (white on alpha, made for SBO with
-- ElevenLabs), files of Scripts\story\adam\ui\missions\emblems.
-- picture: a painting of SB's art book (16:9), else the area's camp picture (wide: 2:1). boss: the number of the boss in
-- SB's monster album (BossChallengeTable's icon of that boss), only of the missions whose name tells the boss: model.lua
-- shows no other one.
local Art={}
local T='/Game/Art/UI/Texture/'
local function object(p) return T..p..'.'..p:match('[^/]+$') end
local function painting(n) return {path=object('ArtBook/ArtBook_World_'..n)} end
local function camp(p) return {path=object('Teleport/Thumbnail/'..p),wide=true} end
Art.MISSIONS={
    {picture=painting('003'),boss='39'},                                  -- Eidos 7: Abaddon. Silent Street.
    {picture=painting('004'),boss='07'},                                  -- Eidos 7: Corrupter. Hall of Records.
    {picture=camp('DrownedEidosDistrict/T_DED30_Camp_02'),boss='05'},     -- Eidos 7: Gigas. The crater.
    {picture=painting('018')},                                            -- Altess Levoire.
    {picture=painting('026'),boss='13'},                                  -- Matrix 11: Stalker. Collapsed Rail Bridge.
    {picture=painting('031'),boss='15'},                                  -- Matrix 11: Juggernaut. Temporary Armory.
    {picture=painting('030'),boss='21'},                                  -- Matrix 11: Tachy. Rotten Labyrinth.
    {picture=camp('AbyssLab/T_AYL03_Camp_01')},                           -- Abyss Levoire.
    {picture=painting('034')},                                            -- Eidos 9. Atelier.
    {picture=painting('035'),boss='31'},                                  -- Spire 4: Belial. Spire IV.
    {picture=painting('044'),boss='33'},                                  -- Spire 4: Demogorgon. Central Core.
    {picture=painting('013')},                                            -- Wasteland.
    {picture=painting('045')},{picture=painting('045')},{picture=painting('045')}, -- The endings. The Nest.
}
Art.FRAME={slot='Common/Slot/Slot_Nomal',focus='Common/Slot/Slot_Focus',line='Common/Slot/Slot_Line_Hover',
    dots='Common/edge_box_pattern',fade='Album/T_Thumbnail_Bottom_BG',
    done='Quest/Quest_Done',mission='Quest/QuestJournal_Icon_Main',clear='Boss/missionCompleteBadge',
    lock='Item/CommonIcon/lock_small'}
local ORDER={'slot','focus','line','dots','fade','done','mission','clear','lock'}
Art.EMBLEMS={'dawn','dusk','eclipse','abyss','void','extinction','squad'} -- 1 to 6: the tiers'.
function Art.frame(key) return object(Art.FRAME[key]) end
-- Mission i's boss: its icon and its cut-out, nil for a mission whose name tells none.
function Art.icon(i)
    local n=Art.MISSIONS[i] and Art.MISSIONS[i].boss
    return n and object('Album/Native/icon/Icon_NA_'..n) or nil
end
function Art.portrait(i)
    local n=Art.MISSIONS[i] and Art.MISSIONS[i].boss
    return n and object('Album/Native/image/CH_M_NA_'..n) or nil
end
function Art.picture(i) return Art.MISSIONS[i] and Art.MISSIONS[i].picture end
-- What the keep holds: the frames and the boss icons.
function Art.paths()
    local out={}
    for _,key in ipairs(ORDER) do out[#out+1]=Art.frame(key) end
    for i in ipairs(Art.MISSIONS) do out[#out+1]=Art.icon(i) end
    return out
end
return Art
