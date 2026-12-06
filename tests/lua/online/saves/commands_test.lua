-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- coop saves online (online/saves/commands.lua): refused without shortcut_load=on and for words that are not a
-- shortcut map and file; the first typing only says what it does; the second within 10 s writes the sample as
-- coop-online.txt, then asks "saves online <map> <n>"; a failed write asks nothing; off asks "saves online off" at once.
-- The sample is the format online/saves/shell.h parses: its first and last lines, a place in SB's Xion, BetaCrystal.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local clock=0
os.clock=function() return clock end
local Save=require('online.saves.commands')
local asked,wrote,write_ok={},{},true
local settings={}
local cmd=Save.new({ask=function(line) asked[#asked+1]=line; return function() return true,'asked '..line end end,
    settings=settings,write=function(name,text) wrote[#wrote+1]={name,text}; return write_ok,'disk full' end})

local ok,why=cmd.saves('online','B07','1')
assert(not ok and why:find('shortcut_load=on') and #asked==0 and #wrote==0,why)
settings.shortcut_load=true
for _,words in ipairs({{'E04','1'},{'B07','5'},{'B07'},{'B07','1','x'}}) do
    ok,why=cmd.saves('online',words[1],words[2],words[3])
    assert(not ok and why:find('^Use: coop saves online'),why)
end
ok,why=cmd.saves('online','B07','1')
assert(not ok and why:find('again within 10 s') and #asked==0 and #wrote==0,why)
clock=11 -- Too late: the first typing again.
ok,why=cmd.saves('online','B07','1')
assert(not ok and #asked==0)
clock=12
ok,why=cmd.saves('online','B07','1')
assert(ok and why:find('^coop%-online%.txt written; asked saves online B07 1') and asked[1]=='saves online B07 1',why)
assert(#wrote==1 and wrote[1][1]=='coop-online.txt' and wrote[1][2]==Save.ONLINE_SAMPLE)
local s=Save.ONLINE_SAMPLE
assert(s:find('^sbo%-online 1\n') and s:find('\nend\n$') and s:find('\nmap E04\n') and s:find('\nitem BetaCrystal 1000\n'))
-- A write that fails asks nothing.
write_ok=false
cmd.saves('online','F02','2')
ok,why=cmd.saves('online','F02','2')
assert(not ok and why:find('could not write coop%-online%.txt: disk full') and #asked==1,why)
-- off: at once, typed once.
ok,why=cmd.saves('online','off')
assert(ok and asked[2]=='saves online off',why)
-- The usage line names the new words.
ok,why=cmd.saves('nope')
assert(not ok and why:find('online <map> <1%-4> | online off'),why)
print('online.saves commands_test ok')
