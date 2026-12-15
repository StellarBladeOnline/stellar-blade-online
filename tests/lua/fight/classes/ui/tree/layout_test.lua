-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua, pure: the rows a skill has (the root, its nodes at their tiers, its variant once
-- open), where a node stands (round the middle, one branch a skill, inside SB's ring), where its count stands (clear
-- of its branch's lines and of every node), the lines between the rows of a column and the moves of the focus.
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
assert(near(x,1920-64) and near(y,1134-250),x..' '..y) -- Up, even row to the branch's left.
x,y=Layout.at(1,1,1)
assert(near(x,1920+64) and near(y,1134-336),x..' '..y)
local Skills=require('fight.classes.burst.skills')
local MAX=0
for class in pairs(Skills.OF) do MAX=math.max(MAX,#Skills.list(class)) end
assert(MAX==3,MAX)
assert(Layout.angle(1,3)==-90 and Layout.angle(2,3)==30 and Layout.angle(3,3)==150 and Layout.angle(1,2)==180
    and Layout.angle(2,2)==360)
x,y=Layout.at(2,0,2); assert(near(x,1920+250) and near(y,1134-64),x..' '..y) -- Right: its left is screen up.
for _,n in ipairs({2,3}) do for c=1,n do for r=0,7 do
    x,y=Layout.at(c,r,n)
    local h=Layout.NODE/2
    local d=math.sqrt((x-1920)^2+(y-1134)^2)
    assert(d+h<=940 and d-h>=Layout.MIDDLE/2,c..' '..r..': '..d) -- Inside SB's ring, clear of the emblem.
    assert(y-h>=200 and y+h<=2000,c..' '..r..': '..y) -- Clear of the tabs and the key hints.
end end end
-- Nodes never touch: every two of a class's tree are a node and a margin apart.
for _,n in ipairs({2,3}) do for c=1,n do for r=0,7 do for c2=1,n do for r2=0,7 do
    if c~=c2 or r~=r2 then
        local ax,ay=Layout.at(c,r,n); local bx,by=Layout.at(c2,r2,n)
        assert(math.sqrt((ax-bx)^2+(ay-by)^2)>=Layout.NODE+20,n..': '..c..' '..r..' / '..c2..' '..r2)
    end
end end end end end
-- lines
local function col(id,open) return {rows=Layout.rows(id,open)} end
assert(#Layout.lines({col('heal_pulse',false)})==6)
assert(#Layout.lines({col('heal_pulse',true)})==7)
local ls=Layout.lines({col('second_wind',false)})
assert(#ls==3 and ls[1].from==0 and ls[1].to==2 and ls[3].from==4 and ls[3].to==6)
ls=Layout.lines({col('heal_pulse',false)})
local l=ls[1]
assert(l.c==1 and l.from==0 and l.to==1 and near(l.x,1920-64) and near(l.y,1134-250))
assert(near(l.len,math.sqrt(128^2+86^2)) and near(l.angle,math.deg(math.atan(-86,128))),l.len..' '..l.angle)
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
-- counts: beside the node, further out on the side it stepped to; a count of LABEL_W units ('10 / 10' in num 30) crosses no
-- line of its branch, touches no node and stays on screen, for every row a skill can have
local LABEL_W,LABEL_H=160,40
local function inside(px,py,x0,y0,x1,y1) return px>=x0 and px<=x1 and py>=y0 and py<=y1 end
for _,n in ipairs({2,3}) do
    local all_lines={}
    for _,rows in ipairs({{0,1,2,3,4,5,6,7},{0,2,4,6,7}}) do
        local cs={}
        for c=1,n do cs[c]={rows=rows} end
        for _,ln in ipairs(Layout.lines(cs)) do all_lines[#all_lines+1]=ln end
    end
    for cc=1,n do for rr=0,7 do
        local lx,ly,ax=Layout.label(cc,rr,n)
        assert(ax==0 or ax==1 or ax==0.5)
        local x0=lx-LABEL_W*ax
        local x1,y0,y1=x0+LABEL_W,ly-LABEL_H/2,ly+LABEL_H/2
        assert(x0>=0 and x1<=3840,cc..' '..rr..': '..x0..'..'..x1)
        for _,ln in ipairs(all_lines) do
            if ln.c==cc then
                local fx,fy=Layout.at(ln.c,ln.from,n)
                local tx,ty=Layout.at(ln.c,ln.to,n)
                local steps=math.ceil(ln.len/5)
                for k=0,steps do
                    local px,py=fx+(tx-fx)*k/steps,fy+(ty-fy)*k/steps
                    assert(not inside(px,py,x0,y0,x1,y1),n..': '..cc..' '..rr..': line '..ln.from..'-'..ln.to)
                end
            end
        end
        local h=Layout.NODE/2
        for c2=1,n do for r2=0,7 do
            local qx,qy=Layout.at(c2,r2,n)
            assert(x1<qx-h or x0>qx+h or y1<qy-h or y0>qy+h,n..': '..cc..' '..rr..': node '..c2..' '..r2)
        end end
    end end
end
-- first
local c,r=Layout.first(cols); assert(c==1 and r==0)
print('classes tree layout_test ok')
