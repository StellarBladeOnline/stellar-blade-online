-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Announcements and notices (online/notices/): notices_tick, online/notices/notices.lua's tick, which
-- main/pass.lua calls each 250 ms (after sbo off it only hides the banner); sbo notices. Late reads, each at call time:
-- online.entry's entry_api (the SBO server's API client; nil while that module is off: no call), online.mmo's
-- realm_announcements (the relay's list; nil while off: that source is not read) and realm (seated on the relay: no
-- announcements call). notices_block: the Online page's Notices block with its Appeal rows (main/input.lua lists it).
-- notices_banner: the banner (online/notices/ui/banner.lua), set by the build step banner, which main/ui.lua builds
-- last; nil until then. Log lines start with [SBO][NT].
return {
uses={'online.entry','online.mmo'},
exports={'notices_tick','notices_block','notices_banner'},
new=function(M)
local Loader=require('main.loader')
local api,relay,realm=Loader.get(M,'online.entry','entry_api'),Loader.get(M,'online.mmo','realm_announcements'),
    Loader.get(M,'online.mmo','realm')
local notices=require('online.notices.notices').new({
    api=api,
    relay=function()
        local f=relay()
        return f and f()
    end,
    seated=function()
        local r=realm()
        return r~=nil and r.state().joined==true
    end,
    status=function() return M.link and M.link.status() end,
    banner=function() return M.notices_banner end,
    sound=function(name) if M.kit then M.kit.sound(name) end end,
    words=M.words,
    clock=os.clock,
    now_ms=function() return os.time()*1000 end,
    log=function(line) M.print('[SBO][NT] '..tostring(line)..'\n') end})
M.notices_tick,M.notices_block=notices.tick,notices.block
return require('online.notices.commands').new({state=notices.state})
end,
build={
banner=function(M,Ui) M.notices_banner=require('online.notices.ui.banner').new({kit=M.kit,theme=Ui.THEME}) end,
},
}
