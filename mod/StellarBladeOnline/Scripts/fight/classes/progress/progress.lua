-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/progress.lua: the XP and the nodes of every class on one coop save. Level n takes K x n x n XP
-- after level n-1, 1 to 30, one point a level. The escalation tier (nil while closed) caps the level and the XP of a
-- day. A class three or more levels under the best one gets more XP for the same play.
-- The file (o.read, o.write), a class line only with XP or a node, tree = the nodes taken in each branch:
--   v1 day=2026-12-14 got=1240 last=pay:wt-12
--   vitalist xp=20110 tree=3.2.0
-- got is the XP counted that day, before the catch-up bonus. last is the newest ledger line counted (xp.lua), - for
-- none and ? while the ledger was never read. No file: every class at level 1. A file that does not parse in full is
-- never written over: no nodes, no XP until it is repaired and read again (another save, a Lua reload). One that
-- cannot be read (another program holds it) is read again every AGAIN s.
local Classes=require('fight.classes.classes')
local Tree=require('fight.classes.progress.tree')
local Progress={TOP=30,K=30,CLOSED=3,CAPS={[0]=5,8,12,15,20,25,30},AGAIN=1}

-- The XP of level n in all.
function Progress.total(n) return Progress.K*(n*(n+1)*(2*n+1)//6-1) end
function Progress.level(xp)
    local n=1
    while n<Progress.TOP and xp>=Progress.total(n+1) do n=n+1 end
    return n
end
-- The highest level and the XP of a day at an escalation tier, nil while closed.
function Progress.cap(tier) return Progress.CAPS[tier or false] or Progress.CLOSED end
function Progress.daily(tier) return 2000+1000*(tier or 0) end

local function int(v) return math.tointeger(tonumber(v)) end
-- The file's text as {day, got, last, classes={[id]={xp, tree}}}, or nil when one line is wrong.
function Progress.parse(text)
    local first,rest=(text or ''):match('^([^\r\n]+)(.*)$')
    local day,got,last=(first or ''):match('^v1 day=(%d%d%d%d%-%d%d%-%d%d) got=(%d+) last=(%S+)$')
    got=int(got)
    if not got or not (last=='-' or last=='?' or last:match('^%a+:.')) then return nil end
    local s={day=day,got=got,last=last,classes={}}
    for line in rest:gmatch('[^\r\n]+') do
        local id,xp,a,b,c=line:match('^(%a+) xp=(%d+) tree=([0-4])%.([0-4])%.([0-4])$')
        xp=int(xp)
        if not xp or xp>Progress.total(Progress.TOP) or not Classes.BY[id] or s.classes[id] then return nil end
        s.classes[id]={xp=xp,tree={int(a),int(b),int(c)}}
    end
    return s
end
function Progress.text(s)
    local out={string.format('v1 day=%s got=%d last=%s\n',s.day,s.got,s.last)}
    for _,c in ipairs(Classes.LIST) do
        local p=s.classes[c.id]
        if p and (p.xp>0 or Tree.spent(p.tree)>0) then
            out[#out+1]=string.format('%s xp=%d tree=%s\n',c.id,p.xp,table.concat(p.tree,'.'))
        end
    end
    return table.concat(out)
end

-- o: save() the save's key (its own file), nil where classes are off; read(key) that file's text, or nil and true when
-- it is there and cannot be read; write(key, text) true once on disk; tier() as xp.lua's, its false counts as closed;
-- cooling() and fighting() as choice.lua's; day() the PC's date as 2026-12-14; clock() in seconds; say(id, ...) a
-- notice: level (class, level, free points) and day (the XP of the day is full); log(text).
function Progress.new(o)
    local self={}
    local key,s,state=nil,nil,nil -- The save's key, its file (Progress.parse's) and state() past nosave.
    local again=nil -- When the file that cannot be read is read again.
    local unwritten=false -- The failed write was logged.
    local told=nil -- The day whose full XP was said.
    local function load()
        local k=o.save()
        if k==key and not (again and o.clock()>=again) then return end
        if k~=key then key,s,state,again,told=k,nil,nil,nil,nil end
        if not k then return end
        local file='the class progress file of save '..k
        local text,unread=o.read(k)
        if text==nil and unread then
            if state~='held' then o.log(file..' cannot be read now: no nodes, no XP') end
            state,again='held',o.clock()+Progress.AGAIN
            return
        end
        again=nil
        s=text==nil and {day=o.day(),got=0,last='?',classes={}} or Progress.parse(text)
        state=s and 'open' or 'broken'
        if not s then o.log(file..' does not parse: no nodes, no XP, the file stays') return end
        for id,p in pairs(s.classes) do
            if Tree.spent(p.tree)>Progress.level(p.xp) then
                p.tree={0,0,0}
                o.log(id..' had more nodes than points: all its points are free again')
            end
        end
    end
    -- The state and class id's part of it as copies to change: they count once put() wrote them.
    local function edit(id)
        local new={day=s.day,got=s.got,last=s.last,classes={}}
        for k,p in pairs(s.classes) do new.classes[k]={xp=p.xp,tree={table.unpack(p.tree)}} end
        if id and not new.classes[id] then new.classes[id]={xp=0,tree={0,0,0}} end
        return new,new.classes[id]
    end
    local function put(new)
        if o.write(key,Progress.text(new)) then s,unwritten=new,false return true end
        if not unwritten then unwritten=true o.log('the class progress was not written') end
        return false
    end

    -- nosave, open, broken (the file does not parse) or held (it cannot be read now).
    function self.state()
        load()
        return key and state or 'nosave'
    end
    -- A class's {xp, level, points (free ones), tree}, or nil when the state is not open. Not to be changed.
    function self.of(id)
        load()
        if not s then return nil end
        local p=s.classes[id] or {xp=0,tree={0,0,0}}
        local level=Progress.level(p.xp)
        return {xp=p.xp,level=level,points=level-Tree.spent(p.tree),tree=p.tree}
    end
    -- The newest ledger line counted, nil when the state is not open. Then the save's key.
    function self.last()
        load()
        return s and s.last,key
    end
    -- Counts xp for class id (nil: none) and the ledger up to last, in one write. True, or false when nothing changed.
    -- What passes the level or the day's XP is lost. XP lost to the level does not count for the day.
    function self.add(id,xp,last)
        load()
        if not s then return false end
        local new,p=edit(id)
        local tier,today=o.tier() or nil,o.day()
        new.last=last
        if new.day~=today then new.day,new.got=today,0 end
        local level,now,full=nil,nil,false
        if p then
            local best=1
            for _,q in pairs(new.classes) do best=math.max(best,Progress.level(q.xp)) end
            level=Progress.level(p.xp)
            local rate=30+(level<best-2 and (tier or 0)*best or 0) -- Thirtieths: 30 is the plain speed.
            local day=Progress.daily(tier)
            local counted=math.max(0,math.min(xp,day-new.got))
            local gain=(counted*rate+15)//30
            local room=math.max(0,Progress.total(Progress.cap(tier))-p.xp)
            if gain>room then gain,counted=room,(room*30+rate-1)//rate end
            p.xp,new.got=p.xp+gain,new.got+counted
            now,full=Progress.level(p.xp),counted>0 and new.got>=day
        end
        if not put(new) then return false end
        if now and now>level then o.say('level',id,now,now-Tree.spent(p.tree)) end
        if full and told~=today then told=today o.say('day') end
        return true
    end
    -- Why node n of branch b of class id cannot be taken (tree.lua's why, unread in place of tier while the tier cannot
    -- be told, or the state), nil when it can.
    function self.why(id,b,n)
        local p=self.of(id)
        if not p then return self.state() end
        local tier=o.tier()
        local why,x=Tree.why(p.tree,b,n,p.points,tier)
        if why=='tier' and tier==false then return 'unread' end
        return why,x
    end
    -- Takes it: true, or false, why and its number (write: the file was not written).
    function self.take(id,b,n)
        local why,x=self.why(id,b,n)
        if why then return false,why,x end
        local new,p=edit(id)
        p.tree[b]=n
        if not put(new) then return false,'write' end
        o.log(id..': node '..n..' of branch '..b..' taken')
        return true
    end
    -- All points of the class back: true, or false and why (cooling with the seconds left, fight, write, the state).
    function self.reset(id)
        local p=self.of(id)
        if not p then return false,self.state() end
        if Tree.spent(p.tree)==0 then return true end
        local left=o.cooling()
        if left then return false,'cooling',math.ceil(left) end
        if o.fighting() then return false,'fight' end
        local new,q=edit(id)
        q.tree={0,0,0}
        if not put(new) then return false,'write' end
        o.log(id..': all points back')
        return true
    end
    return self
end
return Progress
