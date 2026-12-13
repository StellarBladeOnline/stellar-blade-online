-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The pace main/boot.lua sets for the Lua GC: one collection takes its share of at least a twentieth of the heap in new
-- allocations, so no single 250 ms pass pays for a whole one. Counted in GC steps, not in time. Run from the
-- repository root.
dofile('tests/lua/main/fixture.lua')
-- The GC as UE4SS starts it, Lua's own defaults (lua.exe starts in generational mode).
collectgarbage('incremental',200,100)
load_main(true)
local live={}
for i=1,60000 do live[i%200+1]=live[i%200+1] or {}; table.insert(live[i%200+1],{id=i,name='row'..i,pos={i,i+1}}) end
collectgarbage('collect')
collectgarbage('stop') -- Only the steps below collect.
for i=1,60000 do local _={id=i,name='dead'..i,pos={i,i+1}} end
local heap,steps=collectgarbage('count'),0
repeat steps=steps+1 until collectgarbage('step',0)
collectgarbage('restart')
-- A step pays for 8 KB of allocations (Lua 5.4's LUAI_GCSTEPSIZE, 2^13 bytes).
local bought=steps*8
assert(#live==200 and bought>=heap/20,('a collection of a %.0f KB heap ends within %d KB of allocations')
    :format(heap,bought))
io.stdout:write('gc_pace_test ok\n')
