-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/title/engine.lua over fake UE4SS objects: SB's black with its arguments and its GUID read; the lines put
-- only on live loading widgets in the viewport.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayerController=function() return nil end}
local function obj(full,more)
    local o={full=full,valid=true}
    o.type=function() return 'UObject' end
    o.IsValid=function() return o.valid end
    o.GetFullName=function() return o.full end
    for k,v in pairs(more or {}) do o[k]=v end
    return o
end
local guid,args={A=0,B=0,C=7,D=0},nil
local lib=obj('Default__SBBlueprintLibrary',{LoadingScreenFadeAuto=function(_,...) args={...}; return guid end})
local objects={['/Script/SB.Default__SBBlueprintLibrary']=lib}
StaticFindObject=function(path) return objects[path] end
local lists={}
FindAllOf=function(class) return lists[class] end
local E=require('online.entry.title.engine')

assert(E.black(120,0.5)==true)
assert(table.concat(args,',')=='120,0.5,0,1,0.5,1,0,5',table.concat(args,','))
guid={A=0,B=0,C=0,D=0}
assert(E.black(1,0)==false,'A zero GUID: no black')

local function widget(full,inview)
    local w=obj(full,{IsInViewport=function() return inview end})
    w.TextBlock_Tip=obj(full..'.Tip',{SetText=function(_,t) w.text=t end})
    return w
end
FText=function(s) return 'FText('..s..')' end
local live=widget('WB_Loading_Basic_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Loading_Basic_C_3',true)
local pooled=widget('WB_Loading_Basic_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Loading_Basic_C_2',false)
local cdo=widget('WB_Loading_Basic_C /Game/Art/UI/Widget/Loading/WB_Loading_Basic.Default__WB_Loading_Basic_C',true)
lists.WB_Loading_Basic_C={cdo,pooled,live}
assert(E.tip('Hi')==1 and live.text=='FText(Hi)' and pooled.text==nil and cdo.text==nil)
lists.WB_Loading_Basic_C=nil
assert(E.tip('Hi')==0)

print('online_entry_title_engine_test ok')
