-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua, pure: the rows a skill has (itself, its nodes, its variant once open), the places
-- of the lanes for a class of 2 and of 3 skills (inside the page, none over another), the middles of the rows in a
-- lane and the moves of the focus.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Layout=require('fight.classes.ui.tree.layout')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local function list(t) return table.concat(t,',') end
assert(list(Layout.rows('heal_pulse',false))=='0,1,2,3,4,5,6' and list(Layout.rows('heal_pulse',true))=='0,1,2,3,4,5,6,7')
assert(list(Layout.rows('second_wind',true))=='0,1,2,3,7' and list(Layout.rows('second_wind',false))=='0,1,2,3')
for id,e in pairs(Nodes) do assert(#e.nodes<=Layout.NODES,id) end
-- lanes
for class in pairs(Skills.OF) do
    local n,below=#Skills.list(class),Layout.TOP
    for c=1,n do
        local top,cut=Layout.lane(c,n)
        assert(cut>=below-1 and top>=cut and math.type(top)=='integer',class..' '..c)
        below=top+Layout.HEIGHT
        assert(below<=Layout.BOTTOM,class..' '..c..': '..below)
    end
end
-- the middles: the nodes a step apart, the variant after the last one, all inside the lane
assert(Layout.x(0)==Layout.ROOT_X and Layout.x(1)==Layout.NODE_X and Layout.x(6)==Layout.NODE_X+5*Layout.STEP)
for r=1,7 do assert(Layout.x(r)-Layout.x(r-1)>=Layout.STEP and Layout.x(r)+Layout.STEP/2<=Layout.WIDTH,r) end
-- moves
local function col(id,open) return {rows=Layout.rows(id,open)} end
local cols={col('heal_pulse',true),col('vital_strike',false),col('second_wind',true)}
local function move(c,r,dir) local c2,r2=Layout.move(cols,c,r,dir) return c2..','..r2 end
assert(move(1,0,'right')=='1,1' and move(1,0,'left')=='1,0' and move(1,6,'right')=='1,7' and move(1,7,'right')=='1,7')
assert(move(2,6,'right')=='2,6','a closed skill has no variant')
assert(move(3,3,'right')=='3,7' and move(3,7,'left')=='3,3','a passive has no nodes 4 to 6')
assert(move(1,4,'down')=='2,4' and move(1,7,'down')=='2,6' and move(2,5,'down')=='3,3','a tie: the lower')
assert(move(2,6,'down')=='3,7' and move(3,7,'up')=='2,6' and move(1,3,'up')=='1,3' and move(3,3,'down')=='3,3')
assert(move(1,3,'none')=='1,3')
-- every row by arrows alone
local seen,todo={},{{Layout.first()}}
while #todo>0 do
    local c,r=table.unpack(table.remove(todo))
    if not seen[c..','..r] then
        seen[c..','..r]=true
        for _,d in ipairs({'up','down','left','right'}) do todo[#todo+1]={Layout.move(cols,c,r,d)} end
    end
end
local all=0
for c,cl in ipairs(cols) do for _,r in ipairs(cl.rows) do all=all+1; assert(seen[c..','..r],c..','..r) end end
assert(all==8+7+5)
print('classes tree layout_test ok')
