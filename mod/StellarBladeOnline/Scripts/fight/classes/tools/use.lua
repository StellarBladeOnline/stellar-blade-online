-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua: a class skill used: the checks, the row of its tier band, one Effect.apply on EVE, then
-- its cooldown. A refusal asks nothing of the game and starts no cooldown. Its reason is a why_ word of ui/text/'s
-- classes table, or a sentence shown as it is.
-- The steps bought change the skill (progress/steps.lua). Then more rows may follow the first at once. They start no
-- cooldown and nothing more. A skill may have a row that comes with every third start alone.
-- Two ways start a skill: the wheel (use) with its long cooldown, and a Burst button (burst) with the cooldown and the
-- charges of the steps. The game has taken the Burst by then. Both share one clock a skill, which holds the button
-- whoever started it: a new stance of EVE, as a guard starts one, can make the game forget the button's cooldown.
-- Control lasts shorter on high tiers: band 1 for tiers 0 to 2, 2 for 3 and 4, 3 for 5 and 6 (classes.lua's {a, b, c}).
local Classes=require('fight.classes.classes')
local Steps=require('fight.classes.progress.steps')
local Harm=require('fight.classes.tools.harm')
local Use={BANDS={'a','b','c'}}
-- o: state() (choice.lua's); bought(id) the steps of a skill, nil while it is closed; cooldown (cooldown.lua's); rows()
-- whether the skills' rows are in; barred() the why_ word while the skills are off where EVE is (mode, rifle, bike), or
-- nil; target() EVE's GUID and her controller, or nil while she cannot use one; enemy(metres) whether an enemy is that
-- near; locked(metres) whether the enemy she is locked on to is; tier() the highest tier about EVE, 0 to 6;
-- linked() whether the test words count for nothing (a friend linked, Online); apply(pc, guid, row); log(text); drone()
-- whether a tool with a shot (Long Shot) fires it from EVE's drone: its shot rows in place of row and lock; soon(id)
-- whether a passive may make that skill ready sooner. Left out, both: false. back(n) gives EVE n Burst
-- (passives/engine.lua's burst), asked for a skill that gives back some of its cost. harms() what holds EVE back now
-- (its harms) and gauge() her Burst, for Purge.
function Use.new(o)
    local self={}
    local fixed=nil -- sbo class band's, or nil.
    local save=nil -- The last save seen: another one starts with its tools ready.
    local thirds={} -- By skill with a row for every third start: the starts so far, 1 to 3.
    local function now()
        local id,why,key=o.state()
        if key and key~=save then
            if save then o.cooldown.reset() thirds={} end
            save=key
        end
        return id,why
    end
    -- The tier band, 1 to 3, and whether sbo class band fixed it: never while a friend is linked nor in
    -- Online.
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
        thirds={}
        return true
    end
    -- Each 250 ms pass.
    self.tick=o.cooldown.tick
    -- A tool's seconds until the wheel can use it and those its effect still runs.
    function self.left(id)
        now()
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
    -- One row put on EVE, the band's of three. False when the game did not take it.
    local function ask(id,pc,guid,row,band)
        if type(row)=='table' then row=row[band] end
        local ok,e=pcall(o.apply,pc,guid,row)
        o.log(id..': row '..row..(ok and ' asked, band '..Use.BANDS[band] or ' not asked: '..tostring(e)))
        return ok
    end
    -- EVE's GUID and her controller, or nil while she cannot use a tool.
    local function eve()
        local read,guid,pc=pcall(o.target)
        if read and guid then return guid,pc end
    end
    -- The skill's row, its clock, then what its steps add. t: steps.lua's tool. False when the game did not take the
    -- row.
    local function start(t,pc,guid,seconds)
        local band,active=self.band(),t.active
        -- The enemy she is locked on to first. A lock that cannot be read or is too far takes the nearest one. The game
        -- starts all of Vital Strike, Purge, Challenge, Guard Slam, Blink Strike and Afterimage, so they have no row
        -- here. It starts Drop Strike too, whose row is only its glow.
        local seen,locked=pcall(function() return t.lock~=nil and o.locked(t.near)==true end)
        local row,lock=t.row,t.lock
        if t.shot and o.drone and o.drone()==true then row,lock=t.shot[1],t.shot[2] end
        if row and not ask(t.id,pc,guid,seen and locked and lock or row,band) then return false end
        o.cooldown.start(t.id,seconds,type(active)=='table' and active[band] or active,t.renew)
        for _,a in ipairs(t.also) do ask(t.id,pc,guid,a.row,band) end
        if t.third then
            thirds[t.id]=(thirds[t.id] or 0)%3+1
            if thirds[t.id]==3 then ask(t.id,pc,guid,t.third,band) end
        end
        if o.started then o.started(t.id) end
        return true
    end
    -- Tool i of the class: true, or false, why and the seconds left for why wait.
    function self.use(i)
        local off,id=self.off()
        if off then return false,off end
        local tool=Classes.BY[id].tools[i]
        if not tool then return false,'class' end
        local bought=o.bought(tool.id)
        if not bought then return false,'closed' end
        tool=Steps.tool(tool.id,bought)
        local left=o.cooldown.left(tool.id)
        if left>0 then return false,'wait',math.ceil(left) end
        local guid,pc=eve()
        if not guid then return false,'eve' end
        -- An enemy that cannot be read stops no tool.
        local fine,near=pcall(function() return tool.near==nil or o.enemy(tool.near) end)
        if fine and not near then return false,'enemy' end
        if not start(tool,pc,guid,tool.cooldown) then return false,'eve' end
        return true
    end
    -- A Burst button started the skill, of whichever class: true, or false and why. The Burst is taken, so neither the
    -- clock nor a missing enemy stops it. The clock never owes more than every charge. free: the button asked no Burst
    -- for it (button's free), so its price is taken now.
    function self.burst(id,free)
        local off=self.off()
        if off then return false,off end
        local guid,pc=eve()
        if not guid then return false,'eve' end
        local bought,owed=o.bought(id),o.cooldown.owed(id)
        local v=Steps.values(id,bought)
        local add=math.max(0,math.min(owed+v.cooldown,v.charges*v.cooldown)-owed)
        if not start(Steps.tool(id,bought),pc,guid,add) then return false,'eve' end
        if free then ask(id,pc,guid,Harm.PRICE,self.band()) end
        -- Never more than half of what it costs.
        if (v.burst or 0)>0 then o.back(math.min(v.burst,v.cost/2)) end
        return true
    end
    -- The skill on a Burst button: cost, cooldown and charges with its steps, left the charges it has now, held whether
    -- it may not start yet: every charge is used or its effect has to end first, whoever started it. soon: o.soon's.
    -- cast: the first step its steps give it, nil for that of burst/skills.lua. Purge ends a stun and a block of her
    -- skills, so it has to start in them. through: the game's block test has to let it pass. free: the game refuses any
    -- Burst skill with a price now, while she has the Burst for it.
    function self.button(id)
        now()
        local v,owed=Steps.values(id,o.bought(id)),o.cooldown.owed(id)
        local harms=id=='purge' and o.harms() or {}
        return {cost=v.cost,cooldown=v.cooldown,charges=v.charges,
            left=math.max(0,v.charges-math.ceil(owed/v.cooldown)),
            held=owed>(v.charges-1)*v.cooldown or o.cooldown.busy(id),soon=o.soon~=nil and o.soon(id)==true,
            cast=v.cast,through=Harm.down(harms),free=Harm.blocked(harms) and o.gauge()>=v.cost}
    end
    return self
end
return Use
