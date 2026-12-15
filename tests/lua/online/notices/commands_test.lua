-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo notices (online/notices/commands.lua): alone and with status it answers the status line; another word is refused
-- with the use line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Cmd=require('online.notices.commands').new({})
local ok,line=Cmd.notices()
assert(ok and line=='online.notices: nothing built yet',line)
ok,line=Cmd.notices('status')
assert(ok and line=='online.notices: nothing built yet',line)
ok,line=Cmd.notices('nope')
assert(not ok and line=='Use: sbo notices [status]',line)
print('notices_commands_test ok')
