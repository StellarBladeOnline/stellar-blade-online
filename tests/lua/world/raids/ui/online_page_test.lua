-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/ui/online_page.lua: the rows of the Online save's raids.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local W=require('ui.text').en
local list,phase,went,left,now={},'idle',nil,0,0
local page=require('world.raids.ui.online_page').new({list=function() return list end,
    state=function() return {phase=phase} end,go=function(id) went=id return true,'asked' end,
    leave=function() left=left+1 return true end,clock=function() return now end})
local function text()
    local out={}
    for _,r in ipairs(page.rows(W)) do out[#out+1]=(r.head and 'head:' or r.id..'|')..r.label..(r.value and '|'..r.value or '') end
    return table.concat(out,'\n')
end
local function row(id) for _,r in ipairs(page.rows(W)) do if r.id==id then return r end end end
assert(page.title(W)=='Raid bosses')
local ok,why=row('none').select()
assert(ok==false and why==W.adam.page.none_why,'no record yet: said why')
list={{id='gigas',mission=3,rank=1,world='WasteLandA',how='open'},{id='stalker',mission=5,rank=3,world='WasteLandA',how='locked'},
    {id='elder',mission=15,rank=5,world='WasteLandB',how='locked'}}
assert(text()==table.concat({'head:Wasteland','gigas|Rank 1  '..W.raid_bosses.gigas[1]..'|Open',
    'stalker|Rank 3  ? ? ?|Locked','head:Great Desert','elder|Rank 5  ? ? ?|Locked'},'\n'),text())
assert(row('gigas').select()==true and went=='gigas')
phase='up'
assert(text():find('^head:Raid under way\nleave|Leave the raid|\nhead:Wasteland'),text())
ok,why=row('leave').select()
assert(ok==true and why==W.raids.confirm_leave and left==0)
now=4 row('leave').select() assert(left==0,'too late: asked again')
now=6 row('leave').select() assert(left==1)
print('world.raids online_page_test ok')
