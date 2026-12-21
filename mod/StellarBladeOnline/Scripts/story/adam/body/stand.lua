-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of fight/classes/trainer/aria.lua's body, cut to what Adam needs (his spot is spot.lua's).
-- story/adam/body/stand.lua: Adam's body at his talk spot in SBO Xion on the Online save (Schizo, 2026-12-20: Adam is
-- not visible at the Tetrapod). A display body: a plain actor, collision off, no SB character, no row, no AI, so
-- nothing of him can fight, die or reach a save and SB shows no Talk prompt on him. His parts are SB's own: the body
-- and face of SB's CH_NPC_Adam_01_Blueprint (its CharacterMesh0 and Mesh_Face) and his own standing blend space.
-- When a part fails, one log line says so and his spot works without a body. He turns to EVE when his body is made.
-- His parts load off the game thread, one after the other. The pass that makes him looks them all up again. The
-- actor's path stays in the store, so the next Lua load removes the body this one left.
-- NEAR: cm within which his parts load and his body is made. EVE arrives 129 m from him (world/maps/sboxion/data.lua's
-- city) and Lily's intro shows him right then (online/tour/intro/pan.lua).
-- RETRY: 250 ms ticks after a failed build before the next try (Aria's: a part's load can wait behind a map's).
local Spot=require('story.adam.spot')
local Stand={NEAR=15000,FAR=16000,RETRY=120}
Stand.DOWN=Spot.DOWN -- cm from EVE's capsule centre to the floor, until her own mesh's offset is read (game.lua).
Stand.MESH_YAW=-90 -- A skeletal mesh of SB faces its +Y (world/maps/sboxion/npcs/npcs.lua).
-- Read from the game's pakchunk0 on 2026-12-20 (retoc to-legacy of CH_NPC_Adam_01, the packages' name maps):
-- CH_NPC_Adam_01_Blueprint's CharacterMesh0 wears CH_NPC_Adam_01_Body, its Mesh_Face CH_NPC_Adam_01_Face_Jali (head,
-- beard, eyes and hair materials). Body, face and IdleRun_BS_Peaceful are on CH_NPC_Adam_01_Skeleton. The blend space
-- holds N_Adam_Idle, N_Adam_Walk, N_Adam_Jog and N_Adam_Run; its input 0 is him standing, as EVE's is her.
Stand.PARTS={
    {key='body',path='/Game/Art/Character/NPC/CH_NPC_Adam_01/CH_NPC_Adam_01_Body.CH_NPC_Adam_01_Body'},
    {key='face',path='/Game/Art/Character/NPC/CH_NPC_Adam_01/CH_NPC_Adam_01_Face_Jali.CH_NPC_Adam_01_Face_Jali'},
    {key='stand',asset=true,
        path='/Game/Art/Character/NPC/CH_NPC_Adam_01/Animation/BlendSpace/IdleRun_BS_Peaceful.IdleRun_BS_Peaceful'},
}

-- o: me() (core/where.lua's), game (game.lua's, or a fake: load(part) an object, false while it loads or nil,
-- spawn(got, at, yaw) a body, same(body), remove(body), sweep(path, mesh)), shown() true on the Online save before
-- sbo off, store (core/link.lua's store), log(m), off() true after sbo off.
function Stand.new(o)
    local self={}
    local at=Spot.AT
    local body,failed,yaw=nil,nil,nil
    local swept=false
    local function near(cm)
        local m=o.me()
        if not (m and m.map==Spot.MAP) then return false end
        local dx,dy,dz=m.at.X-at.X,m.at.Y-at.Y,m.at.Z-at.Z
        return dx*dx+dy*dy+dz*dz<=cm*cm
    end
    local function gone()
        if body then
            pcall(o.game.remove,body)
            pcall(o.store.save,'')
        end
        body,yaw=nil,nil
    end
    local function stop(why)
        gone()
        if not failed then o.log('body: none: '..tostring(why)) end -- Once until he stands, not at each retry.
        failed=Stand.RETRY
    end
    local function build()
        local got={}
        for _,p in ipairs(Stand.PARTS) do
            local a=o.game.load(p)
            if a==nil then return stop(p.path:match('[^.]+$')..' is missing on this PC') end
            if not a then return end
            got[p.key]=a
        end
        local m=o.me()
        yaw=math.deg(math.atan(m.at.Y-at.Y,m.at.X-at.X)) -- Toward EVE.
        body=o.game.spawn(got,at,yaw+Stand.MESH_YAW)
        failed=nil
        pcall(o.store.save,body.path)
        o.log(string.format('body: stands at %.0f %.0f %.0f, yaw %.0f',at.X,at.Y,at.Z,yaw))
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,path=pcall(o.store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Stand.PARTS[1].path) end
        end
        local m=o.me()
        if o.off() or not (m and m.map==Spot.MAP) or not o.shown() then
            failed=nil
            return gone()
        end
        if body and not o.game.same(body) then gone() end -- The map was loaded again.
        if body then
            if not near(Stand.FAR) then gone() end
        elseif failed and failed>0 then failed=failed-1
        elseif near(Stand.NEAR) then
            local ok,why=pcall(build)
            if not ok then stop(why) end
        end
    end
    -- The way he faces, nil while he has no body.
    function self.yaw() return body and yaw or nil end
    function self.status() return 'body: '..(body and 'here' or failed and 'none' or 'away') end
    -- sbo adam here: his body stands at EVE's place now ({X, Y, Z}, her capsule centre), until the mod reloads; his
    -- spot stays at Spot.AT. A game test of the body away from his spot. Gives the line for Spot.AT.
    function self.here(place)
        at={X=place.X,Y=place.Y,Z=place.Z}
        gone()
        failed=nil
        return string.format('Spot.AT={X=%.0f,Y=%.0f,Z=%.0f}',at.X,at.Y,at.Z)
    end
    return self
end
return Stand
