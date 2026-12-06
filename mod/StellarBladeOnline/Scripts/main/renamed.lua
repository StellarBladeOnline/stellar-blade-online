-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The rename to SBO at boot (main/boot.lua): the native part's first-run copy of the player's coop-<name> files to
-- sbo-<name> (native/src/game/renamed.h), asked before any file of the mod folder is read, and one line in UE4SS.log
-- when the old mod folder Mods\StellarCoop beside ours still has its enabled.txt: UE4SS then loads both.
local R={OLD='StellarCoop'}
-- The old folder beside ours (folder: Mods\StellarBladeOnline, no separator at the end): Mods\StellarCoop, or nil
-- when ours is unknown, has no parent or is that folder.
function R.old_folder(folder)
    if type(folder)~='string' then return nil end
    local parent,name=folder:match('^(.*[\\/])([^\\/]+)$')
    if not parent or name==R.OLD then return nil end
    return parent..R.OLD
end
-- o: folder (M.folder), native(name) (package.loadlib's answer for that export, nil without it), open (io.open),
-- log(line). Returns whether the copy was asked and whether the old folder is enabled.
function R.boot(o)
    local copy=o.native and o.native('sbo_renamed')
    if type(copy)=='function' then copy() end
    local old=R.old_folder(o.folder)
    local f=old and o.open(old..'\\enabled.txt','rb')
    if f then
        f:close()
        o.log('STOP: '..old..' is an older SBO folder, still on (enabled.txt): UE4SS loads both. Close the game, '
            ..'then delete that folder.'..(type(copy)=='function' and ' Your settings and files in it were copied here.'
            or ''))
    end
    return type(copy)=='function',f~=nil and f~=false
end
return R
