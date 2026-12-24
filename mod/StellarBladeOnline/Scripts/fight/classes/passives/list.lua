-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/list.lua: the passive skills of the classes, data only. passives/engine.lua runs them. A new
-- one is one entry in PASSIVES, beside its id in PASSIVE of burst/skills.lua and its numbers in
-- progress/skill_nodes.lua. An active skill may have an entry too, for what a trigger does to it. An entry, by the
-- skill's id:
--   on        the triggers that call run: names of EVENTS or groups of GROUP. just comes once a second. A name of
--             EVENTS comes each time
--   run(x,name)  what it does at the trigger name. x.v its numbers (Steps.values), x.b the steps bought by node, x.now
--             the clock in seconds, x.p what it can do (below). x stays while the skill is open, so it may keep counts
--             of its own in it.
--   sum(x,s)  what it adds while it lasts, {guard=, heal=, power=, speed=} in percent, asked every 250 ms. s.share: EVE's
--             HP in percent, s.shield: her shield in percent, s.near(metres): the enemies that near and how many of
--             them are bosses, s.now: the clock
--   hold      rows of its own that stay on EVE
--   rest      its hold runs only while its clock owes nothing
--   yields    its hold is off EVE where the story has to be able to kill her (STAGE)
--   fires     the trigger that starts its clock with x.v.cooldown and shows its notice: ui/text/'s classes word of
--             that name
--   soon      true, or an active's id: sooner is for every active of the class or for that one (tools/use.lua's soon).
--             Or a function of x.v that gives one of the two or nil
-- x.p:
--   heal(percent, over), shield(percent), burst(n, all), beta(n)   passives/give.lua's
--   ask(row)  that row of ours on EVE, by its ID
--   sooner(seconds, id)  that active, or every one of the class, is ready sooner
--   ago(id)   the seconds since that active's last start
--   longer(id, by, most, first, row, name)  its running effect goes on (tools/cooldown.lua's longer): the seconds left
--             become the LifeTime of our EffectTable row name, then row, its ID, is asked. first: the ID of the row that
--             the skill starts. Nothing once the effect ran out or while neither row is on EVE
--   look(id)  the lights of that skill on EVE (looks/list.lua), once at a time
--   once(key, seconds)  true, then false until so many seconds are over: a clock of its own by that key.
--             False too while EVE is down or in a cutscene, with no clock started
--   tachyon(id, name)  tools/tachyon.lua's event for that active and that trigger
-- and what Engine.power adds.
local List={
    -- The triggers by the number of results sbo_tool_burst gives (native/src/fight/classes/passives/passives.h). 1 to 4
    -- are the Burst buttons. LAST: the highest one, so the arguments the export needs.
    EVENTS={[5]='parry',[6]='dodge',[7]='kill',[8]='hit',[9]='hurt',[10]='broken',[11]='potion',[12]='sip',
        [13]='tumbler',[14]='wind',[15]='boss_share',[16]='boss_broken',[17]='elite'},
    LAST=17,
    -- Triggers that count as one. The others are their own group.
    GROUP={parry='just',dodge='just',boss_share='kill',sip='potion',tumbler='potion'},
    -- The row that has to be on EVE for a trigger. The native part sees the others by itself.
    NEEDS={kill=9101300,hit=9101302,elite=9101302,hurt=9101304},
    -- P_Eve_Stance_GunGorgon: the rail gun stage against the Demogorgon, 90 s. When its time is over a scene of SB's
    -- kills EVE, and her Revive starts the stage again. Saved from that she floats in space with no way on. The scene
    -- comes after the row ended, so what yields stays away for AFTER seconds more.
    STAGE=10001,AFTER=20,
    END=9101316, -- Ends every row of hold, NEEDS and SUMS by its flag.
    -- What give.lua gives, by kind: its row. Its CalculationValue is written before it is asked.
    GIVES={heal=9101306,shield=9101307,burst=9101308,beta=9101309},
    -- What lasts, by name: its rows and what one percent is in their CalculationValue.
    SUMS={guard={rows={9101310},one=1},power={rows={9101311,9101312},one=0.01},speed={rows={9101313},one=1},
        heal={rows={9101323},one=0.01}},
    MOST=60, -- Percent less damage at most from every skill of the class together.
    -- The actives' rows that cut damage or heal while they run: {the skill, its number}. seconds: one heal in so many.
    CUTS={[9101023]={'brace','less'},[9101143]={'barrier','less'},[9101207]={'mending_field','cover'},
        [9101324]={'purge','less'},[9101331]={'revive','cover'},[9101381]={'challenge','less'},
        [9101390]={'counter_plate','half'}},
    HEALS={[9101062]={'surge','heal',seconds=0.4},[9101041]={'ricochet','heal',seconds=0.4},
        [9101444]={'ricochet','heal',seconds=0.4},[9101458]={'frenzy','heal',seconds=0.4},
        [9101459]={'frenzy','heal',seconds=0.4}},
}
-- What each potion heals in all, in percent of max HP, and the row that puts one back.
local DOSE={potion={40,9101332},sip={40,9101333},tumbler={60,9101334}}
List.PASSIVES={
    -- Drop Strike's mastery: a kill within 1.5 s of the press gives back what it cost, once for each use. Two uses are
    -- 3 s apart at least.
    drop_strike={on={'kill'},soon=function(v) return v.meteor and 'drop_strike' or nil end,run=function(x)
        if x.v.meteor and x.p.ago('drop_strike')<=1.5 and x.p.once('meteor',2) then
            x.p.burst(x.v.cost,true)
            x.p.sooner(x.v.cooldown,'drop_strike')
        end
    end},
    -- Frenzy's mastery: a kill makes the running one longer.
    frenzy={on={'kill'},run=function(x)
        x.p.longer('frenzy',x.v.kill,x.v.most,9101458,9101459,'SBOClass_FrenzyMore')
    end},
    -- Its row stops EVE's HP at 5 %, then ends and heals. The heal's start is the trigger wind.
    second_wind={hold={9101002},rest=true,yields=true,fires='wind',on={'wind'},run=function(x) x.p.look(x.id) end},
    -- HP that were too low in one pass and higher in the next are a heal that reached her. The cut for 3 s starts anew
    -- with each. The light comes with the first.
    triage={sum=function(x,s)
        local v=x.v
        if x.last and x.last<v.share and s.share>x.last+0.5 then
            if s.now>=(x.till or 0) then x.p.look(x.id) end
            x.till=s.now+3
        end
        x.last=s.share
        return {heal=s.share<v.share and v.extra or 0,guard=s.now<(x.till or 0) and v.less or 0}
    end},
    -- Heal pulse keeps SB's own countdown on its button until the mastery makes it ready sooner.
    good_timing={on={'just'},soon=function(v) return v.sooner>0 and 'heal_pulse' or nil end,run=function(x)
        x.p.look(x.id)
        x.p.heal(x.v.heal)
        if x.v.sooner>0 then x.p.sooner(x.v.sooner,'heal_pulse') end
    end},
    field_medic={on={'potion'},run=function(x,name)
        local v,dose=x.v,DOSE[name]
        x.p.look(x.id)
        x.p.heal(dose[1]*v.extra/100)
        if v.clear then x.p.ask(9101322) end
        if v.free then
            x.n=(x.n or 0)+1
            if x.n%v.count==0 then x.p.ask(dose[2]) end
        end
    end},
    -- Once a second by a clock of its own. A dodge that gives nothing yet must not start it.
    counter_plate={on={'parry','dodge'},run=function(x,name)
        local v=x.v
        if name=='dodge' and v.dodge==0 or not x.p.once(x.id,1) then return end
        x.p.look(x.id)
        x.p.shield(v.shield*(name=='dodge' and v.dodge/100 or 1))
        if v.half>0 then x.p.ask(9101390) end
    end},
    -- It works while her HP are not over v.below percent. Its light says so at the start of a fight: an enemy within
    -- 15 m after 30 s with none.
    stand_together={sum=function(x,s)
        if s.share>x.v.below then return {} end
        if s.near(15)>0 then
            if s.now-(x.seen or -math.huge)>=30 then x.p.look(x.id) end
            x.seen=s.now
        end
        return {guard=x.v.less}
    end},
    -- The blast and the shield it fills have a clock each.
    last_plate={on={'broken'},run=function(x)
        local v=x.v
        if x.p.once(x.id,v.cooldown) then
            x.p.look(x.id)
            x.p.ask(9101392)
            if x.b[2]>0 then x.p.ask(9101393) end
        end
        if v.refill>0 and x.p.once('last_plate_refill',v.again) then x.p.shield(v.refill) end
    end},
    -- A kill makes every active ready sooner, a boss's broken shield too with the tenth step of node 2.
    chain_reaction={on={'kill','boss_broken'},soon=true,run=function(x,name)
        if name=='boss_broken' and not x.v.boss then return end
        x.p.look(x.id)
        x.p.sooner(x.v.sooner)
        if x.v.burst>0 then x.p.burst(x.v.burst) end
    end},
    -- Its row on EVE marks the enemies she hits. No trigger tells of a mark, so its light comes with the kill.
    executioner={hold={9101461},on={'kill'},run=function(x,name) if name=='kill' then x.p.look(x.id) end end},
    momentum={on={'just'},run=function(x)
        x.p.look(x.id)
        x.p.ask(x.v.two and 9101465 or 9101463)
    end},
    -- Counter Window (tools/tachyon.lua): what a perfect parry or dodge does while it runs.
    counter_window={on={'parry','dodge'},run=function(x,name) x.p.tachyon(x.id,name) end},
    -- Surge (tools/tachyon.lua): a kill or a perfect parry makes it longer.
    surge={on={'kill','parry'},run=function(x,name) x.p.tachyon(x.id,name) end},
    -- An elite or a boss sends elite beside kill, so its heal comes on top.
    blood_rush={on={'kill','elite'},run=function(x,name)
        x.p.look(x.id)
        x.p.heal(name=='elite' and x.v.elite or x.v.heal,x.v.over)
    end},
    -- A boss counts as three enemies. The light comes when the cut reaches its top, once in 10 s.
    surrounded={sum=function(x,s)
        local v,n,bosses=x.v,s.near(x.v.size)
        n=n+2*bosses
        local top=n*v.each>=v.most-0.01
        if top and not x.top and s.now>=(x.again or 0) then
            x.p.look(x.id)
            x.again=s.now+10
        end
        x.top=top
        return {guard=math.min(n*v.each,v.most),power=math.min(n*v.hit,v.hits)}
    end},
    rhythm={on={'just'},run=function(x)
        x.p.look(x.id)
        x.p.burst(x.v.burst)
        x.p.heal(x.v.heal)
    end},
    quick_hands={on={'just'},soon=true,run=function(x)
        x.p.look(x.id)
        x.p.sooner(x.v.sooner)
        x.p.beta(x.v.beta)
    end},
    -- The count stops at the number that gives the most, so a hit taken after 200 hits still costs something. The light
    -- comes when it gives the most, once in 10 s.
    flow={on={'hit','hurt'},run=function(x,name)
        local v,n=x.v,x.hits or 0
        if name=='hurt' then x.hits=v.half and n//2 or 0 return end
        x.hits=math.min(n+1,math.ceil(v.most/v.add)*v.hits)
        x.last=x.now
    end,sum=function(x,s)
        local v=x.v
        if x.last and s.now-x.last>=v.hold then x.hits,x.last=0,nil end
        local power=math.min((x.hits or 0)//v.hits*v.add,v.most)
        local top=power>=v.most
        if top and not x.top and s.now>=(x.again or 0) then
            x.p.look(x.id)
            x.again=s.now+10
        end
        x.top=top
        return {power=power}
    end},
    -- The light comes when her HP cross 50 %, once in 5 s. They have to be 5 points past it first.
    even_keel={sum=function(x,s)
        local v,over=x.v,s.share>50
        if not v.both and math.abs(s.share-50)>=5 then
            if x.over~=nil and over~=x.over and s.now>=(x.again or 0) then
                x.p.look(x.id)
                x.again=s.now+5
            end
            x.over=over
        end
        local high,low=over or v.both,not over or v.both
        return {power=high and v.power or 0,speed=high and v.speed or 0,guard=low and v.guard or 0}
    end},
}
return List
