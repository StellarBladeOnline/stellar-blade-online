-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/progress.lua over fake files: the curve, the level cap and the daily cap of each tier, the
-- catch-up bonus, the notices; a node taken or refused, the reset; a damaged or held file kept, a failed write, too
-- many nodes, another day, another save.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Progress=require('fight.classes.progress.progress')

-- The curve: the total of every level against the sum of 30 x n x n, the design's table, the borders of a level.
local sum=0
for n=1,30 do
    if n>1 then sum=sum+30*n*n end
    assert(Progress.total(n)==sum and Progress.level(sum)==n and (n==1 or Progress.level(sum-1)==n-1),n)
end
for n,xp in pairs({[3]=390,[5]=1620,[8]=6090,[12]=19470,[15]=37170,[20]=86070,[25]=165720,[30]=283620}) do
    assert(Progress.total(n)==xp,n)
end
assert(Progress.level(9999999)==30)
-- The caps while closed (nil), then at tiers 0 to 6.
assert(Progress.cap(nil)==3 and Progress.daily(nil)==2000)
for i,cap in ipairs({5,8,12,15,20,25,30}) do
    assert(Progress.cap(i-1)==cap and Progress.daily(i-1)==1000+1000*i,i)
end

-- The file's text.
local full='v1 day=2026-12-14 got=1240 last=pay:wt-12\nvitalist xp=20110 tree=3.2.0\nmechanist xp=37170 tree=4.2.1\n'
assert(Progress.text(Progress.parse(full))==full and Progress.text(Progress.parse((full:gsub('\n','\r\n'))))==full)
for _,line in ipairs({'v1 day=2026-12-14 got=0 last=-\n','v1 day=2026-12-14 got=0 last=?\n'}) do
    assert(Progress.text(Progress.parse(line))==line)
end
local HEAD='v1 day=2026-12-14 got=0 last=-\n'
for _,bad in ipairs({'','\n','v2 day=2026-12-14 got=0 last=-\n','v1 day=2026-12-14 got=0\n',
        'v1 day=today got=0 last=-\n',
        'v1 day=2026-12-14 got=-1 last=-\n','v1 day=2026-12-14 got=1.5 last=-\n','v1 day=2026-12-14 got=0 last=wt-1\n',
        'v1 day=2026-12-14 got=99999999999999999999 last=-\n','v1 day=2026-12-14 got=0 last=- x\n','\0\0\0',
        'vitalist xp=0 tree=0.0.0\n',HEAD..'what\n',HEAD..'wizard xp=0 tree=0.0.0\n',HEAD..'vitalist xp=0 tree=0.5.0\n',
        HEAD..'vitalist xp=0 tree=0.0\n',HEAD..'vitalist xp=283621 tree=0.0.0\n',HEAD..'vitalist xp=-3 tree=0.0.0\n',
        HEAD..'vitalist xp=20 tr',HEAD..'vitalist xp=1 tree=0.0.0\nvitalist xp=1 tree=0.0.0\n',HEAD..HEAD}) do
    assert(Progress.parse(bad)==nil,bad)
end
assert(Progress.parse(nil)==nil and Progress.parse(HEAD..'vitalist xp=283620 tree=4.4.4\n'))

local files,g,said,logs,reads,writes={},{key='a',day='2026-12-14',now=0},{},{},0,0
local function new()
    return Progress.new({save=function() return g.key end,
        read=function(k) reads=reads+1 if g.held then return nil,true end return files[k] end,
        write=function(k,text) if g.full then return false end writes=writes+1 files[k]=text return true end,
        tier=function() return g.tier end,cooling=function() return g.left end,
        fighting=function() return g.fight==true end,day=function() return g.day end,clock=function() return g.now end,
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end})
end
local function start(text,tier) -- A save of its own with that file.
    g.key,g.tier=(g.key or 'a')..'x',tier
    files[g.key],said,logs=text,{},{}
    return new()
end
local function file() return files[g.key] end
local function shape(v) return v.xp..' '..v.level..' '..v.points..' '..table.concat(v.tree,'.') end

-- No file: level 1 with a point, the ledger not read yet; nothing is written by a look.
local p=start(nil)
assert(p.state()=='open' and p.last()=='?' and select(2,p.last())==g.key and shape(p.of('lancer'))=='0 1 1 0.0.0')
assert(writes==0 and reads==1 and #logs==0)
-- XP and the ledger line in one write; a class without XP has no line; with no class only the line moves
assert(p.add('vitalist',100,'pay:wt-1') and writes==1)
assert(file()=='v1 day=2026-12-14 got=100 last=pay:wt-1\nvitalist xp=100 tree=0.0.0\n')
assert(p.add(nil,500,'pay:wt-2') and file()=='v1 day=2026-12-14 got=100 last=pay:wt-2\nvitalist xp=100 tree=0.0.0\n')
assert(#said==0)
-- Closed: level 3 at most. The rest is lost: neither kept nor counted for the day.
assert(p.add('vitalist',1000,'pay:wt-3') and shape(p.of('vitalist'))=='390 3 3 0.0.0' and said[1]=='level vitalist 3 3')
assert(file():find('got=390 ',1,true) and p.add('vitalist',1000,'pay:wt-4'))
assert(file():find('got=390 last=pay:wt-4',1,true))
assert(#said==1)
-- A reload reads it back.
p=new(); assert(shape(p.of('vitalist'))=='390 3 3 0.0.0' and p.last()=='pay:wt-4')
-- Every tier's level cap, the XP of many days; a level lost with the tier's file stays and gets nothing
for i,cap in ipairs({5,8,12,15,20,25,30}) do
    p=start(nil,i-1)
    for d=10,60 do g.day='2026-12-'..d; p.add('lancer',99999,'-') end
    assert(shape(p.of('lancer'))==Progress.total(cap)..' '..cap..' '..cap..' 0.0.0',cap)
end
g.tier=nil; p.add('lancer',500,'-'); assert(p.of('lancer').level==30 and p.of('lancer').xp==283620)
-- The daily cap at each tier, for all classes together; said once a day; XP comes again the next day
for tier,cap in pairs({[0]=2000,3000,4000,5000,6000,7000,8000}) do
    g.day='2026-12-14'
    p=start('v1 day=2026-12-14 got='..(cap-100)..' last=-\nlancer xp=1000 tree=0.0.0\n'
        ..'splicer xp=1000 tree=0.0.0\n',tier)
    assert(p.add('lancer',60,'-') and #said==0 and p.add('splicer',60,'-') and p.add('lancer',60,'-'))
    assert(p.of('lancer').xp==1060 and p.of('splicer').xp==1040 and table.concat(said,' ')=='day',tier)
    assert(file():find('got='..cap..' ',1,true))
    g.day='2026-12-15'
    assert(p.add('lancer',60,'-') and p.of('lancer').xp==1120 and file():find('^v1 day=2026%-12%-15 got=60 '))
end
-- A tier raised on a day whose end was said: more XP, no second notice; a day of a higher tier takes nothing away
g.day='2026-12-14'
p=start(HEAD..'lancer xp=1620 tree=0.0.0\n',1)
p.add('lancer',9000,'-'); g.tier=2; p.add('lancer',9000,'-')
assert(p.of('lancer').xp==5620 and table.concat(said,',')=='level lancer 7 7,day',table.concat(said,','))
g.tier=1; p.add('lancer',5,'-'); assert(p.of('lancer').xp==5620 and file():find('got=4000 ',1,true))

-- Catch-up, the design's three players: the counted XP that brings the class to the level where the bonus ends.
for _,c in ipairs({{1,8,6,2700,2132},{3,15,13,24540,9816},{6,30,28,231390,33056}}) do
    local tier,best,to,xp,counted=table.unpack(c)
    p=start(HEAD..'mechanist xp='..Progress.total(best)..' tree=0.0.0\n',tier)
    assert(Progress.total(to)==xp)
    local left,d=counted,10
    while left>0 do -- A day at a time.
        g.day='2026-12-'..d
        local now=math.min(left,Progress.daily(tier))
        p.add('vitalist',now,'-')
        assert(file():find('got='..now..' ',1,true),'the day counts the XP before the bonus')
        left,d=left-now,d+1
    end
    local got=p.of('vitalist').xp
    assert(got>=xp and got<=xp+8 and p.of('vitalist').level==to,tier..': '..got)
    g.day='2026-12-99'; p.add('vitalist',100,'-')
    assert(p.of('vitalist').xp==got+100,'two levels under the best: no bonus')
end
g.day='2026-12-14'
-- no bonus at tier 0 or while closed; x7 at the top; the level cap inside an award with a bonus
for _,tier in ipairs({0,false}) do
    p=start(HEAD..'lancer xp=1620 tree=0.0.0\n',tier or nil)
    p.add('tachyon',30,'-'); assert(p.of('tachyon').xp==30)
end
p=start(HEAD..'mechanist xp=283620 tree=0.0.0\nvitalist xp=0 tree=0.0.0\n',6)
p.add('vitalist',1,'-'); assert(p.of('vitalist').xp==7)
p=start(HEAD..'mechanist xp=6090 tree=0.0.0\n',1)
p.add('vitalist',2,'-'); assert(p.of('vitalist').xp==3,'2 x 1.27, rounded')
p=start(HEAD..'mechanist xp=283620 tree=0.0.0\nvitalist xp=6000 tree=0.0.0\n',1)
p.add('vitalist',1000,'-'); assert(p.of('vitalist').xp==6090 and file():find('got=45 ',1,true)) -- 90 XP at x2.

-- Taking nodes: every refusal of tree.lua's why, then the state's; the points go down; the file holds it.
p=start(HEAD..'vitalist xp=19470 tree=0.0.0\n',nil)
local function refused(b,n,...)
    local before=file()
    local ok,why,x=p.take('vitalist',b,n)
    local w,y=p.why('vitalist',b,n)
    assert(ok==false and why==(...) and x==select(2,...) and w==why and y==x and file()==before,tostring(why))
end
assert(p.why('vitalist',1,1)==nil and p.take('vitalist',1,1) and file()==HEAD..'vitalist xp=19470 tree=1.0.0\n')
refused(1,1,'taken'); refused(1,3,'before'); refused(2,2,'before')
assert(p.take('vitalist',1,2) and shape(p.of('vitalist'))=='19470 12 9 2.0.0')
refused(1,3,'tier',2); g.tier=false; refused(1,3,'unread'); g.tier=2
assert(p.take('vitalist',1,3) and p.take('vitalist',2,1) and p.take('vitalist',2,2) and p.take('vitalist',3,1))
refused(2,3,'points',1) -- 12 points, 10 spent.
assert(p.take('vitalist',3,2) and file()==HEAD..'vitalist xp=19470 tree=3.2.2\n' and p.of('vitalist').points==0)
g.full=true; g.tier=4
assert(p.of('mechanist').points==1)
local ok,why=p.take('mechanist',1,1)
assert(not ok and why=='write' and p.of('mechanist').points==1 and p.of('mechanist').tree[1]==0)
-- A reset: refused while a tool cools down, in a fight or when it is not written; free, the XP stays
local n
for _,c in ipairs({{'left',12.2,'cooling',13},{'fight',true,'fight'},{'full',true,'write'}}) do
    g.full=nil; g[c[1]]=c[2]
    ok,why,n=p.reset('vitalist')
    assert(ok==false and why==c[3] and n==c[4] and file()==HEAD..'vitalist xp=19470 tree=3.2.2\n',c[3])
    g[c[1]]=nil
end
assert(p.reset('vitalist') and shape(p.of('vitalist'))=='19470 12 12 0.0.0')
assert(file()==HEAD..'vitalist xp=19470 tree=0.0.0\n')
g.fight=true; assert(p.reset('vitalist')==true,'nothing to give back'); g.fight=nil
-- What of() gave before does not change under a failed write: the file's state and the memory's are one
g.full,logs=true,{}
assert(p.add('vitalist',50,'pay:wt-9')==false and p.add('vitalist',50,'pay:wt-9')==false and #logs==1)
assert(p.of('vitalist').xp==19470 and p.last()=='-' and file()==HEAD..'vitalist xp=19470 tree=0.0.0\n')
ok,why=p.take('vitalist',1,1); assert(not ok and why=='write' and p.of('vitalist').tree[1]==0)
g.full=nil; assert(p.add('vitalist',50,'pay:wt-9') and p.of('vitalist').xp==19520 and p.last()=='pay:wt-9')

-- More nodes than points: the tree counts as none, the XP stays, one log line. Another class keeps its nodes.
p=start(HEAD..'vitalist xp=390 tree=2.1.0\nlancer xp=390 tree=2.0.0\n',nil)
assert(shape(p.of('vitalist'))=='390 3 3 0.0.0' and shape(p.of('lancer'))=='390 3 0 2.0.0')
assert(p.last() and #logs==1 and logs[1]:find('^vitalist '))

-- A damaged file: no class, no XP, no node, never written, read once, logged once.
local bad=HEAD..'vitalist xp=390 tree=1.0.0\nwhat\n'
p=start(bad,6); reads=0
for _=1,3 do g.now=g.now+5; assert(p.state()=='broken' and p.of('vitalist')==nil and p.last()==nil) end
assert(p.add('vitalist',100,'pay:wt-1')==false and p.why('vitalist',1,1)=='broken')
ok,why=p.take('vitalist',1,1); assert(ok==false and why=='broken')
ok,why=p.reset('vitalist'); assert(ok==false and why=='broken')
assert(file()==bad and reads==1 and #logs==1 and logs[1]:find('save '..g.key,1,true))
-- A file another program holds: the same, read again every second until it opens
p=start(HEAD..'vitalist xp=390 tree=1.0.0\n',nil); g.held,reads=true,0
assert(p.state()=='held' and p.add('vitalist',100,'pay:wt-1')==false and p.why('vitalist',1,1)=='held' and reads==1)
g.now=g.now+1; assert(p.state()=='held' and reads==2 and #logs==1)
g.held=nil; assert(p.state()=='held'); g.now=g.now+1
assert(p.state()=='open' and shape(p.of('vitalist'))=='390 3 2 1.0.0' and file()==HEAD..'vitalist xp=390 tree=1.0.0\n')
g.now=g.now+9; p.state(); assert(reads==3)
-- Off a coop save: nothing. Another save has its own file.
local here=g.key
g.key=nil; assert(p.state()=='nosave' and p.of('vitalist')==nil and p.last()==nil and p.add('vitalist',1,'-')==false)
g.key='b'; assert(p.of('vitalist').xp==0)
g.key=here; assert(p.of('vitalist').xp==390)
print('classes progress_test ok')
