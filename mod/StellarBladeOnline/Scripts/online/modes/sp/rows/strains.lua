-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The strains' 39 rows as native/src/online/modes/sp/strain_rows.h writes them, for the read-back
-- (online/modes/sp/rows/rows.lua). The same shape as list.lua, which is generated.
local out={word='strains',rows={
    {'EffectTable','SBOStrain_Frost',9104001,{}},
    {'EffectTable','SBOStrain_FrostHit',9104002,{}},
    {'EffectTable','SBOStrain_Rage',9104003,{}},
    {'EffectTable','SBOStrain_GuardHP',9104004,{}},
    {'EffectTable','SBOStrain_GuardShield',9104005,{}},
    {'EffectTable','SBOStrain_RageRange',9104007,{}},
    {'EffectTable','SBOStrain_Third',9104006,{}},
}}
-- A Revenant's strike by the number of its SP_Mob row.
for n=2,33 do out.rows[#out.rows+1]={'EffectTable',('SBOStrain_Swing%02d'):format(n),9104010+n,{}} end
return out
