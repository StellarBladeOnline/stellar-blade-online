-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/choice/model.lua: what Lieutenant Aria's class screen (view.lua) shows and what its keys do, pure.
-- Two columns: the 8 classes in their 4 pairs (list) and the buttons (act). Up and down move in a column, right and
-- Select on a class go to the buttons, left goes back. LB and RB (Q and E) go to the first class of the pair before or
-- after. The buttons: Choose picks the class in focus (on the class played: No class, which drops it, or Chosen on the
-- Online save, where a class once picked stays picked), Class tree opens the tree and Respec clears it (respec.lua).
-- Those two are for the class played alone. Respec asks: a second Select runs it, unless the focus or the price moved.
-- Words: ui/text's classes table.
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Store=require('fight.classes.progress.store')
local Page=require('fight.classes.ui.page')
local StepsPage=require('fight.classes.ui.steps_page')
local Tree=require('fight.classes.ui.tree.model')
local Art=require('fight.classes.ui.art')
local Model={PAIR=2,ACTS=3} -- Classes a pair, buttons.
-- o: words(), state() the class played or nil and why, pick(id) (nil: none), store (progress/store.lua's), tier()
-- (story.escalation's), points() the wallet or nil, price() the respec's price (0: free) and the XP back or nil,
-- respec() classes.respec's, tree() opens the class tree (ok, why), online() whether the save is the Online save.
function Model.new(o)
    local self={}
    local row,col,act,asked=1,'list',1,nil -- asked: the price the respec was asked at.
    local LIST=Classes.LIST
    local function mine() return o.state()==LIST[row].id end
    local function to(c,n)
        asked=nil
        if c=='act' then col,act=c,n else col,row=c,n or row end
    end
    local function buttons(w)
        local t,own=w.classes,mine()
        local tr,online=t.trainer,o.online()
        local price
        if own then price=o.price() end
        return {{id='pick',label=not own and t.choice.choose or online and t.chosen or t.none,off=own and online},
            {id='tree',label=t.steps.title,off=not own},
            {id='respec',label=tr.respec_head,off=not price,value=not own and '' or not price and tr.nothing
                or price==0 and tr.free or tr.price:format(price)}}
    end
    -- Each opening: on the class played.
    function self.open()
        local id=o.state()
        to('list',1)
        for i,c in ipairs(LIST) do if c.id==id then row=i end end
    end
    function self.move(word)
        if word=='left' then return to('list') end
        if word=='right' then if col=='list' then to('act',mine() and 2 or 1) end return end
        local step=word=='up' and -1 or 1
        if col=='list' then return to('list',(row-1+step)%#LIST+1) end
        to('act',math.max(1,math.min(Model.ACTS,act+step)))
    end
    -- The first class of the pair before (-1) or after (1).
    function self.step(dir)
        to('list',((row-1)//Model.PAIR+dir)%(#LIST//Model.PAIR)*Model.PAIR+1)
    end
    -- The mouse on a class ('row') or a button ('act'): it takes the focus.
    function self.point(what,n)
        if what=='act' and col=='act' and act==n then return end -- The respec's first Select stays.
        to(what=='row' and 'list' or 'act',n)
    end
    local function respec(t)
        local tr=t.trainer
        local price,back=o.price()
        if not price then return false,t.why_nothing end
        local free=price==0
        if asked~=price then
            asked=price
            local name=t.names[LIST[row].id]
            return true,free and tr.confirm_free:format(name,back) or tr.confirm:format(name,price,back)
        end
        asked=nil
        local ok,why,n=o.respec()
        if ok then return true,free and tr.done_free:format(n) or tr.done:format(n,why) end
        if why=='asked' then return true end -- Online: online/record.lua says it as a notice, then the answer.
        return false,Page.why(t,why,n)
    end
    -- Select: ok, what to say (nil: nothing), and 'tree' once the class tree opened.
    function self.select()
        local t,own,id=o.words().classes,mine(),LIST[row].id
        if col=='list' then self.move('right') return true end
        if act==1 then
            if own and o.online() then return false end
            local want=not own and id or nil
            local ok,why,n=o.pick(want)
            if ok then return true,want and t.server.picked:format(t.names[id]) or t.note_none end
            if why=='asked' then return true end
            return false,Page.why(t,why,n)
        end
        if not own then return false,t.why_none end
        if act==3 then return respec(t) end
        local ok,why=o.tree()
        if not ok then return false,StepsPage.screen_why(t,why) end
        return true,nil,'tree'
    end
    -- What view.lua draws, in the words w.
    function self.view(w)
        local t=w.classes
        local class,own=LIST[row],o.state()
        local have=o.points()
        local v={title=t.title,foot=t.choice.foot,wallet=have and t.trainer.price:format(have) or '',row=row,col=col,
            rows={},pairs={},acts=buttons(w),tiles={},skills={},id=class.id,pair=class.pair,role=t.pairs[class.pair],
            name=t.names[class.id],note=t.notes[class.id]}
        for i,c in ipairs(LIST) do
            v.rows[i]={id=c.id,pair=c.pair,name=t.names[c.id],value=c.id==own and t.chosen or ''}
            if i%Model.PAIR==1 then v.pairs[#v.pairs+1]={id=c.pair,name=t.pairs[c.pair]} end
        end
        for i,a in ipairs(v.acts) do a.focus=col=='act' and act==i end
        local p=o.store.of(class.id)
        for side,name in ipairs({t.choice.active,t.choice.passive}) do v.skills[side]={name=name,sum=0,all=0} end
        for i,id in ipairs(Skills.ALL[class.id]) do
            local built=Skills.built(id)
            v.tiles[i]={icon=id,name=t.tools[id],built=built}
            if built then
                local s=v.skills[i<=Skills.SIDE and 1 or 2]
                local sum,all=Tree.sums(id,p and p.skills[id])
                s.sum,s.all=s.sum+sum,s.all+all
            else v.unbuilt=t.choice.unbuilt end
        end
        for _,s in ipairs(v.skills) do -- No skill of that side in the game yet: words for the numbers.
            s.value,s.part=s.all>0 and s.sum..' / '..s.all or t.choice.unbuilt,s.all>0 and s.sum/s.all or 0
        end
        if Classes.dresses(class.id) then v.dressing={icon=Art.DRESSING,name=t.field_dressing,about=t.about.field_dressing} end
        v.yours={label=t.choice.yours,name=own and t.names[own] or t.none,note=own and '' or t.why_none}
        local xp=own and o.store.of(own)
        if own then v.yours.id,v.yours.pair=own,Classes.BY[own].pair end
        if xp then
            local limit=(o.tier() or 0)<6
            v.yours.xp_label=t.steps.xp
            v.yours.xp=limit and xp.xp..' / '..Store.LIMIT or tostring(xp.xp)
            v.yours.part=math.min(1,xp.xp/Store.LIMIT)
        end
        return v
    end
    return self
end
return Model
