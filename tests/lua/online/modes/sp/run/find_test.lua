-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/run/find.lua (Quick join) over a fake link: the row it picks, a bad run word, no rows, all full, a
-- failed search, a first join that fails, a host who never lets her in, three tries at most, then a public run of our
-- own. Its cancel in every state, public runs that close meanwhile and its refusals.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Find=require('online.modes.sp.run.find')

-- the_word: tier 1 to 6 and a wave up to the last one, at the end of the word only.
local function word(w) return table.concat({Find.read(w,17)},' ') end
assert(word('ebwqr200_sp307')=='3 7' and word('_sp117')=='1 17')
for _,w in ipairs({'ebwqr200','_sp707','_sp007','_sp318','_sp37','_sp3075','_sp307x','sp307',''}) do
    assert(word(w)=='',w..' was read')
end
assert(Find.read(nil,17)==nil)
local function row(lobby,rules,players) return {lobby=lobby,rules=rules,players=players or '1/2',ping=20} end
-- the_best: lowest wave, then most players, then the list's order. Other tiers, full and tried ones never.
local rows={row('1','a_sp209','1/4'),row('2','a_sp204','1/4'),row('3','a_sp204','3/4'),row('4','a_sp204','3/4'),
    row('5','a_sp201','4/4'),row('6','a_sp101'),row('7','a_sp2zz'),row('8','a_sp203','?')}
assert(Find.best(rows,2,17,{}).lobby=='3')
assert(Find.best(rows,2,17,{['3']=true,['4']=true}).lobby=='2')
assert(Find.best(rows,5,17,{})==nil and Find.best(nil,2,17,{})==nil)

local function fake()
    local f={mode='none',linked=false,on=true,reqs={},hosted={},said={}}
    local W={sp={start={quick_join='JOINED',quick_host='HOSTED',not_open='NOT OPEN'}}}
    f.find=Find.new({last=17,
        link={mode=function() return f.mode end,friend=function() return 'Ada',f.linked end,
            list=function() return f.search,f.rows or {} end,
            request=function(w) f.reqs[#f.reqs+1]=w if w==f.refuse then return false,'queue' end return true end},
        on=function() return f.on end,
        ready=function(tier) if tier==f.locked then return false,'locked' end return true end,
        host=function(tier) if f.nohost then return false,'no' end f.hosted[#f.hosted+1]=tier f.opening=true return true end,
        hosting=function() return f.opening end,
        unhost=function() f.opening=false f.unhosted=true end,
        tell=function(build) f.said[#f.said+1]=build(W) end,log=function() end})
    function f.pass(n) for _=1,n or 1 do f.find.tick() end end
    function f.list(rows) f.search={tab='public',state='searching'} f.pass()
        f.search,f.rows={tab='public',state='done'},rows f.pass() end
    function f.asked() return table.concat(f.reqs,',') end
    return f
end
local function hosts(f,tier)
    assert(f.hosted[1]==tier and #f.hosted==1 and f.said[#f.said]=='HOSTED' and f.find.step()=='host',
        table.concat(f.said,','))
end

-- joins the best run, tells it once she is linked, then has nothing left to do.
local f=fake()
assert(f.find.start(2) and f.asked()=='list public' and f.find.step()=='list')
assert(select(1,f.find.start(2))==false,'two searches at once')
f.list({row('9','a_sp203')})
assert(f.asked()=='list public,join 9' and f.find.step()=='enter')
f.mode='guest' f.pass(10)
assert(#f.said==0)
f.linked=true f.pass()
assert(table.concat(f.said)=='JOINED' and f.find.step()==nil and #f.hosted==0)
-- no_rows, all_full, bad_word: she hosts. Its session is there: nothing left to do.
for _,rows in ipairs({{},{row('1','a_sp201','2/2')},{row('1','a_sp2x1')},{row('1','a_sp301')}}) do
    f=fake() f.find.start(2) f.list(rows)
    hosts(f,2)
    f.opening=false f.pass()
    assert(f.find.step()==nil)
end
-- the list failed, or never comes: she hosts.
f=fake() f.find.start(4) f.search={tab='public',state='searching'} f.pass() f.search={tab='public',state='failed'} f.pass()
hosts(f,4)
f=fake() f.find.start(4) f.pass(Find.LIST)
hosts(f,4)
-- an old finished list is not taken at once. One never seen searching is taken after Find.STALE passes.
f=fake() f.search,f.rows={tab='public',state='done'},{row('1','a_sp201')}
f.find.start(2) f.pass(Find.STALE-1)
assert(f.asked()=='list public',f.asked())
f.pass()
assert(f.asked()=='list public,join 1',f.asked())
-- first_join_fails: Steam never lets her in (the leave clears a late one). The next best run is asked.
f=fake() f.find.start(2) f.list({row('1','a_sp201'),row('2','a_sp202')})
f.pass(Find.ENTER)
assert(f.asked()=='list public,join 1,leave' and f.find.step()=='leave')
f.pass(6)
assert(f.asked()=='list public,join 1,leave,join 2',f.asked())
-- the host never lets her in: she leaves after Find.LET_IN passes. A host who sends her away: the next at once.
f.mode='guest' f.pass(Find.LET_IN)
assert(f.find.step()=='enter')
f.pass() assert(f.find.step()=='leave')
f.mode='none' f.pass(6)
hosts(f,2)
f=fake() f.find.start(2) f.list({row('1','a_sp201'),row('2','a_sp202')})
f.mode='guest' f.pass() f.mode='none' f.pass()
assert(f.asked()=='list public,join 1,join 2',f.asked())
-- a refused request counts as a failed join. Three tries, then she hosts.
f=fake() f.refuse='join 1' f.find.start(2)
f.list({row('1','a_sp201'),row('2','a_sp202'),row('3','a_sp203'),row('4','a_sp204')})
assert(f.asked()=='list public,join 1,join 2')
for _=1,2 do f.mode='guest' f.pass() f.mode='none' f.pass() end
assert(f.asked()=='list public,join 1,join 2,join 3',f.asked())
hosts(f,2)
-- hosting refused: she reads that the run did not start.
f=fake() f.nohost=true f.find.start(2) f.list({})
assert(table.concat(f.said)=='NOT OPEN' and f.find.step()==nil)
-- cancel_in_every_state
f=fake() assert(select(1,f.find.cancel())==false and f.asked()=='')
f.find.start(2) assert(f.find.cancel() and f.asked()=='list public,list stop' and f.find.step()==nil)
f=fake() f.find.start(2) f.list({row('1','a_sp201')}) assert(f.find.cancel())
assert(f.asked()=='list public,join 1,leave' and f.find.step()==nil)
f.pass(200) assert(#f.hosted==0)
f=fake() f.find.start(2) f.list({row('1','a_sp201')}) f.pass(Find.ENTER) assert(f.find.cancel())
f.pass(200) assert(f.asked()=='list public,join 1,leave' and #f.hosted==0)
f=fake() f.find.start(2) f.list({}) assert(f.find.cancel() and f.unhosted and f.find.step()==nil)
-- public runs close, or she joins something else meanwhile: the search ends without a run of her own.
f=fake() f.find.start(2) f.on=false f.pass() assert(f.find.step()==nil and #f.hosted==0)
f=fake() f.find.start(2) f.mode='guest' f.pass() assert(f.find.step()==nil and #f.hosted==0)
-- refusals: public runs off, in a session, a locked tier, a full request queue.
f=fake() f.on=false assert(select(1,f.find.start(2))==false)
f=fake() f.mode='host' assert(select(1,f.find.start(2))==false)
f=fake() f.locked=2 assert(select(2,f.find.start(2))=='locked')
assert(f.asked()=='')
f=fake() f.refuse='list public' assert(select(1,f.find.start(2))==false and f.find.step()==nil)
print('online/modes/sp/run/find_test ok')
