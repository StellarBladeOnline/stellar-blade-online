-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The wiring of Survival Protocol (online/modes/sp/): the Link bridge (coop.lua) on mode line word sp.
-- Ghosts, revive and shared enemies stay in online.partner, online.group and fight.enemies.
-- main/pass.lua ticks M.sp every 250 ms. The run env is empty until a run script passes one to tick.
return {
uses={},
exports={'sp'},
new=function(M)
local print=M.print
local log=function(m) print('[StellarCoop][SP] '..tostring(m)..'\n') end
M.sp=require('online.modes.sp.coop').new({
    link=M.link,
    settings=M.settings,
    log=log,
    clock=os.clock,
})
-- ask and status: the spike's coop sp bc (throwaway), the native part's request and status text.
return require('online.modes.sp.commands').new({sp=M.sp,
    ask=function(line) return M.ask(line)() end,
    status=function() return M.link and M.link.status() end,
    coop_slot=function() return M.coop_slot('coop sp bc start') end})
end,
}
