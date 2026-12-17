-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/chain.lua over a fake save file, fake systems and a fake wallet: one quest at a time, a screen counted
-- when it closes, systems that are not here passed over, the seeds paid once over a crash, skip, replay, a bad file.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Chain,Quests=require('online.tour.chain'),require('online.tour.quests')
local function fake(files)
    local f={files=files or {},missing={},open={},said={},pays={},now=0,wallet=50,key='a'}
    function f.new()
        f.chain=Chain.new({save=function() return f.key end,read=function(k) return f.files[k] end,
            write=function(k,text) if f.full then return false end f.files[k]=text; return true end,
            has=function(id) return not f.missing[id] end,sees=function(id) return f.open[id] end,
            pay=function(n)
                if f.why then return nil,f.why end
                if f.paid then return f.wallet,'already paid' end
                f.paid=true; f.wallet=f.wallet+n; f.pays[#f.pays+1]=n
                return f.wallet
            end,
            say=function(...) f.said[#f.said+1]=table.concat({...},' ') end,clock=function() return f.now end,
            log=function() end})
        f.chain.tick()
    end
    function f.pass() f.now=f.now+0.25; f.chain.tick() end
    -- The quest's screen opened and closed, or its signal once.
    function f.play(id) f.open[id]=true; f.pass(); f.open[id]=nil; f.pass() end
    f.new()
    return f
end
local function at(f) return f.chain.view().at end

-- new: nothing counts before Lily starts
local f=fake()
assert(f.chain.view().state=='new' and at(f)==nil and f.files.a==nil)
f.play('character')
assert(f.chain.view().state=='new' and #f.said==0)
assert(f.chain.start() and at(f)=='character' and f.said[1]=='quest character')
assert(f.files.a=='v2 state=on at=character done=none social=none owed=0\n',f.files.a)
-- another system's screen does not count; the quest's own counts when it closes
f.play('closet'); assert(at(f)=='character')
f.open.character=true; f.pass(); f.pass(); assert(at(f)=='character','the screen is still open')
f.open.character=nil; f.pass(); assert(at(f)=='closet' and f.said[2]=='quest closet')
-- a Lua reload and another save
f.new(); assert(at(f)=='closet')
f.key='b'; f.pass(); assert(f.chain.view().state=='new')
f.key=nil; f.pass(); assert(f.chain.view()==nil and f.chain.start()==false and f.chain.skip()==false)
f.key='a'; f.pass(); assert(at(f)=='closet')
-- no session to chat in: passed over, and not done
f.missing.chat=true
f.play('closet'); f.play('wheel'); assert(at(f)=='gun')
f.missing.chat=nil
for _,q in ipairs(f.chain.view().quests) do if q.id=='chat' then assert(not q.done) end end
-- no screen: done at once
f.open.gun=true; f.pass(); assert(at(f)=='clerk'); f.open.gun=nil
-- the seeds: owed through a refusal and a reload, paid once
f.why='the wallet is busy'
f.play('clerk'); assert(at(f)=='seeds' and f.files.a:find('owed=15',1,true) and #f.pays==0)
f.new(); f.now=f.now+6; f.pass(); assert(#f.pays==0)
f.why=nil; f.now=f.now+6; f.pass()
assert(#f.pays==1 and f.pays[1]==15 and f.said[#f.said]=='paid 15 65' and f.files.a:find('owed=0',1,true))
f.now=f.now+6; f.pass(); assert(#f.pays==1)
-- a crash after the ledger took it and before our file did: nothing paid or said again
f.files.a=f.files.a:gsub('owed=0','owed=15'); f.new(); local n=#f.said
f.now=f.now+6; f.pass(); assert(#f.pays==1 and #f.said==n and f.files.a:find('owed=0',1,true))
-- the end, then a replay: it pays nothing and leaves the chain done
f.play('seeds'); assert(at(f)=='story')
f.open.story=true; f.pass(); f.open.story=nil
assert(f.chain.view().state=='done' and at(f)==nil and f.said[#f.said]=='finished',f.said[#f.said])
assert(f.chain.replay('clerk') and at(f)=='clerk' and f.chain.view().again)
f.play('clerk'); f.now=f.now+6; f.pass()
assert(at(f)==nil and #f.pays==1 and f.said[#f.said]=='again' and f.chain.view().state=='done')
assert(f.chain.replay('nope')==false)

-- skip, then every quest still replays and the chain goes on where it was
f=fake(); f.chain.start(); f.play('character')
assert(f.chain.replay('closet')==false,'the current quest is no replay')
assert(f.chain.skip() and f.chain.view().state=='skipped' and at(f)==nil)
f.new(); assert(f.chain.view().state=='skipped')
assert(f.chain.replay('gun') and f.chain.start() and at(f)=='closet' and not f.chain.view().again)
-- its system goes away while it is the quest: the next one
f.missing.closet=true; f.pass(); assert(at(f)=='wheel')
-- nothing is here at all: done, no loop
f=fake(); for _,q in ipairs(Quests) do f.missing[q.id]=true end
f.chain.start(); assert(f.chain.view().state=='done')
-- a file that does not parse, or names no quest of ours, starts again; unknown done ids are dropped
for _,bad in ipairs({'','v3 state=on at=gun done=none social=none owed=0\n',
    'v2 state=on at=nope done=none social=none owed=0\n','v2 state=what at=none done=none social=none owed=0\n',
    'v1 state=what at=none done=none owed=0\n'}) do
    assert(Chain.parse(bad).state=='new',bad)
end
local s=Chain.parse('v2 state=on at=gun done=closet,nope social=mute,local owed=15\n')
assert(s.done.closet and not s.done.nope and s.owed==15 and s.social.mute and s.social['local'])
assert(Chain.text(s)=='v2 state=on at=gun done=closet social=local,mute owed=15\n',Chain.text(s))
-- a v1 line is an old tester's (Q4): skipped, the social quest skipped, the marks kept
s=Chain.parse('v1 state=on at=wheel done=character owed=0')
assert(s.state=='skipped' and s.at==nil and s.social_skipped and s.done.character,s.state)
assert(Chain.text(s)=='v2 state=skipped at=none done=character social=skipped owed=0\n',Chain.text(s))
f=fake({a='v1 state=done at=none done=character owed=0\n'}); assert(f.chain.view().state=='skipped')
assert(f.chain.start() and f.files.a:find('social=skipped',1,true),f.files.a)
-- the seeds come before Lily names the next quest
f=fake({a='v2 state=on at=clerk done=none social=none owed=0\n'})
f.play('clerk')
assert(#f.said==2 and f.said[1]=='paid 15 65' and f.said[2]=='quest seeds',table.concat(f.said,' / '))
-- exactly one quest pays
local pays=0
for _,q in ipairs(Quests) do if q.pays then pays=pays+1 end end
assert(pays==1,'the ledger key pays once: one quest only')
-- a file that cannot be written: the chain goes on in memory
f=fake(); f.full=true; f.chain.start(); f.play('character'); assert(at(f)=='closet')
assert(f.chain.status():find('at=closet',1,true))
print('tour_chain_test ok')
