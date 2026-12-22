-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/chain.lua over a fake save file and fake systems: one quest at a time, a screen counted when it closes,
-- systems that are not here passed over, the optional stops after the first mission, skip, skip a step, replay, the
-- Online list of Q18 with no pay, a v1 line read as an old tester's, a bad file.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Chain,Quests=require('online.tour.chain'),require('online.tour.quests')
local function fake(files)
    local f={files=files or {},missing={},open={},said={},key='a',first=true}
    function f.new()
        f.chain=Chain.new({save=function() return f.key end,read=function(k) return f.files[k] end,
            write=function(k,text) if f.full then return false end f.files[k]=text; return true end,
            has=function(id) return not f.missing[id] end,sees=function(id) return f.open[id] end,
            first_mission=function() return f.first end,
            say=function(...) f.said[#f.said+1]=table.concat({...},' ') end,log=function() end})
        f.chain.tick()
    end
    function f.pass() f.chain.tick() end
    -- The quest's screen opened and closed, or its signal once.
    function f.play(id) f.open[id]=true; f.pass(); f.open[id]=nil; f.pass() end
    f.new()
    return f
end
local function at(f) return f.chain.view().at end

-- the Online list (Q18): tour, social, adam, then the optional stops; nothing pays, nothing walks to the story
local ids={}
for _,q in ipairs(Quests) do
    ids[#ids+1]=q.id
    assert(q.pays==nil,q.id..' pays')
    assert(({character=1,story=1,chat=1,seeds=1})[q.id]==nil,q.id..' is not in the Online list')
    assert((q.opt==true)==(({closet=1,wheel=1,gun=1,clerk=1})[q.id]~=nil),q.id)
end
assert(table.concat(ids,',')=='tour,social,adam,closet,wheel,gun,clerk',table.concat(ids,','))

-- new: nothing counts before Lily starts
local f=fake()
assert(f.chain.view().state=='new' and at(f)==nil and f.files.a==nil)
f.play('tour')
assert(f.chain.view().state=='new' and #f.said==0)
assert(f.chain.start() and at(f)=='tour' and f.said[1]=='quest tour')
assert(f.files.a=='v2 state=on at=tour done=none social=none\n',f.files.a)
-- another system's signal does not count; the quest's own does
f.play('adam'); assert(at(f)=='tour')
f.open.tour=true; f.pass(); assert(at(f)=='social'); f.open.tour=nil
-- a Lua reload and another save
f.new(); assert(at(f)=='social')
f.key='b'; f.pass(); assert(f.chain.view().state=='new')
f.key=nil; f.pass(); assert(f.chain.view()==nil and f.chain.start()==false and f.chain.skip()==false)
f.key='a'; f.pass(); assert(at(f)=='social')
-- no social steps yet: passed over, and not done
f.missing.social=true; f.pass(); assert(at(f)=='adam')
f.missing.social=nil
for _,q in ipairs(f.chain.view().quests) do if q.id=='social' then assert(not q.done) end end
-- a screen counts when it closes
f.play('adam'); assert(at(f)=='closet')
f.open.closet=true; f.pass(); f.pass(); assert(at(f)=='closet','the screen is still open')
f.open.closet=nil; f.pass(); assert(at(f)=='wheel' and f.said[#f.said]=='quest wheel')
-- skip a step: not done, the next one
assert(f.chain.skip_step() and at(f)=='gun')
for _,q in ipairs(f.chain.view().quests) do if q.id=='wheel' then assert(not q.done) end end
f.open.gun=true; f.pass(); f.open.gun=nil; assert(at(f)=='clerk')
f.play('clerk')
assert(f.chain.view().state=='done' and at(f)==nil and f.said[#f.said]=='finished',f.said[#f.said])
assert(f.chain.skip_step()==false,'nothing to skip once done')
-- a replay leaves the chain done
assert(f.chain.replay('clerk') and at(f)=='clerk' and f.chain.view().again and f.chain.skip_step()==false)
f.play('clerk'); assert(at(f)==nil and f.said[#f.said]=='again' and f.chain.view().state=='done')
assert(f.chain.replay('nope')==false)

-- the optional stops wait for the first story mission: not given, not listed, not replayed
f=fake(); f.first=false; f.missing.tour=true; f.missing.social=true
f.chain.start(); assert(at(f)=='adam')
local n=#f.said
f.play('adam'); assert(f.chain.view().state=='wait' and at(f)==nil,tostring(at(f)))
assert(#f.said==n,'no finished line while the optional stops wait: '..tostring(f.said[#f.said]))
assert(#f.chain.view().quests==1 and f.chain.replay('gun')==false)
f.new(); assert(f.chain.view().state=='wait','the wait is in the file')
-- the mission done: the next pass gives the first optional stop, with no Start
f.first=true; f.pass(); assert(#f.chain.view().quests==5 and at(f)=='closet' and f.chain.view().state=='on',tostring(at(f)))
assert(f.said[#f.said-1]=='reminder opened' and f.said[#f.said]=='quest closet','Lily says the stops opened first')
-- an optional quest given before the record went away again: it waits again
f.first=false; f.pass(); assert(f.chain.view().state=='wait' and at(f)==nil)
-- every optional stop done: finished
f.first=true; f.pass(); assert(at(f)=='closet')
for _,id in ipairs({'closet','wheel','gun','clerk'}) do f.play(id) end
assert(f.chain.view().state=='done' and f.said[#f.said]=='finished',f.said[#f.said])

-- skip, then every quest still replays and the chain goes on where it was
f=fake(); f.chain.start(); f.open.tour=true; f.pass(); f.open.tour=nil
assert(f.chain.replay('social')==false,'the current quest is no replay')
assert(f.chain.skip() and f.chain.view().state=='skipped' and at(f)==nil)
f.new(); assert(f.chain.view().state=='skipped')
assert(f.chain.replay('gun') and f.chain.start() and at(f)=='social' and not f.chain.view().again)
-- its system goes away while it is the quest: the next one
f.missing.social=true; f.pass(); assert(at(f)=='adam')
-- nothing is here at all: done, no loop
f=fake(); for _,q in ipairs(Quests) do f.missing[q.id]=true end
f.chain.start(); assert(f.chain.view().state=='done')
-- a file that does not parse, or names no quest of ours, starts again; unknown done ids are dropped
for _,bad in ipairs({'','v3 state=on at=gun done=none social=none\n','v2 state=on at=nope done=none social=none\n',
    'v2 state=what at=none done=none social=none\n','v1 state=what at=none done=none owed=0\n'}) do
    assert(Chain.parse(bad).state=='new',bad)
end
local s=Chain.parse('v2 state=on at=gun done=closet,nope social=mute,local\n')
assert(s.done.closet and not s.done.nope and s.social.mute and s.social['local'])
assert(Chain.text(s)=='v2 state=on at=gun done=closet social=local,mute\n',Chain.text(s))
-- a v1 line is an old tester's (Q4): skipped, the social quest skipped, the marks of today's quests kept
s=Chain.parse('v1 state=on at=wheel done=character,closet owed=15')
assert(s.state=='skipped' and s.at==nil and s.social_skipped and s.done.closet and not s.done.character,s.state)
assert(Chain.text(s)=='v2 state=skipped at=none done=closet social=skipped\n',Chain.text(s))
f=fake({a='v1 state=done at=none done=character owed=0\n'}); assert(f.chain.view().state=='skipped')
assert(f.chain.start() and f.files.a:find('social=skipped',1,true),f.files.a)
-- a file that cannot be written: the chain goes on in memory
f=fake(); f.full=true; f.chain.start(); f.open.tour=true; f.pass(); assert(at(f)=='social')
assert(f.chain.status():find('at=social',1,true))
print('tour_chain_test ok')
