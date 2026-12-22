-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/harm.lua: what Purge ends besides a knockdown. A potion ends it too with Field medic's node 2. A
-- row ends others by their flags alone. SB's five rows here have none (Flag, an FName at +0x14 of an EffectTable row).
-- So each gets a flag of ours in the live table while EVE can use one of the two. It gets None again when she cannot.
-- SBOClass_Purge and SBOClass_Cleanse name the five (native/src/fight/classes/classes_rows.h). SB reads the flag when
-- that row starts, so an effect that ran before counts.
-- It also tells whether EVE is down or her skills are blocked now, for the button of Purge (use.lua, burst/slots.lua).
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
    PRICE=9101327, -- SBOClass_PurgePrice: takes the Burst of a Purge that started for nothing.
}
-- EffectTable's rows that stun EVE, have her on the ground or get her up again, each with its name in kStates of
-- native/src/fight/classes/passives/passives.h. All but HitStun have the flag that Purge's cast ends. A skill starts on
-- the ground, so the rows of the flight are not here. P_Eve_FastGetup (4200025) runs beside rows of this list.
local DOWN={2003000,2002500,3000300,3000301,3000302,3000303,3000304,3000318,3000319,3000321,3000322,3000326,3000327,
    3000502,3000503,3000506,3000507,5901088,5901089}
-- on: the set of passives/engine.lua's harms(). Whether Purge may start through what holds her now. Never out of a grab
-- (LinkState_PC).
function Harm.down(on)
    if on[2006001] then return false end
    for _,id in ipairs(DOWN) do if on[id] then return true end end
    return false
end
-- Whether the game refuses her Beta and Burst skills (BlockEnergySkill).
function Harm.blocked(on) return on[4100001]==true end
-- o: clock() in seconds; log(text).
function Harm.new(o)
    local self={}
    local was,looked,said=nil,nil,{} -- said: by row, why its flag is not written, logged once.
    -- Each 250 ms pass. on: whether EVE can use Purge or a potion of hers ends the same. Rows are written when that
    -- changed. A look every CHECK s repairs them while it is on and tries again what failed.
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
            if why and why~=said[name] then
                o.log(('purge, field medic: the flag of %s is not written: %s'):format(name,why))
            end
            said[name]=why
        end
    end
    return self
end
return Harm
