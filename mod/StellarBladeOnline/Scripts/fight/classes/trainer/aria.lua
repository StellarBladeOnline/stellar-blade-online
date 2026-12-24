-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/tour/lily.lua, cut to what Lieutenant Aria needs.
-- fight/classes/trainer/aria.lua: Lieutenant Aria in SBO Xion, the class trainer: pick, change and respec a class
-- (Schizo, 15 December). A display body: a plain actor, collision off, no SB character, no row, no AI, so nothing of
-- her can fight, die or reach a save and SB shows no Talk prompt on her. Her body is SBO's Rael rebuild (a Royal
-- Guard body, characters' pak zSBO_Characters_P) painted dark navy with teal trim (paint.lua), with EVE's own standing
-- clip. Without that pak, or when a part fails, one log line says so and her spot works without a body.
-- The spot: EVE within TALK cm of her. The SBO menu's hint names her; SB's interact button, menu_key or View held opens
-- her talk (once main/input.lua's M.SPOTS lists class_spot). She stands on a save with a class record (o.shown): a
-- coop save or the Online save.
-- Her parts load off the game thread, one after the other. The pass that makes her looks them all up again. Her size is
-- a claim on core/skeleton_size.lua. The actor's path stays in the store, so the next Lua load removes the body this
-- one left.
-- NEAR: cm within which her parts load and her body is made; at 40 m she visibly popped in (Schizo, 18 December). EVE
-- arrives 120 m from her (world/maps/sboxion/data.lua's city) and Lily's intro shows her right then (online.tour).
-- RETRY: 250 ms ticks after a failed build before the next try: a part's load can wait out load.lua's WAIT behind a
-- map's (back from the tetrapod, game log of 18 December), so a failure is not for good.
local Aria={NEAR=15000,FAR=16000,TALK=250,RETRY=120,WHO='fight.classes'}
-- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Aria.MAP='/game/sbo_world/xion_p'
-- Her place: EVE's capsule centre and yaw where Schizo stood for sbo class trainer here (15 December, game log line
-- 'Paste into trainer/aria.lua'). sbo class trainer here still moves her until the mod reloads.
Aria.AT={X=-12219.7,Y=18501.4,Z=75.6,yaw=165.4}
Aria.DOWN=90 -- cm from EVE's capsule centre to the floor, until her own mesh's offset is read (body.lua's down).
Aria.ABOVE=220 -- cm: a marker's anchor above the floor. Copy of story/adam/spot.lua's.
-- Copy of characters/roster.lua's row rael (body, face, hair and its AnimBP) and of online/tour/lily.lua's stand,
-- the blend space whose input 0 is EVE standing.
Aria.PARTS={
    {key='body',path='/Game/Art/Character/SBO/Rael/SBO_Rael_Body.SBO_Rael_Body'},
    {key='face',path='/Game/Art/Character/SBO/Rael/SBO_Rael_Face.SBO_Rael_Face'},
    {key='hair',path='/Game/Art/Character/SBO/Rael/SBO_Rael_Hair.SBO_Rael_Hair'},
    {key='hair_anim',class=true,
        path='/Game/DLC_1/Art/Character/PC/00_HR/EVE_HR_Nier_03/EVE_HR_Nier_03_AnimBP.EVE_HR_Nier_03_AnimBP_C'},
    {key='stand',asset=true,
        path='/Game/Art/Character/PC/CH_P_EVE_01/Animation/IdleRun_BS_Peaceful.IdleRun_BS_Peaceful'},
}
-- Copy of characters/roster.lua's row rael's hair place (socket Bip001-Head, as for Kaya).
Aria.HAIR={socket='Bip001-Head',rotation={Pitch=-90,Yaw=0,Roll=-90},location={X=0,Y=0,Z=0}}

-- o: me() (core/where.lua's), game (body.lua's, or a fake: load(part) an object, false while it loads or nil,
-- spawn(got, at, yaw) a body, same(body), remove(body), sweep(path, mesh)), skel (core/skeleton_size.lua), shown() true
-- on a coop save, open() her talk, store (core/link.lua's store), log(m), off() true after sbo off, paint(body) her
-- colours (paint.lua's apply on the body's mesh).
function Aria.new(o)
    local self={}
    local at=Aria.AT
    local body,failed=nil,nil
    local swept,claimed=false,false
    local function near(cm)
        local m=o.me()
        if not (at and m and m.map==Aria.MAP) then return false end
        local dx,dy,dz=m.at.X-at.X,m.at.Y-at.Y,m.at.Z-at.Z
        return dx*dx+dy*dy+dz*dz<=cm*cm
    end
    local function gone()
        if body then
            pcall(o.game.remove,body)
            pcall(o.store.save,'')
        end
        if claimed then pcall(o.skel.release,Aria.WHO) end
        claimed=false
        body=nil
    end
    local function stop(why)
        gone()
        if not failed then o.log('aria: no body: '..tostring(why)) end -- Once until she stands, not at each retry.
        failed=Aria.RETRY
    end
    local function build()
        local got={}
        for _,p in ipairs(Aria.PARTS) do
            local a=o.game.load(p)
            if a==nil then return stop(p.path:match('[^.]+$')..' is missing on this PC') end
            if not a then return end
            got[p.key]=a
        end
        local sized,why=o.skel.claim(Aria.WHO,got.body)
        if not sized then return stop(why) end
        claimed=true
        body=o.game.spawn(got,at,at.yaw) -- Her mesh faces its actor's forward (seen in game on 21 December 2026).
        failed=nil
        pcall(o.store.save,body.path)
        local painted,no=pcall(o.paint,body)
        if not painted then o.log('aria: not painted: '..tostring(no)) end
        o.log(string.format('aria: stands at %.0f %.0f %.0f%s',at.X,at.Y,at.Z,body.lit and ', '..body.lit or ''))
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,path=pcall(o.store.load)
            if ok and path and path~='' then pcall(o.game.sweep,path,Aria.PARTS[1].path) end
        end
        local m=o.me()
        if o.off() or not at or not (m and m.map==Aria.MAP) or not o.shown() then
            failed=nil
            return gone()
        end
        if body and not o.game.same(body) then gone() end -- The map was loaded again.
        if body then
            if not near(Aria.FAR) then gone() end
        elseif failed and failed>0 then failed=failed-1
        elseif near(Aria.NEAR) then
            local ok,why=pcall(build)
            if not ok then stop(why) end
        end
    end
    function self.hint()
        -- npc: her point (EVE's capsule centre where she stands, her hip), where the SBO menu draws the talk prompt.
        if o.shown() and near(Aria.TALK) then
            return {say=function(w) return w.classes.trainer.hint end,npc={X=at.X,Y=at.Y,Z=at.Z}}
        end
    end
    -- Her place for a world marker and the intro's camera (online.tour's): {at=the anchor over her, feet=her floor,
    -- yaw=the way she faces}, or nil while not shown.
    function self.at()
        if not (at and o.shown()) then return nil end
        local z=at.Z-Aria.DOWN
        return {at={X=at.X,Y=at.Y,Z=z+Aria.ABOVE},feet={X=at.X,Y=at.Y,Z=z},yaw=at.yaw}
    end
    function self.press()
        if not (o.shown() and near(Aria.TALK)) then return false end
        o.open()
        return true
    end
    -- sbo class trainer here: her place is EVE's now, until the mod reloads; the body is made again there. Gives the
    -- line for AT.
    function self.here(place)
        at={X=place.X,Y=place.Y,Z=place.Z,yaw=place.yaw}
        gone()
        failed=nil
        return string.format('Aria.AT={X=%.1f,Y=%.1f,Z=%.1f,yaw=%.1f}',at.X,at.Y,at.Z,at.yaw)
    end
    -- Her place while her body stands, else nil: her training ground's (ground/ground.lua).
    function self.place() return body and at or nil end
    -- The AnimBP's instance of her body while she stands on it (body.lua's spawn), else nil.
    function self.anim() return body and o.game.same(body) and body.anim or nil end
    -- For the arrival's movie: her actor, her face and the way she faces while she stands, else nil.
    function self.body()
        if body and o.game.same(body) then return {actor=body.actor,face=body.face,yaw=at.yaw} end
    end
    function self.status()
        return 'aria: '..(not at and 'no place' or body and 'here' or failed and 'no body' or 'away')
    end
    return self
end
return Aria
