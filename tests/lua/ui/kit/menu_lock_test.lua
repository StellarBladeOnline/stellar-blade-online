-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- ui/kit/menu.lua's write in Online (her decision of 2026-12-05): every screen's change of a setting, a play rule or a
-- key is refused with a log line and the file stays as it was; out of Online the same change is written and applies.
-- The presence settings stay open in Online (her decision of 2026-12-08): a player turns her presence off at any time.
-- So does crash_reports: she can take her consent back there.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Link=require('core.link')
local file,writes,logs,online=Link.DEFAULT,0,{},true
local settings=Link.parse_settings(file)
local menu=require('ui.kit.menu').new({kit={language=function() return nil end},settings=settings,look={},
    puppet={rebuild=function() end},log=function(m) logs[#logs+1]=m end,online=function() return online end,
    link={settings_text=function() return file end,
        write_settings=function(text) writes=writes+1; file=text; return true end}})
local ok,note=menu.act('set','revive','off')
assert(ok==false and note=='Not saved: Online' and writes==0 and settings.revive==true,tostring(note))
assert(logs[#logs]=='menu: revive=off refused: no setting changes in Online',logs[#logs])
ok=menu.act('set','ui_sounds','off')
assert(ok==false and writes==0 and settings.ui_sounds==true,'A preference too')
ok=menu.act('reset_keys')
assert(ok==false and writes==0,'Reset all keys too')
for _,key in ipairs({'steam_presence','discord_presence','presence_join','crash_reports'}) do
    ok=menu.act('set',key,'off')
    assert(ok==true and settings[key]==(key=='crash_reports' and 'off') and file:find('\n'..key..'=off\n',1,true),key..' changes in Online')
end
assert(writes==4)
writes=0
online=false
ok=menu.act('set','revive','off')
assert(ok==true and writes==1 and settings.revive==false and file:find('\nrevive=off\n',1,true),
    'Out of Online the play rule is written and applies at once')
print('menu_lock_test ok')
