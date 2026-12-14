-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree_page.lua: the class tree page (export class_tree_page), under the class page on the SBO menu's
-- Modes tab (ui/kit/hub_help.lua says its shape). No title without a class. Rows: the class with its level and free
-- points, its XP, Reset points, the three branches with their four nodes. Left and right say what a node does. Select
-- says it too, with why the node cannot be taken or what it costs: a second Select within CONFIRM s takes it. Reset
-- asks for a second Select within RESET s. While the progress file cannot be read there is one row that says so.
-- Words: the tree, nodes and says tables in the classes table of ui/text/.
local Nodes=require('fight.classes.progress.nodes')
local Progress=require('fight.classes.progress.progress')
local Notes=require('fight.classes.ui.notes')
local Class=require('fight.classes.ui.page')
local Page={CONFIRM=10,RESET=3}
-- The words for a refusal of progress.lua, in t (the classes table): the tree's own, else the class page's.
function Page.why(t,why,n) return Class.why(t.tree['why_'..why] and t.tree or t,why,n) end
-- Two sentences in one line. No space after a Chinese or Japanese full stop.
local function join(a,b) return a..(a:sub(-3)=='。' and '' or ' ')..b end
-- o: state() (choice.lua's); progress (progress.lua's); tier() escalation's, nil while closed, false while it cannot
-- be told; clock() in seconds.
function Page.new(o)
    local self={}
    local asked,at=nil,0 -- The row whose next Select does it, and since when.
    local function again(id,within)
        local now=o.clock()
        local yes=asked==id and now-at<=within
        asked,at=not yes and id or nil,now
        return yes
    end
    function self.title(w) if o.state() then return w.classes.tree.title end end
    function self.rows(w)
        local t,class=w.classes,(o.state())
        if not class then return {} end
        local x,rows,p,tier=t.tree,{},o.progress.of(class),o.tier()
        local function add(id,label,value,note,select)
            local function say() return true,note end
            rows[#rows+1]={id=id,label=label,value=value,step=say,select=select or say}
        end
        if not p then
            add('unread',x.unread,'',x['why_'..o.progress.state()])
            return rows
        end
        add('level',x.head:format(t.names[class],p.level),x.points:format(p.points),x.how)
        local cap=Progress.cap(tier or nil)
        local full=p.level>=Progress.TOP or tier~=false and p.level>=cap
        add('xp',x.xp,full and x.top or p.xp..' / '..Progress.total(p.level+1),
            tier==false and x.why_unread or x.how_xp:format(cap))
        -- Above the nodes and their first heading: no list that scrolls brings it under a mouse that takes a node.
        add('reset',x.reset,'',x.free,function()
            if not again('reset',Page.RESET) then return true,x.confirm_reset end
            local ok,why,s=o.progress.reset(class)
            if not ok then return false,Page.why(t,why,s) end
            return true,x.done_reset
        end)
        for b,branch in ipairs(Nodes.LIST[class]) do
            rows[#rows+1]={id='h_'..b,head=true,label=t.tools[branch.tool] or x.both}
            for n,node in ipairs(branch) do
                local need,does=Nodes.TIER[n] or 0,Notes.of(t,class,b,n)
                add(node.id,t.nodes[node.id],n<=p.tree[b] and x.taken or (tier or 0)<need and x.tier:format(need)
                        or x.cost:format(n),does,function()
                    local why,missing=o.progress.why(class,b,n)
                    if why=='taken' then return true,does end
                    if why then return false,join(does,Page.why(t,why,missing)) end
                    if not again(node.id,Page.CONFIRM) then return true,join(does,x.confirm:format(n)) end
                    local ok,no=o.progress.take(class,b,n)
                    if not ok then return false,Page.why(t,no) end
                    return true,x.took:format(t.nodes[node.id],o.progress.of(class).points)
                end)
            end
        end
        return rows
    end
    return self
end
return Page
