-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/results/model.lua: a first clear with its XP, the class, what it opened and the clears; 0 XP says why
-- (without a class no limit);
-- a repeat; an answer sent again and a member's half-known result say only what is known; a mission without a boss;
-- several opened missions, a raised tier in their place and beside one; a finale tells its ending only once it was done
-- and a second finale adds no clear; no class. The made-up pages of sbo adam results. flow() takes the largest font
-- size that fits. Every language has every word, with its %d.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Model=require('story.adam.ui.results.model')
local Art=require('story.adam.ui.missions.art')
local T=require('ui.text')
local W=T.en
local S,E=W.adam.screen,W.adam.results
local done,class={[1]={true,true}},'vitalist'
local o={words=function() return W end,open=function(i) return i==1 end,name=function() end,
    done_at=function(i,t) return (done[t] or {})[i]==true end,class=function() return class end}
local function result(more)
    local r={run='a',mission=2,tier=1,verdict='ok',first=true,xp=400,opened={3},members={},home=true}
    for k,v in pairs(more or {}) do if v=='nil' then r[k]=nil else r[k]=v end end
    return r
end

local v=Model.view(result(),o)
assert(v.kicker==S.memory:format(2) and v.title==E.title and v.name=='Eidos 7: Corrupter' and v.next==E.next)
assert(v.picture==Art.picture(2) and v.portrait==Art.portrait(2))
assert(v.tier.name==W.difficulty[1] and v.tier.emblem=='dawn' and v.tier.label==S.tier)
assert(v.xp.n=='+400' and v.xp.note==E.first and not v.xp.word and v.xp.label==S.xp)
assert(v.class.name==W.classes.names.vitalist and v.class.emblem=='vitalist' and v.class.label==E.played)
assert(#v.slots==1 and v.slots[1].label==E.opened and v.slots[1].n=='03' and v.slots[1].name=='Eidos 7: Gigas'
    and v.slots[1].icon==Art.icon(3),'the record still says that mission 3 is locked')
assert(v.count==S.count:format(W.difficulty[1],2,13) and v.clears==2 and v.fresh==2)

-- the class XP column
v=Model.view(result({xp=0}),o); assert(not v.xp.n and v.xp.word==E.first and v.xp.note==E.no_xp_limit,'never +0')
v=Model.view(result({xp=0,first=false,opened={}}),o)
assert(v.xp.word==E.again and v.xp.note==E.no_xp_again and #v.slots==0 and v.fresh==nil and v.clears==2)
v=Model.view(result({verdict='dup',first='nil',xp='nil'}),o); assert(v.xp==nil and v.fresh==nil,'sent again: nothing')
v=Model.view(result({first='nil'}),o); assert(v.xp.n=='+400' and v.xp.note=='','a member with no record before the end')
v=Model.view(result({first='nil',xp=0}),o); assert(v.xp.word==E.no_xp and v.xp.note=='')

-- no boss, no class, no list of opened ones
class=nil
v=Model.view(result({mission=4,opened='nil'}),o)
assert(v.portrait==nil and v.picture==Art.picture(4) and v.class==nil and #v.slots==0)
v=Model.view(result({xp=0}),o); assert(v.xp.word==E.first and v.xp.note==E.no_xp,'no class: no limit was reached')
class='vitalist'
-- several opened, a raised tier
v=Model.view(result({mission=12,opened={13,14,15}}),o)
assert(#v.slots==2 and v.slots[1].label==E.opened_many:format(3) and v.slots[2].label=='')
assert(v.slots[1].name==S.ending:format(1) and v.slots[2].name==S.ending:format(2) and v.slots[1].icon==Art.frame('mission'))
v=Model.view(result({opened={},raised=2}),o)
assert(#v.slots==1 and v.slots[1].label==E.raised and v.slots[1].name==W.difficulty[2] and v.slots[1].emblem=='dusk')
v=Model.view(result({opened={3,4},raised=2}),o)
assert(#v.slots==2 and v.slots[1].n=='03' and v.slots[2].emblem=='dusk')
-- finales
done[1][13]=true
v=Model.view(result({mission=13,opened={}}),o); assert(v.name==W.escalation.names[13] and v.clears==3 and v.fresh==3)
done[1][14]=true
v=Model.view(result({mission=14,opened={}}),o); assert(v.clears==3 and v.fresh==nil,'a tier counts one finale')
-- the made-up pages, over an empty record
done={}
for i=1,15 do
    local r=Model.made(i)
    v=Model.view(r,o)
    assert(v.xp.n=='+400' and #v.slots>=1 and v.clears==math.min(i,13) and v.fresh==v.clears and not r.run,i)
    assert(i<13 or v.name==S.ending:format(i-12),'no ending told')
end

-- the largest size that fits, the gap shrunk to the least first
local level,xs,all=Model.flow({{400,500,600},{300,400,500}},1700,148,70)
assert(level==1 and xs[1]==0 and xs[2]==500 and xs[3]==1100 and all==1700)
level,xs,all=Model.flow({{400,500,600},{300,400,500}},1600,148,70); assert(level==2 and all==1496 and xs[2]==448)
level,xs,all=Model.flow({{900,900}},1000,148,70); assert(level==1 and all==1870,'none fits: the last')
level,xs,all=Model.flow({{400}},1600,148,70); assert(level==1 and xs[1]==0 and all==400)
assert(Model.width('ที่',10)==8 and Model.width('記',10)==13.4)

local n=0
for lang,w in pairs(T) do
    if type(w)=='table' and w.adam then
        n=n+1
        for k,s in pairs(E) do
            local got=w.adam.results[k]
            assert(type(got)=='string' and got~='' and select(2,got:gsub('%%d',''))==select(2,s:gsub('%%d','')),lang..' '..k)
        end
    end
end
assert(n==22,n)
assert(T.ru.adam.screen.first:find(T.ru.adam.results.first,1,true)==1,'the missions screen\'s word for a first clear')
print('adam results model_test ok')
