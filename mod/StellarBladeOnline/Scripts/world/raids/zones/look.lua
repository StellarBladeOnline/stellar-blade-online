-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The raid boss to colour, from the native raid line (native/src/world/raids/raid_worker.inc's raid_status): while
-- raid=up with a tier of 1-6 and ch=<hex> not 0 (the boss's ASBCharacter, raid_game.inc's look), one mark {tier, addr}
-- for zones/paint.lua; otherwise none. No raid line: nil (the native part answered nothing this pass).
return function(status)
    local line=('\n'..(status or '')):match('\n(raid=[^\r\n]*)')
    if not line then return nil end
    local state=line:match('^raid=(%a+)')
    local tier=math.tointeger(tonumber(line:match(' tier=(%d+)')))
    local addr=math.tointeger(tonumber(line:match(' ch=(%x+)') or '0',16))
    if state~='up' or not tier or tier<1 or tier>6 or not addr or addr==0 then return {} end
    return {{tier=tier,addr=addr}}
end
