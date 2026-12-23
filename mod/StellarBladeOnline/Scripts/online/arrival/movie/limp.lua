-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/limp.lua: EVE after the crash, from the movie's landing on: smoke rolls out of her pod, she
-- stands bent over in it, limps out with an arm at her ribs and straightens up before the player has control. Only
-- this player sees the smoke. The clips are SB's own, her walk in a sand storm (seen on her in the game on 23 December
-- 2026). They go through the native part's anim play (native/src/game/anim.h), because her AnimBP shows no montage.
-- They do not move her, so her way is set each frame.
local ANIM='/Game/Art/Character/PC/CH_P_EVE_01/Animation/'
local Limp={SMOKE='/Game/Art/FX/Enviroment/Beach/Cinematic/MV_SD20_AfterBruteBattle_End_after/NS_B_EnvSmoke_01.NS_B_EnvSmoke_01',
    SMOKE_AT={X=-18530,Y=17675,Z=560}, -- Between the pod and her.
    RATE=0.45} -- The smoke's speed. At SB's own it is gone after 5 s.
-- The movie's seconds. clip: what she does from then on, loop: until the next.
Limp.CUES={
    {61,clip='Social/Eve_Sand_Idle',loop=true},{62.8,smoke=true},
    {65.9,clip='Social/Eve_Sand_WalkSlow',loop=true},{71.6,clip='Proto_Hit_Groggy_End'},
}
-- Her own speed (AActor's CustomTimeDilation, +0xb0, params 0x1464ca5c8) at the movie's seconds, in even steps between.
-- SB's clip has her upright in 0.8 s. Slowed, the clip and the blends to and from it take about 3 s.
Limp.PACE={{71.55,1},{71.6,0.13},{72.9,0.16},{73.7,0.4},{74.6,0.4},{75.8,1}}
-- Her way: the movie's second and how many cm behind her landing she is then, below 0 past it. 50 cm a second is what
-- her standing foot moves back by in the walk (measured on her toes in the game): at another speed her feet slide.
Limp.WAY={{66,150},{71.3,-115},{71.9,-130}}
function Limp.clip(name) return ANIM..name..'.'..name:match('[^/]+$') end
-- Every asset of it.
function Limp.paths()
    local paths,had={Limp.SMOKE},{}
    for _,c in ipairs(Limp.CUES) do
        if c.clip and not had[c.clip] then had[c.clip]=true paths[#paths+1]=Limp.clip(c.clip) end
    end
    return paths
end
-- The value of a table of seconds and numbers at the movie's second t.
local function at(way,t)
    if t<=way[1][1] then return way[1][2] end
    for i=2,#way do
        local a,b=way[i-1],way[i]
        if t<b[1] then return a[2]+(b[2]-a[2])*(t-a[1])/(b[1]-a[1]) end
    end
    return way[#way][2]
end
-- How many cm behind her landing she is, and her own speed.
function Limp.back(t) return at(Limp.WAY,t) end
function Limp.pace(t) return at(Limp.PACE,t) end
-- o: player (core/player.lua), unreal (core/unreal.lua), at (landing.lua's AT), get(path) an asset that is in memory
-- or nil or false, ask(line) a request to the native part, log(m).
function Limp.new(o)
    local self={}
    local U,land=o.unreal,o.at
    local cue,playing,smoke=1,false,nil
    local slowed=false
    local serial=os.time()%1000000+2000000 -- The native part tells our plays from the emotes' by it.
    local side,ahead=math.sin(math.rad(land.yaw)),math.cos(math.rad(land.yaw))
    local function put(cm)
        local e=o.player.her()
        if not e then return end
        local z=U.value_of(e:K2_GetActorLocation()).Z
        e:K2_SetActorLocation({X=land.X-ahead*cm,Y=land.Y-side*cm,Z=z},false,{},true)
    end
    local function pace(rate)
        local e=o.player.her()
        if e then e.CustomTimeDilation=rate end
        slowed=rate~=1
    end
    -- SetForceSolo gives the effect its own clock, so that CustomTimeDilation counts (names 0x1459ac5c8 and
    -- 0x1459acbc0, the float at UNiagaraComponent +0x6c8, record 0x1459aef28; both tried in the game).
    -- It goes by itself when it is over (auto destroy).
    local function billow()
        local asset,eve=o.get(Limp.SMOKE),o.player.her()
        if not (asset and eve) then return o.log('limp: no smoke') end
        smoke=U.valid(U.find('/Script/Niagara.Default__NiagaraFunctionLibrary'):SpawnSystemAtLocation(eve,asset,
            Limp.SMOKE_AT,{Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1},true,false,0,false))
        if not smoke then return o.log('limp: the smoke could not be started') end
        smoke:SetForceSolo(true)
        smoke.CustomTimeDilation=Limp.RATE
        smoke:Activate(true)
    end
    function self.play()
        cue,playing,smoke=1,true,nil
        put(Limp.back(0))
    end
    -- Each frame after her landing, t the movie's second.
    function self.frame(t)
        if not playing then return end
        local c=Limp.CUES[cue]
        if c and t>=c[1] then
            cue=cue+1 -- First: one that raises is not tried again.
            if c.smoke then billow()
            else
                serial=serial+1
                o.ask(('anim play %d %s %s'):format(serial,Limp.clip(c.clip),c.loop and 'loop' or 'once'))
            end
        end
        local a=Limp.back(t)
        if a~=Limp.back(t-0.1) then put(a) end
        local rate=Limp.pace(t)
        if rate~=1 or slowed then pace(rate) end
    end
    -- She is herself again: at the movie's end and at a skip.
    function self.stop()
        if not playing then return end
        playing=false
        if slowed then pace(1) end
        o.ask('anim stop')
        local s=smoke
        smoke=nil
        s=s and U.valid(s)
        if s then s:Deactivate() end
    end
    return self
end
return Limp
