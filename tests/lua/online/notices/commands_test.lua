-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo notices (online/notices/commands.lua): alone and with status it answers the status line of the module's state;
-- another word is refused with the use line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local state={signed=true,live=2,done=1,notices=5,new=3}
local Cmd=require('online.notices.commands').new({state=function() return state end})
local ok,line=Cmd.notices()
assert(ok and line=='notices: 2 live announcements, 1 shown; 5 notices, 3 new; signed in',line)
state={signed=false,live=0,done=0,notices=0,new=0}
ok,line=Cmd.notices('status')
assert(ok and line=='notices: 0 live announcements, 0 shown; 0 notices, 0 new; not signed in',line)
ok,line=Cmd.notices('nope')
assert(not ok and line=='Use: sbo notices [status]',line)
ok,line=Cmd.notices('status','more')
assert(not ok and line=='Use: sbo notices [status]',line)
print('notices_commands_test ok')
