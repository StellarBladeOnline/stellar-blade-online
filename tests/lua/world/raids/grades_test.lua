-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/grades.lua over fake files: the rank and the pay table, the file parsed, a kill paid once, a spend once,
-- a damaged file never written, a failed write or read tried again with nothing paid twice, one wallet a save.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Grades=require('world.raids.grades')
local Bodies=require('world.raids.zones.bodies')

-- Ranks: home 1-2 rank 1, 3-4 rank 2, 5-6 rank 3, Scarlet 3, a god spot 4.
local want={brute=1,gigas_wl=1,karakuri=2,tachy=2,raven=3,providence=3,mann=3,scarlet=3}
for key,rank in pairs(want) do assert(Grades.rank(Bodies.of(key).home)==rank,key) end
for _,b in ipairs(Bodies.LIST) do
    local r=Grades.rank(b.home)
    assert(r>=1 and r<=3 and Grades.rank(b.home,true)==4,b.key)
end
-- The arena's tier as the home tier.
for tier,rank in ipairs({1,1,2,2,3,3}) do assert(Grades.rank(tier)==rank,tier) end

-- rank x tier; a third for a later kill that day; half one tier below EVE, a fifth two or more below; 1 at least.
assert(Grades.reward(4,6,true)==24 and Grades.reward(3,5,true,5)==15 and Grades.reward(2,3,true,1)==6)
assert(Grades.reward(4,6,false)==8 and Grades.reward(1,1,false)==1)
assert(Grades.reward(3,6,true,7)==9 and Grades.reward(3,6,true,8)==3 and Grades.reward(1,1,true,6)==1)
assert(Grades.reward(3,6,false,7)==3 and Grades.reward(2,2,true,0)==4) -- tier 0 counts as 1

-- The file.
local w=Grades.parse(nil)
assert(w.points==0 and w.text=='v1 grades\n' and Grades.parse('').points==0)
w=Grades.parse('v1 grades\r\npaid raidzW1t3@2026-12-14#1 6\r\nspent variant-heal 4\r\n')
assert(w.points==2 and w.paid['raidzW1t3@2026-12-14#1']==6 and w.spent['variant-heal']==4)
assert(Grades.parse('v1 grades\npaid a 3').text=='v1 grades\npaid a 3\n')
for _,bad in ipairs({'v2 grades\n','paid a 3\n','v1 grades\npaid a 0\n','v1 grades\npaid a 3\npaid a 3\n',
        'v1 grades\npaid a -3\n','v1 grades\ngot a 3\n','v1 grades\npaid a\n','v1 grades\npaid a 3\nspent b 4\n',
        'v1 grades\npaid a b 3\n','\nv1 grades\n'}) do
    assert(Grades.parse(bad)==nil,bad)
end

-- The wallet over fake files: save the key, files[key] the text (nil: none), fail[key] 'read' or 'write'.
local function wallet()
    local f={save='76561-1',files={},fail={},logs={},writes=0}
    f.g=Grades.new({
        save=function() if f.save then return f.save end return nil,f.why or Grades.UNREAD end,
        read=function(k) if f.fail[k]=='read' then return nil end return f.files[k] or '' end,
        write=function(k,text)
            f.writes=f.writes+1
            if f.fail[k]=='write' then return false end
            f.files[k]=text
            return true
        end,
        log=function(m) f.logs[#f.logs+1]=m end,
    })
    return f
end
local f=wallet()
assert(f.g.have()==0 and f.writes==0)
-- A kill pays once under its key: the retry finds it paid and writes nothing. Its news is told once.
assert(f.g.kill('raidzW1t3@2026-12-14#1',6)==true and f.g.have()==6)
assert(f.files['76561-1']=='v1 grades\npaid raidzW1t3@2026-12-14#1 6\n')
assert(f.g.kill('raidzW1t3@2026-12-14#1',6)==true and f.g.have()==6 and f.writes==1)
local n,total=f.g.news('raidzW1t3@2026-12-14#1')
assert(n==6 and total==6 and f.g.news('raidzW1t3@2026-12-14#1')==nil and f.g.news('other')==nil)
assert(f.g.kill('raid2@2026-12-14#5',2)==true and f.g.have()==8)
-- A spend: true once a key; too few points or a bad key spend nothing.
local ok,why=f.g.spend('variant-heal',9)
assert(not ok and why=='8 grade points: it costs 9' and f.writes==2,why)
assert(f.g.spend('variant-heal',5)==true and f.g.have()==3)
ok,why=f.g.spend('variant-heal',1)
assert(not ok and why==Grades.SPENT and f.g.have()==3)
for _,args in ipairs({{'a b',1},{'',1},{'x',0},{'x',1.5},{nil,1},{('k'):rep(121),1}}) do
    assert(f.g.spend(args[1],args[2])==false,tostring(args[1]))
end
assert(f.g.status()=='grade points: 3 (2 kills paid, 1 spends)',f.g.status())
-- What is on disk reads back the same in a new Lua load.
local again=wallet()
again.files=f.files
assert(again.g.have()==3)

-- A write that fails: the kill waits (false) and nothing is paid. The retry pays it once.
f=wallet()
f.fail['76561-1']='write'
ok,why=f.g.kill('k1',5)
assert(ok==false and why==Grades.WRITE and f.g.have()==0 and f.g.news('k1')==nil)
assert(f.g.spend('s1',1)==false)
f.fail['76561-1']=nil
assert(f.g.kill('k1',5)==true and f.g.have()==5 and f.g.kill('k1',5)==true and f.g.have()==5)
-- A file that cannot be read now: no answer, the kill waits, nothing is written over it.
f=wallet()
f.files['76561-1']='v1 grades\npaid k1 5\n'
f.fail['76561-1']='read'
assert(f.g.have()==nil and f.g.kill('k2',3)==false and f.writes==0)
f.fail['76561-1']=nil
assert(f.g.have()==5 and f.g.kill('k2',3)==true and f.g.have()==8)
-- The save unread: the kill waits. Off a coop save: not payable, logged, the caller goes on.
f=wallet()
f.save=nil
assert(f.g.kill('k1',5)==false and f.g.have()==nil)
f.why='grade points are off in Online'
ok,why=f.g.have()
assert(ok==nil and why=='grade points are off in Online')
assert(f.g.kill('k1',5)==true and f.writes==0 and f.logs[#f.logs]:find('k1 not paid',1,true))

-- A damaged file is kept: no points, no write, the kill is let go (its seeds still pay), one log line.
f=wallet()
f.files['76561-1']='v1 grades\npaid k1 5\nnonsense\n'
ok,why=f.g.have()
assert(ok==nil and why==Grades.DAMAGED)
assert(f.g.kill('k2',3)==true and f.g.spend('s',1)==false and f.writes==0)
assert(f.files['76561-1']=='v1 grades\npaid k1 5\nnonsense\n')
local said=0
for _,m in ipairs(f.logs) do if m:find('bad line: nonsense',1,true) then said=said+1 end end
assert(said==1,said)
-- Mended on disk: read again at the next ask.
f.files['76561-1']='v1 grades\npaid k1 5\n'
assert(f.g.have()==5)

-- One wallet a save: another save's key reads its own file.
f=wallet()
assert(f.g.kill('k1',5)==true)
f.save='76561-2'
assert(f.g.have()==0 and f.g.kill('k1',4)==true and f.g.have()==4)
f.save='76561-1'
assert(f.g.have()==5)
print('world.raids grades_test ok')
