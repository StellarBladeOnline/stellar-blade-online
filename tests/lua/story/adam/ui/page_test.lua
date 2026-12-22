-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/page.lua: Talk to Adam first; with a record Start is the top row, Talk below it; no record: one row that says why; the Tier row at the squad's tier
-- (tops 4, 2, 3: 2), right past it refused, left goes to 1; tier 1 shows mission 3 Done; mission 5 with 4 undone is
-- Locked and names 4; a pick, then Start runs o.start with the mission and the tier; Start without a pick refused; no
-- title while hidden. Resume and Give up above Start while her run is open, Join the host on top while invited.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Page=require('story.adam.ui.page')
local W=require('ui.text').en
local P=W.adam.page
local tops,hidden,started,talks={},false,nil,0
local done={[1]={[3]=true}}
local page=Page.new({hidden=function() return hidden end,members=function() return tops end,
    open=function(i) if i<=4 then return true end return false,'previous' end,
    done_at=function(i,t) return (done[t] or {})[i]==true end,
    name=function(i) if i==4 then return 'Altess Levoire' end end,
    talk=function() talks=talks+1 return true end,
    start=function(i,t) started={i,t} return false,'not yet' end})
assert(page.title(W)==P.title); hidden=true; assert(page.title(W)==nil,'hidden: no title'); hidden=false
local rows=page.rows(W)
assert(#rows==2 and rows[1].label==P.talk and rows[2].label==P.none,'no record: Talk and why')
assert(select(2,rows[2].select())==P.none_why)
rows[1].select(); assert(talks==1,'Talk to Adam')
tops={4,2,3}
local function by(id) for _,r in ipairs(page.rows(W)) do if r.id==id then return r end end end
rows=page.rows(W); assert(rows[1].id=='start' and rows[2].id=='talk' and rows[3].id=='tier','Start on top, then Talk and Tier')
assert(by('tier').label==P.tier:format(W.difficulty[2],2),'the squad tier: 2')
local ok,why=by('tier').step(1); assert(not ok and why==P.tier_high:format(W.difficulty[2]),'right past 2 refused')
assert(by('tier').step(-1)); assert(by('tier').label==P.tier:format(W.difficulty[1],1),'left: tier 1')
assert(not by('tier').step(-1),'left past 1 refused')
assert(by('mission3').value==P.is_done,'tier 1: mission 3 Done')
assert(by('mission4').value==P.is_open and by('mission4').label=='4  Altess Levoire','the game title of mission 4')
assert(by('mission1').label=='1  '..W.escalation.names[1],'SBO name without a game title')
local m5=by('mission5'); assert(m5.value==P.locked,'mission 5 Locked')
ok,why=m5.select(); assert(not ok and why==P.locked_why:format(4),'mission 5 names 4')
ok,why=by('start').select(); assert(not ok and why==P.no_pick,'Start without a pick')
assert(by('mission4').select()); assert(by('start').value=='4')
ok,why=by('start').select(); assert(not ok and why=='not yet' and started[1]==4 and started[2]==1,'Start: mission 4, tier 1')
-- Mid-mission play: Resume and Give up over Start while her run is open; Join the host on top while invited.
local run,inv,said=nil,nil,{}
local mid=Page.new({hidden=function() return false end,members=function() return {2} end,
    open=function() return true end,done_at=function() return false end,name=function() end,
    talk=function() return true end,start=function() return true end,
    run=function() return run end,invite=function() return inv end,
    resume=function() said[#said+1]='resume' return true,'r' end,
    giveup=function() said[#said+1]='giveup' return true,'g' end,
    join=function() said[#said+1]='join' return true,'j' end})
rows=mid.rows(W)
assert(rows[1].id=='start','no run, no invite: Start on top')
run={run='aa',mission=1,tier=2}
rows=mid.rows(W)
assert(rows[1].id=='resume' and rows[2].id=='giveup' and rows[3].id=='start')
assert(rows[1].label==P.resume and rows[1].value==P.run_value:format(1,W.difficulty[2]))
assert(select(2,rows[1].select())=='r' and select(2,rows[2].select())=='g')
inv={run='bb',mission=1,tier=3}
rows=mid.rows(W)
assert(rows[1].id=='join' and rows[1].value==P.run_value:format(1,W.difficulty[3]) and rows[2].id=='resume')
assert(select(2,rows[1].select())=='j' and table.concat(said,' ')=='resume giveup join')
-- The page without the mid-mission options (an older escalation): no such rows.
assert(page.rows(W)[1].id=='start')
print('adam_page_test ok')
