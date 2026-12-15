-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua, pure: the rows a skill has (the root, its nodes at their tiers, its variant once
-- open), where a node stands (8 columns fit the tree's area), the lines between the rows of a column and the moves of
-- the focus by arrows.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Layout=require('fight.classes.ui.tree.layout')
local function list(t) return table.concat(t,',') end
local function near(a,b) return math.abs(a-b)<0.01 end
-- rows
assert(list(Layout.rows('heal_pulse',false))=='0,1,2,3,4,5,6',list(Layout.rows('heal_pulse',false)))
assert(list(Layout.rows('heal_pulse',true))=='0,1,2,3,4,5,6,7')
assert(list(Layout.rows('second_wind',true))=='0,2,4,6,7')
assert(list(Layout.rows('second_wind',false))=='0,2,4,6')
-- at
local x,y=Layout.at(1,0,1)
assert(x==1320-36 and y==1800,x..' '..y)
x=Layout.at(1,0,8); assert(x==269,x)
x=Layout.at(1,1,8); assert(x==341,x)
for c=1,8 do for r=0,7 do
    x,y=Layout.at(c,r,8)
    local h=Layout.NODE/2
    assert(x-h>=160 and x+h<=2480 and y-h>=200 and y+h<=2000,c..' '..r..': '..x..' '..y)
end end
-- lines
local function col(id,open) return {rows=Layout.rows(id,open)} end
assert(#Layout.lines({col('heal_pulse',false)})==6)
assert(#Layout.lines({col('heal_pulse',true)})==7)
local ls=Layout.lines({col('second_wind',false)})
assert(#ls==3 and ls[1].from==0 and ls[1].to==2 and ls[3].from==4 and ls[3].to==6)
ls=Layout.lines({col('heal_pulse',false)})
local l=ls[1]
assert(l.c==1 and l.from==0 and l.to==1 and l.x==1284 and l.y==1800)
assert(near(l.len,math.sqrt(72^2+210^2)) and near(l.angle,math.deg(math.atan(-210,72))),l.len..' '..l.angle)
ls=Layout.lines({col('heal_pulse',true),col('second_wind',false)})
assert(#ls==10 and ls[8].c==2)
-- move
local cols={col('heal_pulse',true),col('vital_strike',false),col('second_wind',true)}
local function move(c,r,dir) local c2,r2=Layout.move(cols,c,r,dir) return c2..','..r2 end
assert(move(1,0,'up')=='1,1')
assert(move(2,6,'up')=='2,6') -- A closed skill has no row 7.
assert(move(1,7,'up')=='1,7')
assert(move(1,0,'down')=='1,0')
assert(move(3,2,'up')=='3,4' and move(3,4,'down')=='3,2')
assert(move(2,3,'right')=='3,2') -- A tie between 2 and 4: the lower.
assert(move(1,7,'right')=='2,6')
assert(move(2,6,'right')=='3,6' and move(3,7,'left')=='2,6')
assert(move(1,3,'left')=='1,3')
assert(move(3,3,'right')=='3,3')
assert(move(1,3,'none')=='1,3')
-- every node can be reached from the first with arrows alone
local seen,todo={},{{Layout.first(cols)}}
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
-- first
local c,r=Layout.first(cols); assert(c==1 and r==0)
print('classes tree layout_test ok')
