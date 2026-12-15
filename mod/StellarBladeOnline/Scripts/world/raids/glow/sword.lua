-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/glow/sword.lua: a raid tier's colour (zones/paint.lua's COLOURS) on the glowing parts of EVE's own sword,
-- ticked every 250 ms on the game thread by glow.lua. It finds the sword with no scan: WeaponComponent of EVE's
-- Blueprint (CH_P_EVE_01_Blueprint_C, read in the game's pak), which the Blueprint sets to her mesh slot 5.
-- What is written, from the game's material data and compiled shaders:
--   Blood Edge (master CH_W_Sword_02) glows by Emissive_Color x Emissive_Intensity on the strips of its mask. Both are
--     off by default (black and 0) and no instance sets them. EmissiveColor and EmissivePower do not exist there.
--   SB's character masters, which some closet weapons use, glow by EmissiveColor x EmissivePower. A slot that glows
--     already (a power above 0) takes the tier's colour at its own brightness. A slot with no power stays as it is: a
--     hilt with a white mask would light up whole.
-- SB's perfect parry heats the same strips through a parameter collection. The two add up.
-- SB makes a dynamic instance for each slot when it sets the sword's mesh (SetMeshInfo 0x1420c0ba0), so the saved
-- material is the one written to: each value is read first and written back. A slot with no instance (a closet weapon
-- with more slots) gets one of ours, taken off again.
-- The raid glow wins over a closet weapon's own glow while a colour is picked. Off gives the weapon its own back.
-- The closet's mesh swap and SB's reset of the sword change the mesh or the instances: the next pass sees it, gives
-- back what is still worn and writes again.
-- After a Lua reload with the glow on, the values read are ours. Blood Edge's are known (off). An instance past SB's
-- three slots counts as ours and goes: the mesh's own material shows again. Known limit: a glow colour of its own in
-- one of SB's three instances comes back only once SB sets the sword again (an equipment change or a map load).
-- The engine's calls, read in Ghidra (SB-Win64-Shipping.exe, build 26123051), native entries: GetNumMaterials
-- 0x14662af80, GetMaterial 0x14662af60, SetMaterial 0x14662b380, CreateDynamicMaterialInstance 0x14662ae80,
-- K2_GetScalarParameterValue 0x1465e0f40, K2_GetVectorParameterValue 0x1465e0f80, SetScalarParameterValue 0x1465e0fb0,
-- SetVectorParameterValue 0x1465e0ff0.
local COLOURS=require('world.raids.zones.paint').COLOURS
local Sword={
    POWER=20,   -- Emissive_Intensity. Not seen in the game yet.
    SB_SLOTS=3, -- the slots of Blood Edge's mesh: SB has an instance in each
    PER_PASS=2, -- slots written in a pass
    SLOW_MS=8,  -- a pass slower than this is logged, once a minute at most
    MISSING=10, -- seconds without a sword on EVE before one log line
}
local MID='/Script/Engine.MaterialInstanceDynamic'
local COLOUR,POWER,OWN_COLOUR,OWN_POWER='Emissive_Color','Emissive_Intensity','EmissiveColor','EmissivePower'

-- o: {U=core.unreal, pawn() EVE or nil, clock() seconds, log(m)}.
function Sword.new(o)
    local U=o.U
    local self={}
    -- The component written to: {c, key (tier, component and mesh), n (its slots), next (the first slot not looked at),
    -- first (the first slot written), slots={[slot]={at (the instance's address), made (ours), over (the slot had an
    -- override before ours), colour, power, own (the values before; own only for a slot recoloured)}}}.
    local worn=nil
    local failed=nil -- The key a call raised on: no new try until another key or Off.
    local said,shown={},{} -- Errors and meshes logged.
    local slow_at,missing_at=-math.huge,nil

    local function say(e)
        e=tostring(e)
        if not said[e] then said[e]=true o.log('glow: '..e) end
    end
    local function vector(m,name)
        local v=m:K2_GetVectorParameterValue(FName(name))
        return {R=v.R,G=v.G,B=v.B,A=v.A}
    end
    -- Our colour at our power: left by an earlier Lua load.
    local function ours(colour,power)
        if power~=Sword.POWER then return false end
        for _,c in ipairs(COLOURS) do
            if math.abs(c[1]-colour.R)+math.abs(c[2]-colour.G)+math.abs(c[3]-colour.B)<0.001 then return true end
        end
        return false
    end
    -- Every slot that still has the instance we wrote to as it was. A component that is gone gets no call.
    local function give_back()
        local w=worn
        worn=nil
        if not w or not U.valid(w.c) then return end
        for slot,s in pairs(w.slots) do
            local ok,e=pcall(function()
                local m=U.valid(w.c:GetMaterial(slot))
                if not m or U.address(m)~=s.at then return end
                if s.made then return w.c:SetMaterial(slot,s.over and U.valid(m.Parent) or nil) end
                m:SetVectorParameterValue(FName(COLOUR),s.colour)
                m:SetScalarParameterValue(FName(POWER),s.power)
                if s.own then m:SetVectorParameterValue(FName(OWN_COLOUR),s.own) end
            end)
            if not ok then say('slot '..slot..' not given back: '..tostring(e)) end
        end
    end
    local function write(w,slot,tier)
        local m=U.valid(w.c:GetMaterial(slot))
        if not m then return end
        local s={}
        if not m:IsA(U.find(MID)) then
            U.each(w.c.OverrideMaterials,function(i,x) if i==slot+1 and U.valid(x) then s.over=true end end)
            m=assert(U.valid(w.c:CreateDynamicMaterialInstance(slot,m,FName('None'))),'a slot got no instance')
            s.made=true
        end
        s.at=U.address(m)
        if s.made then w.slots[slot]=s end -- A raise in the reads takes it off too.
        s.colour,s.power=vector(m,COLOUR),m:K2_GetScalarParameterValue(FName(POWER))
        if ours(s.colour,s.power) then
            s.colour,s.power={R=0,G=0,B=0,A=1},0
            s.made=s.made or slot>=Sword.SB_SLOTS
        end
        local own=m:K2_GetScalarParameterValue(FName(OWN_POWER))>0 and vector(m,OWN_COLOUR)
        local bright=own and math.max(own.R,own.G,own.B) or 0
        if bright>0 then s.own=own end
        w.slots[slot],w.first=s,w.first or slot -- Before the first write: a raise gives it back.
        local c=COLOURS[tier]
        m:SetVectorParameterValue(FName(COLOUR),{R=c[1],G=c[2],B=c[3],A=1})
        m:SetScalarParameterValue(FName(POWER),Sword.POWER)
        if s.own then
            m:SetVectorParameterValue(FName(OWN_COLOUR),{R=c[1]*bright,G=c[2]*bright,B=c[3]*bright,A=own.A})
        end
    end
    -- Whether each slot written so far still has its instance and the first one our power: a new instance of SB's can get
    -- an old one's address.
    local function holds(w)
        for slot,s in pairs(w.slots) do
            local m=U.valid(w.c:GetMaterial(slot))
            if not m or U.address(m)~=s.at then return false end
            if slot==w.first and m:K2_GetScalarParameterValue(FName(POWER))~=Sword.POWER then return false end
        end
        return true
    end
    local function pass(c,mesh,key,tier)
        if worn and (worn.key~=key or not holds(worn)) then give_back() end
        worn=worn or {c=c,key=key,n=c:GetNumMaterials(),next=0,slots={}}
        local w=worn
        if w.next>=w.n then return end
        for _=1,math.min(Sword.PER_PASS,w.n-w.next) do
            w.next=w.next+1
            write(w,w.next-1,tier)
        end
        if w.next<w.n then return end
        local name,slots,made,own=U.text(mesh:GetFullName()),0,0,0
        for _,s in pairs(w.slots) do
            slots,made,own=slots+1,made+(s.made and 1 or 0),own+(s.own and 1 or 0)
        end
        if not shown[name] then
            shown[name]=true
            o.log(string.format('glow: tier %d on %s: %d of %d slots, %d with an instance of ours, %d glowed already',
                tier,name,slots,w.n,made,own))
        end
    end
    local function missing(pawn)
        local now=o.clock()
        missing_at=pawn and (missing_at or now) or nil
        if missing_at and now-missing_at>=Sword.MISSING then say('EVE has no sword to colour (WeaponComponent)') end
    end

    -- tier: the glow's tier, or nil for none.
    function self.tick(tier)
        if not tier then
            failed,missing_at=nil,nil
            return give_back()
        end
        local started,key=os.clock(),tostring(tier)
        local ok,e=pcall(function()
            local pawn=o.pawn()
            local c=pawn and U.valid(pawn.WeaponComponent)
            local mesh=c and U.valid(c.SkeletalMesh)
            if not mesh then return missing(pawn) end
            missing_at=nil
            key=table.concat({tier,U.address(c),U.address(mesh)},' ')
            if key~=failed then
                failed=nil
                pass(c,mesh,key,tier)
            end
        end)
        if not ok then
            failed=key
            give_back()
            say('off until another sword or pick: '..tostring(e))
        end
        local ms=(os.clock()-started)*1000
        if ms>Sword.SLOW_MS and o.clock()-slow_at>=60 then
            slow_at=o.clock()
            o.log(string.format('glow: slow pass %.1f ms',ms))
        end
    end
    -- The parameter names the glow holds on the dynamic instance at that address, as a set; nil for none.
    -- online.partner leaves them out of what the friend gets.
    function self.names(address)
        for _,s in pairs(worn and worn.slots or {}) do
            if s.at==address then return {[COLOUR]=true,[POWER]=true,[OWN_COLOUR]=s.own~=nil or nil} end
        end
    end
    return self
end
return Sword
