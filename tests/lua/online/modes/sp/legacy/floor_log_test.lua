-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua logs the wave floor's top-up only while the floor is on: with nofloor set,
-- rlWaveTopUp sends no one and the log line "0 fresh enemies sent in" would be wrong. The floor runs only in game,
-- so this reads the source.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local at=assert(s:find('WAVE FLOOR wave %d',1,true),'the floor log line')
local before=s:sub(1,at)
local cond
for line in before:gmatch('[^\n]+') do
    if line:match('^%s*if ') then cond=line end
end
assert(cond and cond:find('up < floor',1,true),'the if before the log is the floor check')
assert(cond:find('nofloor',1,true),'the floor check skips the log while nofloor is set')
print('online/modes/sp/legacy/floor_log_test ok')
