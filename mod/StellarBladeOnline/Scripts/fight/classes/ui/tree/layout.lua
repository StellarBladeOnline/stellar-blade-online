-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua: where the class tree screen (view.lua) puts its lanes and how the arrows move its
-- focus. Pure. Numbers in kit units (3840 x 2160). A class has two pages, its active skills and its passive ones. Column
-- c of the focus is a skill (burst/skills.lua's Skills.ALL), page() and lane() say where it stands. From left to right:
-- row 0 the skill itself, rows 1 to 6 its nodes (a passive has three), row 7 its variant once the skill is open. A skill
-- that is not in the game yet has row 0 alone. Every lane is the same: a kit group of WIDTH by HEIGHT.
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Layout={
    LEFT=160,TOP=512,BOTTOM=1942,WIDTH=2580,HEIGHT=357,
    ROOT_X=270,NODE_X=760,STEP=270,VARIANT_X=2410, -- The middles of the rows in a lane,
    Y=150,                                         -- and their height.
    NODES=6,ROWS=8,LANES=Skills.SIDE,
}
Layout.VARIANT=Layout.ROWS-1

-- The present rows of a skill, ascending.
function Layout.rows(id,open)
    local out={0}
    for i in ipairs(Nodes[id] and Nodes[id].nodes or {}) do out[#out+1]=i end
    if open then out[#out+1]=Layout.VARIANT end
    return out
end
-- The middle of row r in its lane.
function Layout.x(r)
    return r==0 and Layout.ROOT_X or r==Layout.VARIANT and Layout.VARIANT_X or Layout.NODE_X+(r-1)*Layout.STEP
end
-- The page of column c, 1 or 2, its lane there and the top of a lane on the screen.
function Layout.page(c) return (c-1)//Layout.LANES+1 end
function Layout.lane(c) return (c-1)%Layout.LANES+1 end
function Layout.top(lane) return Layout.TOP+(lane-1)*((Layout.BOTTOM-Layout.TOP)//Layout.LANES) end
-- The present row of rows nearest r, the lower one on a tie.
function Layout.nearest(rows,r)
    local best=rows[1]
    for _,x in ipairs(rows) do if math.abs(x-r)<math.abs(best-r) then best=x end end
    return best
end
-- The focus after an arrow: left and right to the next present row of the lane, up and down to the neighbouring lane at
-- its present row nearest r, from the last lane of a page to the first of the next. page: the same lane of the other page.
-- None past the ends: the same c, r. cols: {{rows={r, ...}}, ...}, rows ascending.
function Layout.move(cols,c,r,dir)
    if dir=='left' or dir=='right' then
        local rows=cols[c].rows
        for k,x in ipairs(rows) do
            if x==r then return c,rows[k+(dir=='right' and 1 or -1)] or r end
        end
        return c,r
    end
    local to=dir=='page' and (c-1+Layout.LANES)%#cols+1 or c+(dir=='down' and 1 or dir=='up' and -1 or 0)
    if not cols[to] then return c,r end
    return to,Layout.nearest(cols[to].rows,r)
end
-- The focus at an open: the first skill.
function Layout.first() return 1,0 end
return Layout
