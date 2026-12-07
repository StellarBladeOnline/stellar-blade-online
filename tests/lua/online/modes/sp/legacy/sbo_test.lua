-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/sbo.lua finds SBO's folder from SP's folder in both layouts: Mods\RoguelikeMode next to
-- Mods\StellarBladeOnline, and Mods\StellarBladeOnline\SurvivalProtocol inside it. installed() reads mods.txt in the
-- Mods folder in both. sbonet.lua gets a known SBO folder from it, as coopmenu.lua hands it over.
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local SBO=dofile(DIR..'sbo.lua')
local SN=dofile(DIR..'sbonet.lua')

-- A file table: files[path]=text; io.read and io.exists look there only.
local function fake(files)
    return { read=function(p) return files[p] end, exists=function(p) return files[p]~=nil end,
        write=function(p,t) files[p]=t; return true end, remove=function(p) files[p]=nil end,
        rename=function(a,b) files[b]=files[a]; files[a]=nil end }
end

local MODS='C:\\G\\Mods'
local SBO_DIR=MODS..'\\StellarBladeOnline'
for _,case in ipairs({
    {MODS..'\\StellarBladeOnline\\SurvivalProtocol','inside'},
    {MODS..'\\StellarBladeOnline\\SurvivalProtocol\\','inside with a trailing backslash'},
    {MODS..'\\RoguelikeMode','sibling'},
}) do
    local dir,what=case[1],case[2]
    local files={[SBO_DIR..'\\StellarBladeOnline.dll']='x',[MODS..'\\mods.txt']='StellarBladeOnline : 1\r\n'}
    SBO.init({dir=dir,io=fake(files)})
    assert(SBO.sbo_dir()==SBO_DIR,what..': sbo_dir '..tostring(SBO.sbo_dir()))
    assert(SBO.installed()==true,what..': not installed with StellarBladeOnline : 1 in Mods\\mods.txt')
    files[MODS..'\\mods.txt']='\239\187\191StellarBladeOnline : 0\r\n'
    files[SBO_DIR..'\\enabled.txt']='x'
    assert(SBO.installed()==false,what..': installed with StellarBladeOnline : 0 in Mods\\mods.txt')
    files[MODS..'\\mods.txt']=nil
    assert(SBO.installed()==true,what..': not installed with enabled.txt and no mods.txt')
    -- coopmenu.lua: SN.new({ dir = modDir, sbo_dir = RL_SBO.sbo_dir(), log = log })
    local net=SN.new({dir=dir,sbo_dir=SBO.sbo_dir(),io=fake(files)})
    assert(net.why==nil,what..': sbonet: '..tostring(net.why))
end

-- Any other folder gives no SBO folder.
for _,dir in ipairs({MODS..'\\SurvivalProtocol',MODS..'\\Other\\SurvivalProtocol',MODS..'\\StellarBladeOnline'}) do
    SBO.init({dir=dir,io=fake({})})
    assert(SBO.sbo_dir()==nil,dir..': sbo_dir '..tostring(SBO.sbo_dir()))
    assert(SBO.installed()==false,dir..': installed')
end
print('online/modes/sp/legacy/sbo_test ok')
