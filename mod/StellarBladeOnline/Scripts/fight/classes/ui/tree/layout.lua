-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/layout.lua: where the class tree screen (view.lua) puts its lanes and how the arrows move its
-- focus. Pure. Numbers in kit units (3840 x 2160). One lane a skill of the class (burst/skills.lua's Skills.list), from
-- left to right: row 0 the skill itself, rows 1 to 6 its nodes (a passive has three), row 7 its variant once the skill
-- is open. Every lane is the same: a kit group of WIDTH by HEIGHT that lane() places.
local Nodes=require('fight.classes.progress.skill_nodes')
local Layout={
    LEFT=160,TOP=452,BOTTOM=1942,WIDTH=2580,HEIGHT=470,
    ROOT_X=270,NODE_X=760,STEP=270,VARIANT_X=2410, -- The middles of the rows in a lane,
    Y=182,                                         -- and their height.
    NODES=6,ROWS=8,
}
Layout.VARIANT=Layout.ROWS-1

-- The present rows of a skill, ascending.
function Layout.rows(id,open)
    local out={0}
    for i in ipairs(Nodes[id].nodes) do out[#out+1]=i end
    if open then out[#out+1]=Layout.VARIANT end
    return out
end
-- The middle of row r in its lane.
function Layout.x(r)
    return r==0 and Layout.ROOT_X or r==Layout.VARIANT and Layout.VARIANT_X or Layout.NODE_X+(r-1)*Layout.STEP
end
-- The top of lane c of n on the screen and of the space it stands in.
function Layout.lane(c,n)
    local h=(Layout.BOTTOM-Layout.TOP)/n
    local top=Layout.TOP+(c-1)*h
    return math.floor(top+(h-Layout.HEIGHT)/2),math.floor(top)
end
-- The present row of rows nearest r, the lower one on a tie.
function Layout.nearest(rows,r)
    local best=rows[1]
    for _,x in ipairs(rows) do if math.abs(x-r)<math.abs(best-r) then best=x end end
    return best
end
-- The focus after an arrow: left and right to the next present row of the lane, up and down to the neighbouring lane at
-- its present row nearest r. None past the ends: the same c, r. cols: {{rows={r, ...}}, ...}, rows ascending.
function Layout.move(cols,c,r,dir)
    if dir=='left' or dir=='right' then
        local rows=cols[c].rows
        for k,x in ipairs(rows) do
            if x==r then return c,rows[k+(dir=='right' and 1 or -1)] or r end
        end
        return c,r
    end
    local to=c+(dir=='down' and 1 or dir=='up' and -1 or 0)
    if not cols[to] then return c,r end
    return to,Layout.nearest(cols[to].rows,r)
end
-- The focus at an open: the first skill.
function Layout.first() return 1,0 end
return Layout
