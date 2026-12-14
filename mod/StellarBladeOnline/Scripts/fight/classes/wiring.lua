-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Classes (fight/classes/): one class a save, chosen on the class page (ui/page.lua, export
-- classes_page, on the SBO menu's Modes tab) or with sbo class pick. Classes work on a coop save, alone or in a Coop
-- session, never on the player's own saves or in Online: the SBO server decides there.
-- The choice is one file a coop save, sbo-class-<SteamID>-<coop index>.txt. classes (choice.lua) answers state() for
-- the other modules. The tools have their data (classes.lua) and their table rows (rows/rows.lua, export class_rows,
-- with the native link only: main/pass.lua asks them at the title and ticks them): nothing runs them yet.
return {
uses={},
exports={'classes','classes_page','class_rows'},
new=function(M)
-- This save's key: the SteamID and the coop index; nil and why where classes are off.
local function save()
    if M.off then return nil,M.OFF end
    if not M.link then return nil,'link' end
    if M.online() then return nil,'online' end
    local index=(M.slot_line() or ''):match('^slot=coop index=(%d+)')
    if not index then return nil,'save' end
    local id=('\n'..M.link.status()):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
    if not id then return nil,'link' end
    return id..'-'..index
end
local function file(key) return 'sbo-class-'..key..'.txt' end
-- The seconds until every tool of the class is ready. The tools' cooldowns go here: none cools down yet.
local function cooling() return nil end
M.classes=require('fight.classes.choice').new({
    save=save,
    read=function(key) return (M.link.read_file(file(key))) end,
    write=function(key,text) return M.link.write_file(file(key),text) end,
    cooling=cooling,
})
M.classes_page=require('fight.classes.ui.page').new(M.classes)
M.class_rows=M.link and require('fight.classes.rows.rows').new({log=function(m) M.print('[SBO][CL] '..tostring(m)..'\n') end,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end}) or nil
return require('fight.classes.commands').new(M.classes)
end,
}
