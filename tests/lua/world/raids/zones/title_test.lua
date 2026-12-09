-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/title.lua: the boss bar's name set to the raid zone boss's; a stale block after a map load never
-- raises out of the title (it stopped the raid module in game on 2026-12-09).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local function block(shown)
    local b={shown=shown}
    function b:IsValid() return true end
    function b:GetFName() return 'TextBlock_BossName' end
    function b:GetFullName() return 'TextBlock /Engine/Transient.X' end
    function b:GetText() return self.shown end
    function b:SetText(t) self.shown=t end
    return b
end
local blocks={}
package.loaded['core.unreal']={
    valid=function(o) return o and o:IsValid() and o or nil end,
    text=function(v) return v end,
    each=function(a,f) for i,v in ipairs(a) do f(i,v) end end,
}
_G.FindAllOf=function() return blocks end
_G.FText=function(s) return s end
local now,logs=0,{}
local title=require('world.raids.zones.title')(function() return now end,function(m) logs[#logs+1]=m end)
-- a block showing SB's name gets the zone boss's
local b=block('Brute'); blocks={b}
title('Thunderfist Brute'); assert(b.shown=='Thunderfist Brute')
-- a held block that now fails to read (another object after a map load): no error, the blocks are looked for again
b.GetText=function() error('attempt to call a TrivialObject value') end
assert(pcall(title,'Thunderfist Brute'))
assert(logs[#logs]:find('unread'))
local c=block('Gigas'); blocks={c}
now=now+10; title('Warbringer Gigas'); assert(c.shown=='Warbringer Gigas')
print('title_test: ok')
