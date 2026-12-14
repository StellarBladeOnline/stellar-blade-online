-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree_page.lua in the SBO menu's tab (ui/kit/hub_help.lua) over the real progress.lua on fake files:
-- no title without a class; the rows and their values; a node is taken by its second Select within 10 s, by pad, by
-- keyboard or by click; each refusal says why; the reset by its second Select within 3 s; the list scrolls; a file
-- that cannot be read is one row. Every refusal has its words.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local TreePage=require('fight.classes.ui.tree_page')
local T=require('ui.text')
local W=T.en
local t=W.classes
local HEAD='v1 day=2026-12-14 got=0 last=-\n'
local class,tier,now,file,held,full,cooling,fight,writes=nil,nil,0,nil,false,false,nil,false,0
local progress
local function new()
    progress=require('fight.classes.progress.progress').new({save=function() return 'a' end,
        read=function() if held then return nil,true end return file end,
        write=function(_,text) if full then return false end writes=writes+1 file=text return true end,
        tier=function() return tier end,cooling=function() return cooling end,fighting=function() return fight end,
        day=function() return '2026-12-14' end,clock=function() return now end,say=function() end,
        log=function() end})
end
new()
local words=W
local p=TreePage.new({state=function() return class end,progress={state=function() return progress.state() end,
    of=function(id) return progress.of(id) end,why=function(...) return progress.why(...) end,
    take=function(...) return progress.take(...) end,reset=function(id) return progress.reset(id) end},
    tier=function() return tier end,clock=function() return now end})
assert(p.title(W)==nil and #p.rows(W)==0)
class='vitalist'
assert(p.title(W)=='Class tree')
local function rows()
    local out={}
    for _,r in ipairs(p.rows(W)) do out[#out+1]=r.label..'|'..(r.head and 'head' or r.value) end
    return table.concat(out,'\n')
end
-- no file: level 1 with a point; escalation closed, its tiers on the late nodes
local LATE='Escalation tier 2\n%s|Escalation tier 4\n'
local FRESH='Vitalist, level 1|Points: 1\nClass XP|0 / 120\nReset points|\nHeal pulse|head\nQuick pulse|Cost: 1\n'
    ..'Deep pulse|Cost: 2\n'
    ..'Shield pulse|'..LATE:format('Twin pulse')..'Second wind|head\nEarly wind|Cost: 1\nLong wind|Cost: 2\n'
    ..'Strong wind|'..LATE:format('Hard return')..'Both tools|head\nField medic|Cost: 1\nFresh start|Cost: 2\n'
    ..'Beta pulse|'..LATE:format('After glow'):sub(1,-2)
assert(rows()==FRESH,rows())
-- in the tab
local drawn,hovered={},nil
local tab=require('ui.kit.hub_help').new({id='modes',plain=true,words=function() return words end,
    rows={draw=function(specs,focus,detail,status) drawn={specs=specs,focus=focus,detail=detail,status=status} end,
        hovered=function() return hovered end,drop=function() end},
    pages=function() return {p} end,close=function() end,log=function() end})
local function nav(word) tab.nav(word); tab.draw() end
local function lit() return drawn.specs[drawn.focus] end
local function go(label)
    for _=1,40 do
        if lit().label==label then return end
        nav('down')
    end
    error('no row '..label)
end
tab.enter(); tab.draw(); nav('select')
assert(lit().label=='Vitalist, level 1' and drawn.status=='Class tree')
nav('right')
assert(drawn.detail=='Each level gives one point. A node costs 1 to 4 points and needs the one before it.',drawn.detail)
nav('down'); nav('select')
assert(drawn.detail:find('Highest level now: 3.',1,true),drawn.detail)
nav('down'); assert(lit().label=='Reset points'); nav('down')
assert(lit().label=='Quick pulse' and lit().value=='Cost: 1','the heading is skipped')
-- left and right say what it does and take nothing; the first Select asks, the second takes
nav('left'); assert(drawn.detail=='Heal pulse is ready 5 s sooner.')
nav('right'); nav('right'); assert(writes==0)
nav('select')
assert(drawn.detail=='Heal pulse is ready 5 s sooner. Select again to take it. Cost: 1.' and writes==0,drawn.detail)
now=now+10.1; nav('select')
assert(drawn.detail:find('Select again',1,true) and writes==0,'later than 10 s it asks again')
now=now+9; nav('select')
assert(drawn.detail=='Quick pulse taken. Points left: 0.' and lit().value=='Taken' and writes==1,drawn.detail)
assert(file=='v1 day=2026-12-14 got=0 last=?\nvitalist xp=0 tree=1.0.0\n' and lit().label=='Quick pulse',file)
nav('select')
assert(drawn.detail=='Heal pulse is ready 5 s sooner.' and writes==1,'taken: what it does')
-- each refusal, by its first Select
local function refused(label,why)
    go(label)
    for _=1,2 do
        nav('select')
        assert(drawn.detail:sub(-#why)==why,label..': '..tostring(drawn.detail))
    end
    assert(writes==1)
end
refused('Deep pulse','Heal pulse heals 45% of max HP, not 35%. Points missing: 2.')
refused('Twin pulse','Heal pulse holds two charges. Take the node before it first.')
file=HEAD..'vitalist xp=19470 tree=2.0.0\n'; new(); tab.draw()
refused('Shield pulse','Heal pulse also fills 40% of the shield. It needs Escalation tier 2.')
assert(lit().value=='Escalation tier 2')
tier=false; tab.draw() -- Its file does not read yet.
refused('Shield pulse','Escalation cannot be read right now.')
tier=2; tab.draw()
assert(lit().value=='Cost: 3')
nav('select'); full=true; nav('select')
assert(drawn.detail==t.tree.why_write and lit().value=='Cost: 3' and writes==1,drawn.detail)
full=false
-- a Select on another node between the two asks again there
nav('select'); go('Early wind'); nav('select')
assert(drawn.detail:find('Select again to take it. Cost: 1.',1,true) and writes==1)
go('Shield pulse'); nav('select'); assert(drawn.detail:find('Select again',1,true) and writes==1)
nav('select'); assert(drawn.detail=='Shield pulse taken. Points left: 6.' and writes==2,drawn.detail)
-- the mouse: the row under it, in a list that scrolled
go('After glow')
assert(#drawn.specs==11 and drawn.focus==11)
for i,s in ipairs(drawn.specs) do if s.label=='Field medic' then hovered=i end end
nav('click'); assert(lit().label=='Field medic' and drawn.detail:find('Select again',1,true) and writes==2)
for i,s in ipairs(drawn.specs) do if s.label=='Field medic' then hovered=i end end
nav('click'); assert(lit().value=='Taken' and writes==3 and file:find('tree=3.0.1\n',1,true),file)
hovered=1 -- A heading under the mouse takes nothing.
for i,s in ipairs(drawn.specs) do if s.kind=='header' then hovered=i end end
nav('click'); assert(lit().label=='Field medic' and writes==3)
-- two clicks of a still mouse on any slot, wherever the list stands and whether the hover scrolled it first: they act
-- on the row that is there. Only the Reset row gives the points back
local kept,count=file,writes
for start=1,18 do for _,hover in ipairs({false,true}) do for slot=1,11 do
    file=HEAD..'vitalist xp=283620 tree=1.1.1\n'; new(); tier=6
    hovered=nil; tab.enter(p,function(r) return r.label==p.rows(W)[start].label end); tab.draw()
    local function pass() tab.tick(0.2); tab.draw() end
    pass(); pass()
    hovered=slot
    if hover then pass() end
    local under=drawn.specs[slot]
    local mark=file
    nav('click'); pass()
    assert(file==mark and drawn.specs[slot].label==under.label,'the row moved away from the mouse: '..under.label)
    nav('click')
    if under.label=='Reset points' then assert(file:find('tree=0.0.0',1,true))
    elseif under.label=='Deep pulse' or under.label=='Long wind' or under.label=='Fresh start' then
        assert(drawn.specs[slot].value=='Taken' and file~=mark,under.label)
    else assert(file==mark,under.label) end
end end end
file,writes,hovered=kept,count,nil; new(); tier=2; tab.enter(p); tab.draw()
-- the reset: asked, then done within 3 s; refused in a fight and while a tool cools down
go('Reset points'); nav('right'); assert(drawn.detail==t.tree.free)
nav('select'); assert(drawn.detail==t.tree.confirm_reset and writes==3)
now=now+3.1; nav('select'); assert(drawn.detail==t.tree.confirm_reset and writes==3)
cooling=12.2; nav('select'); assert(drawn.detail==t.why_cooling:format(13) and writes==3,drawn.detail)
cooling,fight=nil,true; nav('select'); nav('select'); assert(drawn.detail==t.why_fight and writes==3,drawn.detail)
fight=false; nav('select'); nav('select')
assert(drawn.detail=='All points are free again.' and writes==4 and file==HEAD..'vitalist xp=19470 tree=0.0.0\n')
-- the highest level of the tier, then of the mod
local function xp() return p.rows(W)[2].value end
tier=2; assert(xp()=='Highest level'); tier=3; assert(xp()=='19470 / 24540')
tier=nil; assert(xp()=='Highest level')
tier=false; assert(xp()=='19470 / 24540' and select(2,p.rows(W)[2].select())==t.tree.why_unread)
tier,file=6,HEAD..'vitalist xp=283620 tree=4.4.4\n'; new(); assert(xp()=='Highest level')
assert(not rows():find('Cost',1,true) and select(2,rows():gsub('|Taken',''))==12)
-- a file that does not read: one row with why, nothing written
for state,set in pairs({broken=function() file='what' end,held=function() held=true end}) do
    set(); new(); tab.enter(); tab.draw(); nav('select')
    assert(#drawn.specs==1 and lit().label=='Class progress cannot be read')
    nav('select'); assert(drawn.detail==t.tree['why_'..state] and writes==4,state)
    held,file=false,nil
end
-- no space after a Chinese or Japanese full stop, one after any other; the player's language
new(); words,tier=T.ja,nil
local row=p.rows(T.ja)[5]
local _,note=row.select()
assert(note==select(2,row.step(1))..T.ja.classes.tree.confirm:format(1) and not note:find('。 ',1,true),note)
_,note=p.rows(T.de)[5].select(); assert(note:find('%. %u'),note)
-- every reason progress.lua and tree.lua give has its words, the rest shows as it is
local function source(path)
    local h=assert(io.open('mod/StellarBladeOnline/Scripts/fight/classes/progress/'..path,'rb'))
    local s=h:read('a'); h:close()
    return s
end
local given,n={broken=true,held=true},0
for why in (source('progress.lua')..source('tree.lua')):gmatch("return [%a ,]*'(%a+)'") do
    if why~='taken' and why~='nosave' then -- Nothing to say of it; no class then, so no page.
        given[why]=true
        assert(TreePage.why(t,why,7)~=why,why..': no words')
    end
end
for k in pairs(t.tree) do
    local why=k:match('^why_(%a+)$')
    if why then n=n+1; assert(given[why],k..': nobody gives it') end
end
assert(n==7,n..' reasons')
assert(TreePage.why(t,'sbo off is active')=='sbo off is active')
print('classes tree_page_test ok')
