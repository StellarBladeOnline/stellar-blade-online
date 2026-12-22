-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua over the real tier.lua: one row that says why without a tier, the tier by its name and
-- its place at once on a save with no file, the missions done there and a row for each mission, no title in Online or
-- after sbo off. The words are the keys themselves here; each one the page reads must be in ui/text/.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local used={}
local NAMES={}
for i=1,15 do NAMES[i]='name '..i end
local w={escalation=setmetatable({},{__index=function(_,k)
    used[k]=true
    if k=='names' then return NAMES end
    return ({tier='%s, tier %d',done='done %d',mission_open='slot %d',mission_replay='slot %d or replay %d',
        mission_end='end in slot %d',mission_fresh='fresh in slot %d',end_fresh='fresh end in slot %d'})[k] or k
end}),difficulty={'Dawn','Dusk','Eclipse','Abyss','Void','Extinction'}}
local key,now,files,hidden,names,slot=nil,0,{},false,{},2
local tier=require('story.escalation.tier').new({save=function() return key end,read=function(k) return files[k] end,
    write=function(k,t) files[k]=t return true end,cycle=function() return 1 end,low=function() return false end,
    missions=function() end,keep=function() return true end,say=function() end,clock=function() return now end,log=function() end})
local page=require('story.escalation.ui.page').new({tier=tier,hidden=function() return hidden end,
    name=function(i) return names[i] end,slot=function() return slot end})
local function pass(s) tier.tick() now=now+s tier.tick() end
local function only(id,label,ok,note)
    local rows=page.rows(w)
    assert(#rows==1 and rows[1].id==id and rows[1].label==label and rows[1].value=='',rows[1].id..' '..rows[1].label)
    local got,said=rows[1].select()
    assert(got==ok and said==note,tostring(said))
end
assert(page.title(w)=='title'); hidden=true; assert(page.title(w)==nil); hidden=false
only('nosave','no_save',false,'no_save')
files.b='x'; key='b'; pass(4); only('broken','broken',false,'broken_why')
local function rows(a,b,how)
    local r=page.rows(w)
    assert(#r==17 and r[1].label==a and r[2].label==b,r[1].label..' / '..r[2].label)
    for i=1,2 do local ok,note=r[i].select() assert(ok and note==how,note) end
end
-- a save with no file: tier 1 at once, before any read. Nothing is written
key='a'; rows('Dawn, tier 1','done 0','how'); assert(next(files)=='b' and next(files,'b')==nil)
local ALL=('1'):rep(15)
files.c='v4 tier=5 cycle=1 fresh='..ALL..' done=011000000000001'; key='c'; rows('Void, tier 5','done 3','how')
files.d='v4 tier=6 cycle=1 fresh='..ALL..' done=011111111111111'; key='d'; rows('Extinction, tier 6','done 12','top')
files.e='v4 tier=6 cycle=1 fresh='..ALL..' done='..ALL; key='e'; rows('Extinction, tier 6','top','top')
files.g='v4 tier=6 cycle=1 fresh='..ALL..' done=111111111111001'; key='g'; rows('Extinction, tier 6','top','top') -- one ending
-- a row for each mission, in the story's order: its number, the game's title of it (SBO's name without one), Done or
-- Open. Select on an open one says where it can be done: New Game+ on the save the tier is of, missions 1 to 3 (Eidos 7)
-- also in a replay. Coop slot 5 has none: the replay is written there. One seen not done (fresh): finish it on that
-- save. The three finales: the story's end.
key='c'; names={[2]='The Scavenger',[3]=('long '):rep(11)}
local ids={}
for i,x in ipairs(page.rows(w)) do ids[x.id]=i end
for i=1,15 do assert(ids['mission'..i]==i+2,'mission '..i) end
assert(ids.mission16==nil)
local function mission(i,label,value,ok,note)
    local x=page.rows(w)[i+2]
    assert(x.label==label and x.value==value,x.label..' '..x.value)
    local got,said=x.select()
    assert(got==ok and said==note,tostring(said))
end
mission(1,'1  name 1','is_open',true,'fresh in slot 3'); mission(2,'2  The Scavenger','is_done',true,'is_done')
mission(3,'3  long long long long long long','is_done',true,'is_done') -- cut to the menu's 34 columns
mission(15,'15  name 15','is_done',true,'is_done')
key='a'; mission(2,'2  The Scavenger','is_open',true,'slot 3 or replay 2')
mission(1,'1  name 1','is_open',true,'slot 3 or replay 2')
mission(3,'3  long long long long long long','is_open',true,'slot 3 or replay 2')
mission(4,'4  name 4','is_open',true,'slot 3')
for i=13,15 do mission(i,i..'  name '..i,'is_open',true,'end in slot 3') end
slot=0; mission(2,'2  The Scavenger','is_open',true,'slot 1 or replay 0')
slot=4; mission(2,'2  The Scavenger','is_open',true,'slot 5')
-- seen not done yet (fresh) is still open: finish it there, the end too, mission 2 with no replay
files.f='v4 tier=1 cycle=1 fresh='..ALL..' done='..('0'):rep(15); key='f'; mission(5,'5  name 5','is_open',true,'fresh in slot 5')
mission(2,'2  The Scavenger','is_open',true,'fresh in slot 5'); mission(13,'13  name 13','is_open',true,'fresh end in slot 5')
-- The 17 rows are more than the menu shows at once. Up and down (a pad's or the keyboard's) and the mouse, which moves
-- between the last two rows on screen, both reach the last one. Each word of the detail line is the focused row's.
local spot,first,last,lit=nil,nil,nil,nil
local tab=require('ui.kit.hub_help').new({plain=true,words=function() return w end,close=function() end,
    pages=function() return {page} end,rows={draw=function(s,f,d) first,last,lit=s[1].label,s[11] and s[11].label,s[f] and d end,
    hovered=function() return spot end,drop=function() end}})
tab.enter(page); tab.draw(); assert(first=='Dawn, tier 1' and last=='9  name 9')
for _=1,16 do tab.nav('down') end
tab.nav('select'); tab.draw(); assert(last=='15  name 15' and lit=='fresh end in slot 5',lit)
tab.enter(page); tab.draw()
for i=1,14 do spot=10+i%2; tab.tick(1) end
spot=11; tab.tick(1); assert(last=='15  name 15')
tab.nav('click'); tab.draw(); assert(lit=='fresh end in slot 5')
local en=rawget(require('ui.text').en,'escalation')
if en then for k in pairs(used) do assert(type(en[k])==(k=='names' and 'table' or 'string'),k) end end
print('escalation_page_test ok')
