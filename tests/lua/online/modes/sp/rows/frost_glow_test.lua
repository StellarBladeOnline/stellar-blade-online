-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/rows/frost_glow.lua over fakes: it waits for the keep, builds one Show with its own keys, writes the
-- row once and leaves the potion's Show as it was. A key that is not the copy's own stops it before the row.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local at=0x1000
local function object(t)
    at=at+0x10
    local mine=at
    t.type=function() return 'UObject' end
    t.IsValid=function() return true end
    t.GetAddress=function() return mine end
    return t
end
local held,wanted={},{}
package.loaded['core.keep']={want=function(l) for _,p in ipairs(l) do wanted[p]=true end end,
    get=function(p) return held[p] end}
local Glow=require('online.modes.sp.rows.frost_glow')
FName=function(n) return n end
local made,objects,row,shared
local package_object=object({})
local template=object({GetClass=function() return 'SBShowData' end,GetOuter=function() return package_object end,EndTime=1})
local material=object({})
local KEYS={'SBShowDecalKey_0','SBShowParticleKey_2','SBShowSoundKey_1','SBShowVibrationKey_1'}
StaticConstructObject=function(class,outer,name,flags,inner,_,_,from)
    assert(class=='SBShowData' and outer==package_object and flags==1 and inner==0x40000000 and from==template)
    made=made+1
    local show=object({})
    local path='/Game/Art/Show/CH_P_EVE_01/Basic/P_Eve_GunNikke_Potion.'..name
    objects[path]=show
    for _,k in ipairs(KEYS) do
        objects[path..':'..k]=object({bEnable=true,GetOuter=function() return shared and template or show end})
    end
    return show
end
StaticFindObject=function(path)
    if path=='/Game/Local/Data/EffectTable.EffectTable' then
        return object({FindRow=function(_,n) assert(n=='SBOStrain_Frost') return row end})
    end
    return objects[path] or error('no package')
end
local logs
local function start() made,objects,row,logs=0,{}, {ActiveShowPath=''}, {}; return Glow.new(function(l) logs[#logs+1]=l end) end
local g=start()
assert(wanted[Glow.SHOW] and wanted[Glow.MATERIAL])
g.tick()
held[Glow.SHOW]=template
g.tick()
assert(made==0 and #logs==0,'built before the keep had both')
held[Glow.MATERIAL]=material
g.tick()
g.tick()
assert(made==1 and #logs==1 and logs[1]:find('ready',1,true),logs[1])
assert(row.ActiveShowPath=='CH_P_EVE_01/Basic/P_Eve_GunNikke_Potion.SBOStrainFrost')
local full='/Game/Art/Show/'..row.ActiveShowPath
local d=objects[full..':SBShowDecalKey_0']
assert(d.DecalMaterial==material and d.LifeTime==0.5 and d.Duration==0.5 and d.bEnable and objects[full].EndTime==0.5)
for i=2,4 do assert(objects[full..':'..KEYS[i]].bEnable==false,KEYS[i]) end
assert(template.EndTime==1)
-- A Lua reload uses the one it built.
g=Glow.new(function() end)
g.tick()
assert(made==1)
shared=true
g=start()
g.tick()
assert(row.ActiveShowPath=='' and logs[1]:find('not its own',1,true),logs[1])
print('frost_glow_test ok')
