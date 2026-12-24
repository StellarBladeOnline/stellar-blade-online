-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/steps.lua over skill_nodes.lua: every skill with no step and with all its steps, the examples
-- of the arithmetic, the limits (3 s, 18 % from fillers, healing, less damage), the prices and their sum, every reason
-- a step is refused, the tool use.lua starts, the skills of a class. What a made-up node's tenth step brings.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Nodes=require('fight.classes.progress.skill_nodes')
local Steps=require('fight.classes.progress.steps')
local Skills=require('fight.classes.burst.skills')
local Classes=require('fight.classes.classes')

local function near(a,b) return math.abs(a-b)<1e-9 end
local function list(text) -- '10.5.0.0.0.0' as the file has it.
    local out={}
    for n in text:gmatch('%d+') do out[#out+1]=math.tointeger(tonumber(n)) end
    return out
end
local function show(v) -- A value as text: the number names in order, lists with a slash.
    if type(v)=='number' then return ('%.10g'):format(v) elseif type(v)~='table' then return tostring(v) end
    local out={}
    for i,x in ipairs(v) do out[i]=show(x) end
    return table.concat(out,'/')
end
-- Every step a skill sells, in order: bought before it, the node, the step.
local function walk(id,see)
    local bought={}
    for n in ipairs(Nodes[id].nodes) do bought[n]=0 end
    for n,node in ipairs(Nodes[id].nodes) do
        for s=1,node.sold or 10 do
            see(bought,n,s)
            bought[n]=s
        end
    end
    return bought
end

-- The skills of a class: the actives as on the buttons, then the passives. Each has an entry and no entry is spare.
assert(table.concat(Skills.list('vitalist'),' ')=='heal_pulse vital_strike purge revive second_wind triage good_timing '
    ..'field_medic')
assert(table.concat(Skills.list('splicer'),' ')=='stasis shield_breaker slow_field')
local IDS,left={},{}
for id in pairs(Nodes) do left[id]=true end
for _,c in ipairs(Classes.LIST) do
    for _,id in ipairs(Skills.list(c.id)) do
        assert(left[id],id)
        left[id]=nil
        IDS[#IDS+1]=id
    end
end
assert(next(left)==nil and #IDS==41)

-- No step, then every sold step: cost, cooldown, reach, charges, then the skill's numbers.
local WANT={
    heal_pulse={'500 12 nil 1 heal=35 shield=0 later=0','500 9 nil 2 heal=109 shield=40 later=15'},
    vital_strike={'600 8 nil 1 rate=6 heal=15 shield=0','450 6 nil 1 rate=7.5 heal=40 shield=15 over=true'},
    purge={'400 10 nil 1 less=25 time=6 heal=0 safe=0 burst=0',
        '400 8 nil 1 less=35 time=9 heal=10 safe=5 burst=200'},
    revive={'1200 60 nil 1 heal=80 time=6 beat=6 cover=0 now=0','900 50 nil 1 heal=100 time=4 beat=4 cover=35 now=100'},
    mending_field={'600 15 nil 1 heal=2.5 shield=0 size=4 cover=0',
        '600 12 nil 2 heal=3.95125 shield=40 size=6 cover=10'},
    sentry={'500 12 15 1 time=12 hit=0.5 every=1','500 10 15 1 time=16 hit=0.826 every=0.7'},
    shield_boost={'500 18 nil 1 time=15 more=0.5 again=0 drip=0','400 15 nil 1 time=20 more=0.75 again=100 drip=5'},
    brace={'400 15 nil 1 time=8 less=35 shield=0 attack=0','400 13 nil 2 time=10.9 less=45 shield=40 attack=0.2'},
    challenge={'300 12 nil 1 time=6 reach=12 less=10 fill=0 mark=0',
        '300 10 nil 1 time=8 reach=16 less=20 fill=5 mark=20'},
    guard_slam={'600 10 nil 1 rate=6 reach=5 fill=15 fourth=15 balance=0',
        '450 8 nil 1 rate=8.5 reach=7 fill=20 fourth=0 balance=3'},
    counter_plate={'nil nil nil 1 shield=10 dodge=0 half=0','nil nil nil 1 shield=14 dodge=100 half=50'},
    stand_together={'nil nil nil 1 less=8 below=100','nil nil nil 1 less=16 below=100'},
    last_plate={'nil 45 nil 1 stun=0.1 elite=0.1 boss=0 refill=0 again=90',
        'nil 35 nil 1 stun=1.5 elite=0.75 boss=1 refill=100 again=90'},
    surrounded={'nil nil nil 1 each=5 most=20 size=8 hit=0 hits=0','nil nil nil 1 each=6 most=30 size=10 hit=3 hits=15'},
    barrier={'500 15 nil 1 time=10 less=0 shield=0','500 12 nil 1 time=15.26 less=30 shield=40'},
    beta_battery={'500 20 nil 1 beta=300 heal=0 shield=0','500 17 nil 2 beta=472 heal=10 shield=40'},
    shockwave={'500 8 6 1 hit=4.5 reach=6 again=0','500 6 9 2 hit=7.08 reach=9 again=6'},
    ricochet={'500 18 nil 1 time=10 hit=0.35 size=6 heal=0','500 15 nil 1 time=14 hit=0.545 size=9 heal=0.5'},
    drop_strike={'600 10 nil 1 rate=8 breaks=30 boss=15 stun=0.1 elite=0.1 extra=0',
        '450 8 nil 1 rate=10 breaks=45 boss=22.5 stun=1.5 elite=0.75 extra=5'},
    frenzy={'600 20 nil 1 time=8 stack=0.02 heal=0 speed=0 kill=0 most=20',
        '600 17 nil 1 time=11 stack=0.03 heal=1 speed=10 kill=2 most=20'},
    chain_reaction={'nil nil nil 1 sooner=2 burst=0','nil nil nil 1 sooner=3.27 burst=80 boss=true'},
    executioner={'nil nil nil 1 deals=20 under=30','nil nil nil 1 deals=40 under=40'},
    momentum={'nil nil nil 1 bonus=0.5 time=10','nil nil nil 1 bonus=1.09 time=10 two=true'},
    blood_rush={'nil nil nil 1 heal=3 elite=0','nil nil nil 1 heal=4.36 elite=6 over=true'},
    scanner={'400 15 15 1 time=10 mark=26','300 12 15 1 time=15.26 mark=44'},
    long_shot={'600 10 40 1 hit=7 after=1 reach=40','600 8 60 2 hit=9.81 after=0.4 reach=60'},
    counter_window={'300 15 nil 1 time=8 longer=0.1 balance=1 strike=0',
        '300 13 nil 1 time=12.98 longer=0.14 balance=2 strike=1.5 dodge=true extend=true'},
    surge={'600 20 nil 1 time=10 attack=0.15 heal=1.5 shield=0 speed=0',
        '600 17 nil 1 time=13 attack=0.25 heal=2 shield=40 speed=15 extend=true'},
    blink_strike={'500 8 nil 1 rate=5 reach=15 crit=0',
        '500 6 nil 2 rate=7.67 reach=20 crit=100 cast=SBOClass_BlinkVanish'},
    afterimage={'400 15 nil 1 time=6 stun=2 elite=1 shield=0 strike=0',
        '400 12 nil 1 time=8.72 stun=3 elite=1.5 shield=20 strike=3'},
    rhythm={'nil nil nil 1 burst=100 heal=0','nil nil nil 1 burst=200 heal=2'},
    quick_hands={'nil nil nil 1 sooner=1 beta=0','nil nil nil 1 sooner=2.5 beta=20'},
    flow={'nil nil nil 1 add=3 most=15 hits=5 hold=10','nil nil nil 1 add=3.27 most=30 hits=4 hold=10 half=true'},
    even_keel={'nil nil nil 1 power=10 guard=10 speed=0','nil nil nil 1 power=15 guard=15 speed=5 both=true'},
    stasis={'500 15 15 1 normal=4/3/2 elite=2.5/1.9/1.3 boss=1.5/1.1/0.8 beta=0',
        '500 12 15 2 normal=4.72/4.72/3.54 elite=2.95/2.95/2.242 boss=1.77/1.77/1.298 beta=100'},
    shield_breaker={'500 10 6 1 breaks=35 boss=20 stun=0.1 elite=0.1 shield=0 reach=6',
        '500 8 9 1 breaks=45 boss=25 stun=1.5 elite=0.75 shield=40 reach=9'},
    slow_field={'600 18 9 1 time=8/6/4 heal=0 reach=9','600 15 13.5 1 time=8.72/8.72/6.54 heal=10 reach=13.5'},
    second_wind={'nil 240 nil 1 heal=45','nil 126 nil 1 heal=60'},
    triage={'nil nil nil 1 extra=30 share=35 less=0','nil nil nil 1 extra=40 share=50 less=50'},
    good_timing={'nil nil nil 1 heal=3 sooner=0','nil nil nil 1 heal=5 sooner=2'},
    field_medic={'nil nil nil 1 extra=20 count=2','nil nil nil 1 extra=35.4 count=2 clear=true free=true'},
}
local function shape(id,bought,like)
    local v=Steps.values(id,bought)
    local out={}
    for i,name in ipairs({'cost','cooldown','near','charges'}) do out[i]=v[name] and show(v[name]) or 'nil' end
    for name in like:gmatch('(%a+)=') do out[#out+1]=name..'='..show(v[name]) end
    return table.concat(out,' ')
end
for _,id in ipairs(IDS) do
    local first,all=table.unpack(WANT[id])
    local n=0
    for name in pairs(Nodes[id].numbers) do assert(first:find(' '..name..'=',1,true),id..' '..name) n=n+1 end
    assert(select(2,first:gsub('=',''))==n,id)
    local got=shape(id,nil,first)
    assert(got==first and shape(id,{},first)==first,id..': '..got)
    got=shape(id,walk(id,function() end),all)
    assert(got==all,id..': '..got)
end

-- The examples: 4 of 10 steps, half a node, a filler, a filler and nine steps of the mastery.
for text,want in pairs({['4.0.0.0.0.0']={'cooldown',10.8},['10.5.0.0.0.0']={'heal',40},
        ['10.10.10.10.5.0']={'heal',47.25},['10.10.10.10.10.9']={'heal',103.005}}) do
    assert(near(Steps.values('heal_pulse',list(text))[want[1]],want[2]),text)
end
-- Steps that are not sold give nothing, from a file that has them all the same.
assert(near(Steps.values('mending_field',list('0.0.0.0.0.10')).heal,2.5+1.25*0.9))
assert(Steps.values('long_shot',list('0.0.0.0.0.10')).hit==7)

-- The live fields: a number times its factor, one value a band, no field twice in all skills.
local function field(id,bought,row,name)
    for _,r in ipairs(Steps.rows(id,bought)) do if r[1]=='SBOClass_'..row and r[2]==name then return r[3] end end
end
assert(near(field('shockwave',list('10.10.5.0.0.0'),'ShockwaveHit','CalculationValue'),-6))
assert(near(field('shockwave',list('10.10.5.0.0.0'),'ShockFilter','FarDistance'),750))
assert(near(field('stasis',nil,'StasisB2','LifeTime'),0.19) and near(field('stasis',nil,'StasisC3','LifeTime'),0.08))
assert(near(field('stasis',list('10.10.10.0.0.0'),'StasisC1','LifeTime'),0.3))
assert(field('sentry',list('10.10'),'Sentry','LifeTime')==16)
assert(field('sentry',list('10.10'),'SentryTwo','LifeTime')==16)
assert(field('long_shot',list('10.10.10.10'),'One4000','FarDistance')==6000)
assert(field('long_shot',list('10.10.10.10'),'Lock4000','FarDistance')==6000)
assert(field('vital_strike',nil,'VitalStrike','AttackDamageRate')==6)
assert(field('brace',list('0.10.0.0.0.0'),'BraceSteady','LifeTime')==10)
assert(field('last_plate',list('0.10.0'),'PlateBoss','CalculationValue')==-1)
-- Revive: six heals of a sixth, spread over its time, and a row that ends between the sixth and a seventh.
for text,want in pairs({['']={80,6},['10.10.10.0.0.0']={100,4},['0.5.0.0.0.0']={80,5}}) do
    local b=list(text)
    local beat=field('revive',b,'Revive','LoopIntervalTime')
    assert(near(field('revive',b,'ReviveHeal','CalculationValue')*6,want[1]) and near(beat*6,want[2]),text)
    assert(near(field('revive',b,'Revive','LifeTime'),beat*6.9),text)
end
assert(field('vital_strike',nil,'VitalStrike','ShieldAttackDamageRate')==6)
local named={}
for _,id in ipairs(IDS) do
    for _,r in ipairs(Steps.rows(id)) do
        local key=r[1]..'.'..r[2]
        assert(not named[key] and math.type(r[3]),key)
        named[key]=id
    end
end

-- The tool: classes.lua's, with the numbers of the steps. What a node asks comes with its first step, what the last
-- step gives with the tenth.
local function tool(id,text)
    local t=Steps.tool(id,text and list(text))
    local also={}
    for i,a in ipairs(t.also) do also[i]=show(a.row) end
    return t,table.concat(also,' ')
end
for _,c in ipairs(Classes.LIST) do
    for _,was in ipairs(c.tools) do
        local t,also=tool(was.id)
        assert(t.id==was.id and t.row==was.row and t.lock==was.lock and t.cooldown==was.cooldown and t.near==was.near
            and show(t.active)==show(was.active) and t.charges==1 and also=='',was.id)
    end
end
local t,also=tool('vital_strike','10.10.10.10.10.9')
assert(t.id=='vital_strike' and t.row==nil and t.active==0 and t.charges==1 and also=='')
t=tool('purge')
assert(t.id=='purge' and t.row==nil and t.active==0 and t.charges==1)
t=tool('challenge','10.10.10.10.10.10')
assert(t.id=='challenge' and t.row==nil and t.active==8 and t.near==nil and t.charges==1)
t=tool('guard_slam')
assert(t.id=='guard_slam' and t.row==nil and t.active==0 and t.near==nil and t.charges==1)
t=tool('drop_strike')
assert(t.id=='drop_strike' and t.row==9101466 and t.active==0 and t.near==nil and t.charges==1)
-- The game holds Executioner's share as a whole number. rows/live.lua writes it in 4 bytes
for s=0,10 do
    for _,variant in ipairs({false,true}) do
        local under=Steps.values('executioner',{0,s,0,variant=variant}).under
        assert(string.unpack('f',string.pack('f',under))==(variant and 20 or 30)+s,under)
    end
end
t=tool('frenzy')
assert(t.id=='frenzy' and t.row==9101458 and t.active==8 and t.near==nil and t.charges==1 and t.renew==true)
t=tool('revive')
assert(t.id=='revive' and t.row==9101328 and t.active==0 and t.charges==1)
for _,c in ipairs({{'heal_pulse','10.10.0.0.0.0',''},{'heal_pulse','10.10.1.0.0.0','9101201'},
        {'heal_pulse','10.10.10.1.0.0','9101201 9101112'},{'heal_pulse','10.10.10.10.10.9','9101201 9101112'},
        {'heal_pulse','10.10.10.10.10.10','9101201 9101112 9101320'},{'purge','10.10.0.0.0.0',''},
        {'purge','10.10.1.0.0.0','9101325'},{'purge','10.10.10.10.1.0','9101325 9101326'},
        {'revive','10.10.10.0.0.0',''},{'revive','10.10.10.1.0.0','9101331'},{'revive','0.0.0.0.0.1','9101330'},
        {'brace','10.10.10.10.10.9','9101213 9101214'},
        {'brace','10.10.10.10.10.10','9101213 9101214 9101389'},{'sentry','10.10.10.10.9.0',''},
        {'sentry','10.10.10.10.10.0','9101209'},{'stasis','10.10.10.10.0.0','9101224 9101225/9101226/9101227'},
        {'shield_breaker','10.10.10.10.10.10','9101229 9101228'},
        {'barrier','10.10.10.10.10.10','9101143 9101215 9101216'},
        {'mending_field','10.10.10.10.10.10','9101208'},{'ricochet','10.10.10.10.10.9',''},
        {'ricochet','10.10.10.10.10.10','9101444'},{'drop_strike','10.10.0.10.10.0',''},
        {'blink_strike','10.10.10.10.10.9',''},{'blink_strike','0.0.0.0.0.10','9101509'},
        {'afterimage','10.10.10.10.9.10',''},{'afterimage','0.0.0.0.10.0','9101503'},
        {'drop_strike','0.0.1.0.0.0','9101451'},{'drop_strike','0.0.1.0.0.1','9101451 9101453'}}) do
    local _,got=tool(c[1],c[2])
    assert(got==c[3],c[1]..' '..c[2]..': '..got)
end
assert(tool('heal_pulse','10.10.10.10.9.0').charges==1 and tool('heal_pulse','10.10.10.10.10.0').charges==2)
assert(tool('shockwave','10.10.10.0.0.0').near==9 and near(tool('scanner','10.10.10.5.0.0').active,14.7))
assert(tool('shockwave','10.10.10.10.10.9').third==nil and tool('shockwave','10.10.10.10.10.10').third==9101443)
assert(show(tool('stasis','10.10.10.0.0.0').active)=='4/4/3')
assert(tool('second_wind','10.5.0').cooldown==210 and tool('heal_pulse','10.10.10.10.10.9').cooldown==45)
local renew={}
for _,id in ipairs(IDS) do if Steps.tool(id).renew then renew[#renew+1]=id end end
assert(table.concat(renew,' ')=='sentry shield_boost barrier frenzy scanner stasis',table.concat(renew,' '))

-- What the last of a node holds comes with its tenth step, beside a number that the node raises too: a mark, a text, a
-- number, a row of every third start, a second charge. Its also is a row to ask and no value. A skill that is no tool
-- of classes.lua has its row in its entry. A field may have an underscore in its name.
Nodes.made={row=9101002,cost=1,cooldown=4,numbers={x={1,'Made.ConditionActive_ActorStatCheckValue1'}},
    nodes={{to={x=2},last={flag=true,cast='SBOClass_MadeCast',more=5,third=9101003,also=9101001}},{last={charges=2}}}}
local nine,ten=Steps.values('made',{9}),Steps.values('made',{10})
assert(near(nine.x,1.9) and nine.flag==nil and nine.cast==nil and nine.more==nil and nine.charges==1)
assert(ten.x==2 and ten.flag==true and ten.cast=='SBOClass_MadeCast' and ten.more==5 and ten.also==nil)
assert(ten.charges==1 and Steps.values('made',{10,10}).charges==2)
t,also=tool('made','9')
assert(t.row==9101002 and t.lock==nil and t.active==0 and t.third==nil and also=='')
t,also=tool('made','10')
assert(t.row==9101002 and t.third==9101003 and also=='9101001')
assert(field('made',{10},'Made','ConditionActive_ActorStatCheckValue1')==2)
Nodes.made=nil

-- Every sold step changes a number, the tool or what it asks. No cooldown under 3 s. At every step the healing over
-- time and from hits is 8 % of her HP a second at most: the field heals twice a second, a hit once in 0.4 s. Revive is
-- no such heal. It is one heal in six parts: all of her HP at most, twice that with its mastery, once in 50 s.
local steps,sum=0,0
for _,id in ipairs(IDS) do
    local function all(bought)
        local t,out=Steps.tool(id,bought),{}
        local v=Steps.values(id,bought)
        for name in pairs(v) do out[#out+1]=name..'='..show(v[name]) end
        for _,a in ipairs(t.also) do out[#out+1]='also '..show(a.row) end
        table.sort(out)
        return table.concat(out,' '),v
    end
    walk(id,function(bought,n,s)
        local before=all(bought)
        local with={table.unpack(bought)}
        with[n]=s
        local after,v=all(with)
        assert(before~=after,('%s node %d step %d gives nothing'):format(id,n,s))
        assert((v.cooldown or 3)>=3,id) -- A passive may have none.
        for row,by in pairs({FieldHeal=2,SurgeHeal=1/0.4,RicochetHeal=1/0.4,FrenzyHeal=1/0.4}) do
            assert((field(id,with,row,'CalculationValue') or 0)*by<=8,id..' '..row)
        end
        -- With the mastery each hit heals for both jumps.
        assert(field(id,with,'RicochetAgainHeal','CalculationValue')==field(id,with,'RicochetHeal','CalculationValue'))
        assert((field(id,with,'RicochetHeal','CalculationValue') or 0)*2/0.4<=8)
        assert(id~='guard_slam' or near(3*v.fill+v.fourth,60),id) -- Four enemies fill 60 % of the shield at every step.
        assert(id~='revive' or v.heal<=100 and v.now<=100 and v.cooldown>=50,id)
        steps,sum=steps+1,sum+Steps.price(id,n,s)
    end)
    -- Fillers: at most two, so 18 % at most, and only with a number to raise.
    local fillers=0
    for _,n in ipairs(Nodes[id].nodes) do if not n.to and n.sold~=0 then fillers=fillers+1 end end
    assert(fillers<=2 and (fillers==0)==(Nodes[id].more==nil),id)
end
assert(steps==1934 and sum==4014000,steps..' steps, '..sum..' XP')
-- The less damage of one class's skills together, at their highest. passives/list.lua's CUTS has each of them. Purge and
-- Revive cut 70 % together, Brace, Challenge and Counter Plate 115 %, 130 % with Iron stance: passives/engine.lua takes
-- back what is over 60 (its test).
local MOST={vitalist=70,exoguard=130}
local counted={}
for _,c in pairs(require('fight.classes.passives.list').CUTS) do counted[c[1]]=true end
for _,c in ipairs(Classes.LIST) do
    local less=0
    for _,id in ipairs(Skills.list(c.id)) do
        for _,row in ipairs({'Brace','Cover','FieldCover','Purge','ReviveCover','DareGuard','Riposte'}) do
            local cut=field(id,walk(id,function() end),row,'CalculationValue')
            assert(not cut or counted[id],id); less=less+(cut or 0)
        end
    end
    assert(less<=(MOST[c.id] or 60),c.id..' '..less)
end

-- The variants (skill_variants.lua): one a skill, each change on a number the skill has. On, it changes the numbers
-- after the steps, which still count; off it changes nothing. The limits hold at every sold step with it: no cooldown
-- under 3 s, healing over time and from hits 8 % a second at most, a class's cuts 60 % at most, no Burst under 0, a
-- mark of 45 at most.
local Variants=require('fight.classes.progress.skill_variants')
local function on(text) local b=list(text) b.variant=true return b end
for _,id in ipairs(IDS) do
    assert(Variants[id],id)
    for _,c in ipairs(Variants[id]) do
        for _,name in ipairs(type(c[1])=='table' and c[1] or {c[1]}) do
            assert(Nodes[id].numbers[name] or name=='cooldown' or name=='cost' and not Nodes[id].passive,id..' '..name)
        end
    end
    local zero=walk(id,function() end)
    for i in ipairs(zero) do zero[i]=0 end
    local off={table.unpack(zero)}
    off.variant=false
    assert(shape(id,off,WANT[id][1])==WANT[id][1],id)
    local function seen(bought)
        local v,out=Steps.values(id,bought),{}
        for name in pairs(v) do out[#out+1]=name..'='..show(v[name]) end
        table.sort(out)
        return table.concat(out,' ')
    end
    local with={table.unpack(zero)}
    with.variant=true
    assert(seen(with)~=seen(zero),id..': the variant changes nothing')
    walk(id,function(bought,n,s)
        local b={table.unpack(bought)}
        b[n],b.variant=s,true
        local v=Steps.values(id,b)
        assert((v.cooldown or 3)>=3 and (v.cost or 0)>=0,id)
        for row,by in pairs({FieldHeal=2,SurgeHeal=1/0.4,RicochetHeal=1/0.4,FrenzyHeal=1/0.4}) do
            assert((field(id,b,row,'CalculationValue') or 0)*by<=8,id..' '..row)
        end
        -- The mark ends on a boss held at 90 % only up to 45 (classes_rows.h, its ConditionEnd1 at 0.445).
        assert((field(id,b,'Mark','CalculationValue') or 0)>=-45,id)
    end)
    assert(Steps.variant_price(id)==(Nodes[id].passive and 90 or 60),id)
end
for _,c in ipairs(Classes.LIST) do
    local less=0
    for _,id in ipairs(Skills.list(c.id)) do
        local all=walk(id,function() end)
        all.variant=true
        for _,row in ipairs({'Brace','Cover','FieldCover','Purge','ReviveCover','DareGuard','Riposte'}) do
            less=less+(field(id,all,row,'CalculationValue') or 0)
        end
    end
    assert(less<=(MOST[c.id] or 60),c.id..' '..less)
end
-- The numbers: what the steps gave, then the variant's change. Its limits: Iron stance cuts 60 % at most, Trickle cell
-- is never ready earlier than 3 s.
for _,c in ipairs({
    {'heal_pulse','0.0.0.0.0.0','cooldown',20},{'heal_pulse','0.0.0.0.0.0','heal',56},
    {'heal_pulse','4.0.0.0.0.0','cooldown',18.8},{'heal_pulse','10.10.0.0.0.0','heal',72},
    {'vital_strike','10.10.10.10.10.9','rate',10.5},{'vital_strike','10.10.10.10.10.9','heal',0},
    {'purge','0.0.0.0.0.0','cooldown',7},{'purge','10.10.10.10.0.0','cooldown',5},
    {'purge','10.10.10.10.0.0','less',17.5},
    {'revive','0.0.0.0.0.0','cost',900},{'revive','0.0.0.0.0.0','heal',48},{'revive','10.10.10.10.10.10','cost',600},
    {'revive','10.10.10.10.10.10','now',60},{'revive','10.10.10.10.10.10','cover',35},
    {'second_wind','0.0.0','cooldown',120},{'second_wind','10.10.9','cooldown',63},{'second_wind','10.0.0','heal',30},
    {'triage','10.0.0','extra',60},{'triage','0.0.0','share',24.5},{'triage','0.10.0','share',35},
    {'good_timing','0.0.0','heal',4.2},{'good_timing','10.10.0','heal',7},{'good_timing','10.10.10','sooner',0},
    {'field_medic','0.0.0','extra',32},{'field_medic','10.10.10','count',3},
    {'mending_field','10.10.10.0.0.0','size',9},{'mending_field','0.0.0.0.0.0','heal',1.75},
    {'sentry','0.0.0.0.0.0','hit',1},{'sentry','0.0.0.0.0.0','every',2},{'sentry','0.0.0.0.0.0','cost',400},
    {'shield_boost','10.10.10.10.10.0','cost',200},{'shield_boost','10.10.0.0.0.0','time',10},
    {'brace','0.0.0.0.0.0','less',140/3},{'brace','10.10.10.0.0.0','less',60},{'brace','10.10.0.0.0.0','time',5},
    {'challenge','10.10.10.0.0.0','time',12},{'challenge','10.10.10.0.0.0','cooldown',14},
    {'guard_slam','10.10.0.0.0.0','rate',10.5},{'guard_slam','10.10.10.0.0.0','fill',0},
    {'guard_slam','0.0.0.0.0.0','fourth',0},
    {'counter_plate','0.0.0','shield',20},{'counter_plate','10.10.0','shield',28},{'counter_plate','10.10.0','dodge',0},
    {'stand_together','0.0.0','less',12},{'stand_together','10.10.10','less',24},{'stand_together','0.0.0','below',50},
    {'last_plate','0.0.0','cooldown',67.5},{'last_plate','10.10.0','cooldown',52.5},{'last_plate','10.10.0','stun',3},
    {'last_plate','10.10.0','elite',1.5},{'last_plate','10.10.0','boss',1},
    {'surrounded','0.0.0','each',7.5},{'surrounded','10.10.10','each',9},{'surrounded','10.10.10','size',5},
    {'surrounded','10.10.10','most',30},
    {'barrier','0.0.0.0.0.0','time',16},{'barrier','0.0.0.0.0.0','cost',700},
    {'beta_battery','10.10.0.0.0.0','beta',200},{'beta_battery','10.0.0.0.0.0','cooldown',8.5},
    {'beta_battery','0.0.0.0.0.0','cost',250},
    {'shockwave','10.10.10.10.0.0','hit',9},{'shockwave','10.10.10.10.0.0','again',9},
    {'shockwave','10.10.10.0.0.0','reach',5.4},{'shockwave','0.0.0.0.0.0','near',3.6},
    {'ricochet','10.10.10.0.0.0','hit',0.8},{'ricochet','10.10.0.0.0.0','time',7},
    {'drop_strike','10.10.0.0.0.0','rate',14},{'drop_strike','10.0.0.0.0.10','extra',7},
    {'blink_strike','10.10.0.0.0.0','rate',9.1},{'blink_strike','0.0.10.0.0.0','reach',12},
    {'afterimage','10.10.10.0.0.0','stun',4.5},{'afterimage','10.10.10.0.0.0','elite',2.25},
    {'afterimage','10.10.0.0.0.0','time',4},
    {'rhythm','0.0.0','burst',150},{'rhythm','10.10.10','burst',300},{'rhythm','10.10.0','heal',0},
    {'quick_hands','0.0.0','sooner',1.4},{'quick_hands','10.10.10','sooner',3.5},{'quick_hands','10.10.0','beta',0},
    {'flow','0.0.0','most',19.5},{'flow','10.10.10','most',39},{'flow','0.0.0','hold',5},
    {'even_keel','0.0.0','power',15},{'even_keel','10.10.10','power',22.5},{'even_keel','10.10.10','guard',0},
    {'drop_strike','10.0.0.0.0.0','cooldown',12},{'drop_strike','0.0.0.10.0.0','breaks',45},
    {'frenzy','0.0.0.0.0.0','stack',0.03},{'frenzy','10.10.10.10.0.0','stack',0.045},
    {'frenzy','10.10.10.10.0.0','heal',0},
    {'chain_reaction','0.0.0','sooner',3},{'chain_reaction','10.0.0','sooner',4.5},
    {'chain_reaction','10.10.10','burst',0},
    {'executioner','0.0.0','deals',30},{'executioner','10.10.10','deals',60},{'executioner','10.10.10','under',30},
    {'momentum','0.0.0','bonus',0.7},{'momentum','10.0.10','bonus',1.4},{'momentum','0.0.0','time',3},
    {'blood_rush','0.0.0','heal',4.5},{'blood_rush','10.0.0','heal',6},{'blood_rush','10.10.0','elite',0},
    {'scanner','10.10.10.0.0.0','mark',45},{'scanner','10.10.10.0.0.9','mark',45},{'scanner','10.0.0.0.0.0','mark',36},
    {'scanner','0.0.0.0.0.0','time',5},
    {'long_shot','0.0.0.0.0.0','after',0},{'long_shot','10.10.0.0.0.0','hit',5.85},
    {'counter_window','10.10.10.0.0.0','longer',0.28},{'counter_window','0.0.0.0.0.0','time',4},
    {'surge','10.10.10.0.0.0','attack',0.375},{'surge','10.10.10.10.10.0','heal',0},
    {'stasis','0.0.0.0.0.0','cost',300},{'stasis','0.0.0.0.0.0','normal','2.8/2.1/1.4'},
    {'stasis','0.0.0.0.0.0','boss','1.05/0.77/0.56'},
    {'shield_breaker','10.10.10.10.10.0','reach',13.5},{'shield_breaker','10.10.0.0.0.0','breaks',30},
    {'shield_breaker','10.10.0.0.0.0','boss',25*2/3},
    {'slow_field','0.0.0.0.0.0','reach',6.75},{'slow_field','0.0.0.0.0.0','time','11.2/8.4/5.6'},
}) do
    local got=Steps.values(c[1],on(c[2]))[c[3]]
    local text=type(c[4])=='string'
    assert(text and show(got)==c[4] or not text and near(got,c[4]),('%s %s %s: %s'):format(c[1],c[2],c[3],show(got)))
end
-- No variant makes a step worth nothing: with every other node full, a step that changes a number changes it with the
-- variant on too. A number that the variant takes away in full is left out.
for id,changes in pairs(Variants) do
    for _,c in ipairs(changes) do
        if type(c[1])=='string' and c.times~=0 and Skills.built(id)
            and id~='scanner' then -- Bright mark is of a class still to come.
            for node=1,#Nodes[id].nodes do
                local function at(s,variant)
                    local b={variant=variant}
                    for i=1,#Nodes[id].nodes do b[i]=10 end
                    b[node]=s
                    local v=Steps.values(id,b)[c[1]]
                    return type(v)=='table' and table.concat(v,' ') or ('%.9g'):format(v)
                end
                for s=0,9 do
                    assert(at(s,false)==at(s+1,false) or at(s,true)~=at(s+1,true),
                        ('%s node %d step %d adds nothing'):format(id,node,s+1))
                end
            end
        end
    end
end
-- What the rows and the tool get: the live fields, the time a skill runs, its reach.
assert(near(field('brace',on('10.10.10.0.0.0'),'Brace','CalculationValue'),60))
assert(near(field('shockwave',on('0.0.0.0.0.0'),'ShockFilter','FarDistance'),360))
assert(near(field('scanner',on('0.0.0.0.0.0'),'Mark','CalculationValue'),-36))
assert(near(field('long_shot',on('0.0.0.0.0.0'),'LongShot','StartDelayTime'),0))
-- The drone shot's rows wait as Long Shot's do: its steps and its variant reach them too.
for _,row in ipairs({'DroneShot','DroneShotLock'}) do
    assert(near(field('long_shot',on('0.0.0.0.0.0'),row,'StartDelayTime'),0))
    assert(near(field('long_shot',list('10.10.10'),row,'StartDelayTime'),0.4),row)
end
assert(Steps.tool('long_shot',on('0.0.0.0.0.0')).active==0 and near(Steps.tool('shockwave',on('0.0.0.0.0.0')).near,3.6))
assert(show(Steps.tool('stasis',on('0.0.0.0.0.0')).active)=='2.8/2.1/1.4')
assert(Steps.tool('second_wind',on('0.0.0')).cooldown==120 and Steps.tool('heal_pulse',on('0.0.0.0.0.0')).cooldown==45)
-- No variant takes an active under 3 s, even one that would: its cooldown stops there. A passive has no such floor.
local trickle,last=Variants.beta_battery,Variants.second_wind
Variants.beta_battery,Variants.second_wind={{'cooldown',times=0.1}},{{'cooldown',times=0.01}}
assert(Steps.values('beta_battery',on('10.10.0.0.0.0')).cooldown==3)
assert(near(Steps.values('second_wind',on('10.10.9')).cooldown,1.26))
Variants.beta_battery,Variants.second_wind=trickle,last
-- The numbers its words show, in order.
for id,want in pairs({heal_pulse='60 8',vital_strike='40',purge='3 50',revive='300 40',
        triage='50 30',good_timing='40',field_medic='60 1',brace='33 50',challenge='50 4',guard_slam='40',
        counter_plate='100',stand_together='50 50',last_plate='100 50',surrounded='50 50',
        sentry='100 100 100',drop_strike='40 4',blink_strike='40 40',afterimage='50 50',
        rhythm='50',quick_hands='40',flow='30 50',even_keel='50',frenzy='50',chain_reaction='50',executioner='50 10',
        momentum='40 70',blood_rush='50',
        beta_battery='50 50 50',shield_breaker='50 33',stasis='200 30',scanner='10 45 50',long_shot='35',
        barrier='60 200',slow_field='25 40'}) do
    assert(table.concat(Steps.says(id),' ')==want,id..': '..table.concat(Steps.says(id),' '))
end
for _,id in ipairs(IDS) do for _,n in ipairs(Steps.says(id)) do assert(math.type(n)=='integer' and n>0,id) end end

-- The prices of whole nodes, and of opening a skill by how many of its kind were opened before.
local function whole(id,n)
    local xp=0
    for s=1,10 do xp=xp+Steps.price(id,n,s) end
    return xp
end
for n,xp in ipairs({5000,5000,10000,8000,16000,75000}) do assert(whole('heal_pulse',n)==xp,n) end
for n,xp in ipairs({3000,6000,75000}) do assert(whole('second_wind',n)==xp,n) end
assert(Steps.price('heal_pulse',6,1)==3000 and Steps.price('second_wind',3,10)==12000)
assert(Steps.open_price(false,0)==1000 and Steps.open_price(false,1)==2000)
for n,xp in ipairs({1000,1500,2500,3000}) do assert(Steps.open_price(true,n-1)==xp,n) end

-- A node adds its own part in any order: the mastery of the heal alone, then a step of the node before it.
assert(near(Steps.values('heal_pulse',list('0.0.0.0.0.9')).heal,35+55*0.9))
assert(near(Steps.values('heal_pulse',list('0.1.0.0.0.9')).heal,36+55*0.9))
assert(near(Steps.values('second_wind',list('0.10.0')).cooldown,180) and near(Steps.values('second_wind',list('0.0.5')).cooldown,210))

-- Every node is open from tier 1, its steps up to the tier's cap. What was bought past a cap stays.
for tier,cap in ipairs({2,4,5,7,9,10}) do
    assert(Steps.cap(tier)==cap)
    for _,id in ipairs(IDS) do for i,node in ipairs(Nodes[id].nodes) do
        if (node.sold or 10)>=cap then
            local bought={}
            for k in ipairs(Nodes[id].nodes) do bought[k]=0 end
            bought[i]=cap-1
            assert(Steps.why(id,bought,i,tier,99999)==nil,id..' '..i)
            bought[i]=cap
            local why,need=Steps.why(id,bought,i,tier,99999)
            if cap==10 then assert(why==(node.sold and 'later' or 'full'))
            elseif cap==node.sold then assert(why=='later') else assert(why=='tier' and need==tier+1,id..' '..i) end
        end
    end end
end
assert(Steps.cap(nil)==0 and Steps.cap(0)==0 and Steps.cap(7)==10)

-- Why a step cannot be bought: the first reason in the order later, full, unread, tier, xp.
for _,c in ipairs({
    {'heal_pulse','0.0.0.0.0.0',1,1,500},{'heal_pulse','0.0.0.0.0.0',1,1,499,'xp',1},
    {'heal_pulse',nil,1,1,0,'xp',500},{'heal_pulse','10.0.0.0.0.0',1,1,0,'full'},
    {'heal_pulse','2.0.0.0.0.0',1,1,0,'tier',2},{'heal_pulse','0.0.0.0.0.0',2,1,500},
    {'heal_pulse','8.0.0.0.0.0',1,1,9999,'tier',5},{'mending_field','10.10.10.10.10.9',6,6,99999,'later'},
    {'heal_pulse','10.10.10.10.10.9',6,6,12000},{'heal_pulse','10.10.10.10.10.9',6,6,11999,'xp',1},
    {'heal_pulse','10.10.10.10.10.8',6,6,10999,'xp',1},{'heal_pulse','10.10.10.10.10.8',6,4,99999,'tier',5},
    {'heal_pulse','0.0.0.0.0.0',6,1,3000},
    {'heal_pulse','0.0.0.0.0.0',1,nil,9999,'tier',1},{'heal_pulse','0.0.0.0.0.0',1,false,9999,'unread'},
    {'heal_pulse','10.0.0.0.0.0',1,false,0,'full'},
    {'long_shot','10.10.10.10.10.0',6,nil,0,'later'},{'long_shot','0.0.0.0.0.0',6,false,0,'later'},
    {'counter_window','0.0.0.0.0.0',6,1,3000},
    {'slow_field','10.10.10.0.0.0',4,6,9999,'later'},{'slow_field','10.10.10.0.10.9',6,6,99999,'later'},
    {'second_wind','0.0.0',1,1,300},{'second_wind','2.0.0',1,1,9999,'tier',2},{'second_wind','0.0.0',3,1,3000},
    {'second_wind','10.10.9',4,6,0,'full'},
}) do
    local why,x=Steps.why(c[1],c[2] and list(c[2]),c[3],c[4],c[5])
    assert(why==c[6] and x==c[7],('%s %s node %d at %s: %s %s'):format(c[1],c[2],c[3],tostring(c[4]),why,x))
end
print('classes steps_test ok')
