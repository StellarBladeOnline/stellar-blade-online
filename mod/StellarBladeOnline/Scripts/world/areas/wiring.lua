-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Areas (world/areas/): the rule of which areas are open (rule.lua) and sbo areas. area_open(world):
-- whether that area is open (nil for one the rule does not know). areas_open(): the open areas' ids. Other modules
-- (world.raids' raid icons) read them late. Off this module both are stubs: nil, which a reader takes as closed.
-- The missions done come from story.escalation's ever_done, read late through M.escalation. It gives nil in Online
-- until the tier ledger is on the Online save (server work, ESC-4), so in Online only SBO Xion and Xion are open for now. Off the
-- Online save the rule does not apply: every area is open.
-- areas_tick(): Lily's radio line once a player is in a closed area (lines.lua); main/pass.lua calls it every 250 ms.
-- The line plays its wave of zSBO_LilyVoice_P (voice.lua); without the pak its text shows alone.
-- No wall keeps a player out of a closed area yet (that needs Ghidra facts, plan W2).
return {
uses={'story.escalation'},
exports={'area_open','areas_open','areas_tick'},
new=function(M)
local Rule=require('world.areas.rule')
local function ever(i) return M.escalation.ever_done(i) end
M.area_open=function(world) return Rule.open(world,M.online()==true,ever) end
M.areas_open=function() return Rule.list(M.online()==true,ever) end
local me=require('core.where').me
local Voice=require('world.areas.voice')
local voice=Voice.new({log=function(m) M.print('[SBO][AREAS] '..tostring(m)..'\n') end})
local lines=require('world.areas.lines').new({
    map=function() local m=me() return m and m.map end,
    online=function() return M.online()==true end,
    open=M.area_open,
    say=function(key)
        M.tell(function(w) return w.areas.says:format(w.areas.lily,w.areas[key]) end)
        voice.play(Voice.wave('area_'..key))
    end,
})
M.areas_tick=function() if not M.off then lines.tick() end end
return require('world.areas.commands').new({list=M.areas_open,online=function() return M.online()==true end})
end,
}
