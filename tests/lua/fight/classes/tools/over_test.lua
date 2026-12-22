-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/over.lua over the real steps of Vital Strike: the shield its hit fills, with the part of the heal
-- that is over full HP from the tenth step of the mastery on, 100 % at most. Without a reading the node's share alone.
-- Triage's stronger heal counts.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Over=require('fight.classes.tools.over')
local Steps=require('fight.classes.progress.steps')
local stronger=0
local function fills(want,bought,...)
    local got=Over.percent(Steps.values('vital_strike',bought),stronger,...)
    assert(math.abs(got-want)<1e-9,table.concat(bought,'.')..': '..got..' not '..want)
end
-- A heal of 40 % of 2,000 HP: 700 of the 800 are over at 1,900
fills(100,{0,10,0,0,0,10},1900,2000,500)
fills(35,{0,10,0,0,0,10},1900,2000,2000)
fills(0,{0,10,0,0,0,9},1900,2000,500)
fills(0,{0,10,0,0,0,10},1000,2000,500)
fills(0,{0,10,0,0,0,10},1200,2000,500)
-- With Triage at 40 % the heal is 1,120 HP: 100 of them are over at 980
stronger=40; fills(20,{0,10,0,0,0,10},980,2000,500); fills(0,{0,10,0,0,0,10},880,2000,500); stronger=0
-- With the node that fills 15 % by itself
fills(50,{0,10,10,0,0,10},1900,2000,2000)
fills(15,{0,10,10,0,0,10},1000,2000,2000)
fills(15,{0,10,10,0,0,9},2000,2000,2000)
fills(100,{0,10,10,0,0,10},2000,2000,900)
-- Blood price heals nothing, so nothing is over
fills(15,{0,10,10,0,0,10,variant=true},2000,2000,500)
-- No HP or no shield read, no shield at all
fills(15,{0,10,10,0,0,10},nil,nil,500)
fills(15,{0,10,10,0,0,10},1900,2000,nil)
fills(15,{0,10,10,0,0,10},1900,2000,0)
print('classes over_test ok')
