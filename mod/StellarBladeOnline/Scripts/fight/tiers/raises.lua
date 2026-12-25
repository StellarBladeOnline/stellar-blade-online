-- fight.tiers' copy of WORLD_TIERS and WORLD_BOSSES (online/modes/sp/legacy/spmenu.lua): the raises of the Online save.
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A coop save reads these numbers from the file that Survival Protocol writes. In Online a tier must never miss: a
-- mission counts for the tier it was started at. So Online needs no file. The rate is added to MaxHP and attack: 0.5
-- is +50 %.
local function line(hp,atk) return {hp=hp,atk=atk,effects={}} end
return {
    tiers={line(0.5,0.2),line(1,0.35),line(1.5,0.5),line(2,0.65),line(3,0.8),line(4,1)},
    bosses={line(0.25,0.1),line(0.5,0.2),line(0.75,0.3),line(1,0.4),line(1.25,0.5),line(1.5,0.6)},
}
