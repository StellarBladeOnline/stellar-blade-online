-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/hud_icons.lua: SBO's drawn icon of a class skill on SB's own Burst slot of the HUD (the four
-- that show while R1 is held), over the icon SB took from EVE's own skill of that button. SB fills a slot from the
-- AcquisitionSkillTable row's SkillIconName (FUN_141eb1730 on build 26123051, not each frame): a name of a cooked
-- texture, which our PNGs are not. So the slot's own images get our texture instead:
-- * WB_MainHUD_Skill_BurstSlot_C (/Game/Art/UI/Widget/HUD/WB_MainHUD_Skill_BurstSlot) binds Image_Slot (the icon) and
--   Image_Slot_dim (its dimmed copy) in its native constructor FUN_141ebd380. WB_MainHUD_Skill holds four of them,
--   WB_Burst_Slot1 to WB_Burst_Slot4 (its widget tree in the paks of 26123051).
-- * The slots are named by their class's Construct (a hook, once the keep holds the class), else by a look over every
--   object (FindAllOf, 25 to 80 ms) at most once a RETRY s while a slot with a class skill is missing.
-- * Each tick (250 ms) an image whose texture is not ours gets it again, as SB's rebuild puts back its own. A button
--   without a class skill gets back the texture SB had, and so does every slot at sbo off. Nothing of the engine's holds
--   that texture while ours shows, so it goes back only while it is still that object. Else the slot keeps ours until SB
--   draws it again.
local HudIcons={
    SLOT='/Game/Art/UI/Widget/HUD/WB_MainHUD_Skill_BurstSlot.WB_MainHUD_Skill_BurstSlot_C',
    RETRY=10,
    IMAGES={'Image_Slot','Image_Slot_dim'},
    -- Button i's slot in SB's HUD: slot 3 shows button 4, slot 4 button 3 (FUN_141eb1730's entries, read for the
    -- Burst buttons on 14 December 2026).
    -- shortcut: WB_Burst_SlotN is taken to be the HUD's entry N, check at the game check.
    SLOT_OF={1,2,4,3},
}
-- The slot number of a slot widget's full name ('... .WB_Burst_Slot3'); nil for the class default or another widget.
function HudIcons.number(full)
    full=tostring(full or '')
    if full:find('Default__',1,true) then return nil end
    return tonumber(full:match('%.WB_Burst_Slot(%d)$'))
end
-- o: id(i) (the class skill on Burst button i, nil: EVE's own), picture(id) (its Texture2D, nil: none yet), keep
-- (core/keep.lua), hook(path, callback) (a hook on the class's Construct; raises when it fails), find(class) (every
-- object of a class), valid(object), now, log.
function HudIcons.new(o)
    local self={}
    local slots,was={},{} -- slot number -> widget; slot number -> {image name -> {t=the texture SB had, full=its full name}}
    local look_at,hooked=0,false
    o.keep.want({HudIcons.SLOT})
    local function note(w)
        local ok,full=pcall(function() return w:GetFullName() end)
        local n=ok and HudIcons.number(full)
        if n then slots[n]=w; was[n]=nil end
    end
    local function hook()
        if hooked or not o.keep.serves(HudIcons.SLOT) then return end
        hooked=true
        local ok,e=pcall(o.hook,HudIcons.SLOT,function(ctx)
            local ok2,w=pcall(function() return ctx:get() end)
            if ok2 and w then note(w) end
        end)
        o.log(ok and 'burst icons: hook on WB_MainHUD_Skill_BurstSlot_C:Construct' or 'burst icons: no hook: '..tostring(e))
    end
    local function image(w,name)
        local ok,img=pcall(function() return w[name] end)
        return ok and o.valid(img) or nil
    end
    local function address(x)
        local ok,a=pcall(function() return x:GetAddress() end)
        return ok and a or nil
    end
    local function texture_of(img)
        local ok,t=pcall(function() return img.Brush.ResourceObject end)
        return ok and o.valid(t) or nil
    end
    local function full(x)
        local ok,name=pcall(function() return x:GetFullName() end)
        return ok and name or nil
    end
    local function put(img,t) pcall(function() img:SetBrushFromTexture(t,false) end) end
    -- Slot n's images back to SB's textures.
    local function give_back(n)
        local w=was[n]
        if not w then return end
        was[n]=nil
        local slot=o.valid(slots[n])
        if not slot then return end
        for name,had in pairs(w) do
            local img,t=image(slot,name),had and o.valid(had.t)
            if img and t and full(t)==had.full then put(img,t) end
        end
    end
    function self.tick()
        hook()
        local wants={}
        for i,n in ipairs(HudIcons.SLOT_OF) do
            local id=o.id(i)
            wants[n]=id and o.picture(id) or false
        end
        local missing=false
        for n,t in pairs(wants) do
            if t and not o.valid(slots[n]) then missing=true end
        end
        if missing and o.now()>=look_at then
            look_at=o.now()+HudIcons.RETRY
            for _,w in ipairs(o.find('WB_MainHUD_Skill_BurstSlot_C') or {}) do note(w) end
        end
        for n,t in pairs(wants) do
            local slot=o.valid(slots[n])
            if t and slot then
                was[n]=was[n] or {}
                for _,name in ipairs(HudIcons.IMAGES) do
                    local img=image(slot,name)
                    local now_t=img and texture_of(img)
                    if img and address(now_t)~=address(t) then
                        if was[n][name]==nil then was[n][name]=now_t and {t=now_t,full=full(now_t)} or false end
                        put(img,t)
                    end
                end
            elseif not t then give_back(n) end
        end
    end
    -- sbo off: every slot back to SB's icon.
    function self.stop() for n in pairs(was) do give_back(n) end end
    return self
end
return HudIcons
