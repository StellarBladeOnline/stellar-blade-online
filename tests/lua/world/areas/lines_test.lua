-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/areas/lines.lua: Lily's radio line once a player is in a closed area, once per approach: again only after the
-- player left that area. Open areas, unknown maps and a save off Online say nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Lines=require('world.areas.lines')
local WORLDS=require('core.worlds')
local map,online,closed=nil,true,{WasteLandA=true,WasteLandB=true}
local said={}
local lines=Lines.new({map=function() return map end,online=function() return online end,
    open=function(id) if closed[id] then return false end return id=='Xion' or nil end,
    say=function(key) said[#said+1]=key end})
local function at(m) map=m; lines.tick() end
local function same(want) assert(table.concat(said,',')==want,table.concat(said,',')) end
-- In the Wasteland while it is closed: one line, not one a tick.
at(WORLDS.WasteLandA); at(WORLDS.WasteLandA); at(WORLDS.WasteLandA)
same('wasteland')
-- A loading screen (no map) is not leaving: still one line.
at(nil); at(WORLDS.WasteLandA)
same('wasteland')
-- Left for Xion (open) and back: the line again.
at(WORLDS.Xion); at(WORLDS.WasteLandA)
same('wasteland,wasteland')
-- Straight into the Great Desert: its own line.
at(WORLDS.WasteLandB)
same('wasteland,wasteland,desert')
-- Another closed mission area gets the general line.
closed.Nest=true
at(WORLDS.Nest)
same('wasteland,wasteland,desert,other')
-- An open Wasteland says nothing.
closed.WasteLandA=nil
at(WORLDS.WasteLandA); at('/game/unknown/map')
same('wasteland,wasteland,desert,other')
-- Off the Online save: nothing, and coming back on Online after leaving says it again.
closed.WasteLandA=true; online=false
at(WORLDS.WasteLandA)
same('wasteland,wasteland,desert,other')
online=true
at(WORLDS.WasteLandA)
same('wasteland,wasteland,desert,other,wasteland')
print('world_areas_lines_test ok')
