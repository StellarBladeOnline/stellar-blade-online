-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/stumble.lua: EVE after the crash, from the movie's landing on: smoke rolls out of her pod, she
-- trips out of it, stands dazed, trips once more and comes to herself before the player has control. Only this player
-- sees the smoke. The clips are SB's own (seen on her in the game on 23 December 2026). They go through the native
-- part's anim play (native/src/game/anim.h), because her AnimBP shows no montage. They do not move her, so a trip's
-- way is set each frame.
local ANIM='/Game/Art/Character/PC/CH_P_EVE_01/Animation/'
local Stumble={SMOKE='/Game/Art/FX/Enviroment/Beach/Cinematic/MV_SD20_AfterBruteBattle_End_after/NS_B_EnvSmoke_01.NS_B_EnvSmoke_01',
    SMOKE_AT={X=-18530,Y=17675,Z=560}, -- Between the pod and her.
    RATE=0.45, -- The smoke's speed. At SB's own it is gone after 5 s.
    BACK=110} -- cm behind her landing, towards the pod, where she is first.
-- The movie's seconds. clip: what she does from then on, loop: until the next. to: the cm behind her landing that this
-- trip ends at, MOVE s later.
Stumble.MOVE=0.8
Stumble.CUES={
    {61,clip='Result_State_Groggy_L',loop=true},{62.8,smoke=true},
    {66.2,clip='P_EVE_LevelAction_Stumble_01',to=55},{67.3,clip='Result_State_Groggy_L',loop=true},
    {68.8,clip='P_EVE_LevelAction_Stumble_01',to=0},{69.9,clip='Result_State_Groggy_L',loop=true},
    {73.2,clip='Proto_Hit_Groggy_End'},
}
function Stumble.clip(name) return ANIM..name..'.'..name end
-- Every asset of it.
function Stumble.paths()
    local paths,had={Stumble.SMOKE},{}
    for _,c in ipairs(Stumble.CUES) do
        if c.clip and not had[c.clip] then had[c.clip]=true paths[#paths+1]=Stumble.clip(c.clip) end
    end
    return paths
end
-- How many cm behind her landing she is at the movie's second t.
function Stumble.back(t)
    local at=Stumble.BACK
    for _,c in ipairs(Stumble.CUES) do
        if c.to and t>c[1] then
            local p=math.min(1,(t-c[1])/Stumble.MOVE)
            at=at+(c.to-at)*(1-(1-p)^2) -- Quick at first: she catches herself.
        end
    end
    return at
end
-- o: player (core/player.lua), unreal (core/unreal.lua), at (landing.lua's AT), get(path) an asset that is in memory
-- or nil or false, ask(line) a request to the native part, log(m).
function Stumble.new(o)
    local self={}
    local U,at=o.unreal,o.at
    local cue,playing,smoke=1,false,nil
    local serial=os.time()%1000000+2000000 -- The native part tells our plays from the emotes' by it.
    local side,ahead=math.sin(math.rad(at.yaw)),math.cos(math.rad(at.yaw))
    local function put(cm)
        local e=o.player.her()
        if not e then return end
        local z=U.value_of(e:K2_GetActorLocation()).Z
        e:K2_SetActorLocation({X=at.X-ahead*cm,Y=at.Y-side*cm,Z=z},false,{},true)
    end
    -- SetForceSolo gives the effect its own clock, so that CustomTimeDilation counts (names 0x1459ac5c8 and
    -- 0x1459acbc0, the float at UNiagaraComponent +0x6c8, record 0x1459aef28; both tried in the game).
    -- It goes by itself when it is over (auto destroy).
    local function billow()
        local asset,eve=o.get(Stumble.SMOKE),o.player.her()
        if not (asset and eve) then return o.log('stumble: no smoke') end
        smoke=U.valid(U.find('/Script/Niagara.Default__NiagaraFunctionLibrary'):SpawnSystemAtLocation(eve,asset,
            Stumble.SMOKE_AT,{Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1},true,false,0,false))
        if not smoke then return o.log('stumble: the smoke could not be started') end
        smoke:SetForceSolo(true)
        smoke.CustomTimeDilation=Stumble.RATE
        smoke:Activate(true)
    end
    function self.play()
        cue,playing,smoke=1,true,nil
        put(Stumble.BACK)
    end
    -- Each frame after her landing, t the movie's second.
    function self.frame(t)
        if not playing then return end
        local c=Stumble.CUES[cue]
        if c and t>=c[1] then
            cue=cue+1 -- First: one that raises is not tried again.
            if c.smoke then billow()
            else
                serial=serial+1
                o.ask(('anim play %d %s %s'):format(serial,Stumble.clip(c.clip),c.loop and 'loop' or 'once'))
            end
        end
        local a=Stumble.back(t)
        if a~=Stumble.back(t-0.1) then put(a) end
    end
    -- She is herself again: at the movie's end and at a skip.
    function self.stop()
        if not playing then return end
        playing=false
        o.ask('anim stop')
        local s=smoke
        smoke=nil
        s=s and U.valid(s)
        if s then s:Deactivate() end
    end
    return self
end
return Stumble
