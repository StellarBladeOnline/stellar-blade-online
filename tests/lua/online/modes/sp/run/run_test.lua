-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/run/run.lua: sbo sp start <tier> and sbo sp back over a fake native part, a fake economy and a
-- fake clock. Refusals ask and write nothing. SP's request is written right before sprun start, after the way out of
-- SBO Xion. It goes after a refusal, a result or the game leaving the run. The economy ticks only with no trip on. A
-- Lua load mid-run takes the trip up from the sprun line and the request on disk.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={} -- core/enemy.lua's parse needs no game; its file requires UE4SS's helpers.
local Run=require('online.modes.sp.run.run')
local T=require('ui.text').en

local SLOT='mod=x steamid=7656\nslot=coop index=2\n'
local XION={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
-- sbo-status.txt with an sprun line: the fields of t over a line asked nothing yet.
local function st(t)
    local kv={verb='start',asks=0,why='none',tier='-',saved='0',start='-',arrived='0',back='-',returned='0',left='0'}
    for k,v in pairs(t) do kv[k]=v end
    return SLOT..string.format('sprun=%s asks=%d why=%s tier=%s saved=%s start=%s arrived=%s back=%s returned=%s '
        ..'left=%s ended=none newest=2 slot=2 held=0\n',kv.verb,kv.asks,kv.why,kv.tier,kv.saved,kv.start,kv.arrived,
        kv.back,kv.returned,kv.left)
end
-- The fake runtime and economy. f.events: what was asked of the native part and what the request file went through,
-- in order. f.request: the request on disk. f.result: sbo-result.txt's run and ended. f.stuck: removals that fail.
local function fake()
    local f={status=SLOT..'sprun=off\n',events={},party={},logs={},told={},now=0,ticks=0,n=0,slot=true,mode='none',
        off=false}
    f.tiers={{tier=1,open=true,stage='Stage_a',name='One'},{tier=2,open=true,stage='Stage_b',name='Two'},
        {tier=3,open=false,stage='Stage_c',name='Three'}}
    local function event(e) f.events[#f.events+1]=e end
    f.economy={
        tiers=function()
            if f.notiers then return nil,f.notiers end
            return f.tiers
        end,
        check=function()
            if f.refuse then return false,f.refuse end
            return true
        end,
        run_id=function()
            if f.noid then return nil,f.noid end
            f.n=f.n+1
            return 'run'..f.n
        end,
        request=function(tier,role,kind,run,party,open)
            if f.refuse then return false,f.refuse end
            f.request={run=run,tier=tier,role=role,kind=kind,party=party,open=open}
            event('request '..tier..' '..role..(kind and ' '..kind or ''))
            return true,run
        end,
        unrequest=function()
            if f.stuck and f.stuck>0 then
                f.stuck=f.stuck-1
                return false,'sbo-sp-request.txt not removed: denied'
            end
            if f.request then event('unrequest') end
            f.request=nil
            return true
        end,
        requested=function() return f.request end,
        ended=function(run) return f.result and f.result.run==run and f.result.ended or nil end,
        -- f.shelf: the shop's offers economy.shelf gives (f.shelved counts the calls). f.won: won's summary for the
        -- run in f.result (nil: no win screen); f.won_before, f.won_tiers: the shelf and the tiers won was given.
        -- f.opened: the tiers economy.opened names (f.opened_from: the tiers it was given).
        shelf=function() f.shelved=(f.shelved or 0)+1 if f.shelf_raise then error('shelf broke') end return f.shelf end,
        won=function(run,before,tiers)
            f.won_before,f.won_tiers=before,tiers
            if f.won_raise then error('won broke') end
            if f.won and f.result and f.result.run==run then return f.won end
        end,
        opened=function(tiers)
            f.opened_from=tiers
            return f.opened or {}
        end,
        tick=function() f.ticks=f.ticks+1 end,
        -- Online's (economy/online.lua): the server's run id; f.asked is the answer's callback, f.askbusy the client
        -- busy (asked again). A Coop trip never calls either.
        ask=function(tier,role,party,guest,done)
            assert(f.online,'a Coop start asked the SBO server')
            if f.askbusy then return false,'a call to the SBO server runs',true end
            event('server '..tier..' '..role..' '..tostring(party)..' '..tostring(guest))
            f.asked=done
            return true
        end,
        abandon=function(run,role) event('abandon '..run..' '..role) end,
    }
    -- A Run on f, also after a Lua reload (f.make() again: only what is on disk and in the status line stays).
    f.make=function() return Run.new({status=function() return f.status end,
        ask=function(line)
            if f.noask then return false,'no link' end
            if line:find('^sprun party ') then f.party[#f.party+1]=line return true end -- f.party, out of f.events
            event('ask '..line)
            return true
        end,
        slot=function(what)
            if f.slot then return true end
            return false,what..' runs only on a coop save'
        end,
        mode=function() return f.mode end,off=function() return f.off end,me=function() return f.me end,
        tables=function() return f.notables end,members=function() return f.members end,
        host_left=function() return f.host_left end,
        economy=f.economy,log=function(m) f.logs[#f.logs+1]=m end,clock=function() return f.now end,
        online=function() return f.online end,
        home=function()
            event('home')
            if f.nohome then return false,f.nohome end
            return true,'asked'
        end,
        tell=function(b) f.told=f.told or {} f.told[#f.told+1]=b(T) end}) end
    f.run=f.make()
    return f
end
local function events(f,...)
    local want={...}
    assert(#f.events==#want,table.concat(f.events,', '))
    for i,e in ipairs(want) do assert(f.events[i]==e,table.concat(f.events,', ')) end
end
local function phase(f) return f.run.state().phase end
local f,ok,why

-- refusals: nothing asked of the native part, nothing written
f=fake()
f.run.tick()
local function refused(pattern,...)
    ok,why=f.run.start(...)
    assert(ok==false and type(why)=='string' and why:find(pattern,1,true),tostring(why))
    events(f)
    assert(phase(f)=='idle')
end
for _,bad in ipairs({0,7,1.5,'x'}) do refused('whole number from 1 to 6',bad) end
refused('whole number from 1 to 6',nil)
f.off=true refused('SBO is off',1) f.off=false
-- SP's data not ready (its rows not all in, its condition pak's files missing): the start names what is missing.
f.notables={'the rows (sp3=off) missing','zSBO_SPConditions_P.utoc missing'}
refused('data is not ready (the rows (sp3=off) missing, zSBO_SPConditions_P.utoc missing)',1)
refused('no run or raid starts without both',1,nil,'raid')
assert(f.logs[#f.logs]:find('data is not ready',1,true),'the refusal is logged')
f.notables=nil
f.slot=false refused('runs only on a coop save',1) f.slot=true
f.mode=nil refused('Steam link is not ready',1)
f.mode='host' refused('solo only',1)
f.mode='none' refused('host of a Coop session',1,'host')
refused('guest of a Coop session',1,'guest')
refused('the role is solo, host or guest',1,'boss')
f.notiers='this Survival Protocol has no SBO mode: update it' refused('no SBO mode',1) f.notiers=nil
refused('no tier 4',4)
refused('tier 3 (Three) is locked',3)
f.status=SLOT refused('no sprun line',1)
f.status=SLOT..'sprun=fault asks=3 where=run_game x\n' refused('stopped by a fault',1)
f.status=SLOT..'sprun=off\n'
f.refuse='an SBO lobby session is still open: quit to the title to restore the coop save'
refused('SBO lobby session',1)
f.me=XION refused('SBO lobby session',1) f.me=nil -- before EVE leaves SBO Xion
f.refuse=nil
f.status=st({asks=4,start='1'}) refused('under way',1) -- the native part has a run this Lua load lost
f.status=st({asks=4,verb='back',start='1',back='1'}) refused('under way',1)
f.status=SLOT..'sprun=off\n'
-- a guest skips the lock: SP decides at its start
f.mode='guest'
ok,why=f.run.start(3,'guest')
assert(ok,why)
events(f,'request 3 guest','ask sprun start 3 Stage_c')

-- a start from the coop world: the request, then sprun start; the economy waits while the trip is on
f=fake()
f.run.tick()
assert(f.ticks==1)
ok,why=f.run.start(2)
assert(ok and why:find('tier 2',1,true),why)
events(f,'request 2 solo','ask sprun start 2 Stage_b')
assert(phase(f)=='start' and f.run.state().run=='run1' and f.run.state().tier==2)
ok,why=f.run.start(1)
assert(not ok and why:find('under way',1,true),why)
ok,why=f.run.back()
assert(not ok and why:find('wait',1,true),why)
f.now=30 f.run.tick() -- SB's save is still written: no answer yet
assert(phase(f)=='start' and f.ticks==1)
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
assert(phase(f)=='run' and f.ticks==1)
f.result={run='old',ended='clear'} f.run.tick() -- another run's result
f.now=40 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b')
f.status=st({asks=1,tier='2',saved='1',start='1',arrived='1'})
f.result={run='run1',ended='clear'}
f.run.tick() -- SP's result: the request goes, the way back 3 s later
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest')
f.now=42.9 f.run.tick()
assert(#f.events==3 and phase(f)=='run')
f.now=43 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
assert(phase(f)=='back' and f.ticks==1)
-- refused while the death screen or the result screen runs: asked again 2 s later, until it is taken
f.status=st({asks=2,verb='back',why='exiting',start='1',arrived='1'})
f.run.tick()
f.now=44.9 f.run.tick()
assert(#f.events==4)
f.now=45 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back','ask sprun back')
f.status=st({asks=3,verb='back',why='none',start='1',arrived='1',back='1'})
f.run.tick()
f.now=100 f.run.tick()
assert(phase(f)=='back' and f.ticks==1)
f.status=st({asks=3,verb='back',why='none',start='1',arrived='1',back='1',returned='1'})
f.run.tick() -- EVE is back on the coop save: the economy pays now
assert(phase(f)=='idle' and f.run.state().why==nil and f.ticks==2,f.ticks)
assert(#f.events==5)

-- the native part refuses the start: the request goes, its removal tried again until it is done
f=fake()
f.run.tick()
assert(f.run.start(1))
f.stuck=2
f.status=st({asks=1,why='newest'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('newest',1,true) and f.request~=nil)
f.run.tick() assert(f.request~=nil)
f.run.tick() assert(f.request==nil)
events(f,'request 1 solo','ask sprun start 1 Stage_a','unrequest')
-- no answer within Run.SAVE seconds: the request goes
f=fake()
f.run.tick()
assert(f.run.start(1))
f.now=Run.SAVE f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('no answer',1,true) and f.request==nil)
-- the ask itself fails: the request goes
f=fake()
f.run.tick()
f.noask=true
ok,why=f.run.start(1)
assert(not ok and why:find('no link',1,true) and phase(f)=='idle',why)
f.run.tick()
events(f,'request 1 solo','unrequest')

-- the game leaves the run on its own: the request goes, no way back is asked
f=fake()
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,start='1'})
f.run.tick()
f.status=st({asks=1,start='1',left='1'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('left the run',1,true))
events(f,'request 1 solo','ask sprun start 1 Stage_a','unrequest')
-- the native part faults mid-run
f=fake()
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,start='1'})
f.run.tick()
f.status=SLOT..'sprun=fault asks=1 where=run_game x\n'
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('fault',1,true))

-- sbo sp back during the run, before SP's result: asked at once, the request goes
f=fake()
f.run.tick()
ok,why=f.run.back()
assert(not ok and why:find('no Survival Protocol run',1,true),why)
assert(f.run.start(1))
f.status=st({asks=1,start='1',arrived='1'})
f.run.tick()
ok,why=f.run.back()
assert(ok,why)
f.run.tick()
events(f,'request 1 solo','ask sprun start 1 Stage_a','ask sprun back','unrequest')
ok,why=f.run.back()
assert(ok and why:find('on the way back',1,true),why)
assert(#f.events==4)
-- a refusal that will not pass: the trip ends, nothing asked again
f.status=st({asks=2,verb='back',why='stuck',start='1',back='0'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('quit to the title without saving',1,true))
f.now=10 f.run.tick()
assert(#f.events==4)
-- SB's reload never ends: given up after Run.RETURN seconds and not taken up again by the tick
f=fake()
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,start='1'})
f.run.tick()
assert(f.run.back())
f.status=st({asks=2,verb='back',start='1',back='1'})
f.run.tick()
f.now=Run.RETURN-1 f.run.tick()
assert(phase(f)=='back')
f.now=Run.RETURN f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('did not end',1,true))
f.run.tick()
assert(phase(f)=='idle')
assert(f.run.back()) -- sbo sp back takes it up again
assert(phase(f)=='back')
-- the reload ends on the title
f.status=st({asks=2,verb='back',start='1',back='1',left='1'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('load the coop save',1,true))

-- from SBO Xion: the way out first, then the request and sprun start once EVE is back on the coop save
f=fake()
f.me=XION
f.run.tick()
ok,why=f.run.start(1)
assert(ok and why:find('SBO Xion',1,true),why)
events(f,'ask sprun back')
assert(phase(f)=='xion' and f.request==nil)
f.status=st({asks=1,verb='back',back='1'})
f.run.tick()
f.now=20 f.run.tick()
events(f,'ask sprun back')
f.status=st({asks=1,verb='back',back='1',returned='1'})
f.me=nil
f.run.tick()
-- Back on the coop save: the start waits Run.SETTLE s for SB's arrival (a start on the arrival's frame crashed SB).
events(f,'ask sprun back')
f.now=20+Run.SETTLE-0.25 f.run.tick()
events(f,'ask sprun back')
f.now=20+Run.SETTLE f.run.tick()
events(f,'ask sprun back','request 1 solo','ask sprun start 1 Stage_a')
assert(phase(f)=='start')
-- the way out refused: nothing written
f=fake()
f.me=XION
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,verb='back',why='photo'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('photo',1,true))
events(f,'ask sprun back')
-- the way out ends on the title: nothing written
f=fake()
f.me=XION
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,verb='back',back='1'})
f.run.tick()
f.status=st({asks=1,verb='back',back='1',left='1'})
f.run.tick()
assert(phase(f)=='idle')
events(f,'ask sprun back')

-- a Lua load mid-run: the run taken up from the sprun line, its id from the request on disk, which stays
f=fake()
f.status=st({asks=5,tier='2',start='1',arrived='1'})
f.request={run='runX',tier=2,role='solo'}
f.run.tick()
assert(phase(f)=='run' and f.run.state().run=='runX' and f.run.state().tier==2 and f.request~=nil and f.ticks==0)
f.result={run='runX',ended='fail'}
f.run.tick()
f.now=3 f.run.tick()
events(f,'unrequest','ask sprun back')
-- a raid trip taken up keeps its kind: once it ends, left() is true for world.raids
f=fake()
f.status=st({asks=5,tier='2',start='1',arrived='1'})
f.request={run='runR',tier=2,role='solo',kind='raid'}
f.run.tick()
assert(phase(f)=='run' and not f.run.left())
f.status=st({asks=5,tier='2',start='1',arrived='1',left='1'})
f.run.tick()
assert(phase(f)=='idle' and f.run.left())
-- a run taken up with no request on disk (gone after SP's result or a lost start): back after 3 s
f=fake()
f.status=st({asks=5,start='1'})
f.run.tick()
assert(phase(f)=='run')
f.now=3 f.run.tick()
events(f,'ask sprun back')
-- a way back taken up: watched to its end; a request left on disk goes
f=fake()
f.status=st({asks=6,verb='back',start='1',back='1'})
f.request={run='runY',tier=1,role='solo'}
f.run.tick()
assert(phase(f)=='back' and f.request==nil)
f.status=st({asks=6,verb='back',start='1',back='1',returned='1'})
f.run.tick()
assert(phase(f)=='idle' and f.ticks==1)
-- no trip on: a request left by a crash goes at the first tick, so it never arms a later map load
f=fake()
f.request={run='runZ',tier=1,role='solo'}
f.run.tick()
assert(phase(f)=='idle' and f.request==nil and f.ticks==1)
events(f,'unrequest')
-- trips that ended: a finished way back, a game that left, a stuck reload, a start refused
for _,s in ipairs({st({asks=3,verb='back',start='1',back='1',returned='1'}),st({asks=3,start='1',left='1'}),
    st({asks=3,verb='back',why='stuck',start='1',back='0'}),st({asks=3,why='newest'})}) do
    f=fake()
    f.status=s
    f.run.tick()
    assert(phase(f)=='idle',s)
end

-- kind raid: start returns the run id, passed with kind to the request; the same id from SBO Xion, written later
f=fake()
f.run.tick()
local id
ok,why,id=f.run.start(2,'solo','raid')
assert(ok and id=='run1' and f.request.run=='run1' and f.request.kind=='raid',tostring(id))
events(f,'request 2 solo raid','ask sprun start 2 Stage_b')
f=fake()
f.me=XION
f.run.tick()
ok,why,id=f.run.start(1,'solo','raid')
assert(ok and id=='run1' and f.request==nil and f.run.state().run=='run1',tostring(id))
f.status=st({asks=1,verb='back',back='1',returned='1'})
f.me=nil
f.run.tick() -- the answer to sprun back
f.run.tick() -- back on the coop save: the start waits Run.SETTLE s
assert(f.request==nil)
f.now=Run.SETTLE f.run.tick()
events(f,'ask sprun back','request 1 solo raid','ask sprun start 1 Stage_a')
assert(f.request.run=='run1' and f.run.state().run=='run1')
-- a start with no kind returns its run id too; a bad kind or no run id refuses, nothing asked
f=fake()
f.run.tick()
ok,why,id=f.run.start(1)
assert(ok and id=='run1' and f.request.kind==nil)
f=fake()
f.run.tick()
refused('the kind is raid or none',1,'solo','boss')
f.noid='Beta Seeds are paid and spent on a coop save only'
refused('coop save only',1,'solo','raid')
-- leave (world.raids' way out of SBO Xion): sprun back, no request, no start; left() true only Run.SETTLE s after
-- returned=1. Outside SBO Xion nothing is asked and left() is true at once.
f=fake()
f.me=XION
f.run.tick()
ok,why=f.run.leave()
assert(ok and why:find('leaves SBO Xion',1,true) and phase(f)=='xion' and not f.run.left(),why)
ok,why=f.run.start(1)
assert(not ok and why:find('under way',1,true),why)
f.status=st({asks=1,verb='back',back='1',returned='1'})
f.me=nil
f.run.tick() f.run.tick()
assert(not f.run.left() and phase(f)=='xion')
f.now=Run.SETTLE f.run.tick()
assert(f.run.left() and phase(f)=='idle' and f.request==nil)
events(f,'ask sprun back')
f=fake()
f.run.tick()
ok,why=f.run.leave()
assert(ok and why:find('not in SBO Xion',1,true) and f.run.left() and phase(f)=='idle',why)
events(f)
-- leave refused: nothing asked, left() false
f=fake()
f.me=XION
f.off=true
ok,why=f.run.leave()
assert(not ok and why:find('SBO is off',1,true) and not f.run.left(),why)
f.off=false f.slot=false
ok,why=f.run.leave()
assert(not ok and why:find('coop save',1,true),why)
f.slot=true f.status=SLOT
ok,why=f.run.leave()
assert(not ok and why:find('no sprun line',1,true),why)
events(f)
-- a refused sprun back ends the leave with left() false and the why in state()
f=fake()
f.me=XION
f.run.tick()
assert(f.run.leave())
f.status=st({asks=1,verb='back',why='verb'})
f.run.tick()
assert(phase(f)=='idle' and not f.run.left() and f.run.state().why:find('refused',1,true),f.run.state().why)
local out,ow=f.run.left()
assert(out==false and ow:find('refused (verb)',1,true),tostring(ow))
-- no answer to the leave's ask: left() false and that why; a new leave clears it
f=fake()
f.me=XION
f.run.tick()
assert(f.run.leave())
f.now=Run.ANSWER f.run.tick()
out,ow=f.run.left()
assert(out==false and ow:find('no answer',1,true),tostring(ow))
f.now=0 assert(f.run.leave())
out,ow=f.run.left()
assert(out==false and ow==nil)
-- an arena trip after a leave that completed: left() false until that trip ends, then true (its end, whatever it is)
f=fake()
f.run.tick()
assert(f.run.leave() and f.run.left())
assert(f.run.start(1,'solo','raid'))
assert(not f.run.left() and phase(f)=='start')
f.status=st({asks=1,tier='1',saved='1',start='1'})
f.run.tick()
assert(phase(f)=='run' and not f.run.left())
f.status=st({asks=1,tier='1',saved='1',start='1',left='1'})
f.run.tick()
assert(phase(f)=='idle' and f.run.left())
-- a trip that is not a raid never sets left()
f=fake()
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,why='newest'})
f.run.tick()
assert(phase(f)=='idle' and not f.run.left())
-- run_sends_party_on_and_off: sprun party <FNV-1a 32 of the run id> once the phase is run (the native part's solo
-- area exemption between players of one run), sprun party off once it is idle again or after sbo off. A guest's party
-- is the host's run id from his offer. An ask that failed goes again at the next tick.
assert(Run.party_id('')==0x811c9dc5 and Run.party_id('a')==0xe40c292c and Run.party_id('foobar')==0xbf9cf968)
f=fake()
f.run.tick()
assert(#f.party==0 and f.run.party()==0)
assert(f.run.start(2))
f.run.tick()
assert(#f.party==0 and f.run.party()==0) -- the start waits for its answer
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
local h=Run.party_id('run1')
assert(f.run.party()==h and #f.party==1 and f.party[1]=='sprun party '..h,table.concat(f.party,', '))
f.run.tick()
assert(#f.party==1)
f.status=st({asks=1,start='1',left='1'})
f.run.tick()
assert(f.run.party()==0 and #f.party==2 and f.party[2]=='sprun party off')
f.run.tick()
assert(#f.party==2)
f=fake()
f.mode='guest'
f.run.tick()
assert(f.run.start(1,'guest',nil,'host-run-7'))
f.status=st({asks=1,start='1'})
f.run.tick()
assert(f.party[1]=='sprun party '..Run.party_id('host-run-7') and f.run.state().run=='run1')
-- A Lua reload during the run keeps the host's party (the request on disk names it), not our own run id.
f.run=f.make()
f.run.tick()
assert(phase(f)=='run' and f.run.state().run=='run1' and f.run.party()==Run.party_id('host-run-7'))
assert(f.party[2]=='sprun party '..Run.party_id('host-run-7')) -- the new load tells the native part again
f.off=true
f.run.tick()
assert(f.run.party()==0 and f.party[3]=='sprun party off')
f=fake()
f.run.tick()
assert(f.run.start(1))
f.status=st({asks=1,start='1'})
f.noask=true
f.run.tick()
assert(#f.party==0)
f.noask=false
f.run.tick()
assert(#f.party==1 and f.party[1]=='sprun party '..Run.party_id('run1'))

-- a won run: the way back waits for the win screen's confirm or Run.HOLD s (never before Run.WAIT); the shelf taken
-- after the request goes to won; a game that leaves the run or sbo sp back during the wait end it as before
local function won_trip(ended)
    local w=fake()
    w.shelf={t1a={name='Open Acc',price=25}}
    w.won={tier=2,name='Two',waves=20,earned=67,new={{name='Open Acc',price=25}}}
    w.run.tick()
    assert(w.run.start(2))
    assert(w.shelved==1,'shelf taken '..tostring(w.shelved)..' times')
    assert(w.run.confirm()==false,'confirm with no won run')
    w.status=st({asks=1,tier='2',saved='1',start='1'})
    w.run.tick()
    w.now=10
    w.result={run='run1',ended=ended or 'clear'}
    w.run.tick()
    assert(w.won_before==w.shelf,'won was not given the shelf')
    assert(w.won_tiers==w.tiers,'won was not given the tiers from the start')
    events(w,'request 2 solo','ask sprun start 2 Stage_b','unrequest')
    return w
end
f=won_trip()
local s=f.run.state().won
assert(s and s.tier==2 and s.name=='Two' and s.waves==20 and s.earned==67 and s.new[1].price==25 and s.left==30,
    'state().won')
for _,now in ipairs({13,20,39.9}) do
    f.now=now f.run.tick()
    assert(#f.events==3 and phase(f)=='run','sprun back at '..now)
    assert(f.run.state().won.left==math.ceil(30-(now-10)),'left at '..now..': '..f.run.state().won.left)
end
assert(f.run.state().won.left==1)
f.now=40 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
assert(phase(f)=='back' and f.run.state().won==nil)
-- a confirm 5 s after the result: the way back at the next tick
f=won_trip()
f.now=15
assert(f.run.confirm()==true)
assert(f.run.state().won==nil,'the win screen stays after a confirm')
f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
-- a confirm 1 s after the result: the way back at Run.WAIT
f=won_trip()
f.now=11
assert(f.run.confirm())
f.run.tick()
f.now=12.9 f.run.tick()
assert(#f.events==3)
f.now=13 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
-- the game leaves the run during the wait: the trip ends, no win screen
f=won_trip()
f.now=15
f.status=st({asks=1,tier='2',saved='1',start='1',left='1'})
f.run.tick()
assert(phase(f)=='idle' and f.run.state().won==nil)
-- sbo sp back during the wait: the way back now
f=won_trip()
f.now=15
assert(f.run.back())
assert(phase(f)=='back' and f.run.state().won==nil)
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
-- a lost run: its page from Run.WAIT s on (SP's fail screen comes first), then a confirm or Run.HOLD as a won one. The
-- members are those at the result. No notice of a won run comes.
f=won_trip('fail')
f.won.lost,f.won.members=true,{{name='Ada',key='down'}}
f.now=12.9; assert(f.run.state().won==nil,'the page covers the fail screen')
f.now=13 f.run.tick()
s=f.run.state().won
assert(s and s.lost and not s.gone and s.members[1].name=='Ada' and s.left==27 and phase(f)=='run')
assert(f.run.confirm()); f.run.tick()
assert(phase(f)=='back' and #f.told==0,tostring(f.told[1]))
-- the_host_left: a guest reads it on her page, or as a notice with no page shown. ended=host with him still there is
-- his run's end.
for _,left in ipairs({true,false}) do
    f=fake()
    f.mode,f.members,f.host_left='guest',{{name='Host',key='fight'}},left
    f.won={tier=2,name='Two',waves=0,earned=0,new={},lost=true}
    f.run.tick(); assert(f.run.start(2,'guest',nil,'R9'))
    f.status=st({asks=1,tier='2',saved='1',start='1'}); f.run.tick()
    f.now=10; f.result={run='run1',ended='host'}; f.run.tick()
    f.now=14; s=f.run.state().won
    assert(s.gone==left and s.members[1].name=='Host',tostring(s.gone))
    f.now=40; f.run.tick()
    assert(phase(f)=='back' and f.told[1]==(left and T.spmenu.end_left or nil),tostring(f.told[1]))
end
-- won raises: no win screen, one log line, the way back at Run.WAIT as for a lost run
f=fake()
f.won_raise=true
f.run.tick()
assert(f.run.start(2))
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
f.now=10
f.result={run='run1',ended='clear'}
f.run.tick()
f.now=11 f.run.tick()
assert(f.run.state().won==nil,'a win screen from a raising won')
local said=0
for _,l in ipairs(f.logs) do if l:find('won broke',1,true) then said=said+1 end end
assert(said==1,'won error logged '..said..' times')
f.now=13 f.run.tick()
events(f,'request 2 solo','ask sprun start 2 Stage_b','unrequest','ask sprun back')
-- shelf raises: sprun start is still asked, one log line
f=fake()
f.shelf_raise=true
f.run.tick()
assert(f.run.start(2))
f.run.tick()
assert(phase(f)=='start','a raising shelf stopped the start')
events(f,'request 2 solo','ask sprun start 2 Stage_b')
said=0
for _,l in ipairs(f.logs) do if l:find('shelf broke',1,true) then said=said+1 end end
assert(said==1,'shelf error logged '..said..' times')
-- The tiers a won run opened: on the win screen (state().won.opened). No notice once the win screen showed
-- (run.shown). With no win screen shown (never opened, given up, no summary) the way back says them in a notice.
-- A won run that opened none says it was won. A lost run says nothing.
local OPENED='Survival Protocol: Three is now open.'
local DONE='Survival Protocol: protocol complete.'
f=won_trip()
f.won.opened={'Three'}
assert(f.run.state().won.opened[1]=='Three','state().won.opened')
f.opened={'Three'}
f.run.shown()
f.now=15
assert(f.run.confirm())
f.run.tick()
assert(phase(f)=='back' and #f.told==0,'a notice after the win screen showed: '..tostring(f.told[1]))
f=won_trip()
f.opened={'Three'}
f.now=40 f.run.tick() -- Run.HOLD with no win screen shown.
assert(phase(f)=='back' and #f.told==1 and f.told[1]==OPENED,tostring(f.told[1]))
assert(f.opened_from==f.tiers,'opened was not given the tiers from the start')
f=won_trip()
f.opened={'Three'}
f.now=15
assert(f.run.confirm()) -- The win screen's give-up confirms with nothing on screen.
f.run.tick()
assert(#f.told==1 and f.told[1]==OPENED,'no notice after a give-up')
f=won_trip()
f.opened={'Three','Four'}
f.now=40 f.run.tick() -- Two tiers opened: one notice each (won_opened names one tier).
assert(#f.told==2 and f.told[1]==OPENED and f.told[2]=='Survival Protocol: Four is now open.',tostring(f.told[1]))
f=won_trip()
f.now=40 f.run.tick() -- Nothing opened: the won notice.
assert(phase(f)=='back' and #f.told==1 and f.told[1]==DONE,tostring(f.told[1]))
f=won_trip() -- An economy with no opened (Online's, through wiring.lua's proxy): the won notice, nothing raised.
f.economy.opened=function() return nil,'not in Online' end
f.now=40 f.run.tick()
assert(phase(f)=='back' and #f.told==1 and f.told[1]==DONE,tostring(f.told[1]))
f=won_trip()
f.run.shown()
f.now=15
assert(f.run.confirm())
f.run.tick() -- Nothing opened after the win screen showed: no notice.
assert(phase(f)=='back' and #f.told==0,tostring(f.told[1]))
f=fake() -- won raises: no summary, the notice still comes.
f.won_raise=true
f.opened={'Three'}
f.run.tick()
assert(f.run.start(2))
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
f.now=10
f.result={run='run1',ended='clear'}
f.run.tick()
f.now=13 f.run.tick()
assert(phase(f)=='back' and #f.told==1 and f.told[1]==OPENED,'no notice without a summary')
f=fake() -- won raises and nothing opened: ended=clear still says won.
f.won_raise=true
f.run.tick()
assert(f.run.start(2))
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
f.now=10
f.result={run='run1',ended='clear'}
f.run.tick()
f.now=13 f.run.tick()
assert(phase(f)=='back' and #f.told==1 and f.told[1]==DONE,'no won notice without a summary: '..tostring(f.told[1]))
f=fake() -- a lost run: no notice.
f.run.tick()
assert(f.run.start(2))
f.status=st({asks=1,tier='2',saved='1',start='1'})
f.run.tick()
f.now=10
f.result={run='run1',ended='fail'}
f.run.tick()
f.now=13 f.run.tick()
assert(phase(f)=='back' and #f.told==0,'a notice after a lost run: '..tostring(f.told[1]))
-- Online (DESIGN 2026-12-08): the start answers at once and waits for the SBO server's run id; then out of SBO Xion,
-- SP's request with the server's open, the run, the way back and the warp to SBO Xion. A Coop start never asks it.
f=fake()
f.online=true
f.me=XION
f.run.tick()
ok,why=f.run.start(1,'solo',nil,nil,nil)
assert(ok and why:find('SBO server',1,true),why)
assert(phase(f)=='ask' and f.run.state().run==nil)
f.run.tick()
events(f,'server 1 solo nil nil')
ok,why=f.run.back()
assert(not ok and why:find('wait',1,true),why)
f.now=10 f.run.tick()
events(f,'server 1 solo nil nil') -- nothing more while the answer waits
f.asked('sp-7',true)
f.run.tick()
events(f,'server 1 solo nil nil','ask sprun back')
assert(phase(f)=='xion' and f.run.state().run=='sp-7')
f.status=st({asks=1,verb='back',back='1',returned='1'})
f.me=nil
f.run.tick() f.run.tick()
f.now=10+Run.SETTLE f.run.tick()
events(f,'server 1 solo nil nil','ask sprun back','request 1 solo','ask sprun start 1 Stage_a')
assert(f.request.run=='sp-7' and f.request.open==true)
f.status=st({asks=2,tier='1',saved='1',start='1'})
f.run.tick()
assert(phase(f)=='run')
f.result={run='sp-7',ended='fail'}
f.run.tick()
f.now=20 f.run.tick()
f.status=st({asks=3,verb='back',tier='1',start='1',back='1'})
f.run.tick()
f.status=st({asks=3,verb='back',tier='1',start='1',back='1',returned='1'})
f.run.tick()
-- SB's reload landed on the Online save's own place: the warp to SBO Xion after Run.SETTLE s, then the trip ends
assert(phase(f)=='home',phase(f))
f.now=20+Run.SETTLE-0.25 f.run.tick()
assert(f.events[#f.events]~='home')
f.now=20+Run.SETTLE f.run.tick()
assert(f.events[#f.events]=='home' and phase(f)=='idle' and f.run.state().why==nil)
-- the server refuses: the notice with its word, no native ask, nothing to close
f=fake()
f.online=true
f.me=XION
f.run.tick()
assert(f.run.start(2))
f.run.tick()
f.asked(nil,'the SBO server refused the run (http 403, this tier is locked)','locked')
f.run.tick()
assert(phase(f)=='idle' and f.run.state().why:find('locked',1,true))
assert(f.told[1]==T.sp.online.refused:format('locked'),tostring(f.told[1]))
events(f,'server 2 solo nil nil')
-- the client busy: asked again until Run.ASK s; then no answer
f=fake()
f.online=true
f.askbusy=true
f.run.tick()
assert(f.run.start(1))
f.run.tick() f.now=Run.ASK-1 f.run.tick()
assert(phase(f)=='ask')
f.now=Run.ASK f.run.tick()
assert(phase(f)=='idle' and f.told[1]==T.sp.online.no_answer)
-- a trip refused after the server made the run: quit through the outbox (abandon); EVE still in SBO Xion: no warp
f=fake()
f.online=true
f.me=XION
f.run.tick()
assert(f.run.start(1))
f.run.tick()
f.asked('sp-8',true)
f.run.tick()
f.status=st({asks=1,verb='back',why='photo'})
f.run.tick()
events(f,'server 1 solo nil nil','ask sprun back','abandon sp-8 solo')
assert(phase(f)=='idle' and f.run.state().why:find('photo',1,true))
-- an answer after the trip ended (sbo off meanwhile is not needed: a second start is refused while one asks)
f=fake()
f.online=true
f.mode='host'
f.run.tick()
assert(f.run.start(2,'host',nil,nil,'76561'))
f.run.tick()
events(f,'server 2 host nil 76561')
local late=f.asked
f.now=Run.ASK f.run.tick()
assert(phase(f)=='idle')
late('sp-9',true)
events(f,'server 2 host nil 76561','abandon sp-9 host')
-- the guest: the join of the host's run; her run id and party id are the host's; the warp home once she left SBO Xion
f=fake()
f.online=true
f.mode='guest'
f.me=XION
f.run.tick()
assert(f.run.start(2,'guest',nil,'sp-14'))
f.run.tick()
f.asked('sp-14',false)
f.run.tick()
f.status=st({asks=1,verb='back',back='1',returned='1'})
f.me=nil
f.run.tick() f.run.tick()
f.now=Run.SETTLE f.run.tick()
events(f,'server 2 guest sp-14 nil','ask sprun back','request 2 guest','ask sprun start 2 Stage_b')
assert(f.request.run=='sp-14' and f.request.open==false)
f.status=st({asks=2,why='newest'})
f.run.tick()
events(f,'server 2 guest sp-14 nil','ask sprun back','request 2 guest','ask sprun start 2 Stage_b',
    'abandon sp-14 guest','unrequest')
assert(phase(f)=='home')
f.nohome='the rows are not in'
f.now=2*Run.SETTLE f.run.tick()
assert(phase(f)=='home' and f.logs[#f.logs]:find('rows are not in',1,true))
f.now=Run.SETTLE+Run.RETURN+1 f.run.tick()
assert(phase(f)=='idle' and f.told[#f.told]==T.sp.online.home)
-- guest_waits: a refusal that passes keeps her trip: SP's request goes, sprun start is asked again every Run.RETRY s,
-- nothing is posted (abandon). state() names why she waits.
local function guest(xion)
    local g=fake()
    g.online,g.mode,g.me=true,'guest',xion and XION or nil
    g.run.tick()
    assert(g.run.start(2,'guest',nil,'sp-14'))
    g.run.tick()
    g.asked('sp-14',true)
    g.run.tick()
    return g
end
f=guest()
f.status=st({asks=1,why='theater'})
f.run.tick()
events(f,'server 2 guest sp-14 nil','request 2 guest','ask sprun start 2 Stage_b','unrequest')
local w=f.run.state()
assert(w.phase=='start' and w.wait=='theater' and w.role=='guest' and w.party=='sp-14' and w.online==true)
f.now=Run.RETRY-0.25 f.run.tick() assert(#f.events==4)
f.now=Run.RETRY f.run.tick()
assert(#f.events==6 and f.events[5]=='request 2 guest' and f.events[6]=='ask sprun start 2 Stage_b')
f.status=st({asks=2,why='logic'})
f.run.tick()
f.now=2*Run.RETRY f.run.tick()
f.status=st({asks=3,start='1'})
f.run.tick()
assert(phase(f)=='run' and f.run.state().wait==nil and f.request.run=='sp-14')
for _,e in ipairs(f.events) do assert(not e:find('^abandon') and e~='home',e) end
-- every_passing_word: each of run.h's words that pass. The others end her trip. A host's trip ends with any.
for _,word in ipairs({'flow','phase','warp','camp','reload','logic','theater','photo','nosave','inzone','queue','dying',
    'busy'}) do
    f=guest()
    f.status=st({asks=1,why=word}) f.run.tick()
    assert(phase(f)=='start' and f.run.state().wait==word,word)
end
for _,word in ipairs({'newest','key','run','game','unsaved','stuck'}) do
    f=guest()
    f.status=st({asks=1,why=word}) f.run.tick()
    assert(phase(f)=='idle' and f.events[#f.events-1]=='abandon sp-14 guest',word)
end
f=fake()
f.mode='host'
f.run.tick()
assert(f.run.start(1,'host'))
f.status=st({asks=1,why='theater'}) f.run.tick()
assert(phase(f)=='idle')
-- guest_waits_in_xion: the way out of SBO Xion refused: asked again. She is in SBO Xion when the wait ends: out of it
-- first. Each way out settles for Run.SETTLE s.
f=guest(true)
f.status=st({asks=1,verb='back',why='photo'})
f.run.tick()
assert(phase(f)=='xion' and f.run.state().wait=='photo')
f.now=2 f.run.tick()
events(f,'server 2 guest sp-14 nil','ask sprun back','ask sprun back')
f.status=st({asks=2,verb='back',back='1',returned='1'}) f.me=nil
f.run.tick() f.run.tick()
f.now=2+Run.SETTLE f.run.tick()
assert(f.events[#f.events]=='ask sprun start 2 Stage_b')
f.status=st({asks=3,why='inzone'}) f.me=XION
f.run.tick()
f.now=f.now+Run.RETRY f.run.tick()
assert(phase(f)=='xion' and f.events[#f.events]=='ask sprun back')
f.status=st({asks=4,verb='back',back='1',returned='1'}) f.me=nil
local n=#f.events
f.run.tick() f.run.tick()
f.now=f.now+Run.SETTLE-0.25 f.run.tick() assert(#f.events==n,'the second way out did not settle')
f.now=f.now+0.25 f.run.tick() assert(f.events[#f.events]=='ask sprun start 2 Stage_b')
-- guest_leaves_while_she_waits: Leave the run ends the trip at once: one abandon, no warp from the open world.
f=guest()
f.status=st({asks=1,why='theater'}) f.run.tick()
ok,why=f.run.back()
assert(ok and phase(f)=='idle' and f.events[#f.events]=='abandon sp-14 guest',why)
-- While the native part's answer is out: at its refusal, or the way back once EVE travels.
f=guest()
assert(f.run.back() and phase(f)=='start')
f.status=st({asks=1,why='theater'}) f.run.tick()
assert(phase(f)=='idle')
f=guest()
assert(f.run.back())
f.status=st({asks=1,start='1'}) f.run.tick()
assert(phase(f)=='back' and f.events[#f.events-1]=='ask sprun back' and f.request==nil)
-- The way back could not be asked when EVE travelled: asked at the next tick that can.
f=guest()
assert(f.run.back())
f.noask=true
f.status=st({asks=1,start='1'}) f.run.tick() f.run.tick()
assert(phase(f)=='run' and f.events[#f.events]~='ask sprun back')
f.noask=nil
f.run.tick()
assert(phase(f)=='back' and f.events[#f.events]=='ask sprun back',table.concat(f.events,', '))
-- During SB's reload out of SBO Xion: once it is over, back to SBO Xion.
f=guest(true)
f.status=st({asks=1,verb='back',back='1'}) f.run.tick()
assert(f.run.back() and phase(f)=='xion')
f.status=st({asks=1,verb='back',back='1',returned='1'}) f.me=nil
f.run.tick()
f.now=Run.SETTLE f.run.tick()
assert(phase(f)=='home' and f.request==nil)
-- While the SBO server is asked: an answer after that closes the run.
f=fake()
f.online,f.mode=true,'guest'
f.run.tick()
assert(f.run.start(2,'guest',nil,'sp-14'))
f.run.tick()
assert(f.run.back() and phase(f)=='idle')
f.asked('sp-14',true)
assert(f.events[#f.events]=='abandon sp-14 guest')
-- guest_join_refused_for_now: no answer, an earlier run still open or an http 5xx: asked again after Run.REJOIN s, one
-- notice. A refusal for good ends the trip.
f=fake()
f.online,f.mode=true,'guest'
f.run.tick()
assert(f.run.start(2,'guest',nil,'sp-14'))
f.run.tick()
for i,word in ipairs({'run_open','http 503',false}) do
    f.asked(nil,'refused',word or nil) f.run.tick()
    assert(phase(f)=='ask' and f.run.state().wait=='server' and #f.told==1)
    f.now=i*Run.REJOIN-0.25 f.run.tick() assert(#f.events==i)
    f.now=i*Run.REJOIN f.run.tick() assert(#f.events==i+1 and f.events[i+1]=='server 2 guest sp-14 nil')
end
-- late: coop.lua tells her that the run is over. No second notice with the server's word.
f.asked(nil,'refused','late') f.run.tick()
assert(phase(f)=='idle' and #f.events==4 and #f.told==1,table.concat(f.told,'\n'))
-- a raid is not in Online
f=fake()
f.online=true
ok,why=f.run.start(1,'solo','raid')
assert(not ok and why:find('not in Online',1,true))
ok,why=f.run.leave()
assert(not ok and why:find('not in Online',1,true))
print('sp_run_test ok')
