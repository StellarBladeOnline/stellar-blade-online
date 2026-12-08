-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo presence (online/presence/commands.lua): alone and with status it answers the status line; another word is
-- refused with the use line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Cmd=require('online.presence.commands').new({})
local ok,line=Cmd.presence()
assert(ok and line=='online.presence: nothing built yet',line)
ok,line=Cmd.presence('status')
assert(ok and line=='online.presence: nothing built yet',line)
ok,line=Cmd.presence('nope')
assert(not ok and line=='Use: sbo presence [status]',line)
print('presence_test ok')
