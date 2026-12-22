-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/xp.lua over store.lua and a fake ledger: the XP of each key form and of the boss's tier
-- against the player's; each line counted once, over a reload and a failed write too; old lines, a pending one, a
-- dropped one whose key comes again, a last line that is gone, an empty or unread ledger; skill XP; the class, the
-- save; story missions; the notice that a step can be bought, once. Then the XP of story missions and the skill XP of a
-- day in store.lua itself.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Xp=require('fight.classes.progress.xp')
local Store=require('fight.classes.progress.store')
local function pay(key,amount,state) return {kind='pay',key=key,amount=amount or 0,state=state or 'done'} end

-- Each key form.
for _,c in ipairs({{'raidzW3t1@2026-12-14#1765650000',100,1},{'raidzG3t6@2026-12-14#1765650000',600,6},
        {'raid4@2026-12-14#76561198000000001-0-1765650000-2',400,5},{'wt-12',50},{'7656119-0-1765650000-3',50},
        {'raidback4#1765650000',0},{'raidwarp4#1765650000',0},{'tour-lily',0},{'wt-x',0},{'raidzW1t9@x',0},
        {'what',0}}) do
    local got=Xp.line(pay(c[1],5),c[3])
    assert(got==c[2],c[1]..': '..got)
end
for _,kind in ipairs({'buy','spend'}) do
    for _,key in ipairs({'wt-1','raid4@2026-12-14#1','raidzW3t1@2026-12-14#1','class-respec-vitalist-1'}) do
        assert(Xp.line({kind=kind,key=key,amount=5,state='done'},6)==0)
    end
end
-- A raid kill: 100 x the lower tier, at least 1 and 1 while closed; 20 % from two tiers under the player's; a kill
-- past the seeds' cap, paid 0, too.
for _,c in ipairs({{1,false,100},{6,false,100},{1,0,100},{6,0,100},{1,1,100},{5,1,100},{1,2,100},{1,3,20},{2,4,40},
        {3,4,300},{4,4,400},{5,6,500},{4,6,80},{6,6,600}}) do
    local boss,tier,xp=c[1],c[2] or nil,c[3]
    for _,key in ipairs({'raidzW1t'..boss..'@2026-12-14#1','raid'..boss..'@2026-12-14#1'}) do
        assert(Xp.line(pay(key,0),tier)==xp,key..' at '..tostring(tier))
    end
end

local files,g,ledger,logs,writes,told={},{key='a',class='lancer',now=0,day='2026-12-14'},nil,{},0,0
local x,p
local function reload()
    p=Store.new({save=function() return g.key end,keep=function() return true end,
        read=function(k) if g.held then return nil,true end return files[k] end,
        write=function(k,text) if g.full then return false end writes=writes+1 files[k]=text return true end,
        tier=function() return g.tier end,day=function() return g.day end,clock=function() return g.now end,
        say=function() end,log=function(m) logs[#logs+1]=m end})
    x=Xp.new({store=p,class=function() return g.class end,done=function() return g.done end,
        say=function() told=told+1 end,
        ledger=function() g.asked=(g.asked or 0)+1 return ledger end,tier=function() return g.tier end,
        fighting=function() return g.fight==true end,clock=function() return g.now end,
        log=function(m) logs[#logs+1]=m end})
end
local function pass(s) g.now=g.now+(s or 10) x.tick() end
local function xp(id) return p.of(id or g.class).xp end
local function add(...) ledger[#ledger+1]=pay(...) end
local V2='v2 day=2026-12-14 got=%d used=%d missions=%s last=%s\n'
reload()
g.tier=6

-- The first read: old kills give nothing, the newest line is the last one. Not written while the ledger is not read.
ledger=false; pass(); assert(files.a==nil)
ledger={pay('raidzW1t6@2026-12-01#1',60),pay('wt-1',50)}
pass(); assert(files.a==V2:format(0,0,'1.0','pay:wt-1') and #logs==0)
-- A new line counts once, over passes and a reload; nothing new writes nothing; a read every 10 s
add('wt-2',5); pass(); assert(xp()==50)
writes,g.asked=0,0; pass(9.9); assert(g.asked==0); pass(0.1); assert(g.asked==1); pass(0.25); assert(g.asked==1)
pass(); reload(); pass(); assert(xp()==50 and writes==0)
add('wt-3',1); add('raidzW1t5@2026-12-14#2',0); pass(); assert(xp()==560 and p.last()=='pay:raidzW1t5@2026-12-14#2')
-- A failed write counts nothing; the next pass counts it once
add('wt-4',2); g.full=true; pass(); assert(xp()==560); g.full=nil; pass(); pass(); assert(xp()==580)
-- A pending line stops the read until it is settled, the lines after it too
add('wt-5',3,'pending'); add('wt-6',4); pass(); assert(xp()==580 and p.last()=='pay:wt-4')
ledger[#ledger-1].state='done'; pass(); assert(xp()==650 and p.last()=='pay:wt-6')
-- A dropped line gives nothing. Its key paid later counts, once.
add('raidzW2t6@2026-12-14#3',60,'dropped'); pass(); assert(xp()==650 and p.last()=='pay:wt-6')
add('raidzW2t6@2026-12-14#3',60); pass(); pass(); reload(); pass(); assert(xp()==1250)
-- An unclear line may have paid: it counts as done
add('wt-7',1,'unclear'); pass(); pass(); assert(xp()==1260)
-- A line of no worth moves the last one on
ledger[#ledger+1]={kind='buy',key='sword',amount=15,state='done'}; pass(); assert(xp()==1260 and p.last()=='buy:sword')
-- The ledger is away for a moment (no file, or not read): nothing is counted twice when it is back
local all=ledger
for _,gone in ipairs({{},false}) do
    ledger=gone; pass(); ledger=all; pass(); assert(xp()==1260 and p.last()=='buy:sword')
end
-- The last line is gone: nothing counts, the newest settled line is the last, one log line
logs={}; ledger={pay('wt-200',50),pay('wt-201',50),pay('wt-202',50,'pending')}
pass(); assert(xp()==1260 and p.last()=='pay:wt-201' and #logs==1 and logs[1]:find('buy:sword',1,true))
ledger[3].state='done'; pass(); pass(); assert(xp()==1760 and #logs==1)

-- The class chosen when the line is read gets it, three times over while it earned less than half of the best one's.
-- With none the line gives nothing.
g.class='tachyon'; add('wt-203',1); pass(); assert(p.of('lancer').xp==1760 and xp()==30)
g.class=nil; add('wt-204',50); pass(); g.class='lancer'; pass()
assert(p.of('lancer').xp==1760 and p.last()=='pay:wt-204')
-- The tier's file cannot be read: the line waits. Closed: a kill counts as tier 1 and the day holds 2,000 XP
g.tier=false; add('raidzW1t6@2026-12-14#9',60); pass(); assert(p.last()=='pay:wt-204'); g.tier=6
pass(); assert(xp()==2360)
g.tier,g.day=nil,'2026-12-15'
add('raidzW1t6@2026-12-14#10',60); pass(); assert(xp()==2460)
add('wt-205',500); pass(); assert(xp()==4360)

-- Skills: 2 XP a use, in a fight only; with the next counted line, else at most every 30 s
g.tier,g.day=0,'2026-12-16'
local was=xp()
local function gained() local n=xp()-was was=xp() return n end
x.used(); pass(40); assert(gained()==0); g.fight=true
x.used(); x.used(); writes=0; pass(); assert(writes==1 and gained()==4)
x.used(); pass(); pass(); assert(writes==1); pass(); assert(writes==2 and gained()==2)
x.used(); add('wt-206',1); pass(); assert(writes==3 and gained()==12)
-- they wait over a failed write and need no ledger
x.used(); g.full=true; pass(40); g.full=nil; ledger=false; pass(); assert(gained()==2)
-- past the 200 of a day they are gone, not kept for the next day
for _=1,120 do x.used() end
pass(40); assert(gained()==200-10); x.used(); pass(40); g.day='2026-12-17'; pass(40); assert(gained()==0)
-- those of another save are not this one's; a save whose ledger was never read stays so
x.used(); g.key='b'; pass(40); assert(files.b==nil)
x.used(); pass(40)
assert(files.b=='v2 day=2026-12-17 got=2 used=2 missions=1.0 last=?\nlancer earned=2 xp=2\n',files.b)
ledger={pay('wt-1',50)}; logs={}; pass(); assert(xp()==2 and p.last()=='pay:wt-1' and #logs==0)
-- a ledger that was empty at the first read: every line after it counts
g.key,ledger='c',{}; pass(); assert(files.c=='v2 day=2026-12-17 got=0 used=0 missions=1.0 last=-\n')
add('wt-1',1); pass(); assert(xp()==10)
-- a progress file that cannot be read: its last line stays and the missed ones count afterwards
g.key,files.d,g.held='d',V2:format(0,0,'1.0','pay:wt-1'),true
add('wt-2',1); pass(); g.held=nil; pass(); assert(xp()==10 and p.last()=='pay:wt-2')
-- Story missions done at the tier: in the next pass, with no ledger line; closed or not told they wait
writes=0
g.tier,g.done=nil,nil; pass(); g.tier,g.done=false,3; pass(); assert(writes==0 and xp()==10)
g.tier,g.done=1,3; pass(); assert(xp()==1210 and writes==1); pass(); assert(writes==1)
-- with no class they wait for one
g.class,g.done=nil,5; pass(); g.class='lancer'; pass(); assert(xp()==2010)
-- one with a ledger line and a skill used is one write
add('wt-3',1); x.used(); g.done=6; pass(40); assert(xp()==2422 and writes==3,xp())
-- The notice. The first answer says nothing: after a load, for another save, for another class
assert(told==2,'save a at 560 XP, save d at 1,210')
told=0; reload(); pass(); pass(); assert(told==0,'a step can be bought since before')
files.e=V2:format(0,0,'1.0','-')..'lancer earned=490 xp=490\ntachyon earned=490 xp=490\n'
g.key,g.done,ledger='e',0,{}; pass(); pass(); assert(told==0)
add('wt-1',1); pass(); assert(xp()==500 and told==1); pass(); pass(); assert(told==1,'once')
g.class='tachyon'; pass(); add('wt-2',1); g.class='lancer'; pass(); assert(told==1)
-- A step bought, then enough again
assert(p.buy('lancer','scanner',1)); pass(); add('wt-3',50); pass(); assert(told==2)
-- Through the tier alone: every step of the open nodes bought
files.f=V2:format(0,0,'1.0','-')..'lancer earned=15000 xp=5000 scanner=10.0.0.0.0.0 long_shot=10.0.0.0.0.0\n'
g.key='f'; pass(); pass(); assert(told==2)
g.tier=false; pass(); g.tier=1; pass(); assert(told==2,'a tier that cannot be told changes nothing')
g.tier=2; pass(); pass(); assert(told==3)
g.tier=false; pass(); g.tier=2; pass(); assert(told==3)
-- Skill XP goes to the class that used the skill: over a change of class, a failed write and a tier that cannot be
-- told. It is in the file first, so the other class gets the catch-up bonus.
files.g=V2:format(0,0,'2.0','-')
g.key,g.class,g.done,ledger='g','lancer',0,{}; pass(40)
x.used(); x.used(); g.class,g.full='tachyon',true; pass(); x.used(); g.full=nil
g.tier=false; pass(); g.tier=2; pass(40)
assert(xp('lancer')==4 and xp('tachyon')==6,xp('lancer')..' '..xp('tachyon'))
-- also with no class chosen since. One used with none is nobody's
g.class='lancer'; x.used(); g.class=nil; x.used(); pass(40); g.class='tachyon'; pass(40)
assert(xp('lancer')==6 and xp('tachyon')==6)
g.class='lancer'
g.fight,g.done=false,nil
-- off a coop save the ledger is not read
g.key,g.asked=nil,0; x.used(); pass(); assert(g.asked==0)
-- Story missions: 400 x tier each, once for each mission and tier, also those of the tiers passed since.
-- A tier has 13. A tier passed since pays 11 at most: it rose after 11 clears. A paid count of 14 (a file from when a
-- tier had 14) is all of them.
for _,c in ipairs({{2,5,2,7,1600},{1,12,2,0,0},{1,12,3,2,8800+2400},{1,0,1,3,1200},{1,0,2,5,4400+4000},
        {1,11,2,0,0},{1,10,2,0,400},{1,12,2,3,2400},
        {1,0,1,0,0},{1,13,2,0,0},{1,14,2,0,0},{1,14,2,3,2400},{1,14,1,13,0},{3,4,1,0,0},{3,4,1,5,0},{3,4,3,4,0},
        {3,4,3,3,0},{3,4,3,5,1200},{6,0,6,13,31200},{1,3,nil,5,0},{1,3,false,5,0},{1,3,0,5,0}}) do
    local got=Xp.missions({c[1],c[2]},c[3],c[4])
    assert(got==c[5],('%d.%d to %s.%d: %d'):format(c[1],c[2],tostring(c[3]),c[4],got))
end
local saved,st
local function begin(text)
    saved,writes=text,0
    st=Store.new({save=function() return 'a' end,read=function() return saved end,
        write=function(_,text) writes=writes+1 saved=text return true end,keep=function() return true end,
        tier=function() return g.tier end,day=function() return g.day end,clock=function() return 0 end,
        say=function() end,log=function() end})
end
local function play(class,tier,done) -- One pass with the game there. The XP it gave.
    g.tier=tier
    local was=st.of('lancer').xp
    st.add(class,{missions={tier,done}})
    return st.of('lancer').xp-was
end
local function mark() return saved and saved:match(' missions=(%S+) ') end
V2='v2 day=2026-12-14 got=0 used=0 missions=%s last=-\n'
begin(nil); assert(play('lancer',1,3)==1200 and mark()=='1.3' and play('lancer',1,3)==0 and writes==1)
assert(play('lancer',1,4)==400 and mark()=='1.4' and saved:find(' got=0 ',1,true),'the day does not count them')
begin(nil); assert(play('lancer',2,5)==8400 and mark()=='2.5')
-- tier 1 rose after 11 clears: its third finale was never played and pays nothing
begin(V2:format('1.12')); assert(play('lancer',2,0)==0 and mark()=='1.12' and play('lancer',2,1)==800 and mark()=='2.1')
-- no class: the XP waits for one and comes once
begin(nil)
for done=1,3 do assert(play(nil,1,done)==0) end
assert(writes==0 and play('lancer',1,3)==1200 and play('lancer',1,3)==0)
-- an Escalation file that started again pays nothing until it passes the mark
begin(V2:format('3.4'))
assert(play('lancer',1,0)==0 and play('lancer',1,5)==0 and play('lancer',3,4)==0 and writes==0)
assert(play('lancer',3,5)==1200 and mark()=='3.5')
-- closed, or not told
begin(V2:format('1.0'))
assert(play('lancer',nil,3)==0 and play('lancer',false,3)==0 and play(nil,1,3)==0 and writes==0)
-- Skills used: 200 XP a day, whichever class
g.tier=1
for _=1,150 do st.add('lancer',{used=Xp.TOOL}) end
assert(st.of('lancer').xp==200)
st.add('tachyon',{used=Xp.TOOL}); assert(st.of('tachyon').xp==0)
print('classes xp_test ok')
