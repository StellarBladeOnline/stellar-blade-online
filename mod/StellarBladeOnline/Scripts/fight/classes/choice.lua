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
-- file (write: true, or false and why); cooling() the seconds until every tool of the class is ready, or nil;
-- fighting() whether an enemy near EVE fights; rev() (optional) a number that grows when the file changed elsewhere
-- (the Online save's record, online/record.lua): read again.
function Choice.new(o)
    local self={}
    local key,id,rev=nil,nil,nil -- The save's key, its class and the rev it was read at.
    local function load()
        local k,why=o.save()
        local r=o.rev and o.rev()
        if k~=key or r~=rev then key,id,rev=k,k and Choice.parse(o.read(k)) or nil,r end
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
        local wrote,no=o.write(k,Choice.text(want))
        if not wrote then return false,no or 'write' end
        id=want
        return true
    end
    return self
end
return Choice
