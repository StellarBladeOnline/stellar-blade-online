-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/density/wiring.lua through main.lua (fixture.lua): the module is on, its export is set, sbo density is a word,
-- its loop is set up from the game thread's queue after the runtime's two loops. Its tick holds off a coop save.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['fight.density'],'fight.density is off')
assert(M.density~=Loader.STUB)
for _,k in ipairs({'tick','line','set','on'}) do
    assert(type(rawget(M.density,k))=='function','density.'..k..' is not a function')
end
assert(type(M.commands.density)=='function','sbo density is not a word')
local before=#loops
for _,f in ipairs(queued) do f() end
assert(#loops==before+1 and loops[#loops].ms==250 and before>=2,'its 250 ms loop comes after the runtime\'s')
loops[#loops].f()
assert(M.density.line():find('^density=held why=nosave '),M.density.line())
io.stdout:write('fight.density wiring_test ok\n')
