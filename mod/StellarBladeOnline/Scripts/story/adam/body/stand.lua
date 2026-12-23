-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of fight/classes/trainer/aria.lua's body, cut to what Adam needs (his spot is spot.lua's).
-- story/adam/body/stand.lua: Adam's body at his talk spot in SBO Xion on the Online save (Schizo, 2026-12-20: Adam is
-- not visible at the Tetrapod). A display body: a plain actor, collision off, no SB character, no row, no AI, so
-- nothing of him can fight, die or reach a save and SB shows no Talk prompt on him. His parts are SB's own: the body
-- and face of SB's CH_NPC_Adam_01_Blueprint (its CharacterMesh0 and Mesh_Face) and his own standing blend space.
-- When a part fails, one log line says so and his spot works without a body. He turns to EVE when his body is made.
-- He is a hologram (holo.lua) and SB's open drop pod stands behind him: the memory pod (Schizo, 21 Dec 2026). He does
-- not wait for their parts, which load all at once: the map's load can hold them back over load.lua's WAIT at EVE's
-- arrival (game log of 21 December 2026). One that is late is said once and asked for again after SOON ticks, then
-- each RETRY. A look or a pod that fails is said once and he stands without it. Without its own look the pod is burnt.
-- His parts load off the game thread, one after the other. The pass that makes him looks them all up again. The
-- actor's path stays in the store, so the next Lua load removes the body this one left.
-- NEAR: cm within which his parts load and his body is made. EVE arrives 129 m from him (world/maps/sboxion/data.lua's
-- city) and Lily's intro shows him right then (online/tour/intro/pan.lua).
-- SOON, RETRY: 250 ms ticks after a failed build or a late part before the next try, the first time and from then on
-- (online/tour/lily.lua's: a part's load can wait behind a map's). SOON is short: Lily's intro shows him right then.
local Spot=require('story.adam.spot')
local Holo=require('story.adam.body.holo')
local Stand={NEAR=15000,FAR=16000,SOON=8,RETRY=120}
Stand.DOWN=Spot.DOWN -- cm from EVE's capsule centre to the floor, until her own mesh's offset is read (game.lua).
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
-- The memory pod: SB's drop pod with its doors open, a static mesh, 5.3 m high and 1.3 m wide (its cooked bounds:
-- origin 0 -1 288, extent 67 57 264, so its foot is LOW cm above its origin). X, Y, Z: as Spot.AT, EVE's capsule
-- centre.
-- Behind him, to the left of one who faces him from the place EVE arrives at (world/maps/sboxion/data.lua's city).
-- yaw: the way its open side faces, FRONT degrees from its actor's forward (the mesh's +Y: its cooked triangles, and
-- seen in game on 21 December 2026).
Stand.POD={key='pod',asset=true,path='/Game/Art/Character/ETC/Droppod/DropPod_Open_Static.DropPod_Open_Static',
    X=-12900,Y=19486,Z=86,yaw=-69,LOW=24,FRONT=90}
-- Its own look: clean and lit, so it is not one of the burnt arrival pods. SB's mesh wears MI_Droppod_Damage_01 on slot
-- 0 and MI_Droppod_Damage_02 on slot 2. These two are their parents, the same pod unburnt, with blue lamps
-- (EmissiveColor 0 0.194 1). Read from the game's pakchunk0, build 26123051 (retoc, UAssetGUI). Slot 1, the inside,
-- stays.
Stand.POD.LOOK={
    {key='pod_0',slot=0,asset=true,path='/Game/Art/Character/ETC/Droppod/Materials/MI_Droppod_02.MI_Droppod_02'},
    {key='pod_2',slot=2,asset=true,path='/Game/Art/Character/ETC/Droppod/Materials/MI_Droppod_01.MI_Droppod_01'},
}
-- Its blue light: out cm in front of the open side, up cm over its foot, cd candelas, reach cm. Not seen in game yet.
Stand.POD.LIGHT={out=110,up=200,cd=40,reach=500,color={R=0.25,G=0.6,B=1,A=1}}

-- o: me() (core/where.lua's), game (game.lua's, or a fake: load(part) an object, false while it loads or nil,
-- spawn(got, at, yaw) a body, holo(body, got) makes it a hologram, pod(got, at, yaw) the pod,
-- pod_look(pod, got) its own look, same(body), remove(body or pod), sweep(path, mesh)), shown() true on the
-- Online save before sbo off, store and pod_store (core/link.lua's stores), log(m), off() true after sbo off.
function Stand.new(o)
    local self={}
    local at=Spot.AT
    local spot={X=Stand.POD.X,Y=Stand.POD.Y,Z=Stand.POD.Z,yaw=Stand.POD.yaw} -- The pod's place.
    local body,pod,failed,yaw=nil,nil,nil,nil
    -- By key, a part of the look or the pod: ticks until it is asked for again, whether it was late before.
    local said,late,again={},{},{}
    local dressed,placed,lit=false,false,false -- His look, the pod and the pod's look, tried once each.
    local swept=false
    local function once(m)
        if not said[m] then o.log(m) end
        said[m]=true
    end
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
        if pod then
            pcall(o.game.remove,pod)
            pcall(o.pod_store.save,'')
        end
        body,pod,yaw,dressed,placed,lit=nil,nil,nil,false,false,false
    end
    local function stop(why)
        gone()
        if not failed then o.log('body: none: '..tostring(why)) end -- Once until he stands, not at each retry.
        failed=failed and Stand.RETRY or Stand.SOON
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
        body=o.game.spawn(got,at,yaw) -- His mesh faces its actor's forward (seen in game on 21 December 2026).
        failed=nil
        pcall(o.store.save,body.path)
        o.log(string.format('body: stands at %.0f %.0f %.0f, yaw %.0f',at.X,at.Y,at.Z,yaw))
    end
    -- A part of the look or the pod: the object, or nil while it loads or is late.
    local function part(p)
        local wait=late[p.key]
        if wait then
            late[p.key]=wait>1 and wait-1 or nil
            return nil
        end
        local a=o.game.load(p)
        if a==nil then
            late[p.key]=again[p.key] and Stand.RETRY or Stand.SOON
            again[p.key]=true
            once('body: '..p.path:match('[^.]+$')..' is not loaded yet or missing on this PC, he stands without it')
        end
        return a or nil
    end
    -- The objects of parts by key, or nil while one is not in.
    local function all_of(parts)
        local got,all={},true
        for _,p in ipairs(parts) do
            got[p.key]=part(p)
            all=all and got[p.key]~=nil
        end
        return all and got or nil
    end
    -- The look and the pod of the body that stands, each when its parts are in.
    local function finish()
        if not dressed then
            local got=all_of(Holo.PARTS)
            if got then
                dressed=true
                local ok,why=pcall(o.game.holo,body,got)
                if not ok then once('body: no hologram: '..tostring(why)) end
            end
        end
        local mesh=not placed and part(Stand.POD)
        if mesh then
            placed=true
            local ok,made=pcall(o.game.pod,{pod=mesh},spot,spot.yaw-Stand.POD.FRONT)
            if ok then
                pod=made
                pcall(o.pod_store.save,pod.path)
            else once('body: no pod: '..tostring(made)) end
        end
        local look=pod and not lit and all_of(Stand.POD.LOOK)
        if look then
            lit=true
            local ok,why=pcall(o.game.pod_look,pod,look)
            if not ok then once('body: the pod has no look of its own: '..tostring(why)) end
        end
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,path=pcall(o.store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Stand.PARTS[1].path) end
            ok,path=pcall(o.pod_store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Stand.POD.path) end
        end
        local m=o.me()
        if o.off() or not (m and m.map==Spot.MAP) or not o.shown() then
            failed=nil
            return gone()
        end
        if body and not o.game.same(body) then gone() end -- The map was loaded again.
        if body then
            if not near(Stand.FAR) then gone() else finish() end
        elseif failed and failed>0 then failed=failed-1
        elseif near(Stand.NEAR) then
            local ok,why=pcall(build)
            if not ok then stop(why) end
        end
    end
    -- The way he faces, nil while he has no body.
    function self.yaw() return body and yaw or nil end
    -- For the arrival's movie: his actor, his face and the way he faces while he stands, else nil.
    function self.body()
        if body and o.game.same(body) then return {actor=body.actor,face=body.face,yaw=yaw} end
    end
    -- A part of his body while he stands ('face', 'anim': game.lua's spawn), else nil.
    function self.part(key) return body and o.game.same(body) and body[key] or nil end
    function self.status() return 'body: '..(body and 'here' or failed and 'none' or 'away') end
    -- sbo adam here: his body stands at EVE's place now ({X, Y, Z}, her capsule centre), until the mod reloads; his
    -- spot stays at Spot.AT. A game test of the body away from his spot. Gives the line for Spot.AT.
    function self.here(place)
        at={X=place.X,Y=place.Y,Z=place.Z}
        gone()
        failed=nil
        return string.format('Spot.AT={X=%.0f,Y=%.0f,Z=%.0f}',at.X,at.Y,at.Z)
    end
    -- sbo adam pod: as here(), for the pod: at EVE's place, its open side the way she faces. Gives the numbers for
    -- Stand.POD.
    function self.pod_here(place,turn)
        spot={X=place.X,Y=place.Y,Z=place.Z,yaw=turn}
        gone()
        failed=nil
        return string.format('Stand.POD.X,Y,Z,yaw=%.0f,%.0f,%.0f,%.0f',spot.X,spot.Y,spot.Z,turn)
    end
    return self
end
return Stand
