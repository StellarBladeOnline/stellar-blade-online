-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua: where the class tree screen (view.lua) puts its nodes and lines. Arrows move its
-- focus as it says here. Pure. Numbers in kit units (3840 x 2160). The shape is SB's skill tree's (the pause menu's
-- skill page, WB_Skill_Master): nodes in rows growing upward, a zigzag between two rows, spaced so 3 columns (the
-- most skills a class has) and their labels fit the tree's area (160, 200, 2320, 1800). A node's label stands beside
-- it on the side no line of its column leaves to (label). One column a skill of the class (burst/skills.lua's Skills.list). Rows: 0 the
-- skill itself, 1 to 6 the escalation tier of a node (progress/steps.lua's Steps.tier: an active fills 1 to 6, a
-- passive 2, 4 and 6), 7 its variant once the skill is open. cols: {{rows={r, ...}}, ...}, rows ascending.
local Nodes=require('fight.classes.progress.skill_nodes')
local Steps=require('fight.classes.progress.steps')
local Layout={
    Y0=1800,PITCH_Y=210, -- Row 0's centre and the rows' pitch, upward.
    CX=1320,PITCH_X=600, -- The columns' centre and pitch: a label of 420 units (21 columns of num 30, about 20
                         -- units each) clears the next column.
    ZIG=36,              -- Even rows this much to the left, odd ones to the right.
    NODE=150,            -- A node's frame, square.
    GAP=16,              -- Between a node's frame and its label.
    ROWS=8,
}
Layout.VARIANT=Layout.ROWS-1

-- The present rows of a skill, ascending.
function Layout.rows(id,open)
    local out={0}
    for i in ipairs(Nodes[id].nodes) do out[#out+1]=Steps.tier(id,i) end
    if open then out[#out+1]=Layout.VARIANT end
    return out
end
-- The centre of row r of column c of n.
function Layout.at(c,r,n)
    return Layout.CX+(c-(n+1)/2)*Layout.PITCH_X+(r%2==0 and -Layout.ZIG or Layout.ZIG),Layout.Y0-r*Layout.PITCH_Y
end
-- Where row r of column c of n puts its label: x, y (its middle) and the label's anchor ax (1: it ends at x, 0: it starts
-- there). Lines leave an even row to the right and an odd row to the left, so the label goes on the other side.
function Layout.label(c,r,n)
    local x,y=Layout.at(c,r,n)
    local off=Layout.NODE/2+Layout.GAP
    if r%2==0 then return x-off,y,1 end
    return x+off,y,0
end
-- One line a pair of neighbouring present rows of a column: x, y the lower node's centre, len and angle (degrees,
-- clockwise with y down) to the upper one's.
function Layout.lines(cols)
    local out,n={},#cols
    for c,col in ipairs(cols) do
        for k=1,#col.rows-1 do
            local from,to=col.rows[k],col.rows[k+1]
            local x,y=Layout.at(c,from,n)
            local x2,y2=Layout.at(c,to,n)
            out[#out+1]={c=c,from=from,to=to,x=x,y=y,len=math.sqrt((x2-x)^2+(y2-y)^2),
                angle=math.deg(math.atan(y2-y,x2-x))}
        end
    end
    return out
end
-- The present row of rows nearest r, the lower one on a tie.
function Layout.nearest(rows,r)
    local best=rows[1]
    for _,x in ipairs(rows) do if math.abs(x-r)<math.abs(best-r) then best=x end end
    return best
end
-- The focus after an arrow: up and down to the next present row of the column, left and right to the neighbouring
-- column at its present row nearest r. None past the ends: the same c, r.
function Layout.move(cols,c,r,dir)
    local rows=cols[c].rows
    if dir=='up' or dir=='down' then
        for k,x in ipairs(rows) do
            if x==r then
                local to=rows[k+(dir=='up' and 1 or -1)]
                return c,to or r
            end
        end
        return c,r
    end
    local to=c+(dir=='right' and 1 or dir=='left' and -1 or 0)
    if not cols[to] then return c,r end
    return to,Layout.nearest(cols[to].rows,r)
end
-- The focus at an open: the first column's root.
function Layout.first() return 1,0 end
return Layout
