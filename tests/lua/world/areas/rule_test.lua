-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/areas/rule.lua and sbo areas: in Online the Wasteland opens after mission 3 at any tier, the Great Desert after
-- mission 7, both Xions always; an unknown mission state opens nothing past them; off the Online save all is open.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Rule=require('world.areas.rule')
local function done(set) return function(i) return set[i]==true end end
local function same(a,b) assert(table.concat(a,',')==table.concat(b,','),table.concat(a,',')) end
-- Nothing done: both closed, the Xions open.
assert(Rule.open('WasteLandA',true,done({}))==false and Rule.open('WasteLandB',true,done({}))==false)
assert(Rule.open('SBOXion',true,done({}))==true and Rule.open('Xion',true,done({}))==true)
same(Rule.list(true,done({})),{'SBOXion','Xion'})
-- Mission 3 done (at tier 2: ever_done says true at any tier): the Wasteland only.
same(Rule.list(true,done({[3]=true})),{'SBOXion','Xion','WasteLandA'})
-- Missions 3 and 7: both. Missions 5 and 6, the first two parts of Matrix 11, open nothing. Mission 7 alone opens the Great Desert alone.
same(Rule.list(true,done({[3]=true,[7]=true})),{'SBOXion','Xion','WasteLandA','WasteLandB'})
same(Rule.list(true,done({[5]=true,[6]=true})),{'SBOXion','Xion'})
same(Rule.list(true,done({[7]=true})),{'SBOXion','Xion','WasteLandB'})
-- Not known (ever_done nil, or no reader): nothing past Xion.
same(Rule.list(true,function() return nil end),{'SBOXion','Xion'})
same(Rule.list(true,nil),{'SBOXion','Xion'})
-- A coop save: the rule does not apply.
same(Rule.list(false,done({})),{'SBOXion','Xion','WasteLandA','WasteLandB'})
assert(Rule.open('WasteLandB',false,nil)==true)
-- An area the rule does not know.
assert(Rule.open('Nest',true,done({}))==nil)
-- sbo areas.
local Cmd=require('world.areas.commands').new({list=function() return Rule.list(true,done({[3]=true})) end,
    online=function() return true end})
local ok,line=Cmd.areas()
assert(ok and line=='Areas open: SBOXion, Xion, WasteLandA (Online save, the rule applies)',line)
ok,line=Cmd.areas('status')
assert(ok and line:find('^Areas open: '),line)
ok,line=Cmd.areas('nope')
assert(not ok and line=='Use: sbo areas [status]',line)
print('world_areas_rule_test ok')
