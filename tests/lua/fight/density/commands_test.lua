-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo density: on and off switch the module, status and no word give its line, anything else the use line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Density=require('fight.density.density')
local d=Density.new({})
local c=require('fight.density.commands').new({density=d})
local ok,line=c.density()
assert(ok and line:find('^density=off why=start ') and d.on(),line)
ok,line=c.density('off')
assert(ok and not d.on(),line)
assert(d.tick({})==nil and select(2,c.density('status')):find('^density=off why=word '),'off: no tick work')
ok=c.density('on')
assert(ok and d.on())
ok,line=c.density('maybe')
assert(not ok and line:find('^Use: sbo density'),line)
ok,line=c.density('on','now')
assert(not ok,line)
print('fight.density commands_test ok')
