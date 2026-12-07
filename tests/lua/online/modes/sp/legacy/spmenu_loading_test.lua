-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/spmenu.lua's arena loading screen (M.loading) with SBO's SP assets: they ship one flattened
-- background per tier (Backgrounds\<tier>\sp_menu_<tier>_1280x720.png) and none of the 2048x1152 layers. The loading
-- screen then shows the flattened one. With the layers present it shows the layers as before. Fake UE4SS objects.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local DIR='C:\\Game\\Mods\\StellarBladeOnline\\SurvivalProtocol'

-- Any fake UE object: every method returns another fake object; fields can be set.
local function obj()
    return setmetatable({},{__index=function() return function() return obj() end end})
end
local imported,present,images={},{},{}
local krl=setmetatable({ImportFileAsTexture2D=function(_,_,file)
    imported[#imported+1]=file
    if present[file] then return obj() end
    return nil
end},{__index=function() return function() return obj() end end})

local function load_menu()
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.require=require
    env.FindFirstOf=function() return obj() end
    env.StaticFindObject=function(name)
        if name:find('KismetRenderingLibrary',1,true) then return krl end
        return obj()
    end
    env.StaticConstructObject=function(_,_,name)
        local o=obj()
        if type(name)=='string' and name:find('^SP_LdBg') then images[#images+1]=name end
        return o
    end
    env.FName=function(s) return s end
    env.FText=function(s) return s end
    env.LoopAsync=function() end
    env.ExecuteWithDelay=function() end
    env.ExecuteInGameThread=function() end
    local M=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/spmenu.lua','t',env))()
    M.init({dir=DIR,log=function() end,try=function(fn,...) local ok,v=pcall(fn,...) if ok then return v end end,
        valid=function(x) return x~=nil end,safe=function(_,fn,...) return pcall(fn,...) end})
    return M
end

local M=load_menu()
-- a. The flattened file's path.
local flat=DIR..'\\Backgrounds\\d2\\sp_menu_d2_1280x720.png'
assert(M.flatBgFile('d2')==flat,'flatBgFile: '..tostring(M.flatBgFile('d2')))

-- b. No layers, the flattened background present: the loading screen imports and shows it.
present={[flat]=true}
imported,images={},{}
local ok,err=pcall(M.loading,true,{d=2,name='Tier 2',arena='Arena'})
assert(ok,'loading failed: '..tostring(err))
local asked=false
for _,f in ipairs(imported) do if f==flat then asked=true end end
assert(asked,'the flattened background was not asked for: '..table.concat(imported,' | '))
assert(#images==1 and images[1]=='SP_LdBgFlat','not shown as the one background: '..table.concat(images,' '))

-- c. The layers present: they are shown and the flattened file is not asked for.
present={}
for i=1,3 do present[string.format('%s\\Backgrounds\\d2\\sp_bg_d2_%s_2048x1152_v02.png',DIR,M.BG_LAYERS[i][1])]=true end
imported,images={},{}
ok,err=pcall(M.loading,true,{d=2,name='Tier 2',arena='Arena'})
assert(ok,'loading failed: '..tostring(err))
for _,f in ipairs(imported) do assert(f~=flat,'the flattened background was asked for with the layers present') end
assert(#images==3,'the layers were not shown: '..table.concat(images,' '))
pcall(M.loading,false)
print('online.modes.sp.legacy.spmenu_loading_test ok')
