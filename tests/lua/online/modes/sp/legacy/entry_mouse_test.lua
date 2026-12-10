-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: SP's title entry poll (watchEntryMouse) does not start while the title menu's slot is
-- SBO's (rlSlotIsSbo): SP has no entry there to watch, and the poll ticked every 400 ms on the title for nothing.
-- main.lua runs only in game, so this test loads the poll from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local a=assert(s:find('\nlocal function watchEntryMouse(gen)',1,true),'watchEntryMouse')
local b=assert(s:find('\nend\n',a+1,true),'watchEntryMouse end')
local delays=0
local env=setmetatable({},{__index=_G})
env.ExecuteWithDelay=function() delays=delays+1 end
local watch=assert(load('local TITLE_MOUSE_WATCH, titleGen = true, 1\n'..s:sub(a+1,b+4)..'return watchEntryMouse\n',
    'watchEntryMouse','t',env))()

-- the slot is SBO's: no poll
env.rlSlotIsSbo=function() return true end
watch(1)
assert(delays==0,'no entry poll while the slot is SBO\'s')
-- SP's own title entry: the poll starts
env.rlSlotIsSbo=function() return false end
watch(1)
assert(delays==1,'the entry poll starts for SP\'s own entry')
print('entry_mouse_test: ok')
