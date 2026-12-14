-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/choice.lua: the class the player chose on one save. The file (o.read, o.write) is one line:
-- v1 class=<id|none>. No file, another version or an unknown class means no class.
-- A refusal is a word of the page's why_ words (ui/text/'s classes), or a sentence shown as it is.
local Classes=require('fight.classes.classes')
local Choice={}
function Choice.parse(text)
    local id=(text or ''):match('^v1 class=(%a+)%s*$')
    return Classes.BY[id] and id or nil
end
function Choice.text(id) return 'v1 class='..(id or 'none')..'\n' end

-- o: save() the save's key (its own file), or nil and why while classes are off; read(key) and write(key, text) that
-- file; cooling() the seconds until every tool of the class is ready, or nil; fighting() whether an enemy near EVE
-- fights.
function Choice.new(o)
    local self={}
    local key,id=nil,nil -- The save's key and its class.
    local function load()
        local k,why=o.save()
        if k~=key then key,id=k,k and Choice.parse(o.read(k)) or nil end
        return k,why
    end
    -- The class's id, or nil: with why while classes are off here, without it when none is chosen. Then the save's key.
    function self.state()
        local k,why=load()
        if not k then return nil,why end
        return id,nil,k
    end
    -- want: a class's id, nil for none. true, or false, why and the seconds left for why cooling.
    function self.pick(want)
        local k,why=load()
        if not k then return false,why end
        if want==id then return true end
        local left=o.cooling()
        if left then return false,'cooling',math.ceil(left) end
        if o.fighting() then return false,'fight' end
        if not o.write(k,Choice.text(want)) then return false,'write' end
        id=want
        return true
    end
    return self
end
return Choice
