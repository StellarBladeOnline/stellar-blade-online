-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/missions/model.lua and art.lua: the screen opens on her open run, else on the first open mission; the
-- 15 rows, wrapping; locked rows without their boss, finales hidden until open and named once done; right and Select
-- go to the buttons; Start asks with the mission and the tier and closes the screen; a locked one names the mission to
-- finish first; the tier stepped within the squad's; Resume, Give up (asked twice) and Join; the mouse; no record. In
-- every language: the words are there, each finale's name tells no ending before it was done. art.lua: a picture for
-- every mission, a boss only where its name tells one, 17 paths for the keep.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Pick=require('story.adam.missions.pick')
local Model=require('story.adam.ui.missions.model')
local Art=require('story.adam.ui.missions.art')
local T=require('ui.text')
local W=T.en
local P,S=W.adam.page,W.adam.screen

local place,boss=Model.split('Eidos 7: Abaddon'); assert(place=='Eidos 7' and boss=='Abaddon')
place,boss=Model.split('Eidos 7 : Gigas'); assert(place=='Eidos 7' and boss=='Gigas','French')
place,boss=Model.split('Eidos 7\u{00A0}: Gigas'); assert(place=='Eidos 7' and boss=='Gigas','French, no-break')
place,boss=Model.split('Altess Levoire'); assert(place=='Altess Levoire' and boss==nil)

local words,tops,done,class,run,invite=W,{2},{},'tachyon',nil,nil
local calls,answer={},{true,'asked'}
local function call(name) return function(...) calls[#calls+1]={name,...} return answer[1],answer[2] end end
-- story.escalation's rule: a mission opens once the one before it was done at any tier, a finale after mission 12.
local function any(i) for t=1,6 do if (done[t] or {})[i] then return true end end return false end
local model=Model.new({words=function() return words end,members=function() return tops end,
    open=function(i) return i==1 or any(i>=Pick.FINALE and Pick.FINALE-1 or i-1) end,
    done_at=function(i,t) return (done[t] or {})[i]==true end,
    name=function(i) if i==4 then return 'Game title' end end,
    me=function() return 'Tester' end,class=function() return class end,
    run=function() return run end,invite=function() return invite end,
    start=call('start'),resume=call('resume'),giveup=call('giveup'),join=call('join')})

-- no record
tops={nil,n=1}
model.open()
local v=model.view()
assert(v.none==P.none_why and not v.rows and not v.card)
model.move('down'); assert(select(2,model.select())==P.none_why and model.step(1)==nil and model.point('row',2)==nil)

-- the open: the squad's highest tier, the first mission open and not done
tops={4,2}; done={[1]={true,true},[2]={true}}
model.open(); v=model.view()
assert(v.tier==2 and v.row==2 and v.col=='list','tier 2, mission 2 (done at tier 1 only)')
assert(#v.rows==15 and v.rows[1].state=='done' and v.rows[2].state=='open' and v.rows[2].value==P.is_open)
assert(v.rows[2].name=='Eidos 7: Corrupter' and v.rows[2].boss and v.rows[3].state=='open')
assert(v.rows[4].state=='locked' and v.rows[4].name=='Game title' and v.rows[4].value=='')
assert(v.rows[5].name=='Matrix 11' and not v.rows[5].boss,'a locked mission tells its place only')
for i=13,15 do assert(v.rows[i].name==S.hidden and not v.rows[i].boss) end
assert(v.count==S.count:format(W.difficulty[2],1,13))
assert(v.tiers[1].state=='open' and v.tiers[2].state=='on' and v.tiers[3].state=='locked')
local c=v.card
assert(c.i==2 and c.boss=='Corrupter' and c.portrait==2 and c.picture==2 and c.text==S.about[2] and c.note==S.first)
assert(c.kicker==S.memory:format(2) and c.tier==W.difficulty[2] and c.reward==S.xp)
assert(v.squad[1].name=='Tester' and v.squad[1].line==W.classes.names.tachyon and v.squad[2].name==S.place and #v.squad==4)
assert(#v.acts==1 and v.acts[1].id=='start' and not v.acts[1].focus and not v.acts[1].off)

-- up and down wrap; a locked mission
model.move('up'); assert(model.view().row==1); model.move('up'); assert(model.view().row==15)
c=model.view().card
assert(c.name==S.hidden and c.picture==nil and c.portrait==nil and c.text==P.locked_why:format(12),'a locked finale shows nothing')
local ok,why,close=model.select(); assert(ok==false and why==P.locked_why:format(12) and not close)
model.move('down'); model.move('down'); model.move('down'); model.move('down')
c=model.view().card
assert(c.i==4 and c.state=='locked' and c.picture==4 and c.text==P.locked_why:format(3))
model.move('right'); assert(model.view().acts[1].off and model.view().acts[1].focus)
ok,why=model.select(); assert(ok==false and why==P.locked_why:format(3) and #calls==0,'Start of a locked mission')

-- Select goes to the buttons, Select there starts
model.move('left'); model.move('up')
ok,why,close=model.select(); assert(ok and why==nil and not close and model.view().col=='act')
ok,why,close=model.select()
assert(ok and why=='asked' and close and calls[1][1]=='start' and calls[1][2]==3 and calls[1][3]==2)
answer={false,'no'}; ok,why,close=model.select(); assert(ok==false and why=='no' and not close); answer={true,'asked'}

-- the tier
ok,why=model.step(1); assert(ok==false and why==P.tier_high:format(W.difficulty[2]))
assert(model.step(-1)); v=model.view(); assert(v.tier==1 and v.rows[2].state=='done' and v.card.note==S.first)
ok,why=model.step(-1); assert(ok==false and why==P.tier_low)
model.point('row',1); assert(model.view().card.state=='done' and model.view().card.note==S.paid)
assert(model.point('tier',2) and model.view().tier==2); assert(model.point('tier',5)==false and model.view().tier==2)
tops={1}; assert(model.view().tier==1,'a member with less open joined'); tops={2}

-- a finale: open, then done
for i=1,12 do done[1][i]=true end
v=model.view(); assert(v.rows[13].name==S.ending:format(1) and v.rows[15].name==S.ending:format(3),'open, never done')
assert(v.tier==1 and v.count==S.count:format(W.difficulty[1],12,13))
model.point('row',14); c=model.view().card
assert(c.name==S.ending:format(2) and c.picture==14 and c.boss==nil and c.text==S.about[13])
done[1][14]=true; done[1][15]=true; v=model.view()
assert(v.rows[14].name==W.escalation.names[14] and v.rows[13].name==S.ending:format(1))
assert(v.count==S.count:format(W.difficulty[1],13,13),'two finales count once')
assert(v.card.boss==nil and not v.rows[14].boss)
assert(v.rows[5].name=='Matrix 11: Stalker' and v.rows[5].boss)

-- her open run, the host's invite
run={run='a',mission=1,tier=2}; model.open(); v=model.view()
assert(v.row==1 and v.tier==2 and #v.acts==2 and v.acts[1].id=='resume' and v.acts[2].id=='giveup')
model.select(); model.move('down'); model.move('down'); assert(model.view().acts[2].focus,'the last button holds')
calls={}
ok,why,close=model.select(); assert(ok and why==S.sure and not close and #calls==0,'Give up asks first')
ok,why,close=model.select(); assert(ok and calls[1][1]=='giveup' and not close)
ok,why=model.select(); assert(why==S.sure); model.move('up'); model.move('down'); ok,why=model.select()
assert(why==S.sure and #calls==1,'a move takes the first Select back')
model.point('act',2); ok=model.select(); assert(#calls==2,'a click on it keeps the first Select')
invite={run='b',mission=1,tier=1}; v=model.view()
assert(#v.acts==3 and v.acts[1].id=='join')
model.point('act',1); ok,why,close=model.select(); assert(ok and close and calls[3][1]=='join')
model.point('act',2); model.select(); assert(calls[4][1]=='resume')
run,invite=nil,nil; v=model.view(); assert(#v.acts==1 and v.acts[1].focus,'the buttons left: the focus on Start')
class=nil; assert(model.view().squad[1].line==P.no_class)

-- every language
for lang,w in pairs(T) do
    if type(w)=='table' and w.adam then
        words=w
        local s=w.adam.screen
        assert(s and #s.about==Pick.FINALE,lang..': about')
        done={[1]={}}; for i=1,12 do done[1][i]=true end
        tops={1}; model.open(); v=model.view()
        for i=1,15 do assert(#v.rows[i].name>0,lang) end
        for i=13,15 do assert(v.rows[i].name==s.ending:format(i-12) and v.rows[i].name~=w.escalation.names[i],lang) end
        for _,i in ipairs({1,2,3,5,6,7,10,11}) do assert(v.rows[i].boss,lang..': no boss in the name of mission '..i) end
        for _,i in ipairs({8,9,12}) do assert(not v.rows[i].boss,lang..': '..i) end
        assert(v.count:find('12',1,true) and v.count:find('13',1,true) and s.memory:format(3):find('03',1,true),lang)
    end
end

-- art.lua
assert(#Art.MISSIONS==Pick.COUNT)
local seen=0
for i=1,Pick.COUNT do
    local p=Art.picture(i)
    assert(p.path:match('^/Game/Art/UI/Texture/.+/([^/.]+)%.([^/.]+)$'))
    assert((Art.portrait(i)~=nil)==(Art.icon(i)~=nil))
    local _,named=Model.split(W.escalation.names[i])
    assert((Art.icon(i)~=nil)==(named~=nil and i<Pick.FINALE),'mission '..i)
    if Art.icon(i) then seen=seen+1 end
end
assert(seen==8 and #Art.paths()==9+8,#Art.paths())
local Keep=require('core.keep')
for _,p in ipairs(Art.paths()) do assert(Keep.path_ok(p),p) end
assert(#Art.EMBLEMS==7)
print('adam missions model_test ok')
