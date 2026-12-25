-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SP's hazard plan (legacy/hazards.lua) comes from the run id: every player's game has the same hazard on the same wave.
-- A player who joins partway gets the rest of that plan. A hazard whose wave ends before its start does not start.
-- Fake engine: only what these paths call.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,queue,rows,world_speed,players,id=0,{},{},1.0,1,'sp-1'
local dummy={IsValid=function() return true end,GetAddress=function() return 7 end,GetWorld=function() return {} end,
    K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,CustomTimeDilation=1.0,CharacterMovement={GravityScale=1.0}}
-- any: every widget, class and texture the banner asks for. A call, a field or a sum on it gives a harmless value.
local any={}
local one=function() return 1 end
setmetatable(any,{__index=function(_,k) if type(k)~='number' then return any end end,__newindex=function() end,__call=function() return any end,
    __add=one,__sub=one,__mul=one,__div=one,__unm=one,__lt=function() return false end,__le=function() return false end})
local statics={IsValid=function() return true end,SetGlobalTimeDilation=function(_,_,v) world_speed=v end,
    PlayWorldCameraShake=function() end}
local G=setmetatable({
    os=setmetatable({clock=function() return now end},{__index=os}),
    ExecuteWithDelay=function(ms,fn) queue[#queue+1]={at=now+ms/1000,fn=fn} end,
    ExecuteInGameThread=function(fn) fn() end,
    RegisterKeyBind=function() end,Key={},ModifierKey={},
    StaticFindObject=function(p) return p:find('GameplayStatics',1,true) and statics or any end,
    FindFirstOf=function() end,FindAllOf=function() end,StaticConstructObject=function() return any end,
    FName=function(s) return s end,FText=function(s) return s end,
    rlGetPC=function() return {Pawn=dummy} end,
    rlRunShared=function() return players>=2 end,
    rlRunZoneEvent=function(kind,row) rows[#rows+1]=row end,
},{__index=_G})
local H=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/hazards.lua','t',G))()
for _,name in ipairs({'ensureFx','refreshFire'}) do H[name]=function() end end -- the effect search is not under test
H.init({dir='nowhere',run=function() return id end,log=function() end,alive=function() return {dummy} end,inRun=function() return true end,
    valid=function(o) return o~=nil and (o.IsValid==nil or o:IsValid()) end,
    try=function(f) local ok,v=pcall(f); if ok then return v end end,
    safe=function(_,f) pcall(f) end})

local function run(seconds)
    local till=now+seconds
    while true do
        table.sort(queue,function(a,b) return a.at<b.at end)
        if not queue[1] or queue[1].at>till then break end
        local e=table.remove(queue,1)
        now=math.max(now,e.at); e.fn()
    end
    now=till
end
-- One game's run: the hazard each wave from first to last gets.
local function play(run_id,n,first,noise)
    H.stop('test'); queue,rows={},{}
    id,players=run_id,n
    math.randomseed(noise)
    H.plan,H.order,H.planFor={},{},nil
    if first==1 then H.onWave(1,false); run(20) end
    local got={}
    for w=math.max(first,2),20 do
        H.onWave(w,w==10 or w==20); run(10)
        got[w]=H.active and H.active.wave==w and H.active.def.slug or nil
    end
    return got
end
local function text(got,first)
    local out={}
    for w=first or 2,20 do if got[w] then out[#out+1]=w..':'..got[w] end end
    return table.concat(out,' ')
end

-- a) two games of one run agree, whatever their own random numbers are
local plans,seen={},{}
for i=1,60 do
    local a,b=play('sp-'..i,2,1,i),play('sp-'..i,2,1,1000+i)
    assert(text(a)==text(b),'run '..i..': '..text(a)..' against '..text(b))
    local count,once=0,{}
    for w,slug in pairs(a) do
        count=count+1
        assert(not once[slug],slug..' twice in run '..i); once[slug]=true; seen[slug]=true
        assert(not ((w==10 or w==20) and H.BY[slug].noBoss),slug..' on a boss wave')
        assert(not H.BY[slug].slow,slug..' in a group')
    end
    assert(count>=2 and count<=5,'run '..i..' has '..count..' hazards')
    plans[text(a)]=true
end
-- b) another run has another plan, and the runs together use most hazards
local n=0; for _ in pairs(plans) do n=n+1 end
assert(n>=58,'only '..n..' different plans in 60 runs')
n=0; for _ in pairs(seen) do n=n+1 end
assert(n>=18,'only '..n..' different hazards in 60 runs')

-- c) a player who joins at wave 8 has the same hazards from there on
for i=1,20 do
    local host,guest=play('sp-'..i,2,1,i),play('sp-'..i,2,8,2000+i)
    assert(text(host,8)==text(guest,8),'late guest, run '..i..': '..text(host,8)..' against '..text(guest,8))
end

-- d) no id: the plan is random and still there
assert(play(nil,1,1,5),'no plan without a run id')
n=0; for i=1,10 do if text(play(nil,1,1,i))~='' then n=n+1 end end
assert(n==10,'a run without an id has no hazard')

-- e) the wave is over after 2 s: its hazard does not start on the next wave
H.stop('test'); queue={}; id='sp-1'; H.onWave(1,false); run(20)
H.plan={[5]=true}; H.onWave(5,false); run(2); H.onWave(6,false); run(10)
assert(not H.active,'the hazard of wave 5 started on wave 6')
print('group_hazards_test: ok')
