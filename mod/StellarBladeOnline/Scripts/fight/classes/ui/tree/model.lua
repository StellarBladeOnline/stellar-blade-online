-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/model.lua: what the class tree screen (view.lua) shows and does, over progress/store.lua.
-- Pure. One column a skill of the played class, its rows as layout.lua places them: the skill itself (row 0), its
-- nodes at their tiers, its variant (row 7) once it is open. The store is read at each call, so a step bought
-- elsewhere (sbo class take, the class tree page) shows at the next draw. Select on a closed skill opens it, on a node
-- buys one step, on the variant buys it, then switches it on and off. Nothing in the ARM s after the open: the Select
-- that opened the screen. Its words are the class tree page's (ui/steps_page.lua), in the table w given to panel and
-- select.
-- A node's state: closed or open (row 0), buy (its next step can be bought now), full (every step it sells is
-- bought), locked (the tier, the node before, the XP, the tier unread, a step that comes later, the skill closed),
-- variant_buy, variant_on or variant_off (row 7). count: its label. Given the words w (cols(w)), in the page's words
-- (Page.value, short): a root its skill's steps bought / sold, '' while closed; a node Later when it sells none,
-- Needs <tier> while its tier is above the one read and a step is left, else its steps bought/sold; the variant its
-- price in grade points, then On or Off. Without w, the steps bought/sold and '' for the variant. bought: the skill is open, the node has a step, the variant is bought.
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Steps=require('fight.classes.progress.steps')
local Store=require('fight.classes.progress.store')
local Page=require('fight.classes.ui.steps_page')
local Layout=require('fight.classes.ui.tree.layout')
local Model={ARM=0.3} -- s after open() in which Select buys nothing.

local function sold(node) return node.sold or Steps.STEPS end
local function zeros(id)
    local out={}
    for i in ipairs(Nodes[id].nodes) do out[i]=0 end
    return out
end
-- A skill's steps bought and all it sells.
local function sums(id,bought)
    local sum,all=0,0
    for i,node in ipairs(Nodes[id].nodes) do sum,all=sum+bought[i],all+sold(node) end
    return sum,all
end
-- A node's label in the words w (Page.value's words and checks, short), or its plain steps without w.
local function label(w,id,i,bought,tier)
    local s,b=sold(Nodes[id].nodes[i]),bought and bought[i] or 0
    if not w then return b..'/'..s end
    local x=w.classes.steps
    if s==0 then return x.later end
    if b<s and tier~=false and (tier or 0)<Steps.tier(id,i) then return x.tier:format(w.difficulty[Steps.tier(id,i)]) end
    return b..'/'..s
end
local function node_state(id,i,bought,tier,xp)
    local node=Nodes[id].nodes[i]
    if not bought or sold(node)==0 then return 'locked' end
    if bought[i]>=sold(node) then return 'full' end
    return Steps.why(id,bought,i,tier,xp) and 'locked' or 'buy'
end

-- o: state() (choice.lua's), store (store.lua's), tier() (nil without one, false unread), clock() in seconds.
function Model.new(o)
    local self={}
    local fc,fr,opened=1,0,-math.huge
    local function cols_of(class,p,tier,w)
        local out={}
        for c,id in ipairs(Skills.list(class)) do
            local bought=p.skills[id]
            local col={id=id,rows=Layout.rows(id,bought~=nil),nodes={}}
            local count=''
            if bought then
                local sum,all=sums(id,bought)
                count=w and sum..' / '..all or sum..'/'..all
            end
            col.nodes[0]={kind='root',state=bought and 'open' or 'closed',count=count,bought=bought~=nil}
            for i,node in ipairs(Nodes[id].nodes) do
                col.nodes[Steps.tier(id,i)]={kind='node',i=i,state=node_state(id,i,bought,tier,p.xp),
                    count=label(w,id,i,bought,tier),bought=(bought and bought[i] or 0)>0}
            end
            if bought then
                local v,t=bought.variant,w and w.classes.variants
                col.nodes[Layout.VARIANT]={kind='variant',bought=v~=nil,
                    count=not t and '' or v==nil and t.price:format(Steps.variant_price(id)) or v and t.on or t.off,
                    state=v==nil and 'variant_buy' or v and 'variant_on' or 'variant_off'}
            end
            out[c]=col
        end
        return out
    end
    -- The class, its part of the store, the tier and the columns (labels in the words w, if given); nil without a class
    -- or a file read.
    local function read(w)
        local class=o.state()
        local p=class and o.store.of(class)
        if not p then return nil end
        local tier=o.tier()
        local cols=cols_of(class,p,tier,w)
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
    function self.cols(w) return select(4,read(w)) or {} end
    -- The class played (its emblem in the screen's middle), nil for none.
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
    -- The words for the focus in w: name (the class), title (the skill), line (the node), value, note, xp_label and xp.
    function self.panel(w)
        local class,p,tier,cols=read()
        if not class then return {name='',title='',line='',value='',note='',xp_label='',xp=''} end
        local t=w.classes
        local x,id=t.steps,cols[fc].id
        local n,bought=cols[fc].nodes[fr],p.skills[id]
        local out={name=t.names[class],title=t.tools[id],line='',xp_label=x.xp,
            xp=(tier or 0)<6 and p.xp..' / '..Store.LIMIT or tostring(p.xp)}
        if n.kind=='root' then
            if bought then
                local sum,all=sums(id,bought)
                out.value,out.note=sum..' / '..all,x.opened:format(t.tools[id])
            else
                local price=o.store.open_price(id) or 0
                out.value=x.open:format(price)
                out.note=p.xp<price and Page.why(t,'xp',price-p.xp) or out.value
            end
        elseif n.kind=='node' then
            local i,nodes=n.i,Nodes[id].nodes
            local word=x.kinds[Page.kind(id,nodes[i])]
            out.line=i==#nodes and x.mastery:format(word) or x.node:format(Steps.tier(id,i),word)
            out.value=Page.value(x,id,i,bought or zeros(id),tier,w.difficulty)
            out.note=bought and Page.note(t,id,i,p,tier,w.difficulty) or Page.why(t,'closed')
        else
            local v=t.variants
            out.line=v.names[id]
            local on=bought.variant
            out.value=on==nil and v.price:format(Steps.variant_price(id)) or on and v.on or v.off
            out.note=v.does[id]:format(table.unpack(Steps.says(id)))
        end
        return out
    end
    -- Opens the closed skill, buys one step of the node or buys and switches the variant at the focus: true and what
    -- it says, or false and why, in the words w.
    function self.select(w)
        local class,_,tier,cols=read()
        if not class then return false end
        if o.clock()-opened<Model.ARM then return true,self.panel(w).note end
        local t=w.classes
        local x,id=t.steps,cols[fc].id
        local n=cols[fc].nodes[fr]
        if n.kind=='root' then
            if n.state=='open' then return true,self.panel(w).note end
            local ok,why,k=o.store.buy(class,id)
            if not ok then return false,Page.why(t,why,k) end
            return true,x.opened:format(t.tools[id])
        elseif n.kind=='node' then
            local ok,why,k=o.store.buy(class,id,n.i)
            if not ok then
                if why=='full' then return false,x.all end
                if why=='later' then
                    return false,sold(Nodes[id].nodes[n.i])==0 and x.why_later or x.last_later
                end
                return false,Page.why(t,why,k,w.difficulty)
            end
            return true,Page.note(t,id,n.i,o.store.of(class),tier,w.difficulty)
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
