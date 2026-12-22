-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class [status|pick <class|none>|tool <1-3>|tree|screen|take <skill> [1-6]|try <skill>
-- <1-6> <0-10>|try off|wheel|ready|band <a|b|c|auto>|burst <1-4> <skill|auto>|burst fill|variant <skill> <on|off|buy>
-- |rifle <on|off>|drone <on|off>|events <on|off>|respec [yes]|trainer [here|gesture <name>]|aria cape <0-1>|aria cape
-- <scalar> <0-100>|aria grey <0-1>|aria skin <on|off|r,g,b>]. status: the class of this save, its tools
-- with the wheel's cooldowns and the seconds left, then the passives with a clock and Field dressing likewise, the
-- variants that are on, whether their rows are in, what the held grenade button does,
-- the four Burst buttons (each skill's Burst, its cooldown with its steps, the charges left and the lock) with the
-- native part's burst line, what the passives do (passives/engine.lua's line) and the tier
-- band. pick: as the class page does (ui/page.lua). tool: as the wheel does.
-- tree: the class's XP, its skills, the steps of each node and the variant bought, on or off. screen: opens the class
-- tree screen (ui/tree/view.lua), as the class tree page's first row does. take: opens that skill,
-- or buys one step of that node, as the class tree page does (ui/steps_page.lua). wheel: opens the class wheel with no
-- button held. Test words, refused with a friend linked: ready ends the cooldowns, band fixes the tier band (auto: the
-- tiers' again), burst puts any class's skill on a Burst button (auto: the class's own again) or fills the Burst gauge,
-- try gives a node of a skill that many steps until the mod reloads: they cost nothing, are not saved and the page does
-- not show them, events on counts every trigger of the passives until the mod reloads, also those that no open passive
-- needs. variant buys a skill's variant with grade points or switches it, as the class tree page does. rifle
-- off turns the skills off while SBO's rifle is out, rifle on (the default) lets them run with it. drone off makes Long
-- Shot hit with nothing seen, drone on (the default) fires it as the missile of EVE's drone. The console speaks
-- English: the words of en. respec: the class being played, the XP spent in its tree and the Beta Seeds a respec costs;
-- respec yes runs it as Lieutenant Aria's class screen does (ui/choice/). Not a test word: it changes only this
-- player's own save and wallet. trainer opens that screen; trainer here sets her place where EVE stands, for this
-- session, and gives the line to paste into trainer/aria.lua, trainer gesture plays one of trainer/gestures.lua's
-- CLIPS on her. aria cape sets the UOffset of her cape, or the cape
-- scalar named (one of trainer/paint.lua's CAPE_TUNE), aria grey the Desaturation of her body slots and aria skin
-- warms her skin (on, the default, or r,g,b each 0-2 as its BaseTint) or leaves the game's tint (off), on her body now
-- and at her next spawns, until the mod reloads (trainer/paint.lua): a game test tries values with them.
-- o: state() and pick(id) (choice.lua's); use(i), left(id), band(), fix(band) and ready() (tools/use.lua's); store
-- (progress/store.lua's); bought(id) the steps of a skill with those tried, nil while it is closed; try(id, node,
-- steps) those steps (no id: none any more), false while a friend is linked; button() what the held grenade button does
-- (wheel/button.lua's); burst: line() the four buttons, put(i, id) a skill on button i (nil: the class's own) and
-- fill() the gauge, both true, or false and why, with no why while a friend is linked; rows() whether the tools' rows
-- are in; open() opens the class wheel, true or false and why; rest(id) the seconds until a passive or Field
-- dressing may start again and those it still runs, passives() what they do now (passives/engine.lua's left and line);
-- events(on) its events, false while a friend is linked; variant(id, want) store.lua's variant for the class of
-- this save, false with no why while a friend is linked; rifle(on) whether the skills run with SBO's rifle out;
-- drone(on) whether Long Shot fires the drone's missile. respec() and respec_price() (wiring.lua's classes.respec and
-- classes.respec_price); trainer() opens Aria's class screen; here() her place's line, or nil and why. look: cape(u,
-- name), grey(v) and skin(on) (trainer/paint.lua's), true when set on her body now. screen() (optional) opens
-- the class tree screen: true, or false and why. Without it sbo class screen answers the use line.
local Classes=require('fight.classes.classes')
local Page=require('fight.classes.ui.page')
local StepsPage=require('fight.classes.ui.steps_page')
local Nodes=require('fight.classes.progress.skill_nodes')
local Steps=require('fight.classes.progress.steps')
local Use=require('fight.classes.tools.use')
local Skills=require('fight.classes.burst.skills')
local Passives=require('fight.classes.passives.list').PASSIVES
local Paint=require('fight.classes.trainer.paint')
local t=require('ui.text').en.classes
local NOT_LINKED='sbo class %s is a test word: not with a friend linked'
local Commands={}
local ids={}
for i,c in ipairs(Classes.LIST) do ids[i]=c.id end
local USE='Use: sbo class [status|pick <'..table.concat(ids,'|')..'|none>|tool <1-3>|tree|screen'
    ..'|take <skill> [1-6]|try <skill> <1-6> <0-10>|try off|wheel|ready|band <a|b|c|auto>'
    ..'|burst <1-4> <skill|auto>|burst fill|variant <skill> <on|off|buy>|rifle <on|off>|drone <on|off>'
    ..'|events <on|off>|respec [yes]|trainer [here|gesture <name>]|aria cape <0-1>|aria cape <scalar> <0-100>'
    ..'|aria grey <0-1>|aria skin <on|off|r,g,b>]'
local BAND={auto=0,a=1,b=2,c=3}
local BURST={auto=true} -- What may go on a Burst button.
for _,list in pairs(Skills.OF) do for _,id in ipairs(list) do BURST[id]=true end end
-- A whole number from least to most written without a sign or a point, else nil.
local function whole(text,least,most)
    local n=(text or ''):match('^%d+$') and math.tointeger(tonumber(text))
    return n and n>=least and n<=most and n or nil
end
function Commands.new(o)
    local self={}
    local function line()
        local id,why=o.state()
        local burst=', Burst buttons: '..o.burst.line()
        if not id then return 'class: none'..(why and ' ('..Page.why(t,why)..')' or '')..burst end
        local tools={}
        local function wait(name,cooldown,left,runs)
            return ('%s %g s: '):format(name,cooldown)..(left>0 and 'ready in '..math.ceil(left)..' s' or 'ready')
                ..(runs>0 and ', runs '..math.ceil(runs)..' s more' or '')
        end
        local function add(skill,left)
            local name,bought=t.tools[skill],o.bought(skill)
            tools[#tools+1]=bought and wait(name,Steps.tool(skill,bought).cooldown,left(skill)) or name..': closed'
        end
        for _,tool in ipairs(Classes.BY[id].tools) do add(tool.id,o.left) end
        for _,skill in ipairs(Skills.PASSIVE[id] or {}) do
            if Passives[skill] and Passives[skill].fires then add(skill,o.rest) end
        end
        if Classes.dresses(id) then
            tools[#tools+1]=wait(t.field_dressing,Classes.DRESSING.cooldown,o.rest(Classes.DRESSING.id))
        end
        local on={}
        for _,skill in ipairs(Skills.list(id)) do
            local bought=o.bought(skill)
            if bought and bought.variant then on[#on+1]=t.variants.names[skill] end
        end
        local band,fixed=o.band()
        return 'class: '..id..' ('..table.concat(tools,'; ')..')'
            ..(on[1] and ', variants: '..table.concat(on,', ') or '')..', rows '..(o.rows() and 'in' or 'not in')
            ..', grenade button: '..o.button()..burst..', '..o.passives()
            ..', band '..Use.BANDS[band]..(fixed and ' (fixed)' or '')
    end
    local function tree(class)
        local p=o.store.of(class)
        if not p then return false,'class progress: '..o.store.state() end
        local out={'class tree: '..class..', XP '..p.xp}
        for _,id in ipairs(Skills.list(class)) do
            local bought=p.skills[id]
            local v=bought and bought.variant
            out[#out+1]=t.tools[id]..(bought and ' '..table.concat(bought,'.')
                or ': '..t.steps.open:format(o.store.open_price(id)))
                ..(v~=nil and ', '..t.variants.names[id]..' '..(v and 'on' or 'off') or '')
        end
        return true,table.concat(out,'; ')
    end
    local function take(class,id,node)
        local ok,why,n=o.store.buy(class,id,node)
        if ok then return tree(class) end
        if why=='class' then return false,'class '..class..' has no skill '..id end
        if why=='open' then return false,t.steps.opened:format(t.tools[id]) end
        return false,why=='full' and t.steps.all or StepsPage.why(t,why,n,require('ui.text').en.difficulty)
    end
    self.class=function(sub,name,extra,more)
        if sub=='burst' and more==nil then
            local i=(name=='1' or name=='2' or name=='3' or name=='4') and math.tointeger(tonumber(name))
            local ok,why
            if i and BURST[extra or ''] then ok,why=o.burst.put(i,extra~='auto' and extra or nil)
            elseif name=='fill' and extra==nil then ok,why=o.burst.fill()
            else return false,USE end
            if not ok then return false,why and Page.why(t,why) or NOT_LINKED:format(sub) end
            return true,i and 'class burst: button '..i..' gets '..(extra=='auto' and 'the skill of the class' or extra)
                or 'class burst: 2400 Burst asked, it comes in 3.5 s'
        end
        if sub=='take' or sub=='try' then
            local off=sub=='try' and name=='off' and extra==nil
            local nodes,node,n=Nodes[name or ''],whole(extra,1,6),sub=='try' and whole(more,0,Steps.STEPS)
            local fine=nodes and (sub=='try' and node and n or sub=='take' and more==nil and (node or extra==nil))
            if not (off or fine) then return false,USE end
            if node and not nodes.nodes[node] then return false,t.tools[name]..' has '..#nodes.nodes..' nodes' end
            if sub=='take' then
                local class,why=o.state()
                if not class then return false,Page.why(t,why or 'class') end
                return take(class,name,node)
            end
            if not o.try(not off and name or nil,node,n) then return false,NOT_LINKED:format(sub) end
            return true,off and 'class try: off' or ('class try: %s %d steps of node %d. They cost nothing and are not '
                ..'saved. sbo class try off ends it'):format(t.tools[name],n,node)
        end
        if sub=='variant' then
            if not (Nodes[name or ''] and (extra=='on' or extra=='off' or extra=='buy') and more==nil) then
                return false,USE
            end
            local ok,why,n=o.variant(name,extra)
            local called=t.variants.names[name]
            if ok then
                return true,'class variant: '..(extra=='off' and t.variants.now_off or t.variants.now_on):format(called)
            end
            if why==nil then return false,NOT_LINKED:format(sub) end
            if why=='bought' then return false,called..' is bought already' end
            if why=='unbought' then return false,called..' is not bought: sbo class variant '..name..' buy' end
            return false,StepsPage.why(t,why,n)
        end
        if sub=='aria' and o.look then
            local scalar
            for _,s in ipairs(Paint.CAPE_TUNE) do if more~=nil and s==extra and name=='cape' then scalar=s end end
            local n=(scalar and more or extra or ''):match('^%d*%.?%d+$') and tonumber(scalar and more or extra)
            local now,said
            if scalar and n and n<=100 then now,said=o.look.cape(n,scalar),('cape %s %g'):format(scalar,n)
            elseif more~=nil then return false,USE
            elseif name=='cape' and n and n<=1 then now,said=o.look.cape(n),('cape UOffset %g'):format(n)
            elseif name=='grey' and n and n<=1 then now,said=o.look.grey(n),('body Desaturation %g'):format(n)
            elseif name=='skin' and (extra=='on' or extra=='off') then
                now,said=o.look.skin(extra=='on'),extra=='on' and 'skin warm' or 'skin as the game has it'
            elseif name=='skin' and extra and extra:match('^[%d.]+,[%d.]+,[%d.]+$') then
                local r,g,b=extra:match('^([%d.]+),([%d.]+),([%d.]+)$')
                r,g,b=tonumber(r),tonumber(g),tonumber(b)
                if not (r and g and b and r<=2 and g<=2 and b<=2) then return false,USE end
                now,said=o.look.skin(true,{R=r,G=g,B=b}),('skin BaseTint %g,%g,%g'):format(r,g,b)
            else return false,USE end
            return true,'class aria: '..said..(now and ', on her body now' or ', from her next spawn')
        end
        if sub=='trainer' and name=='gesture' and extra and more==nil then -- One of trainer/gestures.lua's CLIPS.
            local ok,why=o.gesture(extra)
            return ok,why or 'class trainer: gesture '..extra
        end
        if extra~=nil then return false,USE end
        if sub=='respec' and (name==nil or name=='yes') then
            local id,why=o.state()
            if not id then return false,Page.why(t,why or 'none') end
            if name==nil then
                local price,spent=o.respec_price()
                if not price then return false,t.why_nothing end
                return true,('class respec: %s, %d XP spent, %d Beta Seeds. sbo class respec yes runs it')
                    :format(id,spent,price)
            end
            local ok,no,n=o.respec()
            if not ok then return false,Page.why(t,no,n) end
            return true,'class respec: '..t.trainer.done:format(n,no)
        end
        if sub=='trainer' and (name==nil or name=='here') then
            if name==nil then
                local ok,why=o.trainer()
                if not ok then return false,why end
                return true,"class trainer: Lieutenant Aria's class screen is open"
            end
            local at,why=o.here()
            if not at then return false,why end
            return true,'class trainer: Lieutenant Aria stands here until the mod reloads. Paste into trainer/aria.lua: '
                ..at
        end
        if sub==nil or sub=='status' and name==nil then return true,line() end
        if sub=='tool' and (name=='1' or name=='2' or name=='3') then
            local id,i=o.state(),math.tointeger(tonumber(name))
            if id and not Classes.BY[id].tools[i] then return false,'class '..id..' has no tool '..i end
            local ok,why,n=o.use(i)
            if not ok then return false,StepsPage.why(t,why,n) end
            return true,'class tool: '..t.tools[Classes.BY[id].tools[i].id]
        end
        if sub=='tree' and name==nil then
            local id,why=o.state()
            if not id then return false,Page.why(t,why or 'class') end
            return tree(id)
        end
        if sub=='screen' and name==nil and o.screen then
            local ok,why=o.screen()
            if not ok then return false,StepsPage.screen_why(t,why) end
            return true,'class screen: open. Arrows or the D-pad move, Enter or A buys a step, Esc or B closes it'
        end
        if sub=='wheel' and name==nil then
            local ok,why=o.open()
            if not ok then return false,Page.why(t,why) end
            return true,'class wheel: open. A or a left click uses the tool pointed at, B or Esc closes it'
        end
        if sub=='ready' and name==nil or sub=='band' and BAND[name or ''] then
            local ok
            if sub=='ready' then ok=o.ready() else ok=o.fix(name~='auto' and BAND[name] or nil) end
            if not ok then return false,NOT_LINKED:format(sub) end
            return true,line()..(sub=='ready' and '. The game\'s own cooldown of a Burst button runs on' or '')
        end
        if sub=='rifle' and (name=='on' or name=='off') then
            o.rifle(name=='on')
            return true,'class rifle: '..(name=='on' and "the class skills run with SBO's rifle out"
                or "the class skills are off while SBO's rifle is out, until sbo class rifle on or a Lua reload")
        end
        if sub=='drone' and (name=='on' or name=='off') then
            o.drone(name=='on')
            return true,'class drone: '..(name=='on' and "Long Shot fires the missile of EVE's drone at the enemy"
                or 'Long Shot hits with nothing seen, until sbo class drone on or a Lua reload')
        end
        if sub=='events' and (name=='on' or name=='off') then
            if not o.events(name=='on') then return false,NOT_LINKED:format(sub) end
            return true,'class events: '..(name=='on' and 'every trigger is counted, until sbo class events off or a '
                ..'Lua reload. sbo class shows them' or 'only the triggers an open passive needs')
        end
        if sub~='pick' or not (name=='none' or Classes.BY[name or '']) then return false,USE end
        local ok,why,n=o.pick(name~='none' and name or nil)
        if not ok then return false,Page.why(t,why,n) end
        return true,line()
    end
    return self
end
return Commands
