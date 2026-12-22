-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/page.lua: Adam's missions page (export adam_page) on the SBO menu's Modes tab. Talk to Adam first (his
-- only way in while he has no body). Without a mission record: one row that says why. With one: Start first, so it is
-- in sight after a pick (Schizo, 18 December: at the bottom it was hard to find), then Talk, the Tier row (left and
-- right over the tiers every member has open, by default the highest of them) and the 15 missions at that tier (Done,
-- Open or Locked: Select on a locked one names the mission to finish first; on another one picks it). A row tells the
-- story no further ahead than the missions screen does (Model.told of ui/missions/model.lua). Mid-mission play
-- above Start: Join the host while the host of her Coop session invited her, Resume and Give up while her own run is
-- open (Schizo, 19 December).
-- Words: ui/text's adam.page, a finale's name before it was done its adam.screen, the tiers' names its difficulty list.
local Line=require('core.line')
local Pick=require('story.adam.missions.pick')
local Model=require('story.adam.ui.missions.model')
local Page={}
local LABEL=34 -- The menu's label columns.
-- o: hidden(), members() each member's highest open tier (Pick.common_tier), open(i), done_at(i,t), name(i) or nil
-- (then ui/text's escalation.names), talk() and start(i,t) each (ok, why). Optional: run() her open run and
-- invite() the host's ({mission, tier} or nil), resume(), giveup() and join() each (ok, why).
function Page.new(o)
    local self={}
    local tier,picked=nil,nil
    function self.title(w) if not o.hidden() then return w.adam.page.title end end
    function self.rows(w)
        local p=w.adam.page
        local rows={{id='talk',label=p.talk,value='',select=o.talk}}
        local max=Pick.common_tier(o.members())
        if not max then
            rows[2]={id='none',label=p.none,value='',select=function() return false,p.none_why end}
            return rows
        end
        tier=math.min(tier or max,max)
        rows[2]={id='tier',label=p.tier:format(w.difficulty[tier],tier),value='',
            select=function() return true,p.tier_how end,
            step=function(dir)
                local n,why=Pick.step(tier,dir,max)
                if not n then return false,why=='low' and p.tier_low or p.tier_high:format(w.difficulty[max]) end
                tier=n
                return true
            end}
        for i=1,Pick.COUNT do
            local state,before=Pick.state(i,tier,o)
            rows[#rows+1]={id='mission'..i,label=i..'  '..Line.wrap((Model.told(w,i,tier,o)),LABEL-4)[1],
                value=state=='done' and p.is_done or state=='open' and p.is_open or p.locked,
                select=function()
                    if state=='locked' then return false,p.locked_why:format(before) end
                    picked=i
                    return true,p.picked:format(i)
                end}
        end
        table.insert(rows,1,{id='start',label=p.start,value=picked and tostring(picked) or '',select=function()
            if not picked then return false,p.no_pick end
            return o.start(picked,tier)
        end})
        local function value(r) return p.run_value:format(r.mission,w.difficulty[r.tier] or r.tier) end
        local run=o.run and o.run()
        if run then
            table.insert(rows,1,{id='giveup',label=p.giveup,value=value(run),select=o.giveup})
            table.insert(rows,1,{id='resume',label=p.resume,value=value(run),select=o.resume})
        end
        local invite=o.invite and o.invite()
        if invite then table.insert(rows,1,{id='join',label=p.join,value=value(invite),select=o.join}) end
        return rows
    end
    return self
end
return Page
