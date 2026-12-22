-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/harm.lua: what Purge ends besides a knockdown. A row ends others by their flags alone, and SB's
-- five rows here have none (Flag, an FName at +0x14 of an EffectTable row). So each gets a flag of ours in the live
-- table while EVE can use Purge, and None again when she cannot. SBOClass_Purge names the five
-- (native/src/fight/classes/classes_rows.h). SB reads the flag when Purge starts, so an effect that ran before counts.
-- No row is kept between two looks. None is what SB ships, so a Lua reload can still put it back.
local Live=require('fight.classes.rows.live')
local Harm={
    ROWS={
        {'BlockEnergySkill','SBOClass_HarmEnergy'},                    -- No Beta or Burst skill: 10 or 15 s.
        {'BlockShieldRegen_PC','SBOClass_HarmShield'},                 -- The shield does not refill after a hit.
        {'BlockShieldRegenWhenShieldZero_PC','SBOClass_HarmBroken'},   -- Nor once it is broken.
        {'M_HunchbackB_BlockShieldRegen','SBOClass_HarmHunch'},        -- Nor after the hunchback's hit: 10 s.
        {'HitStun','SBOClass_HarmStun'},
    },
    CHECK=2, -- Seconds between two looks at rows that should not have changed.
}
-- o: clock() in seconds; log(text).
function Harm.new(o)
    local self={}
    local was,looked,said=nil,nil,{} -- said: by row, why its flag is not written, logged once.
    -- Each 250 ms pass. on: whether EVE can use Purge. Rows are written when that changed. A look every CHECK s repairs
    -- them while it is on and tries again what failed.
    function self.tick(on)
        local now=o.clock()
        if on==was and (now-looked<Harm.CHECK or not on and next(said)==nil) then return end
        was,looked=on,now
        for _,r in ipairs(Harm.ROWS) do
            local name,flag=r[1],r[2]
            local ok,ours=pcall(function()
                local row=Live.row('EffectTable',name)
                if not (Live.reads(row,'Flag','None') or Live.reads(row,'Flag',flag)) then return false end
                Live.name(row,'Flag',on and flag or 'None')
                return true
            end)
            local why=not ok and tostring(ours) or on and not ours and 'another mod changed its flag' or nil
            if why and why~=said[name] then o.log(('purge: the flag of %s is not written: %s'):format(name,why)) end
            said[name]=why
        end
    end
    return self
end
return Harm
