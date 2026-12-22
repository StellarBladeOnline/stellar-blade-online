-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo tour (online/tour/commands.lua): status, here in SBO Xion only, another word refused with the use line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local at
local Cmd=require('online.tour.commands').new({chain={status=function() return 'tour: x' end},
    lily={status=function() return 'lily: away' end,here=function(p) return 'at '..p.X end},place=function() return at end,
    gesture=function(n) if n=='nod' then return true end return false,'no clip' end})
for _,word in ipairs({false,'status'}) do
    local ok,line=Cmd.tour(word or nil)
    assert(ok and line=='tour: x; lily: away',line)
end
local ok,line=Cmd.tour('here'); assert(not ok and line=='EVE is not in SBO Xion')
at={X=5}; ok,line=Cmd.tour('here'); assert(ok and line=='at 5')
for _,bad in ipairs({{'nope'},{'here','x'},{'gesture'}}) do
    ok,line=Cmd.tour(bad[1],bad[2]); assert(not ok and line=='Use: sbo tour [status|here|gesture <name>]',line)
end
ok,line=Cmd.tour('gesture','nod'); assert(ok and line=='gesture nod')
ok,line=Cmd.tour('gesture','x'); assert(not ok and line=='no clip')
print('tour_test ok')
