-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/give.lua: what a passive gives EVE once: HP, shield, Burst or Beta. Each kind has one row
-- (list.lua's GIVES). Its number is written into the live row, then the row is asked. The limits of the class design
-- are here: 8 % of max HP a second and 400 Burst in 10 s from all passives together. A heal over it waits its turn.
-- Burst over it is lost, except what a skill gives back whole. A row is asked every AGAIN seconds at most: a second
-- number could reach an ask still on its way.
local List=require('fight.classes.passives.list')
local Live=require('fight.classes.rows.live')
local Give={AGAIN=0.25}
local LEAST=0.01 -- Less than that is not asked.
-- most: at most so much within so many seconds; wait: how much may wait. The largest single heal is 33.98 %: a tumbler
-- with every step of Field medic and Strong dose.
local KINDS={{id='heal',most=8,within=1,wait=40},{id='shield'},{id='burst',most=400,within=10},{id='beta'}}
-- o: clock() in seconds; target() EVE's GUID and her controller, or nil while she is down or in a cutscene;
-- apply(pc, guid, row); vitals() her HP, her max HP and her max shield, or nil; healing() the percent of max HP a
-- second that the actives' running rows may heal; stronger() the percent that her own rows add to every heal;
-- log(text).
function Give.new(o)
    local self={}
    -- By kind: what is still to be asked and when it was asked last. waits.whole: the part of the Burst that the
    -- limit does not cut.
    local waits,asked={},{}
    local past={heal={},burst={}} -- By kind: what was asked, {time, number}.
    local failed=nil -- The last reason the game did not take a row, logged once.
    local function add(id,n) waits[id]=(waits[id] or 0)+n end
    -- What was asked of a kind within its time.
    local function spent(k)
        local sum,kept=0,{}
        for _,e in ipairs(past[k.id]) do
            if o.clock()-e[1]<k.within then kept[#kept+1],sum=e,sum+e[2] end
        end
        past[k.id]=kept
        return sum
    end
    function self.shield(percent) add('shield',percent) end
    -- all: the limit does not cut it. It still counts for what comes after it.
    function self.burst(n,all)
        add('burst',n)
        if all then add('whole',n) end
    end
    function self.beta(n) add('beta',n) end
    -- over: what is over her full HP goes to her shield.
    function self.heal(percent,over)
        add('heal',percent)
        local hp,max,shield=o.vitals()
        if over and hp and shield>0 then self.shield(math.max(0,hp+max*percent/100-max)/shield*100) end
    end
    -- After each trigger and each 250 ms: what may be asked now.
    function self.flush()
        for _,k in ipairs(KINDS) do
            local id,now=k.id,o.clock()
            if k.wait and waits[id] then waits[id]=math.min(waits[id],k.wait) end
            if waits[id] and not (asked[id] and now-asked[id]<Give.AGAIN) then
                local n=waits[id]
                if id=='heal' then
                    n=math.min(n,k.most/(1+o.stronger()/100)-spent(k)-o.healing())
                elseif id=='burst' then
                    n=math.max(math.min(n,k.most-spent(k)),waits.whole or 0)
                    waits.whole=nil
                end
                if n>=LEAST then
                    local read,guid,pc=pcall(o.target)
                    if not (read and guid) then waits={} return end
                    local ok,why=pcall(function()
                        Live.value(List.GIVES[id],n)
                        o.apply(pc,guid,List.GIVES[id])
                    end)
                    why=not ok and tostring(why) or nil
                    if why and why~=failed then o.log('passives: '..id..' not given: '..why) end
                    failed,asked[id]=why,now
                    if ok and k.most then table.insert(past[id],{now,n}) end
                end
                local rest=waits[id]-math.max(n,0)
                waits[id]=k.wait and rest>=LEAST and rest or nil
            end
        end
    end
    -- With the class and after sbo off: what still waits is lost. The limits count on.
    function self.drop() waits={} end
    -- The Burst given in the last 10 s, for sbo class.
    function self.spent() return spent(KINDS[3]) end
    return self
end
Give.BURST=KINDS[3].most
return Give
