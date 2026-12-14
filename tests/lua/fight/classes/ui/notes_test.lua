-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/notes.lua: one sentence for each of the 96 nodes in every language with no word left over, and its
-- numbers: those of progress/nodes.lua as they stand there, the others as the node's table rows have them
-- (rows/list.lua). Its kind is the one those rows call for.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local Notes=require('fight.classes.ui.notes')
local Nodes=require('fight.classes.progress.nodes')
local Classes=require('fight.classes.classes')
local t=T.en.classes

-- Every node of every language: a name of its own and a sentence without an empty place.
local used,node,at,langs={},{},{},0
for _,class in ipairs(Classes.LIST) do
    for b=1,3 do for n=1,4 do
        local e=Nodes.LIST[class.id][b][n]
        node[e.id],at[e.id]=e,{class.id,b,n}
    end end
end
for lang in pairs(T) do
    local w=type(T[lang])=='table' and T[lang].classes
    if w then
        local names=0
        langs=langs+1
        for id in pairs(w.nodes) do names=names+1; assert(node[id],lang..': no node '..id) end
        assert(names==96,lang..': '..names..' names')
        for id,a in pairs(at) do
            assert(w.nodes[id],lang..': no name for '..id)
            local marks=setmetatable({},{__index=function(_,k) used[k]=true; return w.says[k] end})
            local says=Notes.of(setmetatable({says=marks},{__index=w}),table.unpack(a))
            assert(#says>0 and not says:find('%s',1,true) and not says:find('%d',1,true),lang..': '..says)
        end
    end
end
assert(langs==22,langs..' languages')
for k in pairs(t.says) do assert(used[k],'says.'..k..' serves no node') end

-- A row's field in the batch, by the row's name.
local rows,by_id={},{}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    local f={}
    for _,c in ipairs(r[4]) do f[c[1]]=c[3] end
    rows[r[2]:sub(10)]=f
    by_id[r[3]]=r[2]:sub(10)
end
-- The rows a row leads to, itself included: the batch names them in its text fields.
local function reach(name,out)
    if out[name] or not rows[name] then return out end
    out[name]=true
    for _,v in pairs(rows[name]) do
        if type(v)=='string' then for other in v:gmatch('SBOClass_(%w+)') do reach(other,out) end end
    end
    return out
end
-- What a node puts in place or beside: every row it names.
local function rows_of(id)
    local out={}
    for _,e in pairs(node[id]) do
        if type(e)=='table' then
            local also=type(e.also)=='table' and e.also.row or e.also
            for _,r in pairs({a=e.row,b=also}) do
                for _,row in ipairs(type(r)=='table' and r or {r}) do
                    assert(by_id[row],id..': row '..row)
                    reach(by_id[row],out)
                end
            end
        end
    end
    return out
end
-- node id = its numbers in order: {the node's row, field, factor}; with 4th true the row of the tool without the node.
local VALUE,LIFE,DELAY='CalculationValue','LifeTime','StartDelayTime'
local SHIELD,BETA,HEAL={{'ShieldSome',VALUE,1}},{{'BetaSome',VALUE,1}},{{'HealSome',VALUE,1}}
local SLOW={{'SlowC',LIFE,1}}
local numbers={
    shield_pulse=SHIELD,shield_field=SHIELD,shield_brace=SHIELD,warm_battery=SHIELD,surge_guard=SHIELD,
    leech_breaker=SHIELD,beta_pulse=BETA,charged_cover=BETA,beta_scope=BETA,beta_drain=BETA,salvage=HEAL,
    blood_shock=HEAL,calm_breath=HEAL,life_field=HEAL,still_field=SLOW,slow_cover=SLOW,time_slip=SLOW,
    deep_pulse={{'HealPulse2',VALUE,1},{'HealPulse',VALUE,1,true}},
    strong_wind={{'SecondWindHeal3',VALUE,1},{'SecondWindHeal',VALUE,1,true}},
    hard_return={{'Brace',VALUE,1},{'Brace',LIFE,1}},
    after_glow={{'AfterGlow',VALUE,1},{'AfterGlow',DELAY,1}},
    heavy_sentry={{'SentryHit3',VALUE,-100},{'SentryHit',VALUE,-100,true}},
    rapid_sentry={{'Sentry4','LoopIntervalTime',1000},{'Sentry','LoopIntervalTime',1000,true}},
    guard_post={{'Barrier',VALUE,100},{'Barrier',LIFE,1}},
    shot_plates={{'Barrier',VALUE,100},{'Barrier',LIFE,1}},
    thick_shield={{'ShieldUp3',VALUE,100},{'ShieldUp',VALUE,100,true}},
    firm_brace={{'Brace3',VALUE,1},{'Brace',VALUE,1,true}},
    big_battery={{'Battery2',VALUE,1},{'Battery',VALUE,1,true}},
    thick_cover={{'Cover',VALUE,1},{'Cover',LIFE,1}},
    hard_ricochet={{'SentryHit',VALUE,-100},{'RicochetHit',VALUE,-100,true}},
    strong_shock={{'ShockHit2',VALUE,-100},{'ShockwaveHit',VALUE,-100,true}},
    wide_shock={{'Area900','FarDistance',0.01},{'Area600','FarDistance',0.01,true}},
    deep_mark={{'Mark3',VALUE,-1},{'Mark',VALUE,-1,true}},
    heavy_shot={{'ShotHit2',VALUE,-100},{'LongShotHit',VALUE,-100,true}},
    short_breath={{'Shot3',DELAY,1000},{'LongShot',DELAY,1000,true}},
    wide_counter={{'Counter3',VALUE,1000},{'Counter',VALUE,1000,true}},
    strong_surge={{'Surge3',VALUE,100},{'Surge',VALUE,100,true}},
    deep_surge={{'SurgeHeal4',VALUE,1}},
    deep_breaker={{'BreakerHit2',VALUE,-1},{'BreakerBoss2',VALUE,-1}},
    weak_field={{'Mark',VALUE,-1},{'Mark',LIFE,1}},
}
local function said(id)
    local out={}
    for d in Notes.of(t,table.unpack(at[id])):gmatch('%d+') do out[#out+1]=tonumber(d) end
    return out
end
local function same(id,want)
    local has=said(id)
    assert(#has==#want,id..': '..#has..' numbers')
    for i,v in ipairs(want) do assert(math.abs(has[i]-v)<1e-6,id..': says '..has[i]..', the mod has '..v) end
end
for id,list in pairs(numbers) do
    local own,want=rows_of(id),{}
    for i,f in ipairs(list) do
        assert(f[4] or own[f[1]],id..': '..f[1]..' is no row of it')
        want[i]=rows[f[1]][f[2]]*f[3]
    end
    same(id,want)
end
-- The rest from the nodes and the tools. Hot blood's row keeps the surge's time.
local function tool(class,id) for _,c in ipairs(Classes.BY[class].tools) do if c.id==id then return c end end end
same('hot_blood',{rows.AttackUp[VALUE]*100,tool('tachyon','surge').active})
same('second_fill',{node.second_fill.shield_boost.also.after})
assert(node.second_fill.shield_boost.also.row==9101022 and rows.ShieldFill[VALUE]==100)
-- Longer control: the most one tier band gains, from the first tier that gains (tools/use.lua: band b at tier 3).
for id,c in pairs({deep_stasis={'stasis'},long_slow={'slow_field'}}) do
    local own,base,most=node[id][c[1]].active,tool('splicer',c[1]).active,0
    for band=1,3 do most=math.max(most,own[band]-base[band]) end
    assert(own[1]==base[1] and own[2]>base[2])
    same(id,{most,3})
end
for id,e in pairs(node) do
    local a=at[id]
    if not numbers[id] and id~='hot_blood' and id~='second_fill' and id~='deep_stasis' and id~='long_slow' then
        local want={}
        for _,c in ipairs(Classes.BY[a[1]].tools) do
            local m=e[c.id]
            if m and #want==0 then
                if m.cooldown then want[1]=-m.cooldown elseif m.again then want[1]=m.again
                elseif m.off then
                    local _,s=next(m.off)
                    if s~=math.huge then want[1]=s end
                elseif type(m.active)=='number' then want={m.active,c.active} end
            end
        end
        same(id,want)
    end
end

-- The kind of each sentence: the says word its table row calls for, by the first row of numbers above. A node that
-- starts a tool says so: "if it is not running" for one that lasts, the tool's name in the sentence.
local KIND={ShieldSome='shield',BetaSome='beta',HealSome='heal',SlowC='starts_for',HealPulse2='heals',
    SecondWindHeal3='heals',Brace='after_heal',AfterGlow='later_heal',SentryHit3='hits',SentryHit='hits',
    ShockHit2='hits',ShotHit2='hits',Sentry4='every',Barrier='shots',ShieldUp3='max_shield',Brace3='cuts',
    Battery2='gives',Cover='cuts_too',Area900='reaches',Mark3='marks',Mark='marks_too',Shot3='sooner',
    Counter3='window',Surge3='attack',SurgeHeal4='melee',BreakerHit2='breaks'}
local words={hot_blood='attack_too',second_fill='refill',deep_stasis='tiers',long_slow='tiers',stun_breaker='stuns',
    ram='starts'}
for id,list in pairs(numbers) do words[id]=assert(KIND[list[1][1]],list[1][1]) end
local names_tool={ram='shockwave',still_field='slow_field',slow_cover='slow_field',time_slip='slow_field'}
for id,e in pairs(node) do
    local parts,m=0,nil
    for _,c in ipairs(Classes.BY[at[id][1]].tools) do if e[c.id] then parts,m=parts+1,m or e[c.id] end end
    if m.start then
        words[id],names_tool[id]=tool(at[id][1],m.start).active>1 and 'starts_idle' or 'starts',m.start
    elseif not words[id] then
        local _,s=next(m.off or {})
        words[id]=m.cooldown and (parts>1 and 'cooldowns' or 'cooldown') or m.charges and 'charges'
            or m.again and 'again'
            or s and (parts>1 and 'off_both' or s==math.huge and 'at_once' or 'off') or m.active and 'lasts'
    end
    local said_by
    local spy=setmetatable({},{__index=function(_,k) said_by=k return t.says[k] end})
    local says=Notes.of(setmetatable({says=spy},{__index=t}),table.unpack(at[id]))
    assert(said_by==words[id],id..': says '..said_by..', not '..tostring(words[id]))
    assert(not names_tool[id] or says:find('starts '..t.tools[names_tool[id]],1,true),says)
end

-- The sentence of each kind as the page shows it.
local function line(id) return Notes.of(t,table.unpack(at[id])) end
for id,text in pairs({quick_pulse='Heal pulse is ready 5 s sooner.',twin_pulse='Heal pulse holds two charges.',
        spare_parts='Both tools are ready 6 s sooner.',long_wind='Second wind lasts 120 s, not 90 s.',
        field_medic='Heal pulse makes Second wind ready 10 s sooner.',
        linked_plates='Each tool makes the other ready 6 s sooner.',
        fresh_start='Second wind makes Heal pulse ready at once.',
        full_post='Mending field also starts Sentry if it is not running.',
        still_field='Mending field also starts Slow field for 4 s.',ram='Shield boost also starts Shockwave.',
        deep_pulse='Heal pulse heals 45% of max HP, not 35%.',stun_breaker='Shield breaker also stuns.',
        after_shock='Shockwave strikes again after 2 s.'}) do
    assert(line(id)==text,line(id))
end
print('classes notes_test ok')
