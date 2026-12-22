-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Announcements and notices (online/notices/): notices_tick, online/notices/notices.lua's tick, which
-- main/pass.lua calls each 250 ms (after sbo off it only hides the banner); sbo notices. Late reads, each at call time:
-- online.entry's entry_api (the SBO server's API client; nil while that module is off: no call) and entry_card (the
-- card of the last call of the Online flow refused for a ban; nil while off or before the flow is built: none),
-- online.mmo's realm_announcements (the relay's list; nil while off: that source is not read) and realm (seated on the
-- relay: no announcements call). main's at_title: a realm card the hold did not show waits for the title. notices_block: the
-- Online page's Notices block with its Appeal rows (main/input.lua lists it).
-- notices_banner: the banner (online/notices/ui/banner.lua), set by the build step banner, which main/ui.lua builds
-- after every group of ours but the card. sanction_card: the sanction card's input (is_open, nav), which main/keys.lua
-- and main/input.lua give every key, pad button and click first while it shows; its view (online/notices/ui/card.lua)
-- is made by the build step card, which main/ui.lua builds last. Log lines start with [SBO][NT].
return {
uses={'online.entry','online.mmo'},
exports={'notices_tick','notices_block','notices_banner','sanction_card'},
new=function(M)
local Loader=require('main.loader')
local view=nil -- The card's view, once the build step card made it.
M.sanction_card={is_open=function() return view~=nil and view.is_open() end,
    nav=function(what) if view then view.nav(what) end end,
    made=function(v) view=v end}
local api,relay,realm=Loader.get(M,'online.entry','entry_api'),Loader.get(M,'online.mmo','realm_announcements'),
    Loader.get(M,'online.mmo','realm')
local flow_card=Loader.get(M,'online.entry','entry_card')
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
    title=function() return M.at_title==true end,
    banner=function() return M.notices_banner end,
    card=function() return view end,
    flow_card=function()
        local f=flow_card()
        return type(f)=='function' and f() or nil
    end,
    sound=function(name) if M.kit then M.kit.sound(name) end end,
    tell=function(build) M.tell(build) end, -- Her chat mute's line in the chat's feed (main/base.lua).
    words=M.words,
    clock=os.clock,
    now_ms=function() return os.time()*1000 end,
    log=function(line) M.print('[SBO][NT] '..tostring(line)..'\n') end})
M.notices_tick,M.notices_block=notices.tick,notices.block
return require('online.notices.commands').new({state=notices.state})
end,
build={
banner=function(M,Ui) M.notices_banner=require('online.notices.ui.banner').new({kit=M.kit,theme=Ui.THEME}) end,
card=function(M,Ui)
    local View,E=require('online.notices.ui.card'),require('online.notices.engine')
    M.sanction_card.made(View.new({kit=M.kit,theme=Ui.THEME,words=M.words,
        request=function(line)
            if not M.link then return false,'no native part' end
            return M.link.request(line)
        end,
        dim=function() return E.dim(View.LIFETIME,View.FADE,View.DIM) end,quiet=E.quiet,
        log=function(line) M.print('[SBO][NT] '..tostring(line)..'\n') end}))
end,
},
}
