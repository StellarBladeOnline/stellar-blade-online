-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Quest markers (world/markers/): SBO's targets drawn by SB as its own quests' (markers.lua). It has no
-- tick: online.tour calls M.markers.want(list,hide) at each of its own. Off this module the call answers nil and the
-- caller draws its own. After sbo off the native part takes them out itself.
return {
uses={},
exports={'markers'},
new=function(M)
M.markers=require('world.markers.markers').new({
    ask=function(line) return M.ask(line)() end,
    status=function() return M.link and M.link.status() end,
})
end,
}
