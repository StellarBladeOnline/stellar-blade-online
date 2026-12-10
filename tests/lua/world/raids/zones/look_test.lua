-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/look.lua: a mark per boss character only while up with a tier; none otherwise; nil with no raid
-- line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local look=require('world.raids.zones.look')

local up='mod=x\nraid=up why=spawned tier=2 guid=7762 hp=414960 killer=0 by=0 world=5 ch=1f2a3b4c0,0 latch=ok\n'
local l=look(up)
assert(#l==1 and l[1].tier==2 and l[1].addr==0x1f2a3b4c0,'up with ch: one mark')
assert(#look(up:gsub('ch=1f2a3b4c0,0','ch=0,0'))==0,'ch=0,0: none')
local pair=look(up:gsub('ch=1f2a3b4c0,0','ch=1f2a3b4c0,2b0'))
assert(#pair==2 and pair[1].addr==0x1f2a3b4c0 and pair[2].addr==0x2b0 and pair[2].tier==2,'a pair: two marks')
assert(#look(up:gsub(' ch=1f2a3b4c0,0',''))==0,'no ch: none')
assert(#look(up:gsub('raid=up','raid=gone'))==0,'gone: none')
assert(#look(up:gsub('tier=2','tier=0'))==0,'tier 0: none')
assert(#look(up:gsub('tier=2','tier=7'))==0,'tier 7: none')
assert(look('mod=x\n')==nil and look(nil)==nil,'no raid line: nil')
print('look_test ok')
