-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SP's hazards and slow motion (legacy/hazards.lua): with two or more players in the run no hazard slows the world or
-- the enemies. Time Warp and Bullet Time are not picked, a running one stops when a second player joins and Earthquake
-- sends no RL_HZ_E_Slow. The modifier Time Dilation is not rolled. A player alone keeps all of them. Fake engine: only what these paths call.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,queue,rows,world_speed,players=0,{},{},1.0,1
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
H.init({dir='nowhere',log=function() end,alive=function() return {dummy} end,inRun=function() return true end,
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
local function sent(row) for _,r in ipairs(rows) do if r==row then return true end end return false end
local function fresh(n) H.stop('test'); queue,rows,players={},{},n; world_speed=1.0 end

-- a) alone: Time Warp changes the world's speed and Earthquake slows it
fresh(1); H.start(H.BY.time_warp,2); run(5)
assert(world_speed==0.7,'alone: Time Warp did not slow the world')
fresh(1); H.start(H.BY.earthquake,2); run(5)
assert(sent('RL_HZ_E_Slow') and sent('RL_HZ_E_Hurt05'),'alone: Earthquake sent no slow or no hurt')

-- b) two players: Earthquake still hurts, without the slow
fresh(2); H.start(H.BY.earthquake,2); run(5)
assert(sent('RL_HZ_E_Hurt05'),'group: Earthquake no longer hurts')
assert(not sent('RL_HZ_E_Slow'),'group: Earthquake slows the world')

-- c) a second player joins while the hazard runs: it stops and the world runs at full speed
for _,slug in ipairs({'time_warp','bullet_time'}) do
    fresh(1); H.start(H.BY[slug],2); run(5)
    assert(H.active,slug..' did not run alone')
    players=2; run(1)
    assert(not H.active,slug..' still runs after a second player joined')
    assert(world_speed==1.0,slug..' left the world slow')
end

-- d) the pick: 300 runs of a group never draw them, 300 runs alone draw both
local function drawn(n)
    local seen={}
    for _=1,300 do
        fresh(n); H.newRun(); H.plan={[5]=true}
        H.onWave(5,false); run(4)
        if H.active then seen[H.active.def.slug]=true end
    end
    return seen
end
local group,alone=drawn(2),drawn(1)
assert(next(group),'group: no hazard was drawn at all')
assert(not group.time_warp and not group.bullet_time,'group: a slow motion hazard was drawn')
assert(alone.time_warp and alone.bullet_time,'alone: a slow motion hazard is never drawn')

-- e) the modifiers (legacy/main.lua): the rule is cut out of the file and run on the real list. Only Time Dilation slows
-- the enemies, and only a group loses it.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','rb'))
local text=f:read('a'):gsub('\r\n','\n'); f:close()
local rule=assert(text:match('(function rlModSlowsGroup%b().-end\n)'),'the modifier rule is gone')
assert(text:find('if not MOD_OFF[d.name] and rlModFits(d, list) then',1,true)
    and text:find('function rlModFits(d, list)\n    if rlModSlowsGroup(d) then return false end',1,true),
    'the roll does not ask the modifier rule')
assert(load(rule,'rule','t',G))()
local slowed={}
players=2
for _,d in ipairs(dofile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/generated.lua').MODS) do
    if G.rlModSlowsGroup(d) then slowed[#slowed+1]=d.name end
end
assert(table.concat(slowed,',')=='Time Dilation','group: the modifiers left out are '..table.concat(slowed,','))
players=1
assert(not G.rlModSlowsGroup({mobSpeed=0.85}),'alone: Time Dilation is left out')
print('group_slow_motion_test: ok')
