-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua: a class tool used: the checks, the row of its tier band, one Effect.apply on EVE, then
-- its cooldown. A refusal asks nothing of the game and starts no cooldown. Its reason is a why_ word of ui/text/'s
-- classes table, or a sentence shown as it is.
-- The nodes the player took change the tool (progress/tree.lua). Then more rows may follow the first: at once, or some
-- seconds later from a list that tick() takes down. They start no cooldown and nothing more. With no node a use is
-- one row.
-- A Burst button starts a tool too (burst). The game has taken the Burst and holds the button's own cooldown by then.
-- Both ways share one clock.
-- Control lasts shorter on high tiers: band 1 for tiers 0 to 2, 2 for 3 and 4, 3 for 5 and 6 (classes.lua's {a, b, c}).
local Classes=require('fight.classes.classes')
local Tree=require('fight.classes.progress.tree')
local Use={BANDS={'a','b','c'}}
-- o: state() (choice.lua's); taken(class) the nodes taken in its three branches, nil for none (progress.lua's);
-- cooldown (cooldown.lua's); rows() whether the tools' rows are in; barred() the why_ word
-- while the tools are off where EVE is (mode, rifle, bike), or nil; target() EVE's GUID and her controller, or nil
-- while she cannot use one; enemy(metres) whether an enemy is that near; locked(metres) whether the enemy she is locked
-- on to is; tier() the highest tier about EVE, 0 to 6;
-- linked() whether a friend is linked; apply(pc, guid, row); log(text).
function Use.new(o)
    local self={}
    local fixed=nil -- sbo class band's, or nil.
    local save=nil -- The last save seen: another one starts with its tools ready.
    local later={} -- The casts that come later: {left=seconds, cast=one of Tree.tool's also}.
    local button={} -- By tool id: a Burst button started it last, not the wheel and not another tool's node.
    local function reset()
        o.cooldown.reset()
        later={}
    end
    local function now()
        local id,why,key=o.state()
        if key and key~=save then
            if save then reset() end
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
        reset()
        return true
    end
    local function wait(t) return o.cooldown.left(t.id,(t.charges-1)*t.cooldown) end
    -- A tool's seconds until it can be used and those its effect still runs, then the charges it holds now.
    function self.left(id)
        local class=now()
        for i,t in ipairs(class and Classes.BY[class].tools or {}) do
            if t.id==id then
                t=Tree.tool(class,o.taken(class),i)
                local left,runs=wait(t)
                return left,runs,math.max(0,t.charges-math.ceil(o.cooldown.owed(id)/t.cooldown))
            end
        end
        return o.cooldown.left(id)
    end
    -- The seconds until every tool of the class owes nothing and has ended, or nil: choice.lua refuses another class
    -- meanwhile.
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
    -- One row put on EVE: t's (a tool's or an also's) for the band. True and its time, or false.
    local function ask(name,pc,guid,t,band)
        -- The enemy she is locked on to first. A lock that cannot be read or is too far takes the nearest one.
        local seen,locked=pcall(function() return t.lock~=nil and o.locked(t.near)==true end)
        local row,active=seen and locked and t.lock or t.row,t.active
        if type(row)=='table' then row,active=row[band],active[band] end
        local ok,e=pcall(o.apply,pc,guid,row)
        o.log(name..': row '..row..(ok and ' asked, band '..Use.BANDS[band] or ' not asked: '..tostring(e)))
        return ok,active
    end
    -- One of a tool's also. False while it is the row of a tool that is busy (cooldown.lua): nothing is asked then.
    local function cast(pc,guid,a,band)
        if a.tool and o.cooldown.busy(a.tool) then return false end
        local ok,active=ask(a.tool or 'also',pc,guid,a,band)
        if ok and a.tool then
            o.cooldown.run(a.tool,active)
            if not a.after then button[a.tool]=nil end -- after: the tool's own second cast.
        end
        return true
    end
    -- Each 250 ms pass: the cooldowns, then the later casts. One whose tool is busy waits for its end. All are
    -- dropped where no tool may be used and while EVE cannot use one.
    function self.tick()
        local by=o.cooldown.tick(later[1]~=nil)
        if not later[1] then return end
        local read,guid,pc=pcall(function() if not self.off() then return o.target() end end)
        if not (read and guid) then later={} return end
        local rest={}
        for _,l in ipairs(later) do
            l.left=l.left-by
            if l.left>0 or not cast(pc,guid,l.cast,self.band()) then rest[#rest+1]=l end
        end
        later=rest
    end
    -- EVE's GUID and her controller, or nil while she cannot use a tool.
    local function eve()
        local read,guid,pc=pcall(o.target)
        if read and guid then return guid,pc end
    end
    -- The tool's row, its clock, then what its nodes ask with it. False when the game did not take the row.
    local function start(tool,pc,guid,cooldown)
        local band,ok,active=self.band(),true,0
        if tool.row then ok,active=ask(tool.id,pc,guid,tool,band) end
        if not ok then return false end
        o.cooldown.start(tool.id,cooldown,active)
        for _,a in ipairs(tool.also) do
            if a.after then later[#later+1]={left=a.after,cast=a}
            -- A started tool with no lasting effect (1 s at most) waits for its turn. One that still runs is left out.
            elseif not cast(pc,guid,a,band) and a.active<=1 then later[#later+1]={left=0,cast=a} end
        end
        return true
    end
    -- Tool i of the class: true, or false, why and the seconds left for why wait.
    function self.use(i)
        local off,id=self.off()
        if off then return false,off end
        local tool=Tree.tool(id,o.taken(id),i)
        if not tool then return false,'class' end
        local left=wait(tool)
        if left>0 then return false,'wait',math.ceil(left) end
        local guid,pc=eve()
        if not guid then return false,'eve' end
        -- An enemy that cannot be read stops no tool.
        local fine,near=pcall(function() return tool.near==nil or o.enemy(tool.near) end)
        if fine and not near then return false,'enemy' end
        if not start(tool,pc,guid,tool.cooldown) then return false,'eve' end
        button[tool.id]=nil
        for other,s in pairs(tool.off) do o.cooldown.off(other,s) end
        return true
    end
    -- A skill of burst/skills.lua as the player has it: its class's nodes count, whichever class is chosen. The game
    -- does all of Vital Strike, so it has no row here.
    local function skill(id)
        if id=='vital_strike' then return {id=id,active=0,also={}} end
        for _,c in ipairs(Classes.LIST) do
            for i,t in ipairs(c.tools) do
                if t.id==id then return Tree.tool(c.id,o.taken(c.id),i) end
            end
        end
    end
    -- A Burst button started the skill: true, or false and why. The Burst is taken, so neither the clock nor a missing
    -- enemy stops it. seconds: the CoolTime the game holds. The nodes' cooldowns, charges and seconds off another tool
    -- are the wheel's.
    function self.burst(id,seconds)
        local off=self.off()
        if off then return false,off end
        local guid,pc=eve()
        if not guid then return false,'eve' end
        local held=self.held(id)
        -- The clock holds the longer of seconds and what is still owed, not their sum.
        if not start(skill(id),pc,guid,math.max(0,seconds-o.cooldown.owed(id))) then return false,'eve' end
        button[id]=not held
        return true
    end
    -- Whether the skill may not start from its button yet: the wheel, or another tool's node, started it.
    function self.held(id)
        now()
        return (o.cooldown.owed(id)>0 or o.cooldown.busy(id)) and not button[id]
    end
    -- The seconds a skill's effect runs now, 0 for an instant one.
    function self.active(id)
        local active=skill(id).active
        return type(active)=='table' and active[self.band()] or active
    end
    return self
end
return Use
