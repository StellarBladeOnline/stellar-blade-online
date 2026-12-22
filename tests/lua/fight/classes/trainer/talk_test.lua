-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/talk.lua: the start set by kind (first, none, changed, common), lines skipped and timed, the
-- list's rows with and without a class, End Conversation and Back play the end set then close, Change class waits for
-- her page then says changed_ok or kept, Class tree waits for the screen then only the end set, Respec asks Yes / No,
-- nothing to respec, a refusal said, every set of en's words well formed.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Talk=require('fight.classes.trainer.talk')
local W=require('ui.text').en
local T=W.classes.trainer.talk
local f
local function fake(kept,class)
    f={kept=kept,class=class,t=0,said={},pages=0,trees=0,respecs=0,handoffs=0}
    f.talk=Talk.new({words=function() return W end,state=function() return f.class end,
        price=function() return f.price end,
        respec=function() f.respecs=f.respecs+1 if f.refuse~=nil then return false,f.refuse or nil end return true end,
        page=function() f.pages=f.pages+1 return f.page_ok~=false,'no page' end,
        tree=function() f.trees=f.trees+1 return true end,
        store={load=function() return f.kept end,save=function(s) f.kept=s end},
        say=function(fn) f.said[#f.said+1]=fn(W) end,now=function() return f.t end,rand=function() return 1 end,
        online=function() return f.online==true end,eve=function() return f.eve~=false end,
        handoff=function() f.handoffs=f.handoffs+1 end})
    return f.talk
end
local function line() local v=f.talk.view() return v and v.text end
local function skip(n) for _=1,n do f.talk.nav('select') end end
local function rows() local v=f.talk.view() assert(v and v.rows,'the list shows') return v.rows end
-- every set: lines of {aria|eve, text}
for k,sets in pairs(T) do
    if k~='who' and k~='rows' and k~='changed_to' then
        assert(#sets>=1,k)
        for _,set in ipairs(sets) do
            for _,l in ipairs(set) do assert((l[1]=='aria' or l[1]=='eve') and type(l[2])=='string' and #l[2]>0,k) end
        end
    end
end
-- Aria never says EVE's name, in any language (Schizo, 17 December): her voice says "you".
for name,words in pairs(require('ui.text')) do
    if type(words)=='table' and words.classes then
        for k,sets in pairs(words.classes.trainer.talk) do
            if k~='who' and k~='rows' and k~='changed_to' then
                for s,set in ipairs(sets) do for i,l in ipairs(set) do
                    for _,eve in ipairs({'EVE','\u{30A4}\u{30F4}','\u{C774}\u{BE0C}'}) do -- EVE, Japanese, Korean
                        assert(l[1]~='aria' or not l[2]:find(eve,1,true),('%s %s %d %d names EVE'):format(name,k,s,i))
                    end
                end end
            end
        end
    end
end
-- first talk: the first set, the class saved
local t=fake(nil,nil)
assert(t.start() and line()==T.first[1][1][2],'no talk saved: the first set')
assert(f.kept=='none','the talk is saved')
assert(not t.start(),'open already')
skip(#T.first[1])
local r=rows()
assert(#r==2 and r[1]==T.rows.pick and r[2]==T.rows.close,'no class: Choose a class (a first pick), End Conversation')
assert(T.rows.pick~=T.rows.class)
-- none / changed / common
fake('none',nil); f.talk.start(); assert(line()==T.none[1][1][2],'no class: the none set')
fake('lancer','tachyon'); f.talk.start(); assert(line()==T.changed[1][1][2],'another class since: the changed set')
assert(f.kept=='tachyon')
fake('lancer','lancer'); f.talk.start(); assert(line()==T.common[1][1][2],'same class: a common set')
-- a line's time: up after MIN at least, then the next
f.t=0; fake('lancer','lancer'); f.talk.start()
f.t=Talk.MIN-0.01; f.talk.tick(); assert(line()==T.common[1][1][2],'still the first line')
f.t=100; f.talk.tick(); assert(line()==T.common[1][2][2],'its time up: the next line')
-- the list with a class; moving wraps
skip(2)
r=rows()
assert(#r==4 and r[1]==T.rows.class and r[2]==T.rows.tree and r[3]==T.rows.respec and r[4]==T.rows.close,
    'with a class: four rows, Change class first')
f.talk.nav('up'); assert(f.talk.view().focus==4,'up from the top wraps')
f.talk.nav('down'); assert(f.talk.view().focus==1)
f.talk.nav('point',3); assert(f.talk.view().focus==3,'the mouse points')
-- End Conversation: the end set, then closed
f.talk.nav('point',4); f.talk.nav('select')
assert(line()==T['end'][1][1][2],'End Conversation: the end set')
skip(#T['end'][1]); assert(not f.talk.is_open() and f.talk.view()==nil,'then closed')
-- Back on the list: the same; with no class: end_none
fake('none',nil); f.talk.start(); skip(#T.none[1]); f.talk.nav('back')
assert(line()==T.end_none[1][1][2],'Back with no class: end_none')
-- Change class: waits for her page, then changed_to's line, changed_ok's rest and the end set
fake('none',nil); f.talk.start(); skip(#T.none[1]); f.talk.nav('select')
assert(f.pages==1 and f.talk.waiting()=='page' and not f.talk.is_open() and f.talk.view()==nil,'her page: waiting')
f.talk.nav('select'); assert(f.talk.waiting()=='page','no input while waiting')
f.class='lancer'; f.talk.back()
assert(line()==T.changed_to.lancer[2] and f.kept=='lancer','a class picked: its changed_to line, then changed_ok')
skip(#T.changed_ok[1]); assert(line()==T['end'][1][1][2],'then the end set')
-- the page closed with no change: kept
fake('lancer','lancer'); f.talk.start(); skip(3); f.talk.nav('select'); f.talk.back()
assert(line()==T.kept[1][1][2],'no change: kept')
-- the page refused: said, back on the list
fake('lancer','lancer'); f.page_ok=false; f.talk.start(); skip(3); f.talk.nav('select')
assert(f.said[1]=='no page' and f.talk.view().rows,'a refused page: said, the list again')
-- Class tree: waits, then the end set only
fake('lancer','lancer'); f.talk.start(); skip(3); f.talk.nav('point',2); f.talk.nav('select')
assert(f.trees==1 and f.talk.waiting()=='tree')
f.talk.back(); assert(line()==T['end'][1][1][2],'after the tree: the end set')
-- Respec: nothing to respec
fake('lancer','lancer'); f.talk.start(); skip(3); f.talk.nav('point',3); f.talk.nav('select')
assert(line()==T.respec_nothing[1][1][2],'no price: nothing to undo')
skip(1); assert(#rows()==4,'then the list')
-- Respec: asks, No goes back, Yes runs it then done + end
f.price=500; f.talk.nav('point',3); f.talk.nav('select')
assert(line()==T.respec_ask[1][1][2]); skip(1)
r=rows(); assert(#r==2 and r[1]==T.rows.yes and r[2]==T.rows.no,'Yes / No')
f.talk.nav('back'); assert(#rows()==4 and f.respecs==0,'Back: no respec')
f.talk.nav('point',3); f.talk.nav('select'); skip(1); f.talk.nav('select')
assert(f.respecs==1 and line()==T.respec_done[1][1][2],'Yes: the respec, then done')
skip(#T.respec_done[1]); assert(line()==T['end'][1][1][2],'then the end set')
-- a refused respec: said, the list again
fake('lancer','lancer'); f.price=500; f.refuse='no seeds'; f.talk.start(); skip(3)
f.talk.nav('point',3); f.talk.nav('select'); skip(1); f.talk.nav('select')
assert(f.said[1]=='no seeds' and #rows()==4,'refused: said, the list')
-- asked of the SBO server (no words: the record says it as a notice, then the answer): nothing said here
fake('lancer','lancer'); f.price=500; f.refuse=false; f.talk.start(); skip(3)
f.talk.nav('point',3); f.talk.nav('select'); skip(1); f.talk.nav('select')
assert(#f.said==0 and #rows()==4,'asked: nothing said, the list')
-- stop: closed at once
f.talk.stop(); assert(not f.talk.is_open() and not f.talk.waiting())
-- voiced: each line plays its wave and shows for its length plus GAP; a skip cuts it; stop hushes it
local played,stops={},0
local v=Talk.new({words=function() return W end,state=function() return 'lancer' end,price=function() end,
    respec=function() return true end,page=function() return true end,tree=function() return true end,
    store={load=function() return 'lancer' end,save=function() end},say=function() end,
    now=function() return f.t end,rand=function() return 2 end,
    voice={play=function(name) played[#played+1]=name return name:find('_eve_') and 1.0 or nil end,
        stop=function() stops=stops+1 end}})
f.t=0; v.start()
assert(played[1]=='SBO_Aria_common_02_01_aria_VO','the wave of set 2, line 1')
f.t=10; v.tick()
assert(played[2]=='SBO_Aria_common_02_02_eve_VO','no wave: the text time, then the next line plays')
local s0=stops
f.t=f.t+1.0+Talk.GAP-0.01; v.tick(); assert(#played==2,'a voiced line holds for its length plus GAP')
f.t=f.t+0.02; v.tick(); assert(#played==3 and stops>s0,'then the next, the last cut')
s0=stops; v.stop(); assert(stops>s0,'stop hushes the voice')
-- Change class to another class: changed_to's line of that class, its wave, then EVE's Understood.
do
    local cls,names,tt='vitalist',{},0
    local c=Talk.new({words=function() return W end,state=function() return cls end,price=function() end,
        respec=function() return true end,page=function() return true end,tree=function() return true end,
        store={load=function() return 'vitalist' end,save=function() end},say=function() end,
        now=function() return tt end,rand=function() return 1 end,
        voice={play=function(n) names[#names+1]=n return 0.1 end,stop=function() end}})
    c.start()
    while not c.view().rows do tt=tt+10; c.tick() end
    c.nav('select'); assert(c.waiting()=='page','Change class: her page')
    cls='lancer'; c.back()
    local v=c.view()
    assert(v.who=='aria' and v.text==W.classes.trainer.talk.changed_to.lancer[2],'the Lancer line')
    assert(names[#names]=='SBO_Aria_changed_to_lancer_aria_VO','its wave')
    tt=tt+10; c.tick()
    assert(c.view().text==W.classes.trainer.talk.changed_ok[1][2][2],"then EVE's Understood")
    for id,l in pairs(W.classes.trainer.talk.changed_to) do assert(l[1]=='aria' and #l[2]>0,id) end
end
-- Online and a character who is not EVE (Schizo, 17 December)
-- The lines shown until the list or the close: {who, text}.
local function heard()
    local out={}
    while true do
        local v=f.talk.view()
        if not v or v.rows then return out end
        out[#out+1]={v.who,v.text}
        f.talk.nav('select')
    end
end
local FO=T.first_online[1]
-- the first talk in Online: three Aria lines for another character, EVE's second for EVE; coop keeps first
fake(nil,nil); f.online,f.eve=true,false; f.talk.start()
local h=heard()
assert(#h==3 and h[1][2]==FO[1][2] and h[2][2]==FO[3][2] and h[3][2]==FO[4][2],'Online, not EVE: 3 Aria lines')
for _,l in ipairs(h) do assert(l[1]=='aria') end
fake(nil,nil); f.online=true; f.talk.start()
h=heard()
assert(#h==4 and h[2][1]=='eve' and h[2][2]==FO[2][2] and h[1][2]==FO[1][2],'Online, EVE: 4 lines, EVE second')
fake(nil,nil); f.talk.start(); assert(line()==T.first[1][1][2],'coop: first')
assert(T.first[1][1][2]:find('^Airborne squad, Seventh'),'the coop first set keeps its line')
-- Online, not EVE: the solo sets, no EVE line anywhere
local function no_eve(list,what) for _,l in ipairs(list) do assert(l[1]=='aria',what..': '..l[2]) end end
fake('none',nil); f.online,f.eve=true,false; f.talk.start(); h=heard(); no_eve(h,'none')
assert(h[1][2]==T.none_solo[1][1][2],'no class: none_solo')
f.talk.nav('back'); h=heard(); no_eve(h,'end_none'); assert(h[1][2]==T.end_none_solo[1][1][2])
fake('lancer','lancer'); f.online,f.eve=true,false; f.talk.start(); h=heard(); no_eve(h,'common')
assert(h[1][2]==T.common_solo[1][1][2],'common_solo')
f.price=500; f.talk.nav('point',3); f.talk.nav('select'); h=heard(); no_eve(h,'respec_ask')
assert(h[1][2]==T.respec_ask_solo[1][1][2])
f.talk.nav('select'); h=heard(); no_eve(h,'respec_done and end')
assert(f.respecs==1 and h[#h][2]==T.end_solo[1][1][2],'the end set: end_solo')
-- coop, not EVE: the coop sets without EVE's lines, never a solo set (the new sets are Online only)
fake('none',nil); f.eve=false; f.talk.start(); h=heard(); no_eve(h,'coop none')
assert(h[1][2]==T.none[1][1][2] and h[2][2]==T.none[1][3][2],'coop, not EVE: none without EVE')
f.talk.nav('back'); h=heard(); no_eve(h,'coop end_none'); assert(#h==1 and h[1][2]==T.end_none[1][2][2])
fake('lancer','lancer'); f.eve=false; f.talk.start(); h=heard(); no_eve(h,'coop common')
assert(h[1][2]==T.common[1][1][2],'coop, not EVE: common without EVE')
f.talk.nav('back'); h=heard(); assert(h[1][2]==T['end'][1][2][2],'coop, not EVE: end without EVE')
fake('lancer','tachyon'); f.online,f.eve=true,false; f.talk.start(); h=heard(); no_eve(h,'changed')
assert(h[1][2]==T.changed_solo[1][1][2])
-- not EVE, a class picked: the class's line alone, no Understood.
f.talk.nav('select'); f.class='lancer'; f.talk.back(); h=heard(); no_eve(h,'changed_ok')
assert(h[1][2]==T.changed_to.lancer[2] and h[2][2]==T.end_solo[1][1][2],'changed_to, then end_solo')
-- the first pick in Online: the class's line, then handoff in place of the end set, handoff() once, then closed
fake('none',nil); f.online,f.eve=true,false; f.talk.start(); heard(); f.talk.nav('select')
f.class='lancer'; f.talk.back(); h=heard()
assert(#h==2 and h[1][2]==T.changed_to.lancer[2] and h[2][2]==T.handoff[1][1][2],'first pick: handoff')
assert(f.handoffs==1 and not f.talk.is_open(),'handoff() once, then closed')
fake('none',nil); f.online=true; f.talk.start(); heard(); f.talk.nav('select'); f.class='lancer'; f.talk.back()
h=heard()
assert(#h==3 and h[2][2]==T.changed_ok[1][2][2] and h[3][2]==T.handoff[1][1][2] and f.handoffs==1,'EVE: Understood.')
-- a later change in Online: the end set, no handoff
fake('lancer','lancer'); f.online=true; f.talk.start(); heard(); f.talk.nav('select')
f.class='tachyon'; f.talk.back(); h=heard()
assert(h[1][2]==T.changed_to.tachyon[2] and h[#h][2]==T['end'][1][2][2] and f.handoffs==0,'a later change: the end set')
-- the first pick on coop: the end set, no handoff
fake('none',nil); f.talk.start(); heard(); f.talk.nav('select'); f.class='lancer'; f.talk.back(); h=heard()
assert(h[#h][2]==T['end'][1][2][2] and f.handoffs==0,'coop: no handoff')
-- her gestures: each line's wave and seconds as it shows, nil at the list and when the talk stops
local moves={}
local g=Talk.new({words=function() return W end,state=function() return 'lancer' end,price=function() end,
    page=function() return true end,store={load=function() return 'lancer' end,save=function() end},
    now=function() return 0 end,rand=function() return 1 end,gesture=function(wave,secs)
        moves[#moves+1]=wave or 'none'
        assert(not wave or secs>=Talk.MIN)
    end})
g.start() for _=1,3 do g.nav('select') end g.stop()
assert(table.concat(moves,' ')=='SBO_Aria_common_01_01_aria_VO SBO_Aria_common_01_02_eve_VO '
    ..'SBO_Aria_common_01_03_aria_VO none none',table.concat(moves,' '))
print('talk_test: ok')
