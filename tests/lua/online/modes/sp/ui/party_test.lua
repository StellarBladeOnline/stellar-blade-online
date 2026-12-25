-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/ui/party.lua over fake members: who has a seat, each state, a lost link of up to Party.STAY s, one
-- who leaves, the end page's list and the lines' text.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Party=require('online.modes.sp.ui.party')
local W=require('ui.text').en
local g={now=100,run='R1',party=77,members={},words={},vitals={}}
local P=Party.new({clock=function() return g.now end,run=function() return g.run end,party=function() return g.party end,
    members=function() return g.members end,vitals=function(m) return g.vitals[m.id] end,
    word=function(id,run) return run=='R1' and g.words[id] or nil end})
-- The lines as '<name> <hp> <key>', after one tick.
local function lines()
    P.tick()
    local t={}
    for i,l in ipairs(P.lines()) do t[i]=l.name..' '..tostring(l.hp)..' '..l.key end
    return table.concat(t,', ')
end
local function ended()
    local t={}
    for i,m in ipairs(P.members()) do t[i]=m.name..' '..m.key end
    return table.concat(t,', ')
end
local function vit(hp,life,party) return {hp=hp,max_hp=200,life=life or 2,party=party or 77} end

-- who_has_a_seat: a word for our run or vitals with its party id. Not a member of the session who plays no run.
g.members={{id='1',name='Ada',linked=true},{id='2',name='Bea',linked=true},{id='3',name='Cy',linked=true}}
assert(lines()=='')
g.vitals['1'],g.vitals['3']=vit(164),vit(100,2,5)
assert(lines()=='Ada 82 fight',lines())
-- each_state: her word. Health only while her vitals are the run's. A dead player is down whatever her word.
for word,key in pairs({coming='way',wait='way'}) do g.words['2']=word; assert(lines()=='Ada 82 fight, Bea nil '..key,lines()) end
g.vitals['2']=vit(1)
for word,key in pairs({hold='wait',play='fight',away='away'}) do
    g.words['2']=word; assert(lines()=='Ada 82 fight, Bea 1 '..key,lines())
end
g.words['2']='away'
for life=3,5 do g.vitals['2']=vit(1,life); assert(lines()=='Ada 82 fight, Bea nil down',lines()) end
g.vitals['2']=vit(0); assert(lines()=='Ada 82 fight, Bea nil down')
g.vitals['2']=vit(300); assert(lines()=='Ada 82 fight, Bea 100 away',lines())
-- a_lost_link: silent or out of the lobby, 60 s. Back in time she has her line again.
g.members[2].lost=true; assert(lines()=='Ada 82 fight, Bea nil back')
g.now=159; assert(lines()=='Ada 82 fight, Bea nil back')
g.members[2].lost=nil; assert(lines()=='Ada 82 fight, Bea 100 away')
local bea=table.remove(g.members,2); assert(lines()=='Ada 82 fight, Bea nil back')
g.now=218; assert(lines():find('Bea')); g.now=219; assert(lines()=='Ada 82 fight',lines())
assert(ended()=='Ada fight, Bea out')
g.members[#g.members+1]=bea; assert(lines()=='Ada 82 fight, Bea 100 away')
-- she_leaves: no line at once. On the end page she is out, unless she left with the run's end.
g.words['2']='no'; assert(lines()=='Ada 82 fight')
g.now=223; P.tick(); assert(ended()=='Ada fight, Bea away'); g.now=225; assert(ended()=='Ada fight, Bea out')
-- the_run_is_over: no line. The end page's list stays until the next run.
g.run=nil; assert(lines()=='' and ended()=='Ada fight, Bea out')
g.run,g.party='R2',88; assert(lines()=='' and ended()=='')
-- the_text: a long name is cut at whole letters. An empty one reads Partner.
assert(Party.text({name='Ada',hp=82,key='fight'},W)=='Ada \u{B7} 82 % \u{B7} fighting')
assert(Party.text({name='',key='down'},W)=='Partner \u{B7} DOWN')
assert(Party.short(('\u{E9}'):rep(25))==('\u{E9}'):rep(20) and Party.short('Ada')=='Ada')
print('online/modes/sp/ui/party_test ok')
