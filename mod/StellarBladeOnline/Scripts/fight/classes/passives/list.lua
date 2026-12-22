-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/list.lua: the passive skills of the classes, data only.
-- EVENTS: the triggers of passives by the number of results sbo_tool_burst gives (native/src/fight/classes/passives/
-- passives.h). 1 to 4 are the Burst buttons. LAST: the highest one, so the arguments the export needs.
local List={
    EVENTS={[5]='parry',[6]='dodge',[7]='kill',[8]='hit',[9]='hurt',[10]='broken',[11]='potion',[12]='sip',
        [13]='tumbler',[14]='wind',[15]='boss_share',[16]='boss_broken',[17]='elite'},
    LAST=17,
}
return List
