-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The raid bosses to colour, from the native raid line (native/src/world/raids/raid_worker.inc's raid_status): while
-- raid=up with a tier of 1-6, one mark {tier, addr} for zones/paint.lua per address of ch=<hex>,<hex> that is not 0
-- (each boss's ASBCharacter, raid_game.inc's look; a pair has two); otherwise none. No raid line: nil (the native part
-- answered nothing this pass).
return function(status)
    local line=('\n'..(status or '')):match('\n(raid=[^\r\n]*)')
    if not line then return nil end
    local state=line:match('^raid=(%a+)')
    local tier=math.tointeger(tonumber(line:match(' tier=(%d+)')))
    local marks={}
    if state~='up' or not tier or tier<1 or tier>6 then return marks end
    for h in (line:match(' ch=([%x,]+)') or ''):gmatch('%x+') do
        local addr=math.tointeger(tonumber(h,16))
        if addr and addr~=0 then marks[#marks+1]={tier=tier,addr=addr} end
    end
    return marks
end
