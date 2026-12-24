-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/ground/ground.lua: Lieutenant Aria's training ground in SBO Xion (Schizo, 21 Dec 2026): her
-- workbench (Schizo picked mockup A, 23 Dec 2026) and a hologram to spar with on a projector plate. The raid captain's
-- post (world/residents/post.lua) stands beside it. The steel frame over both is the post's. All of it is SB's own
-- meshes on one plain actor, no SB character, no row, no AI: nothing of it can fight, die or reach a save. Only what is
-- solid has a collision. It is there while her body is (aria.lua's place) and goes with it.
-- One prop a pass, each as soon as its parts are in (they load off the game thread, load.lua), so no pass holds a
-- frame. A prop that is late or missing on this PC is said once and asked for again after SOON ticks, then each RETRY.
-- The rest stands without it. The first prop is the actor's root: nothing stands before it. The actor's path stays in
-- the store, so the next Lua load removes what this one left.
local Ground={SOON=8,RETRY=120} -- 250 ms ticks (story/adam/body/stand.lua's).
local function named(path) return path..'.'..path:match('[^/]+$') end
local BG,FOE='/Game/Art/BG/Actor/','/Game/Art/Character/Monster/CH_M_NA_17/'
local function mesh(path) return {key='mesh',asset=true,path=named(BG..path)} end
-- SB's hologram looks of Raven, for skinned meshes (copy of story/adam/body/holo.lua's RAVEN; 03 is her suit's).
local LOOK={key='look',asset=true,
    path=named('/Game/Art/Character/Monster/CH_M_NA_53/Materials/HologramMat/MI_Holograms_03')}
-- Read from the game's pakchunk0 on 22 December 2026 (retoc to-legacy, UAssetGUI): the meshes' bounds in cm (each foot
-- is at Z 0): Camp/001_A 714 x 714 x 46. CH_M_NA_17 is SB's common
-- infected soldier, 210 high, its front the mesh's +X; its slots are Body and Tantacle. It holds M_SkullSword_WP (slot
-- Hammer) at its skeleton's socket SC_Weapon. M_SkullSword_BattleIdle01 is its stand in a fight, 4.4 s.
-- ahead, right, up: cm from the floor under Aria, along the way she faces. turn: degrees on her yaw. scale: 1 if none.
-- pitch, roll: degrees, 0 if none. solid: EVE cannot walk through it.
-- light: an own light on the prop, at in the mesh's cm, cd candelas (tuned in game on 22 December 2026), reach cm, cone
-- the beam's half angle, which casts shadows (none: all round, without).
-- The bench's own axes: x to the right along it, y toward the one who works at it, z up. Its place was set in game on 23
-- December 2026, from Aria's place.
local BENCH={ahead=-136,right=-230,up=7,turn=-73.4}
local function at_bench(key,part,x,y,z,turn,e)
    local r=math.rad(BENCH.turn)
    local c,s=math.cos(r),math.sin(r)
    e=e or {}
    return {key=key,parts={part},ahead=BENCH.ahead+c*x-s*y,right=BENCH.right+s*x+c*y,up=BENCH.up+z,
        turn=BENCH.turn+(turn or 0),scale=e.scale,pitch=e.pitch,roll=e.roll,solid=e.solid,light=e.light}
end
local function bench(key,path,...) return at_bench(key,mesh(path..'_SM'),...) end
local function sword(key,path,...)
    return at_bench(key,{key='sword',path=named('/Game/Art/Character/'..path)},...)
end
Ground.PROPS={
    -- her workbench: its perforated wall with three swords, tools and robot parts, the bench top, its two sides
    bench('bench','Deco/Equipment/023_A',0,0,0,0,{scale=0.85,solid=true,
        light={at={X=-24,Y=35,Z=265},cd=95,reach=420,color={R=1,G=0.62,B=0.3,A=1}}}),
    sword('sword 1','Weapon/Sword/CH_W_Sword_01/CH_W_Sword_01',10,-100,236,0,{scale=0.85,pitch=88}),
    sword('sword 2','Weapon/Sword/CH_W_Sword_02/CH_W_Sword_02',15,-100,212,0,{scale=0.72,pitch=88}),
    sword('sword 3','NPC/CH_NPC_Mann_01/CH_NPC_Mann_LongSword',10,-100,188,0,{scale=0.75,pitch=88}),
    bench('wrenches','Deco/Equipment/007_G',125,-98,205,-90),
    bench('robot part 1','Deco/Robot/019_O',45,-96,190,0,{scale=0.9}),
    bench('robot part 2','Deco/Robot/019_D',75,-96,190,0,{scale=0.9}),
    bench('robot part 3','Deco/Robot/019_F',100,-96,200),
    bench('target','Deco/Furniture_004/002_C',165,-94,262),
    bench('grinder','Deco/Equipment/011_A',-130,110,83,0,{scale=0.64}),
    bench('bins','Deco/Furniture_003/072__B',130,-65,93,0,{scale=0.9}),
    bench('robot part 4','Deco/Robot/019_C',40,-30,108,20),
    bench('robot part 5','Deco/Robot/019_M',-40,-20,103,40,{roll=80}),
    bench('radio','Deco/Furniture_003/053_A',85,-50,93,10),
    bench('toolbox','Deco/Equipment/007_E',190,-30,93,-20),
    bench('desk lamp','AltesLab/Actor/Deco/Lamp/004_B',-10,-70,93,-100),
    bench('reel','Deco/Equipment/002_A',70,5,93),
    bench('tool chest','Deco/Furniture_003/070_A',-215,20,0,95,{solid=true, -- its light hangs over her
        light={at={X=107,Y=8,Z=350},cd=450,reach=900,cone=55,color={R=1,G=0.74,B=0.45,A=1}}}),
    bench('stool','Deco/Furniture_003/088_A',40,95,0),
    bench('compressor','Deco/Equipment/035_A',235,-40,0),
    bench('case 1','Deco/Box/014_A',250,60,0,80,{solid=true}),
    bench('case 2','Deco/Box/014_A',252,60,41,70,{scale=0.95}),
    sword('great sword','Monster/CH_M_NA_31/CH_M_NA_31_Sword_B',-250,-70,60,0,{scale=0.8,pitch=-12}),
    -- two forms to train cuts on. The first carries the light in front of her (at is that place seen from the form).
    bench('form 1','Deco/Furniture_002/013_A',-335,45,0,60,{scale=1.1,
        light={at={X=316,Y=-37,Z=258},cd=70,reach=520,cone=62,color={R=1,G=0.76,B=0.5,A=1}}}),
    bench('form 2','Deco/Furniture_002/013_A',275,165,0,60,{scale=1.1}),
    -- far enough from the thick pipe behind them that neither touches it
    {key='plate',parts={mesh('Interaction/Camp/001_A_SM')},ahead=55,right=245,up=0,turn=0,scale=0.34,
        light={at={X=0,Y=0,Z=260},cd=4,reach=400,color={R=0.1,G=0.85,B=0.95,A=1}}},
    {key='foe',ahead=55,right=245,up=16,turn=-25,parts={
        {key='body',path=named(FOE..'CH_M_NA_17')},
        {key='weapon',path=named(FOE..'M_SkullSword_WP')},
        {key='clip',asset=true,path=named(FOE..'Animation/M_SkullSword_BattleIdle01')},
        LOOK}},
}
Ground.HAND='SC_Weapon'
-- By the name of the material SB has on a slot, lower case: the start of its set of textures.
Ground.SLOTS={mi_m_na_17_body='Body',mi_m_na_17_tantacle='Tantacle',mi_m_na_17_hammer='Hammer'}
local SETS={BaseColor='_A',AORM='_ORM',Normal='_N'} -- MI_Holograms_03's textures and SB's name ends.
-- The textures of a material by parameter, or nil for one that is not in SLOTS.
function Ground.textures(material)
    local set=Ground.SLOTS[material:lower()]
    if not set then return nil end
    local out={}
    for param,ending in pairs(SETS) do out[param]=named(FOE..'Textures/CH_M_NA_17_'..set..ending) end
    return out
end
-- A prop's place in the world: at Aria's ({X, Y, yaw}), floor its Z under her.
function Ground.world(at,floor,p)
    local r=math.rad(at.yaw)
    local c,s=math.cos(r),math.sin(r)
    return {X=at.X+c*p.ahead-s*p.right,Y=at.Y+s*p.ahead+c*p.right,Z=floor+p.up},at.yaw+p.turn
end

-- o: at() her place while her body stands, else nil (aria.lua's place), talking() true while her talk is open: the
-- hologram is out of sight then, as it stood between the camera and her (seen in game, 22 December 2026), game (game.lua's, or a fake: load(part) an
-- object, false while it loads or nil, start(at, p, got) the actor with its root, add(d, p, got) one more prop, same(d),
-- show(d, on) the hologram seen or not, remove(d), sweep(path, mesh)), store (core/link.lua's), log(m).
function Ground.new(o)
    local self={}
    local d,left=nil,nil -- The actor, and the props it still waits for.
    local swept=false
    local said,late,again={},{},{} -- By a prop's key: ticks until it is asked for again, whether it was late before.
    local function once(m)
        if not said[m] then o.log(m) end
        said[m]=true
    end
    local function gone()
        if d then
            pcall(o.game.remove,d)
            pcall(o.store.save,'')
        end
        d,left,late,again=nil,nil,{},{}
    end
    local function off(p,why)
        late[p.key]=again[p.key] and Ground.RETRY or Ground.SOON
        again[p.key]=true
        once('aria: no '..p.key..': '..tostring(why))
    end
    -- The prop's parts, or nil while one loads or is late.
    local function parts(p)
        if late[p.key] then
            late[p.key]=late[p.key]>1 and late[p.key]-1 or nil
            return nil
        end
        local got={}
        for _,x in ipairs(p.parts) do
            local a=o.game.load(x)
            if a==nil then off(p,x.path:match('[^.]+$')..' is not loaded yet or missing on this PC') end
            if not a then return nil end
            got[x.key]=a
        end
        return got
    end
    local function show()
        local on=not o.talking()
        if not d or not d.foe or d.shown==on then return end
        d.shown=on
        local ok,why=pcall(o.game.show,d,on)
        if not ok then once('aria: her hologram: '..tostring(why)) end
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,path=pcall(o.store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Ground.PROPS[1].parts[1].path) end
        end
        local at=o.at()
        if not at then return gone() end
        if d and (d.place~=at or not o.game.same(d)) then gone() end -- sbo class trainer here, or the map again.
        if not left then
            left={}
            for i,p in ipairs(Ground.PROPS) do left[i]=p end
        end
        show()
        for i,p in ipairs(left) do
            local got=parts(p)
            if got then
                local ok,made=pcall(d and o.game.add or o.game.start,d or at,p,got)
                if not ok then return off(p,made) end
                if not d then
                    d=made
                    d.place=at
                    pcall(o.store.save,d.path)
                end
                table.remove(left,i)
                if not left[1] then o.log('aria: her training ground stands') end
                return
            end
            if not d then return end -- The root first.
        end
    end
    function self.status()
        return 'training ground: '..(not d and 'away' or left[1] and #left..' props to come' or 'here')
    end
    return self
end
return Ground
