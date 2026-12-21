-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo bugreport (online/bugreport/commands.lua) over a fake report: alone and with status it says the last send, a
-- preview that waits and how the last run ended; a reason and words make the preview line with each log's size and
-- the missing ones; send sends; another word or extra words get the use line. Then through main.lua's console handler
-- (the main tests' fixture): the words after sbo bugreport reach the command whole, more than seven of them included.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Commands=require('online.bugreport.commands')
local fake={run='cut',waits=false,last=nil}
local report={last=function() return fake.last end,last_run=function() return fake.run end,
    pending=function() return fake.waits end,send=function() return true,'Sending.' end}
function report.preview(reason,words)
    if reason~='crash' then return nil,'the reason is not one of crash' end
    fake.words=words
    return {reason=reason,description=words,bytes=1572864,missing={'sbo-report.txt'},
        logs={{name='UE4SS.log',bytes=2048,whole=false},{name='sbo-link.log',bytes=512,whole=true}}}
end
local Cmd=Commands.new({report=report})
local ok,line=Cmd.bugreport()
assert(ok and line=='bug report: none sent this Lua load; the last run ended without the native part\'s exit line '
    ..'(a crash, a kill or a power cut)',line)
fake.last,fake.waits,fake.run={state='sent',text='Bug report 12 sent. Thank you.'},true,nil
ok,line=Cmd.bugreport('status')
assert(ok and line=='bug report: sent: Bug report 12 sent. Thank you.; a preview waits for sbo bugreport send; the '
    ..'last run is unknown (no sbo-link.old.log)',line)
ok,line=Cmd.bugreport('crash  the map froze ')
assert(ok and fake.words=='the map froze' and line=='bug report ready, 1.5 MB, crash, 13 characters of description: '
    ..'UE4SS.log 2.0 KB (its end), sbo-link.log 0.5 KB; not found: sbo-report.txt. Windows user names are out of the '
    ..'paths. Chat lines are out. sbo bugreport send sends it to the SBO server.',line)
ok,line=Cmd.bugreport('send')
assert(ok and line=='Sending.')
ok,line=Cmd.bugreport('nope x')
assert(not ok and line=='the reason is not one of crash. '..Commands.USE,line)
for _,bad in ipairs({'send now','status x'}) do
    ok,line=Cmd.bugreport(bad)
    assert(not ok and line==Commands.USE,bad)
end

-- The console gives the whole text (main/input.lua).
local say=print -- The fixture takes print.
dofile('tests/lua/main/fixture.lua')
load_main(true)
sbo('bugreport','crash','the','map','froze','when','I','opened','it')
local said
for _,p in ipairs(printed) do said=said or p:match('OK: (bug report ready.-)\n') end
assert(said and said:find(', crash, 30 characters of description: ',1,true),tostring(said))
say('bugreport_test ok')
