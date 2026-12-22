-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua: where the class tree screen (view.lua) puts its nodes and lines. Arrows move its
-- focus as it says here. Pure. Numbers in kit units (3840 x 2160). The shape is SB's skill page's (the pause menu's
-- WB_Skill_Master, its trees WB_TreeSkill and the others): one round tree in a ring centred at (CX, CY), the class's
-- emblem in the middle and one branch a skill of the class (burst/skills.lua's Skills.list) growing out of it. Branch
-- c of n points at ANGLE (an odd n) or SIDE (an even n) + (c - 1) * 360 / n degrees (clockwise, 0 to the right): 3
-- skills at 12, 4 and 8 o'clock, 2 at 9 and 3 (a branch straight down would run into SB's key hints). Rows along a branch: 0 the skill itself at R0 from the middle, then PITCH_R further each, 1 to 6 the
-- escalation tier of a node (progress/steps.lua's Steps.tier: an active fills 1 to 6, a passive 2, 4 and 6), 7 its
-- variant once the skill is open. Even rows step ZIG to the branch's left, odd rows to its right, as SB's zigzag
-- branches do. A node's count stands beside it on the outside of its step, where no line goes (label). cols: {{rows={r, ...}}, ...}, rows ascending.
-- The ring and the middle are SB's WB_TreeCircle (a 2574 square SizeBox, read in its class export of 26123051) centred
-- where SB's skill page centres its tree in a 3840 x 2160 capture (1920, 1134); the ring's inside reaches about 940.
local Nodes=require('fight.classes.progress.skill_nodes')
local Steps=require('fight.classes.progress.steps')
local Layout={
    CX=1920,CY=1134,     -- The tree's middle.
    RING=2574,           -- SB's ring, square (WB_TreeCircle's SizeBox).
    ANGLE=-90,SIDE=180,  -- The first branch: straight up, or to the left for an even number of skills.
    R0=250,PITCH_R=86,   -- Row 0's distance from the middle and the rows' pitch outward: row 7 at 852, inside the ring.
    ZIG=64,              -- Even rows this much to the branch's left, odd ones to its right.
    NODE=120,            -- A node's frame, square: SB's 64 px slot at 1920 wide.
    GAP=10,              -- Between a node's frame and its count.
    MIDDLE=300,          -- The emblem's frame in the middle (SB's frame_center), square.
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
-- The angle of branch c of n, degrees.
function Layout.angle(c,n) return (n%2==1 and Layout.ANGLE or Layout.SIDE)+(c-1)*360/n end
-- The centre of row r of column c of n.
function Layout.at(c,r,n)
    local t=math.rad(Layout.angle(c,n))
    local d,z=Layout.R0+r*Layout.PITCH_R,(r%2==0 and -Layout.ZIG or Layout.ZIG)
    -- Out along the branch by d, then z across it (the branch's right is the direction turned 90 degrees clockwise).
    return Layout.CX+d*math.cos(t)-z*math.sin(t),Layout.CY+d*math.sin(t)+z*math.cos(t)
end
-- Where row r of column c of n puts its count: x, y (its middle) and the anchor ax (1: it ends at x, 0: it starts
-- there, 0.5: centred on x), further out on the side the node stepped to: its lines leave it towards the branch's
-- middle line.
function Layout.label(c,r,n)
    local x,y=Layout.at(c,r,n)
    local t=math.rad(Layout.angle(c,n))
    local s=r%2==0 and -1 or 1 -- The side the node stepped to.
    local px,py=-s*math.sin(t),s*math.cos(t) -- The branch's right times s.
    local ax=px>0.3 and 0 or px<-0.3 and 1 or 0.5
    -- Far enough along (px, py) that the count's box clears the node's square: beside it (its x past the node's
    -- edge) or above or below it (its half height, num 30's line of 40, past the edge). Centred, only the latter.
    local edge=Layout.NODE/2+Layout.GAP
    local off=math.abs(py)>0.01 and (edge+20)/math.abs(py) or math.huge
    if ax~=0.5 then off=math.min(off,edge/math.abs(px)) end
    return x+px*off,y+py*off,ax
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
