-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/ui/page.lua over the real tier.lua: one row that says why while closed, Open on the second Select
-- within 3 s, the tier and the next step once open, no title in Online or after sbo off. The words are the keys
-- themselves here; each one the page reads must be in ui/text/ once the table is there.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local used={}
local w={escalation=setmetatable({},{__index=function(_,k)
    used[k]=true
    return ({tier='tier %d',next='next %d'})[k] or k
end})}
local key,now,finished,files,full,hidden=nil,0,nil,{},false,false
local tier=require('story.escalation.tier').new({save=function() return key end,read=function(k) return files[k] end,
    write=function(k,t) if full then return false end files[k]=t return true end,finished=function() return finished end,
    say=function() end,clock=function() return now end,log=function() end})
local page=require('story.escalation.ui.page').new({tier=tier,hidden=function() return hidden end,
    clock=function() return now end})
local function pass(s) tier.tick() now=now+s tier.tick() end
local function only(id,label,ok,note)
    local rows=page.rows(w)
    assert(#rows==1 and rows[1].id==id and rows[1].label==label and rows[1].value=='',rows[1].id..' '..rows[1].label)
    local got,said=rows[1].select()
    assert(got==ok and said==note,tostring(said))
end
assert(page.title(w)=='title'); hidden=true; assert(page.title(w)==nil); hidden=false
only('nosave','no_save',false,'no_save')
key='a'; pass(4); only('wait','wait',false,'wait')
finished=false; pass(4); only('unfinished','unfinished',false,'unfinished_why')
files.b='x'; key='b'; pass(4); only('broken','broken',false,'broken_why')
key='a'; finished=true; pass(4)
-- the first Select says what changes; 3 s later it asks again
only('open','open',true,'confirm'); now=now+3.1; only('open','open',true,'confirm')
full=true; only('open','open',false,'unwritten'); full=false
assert(tier.tier()==nil)
only('open','open',true,'confirm'); only('open','open',true,'opened')
assert(tier.tier()==0)
local function rows(a,b,how)
    local r=page.rows(w)
    assert(#r==2 and r[1].label==a and r[2].label==b,r[1].label..' / '..r[2].label)
    for _,x in ipairs(r) do local ok,note=x.select() assert(ok and note==how,note) end
end
rows('tier 0','next 1','how')
for i=1,4 do tier.beaten(6,'k'..i) end
rows('tier 4','next 5','how'); tier.beaten(6,'k5'); rows('tier 5','next_god','how_god')
tier.beaten(6,'k6'); rows('tier 6','top','how')
local en=rawget(require('ui.text').en,'escalation')
if en then for k in pairs(used) do assert(type(en[k])=='string',k) end end
print('escalation_page_test ok')
