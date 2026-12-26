-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the picks every player of a run must share (rlRunRandom). Two games with one run id
-- roll the same modifiers, strains, splits, extra enemies with their places and Omega sub-boss colour on waves 1 to 20 with 2, 3 and 4
-- players, whatever their own random numbers, enemy order and enemy addresses are. A player alone gets other picks each run.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local GEN=dofile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/generated.lua')
-- A function of the source as a global of env, also one that is local there. Each text is searched once.
local found={}
local function fn(name)
    if found[name] then return found[name] end
    local at=s:find('\nfunction '..name..'(',1,true) or s:find('\nlocal function '..name..'(',1,true)
    local stop=assert(s:find('\nend\n',assert(at,name)+1,true),name..' end')
    found[name]=s:sub(at+1,stop+4):gsub('^local ','')
    return found[name]
end
local function part(pat)
    found[pat]=found[pat] or (assert(s:match(pat),pat):gsub('^local ',''))
    return found[pat]
end

-- One player's game. o: run (her own run id), party (the host's, when hers differs), players, noise (her random seed),
-- omega. addr: where her enemies' addresses start.
local function game(o)
    local g=setmetatable({},{__index=_G})
    local timers,sent={},{}
    math.randomseed(o.noise)
    g.GEN,g.RL_FLAGS,g.ann,g.hz=GEN,nil,nil,nil
    g.log,g.dlog,g.rlCrumb,g.dumpOnce,g.resetLook,g.rlSawTier,g.rlAddBlinker,g.applyEveSpeed=
        function() end,function() end,function() end,function() end,function() end,function() end,function() end,function() end
    g.safe=function(_,run) run() end
    g.try=function(run) local ok,v=pcall(run) if ok then return v end end
    g.ExecuteInGameThread=function(run) run() end
    g.ExecuteWithDelay=function(ms,run) assert(math.type(ms)=='integer',ms) timers[#timers+1]=run end
    g.className=function(c) return c.cls end
    g.taSfx=function() end
    g.rlRunZoneEvent=function() return true end
    g.runZoneEvent=function(_,row) sent[#sent+1]=row return true end
    g.rlRunShared=function() return o.players>=2 end
    g.rlOnlinePlayers=function() return o.players end
    g.rlFinalChallenge,g.rlDifficulty,g.DIFFICULTIES=o.omega,4,{{cap=2},{cap=3},{cap=4},{cap=5},{cap=5}}
    g.TIERS={} for i=1,6 do g.TIERS[i]={name=tostring(i)} end
    g.applyTier=function(c,t) c.tier=t end
    g.rlSetMobSpeed=function() end
    g.rlSbo={run=o.run,party=o.party}
    g.rlRunActive,g.rlLoadCount,g.rlLoopStartGen=true,1,1
    g.rlMods,g.rlModRolled,g.rlOwnMods,g.rlMobSpeedMul,g.RL_MODSPEED_MAX={},{},{},1.0,1.45
    g.lastTier,g.TA={},{splitIdx=o.noise%7,pending={}}
    g.ARENA,g.WAVES_TO_WIN={X=500,Y=600,Z=70},20
    g.getPawn=function() return {K2_GetActorLocation=function() return {X=o.noise,Y=0,Z=0} end} end
    local foes={}
    g.RL_SBO_ARRIVE=function() return {foes=foes} end
    for _,text in ipairs({part('\n(RL_ARRIVE_KEYS_S = [%d.]+)'),part('\n(local MOD_OFF = [^\n]+)'),part('\n(local MOD_WAVES = [^\n]+)'),
        part('\n(local RL_HURT_ROWS = {.-\n})'),part('\n(local RL_HURT_MAX = %d+)'),part('\n(rlBodyKey = {})'),part('\n(RL_TEAM_CARD_LAST = %d+)'),
        part('\n(RL_WAVE1_SIZE, RL_ARENA_MAX, RL_EXTRAS_WAIT_TRIES = [^\n]+)')}) do
        assert(load(text,text,'t',g))()
    end
    for _,name in ipairs({'rlRunId','rlRunRandom','rlModSlowsGroup','rlMobSpeedSet','rlModInstead','rlModsCompatible','rlTeamMods','rlModFits','rlModPick','rlAddModifier','rlEveRows','rlDownClear','rlDownRespawn','rlRevived','rollModifier','rlCardRun','rlCardFits',
        'rlTakeCard','rlHostCard','rlTeamCardDue','rlModMobKnobs',
        'rlArriveKeys','rlArriveOrder','rlArriveLive','rlBodyKeys','rlBodyRandom','tierRange','shuffle','promoteWave',
        'rlHzTierUp','rlOmegaSpeed','rlJoinCatchUp','onWaveCounted','rlJoinedNow','rlJoinAtWave','rlPh','taSplit','rlExtraCount','rlWaveSize','rlWaveExtras','rlWaveTopUp'}) do
        assert(load(fn(name),name,'t',g))()
    end
    -- The size part of the real one needs a real body.
    g.rlModMobKnobs=function(mobs) for _,c in ipairs(mobs) do c.up=g.rlBodyRandom(c,'mod tier up') end end
    local next_addr=o.addr or 100
    -- The wave's enemies as this game hands them over: order is the order of their places in it, keyless those whose
    -- spawn key never comes.
    function g.wave_of(w,order,keyless)
        local list={}
        for _,k in ipairs(order) do
            next_addr=next_addr+(o.step or 1)
            local c={k=k,cls=k%2==0 and 'HOG' or 'ANT',addr=next_addr,IsValid=function() return true end}
            c.GetAddress=function() return c.addr end
            c.K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end
            if not keyless then foes[c.addr]={spawn=1692000000+w*100+k,index=k%3} end
            list[#list+1]=c
        end
        g.wave=w
        g.promoteWave(list,w)
        local due=timers timers={}
        for _,run in ipairs(due) do run() end
        return list
    end
    -- What this game picks for wave w, as text.
    function g.pick(w,order)
        local out={}
        if w==5 or w==15 then g.rollModifier(w) out[#out+1]='mod '..g.rlMods[#g.rlMods].name end
        local list=g.wave_of(w,order)
        table.sort(list,function(a,b) return a.k<b.k end)
        for _,c in ipairs(list) do
            sent={}
            g.taSplit(c)
            out[#out+1]=string.format('%d:%s %.6f %.6f %s',c.k,c.tier or '-',c.up,g.rlBodyRandom(c,'split'),table.concat(sent,','))
        end
        sent,g.TA.pending,g.TA.splitIdx={}, {},o.noise%7 -- Her own splits so far.
        g.rlWaveBodies=list
        g.rlExtraWave=-1
        g.rlWaveExtras(w)
        local at={}
        for _,j in ipairs(g.TA.pending) do at[#at+1]=string.format('%.1f %.1f %.1f',j.loc.X,j.loc.Y,j.loc.Z) end
        out[#out+1]=table.concat(sent,',')..(o.players>=2 and ' at '..table.concat(at,' ') or '')
        g.places=at
        return table.concat(out,' | ')
    end
    return g
end

-- 1. The dice: the party's run id counts, not a guest's own. They spread over 0 to 1. No run id: random.
local host,guest=game({run='sp-1',players=2,noise=1}),game({run='76561-2-9',party='sp-1',players=2,noise=2})
assert(host.rlRunId()=='sp-1' and guest.rlRunId()=='sp-1')
local seen,low,high={},1,0
for i=1,4000 do
    local a=host.rlRunRandom('x',i)
    assert(a==guest.rlRunRandom('x',i) and a>=0 and a<1)
    seen[math.floor(a*10)]=(seen[math.floor(a*10)] or 0)+1
    low,high=math.min(low,a),math.max(high,a)
end
for i=0,9 do assert(seen[i]>320 and seen[i]<480,'tenth '..i..' got '..seen[i]) end
assert(host.rlRunRandom('x',1)~=host.rlRunRandom('y',1) and host.rlRunRandom('x',1)~=host.rlRunRandom('x',1,1))
host.rlSbo=nil
assert(host.rlRunRandom('x',1)~=host.rlRunRandom('x',1),'no run id: not random')
assert(s:find('run = rlRunId,',1,true),'the hazards use another run id')

-- 2. Two games of one run agree on each wave with 2, 3 and 4 players.
local function backwards(t) local o={} for i=#t,1,-1 do o[#o+1]=t[i] end return o end
local plans={}
for players=2,4 do
    for run=1,12 do
        local a=game({run='sp-'..run,players=players,noise=run})
        -- Her enemies come in another order, at addresses some of which had another strain before.
        local b=game({run='own-'..run,party='sp-'..run,players=players,noise=5000+run,addr=7000,step=-1})
        for i=6900,7000 do b.lastTier[i]=5 end
        local all={}
        for w=1,20 do
            local order={} for k=1,3+w%5 do order[k]=k end
            local x,y=a.pick(w,order),b.pick(w,backwards(order))
            assert(x==y,string.format('%d players, run %d, wave %d:\n%s\n%s',players,run,w,x,y))
            all[#all+1]=x
        end
        plans[table.concat(all)]=true
    end
end
local n=0 for _ in pairs(plans) do n=n+1 end
assert(n==36,'only '..n..' different runs of 36')

-- 3. A wave that comes in two parts in one game: each enemy has the strain it has in the other game.
for run=1,20 do
    local a,b=game({run='sp-'..run,players=2,noise=1}),game({run='sp-'..run,players=2,noise=2})
    local whole=a.wave_of(8,{1,2,3,4,5})
    local got={}
    for _,order in ipairs({{4,1},{5,3,2}}) do for _,c in ipairs(b.wave_of(8,order)) do got[c.k]=c end end
    for _,c in ipairs(whole) do assert(c.tier==got[c.k].tier,'run '..run..': enemy '..c.k) end
end
-- No enemy list at all: the wave's classes still get the same strains in both games.
do
    local function strains(noise,order)
        local t={}
        for _,c in ipairs(game({run='sp-3',players=2,noise=noise}).wave_of(9,order,true)) do t[#t+1]=c.cls..(c.tier or '-') end
        table.sort(t)
        return table.concat(t,' ')
    end
    assert(strains(1,{1,2,3,4,5})==strains(2,{5,3,4,1,2}),'without spawn keys the strains differ')
end
-- A shared wave still has about its share of strains, none below the lowest one of the wave.
do
    local g,count,all=game({run='sp-5',players=2,noise=1}),0,0
    for i=1,100 do
        g.rlSbo.run='sp-'..i
        for _,c in ipairs(g.wave_of(6,{1,2,3,4,5})) do
            all=all+1
            if c.tier then count=count+1 local lo,top=g.tierRange(6) assert(c.tier>=lo and c.tier<=top) end
        end
    end
    assert(math.abs(count/all-0.72)<0.06,'wave 6 has '..count..' strains of '..all)
end
-- The map changes before the 0.3 s are over: no strain reaches a freed enemy.
do
    local g=game({run='sp-5',players=2,noise=1})
    local due
    g.ExecuteWithDelay=function(_,run) due=run end
    g.applyTier=function() error('a strain after the map load') end
    local list=g.wave_of(9,{1,2,3})
    assert(list and due)
    g.rlLoadCount=2
    due()
end

-- 4. Alone: the old rule at once (a guaranteed share of the wave, a used body keeps its strain), other picks each run.
do
    local g=game({run='sp-1',players=1,noise=3})
    g.ExecuteWithDelay=function() error('a player alone waits for the spawn keys') end
    for w=2,20 do
        local list,count=g.wave_of(w,{1,2,3,4,5}),0
        for _,c in ipairs(list) do if c.tier then count=count+1 end end
        assert(count==math.floor(5*math.min(0.90,0.40+(w-2)*0.08)+0.5),'wave '..w..': '..count)
        assert(next(g.rlBodyKey)==nil)
    end
    local mods,spots={},{}
    for i=1,30 do
        local one=game({run='sp-'..i,players=1,noise=1})
        one.pick(1,{1}) spots[table.concat(one.places,' ')]=true
        one.rollModifier(5) mods[one.rlMods[1].name]=true
    end
    n=0 for _ in pairs(mods) do n=n+1 end
    assert(n>=15,'only '..n..' modifiers in 30 runs')
    n=0 for _ in pairs(spots) do n=n+1 end
    assert(n==30,'only '..n..' different first waves in 30 runs')
end

-- 5. The extra enemies of a wave: no spawn row twice, so each one has its own key for the shared fight.
for run=1,200 do
    local g=game({run='sp-'..run,players=4,noise=run})
    local rows,twice={},nil
    g.runZoneEvent=function(_,row) twice=twice or rows[row] rows[row]=true return true end
    g.wave=1
    g.rlWaveExtras(1)
    assert(not twice,'run '..run..': a row twice')
end

-- 6. Their places: 9 to 14 m around the arena's centre on its floor in a shared run, around EVE for a player alone.
for players=1,2 do
    local g=game({run='sp-8',players=players,noise=9000})
    g.rlArena={prefix='RL2_',floorZ=-300}
    g.wave=1
    assert(g.rlWaveExtras(1)>=2)
    for _,j in ipairs(g.TA.pending) do
        local x,y,z=9000,0,0
        if players==2 then x,y,z=500,600,-240 end
        local far=math.sqrt((j.loc.X-x)^2+(j.loc.Y-y)^2)
        assert(far>=899 and far<=1401 and j.loc.Z==z,players..' players: '..far)
    end
end

-- 7. A late joiner. She has the host's modifiers, one life and Omega's enemy speed. A second join adds nothing.
for _,joined in ipairs({2,5,7,16,19}) do
    for run=1,20 do
        local a=game({run='sp-'..run,players=1,noise=run,omega=true})
        local b=game({run='sp-'..run,players=2,noise=99,omega=true})
        a.rlSbo.role='host'
        a.rlOmegaSpeed()
        for w=1,joined do a.onWaveCounted(w) end -- The host was alone.
        b.rlCoop={hostMod=function(w) return a.rlModRolled[w] end}
        local lives=0
        b.rlRunZoneEvent=function(_,row) if row=='RL_AE_NoRevive' then lives=lives+1 end return true end
        assert(b.rlJoinAtWave(joined))
        assert(b.rlJoinAtWave(joined) and b.wave==joined-1 and b.rlJoined==joined)
        b.onWaveCounted(joined)
        assert(lives==1 and #a.rlMods==#b.rlMods and #a.rlMods==(joined>=15 and 2 or joined>=5 and 1 or 0))
        for i,d in ipairs(a.rlMods) do assert(b.rlMods[i]==d,'run '..run..': another modifier') end
        assert(math.abs(a.rlMobSpeedMul-b.rlMobSpeedMul)<1e-9,a.rlMobSpeedMul..' and '..b.rlMobSpeedMul)
    end
end
-- With no line of the host she rolls it from the run id.
do
    local a,b=game({run='sp-4',players=2,noise=1}),game({run='own',party='sp-4',players=2,noise=2})
    a.onWaveCounted(5)
    b.rlJoinAtWave(7)
    assert(#b.rlMods==1 and b.rlMods[1]==a.rlMods[1] and b.rlModRolled[5]==a.rlModRolled[5])
end

-- 8. Upgrade cards. Each player's own card stays out of the shared rolls. The enemy card is on both sides of the state
-- line: one who joins after wave 10 gets it, before wave 15's roll, once.
local PLACE={}
for i,d in ipairs(GEN.MODS) do PLACE[d.name]=i end
do
    local own={}
    for i,d in ipairs(GEN.MODS) do
        if #d.mobs==0 and d.mobSpeed==1 and not d.mobScale and not d.tierUp and d.name~='Tachy Unbound' then own[#own+1]=i end
    end
    for run=1,60 do
        local a=game({run='sp-'..run,players=2,noise=1})
        local b=game({run='own-'..run,party='sp-'..run,players=2,noise=2})
        local both={a,b}
        for k,x in ipairs(both) do
            x.wave=4
            local fits=x.rlCardFits(false)
            assert(not fits(x.rlModPick(5)),'run '..run..": her card is the next wave's random modifier")
            local card=own[(run*k*7)%#own+1]
            if fits(card) then assert(x.rlTakeCard(card,4,false) and x.rlOwnMods[GEN.MODS[card].name]) end
            assert(not x.rlTakeCard(card,14,false) or #x.rlMods==1)
        end
        for _,x in ipairs(both) do x.onWaveCounted(5) end
        assert(a.rlModRolled[5]==b.rlModRolled[5],'run '..run..': wave 5 differs with the own cards')
        local team=PLACE['Bullet Hell']
        if a.rlModRolled[5]~=team then
            for _,x in ipairs(both) do x.wave=11 assert(x.rlTakeCard(team,10,true)==12 and not x.rlTakeCard(team,10,true)) end
        end
        for _,x in ipairs(both) do x.onWaveCounted(15) end
        assert(a.rlModRolled[15]==b.rlModRolled[15],'run '..run..': wave 15 differs with the own cards')
        local late=game({run='late',party='sp-'..run,players=2,noise=3})
        late.rlCoop={hostMod=function(w) return w~=5 and w~=15 and a.rlModRolled[w] or nil end}
        late.rlJoinAtWave(16)
        assert(late.rlModRolled[12]==a.rlModRolled[12] and late.rlModRolled[15]==a.rlModRolled[15],'run '..run..': late')
        local held=#late.rlMods
        assert(not late.rlHostCard() and #late.rlMods==held)
        for _,x in ipairs({a,b,late}) do
            local names={}
            for _,d in ipairs(x.rlMods) do assert(not names[d.name],d.name..' twice'); names[d.name]=true end
        end
    end
end
-- The enemy card goes on at the count of one wave in every game, whenever the result comes in the wave before. The bodies
-- of the wave the vote ended in get nothing of it in any game: no speed, size, strain or effect.
do
    local place=PLACE['Beta Overflow']
    local function player(role)
        local g=game({run=role,party='sp-1',players=2,noise=1})
        g.rows,g.wave={},11
        g.rlRunZoneEvent=function(_,row) g.rows[#g.rows+1]=row return true end
        return g
    end
    local host,near,lost,late=player('a'),player('b'),player('c'),player('d')
    local splash
    host.ann={splash=function(big,small) splash=big..' '..small end,setMods=function() end}
    local on=host.rlTakeCard(place,10,true)
    assert(on==12 and splash:find('^BETA OVERFLOW From wave 12: '),splash)
    assert(near.rlTakeCard(place,10,true,on)==12)
    for _,g in ipairs({host,near}) do
        assert(#g.rlMods==0 and g.rlMobSpeedMul==1 and #g.rows==0,'the card is on in the middle of a wave')
    end
    -- lost: her result line never came. late: she joins at that wave. Both have the host's state line.
    for _,g in ipairs({lost,late}) do g.rlCoop={hostMod=function(w) return host.rlModRolled[w] end} end
    late.rlJoinAtWave(12)
    assert(#late.rlMods==(late.rlModRolled[5] and 1 or 0),'a late joiner has the card before its wave')
    for i,g in ipairs({host,near,lost,late}) do
        g.onWaveCounted(12)
        local n=0
        for _,d in ipairs(g.rlMods) do if d==GEN.MODS[place] then n=n+1 end end
        assert(n==1 and g.rlMobSpeedMul>=1.25,'player '..i..' has no card at the count of wave 12')
        local rows=#g.rows
        g.onWaveCounted(13)
        assert(#g.rlMods==(g==late and late.rlModRolled[5] and 2 or 1) and #g.rows==rows,'twice')
    end
    -- The next count is close: the wave is won. A guest may hear the result after it, so the card waits one more wave.
    host=player('a'); host.RL_NATIVE_CLEARED={[11]=true}
    assert(host.rlTakeCard(place,10,true)==13)
    host.onWaveCounted(12) assert(#host.rlMods==0)
    host.onWaveCounted(13) assert(#host.rlMods==1)
    -- It is on before wave 15's random modifier.
    host=player('a'); host.wave,host.RL_NATIVE_CLEARED=14,{[14]=true}
    assert(host.rlTakeCard(place,10,true)==14)
    host.onWaveCounted(15) assert(host.rlMods[1]==GEN.MODS[place] and #host.rlMods==2)
end
-- A random modifier that is already her own card is the team's from then on and works once.
do
    local g=game({run='sp-1',players=2,noise=1})
    g.rlTakeCard(PLACE['Glass Cannon'],4,false)
    g.rlAddModifier(PLACE['Glass Cannon'],5,true)
    assert(#g.rlMods==1 and #g.rlTeamMods()==1)
end
-- A card taken while she is down: its EVE effects reach her once she stands up, with those of the cards from before. Each
-- row goes once. Nothing is sent to the down pawn, or after the run, or when she is down again.
for _,up in ipairs({'respawn','revive'}) do
    local g=game({run='sp-1',players=2,noise=1})
    local rows,due,speeds={},{},0
    g.rlRunZoneEvent=function(_,row) rows[#rows+1]=row return true end
    g.applyEveSpeed=function() speeds=speeds+1 end
    g.ExecuteWithDelay=function(_,run) due[#due+1]=run end
    local function stand()
        if up=='respawn' then assert(g.rlDownRespawn('respawn')) else assert(g.rlRevived(1)) end
    end
    g.rlTakeCard(PLACE['Last Stand'],4,false)
    g.rlDown,rows=true,{}
    assert(g.rlTakeCard(PLACE['Burst Junkie'],14,false) and #rows==0,'effects sent to a down pawn')
    stand()
    assert(#due==1 and #rows==0) speeds=0 due[1]()
    local n={}
    for _,r in ipairs(rows) do n[r]=(n[r] or 0)+1 end
    for _,name in ipairs({'Last Stand','Burst Junkie'}) do
        for _,r in ipairs(GEN.MODS[PLACE[name]].eve) do assert(n[r]==1,up..': '..name..' has '..tostring(n[r])..' of '..r) end
    end
    assert(speeds==1)
    for _,k in ipairs({'rlDown','rlRunOver'}) do
        rows,g.rlDown={},true
        stand() g[k]=true due[#due]() g[k]=nil
        assert(#rows==0,k)
    end
end
-- No card slows the enemies of a shared run. Alone it may.
for players=1,2 do
    local g=game({run='sp-1',players=players,noise=1})
    g.wave=10
    assert(g.rlCardFits(true)(PLACE['Time Dilation'])==(players==1),players..' players')
    g.rlSbo.role='host'
    assert(not g.rlCardFits(true)(PLACE['Time Dilation']),'a host alone: a friend may join his run')
end
-- One who has it all the same: it slows no enemy from the wave on at which another player is there. Omega's speed stays.
do
    local o={run='sp-1',players=1,noise=1,omega=true}
    local g=game(o)
    g.rlOmegaSpeed()
    g.rlAddModifier(PLACE['Time Dilation'],5,true)
    assert(math.abs(g.rlMobSpeedMul-1.02)<1e-9)
    o.players=2 g.onWaveCounted(6)
    assert(g.rlMobSpeedMul==1.2,'two players with slowed enemies: '..g.rlMobSpeedMul)
end
-- The shared roll gives her own card: she gets another own modifier with its splash, none she was offered. Her partner
-- gets the rolled one. Both still agree on the shared modifiers.
do
    local swaps=0
    for run=1,40 do
        local a,b=game({run='sp-'..run,players=2,noise=1}),game({run='own',party='sp-'..run,players=2,noise=2})
        a.wave=14
        local rolled=a.rlModPick(15)
        local C=require('online.modes.sp.cards.cards')
        if C.kind(GEN.MODS[rolled])=='own' then
            swaps=swaps+1
            assert(b.rlTakeCard(rolled,4,false))
            local splashes,offered={},{}
            b.ann={splash=function(big) splashes[#splashes+1]=big end,setMods=function() end}
            b.ExecuteWithDelay=function(_,fn) fn() end
            for i,d in ipairs(GEN.MODS) do if C.kind(d)=='own' and i%2==0 then offered[i]=true end end
            b.RL_SBO_CARD_OFFERED=function(i) return offered[i]==true end
            a.onWaveCounted(15) b.onWaveCounted(15)
            assert(#a.rlMods==1 and #b.rlMods==2,'run '..run..': she has '..#b.rlMods..' modifiers')
            local new=b.rlMods[2]
            assert(new~=b.rlMods[1] and C.kind(new)=='own' and not offered[PLACE[new.name]],new.name)
            assert(splashes[1]==new.name:upper() and #b.rlTeamMods()==1 and b.rlTeamMods()[1]==a.rlMods[1])
            -- None left: she still sees which one it was.
            local c=game({run='own',party='sp-'..run,players=2,noise=3})
            c.rlTakeCard(rolled,4,false)
            c.ann,c.RL_SBO_CARD_OFFERED=b.ann,function() return true end
            splashes[1]=nil c.onWaveCounted(15)
            assert(#c.rlMods==1 and splashes[1]==GEN.MODS[rolled].name:upper())
        end
    end
    assert(swaps>=5,swaps..' runs with an own card')
end
-- Cards belong to a wave run she plays: none at the title, in a raid, while she waits, once it is won or lost, in a load.
do
    local g=game({run='sp-1',players=1,noise=1})
    local raid,held=false,false
    g.rlSboRun,g.rlRaidLive,g.rlJoinHeld,g.RL_NATIVE_CLEARED,g.wave=true,function() return raid end,function() return held end,{[4]=true},4
    local r=g.rlCardRun()
    assert(r.id=='sp-1' and r.wave==4 and r.cleared and r.joined==1)
    g.rlJoined,g.wave=5,5
    r=g.rlCardRun()
    assert(r.wave==5 and not r.cleared and r.joined==5)
    raid=true assert(g.rlCardRun()==nil) raid=false
    held=true assert(g.rlCardRun()==nil) held=false
    for _,k in ipairs({'rlRunOver','rlVictory','rlLoadInProgress'}) do
        g[k]=true assert(g.rlCardRun()==nil,k) g[k]=nil
    end
    assert(g.rlCardRun())
    g.rlRunOver=true assert(not g.rlTakeCard(1,14,false)) g.rlRunOver=nil
    g.wave=0 assert(g.rlCardRun()==nil) g.wave=5
    g.rlRunActive=false assert(g.rlCardRun()==nil and not g.rlTakeCard(1,14,false))
end
-- A new run starts with no card of the last one.
assert(s:find('rlMods, rlModRolled, rlOwnMods, rlMobSpeedMul, rlTeamCard = {}, {}, {}, 1.0, nil',1,true))

-- 9. The picks main.lua makes inline: Omega's sub-boss colour and the split go through the run's dice.
assert(s:find('or 1 + math.floor(rlRunRandom("boss tier", boss.def.wave) * 6)',1,true))
assert(s:find('if rlBodyRandom(c, "split") < (RL_SPLIT_CHANCE or 0.2) then',1,true))
assert(fn('rlModMobKnobs'):find('if rlBodyRandom(c, "mod tier up") < tu then',1,true))
print('online/modes/sp/legacy/shared_picks_test ok')
