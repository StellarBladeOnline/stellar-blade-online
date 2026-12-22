-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character <name> puts that character of characters/roster.lua on EVE; sbo character off gives EVE back;
-- sbo character <name> mix keeps EVE's suit materials on her body; sbo character list names the roster; sbo
-- character alone, or status, prints the status line; sbo character probe logs the real size check; sbo character
-- probe fit logs SB's menu stage dress (characters/stage.lua's probe); sbo character probe live logs the live
-- EquipmentTable row check of the characters batch (o.live(), the DLL's line). The list names the DLC a character
-- needs when SB keeps it from her (o.locked(id), characters/front.lua's). o.wear is
-- M.characters (nil without the Steam link). characters/wiring.lua builds it with new(o) at each Lua load and
-- main/loader.lua merges it into the command table.
local Roster=require('characters.roster')
local Commands={}
local USE='Use: sbo character [<name> [mix]|off|list]'
function Commands.new(o)
    local self={}
    function self.character(sub,extra)
        local mix=extra=='mix' and Roster.get(sub)~=nil
        if extra~=nil and not mix or sub~=nil and sub~='off' and sub~='list' and sub~='status'
            and sub~='probe' and not Roster.get(sub) then
            return false,USE
        end
        if sub=='list' then
            local names={}
            for i,id in ipairs(Roster.list) do
                local dlc=o.locked and o.locked(id)
                names[i]=id..' ('..Roster.get(id).name..(dlc and ', needs the '..dlc..' DLC' or '')..')'
            end
            return true,'sbo character: '..table.concat(names,', ')
        end
        if not o.wear then return false,'sbo character needs the Steam link and the native part' end
        if sub=='off' then return o.wear.off() end
        if sub==nil or sub=='status' then return o.wear.status() end
        if sub=='probe' then return o.wear.probe() end
        return o.wear.put(sub,mix)
    end
    -- sbo character stage <name>|eve|on|off: a roster row on SB's menu stage, or EVE back there (o.stage,
    -- characters/stage.lua). on enters the stage from the native part; off gives EVE back there, then leaves it. The
    -- rows need no Steam link.
    local character=self.character
    function self.character(sub,extra)
        if sub=='probe' and extra=='fit' then return o.stage.probe() end
        if sub=='probe' and extra=='live' then
            if not o.live then return false,'sbo character probe live needs the Steam link and the native part' end
            return o.live()
        end
        if sub~='stage' then return character(sub,extra) end
        if extra==nil then return false,'Use: sbo character stage <name>|eve|on|off' end
        if extra=='on' then return o.stage.enter() end
        if extra=='off' then return o.stage.close() end
        return o.stage.show(extra)
    end
    -- sbo character pick: the character creator (o.creator(): M.character_creator, nil without the Steam link) on
    -- its Character tab, on the pick in sbo-creator.txt.
    local before_pick=self.character
    function self.character(sub,extra)
        if sub~='pick' then return before_pick(sub,extra) end
        if extra~=nil then return false,'Use: sbo character pick' end
        local creator=o.creator and o.creator()
        local ok,why
        if creator then ok,why=creator.open(2) end
        if ok==nil then return false,'sbo character pick needs the Steam link and the SBO UI' end
        return ok,why
    end
    return self
end
return Commands
