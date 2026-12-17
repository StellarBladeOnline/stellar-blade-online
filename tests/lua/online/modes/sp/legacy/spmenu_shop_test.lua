-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/spmenu.lua with SBO installed: an outfit version is owned only when it was bought in SBO's
-- shop. Standalone wins in progress.txt (clears_1=3, subwins_1=3) earn no colourway or accessory: the DekCNS list
-- names only the bought version and the catalogue marks the earned-only ones not owned, so the shop sells them.
-- Without SBO (M.sbo nil) the same wins own the versions again.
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
local f=assert(io.open(dir..SEP..'progress.txt','w'))
f:write('clears_1=3\nsubwins_1=3\n')
f:close()

local env=setmetatable({},{__index=_G})
env._G=env
env.require=require
local M=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/spmenu.lua','t',env))()
local catalogue
M.sbo={installed=function() return true end,write=function(name,text) if name=='sbo-catalogue.txt' then catalogue=text end end}
M.bought=function() return {d1_c2=true} end
M.init({dir=dir,log=function() end,try=pcall,valid=function(x) return x~=nil end,
    safe=function(fn,...) return pcall(fn,...) end})
assert(M.SHOP_ONLY==true,'SHOP_ONLY not set with SBO installed')

local h=assert(io.open(out..SEP..'survival_protocol_outfits.dekcns.json','r'))
local body=h:read('a')
h:close()
local key=M.OUTFIT_DEFS[1].key
local _,datas=body:gsub('"OutfitDatas"','')
assert(datas==1,'outfits '..datas)
local _,meshes=body:gsub('"Mesh"','')
assert(meshes==1,'versions '..meshes)
assert(body:find('"UniqueFitID": "SurvivalProtocol_'..key..'"',1,true),'the tier 1 outfit is not listed')
assert(body:find('{"Mesh": "'..V.mesh(key,2)..'"',1,true),'the bought version 2 is not listed')

assert(catalogue,'no catalogue written')
assert(catalogue:find('\nitem=d1_c1|1|colour|0|',1,true),'an earned-only colourway is owned in SBO')
assert(catalogue:find('\nitem=d1_c2|1|colour|1|',1,true),'the bought colourway is not owned')
assert(catalogue:find('\nitem=d1_a1|1|accessory|0|',1,true),'an earned-only accessory is owned in SBO')
local own=M.owned()
assert(own.d1_c2 and not own.d1_c1 and not own.d1_c3,'owned in SBO')

-- (SBO Online) the SBO server's state SBO wrote: its clears and owned set count, progress.txt and the local bought list
-- (d1_c2) do not; a record writes nothing to progress.txt.
local before=assert(io.open(dir..SEP..'progress.txt')):read('a')
M.sbo.online=function() return {tiers={[1]={open=true,clears=0,subwins=0,best=4}},owned={d1_c3=true}} end
M.load()
assert(M.ONLINE==true and M.SHOP_ONLY==true)
own=M.owned()
assert(own.d1_c3 and not own.d1_c2 and not own.d1_c1,'Online owns from local files')
assert(not M.unlocked(2,true),'Online: tier 2 opened by progress.txt')
M.record(1,'clear',20,{guest=false,open=true})
assert(assert(io.open(dir..SEP..'progress.txt')):read('a')==before,'Online wrote progress.txt')
M.sbo.online=nil
M.load()
assert(M.ONLINE==false and M.owned().d1_c2,'out of Online the local bought list counts again')
-- Standalone: the same wins own the versions again.
M.sbo=nil
M.load()
assert(not M.SHOP_ONLY,'SHOP_ONLY without SBO')
own=M.owned()
assert(own.d1_c1 and own.d1_c2 and own.d1_c3,'standalone wins own no colourway')
end)
os.execute((SEP=='\\' and 'rmdir /s /q "%s"' or 'rm -rf "%s"'):format(root))
assert(ok,err)
print('online/modes/sp/legacy/spmenu_shop_test ok')
