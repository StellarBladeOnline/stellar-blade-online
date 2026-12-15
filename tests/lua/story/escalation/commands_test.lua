-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo difficulty (story/escalation/commands.lua): why there is no tier with the reads, the tier by its name and its
-- missions, another word refused.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local state,n='nosave',nil
local C=require('story.escalation.commands').new({reads=function() return 'reads' end,
    tier={state=function() return state,n end,missions=function() return {'done','fresh','open'} end}})
for _,sub in ipairs({false,'status'}) do
    local ok,line=C.difficulty(sub or nil)
    assert(ok and line=='difficulty: no tier: no coop save is loaded (reads)',line)
end
state='broken'; assert(select(2,C.difficulty())=='difficulty: no tier: the file of this save cannot be read (reads)')
state,n='open',2; assert(select(2,C.difficulty())=='difficulty: Dusk, tier 2 of 6, missions 1 done, 2 fresh, 3 open (reads)')
n=6; assert(select(2,C.difficulty()):find('^difficulty: Extinction, tier 6 of 6,'))
assert(C.escalation==nil,'sbo escalation is gone')
for _,bad in ipairs({{'open'},{'nope'},{'status','x'}}) do
    local ok,line=C.difficulty(bad[1],bad[2]); assert(not ok and line=='Use: sbo difficulty [status]',line)
end
print('escalation_commands_test ok')
