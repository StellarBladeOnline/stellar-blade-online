-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the arrivals matched to the arena (RL_ARRIVALS, rlArrive). The same gates on two PCs
-- whatever order their bodies come in, marks before anybody shows, small ones first, a digging-out row by GUID a frame
-- before its body shows, the leap out of the sand and the thud, today's arrival for every other arena, boss wave and raid, no
-- body left hidden whatever is missing, a re-used body, at most one effect, teleport or row a frame, and the clears.
-- Section 9 has the five other arenas: the fall, the capsule, the climb out of the ground and the build-up out of light. After
-- each of them, whatever cuts it short, every body is shown, at its place, with its own look.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes and a fake clock.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local function fn(name,head)
    local at=assert(s:find('\n'..(head or 'function ')..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local seq,fps=0,60
local now,timers,did,logs,aggro,missing,foes,rows_in,eve_gone,stopped,pods
local env=setmetatable({},{__index=_G})
env.os=setmetatable({clock=function() return now end},{__index=os})
env.log=function(l) logs[#logs+1]=l end
env.dlog=function() end
env.rlCrumb=function() end
env.safe=function(_,g) g() end
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function(ms,g) seq=seq+1 timers[#timers+1]={at=now+ms/1000,g=g,seq=seq} end
env.valid=function(c) return c~=nil and c.gone~=true end
env.className=function(c) assert(not c.gone,'className on a freed body') return c.cls end
env.bossDef=function(c) return c.boss and {} or nil end
env.rlHid=function(c) return c.pooled==true end
env.dist3d=function(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)/100 end
env.rlHideAddr=function(c) return c:GetAddress() end
env.rlHideIsValid=function(c) return c:IsValid() end
env.rlHideApply=function(c,h) if c.hidden and not h then c.shown=c.shown or now did[#did+1]={at=now,what='shown',c=c} end c.hidden=h end
env.rlHideCamera=function() env.cameras=(env.cameras or 0)+1 end
env.rlRaidLive=function() return env.raid==true end
env.rlAggro=function(c) aggro[#aggro+1]={at=now,c=c} end
env.rlAggroSoon=function(l) env.soon=(env.soon or 0)+1 env.soon_list=l end
env.rlAggroOrder=function() end
env.rlAggroMeasure=function(t) env.measured=t end
env.rlGetPC=function() return {} end
local eve={K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,GetWorld=function() return {} end}
env.getPawn=function() if not eve_gone then return eve end end
env.ARENA={X=0,Y=0,Z=0}
env.BOSSES={{wave=9}}
env.RL_GATES=4
env.StaticFindObject=function() return {PlaySound2D=function(_,_,cue,v) did[#did+1]={at=now,what='sound',path=cue,v=v} end} end
env.hz={fxAt=function(path,at,scale) local fx={path=path,loc=at,scale=scale}
        did[#did+1]={at=now,what='fx',path=path,loc=at,fx=fx} return fx end,
    fxStop=function(fx) stopped[#stopped+1]={at=now,fx=fx} end,
    shakeCam=function(k) env.shake=math.max(env.shake or 0,k) end,
    waveBoom=function() env.booms=(env.booms or 0)+1 end,gatePuff=function() env.puffs=(env.puffs or 0)+1 return true end}
local wanted={}
env.require=function(name)
    if name=='core.keep' then return {want=function(l) for _,p in ipairs(l) do wanted[p]=true end end,
        get=function(p) if wanted[p] and not missing[p] and not missing.all then return p end end} end
    if name=='core.effect' then return {apply=function(_,guid,id) did[#did+1]={at=now,what='row',guid=guid,id=id} end} end
    if name=='core.unreal' then return {valid=function(o) return o and o:IsValid() and o or nil end,address=function(o) return o:GetAddress() end} end
    if name=='core.actors' then return {
        spawn=function(_,at,turn,look)
            assert(look.static and wanted[look.path] and not missing[look.path],'a mesh that is not in memory')
            local d={path=look.path,actor={},vis=true,z=at.Z,at=at,turn=turn}
            d.mesh={SetVisibility=function(_,on) assert(not d.gone) if on and not d.vis then d.seen=now end d.vis=on end,
                K2_SetWorldLocationAndRotation=function(_,to) assert(not d.gone) d.z,d.moves=to.Z,(d.moves or 0)+1 end}
            d.actor.d=d
            pods[#pods+1]=d
            did[#did+1]={at=now,what='pod',d=d}
            return d
        end,
        same=function(a) return not a.d.gone and a or nil end,
        remove=function(d) d.gone=now end} end
    error(name)
end
env.FName=function(n) return n end
env.RL_SBO_ARRIVE=function() if rows_in then return {foes=foes} end end
for _,pat in ipairs({'\n(RL_HIDE = {[^\n]+)','\n(RL_ARRIVE_SHOWS = {.-\n})\n','\n(RL_ARRIVALS = {.-\n})\n','\n(RL_ARRIVE_GROW = {.-\n})\n','\n(RL_ARRIVE_FIRST_S.-\n)function rlArrivalOf'}) do
    assert(load(assert(s:match(pat),pat),pat,'t',env))()
end
for _,name in ipairs({'rlSeededPick','rlHideHas','rlHideHold','rlHidePlaced','rlHideReveal','rlHideInView','rlHideOrder',
    'rlHidePooled','rlHideTick','rlHideClear','rlGateCheck','rlArrivalOf','rlArriveLater','rlArriveTurn','rlArriveFx',
    'rlArriveCloud','rlArriveSound','rlArriveClear','rlArriveLive','rlArriveHow','rlArriveKeys','rlArriveOrder','rlArriveBody','rlArrive','rlD2Outside',
    'rlArriveFxFor','rlArriveEach','rlArriveFrame','rlArriveGrow','rlArriveGround','rlArrivePod'}) do
    assert(load(fn(name),name,'t',env))()
end
local spread=assert(load(fn('spread','local function ')..'return spread','spread','t',env))()

local ANT,HOG,LURKB='CH_M_NA_11_Blueprint_C','CH_M_NA_44_Type_B_Blueprint_C','CH_M_NA_45_Type_B_Blueprint_C'
local ids=0
-- size: its capsule's half height. It falls at 980 cm/s2 from where a teleport or a leap put it, to z 0.
local function body(cls,size,guid,spawn)
    ids=ids+1
    local t={cls=cls,addr=ids,at={X=2500,Y=0,Z=0},jumps=0}
    t.GetAddress=function(self) return self.addr end
    t.IsValid=function(self) return self.gone~=true end
    t.CapsuleComponent={GetUnscaledCapsuleHalfHeight=function() return size end,GetUnscaledCapsuleRadius=function() return 50 end}
    t.K2_GetActorLocation=function(self)
        if not self.up then return self.at end
        local t=now-self.up
        local z=self.hangs and self.v and 160 or math.max(0,self.at.Z+(self.v or 0)*t-490*t^2)
        return {X=self.at.X,Y=self.at.Y,Z=z}
    end
    t.K2_TeleportTo=function(self,to,rot)
        did[#did+1]={at=now,what='teleport',c=self,to=to,rot=rot}
        self.at,self.up,self.jumps,self.v=to,now,self.jumps+1,nil
        return true
    end
    t.LaunchCharacter=function(self,v,_,z)
        assert(not self.hidden and z==true,'it leaps before it shows')
        self.v,self.up,self.leapt=v.Z,now,now
    end
    t.CharacterMovement={IsFalling=function() return not t.hangs and t:K2_GetActorLocation().Z>0 end}
    if guid then foes[t.addr]={guid=guid,spawn=spawn or 0,index=0} end
    return t
end
-- frames of 1/fps s up to second to: every timer due by then runs in its frame, equal ones in the order they were set,
-- as SP's own loop does it (byDue)
local function run(to)
    while now<to-1e-9 do
        now=math.min(to,now+1/fps)
        local due,rest={}, {}
        for _,t in ipairs(timers) do if t.at<=now then due[#due+1]=t else rest[#rest+1]=t end end
        timers=rest
        table.sort(due,function(a,b) if a.at~=b.at then return a.at<b.at end return a.seq<b.seq end)
        for _,t in ipairs(due) do t.g() end
        env.rlHideTick()
        env.rlArriveFrame()
    end
end
local function fresh()
    now,timers,did,logs,aggro,missing,foes,rows_in,eve_gone,stopped,pods=100,{}, {}, {}, {}, {}, {},true,false,{}, {}
    env.wave,env.rlLoadCount,env.rlLoopStartGen,env.rlRunActive,env.rlRunOver,env.raid=3,1,1,true,false,nil
    env.rlArena={key='e05',gateR=1900,floorZ=-2,centre={X=0,Y=0,Z=0}}
    env.rlCoop={run=77}
    env.soon,env.booms,env.puffs,env.cameras,env.shake,env.measured=nil,nil,nil,nil,nil,nil
    env.RL_ARRIVE_OFF,env.RL_ARRIVE_KIND,env.RL_BENCH,env.rlGoneAddr,env.rlRetired=nil,nil,nil,nil,nil
    env.rlUnretiredAt,env.soon_list=nil,nil
    env.RL_HIDE.reg,env.RL_HIDE.n={},0
    env.rlArriveClear(false)
    env.RL_ARRIVE.at=-100
end
local function all(what,path)
    local out={}
    for _,d in ipairs(did) do if d.what==what and (not path or d.path==path) then out[#out+1]=d end end
    return out
end
local A=env.RL_ARRIVALS.e05
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return true end end return false end

-- 1. a wave of four: marks first, small ones first, 0.12 s apart, each where the others are not.
fresh()
local hog,ant,ant2,lurk=body(HOG,150,11,5),body(ANT,60,12,9),body(ANT,60,13,7),body(LURKB,90,14,1)
spread({hog,ant,ant2,lurk})
for _,c in ipairs({hog,ant,ant2,lurk}) do assert(c.hidden,'shown before its turn') end
run(104)
assert(not env.booms and not env.puffs and not env.soon,'the old arrival plays too')
assert(not env.cameras,'the camera picks a gate')
local marks=all('fx',A.mark)
assert(#marks==4 and marks[4].at<100.2 and marks[1].loc.Z==-2,'marks '..#marks)
assert(all('sound',A.markSound)[1].at<100.05,'the low sound comes late')
assert(ant2.shown<ant.shown and ant.shown<lurk.shown and lurk.shown<hog.shown,'not small ones first by spawn key')
assert(ant2.shown>=100.55 and hog.shown<101.1,'from '..ant2.shown..' to '..hog.shown)
for _,p in ipairs({{ant2,ant},{ant,lurk},{lurk,hog}}) do
    local d=p[2].shown-p[1].shown
    assert(d>0.07 and d<0.2,'the beat is '..d)
end
local places={}
for _,c in ipairs({hog,ant,ant2,lurk}) do
    local at=string.format('%.0f %.0f',c.at.X,c.at.Y)
    assert(not places[at],'two bodies on one gate')
    places[at]=true
    assert(math.abs(math.sqrt(c.at.X^2+c.at.Y^2)-1900)<1,'off the gate ring')
end
-- every mark goes once its gate is used
assert(#stopped==4 and stopped[4].at<101.5,'marks stay: '..#stopped)
-- the shows: the class's row to its GUID, one frame before the body shows. The boar leaps.
local rows=all('row')
assert(#rows==3 and rows[1].guid==13 and rows[1].id==9106001 and rows[3].guid==14 and rows[3].id==9106005,'wrong rows')
for i,c in ipairs({ant2,ant,lurk}) do
    assert(rows[i].at<c.shown and c.shown-rows[i].at<0.06,'the row is not right before the reveal')
end
assert(#all('fx',A.burst)==1 and all('fx',A.burst)[1].at<hog.shown and all('fx',A.land)[1].at<hog.shown,'no sand before the leap shows')
assert(hog.at.Z==0 and hog.leapt==hog.shown and hog.v==A.leap and not ant.leapt,'the boar does not leap from the ground')
local thud=all('sound',A.landSound)
assert(#thud==1 and thud[1].at>hog.shown+1.1 and thud[1].at<hog.shown+1.3 and thud[1].v==1,'no thud on landing')
assert(#all('fx',A.land)==2 and all('fx',A.land)[2].at>=thud[1].at and all('fx',A.land)[2].loc.Z==-2 and env.shake and env.shake<=0.35,'no sand on landing')
-- each goes for EVE as its own arrival ends, the last within 1.1 s of today's 1.1 s
local function first(c) for _,x in ipairs(aggro) do if x.c==c then return x.at end end end
assert(first(ant2)>=ant2.shown+1.05 and first(ant2)<ant2.shown+1.2,'order at '..tostring(first(ant2)))
assert(first(hog)>=thud[1].at-0.01 and first(lurk)<102.25,'the last order comes at '..first(lurk))
-- one effect, teleport or row a frame
local function one_a_frame()
    for i,d in ipairs(did) do
        for j=i+1,#did do
            local e=did[j]
            if d.what~='shown' and d.what~='sound' and e.what~='shown' and e.what~='sound' then
                assert(math.abs(d.at-e.at)>1e-6,d.what..' and '..e.what..' in one frame at '..d.at)
            end
        end
    end
end
one_a_frame()
-- facing EVE
for _,d in ipairs(all('teleport')) do
    local want=math.deg(math.atan(-d.to.Y,-d.to.X))
    assert(math.abs(d.rot.Yaw-want)<0.01,'not facing EVE')
end

-- 2. two PCs, the same bodies in another order: the same places. Another wave or run starts at another gate sometimes.
-- late: this PC's enemy list has nobody at first, two bodies from 0.05 s on and all of them from that second on.
local function gates_of(order,run_id,wave,late)
    fresh()
    env.rlCoop.run,env.wave=run_id,wave
    local list={}
    for _,k in ipairs(order) do list[#list+1]=body(k==4 and HOG or ANT,k==4 and 150 or 60,k,k) list[#list].k=k end
    local all_foes=foes
    if late then foes={} end
    spread(list)
    if late then
        run(100.05)
        assert(#all('sound',A.markSound)==1 and #all('teleport')==0,'the marks wait for the keys, or a body does not')
        foes={[list[1].addr]=all_foes[list[1].addr],[list[2].addr]=all_foes[list[2].addr]}
        run(100+late)
        foes=all_foes
    end
    run(103)
    for _,c in ipairs(list) do assert(c.shown and c.shown<101.3,'shown late') end
    one_a_frame()
    local out={}
    for _,c in ipairs(list) do out[c.k]=string.format('%.0f %.0f',c.at.X,c.at.Y) end
    return table.concat(out,'|')
end
local one=gates_of({1,2,3,4,5,6},77,3)
assert(one==gates_of({6,3,4,1,5,2},77,3),'two PCs place the wave differently')
-- one PC gets its keys late, in another order: the same places, and the log says so. The keys are in the wave's line.
assert(logged('0 without a spawn key') and logged('CH_M_NA_11 1.0 gate '),'no keys in the log')
assert(one==gates_of({6,3,4,1,5,2},77,3,0.2),'late keys: two PCs place the wave differently')
assert(logged('0 without a spawn key after 0.2'),'the log does not say when the keys came')
-- some never come: the wave goes on in time and the log counts them
gates_of({6,3,4,1,5,2},77,3,9)
assert(logged('4 without a spawn key after 0.3') and logged('CH_M_NA_11 no key gate '),'missing keys are not logged')
local differs=false
for w=4,8 do differs=differs or gates_of({1,2,3,4,5,6},77,w)~=one end
assert(differs,'every wave starts at the same gate')
-- a wave that comes in two batches goes on where the first one stopped
fresh()
local a1,b1=body(ANT,60,1),body(ANT,60,2)
spread({a1})
run(100.35)
spread({b1})
run(103)
assert(a1.at.X~=b1.at.X or a1.at.Y~=b1.at.Y,'the second batch lands on the first')

-- re-used bodies, back from retirement 0.35 s ago: hidden, moved once and not before a second has passed since their
-- return. They leap or show at the gate the other PC uses, wherever the game brought them back.
for _,back in ipairs({{1},{3},{4},{1,2,3,4}}) do
    local places={}
    for pc=1,2 do
        fresh()
        local list={}
        for k=1,4 do list[k]=body(k%2==0 and HOG or ANT,60,k,k) list[k].at={X=3000,Y=0,Z=0} end
        if pc==2 then
            env.rlUnretiredAt={}
            for _,k in ipairs(back) do env.rlUnretiredAt[list[k].addr]=99.65 end
        end
        spread(list)
        if pc==2 then
            run(100.6)
            for _,k in ipairs(back) do assert(list[k].hidden and list[k].jumps==0,'it is moved right after its return') end
            assert(logged(' re-used'),'the log does not name it')
        end
        run(103.5)
        places[pc]={}
        for k=1,4 do places[pc][k]=string.format('%.0f %.0f',list[k].at.X,list[k].at.Y) end
        for k=1,4 do
            local c=list[k]
            assert(c.shown and c.shown<101.3 and first(c) and (k%2==1 or c.leapt==c.shown),'it does not arrive')
            assert(places[1][k]==places[pc][k],'not at the gate the other PC uses')
        end
        assert(#all('fx',A.mark)==4,'marks '..#all('fx',A.mark))
        for _,p in ipairs({A.mark,A.burst}) do for _,d in ipairs(all('fx',p)) do assert(d.loc.X<2600,'sand where the game put it') end end
        one_a_frame()
    end
end

-- 3. today's arrival: another arena, the switch, a boss, a boss wave, a raid, the benches
for name,set in pairs({arena=function() env.rlArena={key='hub'} end,switch=function() env.RL_ARRIVE_OFF=true end,
    bosswave=function() env.wave=9 end,raid=function() env.raid=true end,
    bench=function() env.RL_BENCH={noarrivalfx=true} end}) do
    fresh()
    set()
    local c=body(ANT,60,1)
    spread({c})
    run(104)
    assert(c.shown and #all('fx')==0 and #all('row')==0 and env.soon==1,name)
end
fresh()
local boss,add=body(ANT,60,1),body(ANT,60,2)
boss.boss=true
spread({boss,add})
run(104)
assert(add.shown and #all('row')==0,'a boss arrives through the sand')

-- 4. nobody stays hidden, whatever is missing: shown at its gate in its turn, going for EVE at once
for name,set in pairs({guid=function() foes={} end,rows=function() rows_in=false end,
    host=function() env.RL_SBO_ARRIVE_WAS,env.RL_SBO_ARRIVE=env.RL_SBO_ARRIVE,nil end,
    show=function() missing[A.shows[1].show]=true end,keep=function() missing.all=true end,
    eve=function() eve_gone=true end}) do
    fresh()
    local c,d=body(ANT,60,1),body(HOG,150,2)
    set()
    spread({c,d})
    run(101.4)
    assert(c.shown and c.shown<100.7 and d.shown and not d.hidden,name..': hidden')
    if name~='eve' then assert(#all('row')==0 and first(c) and first(c)<100.7,name..': no order') end
    if name=='keep' then assert(#all('fx')==0 and #all('sound')==0 and d.jumps==2 and d.at.Z==0,'something is loaded') end
    env.RL_SBO_ARRIVE=env.RL_SBO_ARRIVE or env.RL_SBO_ARRIVE_WAS
end
-- its turn never comes through (an error on the way): the late reveal shows it
fresh()
local c=body(ANT,60,1)
local real=env.rlArriveBody
env.rlArriveBody=function() end
spread({c})
run(101.3)
env.rlArriveBody=real
assert(c.shown and logged('shown late') and first(c),'a lost turn leaves the body hidden')
-- a body that hangs in the air comes down
fresh()
c=body(HOG,150,1)
c.hangs=true
spread({c})
run(103)
assert(c.at.Z==0 and first(c),'a hanging body stays up')
-- retired, freed or gone on the way: left alone
fresh()
c=body(ANT,60,1)
local d=body(ANT,60,2)
spread({c,d})
env.rlRetired={[c.addr]=true}
d.gone=true
run(103)
assert(not c.shown and not d.shown and not first(d),'a retired or freed body is shown')

-- freed while the order waits for the keys: never read again
fresh()
c,d=body(ANT,60,1),body(ANT,60,2)
foes={}
spread({c,d})
run(100.1)
d.gone=true
run(103)
assert(c.shown and not d.shown and d.jumps==0,'a body freed while the keys are missing')

-- 5. the clears: sbo off and a run reset show the bodies and end the marks, a map load touches nothing. No step after.
for _,show in ipairs({true,false}) do
    fresh()
    c,d=body(ANT,60,1),body(HOG,150,2)
    spread({c,d})
    run(100.4)
    local n=#did
    env.rlHideClear('test',show)
    assert(#stopped==(show and 2 or 0) and (c.shown~=nil)==show,'clear '..tostring(show))
    n=#did
    run(104)
    assert(#did==n and next(env.RL_ARRIVE.marks)==nil,'a step runs on after a clear')
end
-- the run ends in the middle: the spawn hide's tick shows them where they are
fresh()
c=body(ANT,60,1)
spread({c})
run(100.3)
env.rlRunOver=true
run(101.5)
assert(c.shown and #all('row')==0,'the run is over and the enemy hidden')

-- 6. the forced kinds
for kind,want in pairs({show={row=1,burst=1},leap={row=0,burst=2},plain={row=0,burst=0}}) do
    fresh()
    env.RL_ARRIVE_KIND=kind
    c,d=body(ANT,60,1),body(HOG,150,2)
    spread({c,d})
    run(104)
    assert(c.shown and d.shown and #all('row')==want.row and #all('fx',A.burst)==want.burst,kind)
end

-- 7. ten bodies: all shown within the span, the last one able to fight 1.1 s after today's
fresh()
local ten={}
for i=1,10 do ten[i]=body(ANT,60,i,i) end
spread(ten)
run(106)
for i=1,10 do assert(ten[i].shown and ten[i].shown<101.3,'body '..i..' at '..tostring(ten[i].shown)) end
assert(math.abs(env.measured-(0.55+0.5+1.1))<1e-9)
one_a_frame()
-- two batches in the same frame share the frames too
fresh()
c,d=body(ANT,60,1),body(ANT,60,2)
spread({c})
spread({d})
run(103)
one_a_frame()
assert(c.shown and d.shown and first(c) and first(d))

-- 8. the rows here are the ones the native part adds, each with its show. The wiring in main.lua.
f=assert(io.open('native/src/online/modes/sp/arrive_rows.h','r'))
local h=f:read('a')
f:close()
for _,x in ipairs(A.shows) do
    local at=assert(h:match('"SBOArrive_%w+", "M_Common_WarpStart", '..x.row..'u, (%d+),'),x.row)
    local paths={}
    for p in h:gmatch('{0x250, Kind::string, 0, "([^"]+)"}') do paths[#paths+1]=p end
    local short=paths[at//5+1]
    assert(x.show=='/Game/Art/Show/'..short..'.'..short:match('[^/]+$'),x.show)
end
for life in h:gmatch('{0x19c, Kind::f32, ([%d%.]+)f') do assert(tonumber(life)==env.RL_ARRIVE_ROW_S,'the row lasts '..life) end
for _,p in ipairs({A.mark,A.markSound,A.burst,A.land,A.landSound,A.shows[5].show}) do assert(wanted[p],p) end
-- the wave's name fades from the first reveal on. Its length is read before go(), which can come 8 s later.
f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/announcer.lua','r'))
local fade=tonumber(f:read('a'):match('if e > dur %- ([%d%.]+) and not hold'))
f:close()
assert(env.RL_ARRIVE_BANNER_S-fade<=env.RL_ARRIVE_FIRST_S+1e-9,'the wave banner is opaque over the reveals')
local batch=fn('handleBatch','local function ')
local from=assert(batch:find('local splashS = rlArrivalOf(fresh) and RL_ARRIVE_BANNER_S or 2.2',1,true))
local go=batch:find('local function go()',1,true)
assert(from<go and not batch:find('rlArrivalOf',go,true) and batch:find('ann.splash(big, small, color, splashS)',go,true))
assert(fn('rlRunFailed'):find('rlArriveClear(true)',1,true))

-- 9. the other arenas. Each stands on ground 95 cm under the height of EVE's centre.
local MID=2    -- a body for whom every arena has its own motion
local GROUND=-95
local function look(c)
    local own={GetAddress=function() return 'skin'..c.addr end,IsValid=function() return true end}
    local mine={GetAddress=function() return 'tint'..c.addr end,IsValid=function() return true end}
    c.skin,c.tint=own,mine
    c.mats={[0]=own,[1]=mine}       -- slot 0 as shipped, slot 1 tinted before the arrival
    c.dither=1
    c.Mesh={IsValid=function() return true end,RelativeLocation={X=1,Y=2,Z=-c.half},
        GetAttachParent=function() return c.loose and {IsValid=function() return false end} or c.CapsuleComponent end,
        K2_SetRelativeLocation=function(m,to,_,_,_)
            if c.loose then c.thrown=true end
            m.RelativeLocation=to
            c.low=math.min(c.low or 0,to.Z+c.half)
            c.climbs=(c.climbs or 0)+1
        end,
        GetNumMaterials=function() return 2 end,GetMaterial=function(_,i) return c.mats[i] end,
        SetMaterial=function(_,i,m) c.mats[i]=m end,
        SetScalarParameterValueOnMaterials=function(_,n,v)
            assert(n=='DitherAmount')
            if c.mats[0]==own then c.mats[0]={GetAddress=function() return 'made'..c.addr end,IsValid=function() return true end} end
            c.dither=v
            did[#did+1]={at=now,what='look',c=c,v=v}
        end}
end
local function man(cls,half,k)
    local c=body(cls,half,k,k)
    c.half,c.k,c.rest=half,k,GROUND+half
    c.at={X=2400,Y=0,Z=c.rest}      -- inside rlGateCheck's reach, which outlives a clear
    c.CapsuleComponent.GetScaledCapsuleHalfHeight=function() return half end
    c.CapsuleComponent.IsValid=function() return true end
    look(c)
    -- it falls at 980 cm/s2 and flies sideways as launched, down to the ground
    local v,t0={X=0,Y=0,Z=0},now
    c.K2_GetActorLocation=function(self)
        local t=now-t0
        local down=(v.Z+math.sqrt(v.Z^2+1960*math.max(0,self.at.Z-self.rest)))/980
        t=math.min(t,down)
        return {X=self.at.X+v.X*t,Y=self.at.Y+v.Y*t,Z=t<down and self.at.Z+v.Z*t-490*t^2 or self.rest}
    end
    c.K2_TeleportTo=function(self,to,rot)
        did[#did+1]={at=now,what='teleport',c=self,to=to,rot=rot}
        self.at,self.jumps,v,t0=to,self.jumps+1,{X=0,Y=0,Z=0},now
        return true
    end
    c.LaunchCharacter=function(self,to,xy,z)
        assert(not self.hidden and z==true and (xy or to.X==0 and to.Y==0))
        local l=self:K2_GetActorLocation()
        self.at,v,t0,self.leapt=l,to,now,now
        self.high=l.Z-self.rest
    end
    c.CharacterMovement={IsFalling=function() return c:K2_GetActorLocation().Z>c.rest+1e-6 end}
    return c
end
local function arena(key)
    fresh()
    env.rlArena={key=key,centre={X=0,Y=0,Z=0},floorZ=key~='e04' and 0 or nil,measured=key~='e04' or nil,gateR=1500}
end
-- the whole look back. No step, effect or capsule of the arrival left
local function whole(list,why)
    for i,c in ipairs(list) do
        assert(not c.hidden and c.dither==1 and c.mats[0]==c.skin and c.mats[1]==c.tint,why..': body '..i..' has not its own look')
        local r=c.Mesh.RelativeLocation
        assert(r.X==1 and r.Y==2 and r.Z==-c.half,why..': body '..i..' stands '..r.Z+c.half..' off its place')
    end
    assert(not next(env.RL_ARRIVE.marks) and not next(env.RL_ARRIVE.grow) and not next(env.RL_ARRIVE.pods)
        and not next(env.RL_ARRIVE.frame),why..': something of the arrival is left')
    for _,d in ipairs(pods) do assert(d.gone,why..': a capsule is left') end
end
local function crowd(n)
    local list={}
    for k=1,n do list[k]=man(k==n and HOG or 'CH_M_NA_19_Blueprint_C',k==n and 140 or 60+k,k) end
    return list
end
for _,key in ipairs({'e04','m11','s04','n05','nk'}) do
    local A=assert(env.RL_ARRIVALS[key],key)
    for _,n in ipairs({1,4,10}) do
        arena(key)
        local list=crowd(n)
        spread(list)
        for _,c in ipairs(list) do assert(c.hidden,key..': shown before its turn') end
        run(112)
        whole(list,key..' '..n)
        one_a_frame()
        assert(not env.soon and not env.booms and not env.puffs,key..': the old arrival plays too')
        local marks=all('fx',A.mark)
        assert(#marks==(A.pod and 1 or math.min(n,4)) and marks[1].at<100.1 and marks[1].loc.Z==GROUND+(A.markUp or 0),key..': marks '..#marks)
        assert(#all('sound',A.markSound)==1,key..': no rising sound')
        -- small ones first, the heavy one last, all in time
        local before=0
        for i,c in ipairs(list) do
            assert(c.shown and c.shown>=before and c.shown<100+(A.first or 0.55)+(A.cloud and A.cloudS or 0)*(i==n and n>1 and 2 or 1)+0.5+0.6,key..': body '..i..' at '..tostring(c.shown))
            before=c.shown
            assert(first(c) and first(c)>=c.shown,key..': no order')
            -- on the ground, at the place both PCs reckon
            local l,places=c:K2_GetActorLocation(),{}
            assert(math.abs(l.Z-c.rest)<1e-6,key..': it hangs')
            for _,d in ipairs(all('teleport')) do if d.c==c then places[#places+1]=d.to end end
            assert(math.abs(l.X-places[1].X)<5 and math.abs(l.Y-places[1].Y)<5,key..': it lands off its place')
        end
        -- in the air or at the hatch it shows inside smoke that had time to get thick
        if A.cloud then
            for i,c in ipairs(list) do
                local at,thick
                for _,d in ipairs(all('teleport')) do if d.c==c and d.at<=c.shown then at=d.to end end
                for _,d in ipairs(all('fx',A.cloud)) do
                    -- 2 m upwind for EVE's size: it drifts over the body while it gets thick
                    local k=200*d.fx.scale/A.cloudScale
                    thick=thick or c.shown-d.at>=A.cloudS-0.1 and c.shown-d.at<A.cloudS+0.6
                        and math.abs(d.loc.X+k-at.X)+math.abs(d.loc.Y-k-at.Y)<200 and math.abs(d.loc.Z-(A.up and at.Z-c.half or GROUND))<20
                end
                assert(thick,key..': body '..i..' of '..n..' shows in the open')
            end
        end
        -- the first one lands once the wave's name is gone
        local lands=all('fx',A.land)
        assert(lands[#lands].at>=100+env.RL_ARRIVE_BANNER_S,key..': lands under the name')
        if n>1 then
            assert(#all('sound',A.heavySound)>=1 and #all('fx',A.heavyLand)>=1 and env.shake and env.shake<=0.35,key..': the heavy one lands like the others')
        end
        for _,c in ipairs(list) do
            if A.up then
                assert(math.abs(c.high-A.up)<20 and (n>1 or #all('fx',A.burst)==1),key..': it does not come from above: '..c.high)
                local at=all('fx',A.burst)[1].loc
                assert(at.Z>GROUND+A.up,key..': no burst up there')
            elseif A.grow=='rise' then assert(c.low==-2*c.half and c.climbs>30 and not c.leapt,key..': it does not climb')
            elseif A.grow=='light' then
                local v={}
                for _,d in ipairs(all('look')) do if d.c==c then v[#v+1]=d.v end end
                -- one material change a frame: ten bodies leave some of them only one step between hidden and whole
                assert(v[1]==0 and #v>=(n>4 and 3 or 4) and v[#v]==1 and v[2]<=v[3] and not c.leapt,key..': it is not built up')
            else assert(c.leapt==c.shown,key..': it does not leap out') end
        end
        if A.burstMs then
            local ends={}
            for _,x in ipairs(stopped) do ends[x.fx]=x.at end
            for _,d in ipairs(all('fx',A.burst)) do assert(ends[d.fx] and ends[d.fx]-d.at<A.burstMs/1000+0.2,key..': a light goes on') end
        end
        -- the capsule: up there, down at the hit, open before the first one comes out of it, gone at the end
        if A.pod then
            assert(#pods==2 and pods[1].path==A.pod.shutMesh and pods[2].path==A.pod.openMesh)
            local shut,open=pods[1],pods[2]
            assert(shut.at.Z==GROUND+1400 and shut.seen>100.6 and shut.moves>15,'the capsule does not fall')
            local hit=all('sound',A.heavySound)[1].at
            local around=0
            for _,d in ipairs(all('fx',A.cloud)) do if d.at<hit+0.2 and d.loc.Z==GROUND then around=around+1 end end
            assert(around>=4,'no smoke all around the capsule: '..around)
            assert(math.abs(hit-101.05)<0.05 and open.seen>hit and open.seen<list[1].shown and shut.gone>=open.seen,'the hit is off')
            assert(open.gone>106 and open.gone<109,'the capsule stays')
            for _,c in ipairs(list) do
                local gate=marks[1].loc
                local from=all('teleport')
                for _,d in ipairs(from) do if d.c==c then c.out=d.to end end
                assert(math.abs(math.sqrt((c.out.X-gate.X)^2+(c.out.Y-gate.Y)^2)-160)<1,'it does not come out of the capsule')
            end
        end
    end
    -- the same places on two PCs, whatever order the bodies come in
    local seen
    for _,turn in ipairs({false,true}) do
        arena(key)
        local list=crowd(5)
        local got={}
        if turn then list[1],list[4]=list[4],list[1] end
        spread(list)
        run(112)
        for _,c in ipairs(list) do local l=c:K2_GetActorLocation() got[c.k]=string.format('%.0f %.0f',l.X,l.Y) end
        got=table.concat(got,'|')
        seen=seen or got
        assert(seen==got,key..': two PCs place the wave differently')
    end
    -- one just back from retirement: moved to its gate a second after its return, then the arena's own arrival
    arena(key)
    local list=crowd(3)
    env.rlUnretiredAt={[list[MID].addr]=99.65}
    list[MID].at={X=700,Y=300,Z=list[MID].rest}
    spread(list)
    run(100.6)
    assert(list[MID].jumps==0 and list[MID].hidden,key..': it is moved right after its return')
    run(112)
    whole(list,key..' back')
    local l=list[MID]:K2_GetActorLocation()
    assert(math.abs(l.X-700)>100 and first(list[MID]) and (A.grow or list[MID].leapt),key..': a re-used body stays where it was')
    assert(#all('fx',A.mark)==(A.pod and 1 or 3),key..': marks '..#all('fx',A.mark))
    -- it walks off its mark while it is hidden (the order to go for EVE reaches it there): it comes up on its mark
    arena(key)
    list=crowd(1)
    spread(list)
    run(100+(A.first or 0.55)-0.1)
    local gate=list[1].at
    list[1].at={X=gate.X-250,Y=gate.Y,Z=list[1].rest}
    run(112)
    local stands=list[1]:K2_GetActorLocation()
    assert(math.abs(stands.X-gate.X)<5 and math.abs(stands.Y-gate.Y)<5,key..': it comes up beside its mark')
    if A.grow then for _,p in ipairs({A.burst,A.heavyLand,A.land}) do for _,d in ipairs(all('fx',p)) do
        assert(math.abs(d.loc.X-gate.X)<1 and d.loc.Z==GROUND,key..': an effect beside its mark')
    end end end
    -- a big batch at 30 fps: nobody is late, the heavy one is the last. No body shows and vanishes again, even when 20
    -- are too many for the time
    fps=30
    for _,n in ipairs({7,10,14,20}) do
        arena(key)
        list=crowd(n)
        spread(list)
        run(114)
        whole(list,key..' at 30 fps, '..n)
        one_a_frame()
        assert(n==20 or not logged('shown late'),key..' at 30 fps: one of '..n..' is late')
        for i=1,n-1 do assert(n==20 or list[i].shown<list[n].shown,key..' at 30 fps: the heavy one of '..n..' is not the last') end
        for _,d in ipairs(all('look')) do assert(d.v>0 or not d.c.shown or d.at<=d.c.shown,key..': a body shows and vanishes again') end
    end
    fps=60
    -- cut short at any moment: sbo off, a run reset, EVE's death (the bodies are whole), a map load (nothing is touched)
    for i=1,30 do
        arena(key)
        list=crowd(4)
        spread(list)
        run(100+i*0.08)
        env.rlHideClear('test',true)
        local n=#did
        whole(list,key..' cut at '..i*0.08)
        run(112)
        assert(#did==n,key..': a step runs on after a clear')
    end
    arena(key)
    list=crowd(4)
    spread(list)
    run(101.2)
    env.rlLoadCount=2
    env.rlHideClear('map load',false)
    local n,moves=#did,pods[1] and pods[1].moves
    run(112)
    assert(#did==n and #stopped<=4 and (not pods[1] or pods[1].moves==moves),key..': the old map is touched')
    -- retired while it arrives: hidden, with its own look for the next wave
    arena(key)
    list=crowd(1)
    spread(list)
    run(100+(A.first or 0.55)+(A.cloud and A.cloudS or 0)+0.3)
    env.rlRetired={[list[1].addr]=true}
    run(112)
    whole(list,key..' retired')
    -- nothing in memory, then only the capsule or the burst missing: all shown, on the ground, going for EVE
    for _,gone in ipairs({'all',A.burst,A.pod and A.pod.openMesh or A.land}) do
        arena(key)
        missing[gone]=true
        list=crowd(4)
        spread(list)
        run(112)
        whole(list,key..' without '..gone)
        assert(#pods==0 or gone==A.burst,'half a capsule')
        for _,c in ipairs(list) do assert(c.shown<102.6 and first(c) and c:K2_GetActorLocation().Z==c.rest,key..' without '..gone) end
        if gone=='all' then assert(#all('fx')==0 and #all('sound')==0,'something is loaded') end
    end
    -- the test switches
    for _,kind in ipairs({'show','leap','plain'}) do
        arena(key)
        env.RL_ARRIVE_KIND=kind
        list=crowd(3)
        spread(list)
        run(112)
        whole(list,key..' '..kind)
        assert(kind~='leap' or list[1].leapt,key..': no leap')
        assert(kind~='plain' or not list[1].leapt and #all('look')==0 and not list[1].climbs,key..': not plain')
    end
    -- without its entry the arena has the old arrival
    arena(key)
    env.RL_ARRIVALS[key]=nil
    list=crowd(2)
    spread(list)
    run(112)
    whole(list,key..' without its entry')
    assert(env.soon==1 and #all('fx')==0 and list[1].shown,key..': no old arrival')
    env.RL_ARRIVALS[key]=A
    for _,f in ipairs({'mark','markSound','burst','burstSound','land','landSound','heavyLand','heavySound'}) do
        assert(not A[f] or wanted[A[f]],key..' '..f)
    end
end
-- the second batch of a wave comes 3 s later, while the first capsule stands: its own capsule is at another gate, the
-- same one on both PCs. Without the meshes its bodies do not land on the first ones' places
for n=1,8 do
    arena('s04')
    spread(crowd(n))
    run(103)
    spread(crowd(3))
    run(103.5)
    assert(#pods==4 and not (pods[2].gone),'no second capsule')
    assert(math.abs(pods[1].at.X-pods[3].at.X)+math.abs(pods[1].at.Y-pods[3].at.Y)>300,'a capsule lands in the last one, first batch '..n)
    run(114)
end
arena('s04')
missing[env.RL_ARRIVALS.s04.pod.openMesh]=true
do
    local a,b=crowd(4),crowd(4)
    spread(a)
    spread(b)
    run(114)
    for _,x in ipairs(a) do for _,y in ipairs(b) do
        assert(math.abs(x.at.X-y.at.X)+math.abs(x.at.Y-y.at.Y)>100,'without a capsule two bodies share a place')
    end end
end
-- the game puts a body back on its spawn point 1.85 s after its wave: it comes in again. The first arrival's late show
-- stays away from the second one, which shows inside its own smoke
arena('e04')
local twice=man(HOG,95,1)
spread({twice})
run(101.85)
assert(twice.shown,'the first arrival never showed')
twice.shown=nil
spread({twice})
run(106)
do
    local clouds=all('fx',env.RL_ARRIVALS.e04.cloud)
    assert(twice.shown and not logged('shown late') and twice.shown-clouds[#clouds].at>=env.RL_ARRIVALS.e04.cloudS-0.1,
        'the first arrival shows the second one too early')
end
-- the Nest's diggers keep the desert's shows, standing where they are shown
arena('n05')
local digger=man(ANT,60,1)
spread({digger})
run(112)
assert(#all('row')==1 and all('row')[1].id==9106001 and not digger.climbs and digger.at.Z<digger.rest+3)
-- it dies on its way up and the game takes its mesh off: left alone
arena('n05')
local corpse=man('CH_M_NA_19_Blueprint_C',60,1)
spread({corpse})
run(101.3)
corpse.loose=true
local climbs=corpse.climbs
run(112)
assert(climbs>5 and corpse.climbs==climbs and not corpse.thrown,'a corpse is moved')
-- SP's loop runs the moves each frame.
assert(s:find('if RL_ARRIVE and next(RL_ARRIVE.frame) then rlArriveFrame() end',1,true))
print('arrivals_test ok')
