-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/page.lua in English: no title without a save, the start, the current quest, skip on the second
-- Select, a quest that waits, a replay. The chain is the real one over a file in memory.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local W=require('ui.text').en
local text,key,now,open,off=nil,nil,0,{},false
local chain=require('online.tour.chain').new({save=function() return key end,read=function() return text end,
    write=function(_,t) text=t; return true end,has=function(id) return id~='chat' end,
    sees=function(id) return open[id] end,pay=function() return nil,'no' end,say=function() end,
    clock=function() return now end,log=function() end})
local page=require('online.tour.ui.page').new({chain=chain,clock=function() return now end,off=function() return off end,
    key=function(id) return ({wheel='F3',gun='G'})[id] end})
local function row(id) for _,r in ipairs(page.rows(W)) do if r.id==id then return r end end end
local function select(id) local r=assert(row(id),id); return r.select() end
assert(page.title(W)==nil and #page.rows(W)==1)
key='a'; chain.tick(); assert(page.title(W)==W.tour.title)
off=true; assert(page.title(W)==nil); off=false
assert(row('start').label==W.tour.start and row('now')==nil and row('quest_chat')==nil)
local ok,note=select('start')
assert(ok and note==W.tour.quests.character.how and row('now').label==W.tour.quests.character.name and not row('start'))
ok,note=select('quest_gun'); assert(note==W.tour.later and chain.view().at=='character')
open.character=true; chain.tick(); open.character=nil; chain.tick()
assert(row('quest_character').value==W.tour.done and row('now').label==W.tour.quests.closet.name)
-- a done quest plays again
ok,note=select('quest_character'); assert(note==W.tour.quests.character.how and chain.view().again)
-- skip: twice within 3 s, another row in between forgets it
ok,note=select('skip'); assert(note==W.tour.confirm_skip)
now=4; ok,note=select('skip'); assert(note==W.tour.confirm_skip and chain.view().state=='on')
select('quest_gun'); ok,note=select('skip'); assert(note==W.tour.confirm_skip)
ok,note=select('skip'); assert(note==W.tour.skipped and chain.view().state=='skipped' and not row('skip'))
assert(row('start').label==W.tour.resume)
select('quest_gun'); assert(chain.view().at=='gun' and row('now').label==W.tour.quests.gun.name)
-- the words name the player's own key
ok,note=select('now'); assert(note=='Press G, or tap D-pad Right on a controller.',note)
ok,note=select('quest_wheel'); assert(note=='Hold F3, or hold D-pad Right on a controller.',note)
-- every quest has its words
for _,q in ipairs(require('online.tour.quests')) do
    local t=assert(W.tour.quests[q.id],q.id)
    assert(t.name and t.say and t.how,q.id)
end
print('tour_page_test ok')
