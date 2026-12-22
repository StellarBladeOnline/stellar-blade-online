-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/model.lua: what the class tree screen (view.lua) shows and does, over progress/store.lua.
-- Pure. One column a skill of the played class, the 4 active ones first, its rows as layout.lua places them: the skill
-- itself (row 0), its nodes, its variant (row 7) once it is open. The store is read at each call, so a step bought
-- elsewhere (sbo class take, the class tree page) shows at the next draw. Select on a closed skill opens it, on a node
-- buys one step, on the variant buys it, then switches it on and off. Nothing in the ARM s after the open: the Select
-- that opened the screen. Its words are the class tree page's (ui/steps_page.lua), in the table w given to panel and
-- select.
-- A node's state: closed, open or unbuilt (row 0; unbuilt: the skill is not in the game yet and has no other row), buy
-- (its next step can be bought now), xp (only the XP is missing), full (every step it sells is bought), locked (the
-- tier's cap, the tier unread, a step that comes later, the skill closed),
-- variant_buy, variant_on or variant_off (row 7). Row 0 has sum and all, the skill's steps bought and those it sells,
-- and price, what a closed one costs to open. A node has
-- n, its steps bought, cap, those the tier lets it have, sold, those it has in all, and icon, its kind.
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Steps=require('fight.classes.progress.steps')
local Store=require('fight.classes.progress.store')
local Page=require('fight.classes.ui.steps_page')
local Layout=require('fight.classes.ui.tree.layout')
local Model={ARM=0.3,TIERS=6} -- ARM: s after open() in which Select buys nothing.

local function sold(node) return node.sold or Steps.STEPS end
local function zeros(id)
    local out={}
    for i in ipairs(Nodes[id].nodes) do out[i]=0 end
    return out
end
-- A skill's steps bought (nil: a closed skill) and all it sells.
function Model.sums(id,bought)
    local sum,all=0,0
    bought=bought or zeros(id)
    for i,node in ipairs(Nodes[id].nodes) do sum,all=sum+bought[i],all+sold(node) end
    return sum,all
end
local function node_state(id,i,bought,tier,xp)
    local node=Nodes[id].nodes[i]
    if not bought or sold(node)==0 then return 'locked' end
    if bought[i]>=sold(node) then return 'full' end
    local why=Steps.why(id,bought,i,tier,xp)
    return not why and 'buy' or why=='xp' and 'xp' or 'locked'
end
-- A price without the full stop its sentence has on the class tree page.
local function bare(s) return (s:gsub('%.$',''):gsub('。$','')) end

-- o: state() (choice.lua's), store (store.lua's), tier() (nil without one, false unread), clock() in seconds.
function Model.new(o)
    local self={}
    local fc,fr,opened=1,0,-math.huge
    local function cols_of(class,p,tier)
        local out={}
        for c,id in ipairs(Skills.ALL[class]) do
            local bought,built=p.skills[id],Skills.built(id)
            local col={id=id,rows=Layout.rows(id,bought~=nil),nodes={}}
            if built then
                local sum,all=Model.sums(id,bought)
                col.nodes[0]={kind='root',state=bought and 'open' or 'closed',sum=sum,all=all,
                    price=not bought and o.store.open_price(id) or nil}
            else col.nodes[0]={kind='root',state='unbuilt'} end
            for i,node in ipairs(built and Nodes[id].nodes or {}) do
                col.nodes[i]={kind='node',i=i,state=node_state(id,i,bought,tier,p.xp),icon=Page.kind(id,node),
                    n=bought and bought[i] or 0,sold=sold(node),cap=bought and math.min(Steps.cap(tier),sold(node)) or 0}
            end
            if bought then
                local v=bought.variant
                col.nodes[Layout.VARIANT]={kind='variant',
                    state=v==nil and 'variant_buy' or v and 'variant_on' or 'variant_off'}
            end
            out[c]=col
        end
        return out
    end
    -- The class, its part of the store, the tier and the columns; nil without a class or a file read.
    local function read()
        local class=o.state()
        local p=class and o.store.of(class)
        if not p then return nil end
        local tier=o.tier()
        local cols=cols_of(class,p,tier)
        if not cols[fc] then fc=#cols end
        if not cols[fc].nodes[fr] then fr=Layout.nearest(cols[fc].rows,fr) end
        return class,p,tier,cols
    end
    -- True, or false and why: class (none) or the store's state (its file does not read).
    function self.open()
        local class=o.state()
        if not class then return false,'class' end
        if not o.store.of(class) then return false,o.store.state() end
        fc,fr=Layout.first()
        opened=o.clock()
        return true
    end
    function self.cols() return select(4,read()) or {} end
    -- The class played, nil for none.
    function self.class() return o.state() end
    function self.focus()
        read()
        return fc,fr
    end
    function self.move(dir)
        local _,_,_,cols=read()
        if cols then fc,fr=Layout.move(cols,fc,fr,dir) end
    end
    -- The mouse's focus: false when no node is there.
    function self.point(c,r)
        local _,_,_,cols=read()
        if not (cols and cols[c] and cols[c].nodes[r]) then return false end
        fc,fr=c,r
        return true
    end
    -- The top of the screen in the words w: the class (id, pair, name, role), its XP (xp, and part, its share of what a
    -- class can hold; nil from tier 6 on) and the tiers {{name, cap (its steps of a node), on (the tier now), open}}.
    -- nil without a class or a file read.
    function self.head(w)
        local class,p,tier=read()
        if not class then return nil end
        local t=w.classes
        local pair=Classes.BY[class].pair
        local limit=(tier or 0)<Model.TIERS
        local out={id=class,pair=pair,name=t.names[class],role=t.pairs[pair],xp_label=t.steps.xp,
            xp=limit and p.xp..' / '..Store.LIMIT or tostring(p.xp),part=limit and math.min(1,p.xp/Store.LIMIT) or nil,
            tiers={}}
        for i=1,Model.TIERS do
            out.tiers[i]={name=w.difficulty[i],cap=Steps.cap(i)..' / '..Steps.STEPS,on=i==tier,open=i<=(tier or 0)}
        end
        return out
    end
    -- The panel for the focus in the words w: icon {folder, name}, kicker (a line over the title), title, count, n, cap
    -- and sold (a node's steps: its bar), text (what it does), now and next (a node's number before and after its next
    -- step), price, act (the button's word, nil: none), off (it refuses now) and why (it does, or nil).
    function self.panel(w)
        local class,p,tier,cols=read()
        if not class then return nil end
        local t=w.classes
        local x,words,id=t.steps,t.choice,cols[fc].id
        local n,bought,name=cols[fc].nodes[fr],p.skills[id],t.tools[id]
        if n.kind=='root' then
            local out={icon={'icons',id},title=name,count='',text=t.about[id],
                kicker=Layout.page(fc)==1 and words.active or words.passive}
            if n.state=='unbuilt' then out.why=words.unbuilt return out end
            if bought then
                local sum,all=Model.sums(id,bought)
                out.count=sum..' / '..all
                return out
            end
            local price=n.price or 0
            out.price,out.act,out.off=bare(x.price:format(price)),words.open,p.xp<price
            if out.off then out.why=Page.why(t,'xp',price-p.xp) end
            return out
        elseif n.kind=='variant' then
            local v,on=t.variants,bought.variant
            return {icon={'variants',id},kicker=words.variant:format(name),title=v.names[id],
                count=on==nil and '' or on and v.on or v.off,text=v.does[id]:format(table.unpack(Steps.says(id))),
                price=on==nil and v.price:format(Steps.variant_price(id)) or nil,
                act=on==nil and words.buy or on and words.turn_off or words.turn_on}
        end
        local i,nodes=n.i,Nodes[id].nodes
        local out={icon={'kinds',n.icon},kicker=i==#nodes and x.mastery:format(name) or name,title=Page.word(x,id,i),
            n=n.n,cap=n.cap,sold=n.sold,count=n.sold>0 and n.n..' / '..n.sold or x.later,text=Page.does(t,id,i)}
        if n.sold==0 then return out end -- Its text says why.
        out.act=t.screen.buy
        local why,k=nil,nil
        if not bought then why='closed' else why,k=Steps.why(id,bought,i,tier,p.xp) end
        out.off=why~=nil
        if n.n<n.sold then
            local now,next_=Page.gives(t,id,bought or zeros(id),i)
            if not now then now,next_=x.percent:format(n.n),x.percent:format(n.n+1) end -- A filler: 1 % a step.
            out.now,out.next,out.price=now,next_,bare(x.price:format(Steps.price(id,i,n.n+1)))
        end
        if why=='full' or why=='later' then
            out.act,out.why=nil,Nodes[id].nodes[i].sold and x.last_later or x.all
        elseif why then out.why=Page.why(t,why,k,w.difficulty) end
        return out
    end
    -- Opens the closed skill, buys one step of the node or buys and switches the variant at the focus: true and what
    -- it says (nil: the panel shows it), or false and why, in the words w.
    function self.select(w)
        local class,_,_,cols=read()
        if not class then return false end
        if o.clock()-opened<Model.ARM then return true end
        local t=w.classes
        local x,id=t.steps,cols[fc].id
        local n=cols[fc].nodes[fr]
        if n.kind=='root' then
            if n.state=='open' then return true end
            if n.state=='unbuilt' then return false,t.choice.unbuilt end
            local ok,why,k=o.store.buy(class,id)
            if not ok then return false,Page.why(t,why,k) end
            return true,x.opened:format(t.tools[id])
        elseif n.kind=='node' then
            local ok,why,k=o.store.buy(class,id,n.i)
            if ok then return true end
            if why=='full' then return false,x.all end
            if why=='later' then return false,n.sold==0 and x.why_later or x.last_later end
            return false,Page.why(t,why,k,w.difficulty)
        end
        local v=t.variants
        local want=n.state=='variant_buy' and 'buy' or n.state=='variant_on' and 'off' or 'on'
        local ok,why,k=o.store.variant(class,id,want)
        if not ok then return false,Page.why(t,why,k) end
        return true,(want=='off' and v.now_off or v.now_on):format(v.names[id])
    end
    return self
end
return Model
