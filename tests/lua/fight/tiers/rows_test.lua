-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The tier traits' rows (fight/tiers/rows.lua) against native/src/fight/tiers/traits_rows.h's kTraitsRecipe and
-- kTraitsPatches: names, donor, IDs, each patched field's kind and value, then the donor's shape and no field more; the
-- stomp and quake names.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local R=require('fight.tiers.rows')
local f=assert(io.open('native/src/fight/tiers/traits_rows.h'))
local src=f:read('a')
f:close()
local patches={}
for at,kind,text,field in assert(src:match('constexpr Patch kTraitsPatches%[%] = {\n(.-)\n};'))
    :gmatch('{(0x%x+), Kind::(%w+), 0, "([^"]*)"},%s*// (%w+)') do
    patches[#patches+1]={at=tonumber(at),kind=kind,text=text,field=field}
end
-- The donor's fields no patch writes, after the patched ones.
local SHAPE={{'ToTarget','e',0},{'EventorType','e',0},{'EventCondition','n','None'},{'EventConditionGroup','n','None'},
    {'ToCaster','e',0}}
local n=0
for t,name,donor,id,first,count in assert(src:match('constexpr Row kTraitsRecipe%[%] = {\n(.-)\n};'))
    :gmatch('{Table::(%a+), "([%w_]+)", "([%w_]+)", (%d+)u?,%s*(%d+),%s*(%d+)}') do
    n=n+1
    local r=assert(R.ROWS[n],'Lua lacks '..name)
    assert(t=='aeffect' and r[1]=='EventActorEffectTable' and r[2]==name and r[3]==tonumber(id),name)
    assert(donor=='AYL_01_E_ActorEff_009',name..': the donor')
    assert(#r[4]==tonumber(count)+#SHAPE,name..': '..#r[4]..' checks, '..count..' patches')
    for i,s in ipairs(SHAPE) do
        local c=r[4][tonumber(count)+i]
        assert(c[1]==s[1] and c[2]==s[2] and c[3]==s[3] and not c[4],name..': '..s[1])
    end
    for p=tonumber(first)+1,tonumber(first)+tonumber(count) do
        local pt=patches[p]
        local c=r[4][1]
        assert(pt.kind=='name' and pt.at==0x14 and c[1]==pt.field and c[2]=='n' and c[3]==pt.text,name)
    end
    assert(not name:find('_%d+$'),name..' ends in _<digits>')
end
assert(n==2 and #R.ROWS==2 and #patches==2,n..' rows, '..#patches..' patches')
assert(R.ROWS[1][2]==R.STOMP and R.ROWS[2][2]==R.QUAKE,'the stomp and the quake')
assert(src:find('kTraitsStomp%[%] = "'..R.STOMP..'"') and src:find('kTraitsQuake%[%] = "'..R.QUAKE..'"'))
-- The stomp's row changes the donor's effect; the quake's keeps it (HPPercentRateDamage10), so its read-back proves
-- no patch.
assert(R.ROWS[1][4][1][4]==true and R.ROWS[2][4][1][4]==false)
print('tiers rows_test ok')
