-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/tiers.lua: on, off and held by the rules of the design's 5.5, the tiers set group, the kill intake by
-- run id and seq, the 30 s batches and the notices. Fake status lines, a fake sp_world and in-memory files; neutral
-- numbers and names only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Tiers=require('fight.tiers.tiers')

local LINES={
    tiers={{tier=1,hp=0.5,atk=0.25,effects={},name='T one'},{tier=2,hp=1,atk=0.5,effects={7},name='T two'},
        {tier=3,hp=2,atk=1,effects={7,8,9},name='T three'}},
    bosses={{tier=1,hp=0.5,atk=0.5,effects={},name='B one'},{tier=2,hp=1,atk=1,effects={5},name='B two'}},
}
local SLOT='slot=coop index=2\nmod=x steamid=42\n'

-- A world with: s.status (the status text), s.mode, s.off, s.open (SP's highest open tier), s.busy (sp_world's why),
-- s.run (another module's run why), s.base (the save's difficulty tier, nil with none), s.online (o.run()'s), s.lines
-- (false: none; a table: these lines), s.tiers_list (SP's tier lines),
-- s.fail (a path whose read fails with code 5); asks in s.asks; notices in s.told; files in s.files.
local function world(status)
    local s={status=status or SLOT..'tiers=off why=none run=5 seen=0 raised=0 kept=0 tk=-\n',mode='none',
        off=false,open=2,asks={},told={},files={},t=100,now=1000000,paid={},total=0,painted={},stops=0,sent={},
        inbox={},logs={}}
    s.world={
        installed=function() return s.installed~=false end,
        lines=function() if s.lines==false then return nil,'no world lines' end return s.lines or LINES end,
        tiers=function()
            if s.tiers_list then return s.tiers_list end
            local out={}
            for t=1,3 do out[t]={tier=t,open=t<=s.open,stage=1,name='S'..t} end
            return out
        end,
        busy=function() return s.busy end,
        pay=function(key,amount)
            if s.busy then return nil,s.busy end
            if s.paid[key] then return nil,'already paid' end
            s.paid[key]=amount
            s.total=s.total+amount
            return s.total
        end,
    }
    s.tiers=Tiers.new({
        status=function() return s.status end,
        ask=function(line)
            if s.refuse then return false,s.refuse end
            s.asks[#s.asks+1]=line
            return true
        end,
        world=s.world,
        runs={function() return s.run end},
        base=function() return s.base end,
        run=function() return s.online end,
        mode=function() return s.mode end,
        pair=function() return s.pair==true end,
        host=function() return s.host end,
        send=function(text) s.sent[#s.sent+1]=text return true end,
        take=function() local l=s.inbox s.inbox={} return l end,
        off=function() return s.off end,
        files={
            read=function(p)
                if p==s.fail then return nil,'denied',5 end
                if s.files[p]==nil then return nil,'none',2 end
                return s.files[p]
            end,
            write=function(p,text) s.files[p]=text return true end,
            remove=function(p) s.files[p]=nil return true end,
            rename=function(a,b) s.files[b]=s.files[a] s.files[a]=nil return true end,
        },
        folder='F',
        tell=function(build)
            s.told[#s.told+1]=build({tiers={paid='+%d seeds, %d in all (%s)',cap='cap reached'}})
        end,
        log=function(m) s.logs[#s.logs+1]=m end,
        paused=function() return s.paused==true end,
        clock=function() return s.t end,
        now=function() return s.now end,
        paint={tick=function(state,list,bodies) s.painted[#s.painted+1]={state=state,list=list,bodies=bodies} end,
            stop=function() s.stops=s.stops+1 end,records=function() return {{address=1,tier=1}} end},
        traits={tick=function(r,d) s.traited=(s.traited or 0)+1 s.records,s.died=r,d end,
            stop=function() s.trait_stops=(s.trait_stops or 0)+1 end},
    })
    return s
end
-- The lines go one a pass: a tick here is 16 passes, enough for a whole group (at most 16 lines).
local function tick(s) for _=1,16 do s.tiers.tick() end end
local FILE='F\\sbo-tiers-42-2.txt'
local function asks(s) local a=s.asks s.asks={} return table.concat(a,'\n') end
-- The group of a native run: solo, the seed comes from that run, so the rolls change at each game launch. near: the
-- pair is linked, so the seed line says near (a kill within 50 m of EVE pays her too). session: the host or a guest of
-- a Coop session, so `tiers force 0` follows the seed.
local function group_for(run,near,session)
    return (table.concat({'tiers seed SEED','tiers set 1 0.5 0.25 0 0 0','tiers set 2 1 0.5 7 0 0',
        'tiers set 3 2 1 7 8 9','tiers set 7 0.5 0.5 0 0 0','tiers set 8 1 1 5 0 0','tiers on'},'\n')
        :gsub('SEED',tostring(Tiers.seed_of(tostring(run)))..(near and ' near' or '')..
            (session and '\ntiers force 0' or '')))
end
local GROUP=group_for(5)
assert(Tiers.seed_of('5')~=0 and Tiers.seed_of('5')~=Tiers.seed_of('6'))

-- without SP: tiers off once, no journal file written
local s=world()
s.installed=false
tick(s)
assert(asks(s)=='tiers off' and next(s.files)==nil)
-- default on: a save with no file sends the full group once; set(false) writes on=0 and sends tiers off once
s=world()
tick(s)
assert(asks(s)==GROUP)
tick(s)
assert(asks(s)=='')
assert(s.tiers.state().want=='on' and s.tiers.state().save==true and s.tiers.state().open==0)
assert(s.tiers.set(false))
assert(s.files[FILE]:find('\non=0\n') and s.tiers.state().save==false)
tick(s)
assert(asks(s)=='tiers off')
tick(s)
assert(asks(s)=='')
assert(s.tiers.state().want=='off')

-- the setting on: the full group, boss lines only up to SP's highest open tier, then tiers on; once
assert(s.tiers.set(true))
assert(s.files[FILE]:find('\non=1\n') and s.tiers.state().save==true)
tick(s)
assert(asks(s)==GROUP,s.asks)
tick(s)
assert(asks(s)=='')

-- SP opens tier 3 but has no wboss line 3: the same group, nothing sent
s.open=3
tick(s)
assert(asks(s)=='')
-- the lines change (only tier 1 open): the group again without boss line 8, with no tiers off before it (the native
-- part takes the whole group at tiers on, so a resend leaves no time off)
s.open=1
tick(s)
local a=asks(s)
assert(a:find('tiers set 7 0.5',1,true) and not a:find('tiers set 8',1,true) and a:match('^tiers seed %d+\n.*tiers on$')
    and not a:find('tiers off',1,true))

-- no open tier: no boss line
s.open=0
tick(s)
a=asks(s)
assert(a:find('tiers set 3',1,true) and not a:find('tiers set 7',1,true))
s.open=2
tick(s)
assert(asks(s)==GROUP)

-- a DLL restart (a new run id, a new game launch): the group again, with that run's seed
s.status=SLOT..'tiers=on why=none run=6 seen=0 raised=0 kept=0 tk=-\n'
tick(s)
GROUP=group_for(6)
assert(asks(s)==GROUP and not GROUP:find('tiers seed 0',1,true))

-- each rule of 5.5 turns it off; it comes back on with the group
local function off_by(set,unset,why)
    set()
    tick(s)
    assert(asks(s)=='tiers off','not off by '..why)
    assert(s.tiers.state().want=='off' and s.tiers.state().why==why,tostring(s.tiers.state().why)..' vs '..why)
    unset()
    tick(s)
    assert(asks(s)==GROUP,'not back after '..why)
end
off_by(function() s.installed=false end,function() s.installed=nil end,'Survival Protocol is not installed')
off_by(function() s.lines=false end,function() s.lines=nil end,'no world lines')
assert(Tiers.seed_of(nil)==0 and Tiers.seed_of('')==0)
off_by(function() s.busy='trip' end,function() s.busy=nil end,'trip')
off_by(function() s.run='a run' end,function() s.run=nil end,'a run')
off_by(function() assert(s.tiers.set(false)) end,function() assert(s.tiers.set(true)) end,'off on this save')
local status=s.status
off_by(function() s.status='slot=main index=0\nmod=x steamid=42\n'..status:match('tiers=[^\n]*\n') end,
    function() s.status=status end,'not a coop save')

-- sbo off: nothing more is sent, the setting is refused
s.off=true
tick(s)
assert(asks(s)=='')
local ok,why=s.tiers.set(false)
assert(not ok and why:find('sbo off'),why)
s.off=false

-- the setting is refused off a coop save and without SP's world lines; the file stays as it was
s.status='slot=main index=0\nmod=x steamid=42\n'..status:match('tiers=[^\n]*\n')
ok,why=s.tiers.set(false)
assert(not ok and why:find('coop save'),why)
s.status=status
s.lines=false
ok,why=s.tiers.set(false)
assert(not ok and why=='no world lines',why)
s.lines=nil
assert(s.files[FILE]:find('\non=1\n'))

-- a faulted or missing native line: nothing is sent
-- (run 7 would send the group again if a faulted line counted)
s.status=SLOT..'tiers=faulted why=fault run=7 seen=0 raised=0 kept=0 tk=-\n'
tick(s)
assert(asks(s)=='' and s.tiers.state().native=='faulted')
s.status=SLOT
tick(s)
assert(asks(s)=='' and s.tiers.state().native==nil)

-- held: the DLL's word and why are reported, the setting stays on
s.status=SLOT..'tiers=held why=zone run=6 seen=3 elig=2 tiered=1 raised=1 kept=1 tk=-\n'
tick(s)
assert(s.tiers.state().native=='held' and s.tiers.state().held=='zone' and s.tiers.state().want=='on')
assert(s.tiers.line():match('^tiers: held zone save on, seen 3 eligible 2 tiered 1 raised 1 kills 0, respawn seeds 0/50 this hour$'),
    s.tiers.line())

-- tw=: the way to the nearest raised enemies, nearest first, as the native part orders them
s.status=SLOT..'tiers=on why=none run=6 seen=3 raised=2 kept=2 tk=- tw=1.0.12.0.3;3.1.40.-5.12\n'
tick(s)
assert(s.tiers.line():match("; nearest raised: tier 1 12 m at 3 o'clock; boss tier 3 40 m at 12 o'clock, 5 m down$"),
    s.tiers.line())
-- near: the highest tier among those within the metres, 0 with none
assert(s.tiers.near(40)==3 and s.tiers.near(39)==1 and s.tiers.near(12)==1 and s.tiers.near(11)==0)
s.status=SLOT..'tiers=on why=none run=6 seen=3 raised=2 kept=2 tk=- tw=2.0.7.4.9\n'
tick(s)
assert(s.tiers.line():match("; nearest raised: tier 2 7 m at 9 o'clock, 4 m up$"),s.tiers.line())
s.status=SLOT..'tiers=on why=none run=6 seen=3 raised=2 kept=2 tk=- tw=-\n'
tick(s)
assert(not s.tiers.line():find('nearest',1,true),s.tiers.line())
assert(s.tiers.near(1000)==0)

-- a refused ask is sent again at the next tick
GROUP=group_for(5)
s=world()
assert(s.tiers.set(true))
s.refuse='no link'
tick(s)
assert(asks(s)=='')
s.refuse=nil
tick(s)
assert(asks(s)==GROUP)
-- one line a pass, the group in order; a refusal mid-group logged once, then the same line again
local keep_s=s
s=world()
local logs={}
s.tiers=Tiers.new({status=function() return s.status end,
    ask=function(line) if s.refuse then return false,s.refuse end s.asks[#s.asks+1]=line return true end,
    world=s.world,runs={},mode=function() return s.mode end,off=function() return false end,
    files={read=function() return 'version=1\non=1\ntook=5|0\nnext=1\n' end,write=function() return true end,
        remove=function() return true end,rename=function() return true end},
    folder='F',tell=function() end,log=function(m) logs[#logs+1]=m end,clock=function() return s.t end,
    now=function() return s.now end})
local want={}
for l in GROUP:gmatch('[^\n]+') do want[#want+1]=l end
s.tiers.tick() s.tiers.tick()
assert(asks(s)==want[1]..'\n'..want[2])
s.refuse='no link'
s.tiers.tick() s.tiers.tick()
assert(asks(s)=='' and #logs==1 and logs[1]:find(want[3],1,true),#logs)
s.refuse=nil
for _=3,#want do s.tiers.tick() end
assert(asks(s)==table.concat(want,'\n',3))
s.tiers.tick()
assert(asks(s)=='')
s=keep_s

-- kill intake by run id and seq: each event taken once, also over a Lua reload
local function line(run,tk) return SLOT..'tiers=on why=none run='..run..' seen=9 raised=3 kept=1 tk='..tk..'\n' end
s.status=line(6,'1.2.0.11.0;2.1.1.12.0')
tick(s)
assert(s.files[FILE]:find('kill=1|2|0|11.0|1|-',1,true) and s.files[FILE]:find('kill=2|1|1|12.0|10|-',1,true))
assert(s.tiers.line():find('kills 2,',1,true),s.tiers.line())
assert(s.tiers.state().open==11,s.tiers.state().open)
tick(s)
local again=world(line(6,'1.2.0.11.0;2.1.1.12.0;3.3.0.13.0'))
again.files=s.files
tick(again)
local n=0
for _ in again.files[FILE]:gmatch('\nkill=') do n=n+1 end
assert(n==3,again.files[FILE])
-- a new run id starts from seq 1 again
again.status=line(7,'1.1.0.14.0')
tick(again)
assert(again.files[FILE]:find('kill=1|1|0|14.0|1|-',1,true))
-- events are taken while the setting is off and during sbo off (raised actors' kills still pay)
assert(again.tiers.set(false))
again.status=line(7,'1.1.0.14.0;2.1.0.15.0')
again.off=true
tick(again)
assert(again.files[FILE]:find('kill=2|1|0|15.0|1|-',1,true))
-- a bad event is skipped, the good ones taken
again.off=false
again.status=line(7,'2.1.0.15.0;x.1.0.16.0;3.9.0.17.0;4.2.0.18.0')
tick(again)
assert(again.files[FILE]:find('kill=4|2|0|18.0|1|-',1,true) and not again.files[FILE]:find('17.0',1,true))

-- the batch: every 30 s, not during sbo off, one notice with the highest tier's SP name
s=world()
assert(s.tiers.set(true))
tick(s)
s.status=line(6,'1.2.0.11.0;2.3.0.12.0')
tick(s)
assert(next(s.paid)==nil)
s.off=true
s.t=s.t+31
tick(s)
assert(next(s.paid)==nil)
s.off=false
tick(s)
assert(s.paid['wt-1']==3 and s.total==3)
assert(s.told[1]=='+3 seeds, 3 in all (T three)',s.told[1])
assert(not s.files[FILE]:find('\nkill='))
s.status=line(6,'1.2.0.11.0;2.3.0.12.0;3.1.1.13.0')
tick(s)
s.t=s.t+10
tick(s)
assert(next(s.paid,'wt-1')==nil) -- 10 s: not yet
-- pay() pays now
local paid=s.tiers.pay()
assert(paid==10 and s.paid['wt-2']==10 and s.told[2]=='+10 seeds, 13 in all (B one)',s.told[2])
-- a busy sp_world: nothing paid, the events stay
s.status=line(6,'4.1.0.14.0')
tick(s)
s.busy='trip'
s.t=s.t+31
tick(s)
assert(s.paid['wt-3']==nil and s.files[FILE]:find('\nkill=4|',1,true))
s.busy=nil
s.t=s.t+31
tick(s)
assert(s.paid['wt-3']==1)

-- the cap notice: once when a respawn kill finds the hour's cap used up
s=world()
tick(s)
s.status=line(6,'1.3.1.11.0;2.3.1.11.0;3.3.1.11.0')
tick(s) -- 30 first, 30 respawn, 20 respawn (cap 50)
s.status=line(6,'4.3.1.11.0;5.3.1.11.0')
tick(s) -- 0, 0
local caps=0
for _,t in ipairs(s.told) do if t=='cap reached' then caps=caps+1 end end
assert(caps==1,#s.told)
assert(s.tiers.line():find('respawn seeds 50/50',1,true),s.tiers.line())

-- a 0-seed event is never the notice's name: after a Lua reload with 80 seeds open, a capped boss kill (0 seeds)
local first=world()
tick(first)
first.status=line(6,'1.3.1.11.0;2.3.1.11.0;3.3.1.11.0')
tick(first)
s=world(line(6,'1.3.1.11.0;2.3.1.11.0;3.3.1.11.0;4.3.1.11.0'))
s.files=first.files
tick(s)
assert(s.files[FILE]:find('kill=4|3|1|11.0|0|-',1,true),s.files[FILE])
s.t=s.t+31
tick(s)
assert(s.told[#s.told]=='+80 seeds, 80 in all ()',s.told[#s.told])

-- no batch while nothing is open: events after 30 s idle pay at the next tick
s=world()
tick(s)
s.t=s.t+31
tick(s)
s.status=line(6,'1.1.0.11.0')
tick(s)
assert(s.paid['wt-1']==1)

-- sbo off: pay() is refused, nothing paid
s=world()
tick(s)
s.status=line(6,'1.1.0.11.0')
tick(s)
s.off=true
local paid2,why2=s.tiers.pay()
assert(paid2==nil and why2:find('sbo off') and next(s.paid)==nil,why2)

-- with no file, its .tmp is read
s=world()
s.files[FILE..'.tmp']='version=1\non=1\ntook=5|0\nnext=1\n'
tick(s)
assert(asks(s)==GROUP,s.asks)
-- any other read error raises: the file is never written over
s=world()
s.fail=FILE
local okr,e=pcall(s.tiers.tick)
assert(not okr and tostring(e):find('not read',1,true),tostring(e))
assert(s.files[FILE]==nil)

-- boss lines go up to SP's highest open tier of 1-6: tier 4 open, tier 3 closed gives boss lines 1 to 4
s=world()
s.lines={tiers=LINES.tiers,bosses={LINES.bosses[1],LINES.bosses[2],LINES.bosses[2],LINES.bosses[2]}}
s.tiers_list={{tier=1,open=true},{tier=2,open=true},{tier=3,open=false},{tier=4,open=true}}
assert(s.tiers.set(true))
tick(s)
assert(asks(s)==GROUP:gsub('tiers on$','tiers set 9 1 1 5 0 0\ntiers set 10 1 1 5 0 0\ntiers on'),s.asks)

-- a small rate is sent in plain digits
s=world()
s.lines={tiers={{hp=0.00001,atk=1.5,effects={}},LINES.tiers[2],LINES.tiers[3]},bosses={}}
s.open=0
assert(s.tiers.set(true))
tick(s)
assert(asks(s):find('\ntiers set 1 0.00001 1.5 0 0 0\n',1,true))

-- a save change with the same native ring: the events of the save before are not taken again
s=world()
tick(s)
s.status=line(6,'1.2.0.11.0;2.1.1.12.0')
tick(s)
s.t=s.t+31
tick(s)
assert(s.paid['wt-1']==11)
local SLOT3='slot=coop index=3\nmod=x steamid=42\n'
local FILE3='F\\sbo-tiers-42-3.txt'
local function on3(tk) return SLOT3..line(6,tk):match('tiers=[^\n]*\n') end
s.status=on3('1.2.0.11.0;2.1.1.12.0')
tick(s)
assert(s.files[FILE3]:find('\ntook=6|2\n',1,true) and not s.files[FILE3]:find('\nkill='),s.files[FILE3])
-- its own kills are taken; back on the first save, they are not taken there
s.status=on3('1.2.0.11.0;2.1.1.12.0;3.1.0.13.0')
tick(s)
assert(s.files[FILE3]:find('kill=3|1|0|13.0|1|-',1,true))
s.status=line(6,'1.2.0.11.0;2.1.1.12.0;3.1.0.13.0')
tick(s)
assert(not s.files[FILE]:find('\nkill=') and s.files[FILE]:find('\ntook=6|3\n',1,true),s.files[FILE])
-- a Lua reload on a save whose file holds another run: the ring's events are not taken
local fresh=world(line(6,'1.2.0.11.0'))
tick(fresh)
assert(fresh.files[FILE]:find('\ntook=6|1\n',1,true) and not fresh.files[FILE]:find('\nkill='),fresh.files[FILE])

-- A Coop session: the host decides. His line carries on or off, his seed (his solo seed, so the tiers his game rolled
-- before the session hold on every game) and his lines. A guest runs his group in place of her save's setting and her
-- SP lines. It waits off until his line came.
do
    local HOST='76561198000000001'
    local h=world()
    h.mode,h.pair,h.host='host',true,HOST
    local g=world('slot=coop index=1\nmod=x steamid=43\ntiers=off why=none run=9 seen=0 raised=0 kept=0 tk=-\n')
    g.mode,g.pair,g.host='guest',true,HOST
    g.open=0 -- her SP has no tier open: her own group would have no boss line
    assert(g.tiers.set(false)) -- her save's setting is off
    tick(h)
    local GROUP5=group_for(5,true,true)
    assert(asks(h)==GROUP5) -- the host's own group: the seed of his game launch, as solo, with near while linked
    local LINE=('on %d;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0.5 0.5 0 0 0;8 1 1 5 0 0')
        :format(Tiers.seed_of('5'))
    assert(#h.sent==1 and h.sent[1]==LINE,h.sent[1])
    tick(g)
    assert(asks(g)=='tiers off' and g.tiers.state().why:find('waiting',1,true),g.tiers.state().why)
    g.inbox={{from=HOST,text=h.sent[1]}}
    tick(g)
    assert(asks(g)==GROUP5 and g.tiers.state().want=='on') -- the host's seed and lines on her game
    g.installed=false -- without SP on her PC too
    tick(g)
    assert(asks(g)=='' and g.tiers.state().want=='on')
    -- the same line again within EVERY seconds: not sent; after it: sent again for a guest who joins late
    tick(h)
    assert(#h.sent==1)
    h.t=h.t+Tiers.EVERY
    tick(h)
    assert(#h.sent==2 and h.sent[2]==LINE)
    -- a line from another member, or one that does not read, changes nothing; each is logged once
    g.inbox={{from='76561198000000002',text='off'},{from='76561198000000002',text='off'},{from=HOST,text='on x;1'},
        {from=HOST,text='on 5;13 1 1 0 0 0'},{from=HOST,text='on 5;1 11 1 0 0 0'},{from=HOST,text='on 5 ;1 1 1 0 0 0'}}
    tick(g)
    assert(asks(g)=='' and g.tiers.state().want=='on')
    local n,unread=0,0
    for _,m in ipairs(g.logs) do
        if m:find('refused',1,true) then n=n+1 end
        if m:find('does not read',1,true) then unread=unread+1 end
    end
    assert(n==1 and unread==1,#g.logs) -- four lines of the host that do not read: logged once too
    -- the host turns them off: his line says off at once, her game goes off
    assert(h.tiers.set(false))
    tick(h)
    assert(asks(h)=='tiers off' and h.sent[#h.sent]=='off')
    g.inbox={{from=HOST,text='off'}}
    tick(g)
    assert(asks(g)=='tiers off' and g.tiers.state().why:find('host',1,true))
    -- his rules hold her game too: a race armed on her side keeps hers off
    g.inbox={{from=HOST,text=LINE}}
    g.run='a run'
    tick(g)
    assert(asks(g)=='' and g.tiers.state().why=='a run')
    g.run=nil
    tick(g)
    assert(asks(g)==GROUP5)
    -- off a coop save (Online), her game stays off as before
    local coop=g.status
    g.status='slot=online index=0\nmod=x steamid=43\n'..coop:match('tiers=[^\n]*\n')
    tick(g)
    assert(asks(g)=='tiers off' and g.tiers.state().why=='not a coop save')
    g.status=coop
    -- out of the session she runs her own rules again: her save's setting is off
    g.installed=nil
    g.mode='none'
    tick(g)
    assert(asks(g)=='' and g.tiers.state().why=='off on this save')
    -- not linked, or not the host: nothing is sent
    h.pair=false
    h.t=h.t+Tiers.EVERY
    tick(h)
    local sent=#h.sent
    h.pair,h.mode=true,'guest'
    h.t=h.t+Tiers.EVERY
    tick(h)
    assert(#h.sent==sent)
end

-- The difficulty tier of the save: `tiers base <n>` after the seed. The boss lines go up to it only, also those of
-- tiers SP has not opened. With the save's world tiers off the group runs with the base alone (only).
do
    local function base_group(base,run,near,session,bosses)
        local g=group_for(run,near,session):gsub('tiers set 1 ','tiers base '..base..'\n%0')
        for n=8,7+bosses,-1 do g=g:gsub('tiers set '..n..'[^\n]*\n','') end
        return g
    end
    local e=world()
    e.open=0 -- SP has no tier open
    e.base=1
    tick(e)
    assert(asks(e)==base_group('1',5,nil,nil,1) and e.tiers.state().want=='on' and e.tiers.base()==1)
    assert(e.tiers.line():find('^tiers: off save on, difficulty tier 1, seen '),e.tiers.line())
    e.base,e.open=2,1
    tick(e)
    assert(asks(e)==base_group('2',5,nil,nil,2))
    tick(e)
    assert(asks(e)=='') -- the same group: nothing sent
    -- near: at least the base, which tw= does not name; a higher tier that it names
    local on=e.status
    for tw,tier in pairs({['-']=2,['1.0.12.0.3']=2,['3.0.12.0.3']=3}) do
        e.status=SLOT..'tiers=on why=none run=5 seen=3 raised=2 kept=2 tk=- tw='..tw..'\n'
        tick(e)
        assert(e.tiers.near(30)==tier,tw)
    end
    -- base(): also while the native part holds. None once it faulted or is not there
    for word,tier in pairs({held=2,faulted=0}) do
        e.status=SLOT..'tiers='..word..' why=zone run=5 seen=0 raised=0 kept=0 tk=-\n'
        tick(e)
        assert(e.tiers.base()==tier and e.tiers.near(30)==tier,word)
    end
    e.status=SLOT
    tick(e)
    assert(e.tiers.base()==0)
    e.status=on
    tick(e)
    asks(e)
    assert(e.tiers.set(false)) -- the save's world tiers off: the base alone
    tick(e)
    assert(asks(e)==base_group('2 only',5,nil,nil,2))
    assert(e.tiers.state().want=='on' and e.tiers.state().save==false)
    e.busy='trip' -- what stops world tiers stops the base too
    tick(e)
    assert(asks(e)=='tiers off' and e.tiers.state().why=='trip' and e.tiers.base()==0)
    e.busy=nil
    tick(e)
    assert(asks(e)==base_group('2 only',5,nil,nil,2))
    e.base=nil -- no difficulty tier any more (another save): as before
    tick(e)
    assert(asks(e)=='tiers off' and e.tiers.state().why=='off on this save')
    assert(not e.tiers.line():find('difficulty',1,true) and e.tiers.base()==0 and e.tiers.near(30)==0,e.tiers.line())
    -- a Coop session: the host's tier is on his line. A guest's own tier counts for nothing.
    local HOST='76561198000000001'
    local h,g=world(),world('slot=coop index=1\nmod=x steamid=43\ntiers=off why=none run=9 seen=0 raised=0 kept=0 tk=-\n')
    h.mode,h.pair,h.host,h.base='host',true,HOST,1
    g.mode,g.pair,g.host,g.base='guest',true,HOST,2
    local seed=Tiers.seed_of('5')
    tick(h)
    assert(asks(h)==base_group('1',5,true,true,1))
    assert(h.sent[1]==('on %d base 1;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0.5 0.5 0 0 0'):format(seed),h.sent[1])
    tick(g)
    assert(asks(g)=='tiers off' and g.tiers.base()==0,'his line has not come')
    g.inbox={{from=HOST,text=h.sent[1]}}
    tick(g)
    assert(asks(g)==base_group('1',5,true,true,1) and g.tiers.base()==1 and h.tiers.base()==1)
    assert(g.tiers.line():find('difficulty tier 1,',1,true),g.tiers.line())
    assert(h.tiers.set(false))
    tick(h)
    assert(asks(h)==base_group('1 only',5,true,true,1) and h.sent[2]:find('^on %d+ base 1 only;1 0%.5 '),h.sent[2])
    g.inbox={{from=HOST,text=h.sent[2]}}
    tick(g)
    assert(asks(g)==base_group('1 only',5,true,true,1))
    -- a base that does not read changes nothing
    for _,bad in ipairs({'base 0','base 7','base 1 on','base','base 1  only',' base 1','only'}) do
        g.inbox={{from=HOST,text='on 5 '..bad..';1 1 1 0 0 0'}}
        tick(g)
        assert(asks(g)=='',bad)
    end
    -- a line with no base (an older host, or one with no difficulty tier): none
    g.inbox={{from=HOST,text=('on %d;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0.5 0.5 0 0 0;8 1 1 5 0 0'):format(seed)}}
    tick(g)
    assert(asks(g)==group_for(5,true,true) and g.tiers.base()==0)
end

-- Enemy remixes: on by default. Off for this game launch: `tiers remix off` after the seed and base, on the host's line
-- " noremix" after the base, which a guest's game follows. A line with no noremix (an older host's too): on.
do
    local function remix_group(base,run,near,session,bosses)
        local g=group_for(run,near,session):gsub('tiers set 1 ','tiers base '..base..'\ntiers remix off\n%0')
        for n=8,7+bosses,-1 do g=g:gsub('tiers set '..n..'[^\n]*\n','') end
        return g
    end
    local HOST='76561198000000001'
    local h,g=world(),world('slot=coop index=1\nmod=x steamid=43\ntiers=off why=none run=9 seen=0 raised=0 kept=0 tk=-\n')
    h.mode,h.pair,h.host,h.base='host',true,HOST,3
    g.mode,g.pair,g.host='guest',true,HOST
    tick(h)
    asks(h)
    local ok,said=h.tiers.remix(false)
    assert(ok and said=='enemy remixes: off until the game restarts',said)
    tick(h)
    assert(asks(h)==remix_group('3',5,true,true,2),'the group again with remix off')
    local seed=Tiers.seed_of('5')
    assert(h.sent[#h.sent]==('on %d base 3 noremix;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0.5 0.5 0 0 0;'..
        '8 1 1 5 0 0'):format(seed),h.sent[#h.sent])
    g.inbox={{from=HOST,text=h.sent[#h.sent]}}
    tick(g)
    assert(asks(g)==remix_group('3',5,true,true,2),'the guest follows the host')
    ok,said=g.tiers.remix(true) -- her own switch: the host's counts
    assert(ok and said:find("the host's switch counts",1,true),said)
    tick(g)
    assert(asks(g)=='')
    assert(h.tiers.remix(true))
    tick(h)
    local back=asks(h)
    assert(not back:find('remix',1,true) and back:find('tiers base 3\n',1,true),back)
    assert(not h.sent[#h.sent]:find('noremix',1,true))
    -- with no base: " noremix" right after the seed
    g.inbox={{from=HOST,text=('on %d noremix;1 0.5 0.25 0 0 0'):format(seed)}}
    tick(g)
    local a2=asks(g)
    assert(a2:find('tiers remix off\ntiers set 1 ',1,true) and not a2:find('tiers base',1,true),a2)
    -- a noremix in the wrong place does not read: nothing changes
    for _,bad in ipairs({'noremix base 3','base 3 noremix noremix','base 3noremix','base 3 noremix '}) do
        g.inbox={{from=HOST,text='on 5 '..bad..';1 1 1 0 0 0'}}
        tick(g)
        assert(asks(g)=='',bad)
    end
    -- the line: the native part's remix words, read into a plain sentence; none without them
    h.status=SLOT..'tiers=on why=none run=5 seen=4 raised=1 kept=1 tk=- tw=- tc=- td=- tb=- rx=on rt=3 rs=12 rc=2 rr=3/4\n'
    tick(h)
    local line=h.tiers.line()
    assert(line:find('; remixes on, switch on, map tier 3: 12 made, 2 left as they were while the body loaded, '..
        'bodies loaded 3/4',1,true),line)
    for word,text in pairs({dawn='remixes off on Dawn',held='remixes held',faulted='remixes off after a fault',
        refused='remixes off: the game code is not as expected'}) do
        h.status=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=- rx='..word..' rt=1 rs=0 rc=0 rr=0/0\n'
        tick(h)
        assert(h.tiers.line():find(text,1,true),word)
    end
    h.status=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=- rx=refused rt=3 rs=0 rc=0 rr=0/0\n'
    tick(h)
    ok,said=h.tiers.remix()
    assert(ok and said:find('^enemy remixes: remixes off: the game code'),said)
    h.status=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=-\n'
    tick(h)
    assert(not h.tiers.line():find('remix',1,true),h.tiers.line())
    ok,said=h.tiers.remix()
    assert(ok and said=='enemy remixes: switch on, the native part says nothing yet',said)
    h.off=true
    ok,said=h.tiers.remix(false)
    assert(not ok and said:find('sbo off',1,true))
end

-- force: 1-6 and boss
asks(s)
assert(s.tiers.force('2') and asks(s)=='tiers force 2')
assert(s.tiers.force('boss') and asks(s)=='tiers force 7')
assert(s.tiers.force('6') and asks(s)=='tiers force 6')
assert(not s.tiers.force('7') and not s.tiers.force('0') and not s.tiers.force('1.5') and not s.tiers.force('x')
    and asks(s)=='')
-- a force asked solo and not used yet is dropped when the game becomes the host or a guest of a Coop session, before
-- any pair is linked: the group comes again with `tiers force 0` after its seed. Out of the session it goes again.
do
    local f=world()
    tick(f)
    assert(asks(f)==group_for(5))
    assert(f.tiers.force('3') and asks(f)=='tiers force 3')
    for _,mode in ipairs({'host','guest'}) do
        f.mode=mode
        if mode=='guest' then
            f.host='76561198000000001'
            f.inbox={{from=f.host,text=('on %d;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0.5 0.5 0 0 0;8 1 1 5 0 0')
                :format(Tiers.seed_of('5'))}}
        end
        tick(f)
        assert(asks(f)==group_for(5,false,true),mode)
        f.mode='none'
        tick(f)
        assert(asks(f)==group_for(5))
    end
end
-- refused in a Coop session: the other games roll that spawn by the seed
for _,mode in ipairs({'host','guest'}) do
    s.mode=mode
    local okf,whyf=s.tiers.force('2')
    assert(not okf and whyf:find('Coop session',1,true) and asks(s)=='',whyf)
end
s.mode='none'

-- six tiers: SP's world lines 1-6 all go out; boss lines up to the highest open tier, up to 6 (lines 7-12)
do
    local s6=world()
    local six={tiers={},bosses={}}
    for t=1,6 do
        six.tiers[t]={tier=t,hp=t,atk=0.5,effects={},name='T'..t}
        six.bosses[t]={tier=t,hp=0.25*t,atk=0.1,effects={},name='B'..t}
    end
    s6.lines=six
    s6.tiers_list={}
    for t=1,6 do s6.tiers_list[t]={tier=t,open=t<=5,stage=1,name='S'..t} end
    assert(s6.tiers.set(true))
    tick(s6)
    local g=asks(s6)
    assert(g:find('tiers set 6 6 0.5 0 0 0',1,true) and g:find('tiers set 11 1.25 0.1 0 0 0',1,true)
        and not g:find('tiers set 12',1,true),g)
end

-- tc=: the colour list goes to paint each tick with the native state; none without a line; sbo off stops paint
s=world(SLOT..'tiers=on why=none run=6 seen=3 raised=2 kept=2 tk=- tw=- tc=1.0.1a2b3c;3.1.7ff6aa00\n')
s.tiers.tick()
local got=s.painted[1]
assert(#s.painted==1 and got.state=='on' and #got.list==2)
assert(got.list[1].tier==1 and got.list[1].boss==false and got.list[1].addr==0x1a2b3c)
assert(got.list[2].tier==3 and got.list[2].boss==true and got.list[2].addr==0x7ff6aa00)
s.status=SLOT..'tiers=held why=zone run=6 seen=3 raised=2 kept=2 tk=- tw=- tc=-\n'
s.tiers.tick()
assert(s.painted[2].state=='held' and #s.painted[2].list==0)
s.status=SLOT
s.tiers.tick()
assert(s.painted[3].state==nil and #s.painted[3].list==0 and s.stops==0)
s.off=true
s.tiers.tick()
assert(#s.painted==3 and s.stops==1)
-- on: ticked after paint with paint's records; held (photo mode, a cutscene, a load), paused, faulted and sbo off stop
-- them, so no stomp or quake lands there
local ON=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=-\n'
s=world(ON)
s.installed=false
s.tiers.tick()
assert(s.traited==1 and s.records[1].tier==1 and s.trait_stops==nil)
for _,case in ipairs({'photo','theater','load','paused','faulted','off'}) do
    s.status=ON
    if case=='paused' then s.paused=true
    elseif case=='faulted' then s.status=SLOT..'tiers=faulted why=fault run=5 seen=0 raised=0 kept=0 tk=-\n'
    elseif case=='off' then s.off=true
    else s.status=SLOT..'tiers=held why='..case..' run=5 seen=0 raised=0 kept=0 tk=-\n' end
    local n,stops=s.traited,s.trait_stops or 0
    s.tiers.tick()
    assert(s.traited==n and s.trait_stops==stops+1,case)
    s.paused,s.off=false,false
end
s.status=ON
s.tiers.tick()
assert(s.traited==2 and #s.died==0,'on again: ticked')
-- td=: the deaths of kept actors with their characters, handed to the traits after paint's records
s.status=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=- tw=- tc=- td=3.1a2b3c;4.ff\n'
s.tiers.tick()
assert(s.traited==3 and #s.died==2 and s.died[1].seq==3 and s.died[1].addr==0x1a2b3c and s.died[2].seq==4
    and s.died[2].addr==0xff)
-- tb=: the dead actors whose body still lies there go to paint as a set of addresses
s.status=SLOT..'tiers=on why=none run=5 seen=0 raised=0 kept=0 tk=- tw=- tc=- td=3.1a2b3c tb=1a2b3c;ff\n'
s.tiers.tick()
got=s.painted[#s.painted].bodies
assert(got[0x1a2b3c] and got[0xff] and not got[3])
-- the native part off or no tiers line: the traits stop too
for _,status in ipairs({SLOT..'tiers=off why=none run=5 seen=0 raised=0 kept=0 tk=-\n',SLOT}) do
    s.status=status
    local n,stops=s.traited,s.trait_stops
    s.tiers.tick()
    assert(s.traited==n and s.trait_stops==stops+1,status)
end

-- sbo tiers bosshp: on by default. Off sends the boss lines with no HP (a new group), solo and in the host's line, so
-- every game gives a boss its attack raise only. On again sends the lines as SP has them. A guest is told the host
-- decides: her game runs his lines.
do
    s=world()
    assert(s.tiers.boss_hp()==true)
    tick(s)
    assert(asks(s)==GROUP)
    local on,guest=s.tiers.boss_hp(false)
    assert(on==false and guest==false and s.tiers.boss_hp()==false)
    tick(s)
    assert(asks(s)==GROUP:gsub('tiers set 7 0%.5 0%.5','tiers set 7 0 0.5'):gsub('tiers set 8 1 1','tiers set 8 0 1'))
    s.tiers.boss_hp(true)
    tick(s)
    assert(asks(s)==GROUP)
    local HOST='76561198000000001'
    local h=world()
    h.mode,h.pair,h.host='host',true,HOST
    h.tiers.boss_hp(false)
    tick(h)
    assert(h.sent[1]==('on %d;1 0.5 0.25 0 0 0;2 1 0.5 7 0 0;3 2 1 7 8 9;7 0 0.5 0 0 0;8 0 1 5 0 0')
        :format(Tiers.seed_of('5')),h.sent[1])
    local g=world('slot=coop index=1\nmod=x steamid=43\ntiers=off why=none run=9 seen=0 raised=0 kept=0 tk=-\n')
    g.mode,g.host='guest',HOST
    on,guest=g.tiers.boss_hp(true)
    assert(on==true and guest==true)
end

-- the Online save: nothing without a mission in play. In one the group has the tier of that run, not the character's
-- (s.base), with the rolls on, no journal and no pay. A kill made there never pays on the coop save opened after it,
-- the same one as before too.
do
    local ONLINE='slot=online index=0\nmod=x steamid=42\n'
    local FIELD='tiers=on why=none run=5 seen=1 raised=1 kept=1 tk='
    -- SP's numbers, whatever its file says: tiers 1 to 6, then the bosses up to the run's tier.
    local PLAIN={'0.5 0.2','1 0.35','1.5 0.5','2 0.65','3 0.8','4 1'}
    local BOSS={'0.25 0.1','0.5 0.2','0.75 0.3','1 0.4','1.25 0.5','1.5 0.6'}
    local function at(n)
        local out={'tiers seed '..Tiers.seed_of('run'..n),'tiers base '..n}
        for i,l in ipairs(PLAIN) do out[#out+1]='tiers set '..i..' '..l..' 0 0 0' end
        for i=1,n do out[#out+1]='tiers set '..6+i..' '..BOSS[i]..' 0 0 0' end
        return table.concat(out,'\n')..'\ntiers on'
    end
    s=world(SLOT..FIELD..'1.1.0.700.0\n')
    tick(s)
    asks(s)
    assert(s.files[FILE]:find('took=5|1',1,true),s.files[FILE])
    local kept=s.files[FILE]
    s.status,s.online,s.base=ONLINE..FIELD..'1.1.0.700.0;2.1.0.701.0\n',false,6
    tick(s)
    assert(asks(s)=='tiers off' and s.tiers.state().why=='no memory mission in play' and s.tiers.base()==0)
    s.online={id='run1',tier=1,joined=false}
    tick(s)
    assert(asks(s)==at(1) and s.tiers.base()==1)
    s.online={id='run2',tier=2,joined=false}
    tick(s)
    assert(asks(s)==at(2) and s.tiers.base()==2 and s.tiers.line():find('^tiers: on Online, difficulty tier 2,'))
    -- the switches of a coop save's rules change nothing here
    s.tiers.boss_hp(false)
    s.tiers.remix(false)
    tick(s)
    assert(asks(s)=='')
    s.online={id='run1',tier=1,joined=false}
    tick(s)
    assert(asks(s)==at(1),'the boss lines keep their HP and the remixes stay on')
    s.tiers.boss_hp(true)
    s.tiers.remix(true)
    s.online={id='run2',tier=2,joined=false}
    tick(s)
    asks(s)
    s.t=s.t+100
    tick(s)
    assert(s.files[FILE]==kept and #s.told==0 and next(s.paid)==nil and s.tiers.set(false)==false)
    -- another run at the same tier is another group: the native part fixes the remixes' tier anew at another seed
    s.online={id='other',tier=2,joined=false}
    tick(s)
    assert(asks(s):find('^tiers seed '..Tiers.seed_of('other')..'\n'))
    -- Survival Protocol's file is not needed in Online: a missing or older one changes nothing
    s.lines,s.installed=false,false
    tick(s)
    assert(asks(s)=='' and s.tiers.state().want=='on')
    s.lines,s.installed=nil,nil
    -- back on the coop save: the kill of the mission (2) is skipped, a new one (3) counts
    s.status,s.online=SLOT..FIELD..'1.1.0.700.0;2.1.0.701.0;3.1.0.702.0\n',nil
    s.status=s.status:gsub(';3[^\n]*','')
    tick(s)
    assert(s.files[FILE]:find('took=5|2',1,true) and not s.files[FILE]:find('701',1,true),s.files[FILE])
    s.status=SLOT..FIELD..'2.1.0.701.0;3.1.0.702.0\n'
    tick(s)
    assert(s.files[FILE]:find('702.0',1,true) and not s.files[FILE]:find('701',1,true))
    -- a member of a Coop session follows the host's line only in the mission she joined
    local HOST='76561198000000001'
    local g=world(ONLINE..'tiers=off why=none run=9 seen=0 raised=0 kept=0 tk=-\n')
    g.mode,g.pair,g.host,g.online='guest',true,HOST,{id='run3',tier=3,joined=true}
    tick(g)
    assert(g.tiers.state().why=='waiting for the line of the host of the Coop session')
    asks(g)
    g.inbox={{from=HOST,text='on 77 base 3;1 0.5 0.25 0 0 0'}}
    tick(g)
    assert(asks(g)=='tiers seed 77 near\ntiers force 0\ntiers base 3\ntiers set 1 0.5 0.25 0 0 0\ntiers on')
    g.inbox={{from=HOST,text='off'}}
    g.online={id='run2',tier=2,joined=false}
    tick(g)
    assert(g.tiers.state().want=='on' and g.tiers.base()==2 and next(g.files)==nil)
    -- the host's line has his run's tier
    local h=world(ONLINE..'tiers=off why=none run=5 seen=0 raised=0 kept=0 tk=-\n')
    h.mode,h.pair,h.host,h.online='host',true,HOST,{id='run2',tier=2,joined=false}
    tick(h)
    assert(h.sent[1]:find('^on %d+ base 2;1 0%.5'),h.sent[1])
end

print('ok')
