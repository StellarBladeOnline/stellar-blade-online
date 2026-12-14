-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/gap.lua: the rows and the notice for every boss tier against every escalation tier.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Gap=require('world.raids.zones.gap')
for boss=1,6 do
    assert(Gap.of(boss,nil)==nil)
    for own=0,6 do
        local rows,word=Gap.of(boss,own)
        local gap=boss-own
        assert(rows==(gap>=2 and Gap.FAR or gap==1 and Gap.ONE or nil),boss..' '..own)
        assert(word==(gap>=2 and 'gap2' or gap==1 and 'gap1' or nil),boss..' '..own)
    end
end
local seen={}
for _,rows in ipairs({Gap.ONE,Gap.FAR}) do
    assert(#rows==3)
    for _,id in ipairs(rows) do assert(id>=9103001 and id<=9103006 and not seen[id]) seen[id]=true end
end
print('gap_test ok')
