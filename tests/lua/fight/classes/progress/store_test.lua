-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/store.lua over fake files: the text of the file and every wrong line; the first format kept
-- beside; a damaged, a held and an absent file, a failed write; a step bought, a skill opened and each refusal; what
-- can be bought; XP up to the day's and the class's limit, the catch-up bonus, a new day, another save. A variant: its
-- word in the file, bought with grade points once, switched, each refusal.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Store=require('fight.classes.progress.store')

-- The file's text.
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
for _,text in ipairs({HEAD,(HEAD:gsub('1%.0','6.15')), -- Every mission of the last tier done.
        (HEAD:gsub('last=%-','last=?')),
        'v2 day=2026-12-14 got=1240 used=34 missions=2.5 last=pay:wt-12\n'
        ..'vitalist earned=20110 xp=1200 heal_pulse=10.10.4.0.0.0 vital_strike=3.0.0.0.0.0 second_wind=0.0.0\n'
        ..'splicer earned=5 xp=5\n',
        'v2 day=2026-12-14 got=0 used=0 missions=6.14 last=buy:sword\nsplicer earned=1000 xp=0 slow_field=0.0.0.0.0.0\n',
        HEAD..'vitalist earned=1 xp=1 heal_pulse=10.0.0.0.0.0:on vital_strike=0.0.0.0.0.0 second_wind=0.0.0:off\n',
        }) do
    assert(Store.text(Store.parse(text))==text,text)
    assert(Store.text(Store.parse((text:gsub('\n','\r\n'))))==text,'a file edited by hand')
end
local s=Store.parse(HEAD..'vitalist earned=9 xp=7 heal_pulse=1.0.0.0.0.0\n')
assert(s.classes.vitalist.earned==9 and s.classes.vitalist.xp==7 and s.classes.vitalist.skills.heal_pulse[1]==1)
assert(s.missions[1]==1 and s.missions[2]==0)
for _,bad in ipairs({'','\n','v1 day=2026-12-14 got=0 last=-\n','v3'..HEAD:sub(3),(HEAD:gsub('2026%-12%-14','today')),
        (HEAD:gsub('got=0 ','')),(HEAD:gsub('used=0 ','')),(HEAD:gsub('used=0','used=-1')),
        (HEAD:gsub('got=0','got=99999999999999999999')),(HEAD:gsub('missions=1%.0 ','')),
        (HEAD:gsub('1%.0','0.0')),(HEAD:gsub('1%.0','7.0')),(HEAD:gsub('1%.0','1.16')),(HEAD:gsub('1%.0','1')),
        (HEAD:gsub('last=%-','last=')),(HEAD:gsub('last=%-','last=wt-1')),' '..HEAD}) do
    assert(Store.parse(bad)==nil,bad)
end
assert(Store.parse(nil)==nil)
for _,bad in ipairs({'what','wizard earned=1 xp=1','vitalist earned=1','vitalist xp=1 earned=1',
        'vitalist earned=x xp=1','vitalist earned=1 xp=-1','vitalist earned=1 xp=99999999999999999999',
        'vitalist earned=1 xp=1\nvitalist earned=1 xp=1',
        'vitalist earned=1 xp=1 sentry=1.0.0.0.0.0','vitalist earned=1 xp=1 what=1.0.0.0.0.0',
        'vitalist earned=1 xp=1 heal_pulse=1.0.0.0.0','vitalist earned=1 xp=1 heal_pulse=1.0.0.0.0.0.0',
        'vitalist earned=1 xp=1 heal_pulse=11.0.0.0.0.0','vitalist earned=1 xp=1 heal_pulse=01.0.0.0.0.0',
        'vitalist earned=1 xp=1 heal_pulse=1..0.0.0.0.0','vitalist earned=1 xp=1 heal_pulse=1.0.0.0.0.0.',
        'vitalist earned=1 xp=1 heal_pulse=-1.0.0.0.0.0','vitalist earned=1 xp=1 heal_pulse=',
        'vitalist earned=1 xp=1 second_wind=0.0.0.0.0.0','vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0 ',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0 x','vitalist earned=1 xp=1 heal_pulse',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0 heal_pulse=0.0.0.0.0.0',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:','vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:ON',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:on:on','vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:x',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0 :on','vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0on'}) do
    assert(Store.parse(HEAD..'tachyon earned=5 xp=5\n'..bad..'\n')==nil,bad)
end

local files,kept,logs,said,g,writes,reads={},{},{},{},{now=0,day='2026-12-14'},0,0
local function new()
    return Store.new({save=function() return g.key end,
        read=function(k) reads=reads+1 if g.held then return nil,true end return files[k] end,
        write=function(k,text) if g.full then return false end writes=writes+1 files[k]=text return true end,
        keep=function(k,text) if g.full then return false end kept[#kept+1]=k..': '..text return true end,
        tier=function() return g.tier end,day=function() return g.day end,clock=function() return g.now end,
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end,
        online_free=function() return g.online end})
end
local function start(text,tier) -- A save of its own with that file.
    g.key,g.tier=(g.key or 'a')..'x',tier
    files[g.key],said,logs,kept,writes,reads=text,{},{},{},0,0
    return new()
end
local function file() return files[g.key] end
local function line(class) return ('\n'..file()):match('\n('..class..' [^\n]*)') end
local function steps(b) return b and table.concat(b,'.') end

-- No file: no XP, the first two skills open with no step, the third and the passive closed. A look writes nothing.
local p=start(nil,1)
assert(p.state()=='open' and p.last()=='?' and select(2,p.last())==g.key)
local v=p.of('vitalist')
assert(v.earned==0 and v.xp==0 and steps(v.skills.heal_pulse)=='0.0.0.0.0.0' and v.skills.second_wind==nil
    and steps(v.skills.vital_strike)=='0.0.0.0.0.0')
assert(steps(p.bought('stasis'))=='0.0.0.0.0.0' and p.bought('slow_field')==nil and p.bought('what')==nil)
assert(p.can('vitalist')==false and writes==0 and reads==1 and #logs==0)

-- The first format: its text goes beside as it is, then a new file starts from zero. Once.
local V1='v1 day=2026-12-14 got=1240 last=pay:wt-12\nvitalist xp=20110 tree=3.2.0\n'
p=start(V1,1)
assert(p.state()=='open' and p.last()=='?' and p.of('vitalist').xp==0 and kept[1]==g.key..': '..V1 and #logs==1)
assert(file()=='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=?\n')
p=new(); assert(p.state()=='open' and #kept==1)
-- The copy was not written: nothing is touched, it is tried again every second, one log line
p=start(V1,1); g.full=true
assert(p.state()=='held' and p.add('vitalist',{xp=5})==false and p.of('vitalist')==nil and file()==V1)
g.now=g.now+1; assert(p.state()=='held' and #kept==0 and #logs==1 and file()==V1)
g.full=nil; assert(p.state()=='held'); g.now=g.now+1
assert(p.state()=='open' and #kept==1 and file():find('^v2 '))

-- A damaged file: never written, read once, logged once. The first two skills of a class work with no step.
local bad=HEAD..'vitalist earned=900 xp=900 heal_pulse=1.0.0.0.0.0\nwhat\n'
p=start(bad,6)
for _=1,3 do g.now=g.now+5; assert(p.state()=='broken' and p.of('vitalist')==nil and p.last()==nil) end
local ok,why,x=p.add('vitalist',{xp=100,last='pay:wt-1'}); assert(ok==false and why=='broken')
ok,why=p.buy('vitalist','heal_pulse',1); assert(ok==false and why=='broken' and p.can('vitalist')==false)
assert(steps(p.bought('heal_pulse'))=='0.0.0.0.0.0' and p.bought('second_wind')==nil)
assert(p.open_price('second_wind')==nil)
assert(file()==bad and writes==0 and reads==1 and #kept==0 and #logs==1 and logs[1]:find('save '..g.key,1,true))
-- A file another program holds: the same, read again every second until it opens
local good=HEAD..'vitalist earned=900 xp=900 heal_pulse=1.0.0.0.0.0\n'
p=start(good,1); g.held=true
assert(p.state()=='held' and p.add('vitalist',{xp=100})==false and p.buy('vitalist','heal_pulse',1)==false and reads==1)
assert(steps(p.bought('heal_pulse'))=='0.0.0.0.0.0')
g.now=g.now+1; assert(p.state()=='held' and reads==2 and #logs==1)
g.held=nil; assert(p.state()=='held'); g.now=g.now+1
assert(p.state()=='open' and steps(p.bought('heal_pulse'))=='1.0.0.0.0.0' and file()==good and writes==0)
g.now=g.now+9; p.state(); assert(reads==3)
-- Off a coop save: nothing. Another save has its own file.
local here=g.key
g.key=nil
assert(p.state()=='nosave' and p.of('vitalist')==nil and p.last()==nil and p.add('vitalist',{xp=1})==false)
ok,why=p.buy('vitalist','heal_pulse',1); assert(ok==false and why=='nosave')
g.key='b'; assert(p.of('vitalist').xp==0)
g.key=here; assert(p.of('vitalist').xp==900)

-- Buying: one call one step, the price goes off, earned stays. Each refusal leaves the file as it was.
p=start(HEAD..'vitalist earned=6000 xp=6000\n',1)
local function refused(id,node,...)
    local before=file()
    local ok,why,x=p.buy('vitalist',id,node)
    assert(ok==false and why==(...) and x==select(2,...) and file()==before,id..': '..tostring(why)..' '..tostring(x))
end
assert(p.can('vitalist') and p.buy('vitalist','heal_pulse',1) and writes==1)
assert(line('vitalist')=='vitalist earned=6000 xp=5500 heal_pulse=1.0.0.0.0.0')
refused('second_wind',1,'closed'); refused('heal_pulse',nil,'open')
refused('sentry',1,'class'); refused('what',1,'class'); refused('heal_pulse',7,'full')
ok,why=p.buy(nil,'what'); assert(ok==false and why=='class')
assert(p.buy('vitalist','heal_pulse',1)); refused('heal_pulse',1,'tier',2) -- Two steps of a node at tier 1.
g.tier=6
for _=3,10 do assert(p.buy('vitalist','heal_pulse',1)) end
assert(line('vitalist')=='vitalist earned=6000 xp=1000 heal_pulse=10.0.0.0.0.0')
g.tier=nil
refused('heal_pulse',1,'full'); refused('heal_pulse',2,'tier',1)
-- Opening needs XP and no tier, with the tier unread too. A step is refused then
g.tier=false
refused('vital_strike',1,'unread')
assert(p.open_price('second_wind')==1000 and p.can('vitalist') and p.buy('vitalist','second_wind'))
assert(line('vitalist')=='vitalist earned=6000 xp=0 heal_pulse=10.0.0.0.0.0 second_wind=0.0.0')
assert(p.open_price('second_wind')==nil and p.can('vitalist')==false)
g.tier=2
refused('second_wind',1,'xp',300); refused('vital_strike',1,'xp',500); refused('heal_pulse',2,'xp',500)
-- The file holds it after a reload
p=new(); assert(steps(p.bought('heal_pulse'))=='10.0.0.0.0.0' and steps(p.bought('second_wind'))=='0.0.0')
-- a closed skill one XP short; with none opened before the first two do not count
p=start(HEAD..'splicer earned=999 xp=999 stasis=0.0.0.0.0.0 shield_breaker=0.0.0.0.0.0\n',nil)
ok,why,x=p.buy('splicer','slow_field'); assert(ok==false and why=='xp' and x==1 and p.open_price('slow_field')==1000)
-- Not written: nothing changed, in memory or in the file
p=start(HEAD..'vitalist earned=6000 xp=6000\n',1); g.full=true
refused('heal_pulse',1,'write'); refused('second_wind',nil,'write')
assert(p.of('vitalist').xp==6000 and steps(p.bought('heal_pulse'))=='0.0.0.0.0.0' and p.bought('second_wind')==nil)
ok,why=p.add('vitalist',{xp=10,last='pay:wt-1'}); assert(ok==false and why=='write' and p.of('vitalist').xp==6000)
assert(p.last()=='-' and #logs==1); g.full=nil
assert(p.buy('vitalist','heal_pulse',1)); g.full=true
refused('heal_pulse',1,'write'); assert(steps(p.bought('heal_pulse'))=='1.0.0.0.0.0' and p.of('vitalist').xp==5500)
g.full=nil
assert(p.add('vitalist',{xp=10,last='pay:wt-1'}) and p.of('vitalist').xp==5510 and p.last()=='pay:wt-1')

-- What can be bought: a step, an opening, nothing at a closed tier, nothing in a full tree.
p=start(HEAD..'tachyon earned=500 xp=500\n',1); assert(p.can('tachyon') and not p.can('vitalist'))
g.tier=nil; assert(not p.can('tachyon')); g.tier=false; assert(not p.can('tachyon'))
p=start(HEAD..'tachyon earned=499 xp=499\n',6); assert(not p.can('tachyon'))
p=start(HEAD..'splicer earned=1000 xp=1000\n',nil); assert(p.can('splicer'))
p=start(HEAD..'tachyon earned=9 xp=99999 counter_window=10.10.10.9.0.9 surge=10.10.10.10.10.0\n',6)
assert(not p.can('tachyon'))
p=start(HEAD..'tachyon earned=9 xp=99999 counter_window=10.10.10.9.0.8 surge=10.10.10.10.10.0\n',6)
assert(p.can('tachyon'))

-- XP and the ledger line in one write. A class with none has no line. With no class only the ledger moves.
p=start(nil,1)
assert(p.add('vitalist',{xp=100,last='pay:wt-1'}) and writes==1)
assert(file()=='v2 day=2026-12-14 got=100 used=0 missions=1.0 last=pay:wt-1\nvitalist earned=100 xp=100\n')
assert(p.add(nil,{xp=500,used=2,missions={2,3},last='pay:wt-2'}))
assert(file()=='v2 day=2026-12-14 got=100 used=0 missions=1.0 last=pay:wt-2\nvitalist earned=100 xp=100\n')
-- Nothing new writes nothing and gives no reason. While the tier cannot be told nothing counts.
ok,why=p.add('vitalist',{xp=0,used=0,missions={1,0},last='pay:wt-2'}); assert(ok==false and why==nil and writes==2)
ok,why=p.add('lancer',{}); assert(ok==false and why==nil and writes==2)
g.tier=false
ok,why=p.add('vitalist',{xp=5,missions={1,3},last='pay:wt-3'}); assert(ok==false and why=='unread' and writes==2)

-- The day's limit at each tier, for all classes together. Said once a day. XP comes again the next day.
for tier,cap in pairs({[0]=2000,3000,4000,5000,6000,7000,8000}) do
    p=start((HEAD:gsub('got=0','got='..cap-100))..'lancer earned=1000 xp=1000\nsplicer earned=1000 xp=1000\n',tier)
    assert(Store.daily(tier)==cap)
    assert(p.add('lancer',{xp=60}) and #said==0 and p.add('splicer',{xp=60}) and not p.add('lancer',{xp=60}))
    assert(p.of('lancer').xp==1060 and p.of('splicer').xp==1040 and table.concat(said,' ')=='day',tier)
    assert(file():find('got='..cap..' ',1,true))
    g.day='2026-12-15'
    assert(p.add('lancer',{used=6,xp=60}) and p.of('lancer').xp==1126)
    assert(file():find('^v2 day=2026%-12%-15 got=66 used=6 '))
    g.day='2026-12-14'
end
assert(Store.daily(nil)==2000)
-- Skills: 200 a day, which count for the day too
p=start(HEAD,1)
assert(p.add('lancer',{used=150}) and p.add('lancer',{used=150}) and not p.add('lancer',{used=2}))
assert(p.of('lancer').xp==200 and file():find(' got=200 used=200 ',1,true))

-- 25,000 unspent XP until tier 6. What is over it is lost and does not count for the day. At 6 there is no limit.
p=start(HEAD..'lancer earned=60000 xp=24900\n',5)
assert(p.add('lancer',{xp=300,last='pay:wt-1'}) and line('lancer')=='lancer earned=60100 xp=25000')
assert(file():find(' got=100 used=0 missions=1.0 last=pay:wt-1\n',1,true))
assert(p.add('lancer',{xp=300,used=2,last='pay:wt-2'}) and file():find(' got=100 used=0 ',1,true))
assert(p.add('lancer',{missions={2,5}}) and line('lancer')=='lancer earned=60100 xp=25000')
assert(file():find(' missions=2.5 ',1,true),'a mission whose XP was lost is paid')
assert(p.buy('lancer','scanner',1) and p.of('lancer').xp==24500)
g.tier=6
assert(p.add('lancer',{xp=700}) and p.of('lancer').xp==25200)
g.tier=5 -- The file of the tier is gone: what it holds stays.
assert(not p.add('lancer',{xp=700}) and p.of('lancer').xp==25200)

-- Catch-up: three times the XP while the class earned less than half of the best one and less than 223,000. The day
-- counts the XP before the bonus.
for _,c in ipairs({{499,1000,3},{500,1000,1},{0,0,1},{0,1,3},{222999,900000,3},{223000,900000,1}}) do
    p=start(HEAD..('mechanist earned=%d xp=0\nvitalist earned=%d xp=0\n'):format(c[2],c[1]),6)
    assert(p.add('vitalist',{xp=10}) and p.of('vitalist').xp==10*c[3] and p.of('vitalist').earned==c[1]+10*c[3],c[1])
    assert(file():find('got=10 ',1,true))
end
-- With the limit the day counts what was kept, rounded up; missions get the bonus too
p=start(HEAD..'mechanist earned=90000 xp=0\nvitalist earned=24990 xp=24990\n',1)
assert(p.add('vitalist',{xp=100}) and p.of('vitalist').xp==25000 and file():find('got=4 ',1,true))
p=start(HEAD..'mechanist earned=90000 xp=0\n',1)
assert(p.add('vitalist',{missions={1,1}}) and p.of('vitalist').xp==1200 and file():find('got=0 ',1,true))
-- A variant. The file names it after the skill's steps; one without the word is not bought. Bought once: a spend that
-- was written before the progress file failed is found spent and not paid again. Refused for another class's skill, a
-- closed one, when bought or not bought, by busy, with no grade points or too few, in a damaged file
s=Store.parse(HEAD..'vitalist earned=1 xp=1 heal_pulse=1.0.0.0.0.0:on vital_strike=0.0.0.0.0.0:off\n')
assert(s.classes.vitalist.skills.heal_pulse.variant==true and s.classes.vitalist.skills.vital_strike.variant==false)
assert(Store.parse(HEAD..'vitalist earned=1 xp=1 heal_pulse=1.0.0.0.0.0\n').classes.vitalist.skills.heal_pulse.variant==nil)
local wallet={points=0,spent={},spends=0}
local busy
local function shop()
    return Store.new({save=function() return g.key end,read=function(k) return files[k] end,
        write=function(k,text) if g.full then return false end files[k]=text return true end,
        keep=function() return true end,tier=function() return 1 end,day=function() return g.day end,
        clock=function() return g.now end,say=function() end,log=function(m) logs[#logs+1]=m end,
        grades=function() return {have=function() if not wallet.off then return wallet.points end end,spend=function(key,n)
            wallet.spends=wallet.spends+1
            if wallet.spent[key] then return false,'already spent' end
            if wallet.points<n then return false,'too few' end
            wallet.points,wallet.spent[key]=wallet.points-n,n
            return true
        end} end,
        busy=function() return busy end})
end
g.key='v'
files.v=HEAD..'vitalist earned=1 xp=1\n'
p=shop()
assert(select(2,p.variant('vitalist','sentry','buy'))=='class' and select(2,p.variant(nil,'heal_pulse','buy'))=='class')
assert(select(2,p.variant('vitalist','second_wind','buy'))=='closed')
assert(select(2,p.variant('vitalist','heal_pulse','on'))=='unbought')
local ok,why,n=p.variant('vitalist','heal_pulse','buy')
assert(not ok and why=='points' and n==60 and wallet.spends==1)
wallet.off=true
assert(select(2,p.variant('vitalist','heal_pulse','buy'))=='grades' and wallet.spends==1)
wallet.off,wallet.points,busy=nil,200,'fight'
assert(select(2,p.variant('vitalist','heal_pulse','buy'))=='fight' and wallet.spends==1)
busy,g.full=nil,true
ok,why=p.variant('vitalist','heal_pulse','buy')
assert(not ok and why=='write' and wallet.points==140 and p.bought('heal_pulse').variant==nil)
g.full=false
assert(p.variant('vitalist','heal_pulse','buy') and wallet.points==140 and p.bought('heal_pulse').variant==true)
assert(files.v==HEAD..'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:on\n',files.v)
assert(select(2,p.variant('vitalist','heal_pulse','buy'))=='bought')
assert(p.variant('vitalist','heal_pulse','on') and wallet.spends==3,'on when on: nothing asked')
busy='wait'
assert(select(2,p.variant('vitalist','heal_pulse','off'))=='wait')
busy=nil
assert(p.variant('vitalist','heal_pulse','off') and p.bought('heal_pulse').variant==false)
assert(files.v==HEAD..'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0:off\n',files.v)
assert(p.of('vitalist').skills.heal_pulse.variant==false and p.buy('vitalist','heal_pulse',1)==false)
-- A step bought keeps the variant's word. Another class's variant at the same time
files.v=HEAD..'vitalist earned=900 xp=900 heal_pulse=0.0.0.0.0.0:on\nlancer earned=1 xp=1\n'
p=shop()
assert(p.buy('vitalist','heal_pulse',1) and files.v:find(' heal_pulse=1.0.0.0.0.0:on\n',1,true),files.v)
assert(p.variant('lancer','long_shot','buy') and wallet.points==80)
assert(files.v:find('\nlancer earned=1 xp=1 long_shot=0.0.0.0.0.0:on\n',1,true),files.v)
files.v='what'
p=shop()
assert(select(2,p.variant('vitalist','heal_pulse','off'))=='broken' and files.v=='what')
-- A respec: resets in the file, the price paid once through pay(key, amount), the XP back, the tree cleared
local RS=HEAD..'vitalist earned=20110 xp=20110 resets=2 heal_pulse=0.0.0.0.0.0:on\n'
assert(Store.text(Store.parse(RS))==RS and Store.parse(RS).classes.vitalist.resets==2)
local KS=HEAD..'vitalist earned=9 xp=9 resets=1 kept=second_wind heal_pulse=0.0.0.0.0.0:on\n'
assert(Store.text(Store.parse(KS))==KS and Store.parse(KS).classes.vitalist.kept.second_wind==true)
assert(Store.parse(HEAD..'vitalist earned=9 xp=9 kept=long_shot\n')==nil,'a skill of another class')
assert(Store.parse(HEAD..'vitalist earned=1 xp=1\n').classes.vitalist.resets==0)
assert(Store.text(Store.parse(HEAD..'vitalist earned=0 xp=0 resets=1\n'))==HEAD..'vitalist earned=0 xp=0 resets=1\n')
for _,bad in ipairs({'vitalist earned=1 xp=1 resets=','vitalist earned=1 xp=1 resets=x',
        'vitalist earned=1 xp=1 heal_pulse=0.0.0.0.0.0 resets=1','vitalist earned=1 xp=1 resets=1 resets=1'}) do
    assert(Store.parse(HEAD..bad..'\n')==nil,bad)
end
local paid={}
local ledger={} -- As SP's ledger: a key spent once, then already bought.
local pay_answer=nil
local function pay(key,amount)
    paid[#paid+1]=key..' '..amount
    if pay_answer then return table.unpack(pay_answer) end
    if ledger[key] then return 500,'already bought' end
    ledger[key]=true
    return 500
end
local TREE=HEAD..'vitalist earned=6000 xp=1250 heal_pulse=10.0.0.0.0.0:on second_wind=1.0.0:off\n'
    ..'lancer earned=40 xp=10 long_shot=0.0.0.0.0.0\n'
p=start(TREE,1)
local price,spent=p.respec_price('vitalist')
assert(price==100+math.ceil(4750/256) and spent==4750,tostring(price))
ok,why,n=p.respec('vitalist',pay)
assert(ok==true and why==price and n==4750 and #paid==1 and paid[1]=='class-respec-vitalist-1 '..price,paid[1])
assert(line('vitalist')=='vitalist earned=6000 xp=6000 resets=1 kept=second_wind heal_pulse=0.0.0.0.0.0:on',
    line('vitalist'))
assert(line('lancer')=='lancer earned=40 xp=10 long_shot=0.0.0.0.0.0','another class is untouched')
v=p.of('vitalist')
assert(v.xp==6000 and v.skills.second_wind==nil and steps(v.skills.heal_pulse)=='0.0.0.0.0.0')
assert(logs[#logs]:find('vitalist respec: 4750 XP back for '..price..' Beta Seeds, key class-respec-vitalist-1',1,true))
-- Nothing left to clear: refused, nothing paid
ok,why=p.respec('vitalist',pay)
assert(ok==false and why=='nothing' and #paid==1 and p.respec_price('vitalist')==nil)
-- A step bought later keeps resets; the next respec has the next key
assert(p.buy('vitalist','heal_pulse',1))
assert(line('vitalist')=='vitalist earned=6000 xp=5500 resets=1 kept=second_wind heal_pulse=1.0.0.0.0.0:on',line('vitalist'))
assert(p.respec('vitalist',pay) and paid[2]=='class-respec-vitalist-2 102',paid[2])
assert(line('vitalist')=='vitalist earned=6000 xp=6000 resets=2 kept=second_wind heal_pulse=0.0.0.0.0.0:on')
-- pay refuses: the file stays, its why and number come back
p=start(TREE,1); paid={}
pay_answer={false,'seeds',40}
local before=file()
ok,why,n=p.respec('vitalist',pay)
assert(ok==false and why=='seeds' and n==40 and file()==before)
pay_answer=nil
-- The write fails after pay: the next try pays with the same key (already bought) and then writes
ledger={}; paid={}
g.full=true
ok,why=p.respec('vitalist',pay)
assert(ok==false and why=='write' and file()==before and #paid==1)
g.full=nil
assert(p.respec('vitalist',pay) and #paid==2 and paid[2]==paid[1] and paid[2]:find('class-respec-vitalist-1 ',1,true))
assert(line('vitalist'):find('^vitalist earned=6000 xp=6000 resets=1 '))
-- No save: the state
g.key=nil
ok,why=p.respec('vitalist',pay); assert(ok==false and why=='nosave' and p.respec_price('vitalist')==nil)
-- A variant is bought once: second_wind, closed by a respec, has its variant again, off, once reopened; kept empties
p=start(TREE,1); ledger={}; paid={}
assert(p.respec('vitalist',pay))
assert(p.buy('vitalist','second_wind'))
assert(p.of('vitalist').skills.second_wind.variant==false and not line('vitalist'):find('kept=',1,true),line('vitalist'))
-- Online under 5,000 XP spent: free, pay() never called, resets still goes up; 5,000 or more pays.
p=start(TREE,1); g.online=true
price,spent=p.respec_price('vitalist')
assert(price==0 and spent==4750,tostring(price))
ok,why,n=p.respec('vitalist',function() error('a free respec pays nothing') end)
assert(ok==true and why==0 and n==4750)
assert(line('vitalist'):find('^vitalist earned=6000 xp=6000 resets=1 '),line('vitalist'))
p=start(HEAD..'vitalist earned=6000 xp=1000 heal_pulse=10.0.0.0.0.0:on\n',1); paid={}; ledger={}
assert(p.respec_price('vitalist')==120 and p.respec('vitalist',pay) and paid[1]=='class-respec-vitalist-1 120',paid[1])
g.online=nil
print('classes store_test ok')
