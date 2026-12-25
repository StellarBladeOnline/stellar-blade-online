-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of fight/tiers/paint.lua (enemy-tiers branch, c7484258f), with its test: the log lines say raid
-- zone; a restore waits for slot 0 to be ours and the first paint of a class logs its material parameters.
-- Copies Survival Protocol's tier tint (SurvivalProtocol ue4ss_RoguelikeMode/Scripts/main.lua lua491: TIERS colours,
-- BASE_TINT/GLOW_*, hasBaseTint and applyTier's tint block). Schizo allowed the copy; it falls under the SBO License.
-- world/raids/zones/paint.lua: the colour of the raid zone boss, ticked every 250 ms by wiring.lua on the game thread
-- (main/pass.lua's loop). The native part finds the boss's ASBCharacter on the game thread and lists its address in
-- the raid status line's ch= (native/src/world/raids/raid_game.inc); zones/look.lua makes the list. This file matches
-- those addresses against the SBCharacter actors of EVE's world (core/unreal.lua's actors_of, one scan a second at
-- most) and colours them as SP does: raid tier n gets SP's TIERS[n] colour. A class with a body tint gets the body
-- tint, the glow colour and glow power 8; any other class the glow colour at glow power 8. The body tint goes 0.35 of
-- the way from white to the colour (body_tint below), so no channel falls under 0.65. Schizo picked both values in a
-- comparison of coloured enemies in the game (2026-12-22). The tint x 3 at glow power 20 was too strong. SP's x 1.8 at
-- power 4 was too faint in daylight (Schizo, 2026-12-09). In every class a slot with no glow mask of its own gets glow
-- power 0 and the body tint (see plain()). The first colour of a class logs its path (base tint and glow, or glow)
-- and the number of those slots. SB makes each slot a
-- MaterialInstanceDynamic on the first call. The slot materials are saved before the first paint: off, faulted or
-- stop() (sbo off) set them back at once, an actor that left the list gets them back 8 s later (its death dissolve
-- done; SB pools bodies). Held and no state make no call. UE4SS gives a new object for each property read, so a mesh
-- is known by its address.
-- The game's parts, read in Ghidra (SB-Win64-Shipping.exe, build 26123051):
--   ACharacter.Mesh: property params 0x14651b540 (name 0x145bd1ca0 "Mesh", an object property at +0x328, class
--     SkeletalMeshComponent through 0x140edc3b0 -> 0x144923a70), in ACharacter's property list 0x14651b920.
--   UMeshComponent.SetVectorParameterValueOnMaterials(FName, FVector): native entry 0x1465e6cd0, exec 0x144888f10,
--     body 0x1440df990: a slot that is not a MaterialInstanceDynamic gets one (vtable +0x5a0), then the value.
--   UMeshComponent.SetScalarParameterValueOnMaterials(FName, float): native entry 0x1465e6cc0, exec 0x144889080, body
--     0x1440df740, the same walk.
--   UPrimitiveComponent.GetNumMaterials: native entry 0x14662af80. GetMaterial(int32): native entry 0x14662af60.
--     SetMaterial(int32, Material): native entry 0x14662b380.
--   UMaterialInstanceDynamic.K2_GetTextureParameterValue(FName): native entry 0x1465e0f60, exec 0x144883ac0: the
--     instance's own value, else its parent's GetTextureParameterValue (vtable +0x3e8): UMaterialInstance 0x144309a20
--     asks its parent in turn, UMaterial 0x1442fcb00 gives the master's default.
--   UMaterialInstanceDynamic.SetScalarParameterValue(FName, float): native entry 0x1465e0fb0, exec 0x144884430.
--     SetVectorParameterValue(FName, FLinearColor): native entry 0x1465e0ff0, exec 0x144883770.
-- The parameter names and the classes with a body tint are SP's, from the game's material data.
local Paint={
    -- raid tiers 1-6 (SP's green, blue, red, purple, gold, omega orange); bosses alike
    COLOURS={{0.10,1.00,0.15},{0.10,0.35,1.00},{1.00,0.05,0.05},{0.70,0.05,1.00},{1.00,0.70,0.05},{1.00,0.38,0.00}},
    PER_PASS=4,       -- paints a pass; also slot-0 checks a pass
    SCAN=1,           -- seconds between two actor scans
    RESTORE_AFTER=8,  -- seconds after an actor left the list
    SLOW_MS=8,        -- a pass slower than this is logged, once a minute at most
}
local BASE_TINT,GLOW_COLOR,GLOW_PARAM,GLOW_POWER='Base Color Tint','EmissiveColor','EmissivePower',8.0
local TINT_SHARE=0.35
local BARE_GAIN=5 -- times the colour, on a floor tentacle (CH_M_NA_14_*): no slot of it glows
-- One channel of the body tint: 1 (white) leaves the texture as it is.
local function body_tint(c) return 1+(c-1)*TINT_SHARE end
local HAS_BASE_TINT={
    CH_M_NA_03_BP_C=true,CH_M_NA_03_Var01_BP_C=true,CH_M_NA_03_Var02_BP_C=true,CH_M_NA_07_02_Blueprint_C=true,
    CH_M_NA_09_Blueprint_C=true,CH_M_NA_29_Blueprint_C=true,CH_M_NA_29_Var1_Blueprint_C=true,
    CH_M_NA_43_Blueprint_C=true}

-- o: {U=core.unreal, ctx() a world context (EVE's pawn) or nil, clock() seconds, log(m)}.
function Paint.new(o)
    local U=o.U
    local self={}
    local records={} -- by address: {actor, mesh, mesh_at, saved (slot materials from 0), count, tier, mid, left_at}
    local found={}   -- by address: actors of the last scan still to paint
    local failed={}  -- by address: an engine call raised; no retry until it leaves the list
    local said={}    -- classes whose error was logged
    local shown={}   -- classes whose first colour was logged
    local here={}    -- address -> its actor while it is listed, coloured or not. Not in fight/tiers.
    local next_scan,cursor,slow_at,miss_at=-math.huge,0,-math.huge,-math.huge

    local function class_of(actor)
        local ok,name=pcall(function() return actor:GetClass():GetFName():ToString() end)
        return ok and name or '?'
    end
    local function forget(address)
        records[address],found[address]=nil,nil
    end
    local function restore(address,r)
        -- The mesh too: streaming may have dropped it (a call on a freed component is not caught by pcall). Only
        -- while slot 0 is still our instance: a death show can swap the slots for death materials. Setting the
        -- saved ones back would undo its fade. Tachy's raid death swaps none. Not in fight/tiers.
        if U.valid(r.actor) and U.valid(r.mesh) then
            local ok,ours=pcall(function()
                local m=U.valid(r.mesh:GetMaterial(0))
                return (m and U.address(m))==r.mid
            end)
            if ok and ours then
                for i=0,r.count-1 do pcall(function() r.mesh:SetMaterial(i,r.saved[i]) end) end
            end
        end
        forget(address)
    end
    -- The vector and scalar parameters slot materials (and their parents, 4 deep) set, logged once per class before
    -- its first paint: which of BASE_TINT, GLOW_COLOR and GLOW_PARAM a boss's materials take. Not in fight/tiers.
    local function parameters(mesh)
        local vec,sca,seen={},{},{}
        local function names(list,into)
            pcall(function()
                list:ForEach(function(_,e)
                    local n=e:get().ParameterInfo.Name:ToString()
                    if not seen[n] then seen[n]=true; into[#into+1]=n end
                end)
            end)
        end
        for i=0,mesh:GetNumMaterials()-1 do
            local m=U.valid(mesh:GetMaterial(i))
            for _=1,4 do
                if not m then break end
                names(m.VectorParameterValues,vec)
                names(m.ScalarParameterValues,sca)
                local ok,parent=pcall(function() return U.valid(m.Parent) end)
                m=ok and parent or nil
            end
        end
        table.sort(vec); table.sort(sca)
        return vec,sca
    end
    local function restore_all()
        for address,r in pairs(records) do restore(address,r) end
        found,failed,here={},{},{}
    end
    -- A slot whose material has no glow mask of its own samples its master's placeholder, the words "CHMask NoneAlpha /
    -- RED Channel / GREEN Channel / Blue Channel": no glow there, the body tint instead. True for such a slot, false for one with a mask
    -- of its own, nil for a material with no such parameter.
    local function plain(m,col)
        local ok,mask=pcall(function()
            -- A null texture (a slot with no such parameter) has no name to read.
            local texture=U.valid(m:K2_GetTextureParameterValue(FName('Emissive')))
            return texture and texture:GetFName():ToString()
        end)
        if not ok or not mask then return nil end
        if mask~='DefaultTexture_RGB' then return false end
        m:SetScalarParameterValue(FName(GLOW_PARAM),0.0)
        m:SetVectorParameterValue(FName(GLOW_COLOR),{R=0,G=0,B=0,A=0})
        m:SetVectorParameterValue(FName(BASE_TINT),{R=body_tint(col.X),G=body_tint(col.Y),B=body_tint(col.Z),A=1})
        return true
    end
    -- SP's tint block on one actor; the slot materials saved first when there is no record yet.
    local function paint(address,actor,mark)
        local colour=Paint.COLOURS[mark.tier]
        if not colour then return end
        here[address]=actor
        local plains=0
        local ok,e=pcall(function()
            local mesh=assert(U.valid(actor.Mesh),'no mesh')
            local class=class_of(actor)
            if not shown[class] then
                local ok_p,vec,sca=pcall(parameters,mesh)
                if ok_p and (#vec>0 or #sca>0) then
                    o.log('raid zone: '..class..' parameters: vector '..table.concat(vec,',')..'; scalar '
                        ..table.concat(sca,','))
                end
            end
            local mesh_at=U.address(mesh)
            local r=records[address]
            -- Another mesh (streaming made it again): its own materials are the ones to give back.
            if r and r.mesh_at~=mesh_at then r=nil end
            if not r then
                local saved,count={},mesh:GetNumMaterials()
                for i=0,count-1 do saved[i]=U.valid(mesh:GetMaterial(i)) end
                r={actor=actor,saved=saved,count=count,mesh_at=mesh_at}
                records[address]=r
            end
            r.mesh,r.tier=mesh,mark.tier
            local col={X=colour[1],Y=colour[2],Z=colour[3]}
            if HAS_BASE_TINT[class_of(actor)] then
                mesh:SetVectorParameterValueOnMaterials(FName(BASE_TINT),
                    {X=body_tint(col.X),Y=body_tint(col.Y),Z=body_tint(col.Z)})
            end
            mesh:SetVectorParameterValueOnMaterials(FName(GLOW_COLOR),col)
            mesh:SetScalarParameterValueOnMaterials(FName(GLOW_PARAM),GLOW_POWER)
            local own,bare={},{} -- slots with a glow mask of their own, slots without one
            for i=0,r.count-1 do
                local slot=U.valid(mesh:GetMaterial(i))
                local p=plain(slot,col)
                if p then plains,bare[#bare+1]=plains+1,slot elseif p==false then own[#own+1]=slot end
            end
            -- Beside a body-tinted slot those would glow at their mask alone: Abaddon (CH_M_NA_39) was green from the
            -- hips down with his own colours above. They get the body tint too.
            if plains>0 then
                for _,slot in ipairs(own) do
                    slot:SetVectorParameterValue(FName(BASE_TINT),
                        {R=body_tint(col.X),G=body_tint(col.Y),B=body_tint(col.Z),A=1})
                end
            end
            -- No glow anywhere: the body tint alone has to show the colour. A tint of at most 1 only darkens the red
            -- skin of CH_M_NA_14: its green and its blue were black. Any other body keeps the body tint of plain().
            if #own==0 and class_of(actor):find('^CH_M_NA_14_') then
                for _,slot in ipairs(bare) do
                    slot:SetVectorParameterValue(FName(BASE_TINT),
                        {R=col.X*BARE_GAIN,G=col.Y*BARE_GAIN,B=col.Z*BARE_GAIN,A=1})
                end
            end
            local m=U.valid(mesh:GetMaterial(0))
            r.mid=m and U.address(m)
        end)
        found[address]=nil
        if ok then
            local class=class_of(actor)
            if not shown[class] then
                shown[class]=true
                o.log('raid zone: '..class..' coloured (tier '..mark.tier..', '
                    ..(HAS_BASE_TINT[class] and 'base tint and glow' or 'glow')
                    ..(plains>0 and ', placeholder slots tinted: '..plains or '')..')')
            end
            return
        end
        failed[address]=true
        local class=class_of(actor)
        if not said[class] then
            said[class]=true
            o.log('raid zone: '..class..' not coloured: '..tostring(e))
        end
    end
    -- The slot-0 check of one record: an actor gone is forgotten with no call; another mesh, or a slot 0 that is not
    -- our instance (SB set its own material), is painted again.
    local function check(address,mark)
        local r=records[address]
        if not U.valid(r.actor) then return forget(address) end
        if failed[address] or not mark then return end
        local ok,again=pcall(function()
            local mesh=U.valid(r.actor.Mesh)
            local m=mesh and U.valid(mesh:GetMaterial(0))
            return not mesh or U.address(mesh)~=r.mesh_at or (m and U.address(m))~=r.mid
        end)
        if ok and again then paint(address,r.actor,mark) end
    end

    local function pass(state,list)
        if state=='off' or state=='faulted' then return restore_all() end
        if state~='on' then return end -- held, or no state this pass
        local now=o.clock()
        local listed={}
        for _,m in ipairs(list) do listed[m.addr]=m end
        for address in pairs(failed) do if not listed[address] then failed[address]=nil end end
        for address in pairs(here) do if not listed[address] then here[address]=nil end end
        for address,r in pairs(records) do
            if listed[address] then r.left_at,here[address]=nil,r.actor
            elseif not r.left_at then r.left_at=now
            elseif now-r.left_at>=Paint.RESTORE_AFTER then restore(address,r) end
        end
        -- Wanted: listed, not failed, with no record or a record of another tier.
        local painted,missing=0,false
        for address,m in pairs(listed) do
            local r=records[address]
            if not failed[address] and (not r or r.tier~=m.tier) and painted<Paint.PER_PASS then
                local actor=r and U.valid(r.actor) or U.valid(found[address])
                if actor then
                    paint(address,actor,m)
                    painted=painted+1
                else
                    missing=true
                end
            end
        end
        if missing and painted<Paint.PER_PASS and now>=next_scan then
            next_scan=now+Paint.SCAN
            local ctx=o.ctx()
            local ok,actors=pcall(U.actors_of,U.find('/Script/SB.SBCharacter'),'SBCharacter',ctx)
            found={}
            local seen,matched=0,0
            for _,actor in ipairs(ok and ctx and actors or {}) do
                seen=seen+1
                local address=U.address(actor)
                local m=listed[address]
                if m and not failed[address] and not records[address] then
                    matched=matched+1
                    if painted<Paint.PER_PASS then
                        paint(address,actor,m)
                        painted=painted+1
                    else
                        found[address]=actor
                    end
                end
            end
            if matched==0 and now-miss_at>=60 then
                miss_at=now
                o.log(string.format('paint: a scan of %d SBCharacters matched none of the %d listed (%s)',seen,#list,
                    ok and (ctx and 'scanned' or 'no world') or tostring(actors)))
            end
        end
        -- Round robin over the records, PER_PASS a pass.
        local keys={}
        for address in pairs(records) do keys[#keys+1]=address end
        table.sort(keys)
        for k=1,math.min(Paint.PER_PASS,#keys) do
            local address=keys[(cursor+k-1)%#keys+1]
            if records[address] then check(address,listed[address]) end
        end
        cursor=#keys>0 and (cursor+Paint.PER_PASS)%#keys or 0
    end

    -- state: the native status word (on, held, off, faulted or nil); list: {{tier, addr}} from ch= (zones/look.lua).
    function self.tick(state,list)
        local started=os.clock()
        pass(state,list or {})
        local ms=(os.clock()-started)*1000
        if ms>Paint.SLOW_MS and o.clock()-slow_at>=60 then
            slow_at=o.clock()
            o.log(string.format('paint: slow pass %.1f ms (%d actors listed)',ms,#(list or {})))
        end
    end
    -- The listed actors it found, coloured or not: {{address, actor}}, for zones/blink.lua. Not in fight/tiers.
    function self.actors()
        local out={}
        for address,actor in pairs(here) do
            if U.valid(actor) then out[#out+1]={address=address,actor=actor} end
        end
        return out
    end
    -- sbo off: every look back.
    function self.stop() restore_all() end
    return self
end

return Paint
