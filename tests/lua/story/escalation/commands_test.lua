-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo escalation (story/escalation/commands.lua): the state with the reads, the missions while it is open, the word open,
-- another word refused.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local state,n,ok_open,why='unfinished',nil,false,'unfinished'
local C=require('story.escalation.commands').new({reads=function() return 'reads' end,
    tier={state=function() return state,n end,missions=function() return {'done','fresh','open'} end,
        open=function() return ok_open,why end}})
for _,sub in ipairs({false,'status'}) do
    local ok,line=C.escalation(sub or nil)
    assert(ok and line=='escalation: closed: the story is not finished on this save (reads)',line)
end
for _,s in ipairs({'nosave','wait','unfinished','ready','broken'}) do
    state=s; assert(select(2,C.escalation()):find('closed: ',1,true),s)
end
state,n='open',2; assert(select(2,C.escalation())=='escalation: open, tier 2 of 6, missions 1 done, 2 fresh, 3 open (reads)')
for _,s in ipairs({'nosave','wait','unfinished','broken','unwritten','open'}) do
    why=s
    local ok,line=C.escalation('open'); assert(not ok and #line>14,s)
end
ok_open=true; assert(select(2,C.escalation('open'))=='escalation: opened at tier 1')
for _,bad in ipairs({{'nope'},{'open','3'},{'status','x'}}) do
    local ok,line=C.escalation(bad[1],bad[2]); assert(not ok and line=='Use: sbo escalation [status|open]',line)
end
print('escalation_commands_test ok')
