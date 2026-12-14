-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua: a class tool used: the checks, the row of its tier band, one Effect.apply on EVE, then
-- its cooldown. A refusal asks nothing of the game and starts no cooldown. Its reason is a why_ word of ui/text/'s
-- classes table, or a sentence shown as it is.
-- Control lasts shorter on high tiers: band 1 for tiers 0 to 2, 2 for 3 and 4, 3 for 5 and 6 (classes.lua's {a, b, c}).
local Classes=require('fight.classes.classes')
local Use={BANDS={'a','b','c'}}
-- o: state() (choice.lua's); cooldown (cooldown.lua's); rows() whether the tools' rows are in; barred() the why_ word
-- while the tools are off where EVE is (mode, rifle, bike), or nil; target() EVE's GUID and her controller, or nil
-- while she cannot use one; enemy(metres) whether an enemy is that near; locked(metres) whether the enemy she is locked
-- on to is; tier() the highest tier about EVE, 0 to 6;
-- linked() whether a friend is linked; apply(pc, guid, row); log(text).
function Use.new(o)
    local self={}
    local fixed=nil -- sbo class band's, or nil.
    local save=nil -- The last save seen: another one starts with its tools ready.
    local function now()
        local id,why,key=o.state()
        if key and key~=save then
            if save then o.cooldown.reset() end
            save=key
        end
        return id,why
    end
    -- The tier band, 1 to 3, and whether sbo class band fixed it: never while a friend is linked.
    function self.band()
        if fixed and not o.linked() then return fixed,true end
        local tier=o.tier()
        return tier>=5 and 3 or tier>=3 and 2 or 1,false
    end
    -- The test words. band: 1 to 3, or nil for the tiers'. true, or false with a friend linked.
    function self.fix(band)
        if o.linked() then return false end
        fixed=band
        return true
    end
    function self.ready()
        if o.linked() then return false end
        o.cooldown.reset()
        return true
    end
    function self.left(id) -- cooldown.lua's, of this save.
        now()
        return o.cooldown.left(id)
    end
    -- The seconds until every tool of the class is ready, or nil: choice.lua refuses another class meanwhile.
    function self.cooling()
        now()
        local left=o.cooldown.longest()
        return left>0 and left or nil
    end
    -- Why no tool of the class may be used here, or nil and the class.
    function self.off()
        local id,off=now()
        if not id then return off or 'class' end
        if not o.rows() then return 'rows' end
        local why=o.barred()
        return why,not why and id or nil
    end
    -- Tool i of the class: true, or false, why and the seconds left for why wait.
    function self.use(i)
        local off,id=self.off()
        if off then return false,off end
        local tool=Classes.BY[id].tools[i]
        if not tool then return false,'class' end
        local left=o.cooldown.left(tool.id)
        if left>0 then return false,'wait',math.ceil(left) end
        local read,guid,pc=pcall(o.target)
        if not (read and guid) then return false,'eve' end
        -- An enemy that cannot be read stops no tool.
        local fine,near=pcall(function() return tool.near==nil or o.enemy(tool.near) end)
        if fine and not near then return false,'enemy' end
        local band=self.band()
        -- The enemy she is locked on to first. A lock that cannot be read or is too far takes the nearest one.
        local seen,locked=pcall(function() return tool.lock~=nil and o.locked(tool.near)==true end)
        local row,active=seen and locked and tool.lock or tool.row,tool.active
        if type(row)=='table' then row,active=row[band],active[band] end
        local ok,e=pcall(o.apply,pc,guid,row)
        if not ok then
            o.log(tool.id..': row '..row..' not asked: '..tostring(e))
            return false,'eve'
        end
        o.cooldown.start(tool.id,tool.cooldown,active)
        o.log(tool.id..': row '..row..' asked, band '..Use.BANDS[band])
        return true
    end
    return self
end
return Use
