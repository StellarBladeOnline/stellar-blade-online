-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/missions/model.lua: what Adam's missions screen (view.lua) shows and what its keys do, pure. Two
-- columns: the 15 missions (list) and the buttons (act). Up and down move in a column, right and Select on an open
-- mission go to the buttons, left goes back. LB and RB (E and Q) step the tier. The buttons: Join the host while the
-- host of her Coop session invited her, then Resume and Give up while her own run is open, else Start. Give up asks for
-- a second Select. Nothing here tells the story ahead (Schizo, 21 December 2026): a locked mission shows its place
-- without its boss, a finale is '? ? ?' until it is open and 'Ending 1' to 'Ending 3' until it was done once.
-- Words: ui/text's adam.screen and adam.page, the missions' names its escalation.names, the tiers' its difficulty.
local Pick=require('story.adam.missions.pick')
local Art=require('story.adam.ui.missions.art')
local Model={TIERS=6,PLACES=4}
-- The place and the boss of a name as 'Eidos 7: Abaddon' (French: a space before the colon); the name alone without one.
function Model.split(name)
    local place,boss=name:match('^(.-):%s*(.+)$')
    if not place then return name end
    return (place:gsub('\u{00A0}$',''):gsub('%s+$','')),boss
end
-- Whether mission i was done at any tier: its ending is no news then.
local function known(i,o)
    for t=1,Model.TIERS do if o.done_at(i,t) then return true end end
    return false
end
-- Mission i at tier t as a list may tell it: its place, its boss (nil while locked or without one). The missions page
-- (ui/page.lua) names its rows with it too. w: ui/text's table. o: open, done_at and name as in new.
function Model.told(w,i,t,o)
    local s=w.adam.screen
    local st=Pick.state(i,t,o)
    if i>=Pick.FINALE and not known(i,o) then
        return st=='locked' and s.hidden or s.ending:format(i-Pick.FINALE+1),nil
    end
    local name=o.name(i) or w.escalation.names[i]
    if i>=Pick.FINALE then return name,nil end
    local place,boss=Model.split(name)
    if st=='locked' then return place,nil end
    return name,boss
end
-- o: words() (ui/text's table), members() each member's highest open tier (Pick.common_tier), open(i), done_at(i,t),
-- name(i) or nil (then escalation.names), me() the player's name, class() her class or nil, run() her open run and
-- invite() the host's ({mission, tier} or nil), start(i,t), resume(), giveup() and join() each (ok, why).
function Model.new(o)
    local self={}
    local tier,row,col,act,sure=nil,1,'list',1,false
    local function top() return Pick.common_tier(o.members()) end
    local function state(i) return Pick.state(i,tier,o) end
    local function acts(w)
        local p=w.adam.page
        local out={}
        if o.invite() then out[1]={id='join',label=p.join} end
        if o.run() then
            out[#out+1]={id='resume',label=p.resume}
            out[#out+1]={id='giveup',label=p.giveup}
        else out[#out+1]={id='start',label=p.start} end
        return out
    end
    local function to(c,n)
        sure=false
        if c=='act' then col,act=c,n or 1 else col,row=c,n or row end
    end
    -- Each opening: the squad's highest tier, on her open run's mission, else on the first one open and not done.
    function self.open()
        tier=top()
        to('list',1)
        if not tier then return end
        local run=o.run()
        if run and run.tier<=tier then tier,row=run.tier,run.mission return end
        for i=1,Pick.COUNT do if state(i)=='open' then row=i return end end
    end
    function self.move(word)
        if not tier then return end
        if word=='left' then return to('list') end
        if word=='right' then if col=='list' then to('act') end return end
        local step=word=='up' and -1 or 1
        if col=='list' then return to('list',(row-1+step)%Pick.COUNT+1) end
        local n=#acts(o.words())
        to('act',math.max(1,math.min(n,act+step)))
    end
    -- The tier stepped by dir: true, or false and why.
    function self.step(dir)
        if not tier then return end
        local w=o.words()
        local max=top()
        if not max then return end
        local n,why=Pick.step(math.min(tier,max),dir,max)
        if not n then return false,why=='low' and w.adam.page.tier_low or w.adam.page.tier_high:format(w.difficulty[max]) end
        tier,sure=n,false
        return true
    end
    -- The mouse on a mission ('row'), a button ('act') or a tier ('tier'): it takes the focus. (ok, why).
    function self.point(what,n)
        if not tier then return end
        if what=='tier' then return self.step(n-tier) end
        if what=='act' and col=='act' and act==n then return true end -- Give up's first Select stays.
        to(what=='row' and 'list' or 'act',n)
        return true
    end
    -- Select: ok, what to say, and whether the screen closes (a mission loads, or the server is asked).
    function self.select()
        local w=o.words()
        local p,s=w.adam.page,w.adam.screen
        if not tier then return false,p.none_why end
        local st,before=state(row)
        local a=col=='act' and (acts(w)[act] or acts(w)[1]) or nil
        if (not a or a.id=='start') and st=='locked' then return false,p.locked_why:format(before) end
        if not a then to('act') return true end
        if a.id=='giveup' and not sure then sure=true return true,s.sure end
        sure=false
        if a.id=='giveup' then return o.giveup() end
        local ok,why
        if a.id=='start' then ok,why=o.start(row,tier) else ok,why=o[a.id]() end
        return ok,why,ok==true
    end
    -- What view.lua draws. none: no mission record, its line only.
    function self.view()
        local w=o.words()
        local p,s=w.adam.page,w.adam.screen
        local max=top()
        if not max then return {title=s.title,none=p.none_why} end
        tier=math.min(tier or max,max)
        local v={title=s.title,tier=tier,row=row,col=col,tiers={},rows={},acts=acts(w),squad={}}
        v.count=s.count:format(w.difficulty[tier],Pick.clears(tier,o),Pick.FINALE)
        for t=1,Model.TIERS do
            v.tiers[t]={name=w.difficulty[t],state=t==tier and 'on' or t<=max and 'open' or 'locked'}
        end
        for i=1,Pick.COUNT do
            local st=state(i)
            local name,boss=Model.told(w,i,tier,o)
            v.rows[i]={name=name,state=st,value=st=='open' and p.is_open or '',boss=boss and Art.icon(i) and true or false}
        end
        local st,before=state(row)
        local name,boss=Model.told(w,row,tier,o)
        local hidden=row>=Pick.FINALE and st=='locked'
        v.card={i=row,state=st,name=name,boss=boss,kicker=s.memory:format(row),
            picture=not hidden and row or nil,portrait=boss and row or nil,
            text=st=='locked' and p.locked_why:format(before) or s.about[math.min(row,Pick.FINALE)],
            tier=w.difficulty[tier],reward=s.xp,note=st=='done' and s.paid or s.first}
        act=math.min(act,#v.acts)
        for i,a in ipairs(v.acts) do
            a.focus=col=='act' and act==i
            a.off=a.id=='start' and st=='locked'
        end
        local class=o.class()
        v.squad[1]={name=o.me() or '',line=class and w.classes.names[class] or p.no_class,here=true}
        for i=2,Model.PLACES do v.squad[i]={name=s.place,line='',here=false} end
        return v
    end
    return self
end
return Model
