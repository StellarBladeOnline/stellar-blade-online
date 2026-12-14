-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/page.lua: Lily's page (export tour_page) on the SBO menu's Modes tab, where Lily in SBO Xion opens it
-- too. Before the chain starts: Start and Skip. During it: the quest she is at, Skip. Then the quests: Select on one
-- that is done, or on any of them after a skip, plays it again. What to do shows in the detail line.
local Page={}
local CONFIRM=3 -- s for the second Select of Skip.
-- o: chain (chain.lua's), key(id) the name of the key a quest's words speak of (nil: they name none), clock() in
-- seconds, off() true after sbo off.
function Page.new(o)
    local self={}
    local asked=-math.huge
    function self.title(w) if not o.off() and o.chain.view() then return w.tour.title end end
    function self.rows(w)
        local t,v,rows=w.tour,o.chain.view(),{}
        if not v then return {{id='none',label=t.title,value=''}} end
        local function add(id,label,value,select)
            rows[#rows+1]={id=id,label=label,value=value or '',select=function()
                if id~='skip' then asked=-math.huge end
                return select()
            end}
        end
        local function words(id) return t.quests[id].how:format(o.key(id) or '') end
        local function how(id) return function() return true,words(id) end end
        if v.at then
            rows[#rows+1]={id='h_now',head=true,label=t.now}
            add('now',t.quests[v.at].name,'',how(v.at))
        end
        if v.state~='on' and v.state~='done' then
            add('start',v.state=='new' and t.start or t.resume,'',function()
                o.chain.start()
                local at=(o.chain.view() or {}).at
                return true,at and words(at)
            end)
        end
        if v.state=='new' or v.state=='on' then
            add('skip',t.skip,'',function()
                local now=o.clock()
                if now-asked>CONFIRM then asked=now; return true,t.confirm_skip end
                asked=-math.huge
                o.chain.skip()
                return true,t.skipped
            end)
        end
        rows[#rows+1]={id='h_quests',head=true,label=t.list}
        for _,q in ipairs(v.quests) do
            local open=q.done or v.state~='on'
            add('quest_'..q.id,t.quests[q.id].name,q.done and t.done or '',function()
                if q.id==v.at then return true,words(q.id) end
                if not open then return true,t.later end
                o.chain.replay(q.id)
                return true,words(q.id)
            end)
        end
        return rows
    end
    return self
end
return Page
