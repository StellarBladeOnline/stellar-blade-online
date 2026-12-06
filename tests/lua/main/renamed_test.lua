-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- main/renamed.lua: the old folder beside ours, the native first-run copy asked once when the DLL has it, and the line
-- logged while the old folder still has its enabled.txt.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local R=require('main.renamed')

assert(R.old_folder('C:\\SB\\Mods\\StellarBladeOnline')=='C:\\SB\\Mods\\StellarCoop')
assert(R.old_folder('D:/SB/Mods/StellarBladeOnline')=='D:/SB/Mods/StellarCoop')
assert(R.old_folder('C:\\SB\\Mods\\StellarCoop')==nil,'Ours is the old one: no other')
assert(R.old_folder('StellarBladeOnline')==nil and R.old_folder(nil)==nil)

local function run(files,exports)
    local logged,opened,asked,copies={},{},{},0
    local o={folder='C:\\SB\\Mods\\StellarBladeOnline',log=function(line) logged[#logged+1]=line end,
        open=function(path,mode)
            opened[#opened+1]=path
            assert(mode=='rb')
            if not files[path] then return nil,path..': No such file or directory',2 end
            return {close=function() files[path]='closed' end}
        end,
        native=exports and function(name)
            asked[#asked+1]=name
            if exports[name] then return function() copies=copies+1; return 0 end end
            return nil,'not exported'
        end}
    local copied,on=R.boot(o)
    return {copied=copied,on=on,logged=logged,opened=opened,asked=asked,copies=copies}
end

-- The DLL's copy asked once; no old folder: nothing logged.
local r=run({},{sbo_renamed=true})
assert(r.copied and not r.on and r.copies==1 and #r.asked==1 and r.asked[1]=='sbo_renamed' and #r.logged==0)
assert(r.opened[1]=='C:\\SB\\Mods\\StellarCoop\\enabled.txt' and #r.opened==1)
-- An older DLL without the export, or none: nothing asked, no error.
r=run({},{})
assert(not r.copied and r.copies==0 and #r.logged==0)
r=run({},nil)
assert(not r.copied and #r.asked==0)
-- The old folder still on: one STOP line, which says the files were copied only when the copy ran.
local old={['C:\\SB\\Mods\\StellarCoop\\enabled.txt']=true}
r=run(old,{sbo_renamed=true})
assert(r.on and #r.logged==1 and old['C:\\SB\\Mods\\StellarCoop\\enabled.txt']=='closed',r.logged[1])
assert(r.logged[1]=='STOP: C:\\SB\\Mods\\StellarCoop is an older SBO folder, still on (enabled.txt): UE4SS loads '
    ..'both. Close the game, then delete that folder. Your settings and files in it were copied here.',r.logged[1])
old={['C:\\SB\\Mods\\StellarCoop\\enabled.txt']=true}
r=run(old,nil)
assert(r.on and r.logged[1]:find('Close the game, then delete that folder%.$')
    and not r.logged[1]:find('copied',1,true),r.logged[1])
print('renamed_test: ok')
