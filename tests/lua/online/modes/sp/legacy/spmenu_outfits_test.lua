-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/spmenu.lua's syncOutfits in a temporary game folder with outfits_all.txt: the DekCNS list
-- names every version as OutfitDatas (one shared mesh per group of versions, the version's own materials) and has no
-- OutfitPaths, which would name meshes the rebuilt SurvivalProtocolOutfits_P no longer holds. The outfit folder is
-- found from Mods\RoguelikeMode and from Mods\StellarBladeOnline\SurvivalProtocol.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local SEP=package.config:sub(1,1)
local V=require('online.modes.sp.outfits.variants')

-- A temporary game folder with this system's separator, removed at the end whatever the result.
local root=os.tmpname()
os.remove(root)
local function path(...) return table.concat({root,...},SEP) end
local dir=path('Binaries','Win64','ue4ss','Mods','RoguelikeMode')
local out=path('Content','Paks','~mods','SurvivalProtocolOutfits')
local MKDIR=SEP=='\\' and 'mkdir "%s"' or 'mkdir -p "%s"'
assert(os.execute(MKDIR:format(dir)) and os.execute(MKDIR:format(out)),'cannot make the game folder')
local ok,err=pcall(function()
local f=assert(io.open(dir..SEP..'outfits_all.txt','w'))
f:write('all\n')
f:close()

local env=setmetatable({},{__index=_G})
env._G=env
env.require=require
local M=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/spmenu.lua','t',env))()
M.init({dir=dir,log=function() end,try=pcall,valid=function(x) return x~=nil end,
    safe=function(fn,...) return pcall(fn,...) end})
assert(M.outfitDir()==out,'the outfit folder is not inside the game folder')
-- SP's folder inside SBO's (Mods\StellarBladeOnline\SurvivalProtocol) finds the same outfit folder.
local env2=setmetatable({},{__index=_G})
env2._G=env2
env2.require=require
local M2=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/spmenu.lua','t',env2))()
M2.init({dir=path('Binaries','Win64','ue4ss','Mods','StellarBladeOnline','SurvivalProtocol'),log=function() end,
    try=pcall,valid=function(x) return x~=nil end,safe=function(fn,...) return pcall(fn,...) end})
assert(M2.outfitDir()==out,'no outfit folder from StellarBladeOnline\\SurvivalProtocol: '..tostring(M2.outfitDir()))
M.syncOutfits()

local h=assert(io.open(out..SEP..'survival_protocol_outfits.dekcns.json','r'))
local body=h:read('a')
h:close()
assert(not body:find('OutfitPaths',1,true),'OutfitPaths still written')
local _,datas=body:gsub('"OutfitDatas"','')
assert(datas==6,'outfits '..datas)
local _,meshes=body:gsub('"Mesh"','')
assert(meshes==49,'versions '..meshes)
-- Misa's version 3 sits on the v1 mesh with its own v3 materials.
local mats={}
for i,m in ipairs(V.materials('d4_misa',3)) do mats[i]='"'..m..'"' end
local want='{"Mesh": "'..V.mesh('d4_misa',3)..'", "Materials": ['..table.concat(mats,', ')..']'
assert(body:find(want,1,true),'Misa v3 entry missing')
assert(not body:find('SK_d4_misa_v3',1,true),'a dropped mesh is named')
end)
os.execute((SEP=='\\' and 'rmdir /s /q "%s"' or 'rm -rf "%s"'):format(root))
assert(ok,err)
print('online/modes/sp/legacy/spmenu_outfits_test ok')
