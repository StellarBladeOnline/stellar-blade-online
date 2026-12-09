-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: an SBO run shows no PROTOCOL COMPLETE splash. SBO's results screen (ui/menu.lua's
-- won page) says the run is won, and the splash drew over it (game test 12-09). Each splash call stands behind
-- rlSboRun ~= true. main.lua runs only in game, so this test reads the source.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local n=0
for line in s:gmatch('[^\n]+') do
    if line:find('ann.splash("PROTOCOL COMPLETE"',1,true) then
        n=n+1
        assert(line:find('rlSboRun ~= true',1,true),'a PROTOCOL COMPLETE splash shows in an SBO run: '..line)
    end
end
assert(n==2,'PROTOCOL COMPLETE splash calls: '..n)
print('won_splash_test: ok ('..n..' splash calls, none in an SBO run)')
