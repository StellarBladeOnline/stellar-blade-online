-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/page.lua in English: no title without a save, the start, the current quest, skip behind a Yes/No
-- confirm with Lily's skip line, Skip this step, a quest that waits, the optional stops' wait, a replay. The chain is
-- the real one over a file in memory. Lily's notice lines fit the notice in every language.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local W=require('ui.text').en
local text,key,open,off,first=nil,nil,{},false,true
local chain=require('online.tour.chain').new({save=function() return key end,read=function() return text end,
    write=function(_,t) text=t; return true end,has=function(id) return id~='social' end,
    sees=function(id) return open[id] end,first_mission=function() return first end,say=function() end,
    log=function() end})
local seen,played,voiced=false,0,{}
local page=require('online.tour.ui.page').new({chain=chain,off=function() return off end,
    key=function(id) return ({wheel='F3',gun='G'})[id] end,
    intro_seen=function() return seen end,play_intro=function() played=played+1; return true end,
    voice=function(k) voiced[#voiced+1]=k end})
local function row(id) for _,r in ipairs(page.rows(W)) do if r.id==id then return r end end end
local function select(id) local r=assert(row(id),id); return r.select() end
assert(page.title(W)==nil and #page.rows(W)==1)
key='a'; chain.tick(); assert(page.title(W)==W.tour.title)
off=true; assert(page.title(W)==nil); off=false
assert(row('start').label==W.tour.start and row('now')==nil and row('quest_social')==nil)
local ok,note=select('start')
assert(ok and note==W.tour.quests.tour.how and row('now').label==W.tour.quests.tour.name and not row('start'))
ok,note=select('quest_gun'); assert(note==W.tour.later and chain.view().at=='tour')
open.tour=true; chain.tick(); open.tour=nil; chain.tick()
assert(row('quest_tour').value==W.tour.done and row('now').label==W.tour.quests.adam.name)
-- a done quest plays again
ok,note=select('quest_tour'); assert(note==W.tour.quests.tour.how and chain.view().again)
-- no Skip this step during a replay
assert(row('skip_step')==nil)
-- skip asks first: Yes and No rows; No, or another row, forgets the question; Yes skips
assert(row('confirm_yes')==nil)
ok,note=select('skip'); assert(ok and note=='Lily: '..W.tour.skip_line and chain.view().state=='on','Lily\'s skip line')
assert(voiced[#voiced]=='skip_line','her skip line voiced')
assert(row('confirm_yes').label==W.tour.confirm_yes and row('confirm_no').label==W.tour.confirm_no)
select('confirm_no'); assert(row('confirm_yes')==nil and chain.view().state=='on')
select('skip'); select('quest_gun'); assert(row('confirm_yes')==nil and chain.view().state=='on')
select('skip'); ok,note=select('confirm_yes')
assert(note==W.tour.skipped and chain.view().state=='skipped' and not row('skip') and not row('confirm_yes'))
assert(row('start').label==W.tour.resume)
select('quest_gun'); assert(chain.view().at=='gun' and row('now').label==W.tour.quests.gun.name)
-- the words name the player's own key
ok,note=select('now'); assert(note=='Press G, or tap D-pad Right on a controller.',note)
ok,note=select('quest_wheel'); assert(note=='Hold F3, or hold D-pad Right on a controller.',note)
-- Skip this step: asked first, then the next quest, the skipped one not done
text,key=nil,'b'; chain.tick(); select('start'); assert(chain.view().at=='tour')
ok,note=select('skip_step'); assert(chain.view().at=='tour' and row('confirm_yes'))
ok,note=select('confirm_yes')
assert(chain.view().at=='adam' and note==W.tour.quests.adam.how and not row('quest_tour').value:find('.'))
assert(chain.skip_step() and chain.view().at=='closet')
-- the optional stops wait for the first mission: no Start (they come by themselves), Skip the guide still offered
text,key,first='v2 state=wait at=none done=tour,adam social=none\n','c',false; chain.tick()
assert(chain.view().state=='wait' and not row('start') and row('skip') and not row('now'))
first=true; chain.tick(); assert(chain.view().at=='closet' and row('now').label==W.tour.quests.closet.name)
-- the intro plays again from her page once it was seen (Q10)
assert(row('intro')==nil,'no replay before the intro was seen')
seen=true; assert(row('intro').label==W.tour.intro_again)
ok=select('intro'); assert(ok and played==1)
-- every quest has its name and words; Lily's line (say) only where it is approved
for _,q in ipairs(require('online.tour.quests')) do
    local t=assert(W.tour.quests[q.id],q.id)
    assert(t.name and t.how,q.id)
end
assert(W.tour.quests.adam.say==nil,'Adam\'s quest has no approved line of Lily\'s')
for _,id in ipairs({'tour','social','closet','wheel','gun','clerk'}) do assert(W.tour.quests[id].say,id) end
-- no guide string names a character: the player may not be EVE (Q91). Lily's intro line 3 speaks of the real EVE, whose
-- missions the player lives in the pod (Schizo, 21 December 2026).
local function noname(t,at)
    for k,v in pairs(t) do
        if type(v)=='table' then noname(v,at..k..'.')
        elseif (at..k):match('%.tour%.intro%.lines%.3$') then assert(v:find('EVE',1,true),at..k)
        else assert(not tostring(v):upper():find('%f[%w]EVE%f[%W]'),at..k) end
    end
end
for culture,t in pairs(require('ui.text')) do if type(t)=='table' and t.tour then noname(t.tour,culture..'.tour.') end end
-- every line Lily says as a notice, with her name, within the notice's 200 bytes in every language
for culture,t in pairs(require('ui.text')) do
    local g=type(t)=='table' and t.tour
    if g then
        local lines={}
        for _,q in pairs(g.quests) do lines[#lines+1]=q.say end
        for _,x in pairs(g.stops) do lines[#lines+1]=x end
        for _,x in pairs(g.reminders) do lines[#lines+1]=x end
        for _,x in ipairs(lines) do assert(#g.says:format(g.lily,x)<=200,culture..': '..x) end
    end
end
print('tour_page_test ok')
