-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/lily.lua: Lily in SBO Xion, a few steps in front of the city arrival. A display body, as
-- world/maps/sboxion/npcs/npcs.lua makes the district's NPCs: a plain actor, collision off, no SB character, no row,
-- no AI, so nothing of her can fight, die or reach a save and SB shows no Talk prompt on her. She is the characters'
-- Lily (SBO's pak zSBO_Characters_P, on EVE's skeleton) with EVE's own standing clip. Without that pak, or when a part
-- fails, one log line says so and her spot works without a body.
-- The spot: EVE within TALK cm of her. The SBO menu's hint names her; SB's interact button, menu_key or View held opens
-- her page (main/input.lua's M.SPOTS).
-- She loads with the hub: once EVE stands on SBO Xion's map (behind the entry load's black), wherever she stands there,
-- and stays until another map, a reload of the map or sbo off.
-- Her parts load off the game thread, one after the other. The pass that makes her looks them all up again: nothing
-- holds a mesh between two passes, so the engine may collect one. Her size is a claim on core/skeleton_size.lua, as
-- online/mmo/bodies/bodies.lua holds for a body with resize. The actor's path stays in the store, so the next Lua load
-- (Ctrl+R) removes the body this one left.
-- SOON, RETRY: 250 ms ticks after a failed build before the next try, the first time and from then on. At an arrival a
-- part's load can wait out load.lua's WAIT behind the map's and the other bodies' (game log of 21 December 2026), so a
-- failure is not for good. SOON is short: her intro plays right then.
local Lily={TALK=250,SOON=8,RETRY=120,WHO='online.tour'}
-- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Lily.MAP='/game/sbo_world/xion_p'
-- The open street 9 m from the city arrival (world/maps/sboxion/data.lua's D.ARRIVALS.city), turned to it: EVE's capsule
-- centre, read there in game on 13 December 2026. sbo tour here puts her where EVE stands and logs the line to put here.
-- yaw: the way she faces. Her mesh faces its actor's forward (seen in game on 21 December 2026).
Lily.AT={X=-8405.7,Y=6289.5,Z=187.5,yaw=83.6}
Lily.DOWN=90 -- cm from EVE's capsule centre to the floor, until her own mesh's offset is read (game().down).
local DIR='/Game/Art/Character/SBO/Lily/SBO_Lily_'
local function ours(name) return DIR..name..'.SBO_Lily_'..name end
-- Copy of characters/roster.lua's row lily (body, face, hair, its socket and its place; its
-- neck band is for EVE's suits only) and of
-- online/mmo/bodies/bodies.lua's LOCO, the blend space whose input 0 is EVE standing.
Lily.PARTS={
    {key='body',path=ours('Artemis_Body')},{key='face',path=ours('Artemis_Face')},
    {key='hair',path=ours('Hair')},
    {key='hair_anim',class=true,path='/Game/Art/Character/PC/00_HR/EVE_HR_05/EVE_HR_05_AnimBP.EVE_HR_05_AnimBP_C'},
    {key='stand',asset=true,
        path='/Game/Art/Character/PC/CH_P_EVE_01/Animation/IdleRun_BS_Peaceful.IdleRun_BS_Peaceful'},
}
Lily.HAIR={socket='Bip001-Head',rotation={Pitch=-90,Yaw=0,Roll=-90},location={X=0,Y=0,Z=0}}

-- o: me() (core/where.lua's), game (online/tour/body.lua's, or a fake: load(part) an object, false while it loads or nil, spawn(got, at,
-- yaw) a body, same(body), remove(body), sweep(path, mesh)), skel (core/skeleton_size.lua), shown() true while Lily
-- has a chain to walk (a save of ours is loaded), open() her page, store (core/link.lua's store), log(m), off() true
-- after sbo off.
function Lily.new(o)
    local self={}
    local at=Lily.AT
    local body,failed=nil,nil
    local swept,claimed=false,false
    local function near(cm)
        local m=o.me()
        if not (m and m.map==Lily.MAP) then return false end
        local dx,dy,dz=m.at.X-at.X,m.at.Y-at.Y,m.at.Z-at.Z
        return dx*dx+dy*dy+dz*dz<=cm*cm
    end
    local function gone()
        if body then
            pcall(o.game.remove,body)
            pcall(o.store.save,'')
        end
        if claimed then pcall(o.skel.release,Lily.WHO) end
        claimed=false
        body=nil
    end
    local function stop(why)
        gone()
        if not failed then o.log('lily: no body: '..tostring(why)) end -- Once until she stands, not at each retry.
        failed=failed and Lily.RETRY or Lily.SOON
    end
    local function build()
        local got={}
        for _,p in ipairs(Lily.PARTS) do
            local a=o.game.load(p)
            if a==nil then return stop(p.path:match('[^.]+$')..' is missing on this PC') end
            if not a then return end
            got[p.key]=a
        end
        local sized,why=o.skel.claim(Lily.WHO,got.body)
        if not sized then return stop(why) end
        claimed=true
        body=o.game.spawn(got,at,at.yaw)
        failed=nil
        pcall(o.store.save,body.path)
        o.log(string.format('lily: stands at %.0f %.0f %.0f%s',at.X,at.Y,at.Z,body.lit and ', '..body.lit or ''))
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,path=pcall(o.store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Lily.PARTS[1].path) end
        end
        local m=o.me()
        if o.off() or not (m and m.map==Lily.MAP) then
            failed=nil
            return gone()
        end
        if body and not o.game.same(body) then gone() end -- The map was loaded again.
        if failed and failed>0 then failed=failed-1
        elseif not body and o.shown() then
            local ok,why=pcall(build)
            if not ok then stop(why) end
        end
    end
    function self.hint()
        -- npc: her point (EVE's capsule centre where she stands, her hip), where the SBO menu draws the talk prompt.
        if o.shown() and near(Lily.TALK) then
            return {say=function(w) return w.tour.lily end,npc={X=at.X,Y=at.Y,Z=at.Z}}
        end
    end
    function self.press()
        if not (o.shown() and near(Lily.TALK)) then return false end
        o.open()
        return true
    end
    -- sbo tour here: her place is EVE's now, facing back; the body is made again there. Gives the line for AT.
    function self.here(place)
        at={X=place.X,Y=place.Y,Z=place.Z,yaw=place.yaw}
        gone()
        failed=nil
        return string.format('Lily.AT={X=%.1f,Y=%.1f,Z=%.1f,yaw=%.1f}',at.X,at.Y,at.Z,at.yaw)
    end
    -- A part of her body while she stands ('face', 'anim': online/tour/body.lua's spawn), else nil.
    function self.part(key) return body and o.game.same(body) and body[key] or nil end
    -- For the arrival's movie: her actor, her face and the way she faces while she stands, else nil.
    function self.body()
        if body and o.game.same(body) then return {actor=body.actor,face=body.face,yaw=at.yaw} end
    end
    -- For the intro's camera (intro/pan.lua's place): her feet and the way she faces while she stands, else nil.
    function self.at()
        if body and o.game.same(body) then return {feet={X=at.X,Y=at.Y,Z=at.Z-Lily.DOWN},yaw=at.yaw} end
    end
    -- For SB's map (world.mapmarks): her feet, her body there or not; nil while she is not shown.
    function self.place() return o.shown() and {X=at.X,Y=at.Y,Z=at.Z-Lily.DOWN} or nil end
    function self.status() return 'lily: '..(body and 'here' or failed and 'no body' or 'away') end
    return self
end
return Lily
