-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/ground/ground.lua: Lieutenant Aria's training ground in SBO Xion (Schizo, 21 Dec 2026): a light
-- post over her, a hologram to spar with on a projector plate, crates. All of it is SB's own meshes on one plain actor,
-- collision off, no SB character, no row, no AI: nothing of it can fight, die or reach a save. It is there while her
-- body is (aria.lua's place) and goes with it.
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
-- is at Z 0): Container/002_B 110 x 138 x 93, Camp/001_H 48 x 22 x 40, Camp/001_T 65 x 47 x 192, bullet_dispenser/001_A
-- 62 x 78 x 135, Lamp/001_A 753 high with its lamp at 0 -142 728, Camp/001_A 714 x 714 x 46. CH_M_NA_17 is SB's common
-- infected soldier, 210 high, its front the mesh's +X; its slots are Body and Tantacle. It holds M_SkullSword_WP (slot
-- Hammer) at its skeleton's socket SC_Weapon. M_SkullSword_BattleIdle01 is its stand in a fight, 4.4 s.
-- ahead, right, up: cm from the floor under Aria, along the way she faces. turn: degrees on her yaw. scale: 1 if none.
-- light: an own light on the prop, at in the mesh's cm, cd candelas (tuned in game on 22 December 2026), reach cm, cone
-- the beam's half angle, which casts shadows (none: all round, without).
Ground.PROPS={
    {key='crate',parts={mesh('Deco/Container/002_B_SM')},ahead=-110,right=-175,up=0,turn=-15},
    {key='case',parts={mesh('Interaction/Camp/001_H_SM')},ahead=-110,right=-175,up=93,turn=20},
    {key='cabinet',parts={mesh('Interaction/Camp/001_T_SM')},ahead=-160,right=-270,up=0,turn=-12},
    {key='ammo',parts={mesh('Interaction/bullet_dispenser/001_A_SM')},ahead=-175,right=-100,up=0,turn=-170},
    {key='post',parts={mesh('Deco/Lamp/001_A_SM')},ahead=-100,right=-40,up=0,turn=165,scale=0.5,
        light={at={X=0,Y=-142,Z=715},cd=450,reach=900,cone=55,color={R=1,G=0.74,B=0.45,A=1}}},
    {key='plate',parts={mesh('Interaction/Camp/001_A_SM')},ahead=-60,right=230,up=0,turn=0,scale=0.34,
        light={at={X=0,Y=0,Z=260},cd=4,reach=400,color={R=0.1,G=0.85,B=0.95,A=1}}},
    {key='foe',ahead=-60,right=230,up=16,turn=-25,parts={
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
