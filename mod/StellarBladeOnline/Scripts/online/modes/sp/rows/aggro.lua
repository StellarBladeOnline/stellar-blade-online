-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The aggro order's two rows as native/src/online/modes/sp/aggro_rows.h writes them, for the read-back
-- (online/modes/sp/rows/rows.lua). The same shape as list.lua, which is generated.
return {word='spaggro',rows={
    {'EffectTable','RL_E_Aggro',9105001,{}},
    {'EventActorEffectTable','RL_AE_Aggro',9105001,{}},
}}
