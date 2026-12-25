-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
dofile('tests/lua/main/isolation.lua')('online.crash')
-- With the last build step broken, the coop saves' question still opens, crash_reports=ask included.
link_files['sbo-guide.txt']='x\n'
settings_text,status_text,link_mode,in_world,at_title='crash_reports=ask\n',plain,'none',false,true
saves_info={saves='main',convert='idle',slot='none',steamid='76561198000000001'}
local wiring=require('online.crash.wiring')
local step=wiring.build.ask
print=function(text) printed[#printed+1]=text end -- isolation.lua put the real one back.
wiring.build.ask=function() error('injected: the question does not build') end
load_main(true)
kit_ready=true; quarter()
wiring.build.ask=step
assert(table.concat(printed):find('online.crash: off until the mod reloads: ',1,true),'online.crash is off')
assert(kit_shown.saves and not kit_shown.crash,"The coop saves' question opens without it")
io.stdout:write('online.crash_off_test ok\n')
