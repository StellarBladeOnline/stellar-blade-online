-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/steps_page.lua: the class tree page over the nodes in 10 steps (progress/store.lua), a page on the
-- SBO menu's Modes tab (ui/kit/hub_help.lua says its shape). No title without a class. Rows: the class's XP, then its
-- skills. Select on an open skill lists its nodes below it and folds those of the one before. Select on a closed one
-- opens it. Select on a node buys one step. Left, right and Select say what a node does, then what it gives now and
-- after the next step with its price, or why that step cannot be bought. Below its nodes the skill's variant
-- (progress/skill_variants.lua): its price in grade points, then whether it is on. Select buys it, then switches it.
-- Left and right say what it does. While the progress file cannot be read there is one row that says so.
-- Words: the steps, tools, says and variants tables in the classes table of ui/text/.
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Steps=require('fight.classes.progress.steps')
local Store=require('fight.classes.progress.store')
local Class=require('fight.classes.ui.page')
local Page={GUARD=0.5} -- Seconds after rows moved under a still mouse in which Select buys nothing.

-- What a node does to a number of its skill, by the number's name (skill_nodes.lua): its kind (a word of kinds), the
-- sentence (a word of steps or says), the unit of now and next (a word of steps) and how many times the number the
-- sentence shows.
local SAYS={
    cooldown={'cooldown','cooldown','seconds'},cost={'cost','costs'},time={'time','lasts','seconds'},
    heal={'healing','heals','percent'},later={'healing','later_heal','percent'},
    shield={'shield','shield','percent'},more={'shield','max_shield','percent',100},
    drip={'shield','shield_second','percent'},
    hit={'damage','hits','percent',100},rate={'damage','hits','percent',100},every={'damage','every','seconds',1000},
    attack={'damage','attack','percent',100},mark={'damage','marks','percent'},breaks={'damage','breaks','percent'},
    reach={'range','reaches','metres'},size={'range','reaches','metres'},
    less={'less','cuts','percent'},cover={'less','inside','percent'},beta={'beta','gives'},
    after={'time','sooner','seconds',1000},longer={'time','window','seconds',1000},stun={'time','stuns','seconds'},
}
-- The same where a skill says it in another way. last: the kind and the sentence of what the tenth step of a node adds.
-- A skill with two such nodes has the second one by the name that stands in its last (skill_nodes.lua). later: the kind
-- of a node that sells nothing yet, damage without it.
local OWN={
    heal_pulse={last={'time','lifeline'}},vital_strike={last={'shield','overflow'}},
    purge={heal={'healing','heal','percent'},safe={'time','steady','seconds'},burst={'cost','gives_burst'}},
    revive={time={'time','heals_in','seconds'},cover={'less','cover_for','percent'},now={'healing','at_once','percent'}},
    second_wind={cooldown={'cooldown','ready_after','seconds'}},
    triage={extra={'healing','stronger','percent'},share={'range','under','percent'},less={'less','after_heal','percent'}},
    good_timing={sooner={'cooldown','pulse_sooner','seconds'}},
    field_medic={extra={'healing','potions','percent'},clear={'time','clears'},free={'charges','free'}},
    mending_field={heal={'healing','heals_second','percent',2}}, -- It heals every 0.5 s.
    sentry={last={'damage','two'}},
    shield_boost={again={'shield','refill','percent'}},
    brace={attack={'damage','attack_too','percent',100},last={'less','unmoved'}},
    challenge={fill={'shield','each_fills','percent'},mark={'damage','weakens','percent'}},
    guard_slam={fill={'shield','slam_fills','percent'},balance={'damage','balance'}},
    counter_plate={shield={'shield','fills','percent'},dodge={'shield','dodge_too','percent'},
        half={'less','next_hit','percent'}},
    last_plate={refill={'shield','plate_fills','percent'}},
    surrounded={each={'less','each_cuts','percent'},hit={'damage','each_hits','percent'}},
    barrier={less={'less','cuts_too','percent'},last={'time','slows'}},
    beta_battery={heal={'healing','heal','percent'}},
    shockwave={again={'damage','again','percent',100},last={'damage','third'}},
    ricochet={heal={'healing','melee','percent'},last={'targets','twice'}},
    drop_strike={extra={'damage','elites','percent',100},last={'cost','refund'}},
    frenzy={stack={'damage','stacks','percent',100},heal={'healing','melee','percent'},
        speed={'damage','faster','percent'},kill={'time','each_kill','seconds'}},
    chain_reaction={sooner={'cooldown','all_sooner','seconds'},burst={'cost','kill_burst'},
        last={'cooldown','boss_shield'}},
    executioner={deals={'damage','finishes','percent'},under={'range','weak','percent'}},
    momentum={bonus={'damage','next_harder','percent',100},last={'charges','two_hits'}},
    blood_rush={heal={'healing','kill_heals','percent'},elite={'healing','elite_heals','percent'},
        last={'shield','overflow'}},
    scanner={last={'targets','second'}},
    counter_window={strike={'damage','strikes_back','percent',100},dodge={'damage','dodge_balance'},
        last={'damage','three_balance'}},
    surge={heal={'healing','melee','percent'},speed={'damage','faster','percent'},last={'time','kills_longer'}},
    blink_strike={crit={'damage','crits','percent'},cast={'damage','lands_behind'},last={'targets','flash'}},
    afterimage={stun={'time','stuns_attacker','seconds'},shield={'shield','stopped_fills','percent'},
        strike={'damage','stopped_strikes','percent',100},last={'charges','stops_two'}},
    rhythm={burst={'cost','just_burst'},heal={'healing','heal','percent'}},
    quick_hands={sooner={'cooldown','just_sooner','seconds'},beta={'beta','beta'}},
    flow={most={'damage','at_most','percent'},hits={'damage','each_hits_of'},half={'damage','loses_half'}},
    even_keel={power={'damage','keel','percent'},speed={'damage','keel_faster','percent'},both={'damage','keel_both'}},
    stasis={beta={'beta','beta'},normal={'time','tiers','seconds'},last={'targets','second'}},
    slow_field={heal={'healing','heal','percent'},time={'time','tiers','seconds'},later='less'},
}
-- The words of its own (names in the steps table) of a node whose kind another node of the skill has.
local WORDS={
    heal_pulse={[4]='later',[6]='lifeline'},vital_strike={[6]='overflow'},purge={[5]='steady'},revive={[6]='at_once'},
    second_wind={[3]='sooner'},good_timing={[2]='more'},
    shield_boost={[4]='refill',[6]='drip'},guard_slam={[6]='balance'},counter_plate={[2]='dodge'},
    stand_together={[2]='sturdier',[3]='phalanx'},shockwave={[4]='aftershock',[6]='cataclysm'},
    drop_strike={[4]='breaker',[6]='meteor'},frenzy={[5]='faster',[6]='berserker'},
    chain_reaction={[2]='shatter',[3]='avalanche'},executioner={[3]='final_word'},
    momentum={[3]='breakthrough'},blood_rush={[2]='big_prey'},
    counter_window={[3]='wider',[4]='dodge',[5]='strike_back',[6]='perfect_form'},
    surge={[6]='overdrive'},blink_strike={[4]='behind'},afterimage={[3]='longer_stun'},
    rhythm={[3]='in_tune'},
    quick_hands={[3]='blur'},
    flow={[1]='fewer',[3]='unbroken'},
    even_keel={[2]='faster',[3]='equilibrium'},
}
-- What a sentence takes after the skill's name, where that is not the number after the node and the one before it.
-- v(name) is another number of the skill after the node. The delays and the slow stand in the rows (rows/list.lua).
local ARGS={
    cooldown=function(to,from) return from-to end,
    tiers=function(to,from) return to-from,3 end, -- The tier from which a node of three values by tier band gives more.
    later_heal=function(to) return to,5 end,
    refill=function() return 8 end,
    again=function() return 2 end,
    slows=function() return 30 end,
    breaks=function(to,_,v) return to,v('boss') end,
    cuts_too=function(to,_,v) return to,v('time') end,
    attack_too=function(to,_,v) return to,v('time') end,
    next_hit=function(to) return to,5 end,
    keel=function(to,_,v) return to,v('guard') end,
    plate_fills=function(to,_,v) return to,v('again') end,
    stacks=function(to) return to,10*to end, -- Ten stacks at most.
    each_kill=function(to,_,v) return to,v('most') end,
    each_cuts=function(to,_,v) return to,v('most') end,
    each_hits=function(to,_,v) return v('most'),to,v('hits') end,
    slam_fills=function(to,_,v) return to,3*to+v('fourth') end, -- What four enemies give, or three.
}

-- Two sentences in one line. No space after a Chinese or Japanese full stop.
local function join(a,b) return a..(a:sub(-3)=='。' and '' or ' ')..b end
-- A number as text with two decimals at most, three under 1. %d takes such a text too.
local function num(x) return ((x<1 and '%.3f' or '%.2f'):format(x):gsub('%.?0+$','')) end
-- A number of a skill after its first nodes with every step of them, fillers left out. One with three values: the last.
local function at(id,name,nodes)
    local e=Nodes[id]
    local v=e.numbers[name] and e.numbers[name][1] or e[name]
    for i=1,nodes do v=(e.nodes[i].to or {})[name] or v end
    return type(v)=='table' and v[3] or v
end
-- The number a node raises and its SAYS, nil for a filler.
local function raised(id,node)
    for name in pairs(node.to or {}) do
        local s=(OWN[id] or {})[name] or SAYS[name]
        if s then return name,s end
    end
end
-- The kind and the sentence of what a node's tenth step adds, nil for one that adds nothing.
local function tenth(id,node)
    local own=OWN[id] or {}
    for name in pairs(node.last or {}) do if own[name] then return own[name] end end
    return node.last and (node.last.charges and {'charges','charges'} or own.last)
end
function Page.kind(id,node)
    local _,s=raised(id,node)
    if s then return s[1] end
    if node.sold==0 then return (OWN[id] or {}).later or 'damage' end
    return (tenth(id,node) or SAYS[Nodes[id].more])[1]
end
-- The word that names node i of a skill, in the steps table x.
function Page.word(x,id,i) return x.names[(WORDS[id] or {})[i]] or x.kinds[Page.kind(id,Nodes[id].nodes[i])] end
local function say(t,word,id,...)
    local args={(ARGS[word] or function(to,from) return to,from end)(...)}
    for i,x in ipairs(args) do args[i]=num(x) end
    return (t.steps[word] or t.says[word]):format(t.tools[id],table.unpack(args))
end
-- What node i of a skill does, in the words t (the classes table).
function Page.does(t,id,i)
    local x,node=t.steps,Nodes[id].nodes[i]
    if node.sold==0 then return x.why_later end
    local name,s=raised(id,node)
    local text,last,times=x.filler:format(t.tools[id]),tenth(id,node),s and s[4] or 1
    if name then
        text=say(t,s[2],id,at(id,name,i)*times,at(id,name,i-1)*times,function(n) return at(id,n,i) end)
    end
    return last and join(text,x.last:format(say(t,last[2],id))) or text
end
-- What node i gives now and after its next step, as two texts, nil for a filler. Three values by tier band: what the
-- last one gains from this node.
function Page.gives(t,id,bought,i)
    local name,s=raised(id,Nodes[id].nodes[i])
    if not name then return nil end
    local function shown(step)
        local steps={table.unpack(bought)}
        steps[i],steps.variant=step,bought.variant
        local v=Steps.values(id,steps)[name]
        if name=='balance' then v=math.floor(v) end -- The game cuts the fraction of a balance change (0x141c78870).
        steps[i]=0
        local text=type(v)=='table' and '+'..num(v[3]-Steps.values(id,steps)[name][3])
            or num(v*(s[3]=='percent' and s[4] or 1))
        return s[3] and t.steps[s[3]]:format(text) or text
    end
    return shown(bought[i]),shown(bought[i]+1)
end
-- The words for a refusal of steps.lua or store.lua, in t: the page's own, else the class page's. names: the difficulty
-- tiers' names (ui/text/'s difficulty list), for the tier a node needs.
function Page.why(t,why,n,names)
    if why=='tier' and names then n=names[n] end
    return Class.why(t.steps['why_'..why] and t.steps or t,why,n)
end
-- The words for a refusal of the class tree screen (ui/tree/view.lua): its own, else those of Page.why.
function Page.screen_why(t,why) return t.screen['why_'..tostring(why)] or Page.why(t,why) end
-- The note of node i for a class's part p (store.of's) at that difficulty tier, with the tiers' names.
function Page.note(t,id,i,p,tier,names)
    local x,node,bought=t.steps,Nodes[id].nodes[i],p.skills[id]
    local text=Page.does(t,id,i)
    if node.sold==0 then return text end
    local why,n=Steps.why(id,bought,i,tier,p.xp)
    if not why or why=='xp' then
        local now,next_=Page.gives(t,id,bought,i)
        if now then text=join(text,x.now:format(now,next_)) end
    end
    if not why then text=join(text,x.price:format(Steps.price(id,i,bought[i]+1)))
    elseif why=='full' then text=join(text,x.all)
    elseif why~='later' then text=join(text,Page.why(t,why,n,names)) end
    return node.sold and join(text,x.last_later) or text
end
-- The value of node i: its steps, then the next one's price or the tier that lets it be bought, by the tiers' names.
function Page.value(x,id,i,bought,tier,names)
    local sold=Nodes[id].nodes[i].sold or Steps.STEPS
    if sold==0 then return x.later end
    local count=bought[i]..' / '..sold
    if bought[i]>=sold then return count end
    local why,need=Steps.why(id,bought,i,tier,math.huge)
    if why=='tier' then return count..' · '..x.tier:format(names[need]) end
    return x.steps:format(bought[i],sold,Steps.price(id,i,bought[i]+1))
end

-- o: state() (choice.lua's); store (store.lua's); tier() the difficulty tier (story.escalation's), nil without one,
-- false while it cannot be told; clock() in seconds; screen() (optional) opens the class tree screen
-- (ui/tree/view.lua): true, or false and why. Given, the first row is the screen's: its Select calls it.
function Page.new(o)
    local self={}
    local unfolded,moved=nil,-math.huge -- The skill whose nodes are listed and when that changed.
    local function guarded() return o.clock()-moved<Page.GUARD end
    function self.title(w) if o.state() then return w.classes.steps.title end end
    function self.rows(w)
        local t,class=w.classes,(o.state())
        if not class then return {} end
        local x,rows,p,tier=t.steps,{},o.store.of(class),o.tier()
        local function add(id,label,shown,says,select)
            local function say_it() return true,says() end
            rows[#rows+1]={id=id,label=label,value=shown,step=say_it,select=select or say_it}
        end
        if o.screen then
            add('screen',t.screen.row,'',function() return t.screen.row_note end,function()
                local ok,why=o.screen()
                if ok then return true end
                return false,Page.screen_why(t,why)
            end)
        end
        if not p then
            add('unread',x.unread,'',function() return Page.why(t,o.store.state()) end)
            return rows
        end
        local limit=(tier or 0)<6
        add('xp',x.xp,limit and p.xp..' / '..Store.LIMIT or tostring(p.xp),function()
            if limit and p.xp>=Store.LIMIT then return x.full:format(Store.LIMIT,w.difficulty[6]) end
            return join(x.how,tier==false and x.why_unread or x.daily:format(Store.daily(tier)))
        end)
        for _,id in ipairs(Skills.list(class)) do
            local bought,nodes=p.skills[id],Nodes[id].nodes
            if bought then
                local sum,all=0,0
                for i,node in ipairs(nodes) do sum,all=sum+bought[i],all+(node.sold or Steps.STEPS) end
                rows[#rows+1]={id=id,label=t.tools[id],value=sum..' / '..all,select=function()
                    unfolded,moved=unfolded~=id and id or nil,o.clock()
                    return true
                end}
            else
                local price=o.store.open_price(id)
                local function says()
                    return p.xp<price and Page.why(t,'xp',price-p.xp) or x.open:format(price)
                end
                add(id,t.tools[id],x.open:format(price),says,function()
                    if guarded() then return true,says() end
                    local ok,why,n=o.store.buy(class,id)
                    if not ok then return false,Page.why(t,why,n) end
                    return true,x.opened:format(t.tools[id])
                end)
            end
            for i,node in ipairs(bought and unfolded==id and nodes or {}) do
                local word=Page.word(x,id,i)
                local function says() return Page.note(t,id,i,o.store.of(class) or p,tier,w.difficulty) end
                add(id..'_'..i,i==#nodes and x.mastery:format(word) or x.node:format(i,word),
                    Page.value(x,id,i,bought,tier,w.difficulty),says,function()
                        if guarded() then return true,says() end
                        local ok,why=o.store.buy(class,id,i)
                        if why=='write' or not o.store.of(class) then return false,Page.why(t,why) end
                        return ok,says()
                    end)
            end
            if bought and unfolded==id then
                local v=t.variants
                local name=v.names[id]
                local function says() return v.does[id]:format(table.unpack(Steps.says(id))) end
                add(id..'_variant',name,bought.variant==nil and v.price:format(Steps.variant_price(id))
                    or bought.variant and v.on or v.off,says,function()
                        if guarded() then return true,says() end
                        local want=bought.variant==nil and 'buy' or bought.variant and 'off' or 'on'
                        local ok,why,n=o.store.variant(class,id,want)
                        if not ok then return false,Page.why(t,why,n) end
                        return true,(want=='off' and v.now_off or v.now_on):format(name)
                    end)
            end
        end
        return rows
    end
    return self
end
return Page
