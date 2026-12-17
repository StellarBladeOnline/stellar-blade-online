-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/page.lua: Lily's page (export tour_page) on the SBO menu's Modes tab, where Lily in SBO Xion opens it
-- too. Before the chain starts: Start and Skip the guide. During it: the quest she is at, Skip this step, Skip the
-- guide. Then the quests: Select on one that is done, or on any of them after a skip, plays it again. What to do shows
-- in the detail line. Each skip asks first: Yes and No rows open under it (no timed second press), Lily's skip line in
-- the detail line. Once this slot's intro was seen, Play the intro again plays it (Q10).
local Page={}
-- o: chain (chain.lua's), key(id) the name of the key a quest's words speak of (nil: they name none), off() true after
-- sbo off, intro_seen() true once this slot's intro was seen, play_intro() plays it again (true when it started),
-- voice(key) (optional) plays the wave of Lily's line (voice/voice.lua's keys: skip_line).
function Page.new(o)
    local self={}
    local asking=nil -- The skip row whose Yes and No show: 'skip' or 'skip_step'.
    function self.title(w) if not o.off() and o.chain.view() then return w.tour.title end end
    function self.rows(w)
        local t,v,rows=w.tour,o.chain.view(),{}
        if not v then return {{id='none',label=t.title,value=''}} end
        local function add(id,label,value,select)
            rows[#rows+1]={id=id,label=label,value=value or '',select=function()
                if id~='confirm_yes' and id~='confirm_no' then asking=nil end
                return select()
            end}
        end
        -- A skip row; Select opens its Yes and No rows with Lily's skip line, Yes runs skip().
        local function skip_row(id,label,skip,note)
            add(id,label,'',function()
                asking=id
                if o.voice then o.voice('skip_line') end
                return true,t.says:format(t.lily,t.skip_line)
            end)
            if asking~=id then return end
            add('confirm_yes',t.confirm_yes,'',function()
                asking=nil
                skip()
                return true,note and note()
            end)
            add('confirm_no',t.confirm_no,'',function() asking=nil; return true end)
        end
        local function words(id) return t.quests[id].how:format(o.key(id) or '') end
        local function how(id) return function() return true,words(id) end end
        if v.at then
            rows[#rows+1]={id='h_now',head=true,label=t.now}
            add('now',t.quests[v.at].name,'',how(v.at))
            if v.state=='on' and not v.again then
                skip_row('skip_step',t.skip_step,o.chain.skip_step,function()
                    local at=(o.chain.view() or {}).at
                    return at and words(at)
                end)
            end
        end
        if v.state=='new' or v.state=='skipped' then
            add('start',v.state=='new' and t.start or t.resume,'',function()
                o.chain.start()
                local at=(o.chain.view() or {}).at
                return true,at and words(at)
            end)
        end
        if v.state=='new' or v.state=='on' or v.state=='wait' then
            skip_row('skip',t.skip,o.chain.skip,function() return t.skipped end)
        end
        if o.intro_seen and o.intro_seen()==true then
            add('intro',t.intro_again,'',function() return o.play_intro()==true end)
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
