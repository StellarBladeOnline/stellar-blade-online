-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/store.lua: the XP and the steps bought of every class on one coop save. XP is spent on the
-- steps of the nodes (steps.lua) and on opening a skill. The first two skills of a class are open from the start.
-- The file (o.read, o.write), one line for each class with XP or a skill:
--   v2 day=2026-12-14 got=1240 used=34 missions=2.5 last=pay:wt-12
--   vitalist earned=20110 xp=1200 resets=1 heal_pulse=10.10.4.0.0.0:on vital_strike=3.0.0.0.0.0 second_wind=0.0.0:off
-- got is the XP counted that day before the catch-up bonus, used the part of it from skills. missions is the highest
-- <tier>.<missions done> that was paid. last is the newest ledger line counted (xp.lua), - for none and ? while the
-- ledger was never read. earned is all the XP a class ever got, xp what it can spend. A named skill is open. :on or
-- :off after its steps: its variant (skill_variants.lua) is bought, on or off. A build older than the variants reads
-- such a file as damaged and never writes over it. resets is the count of the class's respecs (respec.lua), written
-- only past 0: a file with no respec reads as before. kept lists the closed skills whose variant was bought before a
-- respec (respec.lua), written only when there is one: a reopened skill has its variant again, off.
-- A file of the first format (v1) goes to o.keep as it is. Once that is on disk a new file starts from zero. One that
-- does not parse in full is never written over: no XP and no steps until it is repaired and read again (another save,
-- a Lua reload). One that cannot be read (another program holds it) is read again every AGAIN s.
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Nodes=require('fight.classes.progress.skill_nodes')
local Steps=require('fight.classes.progress.steps')
local Xp=require('fight.classes.progress.xp')
local Respec=require('fight.classes.progress.respec')
local Store={
    KEY='class-variant-', -- Before the skill's id: the key of a variant's grade points.
    LIMIT=25000,       -- The XP a class can hold until tier 6. What is over it is lost.
    USED=200,          -- The XP of a day from using skills, all classes together.
    BONUS=3,           -- The catch-up bonus: times the XP for a class with less than half of the best one's,
    BONUS_END=223000,  -- until it earned that much.
    AGAIN=1,
}
local NONE={earned=0,xp=0,skills={},resets=0} -- A class with no line. Not to be changed.
local CLASS,FREE={},{} -- By skill: its class. The steps of one that is open from the start while none is bought.
local function zeros(id)
    local out={}
    for i in ipairs(Nodes[id].nodes) do out[i]=0 end
    return out
end
for _,c in ipairs(Classes.LIST) do
    for i,id in ipairs(Skills.list(c.id)) do
        CLASS[id]=c.id
        if i<=2 then FREE[id]=zeros(id) end
    end
end

-- The XP of a day at a difficulty tier, nil without one. All classes together.
function Store.daily(tier) return 2000+1000*(tier or 0) end

local function int(v) return math.tointeger(tonumber(v)) end
local VARIANT={[':on']=true,[':off']=false} -- The variant's word after a skill's steps, its state. None: not bought.
local function variant(bought) return bought.variant==nil and '' or bought.variant and ':on' or ':off' end
-- The skills of a class line, ' heal_pulse=1.0.0.0.0.0:on ...', by id. nil when one is wrong.
local function skills_of(class,text)
    local out,read={},''
    for id,list,word in text:gmatch(' ([%l_]+)=([%d.]+)(%S*)') do
        if CLASS[id]~=class or out[id] then return nil end
        local bought={}
        for n in list:gmatch('%d+') do
            n=int(n)
            if not n or n>Steps.STEPS then return nil end
            bought[#bought+1]=n
        end
        if #bought~=#Nodes[id].nodes then return nil end
        bought.variant=VARIANT[word]
        out[id],read=bought,read..' '..id..'='..table.concat(bought,'.')..variant(bought)
    end
    return read==text and out or nil
end
-- The file's text as {day, got, used, missions={tier, count}, last, classes={[id]={earned, xp, skills={[id]=bought},
-- resets}}},
-- or nil when one line is wrong.
function Store.parse(text)
    local first,rest=(text or ''):match('^([^\r\n]+)(.*)$')
    local day,got,used,tier,count,last=(first or ''):match(
        '^v2 day=(%d%d%d%d%-%d%d%-%d%d) got=(%d+) used=(%d+) missions=([1-6])%.(%d%d?) last=(%S+)$')
    got,used,count=int(got),int(used),int(count)
    -- A count up to 14 is of a file from when a tier had 14 story missions (Xp.missions takes it as all).
    if not (got and used) or count>14 or not (last=='-' or last=='?' or last:match('^%a+:.')) then
        return nil
    end
    local s={day=day,got=got,used=used,missions={int(tier),count},last=last,classes={}}
    for line in rest:gmatch('[^\r\n]+') do
        local id,earned,xp,skills=line:match('^(%a+) earned=(%d+) xp=(%d+)(.*)$')
        earned,xp=int(earned),int(xp)
        if not (earned and xp) or not Classes.BY[id] or s.classes[id] then return nil end
        local resets,after=(skills or ''):match('^ resets=(%d+)(.*)$')
        resets=int(resets)
        if resets then skills=after end
        local list,rest2=(skills or ''):match('^ kept=([%l_,]+)(.*)$')
        local kept={}
        if list then
            for k in list:gmatch('[^,]+') do
                if CLASS[k]~=id or kept[k] then return nil end
                kept[k]=true
            end
            skills=rest2
        end
        skills=skills_of(id,skills)
        if not skills then return nil end
        s.classes[id]={earned=earned,xp=xp,skills=skills,resets=resets or 0,kept=kept}
    end
    return s
end
function Store.text(s)
    local out={('v2 day=%s got=%d used=%d missions=%d.%d last=%s\n'):format(s.day,s.got,s.used,s.missions[1],
        s.missions[2],s.last)}
    for _,c in ipairs(Classes.LIST) do
        local p=s.classes[c.id]
        local resets=p and p.resets or 0
        if p and (p.earned>0 or p.xp>0 or next(p.skills) or resets>0) then
            local line={('%s earned=%d xp=%d'):format(c.id,p.earned,p.xp)}
            if resets>0 then line[1]=line[1]..(' resets=%d'):format(resets) end
            local kept={}
            for _,id in ipairs(Skills.list(c.id)) do if p.kept and p.kept[id] then kept[#kept+1]=id end end
            if kept[1] then line[1]=line[1]..' kept='..table.concat(kept,',') end
            for _,id in ipairs(Skills.list(c.id)) do
                local bought=p.skills[id]
                if bought then line[#line+1]=id..'='..table.concat(bought,'.')..variant(bought) end
            end
            out[#out+1]=table.concat(line,' ')..'\n'
        end
    end
    return table.concat(out)
end

-- o: save() the save's key (its own file), nil where classes are off; read(key) that file's text, or nil and true when
-- it is there and cannot be read; write(key, text) true once on disk; keep(key, text) the same for the file of the
-- first format; tier() the difficulty tier, nil without one, false while it cannot be told; day() the PC's date as
-- 2026-12-14; clock() in seconds; say(id) a notice: day (the XP of the day is full); log(text); grades() world.raids'
-- raid_grades, {have, spend}; busy(id) why a skill's variant may not change now (fight, or wait and the seconds), or
-- nil; online_free() (optional) true on the Online save, where a respec under Respec.FREE_UNDER XP spent is free;
-- rev() (optional) a number that grows when the file changed elsewhere (the Online save's record, online/record.lua):
-- read again. write may answer false and why (asked: the record asked the server, which answers by a notice).
function Store.new(o)
    local self={}
    local key,s,state=nil,nil,nil -- The save's key, its file (Store.parse's) and state() past nosave.
    local rev=nil -- o.rev()'s answer the file was read at.
    local again=nil -- When the file that cannot be read is read again.
    local unwritten=false -- The failed write was logged.
    local told=nil -- The day whose full XP was said.
    local function put(new)
        local wrote,no=o.write(key,Store.text(new))
        if wrote then s,unwritten=new,false return true end
        if no then return false,no end
        if not unwritten then unwritten=true o.log('the class progress was not written') end
        return false
    end
    local function load()
        local k=o.save()
        local r=o.rev and o.rev()
        if k==key and r==rev and not (again and o.clock()>=again) then return end
        if k~=key or r~=rev then key,s,state,again,told,rev=k,nil,nil,nil,nil,r end
        if not k then return end
        local file='the class progress file of save '..k
        local text,unread=o.read(k)
        local old=text~=nil and text:find('^v1%s')~=nil
        if text==nil and unread or old and not o.keep(k,text) then
            if state~='held' then
                local what=old and 'has the first format and no copy of it could be written' or 'cannot be read now'
                o.log(file..' '..what..': no steps, no XP')
            end
            state,again='held',o.clock()+Store.AGAIN
            return
        end
        again=nil
        if text and not old then s=Store.parse(text)
        else s={day=o.day(),got=0,used=0,missions={1,0},last='?',classes={}} end
        state=s and 'open' or 'broken'
        if not s then o.log(file..' does not parse: no steps, no XP, the file stays') end
        if old then
            o.log(file..' had the first format: it is kept beside, XP and steps start from zero')
            put(s)
        end
    end
    -- The state, class's part of it as a copy to change: they count once put() wrote them.
    local function edit(class)
        local new={day=s.day,got=s.got,used=s.used,missions=s.missions,last=s.last,classes={}}
        for id,p in pairs(s.classes) do new.classes[id]=p end
        if not class then return new end
        local p=s.classes[class] or NONE
        local q={earned=p.earned,xp=p.xp,skills={},resets=p.resets,kept={}}
        for id in pairs(p.kept or {}) do q.kept[id]=true end
        for id,bought in pairs(p.skills) do
            q.skills[id]={table.unpack(bought)}
            q.skills[id].variant=bought.variant
        end
        new.classes[class]=q
        return new,q
    end
    -- The XP of opening a closed skill, by how many of its kind p (a class's part) opened.
    local function opening(p,id)
        local passive,opened=Nodes[id].passive==true,0
        for other in pairs(p.skills) do
            if not FREE[other] and (Nodes[other].passive==true)==passive then opened=opened+1 end
        end
        return Steps.open_price(passive,opened)
    end
    -- Why p cannot buy the next step of that node, or open the skill (node nil). nil when it can.
    local function why(p,id,node,tier)
        local bought=p.skills[id] or FREE[id]
        if node then
            if not bought then return 'closed' end
            return Steps.why(id,bought,node,tier,p.xp)
        end
        if bought then return 'open' end
        local price=opening(p,id)
        if p.xp<price then return 'xp',price-p.xp end
    end

    -- nosave, open, broken (the file does not parse) or held (it cannot be read now).
    function self.state()
        load()
        return key and state or 'nosave'
    end
    -- The newest ledger line counted, nil when the state is not open. Then the save's key.
    function self.last()
        load()
        return s and s.last,key
    end
    -- A class's {earned, xp, skills={[id]=bought}} with its open skills, nil when the state is not open. Not to be
    -- changed.
    function self.of(class)
        load()
        if not s then return nil end
        local p=s.classes[class] or NONE
        local skills={}
        for _,id in ipairs(Skills.list(class)) do skills[id]=p.skills[id] or FREE[id] end
        return {earned=p.earned,xp=p.xp,skills=skills}
    end
    -- The steps of a skill, nil while it is closed. The first two skills of a class work without the file. Not to be
    -- changed.
    function self.bought(id)
        load()
        local p=s and s.classes[CLASS[id]]
        return p and p.skills[id] or FREE[id]
    end
    -- The XP of opening a skill now, nil when it is open or the state is not open.
    function self.open_price(id)
        load()
        if not s or self.bought(id) then return nil end
        return opening(s.classes[CLASS[id]] or NONE,id)
    end
    -- Buys the next step of a node of the class's skill, or opens the skill with no node. True, or false, why and its
    -- number: steps.lua's why, closed, open, class (the skill is not of that class), write, or the state.
    function self.buy(class,id,node)
        load()
        if not s then return false,self.state() end
        if not class or CLASS[id]~=class then return false,'class' end
        local no,x=why(s.classes[class] or NONE,id,node,o.tier())
        if no then return false,no,x end
        local new,p=edit(class)
        local price,what=nil,' opened'
        if node then
            local bought=p.skills[id] or zeros(id)
            local step=bought[node]+1
            price,what=Steps.price(id,node,step),(': step %d of node %d'):format(step,node)
            bought[node],p.skills[id]=step,bought
        else
            price=opening(p,id)
            p.skills[id]=zeros(id)
            if p.kept[id] then p.skills[id].variant,p.kept[id]=false,nil end -- bought before a respec
        end
        p.xp=p.xp-price
        local wrote,no=put(new)
        if not wrote then return false,no or 'write' end
        o.log(id..what..' for '..price..' XP')
        return true
    end
    -- The variant of the class's skill: want buy (its grade points are spent, then it is on), on or off. True, or
    -- false, why and its number: class, closed, bought (buy, bought before), unbought (on or off, not bought), busy's,
    -- grades (no points can be read or spent here), points and those missing, write, or the state. A spend whose write
    -- failed is found spent on the next try, which does not pay again.
    function self.variant(class,id,want)
        load()
        if not s then return false,self.state() end
        if not class or CLASS[id]~=class then return false,'class' end
        local bought=self.bought(id)
        if not bought then return false,'closed' end
        if want=='buy' then
            if bought.variant~=nil then return false,'bought' end
        elseif bought.variant==nil then return false,'unbought'
        elseif bought.variant==(want=='on') then return true end
        local busy,n=o.busy(id)
        if busy then return false,busy,n end
        if want=='buy' then
            local price,g=Steps.variant_price(id),o.grades()
            local have=g.have()
            if not have then return false,'grades' end
            -- One key a skill for good: a spend that wrote nothing is not paid twice.
            local paid,no=g.spend(Store.KEY..id,price)
            if not paid and no~='already spent' then
                if have<price then return false,'points',price-have end
                return false,'grades'
            end
        end
        local new,p=edit(class)
        p.skills[id]=p.skills[id] or zeros(id)
        p.skills[id].variant=want~='off'
        local wrote,no=put(new)
        if not wrote then return false,no or 'write' end
        o.log(id..' variant '..want)
        return true
    end
    -- The Beta Seeds a respec of the class costs now and the XP it gives back, nil when its tree holds nothing to clear
    -- or the state is not open.
    function self.respec_price(class)
        load()
        local p=s and (s.classes[class] or NONE)
        if not p or not Respec.any(p,FREE) then return nil end
        local spent=Respec.spent(p)
        return Respec.price(spent,o.online_free and o.online_free()),spent
    end
    -- Clears the class's tree and gives back the XP spent in it, once pay(key, price) took the Beta Seeds: pay returns
    -- true, or false, why and its number. The key holds the count of respecs, so a write that failed after the pay is
    -- paid again with the same key, which SP's ledger answers as already bought. True, the price and the XP back, or
    -- false, why and its number: nothing (no XP spent, no step, no skill opened), pay's, write, or the state.
    function self.respec(class,pay)
        load()
        if not s then return false,self.state() end
        local p=s.classes[class] or NONE
        if not Respec.any(p,FREE) then return false,'nothing' end
        local spent=Respec.spent(p)
        local price,key=Respec.price(spent,o.online_free and o.online_free()),Respec.key(class,p.resets or 0)
        if price>0 then -- A free respec pays nothing. It still counts in resets.
            local ok,why,n=pay(key,price)
            if not ok then return false,why,n end
        end
        local new=edit()
        new.classes[class]=Respec.clear(p,FREE)
        local wrote,no=put(new)
        if not wrote then return false,no or 'write' end
        o.log(class..' respec: '..spent..' XP back for '..price..' Beta Seeds, key '..key)
        return true,price,spent
    end
    -- Whether the class could buy a step or open a skill now.
    function self.can(class)
        load()
        if not s then return false end
        local p,tier=s.classes[class] or NONE,o.tier()
        for _,id in ipairs(Skills.list(class)) do
            if not (p.skills[id] or FREE[id]) then
                if not why(p,id) then return true end
            else
                for node in ipairs(Nodes[id].nodes) do if not why(p,id,node,tier) then return true end end
            end
        end
        return false
    end
    -- Counts XP for the class (nil: none) and moves the marks, in one write. x: xp from the ledger up to its line last,
    -- used from skills, missions={tier, missions done there}. All may be nil. Missions do not count for the day. What
    -- passes the day or LIMIT is lost. XP lost to LIMIT does not count for the day. With no class only last moves.
    -- The bonus goes by what the class earned before. True, or false when nothing was written: alone when there was
    -- nothing to write, else with write, the state or unread (the tier cannot be told: nothing counts yet).
    function self.add(class,x)
        load()
        if not s then return false,self.state() end
        local tier,today,full=o.tier(),o.day(),false
        if tier==false then return false,'unread' end
        local new,p=edit(class)
        new.last=x.last or s.last
        if p then
            local best=0
            for _,q in pairs(s.classes) do best=math.max(best,q.earned) end
            local rate=2*p.earned<best and p.earned<Store.BONUS_END and Store.BONUS or 1
            -- Gives the class n XP before the bonus, as far as it can hold them. How much of n that took.
            local function give(n)
                local gain=n*rate
                if (tier or 0)<6 then gain=math.min(gain,math.max(0,Store.LIMIT-p.xp)) end
                p.earned,p.xp=p.earned+gain,p.xp+gain
                return (gain+rate-1)//rate
            end
            local owed=x.missions and Xp.missions(s.missions,x.missions[1],x.missions[2]) or 0
            if owed>0 then
                new.missions={x.missions[1],x.missions[2]}
                give(owed)
            end
            local xp,used=x.xp or 0,x.used or 0
            if xp+used>0 then
                if new.day~=today then new.day,new.got,new.used=today,0,0 end
                local day,got=Store.daily(tier),new.got
                local function count(n)
                    n=give(math.max(0,math.min(n,day-new.got)))
                    new.got=new.got+n
                    return n
                end
                new.used=new.used+count(math.min(used,Store.USED-new.used))
                count(xp)
                full=new.got>got and new.got>=day
            end
        end
        if Store.text(new)==Store.text(s) then return false end
        local wrote,no=put(new)
        if not wrote then return false,no or 'write' end
        if full and told~=today then told=today o.say('day') end
        return true
    end
    return self
end
return Store
