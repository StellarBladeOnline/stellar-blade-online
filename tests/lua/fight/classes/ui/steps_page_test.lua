-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/steps_page.lua in the SBO menu's tab (ui/kit/hub_help.lua) over the real store.lua on fake files:
-- no title without a class; the rows and their values; a skill unfolds and folds under the focus, one at a time; one
-- Select buys one step or opens a skill, by the menu's words (pad and keyboard give the same ones) or by click; each
-- refusal says why; a second click on rows that moved buys nothing; a file that cannot be read is one row. What each
-- kind of node says, its delays as the rows have them, both sentences of one that raises a number and adds something.
-- The variant row: its price, what it does, a purchase with grade points, a switch, each refusal. Every refusal has its
-- words.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local StepsPage=require('fight.classes.ui.steps_page')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local T=require('ui.text')
local W=T.en
local t=W.classes
local x=t.steps
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
local class,tier,now,file,held,full,writes=nil,nil,0,nil,false,false,0
local store
local points,spent,busy=0,{},nil -- The grade points of world.raids' fake export, the keys spent, the switch's refusal.
local grades={have=function() return points end,spend=function(key,n)
    if spent[key] then return false,'already spent' end
    if points<n then return false,points..' grade points: it costs '..n end
    points,spent[key]=points-n,n
    return true
end}
local function new(text)
    file=text
    store=require('fight.classes.progress.store').new({save=function() return 'a' end,
        grades=function() return grades end,busy=function() return busy,7 end,
        read=function() if held then return nil,true end return file end,
        write=function(_,s) if full then return false end writes=writes+1 file=s return true end,
        keep=function() return true end,tier=function() return tier end,day=function() return '2026-12-14' end,
        clock=function() return now end,say=function() end,log=function() end})
end
new(HEAD)
local words=W
local now_store=setmetatable({},{__index=function(_,k) return store[k] end}) -- The page keeps it over each new().
local function page()
    return StepsPage.new({state=function() return class end,store=now_store,tier=function() return tier end,
        clock=function() return now end})
end
local p=page()
assert(p.title(W)==nil and #p.rows(W)==0)
class='vitalist'
assert(p.title(W)=='Class tree')
local function rows()
    local out={}
    for _,r in ipairs(p.rows(W)) do out[#out+1]=r.label..'|'..r.value end
    return table.concat(out,'\n')
end
-- a new file: the first two skills are open, the others have their price
local FOLDED='Class XP|0 / 25000\nHeal pulse|0 / 60\nVital strike|0 / 60\nPurge|Open: 1000 XP\n'
    ..'Revive|Open: 1000 XP\nSecond wind|Open: 1000 XP\nTriage|Open: 1000 XP\n'
    ..'Good timing|Open: 1000 XP\nField medic|Open: 1000 XP'
assert(rows()==FOLDED,rows())
-- in the tab
local drawn,hovered={},nil
local tab=require('ui.kit.hub_help').new({id='modes',plain=true,words=function() return words end,
    rows={draw=function(specs,focus,detail,status) drawn={specs=specs,focus=focus,detail=detail,status=status} end,
        hovered=function() return hovered end,drop=function() end},
    pages=function() return {p} end,close=function() end,log=function() end})
local function nav(word) now=now+1; tab.nav(word); tab.draw() end -- 1 s between two presses.
local function lit() return drawn.specs[drawn.focus] end
local function go(label)
    for _=1,20 do
        if lit().label==label then return end
        nav('down')
    end
    error('no row '..label)
end
local function enter() tab.enter(p); tab.draw() end
enter()
assert(lit().label=='Class XP' and drawn.status=='Class tree')
local HOW='Raid bosses, Survival Protocol, world tiers, story missions and skills used in a fight give XP. '
nav('select'); assert(drawn.detail==HOW..'At most 2000 XP a day, missions not counted.',drawn.detail)
-- Select unfolds a skill under the focus and folds it again. Without a tier each node needs the first one
go('Heal pulse'); nav('select')
assert(lit().label=='Heal pulse' and rows()==FOLDED:gsub('Vital','Upgrade 1: Cooldown|0 / 10 · Needs Dawn\n'
    ..'Upgrade 2: Healing|0 / 10 · Needs Dawn\nUpgrade 3: Shield|0 / 10 · Needs Dawn\n'
    ..'Upgrade 4: Second heal|0 / 10 · Needs Dawn\nUpgrade 5: Charges|0 / 10 · Needs Dawn\n'
    ..'Mastery: Lifeline|0 / 10 · Needs Dawn\nSlow pulse|60 grade points\n'
    ..'Vital'),rows())
nav('select'); assert(lit().label=='Heal pulse' and rows()==FOLDED)
nav('select'); go('Vital strike'); nav('select') -- One skill at a time: the rows above the focus go.
assert(lit().label=='Vital strike' and #drawn.specs==11 and drawn.focus==3 and writes==0)
go('Upgrade 5: Cost'); nav('left')
assert(drawn.detail=='Vital strike costs 450 Burst, not 600. It needs the difficulty tier Dawn or higher.',drawn.detail)
-- one press, one step. Left and right buy nothing
tier=1; new(HEAD..'vitalist earned=1200 xp=1200\n'); enter()
go('Heal pulse'); nav('select'); go('Upgrade 1: Cooldown')
assert(lit().value=='0 / 10, 500 XP')
local DOES='Heal pulse is ready 3 s sooner. '
for _,word in ipairs({'left','right'}) do
    nav(word); assert(drawn.detail==DOES..'Now 12 s, next step 11.7 s. 500 XP.' and writes==0,drawn.detail)
end
nav('select')
assert(drawn.detail==DOES..'Now 11.7 s, next step 11.4 s. 500 XP.' and writes==1,drawn.detail)
assert(file==HEAD..'vitalist earned=1200 xp=700 heal_pulse=1.0.0.0.0.0\n' and lit().value=='1 / 10, 500 XP',file)
for i,s in ipairs(drawn.specs) do if s.label=='Upgrade 1: Cooldown' then hovered=i end end
nav('click'); hovered=nil
assert(writes==2 and lit().value=='2 / 10 · Needs Dusk' and rows():find('^Class XP|200 / 25000\nHeal pulse|2 / 60\n'))
-- each refusal, in words
local function refused(label,why)
    go(label); nav('select')
    assert(drawn.detail:sub(-#why)==why,label..': '..tostring(drawn.detail))
    assert(writes==2)
end
assert(drawn.detail==DOES..'It needs the difficulty tier Dusk or higher.',drawn.detail)
refused('Upgrade 1: Cooldown','It needs the difficulty tier Dusk or higher.')
tier=2; refused('Upgrade 1: Cooldown','Now 11.4 s, next step 11.1 s. XP missing: 300.'); tier=1
refused('Upgrade 2: Healing','Heal pulse heals 45% of max HP, not 35%. Now 35%, next step 36%. XP missing: 300.')
refused('Second wind','XP missing: 800.')
assert(lit().value=='Open: 1000 XP')
new(HEAD..'vitalist earned=90000 xp=90000 heal_pulse=10.3.0.0.0.0\n')
refused('Upgrade 2: Healing','It needs the difficulty tier Dusk or higher.')
assert(lit().value=='3 / 10 · Needs Dusk')
tier=false -- The tier cannot be told: the steps and the price, why not at Select.
refused('Upgrade 2: Healing','The difficulty tier cannot be read right now.'); assert(lit().value=='3 / 10, 500 XP')
go('Class XP'); nav('select'); assert(lit().value=='90000 / 25000')
new(HEAD..'vitalist earned=9 xp=9\n'); nav('select')
assert(drawn.detail==HOW..'The difficulty tier cannot be read right now.' and lit().value=='9 / 25000',drawn.detail)
tier=6; nav('select'); assert(drawn.detail:find('At most 8000 XP a day',1,true) and lit().value=='9')
new(HEAD..'vitalist earned=90000 xp=90000 heal_pulse=10.3.0.0.0.0\n'); nav('select')
assert(drawn.detail:find('8000',1,true) and lit().value=='90000')
tier=2; nav('select')
assert(drawn.detail=='This class holds 25000 XP, the most it can until Extinction, tier 6. What is over it is lost.')
go('Heal pulse'); go('Upgrade 2: Healing'); full=true; nav('select')
assert(drawn.detail==x.why_write and lit().value=='3 / 10, 500 XP' and writes==2,drawn.detail)
go('Second wind'); nav('select'); assert(drawn.detail==x.why_write and writes==2)
full=false; nav('right'); assert(drawn.detail=='Open: 1000 XP' and writes==2)
nav('select') -- A closed skill opens, then unfolds. A passive has three nodes.
assert(drawn.detail=='Second wind is open.' and lit().value=='0 / 29' and writes==3)
nav('select'); go('Upgrade 1: Healing'); go('Mastery: Faster return'); assert(lit().value=='0 / 9, 3000 XP')
-- the variant: left and right say what it does. Select buys it with grade points and it is on, then switches it.
-- Refused with too few points, none to read, in a fight or while the skill cools down. A passive's costs 90
new(HEAD..'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0\n'); enter(); writes=0
go('Heal pulse'); nav('select'); go('Slow pulse')
local SLOW='Heals 60% more. Its cooldown is 8 s longer.'
assert(lit().value=='60 grade points')
nav('left'); assert(drawn.detail==SLOW and writes==0,drawn.detail)
points=59; nav('select'); assert(drawn.detail=='Grade points missing: 1.' and points==59 and writes==0,drawn.detail)
local have=grades.have
grades.have=function() end; nav('select'); assert(drawn.detail==x.why_grades and writes==0)
grades.have=have; points=100; busy='fight'; nav('select')
assert(drawn.detail==t.why_fight and points==100 and writes==0,drawn.detail)
busy='wait'; nav('select'); assert(drawn.detail=='This tool is ready again in 7 s.' and writes==0,drawn.detail)
busy=nil; nav('select')
assert(drawn.detail=='Slow pulse is on.' and points==40 and spent['class-variant-heal_pulse']==60,drawn.detail)
assert(file==HEAD..'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:on\n' and lit().value=='On',file)
go('Upgrade 1: Cooldown'); nav('left') -- The node's numbers are the variant's: 12 + 8 s.
assert(drawn.detail=='Heal pulse is ready 3 s sooner. Now 20 s, next step 19.7 s. XP missing: 499.',drawn.detail)
go('Slow pulse'); busy='fight'; nav('select'); assert(drawn.detail==t.why_fight and lit().value=='On')
busy=nil; nav('select'); assert(drawn.detail=='Slow pulse is off.' and lit().value=='Off' and points==40)
assert(file==HEAD..'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:off\n',file)
nav('select'); assert(lit().value=='On' and points==40 and writes==3)
full=true; nav('select'); assert(drawn.detail==x.why_write and lit().value=='On'); full=false
-- a skill open from the start with no line, a spend whose write failed: the next Select finds it paid
new(HEAD); points,spent=100,{}; go('Vital strike'); nav('select'); go('Blood price')
full=true; nav('select'); assert(drawn.detail==x.why_write and points==40 and lit().value=='60 grade points')
full=false; nav('select'); assert(drawn.detail=='Blood price is on.' and points==40,drawn.detail)
assert(file==HEAD..'vitalist earned=0 xp=0 vital_strike=0.0.0.0.0.0:on\n',file)
new(HEAD..'vitalist earned=0 xp=0 second_wind=0.0.0\n'); go('Second wind'); nav('select'); go('Last breath')
assert(lit().value=='90 grade points')
-- a node whose last step does not exist yet, a full one and one that sells nothing
local function note(id,bought,node)
    for c in pairs(Skills.OF) do for _,s in ipairs(Skills.list(c)) do if s==id then class=c end end end
    new(HEAD..class..' earned=1 xp=99999 '..id..'='..bought..'\n')
    local alone=page()
    local function find(at) for _,r in ipairs(alone.rows(W)) do if r.id==at then return r end end end
    find(id).select()
    local r=find(id..'_'..node)
    return select(2,r.step(1)),r.label..'|'..r.value
end
tier=6
local function says(id,bought,node,want,value)
    local text,row=note(id,bought,node)
    assert(text==want,id..' '..node..': '..text)
    assert(not value or row==value,row)
end
says('heal_pulse','10.10.10.10.10.0',6,
    'Heal pulse heals 100% of max HP, not 45%. The last one: HP stays above 0 for 5 s, once every 60 s. '
    ..'Now 49.05%, next step 55.05%. 3000 XP.','Mastery: Lifeline|0 / 10, 3000 XP')
says('heal_pulse','10.10.10.10.10.9',6,'Heal pulse heals 100% of max HP, not 45%. The last one: HP stays above 0 '
    ..'for 5 s, once every 60 s. Now 103.01%, next step 109%. 12000 XP.','Mastery: Lifeline|9 / 10, 12000 XP')
says('vital_strike','10.10.10.10.10.0',6,
    'Vital strike heals 40% of max HP, not 20%. The last one: healing over full HP fills your shield. '
    ..'Now 20%, next step 22%. 3000 XP.','Mastery: Overflow|0 / 10, 3000 XP')
says('mending_field','10.10.10.10.10.9',6,
    'Mending field heals 7.5% of max HP each second, not 5%. Its last step comes later.','Mastery: Healing|9 / 9')
says('heal_pulse','10.0.0.0.0.0',1,DOES..'All steps are bought.','Upgrade 1: Cooldown|10 / 10')
says('heal_pulse','10.10.10.10.3.0',5,
    'Each step makes Heal pulse 1% stronger. The last one: Heal pulse holds two charges. 1600 XP.',
    'Upgrade 5: Charges|3 / 10, 1600 XP')
says('long_shot','10.10.10.10.10.0',6,'This node comes with a later version of SBO.','Mastery: Damage|Later')
says('slow_field','10.10.10.0.10.0',6,
    'Each step makes Slow field 1% stronger. 3000 XP. Its last step comes later.','Mastery: Time|0 / 9, 3000 XP')
says('counter_window','10.10.0.0.0.0',3,'Counter window makes the perfect window 140 ms longer, not 100 ms. '
    ..'Now 0.1 s, next step 0.104 s. 1000 XP.','Upgrade 3: Wider window|0 / 10, 1000 XP')
says('counter_window','10.10.10.0.0.0',4,
    'Each step makes Counter window 1% stronger. The last one: a perfect dodge takes 1 balance. 800 XP.',
    'Upgrade 4: On a dodge|0 / 10, 800 XP')
says('counter_window','10.10.10.10.0.0',5,'Counter window: a perfect parry strikes back for 150% of your attack. '
    ..'Now 0%, next step 15%. 1600 XP.','Upgrade 5: Strike back|0 / 10, 1600 XP')
says('counter_window','10.10.10.10.10.0',6,'Each step makes Counter window 1% stronger. '
    ..'The last one: a perfect parry takes 3 balance, adds 1 s. 3000 XP.',
    'Mastery: Perfect form|0 / 10, 3000 XP')
-- what the nodes say: the sentence, then now and next
for _,c in ipairs({
    {'heal_pulse','10.10.10.0.0.0',4,'Heal pulse heals another 15% of max HP after 5 s. Now 0%, next step 1.5%.'},
    {'vital_strike','10.10.10.0.0.0',4,'Vital strike deals 750% of your attack, not 600%. Now 600%, next step 615%.'},
    {'purge','10.10.0.0.0.0',3,'Purge also heals 10% of max HP. Now 0%, next step 1%.'},
    {'purge','10.10.10.0.0.0',4,'Purge cuts damage by 35%, not 25%. Now 25%, next step 26%.'},
    {'purge','10.10.10.10.0.0',5,
        'Purge: for 5 s no hit can stun you, throw you or knock you down. Now 0 s, next step 0.5 s.'},
    {'purge','10.10.10.10.10.0',6,'Purge gives back 200 Burst. Now 0, next step 20. 3000 XP.'},
    {'revive','0.0.0.0.0.0',1,'Revive is ready 10 s sooner. Now 60 s, next step 59 s.'},
    {'revive','10.0.0.0.0.0',2,'Revive heals in 4 s, not in 6 s. Now 6 s, next step 5.8 s.'},
    {'revive','10.10.0.0.0.0',3,'Revive heals 100% of max HP, not 80%. Now 80%, next step 82%.'},
    {'revive','10.10.10.0.0.0',4,
        'Revive also cuts the damage you take by 35% for 6 s. Now 0%, next step 3.5%.'},
    {'revive','10.10.10.10.0.0',5,'Revive costs 900 Burst, not 1200. Now 1200, next step 1170.'},
    {'revive','10.10.10.10.10.0',6,'Revive also heals 100% of max HP at once. Now 0%, next step 10%. 3000 XP.'},
    {'mending_field','10.10.0.0.0.0',3,'Mending field reaches 6 m, not 4 m. Now 4 m, next step 4.2 m.'},
    {'mending_field','10.10.10.0.0.0',4,
        'Mending field also cuts the damage you take inside by 10%. Now 0%, next step 1%.'},
    {'mending_field','0.0.0.0.0.0',6,
        'Mending field heals 7.5% of max HP each second, not 5%. Now 5%, next step 5.25%. 3000 XP. '
        ..'Its last step comes later.'},
    -- Three values by tier band: this node's part alone, with a filler bought before it.
    {'stasis','0.0.2.5.0.0',3,
        'Stasis lasts up to 1 s longer against enemies of tier 3 and up. Now +0.21 s, next step +0.315 s.'},
    {'sentry','10.10.10.0.0.0',4,'Sentry hits every 700 ms, not every 1000 ms. Now 1 s, next step 0.97 s.'},
    {'sentry','10.10.10.10.0.0',5,'Each step makes Sentry 1% stronger. The last one: Sentry: two at the same time.'},
    {'shield_boost','10.10.10.0.0.0',4,'Shield boost fills the shield again after 8 s. Now 0%, next step 10%.'},
    {'shield_boost','10.10.10.10.10.0',6,
        'Shield boost also fills 5% of the shield each second. Now 0%, next step 0.5%.'},
    {'brace','10.10.10.10.10.0',6,'Brace also raises attack by 20% for 10 s. The last one: '
        ..'nothing staggers you or knocks you down. Now 0%, next step 2%. 3000 XP.'},
    {'challenge','10.0.0.0.0.0',2,'Challenge reaches 16 m, not 12 m. Now 12 m, next step 12.4 m.'},
    {'challenge','10.10.10.0.0.0',4,'Challenge fills 5% of the shield for each enemy. Now 0%, next step 0.5%.'},
    {'challenge','10.10.10.10.10.0',6,
        'Challenge: each enemy takes 20% more damage from everyone. Now 0%, next step 2%.'},
    {'drop_strike','10.10.10.0.0.0',4,"Drop strike breaks 45% of a shield, 22.5% of a boss's. "
        .."Now 30%, next step 31.5%."},
    {'drop_strike','10.10.10.10.10.0',6,'Drop strike hits elites and bosses for another 500%. The last one: a kill '
        ..'refunds Burst and cooldown. Now 0%, next step 50%. 3000 XP.'},
    {'frenzy','10.10.0.0.0.0',3,'Frenzy: each hit adds 3% attack, 30% at most. Now 2%, next step 2.1%.'},
    {'frenzy','10.10.10.10.0.0',5,'Frenzy also makes your attacks 10% faster. Now 0%, next step 1%.'},
    {'frenzy','10.10.10.10.10.0',6,
        'Frenzy lasts 2 s longer for each kill, 20 s at most. Now 0 s, next step 0.2 s. 3000 XP.'},
    {'chain_reaction','0.0.0',1,
        'Chain reaction: a kill makes your active skills ready 3 s sooner, not 2 s. Now 2 s, next step 2.1 s.'},
    {'chain_reaction','10.0.0',2,"Each step makes Chain reaction 1% stronger. The last one: a boss's broken shield "
        ..'counts as a kill.'},
    {'chain_reaction','10.10.0',3,'Chain reaction: a kill also gives 80 Burst. Now 0, next step 8. 3000 XP.'},
    {'executioner','0.0.0',1,
        'Executioner: enemies low on HP take 25% more damage from you, not 20%. Now 20%, next step 20.5%.'},
    {'executioner','10.0.0',2,'Executioner works on enemies under 40% HP, not 30%. Now 30%, next step 31%.'},
    {'momentum','0.0.0',1,'Momentum: the next hit does 65% more damage, not 50%. Now 50%, next step 51.5%.'},
    {'momentum','10.0.0',2,
        'Each step makes Momentum 1% stronger. The last one: it counts for the next two hits.'},
    {'blood_rush','0.0.0',1,'Blood rush: a kill heals 4% of max HP, not 3%. Now 3%, next step 3.1%.'},
    {'blood_rush','10.0.0',2,
        'Blood rush: an elite or a boss heals another 6% of max HP. Now 0%, next step 0.6%.'},
    {'guard_slam','10.10.0.0.0.0',3,
        'Guard slam fills 20% of the shield for each enemy, 60% at most. Now 15%, next step 15.5%.'},
    {'guard_slam','10.10.10.10.10.0',6,
        'Guard slam takes 3 balance from each enemy it hits. Now 0, next step 0. 3000 XP.'},
    {'barrier','10.10.0.0.0.0',3,'Barrier also cuts all damage by 15% for 14 s. Now 0%, next step 1.5%.'},
    {'barrier','10.10.10.10.0.0',5,
        'Each step makes Barrier 1% stronger. The last one: Barrier also slows enemies around it by 30%.'},
    {'beta_battery','10.10.0.0.0.0',3,'Beta battery also heals 10% of max HP. Now 0%, next step 1%.'},
    {'beta_battery','10.0.0.0.0.0',2,'Beta battery gives 400 Beta, not 300. Now 300, next step 310.'},
    {'shockwave','10.10.10.0.0.0',4,'Shockwave strikes again after 2 s. Now 0%, next step 60%.'},
    {'ricochet','10.10.10.10.0.0',5,'Ricochet: each melee hit heals 0.5% of max HP. Now 0%, next step 0.05%.'},
    {'scanner','10.10.0.0.0.0',3,'Scanner: the marked enemy takes 35% more damage, not 26%. Now 26%, next step 26.9%.'},
    {'scanner','10.10.10.0.0.0',4,
        'Each step makes Scanner 1% stronger. The last one: Scanner also affects a second enemy.'},
    {'long_shot','10.10.0.0.0.0',3,'Long shot hits after 400 ms, not 1000 ms. Now 1 s, next step 0.94 s.'},
    {'counter_window','10.10.0.0.0.0',3,
        'Counter window makes the perfect window 140 ms longer, not 100 ms. Now 0.1 s, next step 0.104 s.'},
    {'surge','10.10.0.0.0.0',3,'Surge raises attack by 25%, not 15%. Now 15%, next step 16%.'},
    {'blink_strike','10.10.0.0.0.0',3,'Blink strike reaches 20 m, not 15 m. Now 15 m, next step 15.5 m.'},
    {'blink_strike','10.10.10.0.0.0',4,'Blink strike crits with a chance of 100%. The last one: it lands behind '
        ..'the enemy. Now 0%, next step 10%.'},
    {'blink_strike','10.10.10.10.10.0',6,'Each step makes Blink strike 1% stronger. The last one: '
        ..'strikes three enemies or one three times. 3000 XP.'},
    {'afterimage','10.10.0.0.0.0',3,'Afterimage stuns the attacker for 3 s, not 2 s. Now 2 s, next step 2.1 s.'},
    {'afterimage','10.10.10.0.0.0',4,'Afterimage: each hit it stops fills 20% of the shield. Now 0%, next step 2%.'},
    {'afterimage','10.10.10.10.0.0',5,
        'Each step makes Afterimage 1% stronger. The last one: it stops two hits. 1600 XP.'},
    {'afterimage','10.10.10.10.10.0',6,
        'Afterimage: each hit it stops strikes back for 300% of your attack. Now 0%, next step 30%.'},
    {'rhythm','0.0.0',1,'Rhythm gives 130 Burst, not 100. Now 100, next step 103.'},
    {'quick_hands','0.0.0',1,
        'Quick hands makes your active skills ready 1.5 s sooner, not 1 s. Now 1 s, next step 1.05 s.'},
    {'quick_hands','10.0.0',2,'Quick hands also gives 20 Beta. Now 0, next step 2.'},
    {'flow','0.0.0',1,'Each step makes Flow 1% stronger. The last one: it grows with every 4 hits.'},
    {'flow','10.0.0',2,'Flow adds up to 21% damage, not 15%. Now 15%, next step 15.6%.'},
    {'even_keel','0.0.0',1,
        'Even keel: 12% more damage over 50% HP, 12% less taken under it. Now 10%, next step 10.2%.'},
    {'even_keel','10.0.0',2,
        'Even keel also makes your attacks 5% faster over 50% HP. Now 0%, next step 0.5%.'},
    {'stasis','10.0.0.0.0.0',2,'Stasis also gives 100 Beta. Now 0, next step 10.'},
    {'stasis','10.10.2.0.0.0',3,
        'Stasis lasts up to 1 s longer against enemies of tier 3 and up. Now +0.2 s, next step +0.3 s.'},
    {'shield_breaker','10.0.0.0.0.0',2,
        "Shield breaker breaks 45% of a shield, 25% of a boss's. Now 35%, next step 36%."},
    {'shield_breaker','10.10.0.0.0.0',3,'Shield breaker also stuns. Now 0.1 s, next step 0.24 s.'},
    {'slow_field','10.10.0.0.0.0',3,
        'Slow field lasts up to 2 s longer against enemies of tier 3 and up. Now +0 s, next step +0.2 s.'},
    {'slow_field','10.10.10.0.0.0',5,'Slow field reaches 13.5 m, not 9 m. Now 9 m, next step 9.45 m.'},
    {'triage','0.0.0',1,'Triage makes your heals 40% stronger, not 30%. Now 30%, next step 31%. 300 XP.'},
    {'triage','10.0.0',2,'Triage works under 50% HP, not 35%. Now 35%, next step 36.5%.'},
    {'triage','10.10.0',3,
        'Triage: such a heal also cuts the damage you take by 50% for 3 s. Now 0%, next step 5%. 3000 XP.'},
    {'good_timing','0.0.0',1,'Good timing heals 4% of max HP, not 3%. Now 3%, next step 3.1%.'},
    {'good_timing','10.0.0',2,'Good timing heals 5% of max HP, not 4%. Now 4%, next step 4.1%.'},
    {'good_timing','10.10.0',3,'Good timing also makes Heal pulse ready 2 s sooner. Now 0 s, next step 0.2 s.'},
    {'counter_plate','0.0.0',1,'Counter plate fills 14% of the shield, not 10%. Now 10%, next step 10.4%.'},
    {'counter_plate','10.0.0',2,'Counter plate also works on a perfect dodge. Now 0%, next step 10%.'},
    {'counter_plate','10.10.0',3,
        'Counter plate also cuts the next hit by 50%, within 5 s. Now 0%, next step 5%. 3000 XP.'},
    {'stand_together','10.10.0',3,'Stand together cuts damage by 16%, not 12%. Now 12%, next step 12.4%. 3000 XP.'},
    {'last_plate','0.0.0',1,'Last plate is ready 10 s sooner. Now 45 s, next step 44 s.'},
    {'last_plate','10.0.0',2,'Last plate also stuns. Now 0.1 s, next step 0.24 s.'},
    {'last_plate','10.10.0',3,
        'Last plate also fills 100% of the shield, every 90 s. Now 0%, next step 10%. 3000 XP.'},
    {'surrounded','0.0.0',1,
        'Surrounded cuts damage by 6% for each enemy close to you, 24% at most. Now 5%, next step 5.1%.'},
    {'surrounded','10.0.0',2,'Surrounded reaches 10 m, not 8 m. Now 8 m, next step 8.2 m.'},
    {'surrounded','10.10.0',3,
        'Surrounded cuts up to 30%. Each enemy adds 3% damage, 15% at most. Now 0%, next step 0.3%. 3000 XP.'},
    {'field_medic','0.0.0',1,'Field medic: potions heal 30% more, not 20%. Now 20%, next step 21%.'},
    {'field_medic','10.0.0',2,'Each step makes Field medic 1% stronger. '
        ..'The last one: potions also end skill and shield blocks. 600 XP.'},
    {'field_medic','10.10.0',3,'Each step makes Field medic 1% stronger. '
        ..'The last one: every second potion is free. 3000 XP.'},
    {'second_wind','10.0.0',2,'Second wind is ready again after 180 s, not 240 s. Now 240 s, next step 234 s.'}}) do
    local text=note(c[1],c[2],c[3])
    assert(text:sub(1,#c[4])==c[4],c[1]..' '..c[3]..': '..text)
end
-- a node that raises a number and brings more with its tenth step says both and has the number's kind. What the tenth
-- step brings is said by the name that stands in last, else by the skill's one sentence for it
local function made(id,i,node,want,kind)
    local was=Nodes[id].nodes[i]
    Nodes[id].nodes[i]=node
    local text=note(id,'10.10.10.10.10.0',i)
    assert(text:sub(1,#want)==want and StepsPage.kind(id,node)==kind,id..' '..StepsPage.kind(id,node)..': '..text)
    Nodes[id].nodes[i]=was
end
made('scanner',6,{to={mark=45},last={also=9101222}},'Scanner: the marked enemy takes 45% more damage, not 35%. '
    ..'The last one: Scanner also affects a second enemy. Now 35%, next step 36%. 3000 XP.','damage')
made('scanner',6,{to={mark=45},last={charges=2}},'Scanner: the marked enemy takes 45% more damage, not 35%. '
    ..'The last one: Scanner holds two charges. Now 35%, next step 36%.','damage')
made('shockwave',6,{last={again=true}},
    'Each step makes Shockwave 1% stronger. The last one: Shockwave strikes again after 2 s. 3000 XP.','damage')
made('shockwave',6,Nodes.shockwave.nodes[6],'Each step makes Shockwave 1% stronger. '
    ..'The last one: every third one hits twice and takes 2 balance. 3000 XP.','damage')
made('ricochet',6,Nodes.ricochet.nodes[6],
    'Each step makes Ricochet 1% stronger. The last one: every hit jumps twice. 3000 XP.','targets')
-- every node whose tenth step brings something says so
for id,e in pairs(Nodes) do for i,node in ipairs(e.nodes) do
    assert((StepsPage.does(t,id,i):find('The last one: ',1,true)~=nil)==(node.last~=nil),id..' '..i)
end end
-- the balance of Guard slam in whole points, as the game takes it
local whole={}
for step=0,9 do
    local from,to=note('guard_slam','10.10.10.10.10.'..step,6):match('Now (.-), next step (.-)%. ')
    assert(step==0 or from==whole[step],step..': '..from)
    whole[step+1]=to
end
assert(table.concat(whole,' ')=='0 0 0 1 1 1 2 2 2 3',table.concat(whole,' '))
-- every step of every node that raises a number shows another number, but for that balance
for id,e in pairs(Nodes) do for i,node in ipairs(e.nodes) do
    for step=0,node.to and (node.sold or 10)-1 or -1 do
        local list={}
        for n,other in ipairs(e.nodes) do list[n]=n<i and (other.sold or 10) or n==i and step or 0 end
        local said=note(id,table.concat(list,'.'),i)
        local from,to=said:match('Now (.-), next step (.-)%. ')
        assert(from and (from~=to or id=='guard_slam' and i==6),id..' '..i..': '..said)
    end
end end
-- the delays and the slow of those sentences are the rows'
local row={}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    for _,c in ipairs(r[4]) do row[r[2]..'.'..c[1]]=c[3] end
end
assert(row['SBOClass_AfterGlow.StartDelayTime']==5 and row['SBOClass_ShieldAgain.StartDelayTime']==8
    and row['SBOClass_ShockAgain.StartDelayTime']==2
    and row['SBOClass_BarrierSlow.ActionValue1']:find('"TimeScaleValue":-30',1,true))
-- the double click of a still mouse: rows move when a skill folds, so the second one within 0.5 s buys nothing
class,tier='vitalist',6
local FILE=HEAD..'vitalist earned=400000 xp=400000 heal_pulse=10.10.10.10.0.0 vital_strike=10.10.10.10.10.0\n'
new(FILE); enter(); writes=0
go('Heal pulse'); nav('select'); go('Vital strike')
hovered=drawn.focus
local function click(after) now=now+after; tab.tick(after); tab.draw(); tab.nav('click'); tab.draw() end
click(1); assert(lit().label=='Vital strike' and drawn.specs[hovered].label~='Vital strike','the rows moved')
click(0.2); assert(writes==0 and file==FILE,'the second click of a double click')
-- The variant row stands where the mastery stood before the variants.
points,spent=60,{}
click(0.6); assert(writes==1 and file:find('vital_strike=10.10.10.10.10.0:on',1,true),'a later click buys')
-- every slot, wherever the list stands and whether the hover scrolled it first: the second click buys a step of the
-- node that the first one bought, or nothing. No grade points: a variant row buys nothing. A page has 16 rows at most:
-- the XP, eight skills, six nodes and a variant. 11 are shown at once
local steps=0
points,spent=0,{}
for _,skill in ipairs({'heal_pulse','vital_strike','second_wind'}) do for start=1,16 do
    for _,hover in ipairs({false,true}) do for slot=1,11 do
        new(skill=='second_wind' and FILE:gsub('\n$',' second_wind=0.0.0\n') or FILE)
        p=page()
        for _,r in ipairs(p.rows(W)) do if r.id==skill then r.select() end end
        now,hovered=now+10,nil
        tab.enter(p,function(r) return r.id==p.rows(W)[math.min(start,#p.rows(W))].id end); tab.draw()
        hovered=slot
        if hover then tab.tick(0.2); tab.draw() end
        local under=drawn.specs[slot]
        if under then
            tab.nav('click'); tab.draw()
            local once=file
            click(0.2)
            local node=under.label:find(': ',1,true)
            if node then assert(drawn.specs[slot].label==under.label,'the row moved away from the mouse') end
            assert(node or file==once,under.label..': its second click bought')
            if file~=once then steps=steps+1 end
        end
    end end
end end
assert(steps>0)
-- a file that does not read: one row with why, nothing written
writes=0
for state,set in pairs({broken=function() new('what') end,held=function() held=true new(nil) end}) do
    set(); enter()
    assert(#drawn.specs==1 and lit().label=='Class progress cannot be read')
    nav('select'); assert(drawn.detail==x['why_'..state] and writes==0,state)
    held=false
end
-- the same at a press on a node when the file goes while the page stands
new(HEAD..'vitalist earned=99 xp=9999\n')
p.rows(W)[2].select(); now=now+1
for _,r in ipairs(p.rows(W)) do if r.id=='heal_pulse_1' then
    store.state=function() return 'held' end
    store.of=function() end
    store.buy=function() return false,'held' end
    local ok,text=r.select(); assert(ok==false and text==x.why_held,text)
end end
-- no space after a Chinese or Japanese full stop, one after any other; the player's language
new(HEAD); words,tier=T.ja,nil
local _,text=p.rows(T.ja)[1].select()
assert(text==T.ja.classes.steps.how..T.ja.classes.steps.daily:format(2000),text)
_,text=p.rows(T.de)[1].select(); assert(text:find('%. %u'),text)
-- every reason store.lua and steps.lua give has its words. The page never asks for a skill of another class and knows
-- an open skill, a full and a later node itself
local function source(path)
    local h=assert(io.open('mod/StellarBladeOnline/Scripts/fight/classes/progress/'..path,'rb'))
    local s=h:read('a'); h:close()
    return s
end
local given,n={broken=true,held=true},0
for why in (source('store.lua')..source('steps.lua')):gmatch("return [^\n]-'(%a+)'") do given[why]=true end
for _,why in ipairs({'tier','unread','xp','closed','write','broken','held','points','grades'}) do
    assert(given[why] and x['why_'..why] and StepsPage.why(t,why,7)~=why,why..': no words')
end
for k in pairs(x) do
    local why=k:match('^why_(%a+)$')
    if why then n=n+1; assert(given[why],k..': nobody gives it') end
end
assert(n==10,n..' reasons')
assert(StepsPage.why(t,'sbo off is active')=='sbo off is active')
-- the helpers the tree screen (ui/tree/model.lua) shares: the same words as the rows
class,tier='vitalist',2
new(HEAD..'vitalist earned=9000 xp=9000 heal_pulse=10.3.0.0.0.0\n')
p=page()
for _,r in ipairs(p.rows(W)) do if r.id=='heal_pulse' then r.select() end end
local row2
for _,r in ipairs(p.rows(W)) do if r.id=='heal_pulse_2' then row2=r end end
local part=store.of('vitalist')
assert(type(StepsPage.note)=='function' and type(StepsPage.value)=='function' and type(StepsPage.kind)=='function')
assert(row2.value==StepsPage.value(x,'heal_pulse',2,part.skills.heal_pulse,2,W.difficulty))
assert(select(2,row2.step(1))==StepsPage.note(t,'heal_pulse',2,part,2,W.difficulty))
assert(row2.label==x.node:format(2,StepsPage.word(x,'heal_pulse',2)))
-- the way to the tree screen: with o.screen the first row opens it, once a Select; its refusal in words
local opened,answer=0,{true}
local function screen_page()
    return StepsPage.new({state=function() return class end,store=now_store,tier=function() return tier end,
        clock=function() return now end,screen=function() opened=opened+1 return table.unpack(answer) end})
end
local before={}
for _,r in ipairs(page().rows(W)) do before[#before+1]=r.id end
local sp=screen_page()
local list=sp.rows(W)
assert(list[1].id=='screen' and list[1].label==t.screen.row and list[1].value=='',list[1].id)
assert(select(2,list[1].step(1))==t.screen.row_note and opened==0)
local ok,said=list[1].select(); assert(ok==true and opened==1,tostring(said))
answer={false,'busy'}
ok,said=list[1].select(); assert(ok==false and said==t.screen.why_busy and opened==2,said)
answer={false,'class'}
ok,said=list[1].select(); assert(ok==false and said==t.why_class,said)
answer={false,'broken'}
ok,said=list[1].select(); assert(ok==false and said==x.why_broken,said)
for i,id in ipairs(before) do assert(list[i+1] and list[i+1].id==id,id) end
assert(#list==#before+1)
class=nil; assert(#sp.rows(W)==0); class='vitalist'
print('classes steps_page_test ok')
