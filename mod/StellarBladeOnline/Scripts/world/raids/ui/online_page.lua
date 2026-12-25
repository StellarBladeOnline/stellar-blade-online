-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/ui/online_page.lua: the raids of the Online save (online/trip.lua), opened from Adam's talk and on the SBO
-- menu's Modes tab. One row per raid under its map's heading: its rank and the boss's name, open or locked. A locked
-- raid hides its boss, as Adam's screen hides an ending: the row says which mission opens it. During a raid the row to
-- leave it comes first (twice within CONFIRM s).
local Bodies=require('world.raids.zones.bodies')
local Line=require('core.line')
local Page={}
local LABEL,CONFIRM=34,3 -- The menu's label columns; seconds for a second Select.
local HEAD={WasteLandA='wasteland',WasteLandB='desert'}
-- o: list(), state(), go(id) and leave() (online/trip.lua's), clock() in seconds.
function Page.new(o)
    local self={}
    local asked=nil
    function self.title(w) return w.raids.title end
    function self.rows(w)
        local r,rows=w.raids,{}
        if o.state().phase~='idle' then
            rows[1]={id='h_raid',head=true,label=r.under_way}
            rows[2]={id='leave',label=Line.wrap(r.leave,LABEL)[1],value='',select=function()
                local now=o.clock()
                if asked and now-asked<=CONFIRM then asked=nil return o.leave() end
                asked=now
                return true,r.confirm_leave
            end}
        end
        local list,world=o.list(),nil
        if #list==0 then
            rows[#rows+1]={id='none',label=Line.wrap(r.unavailable,LABEL)[1],value='',
                select=function() return false,w.adam.page.none_why end}
        end
        for _,raid in ipairs(list) do
            if raid.world~=world then
                world=raid.world
                rows[#rows+1]={id='h_'..world,head=true,label=r[HEAD[world]]}
            end
            local open=raid.how=='open'
            local name=open and Bodies.name(raid.id,raid.rank,w) or w.adam.screen.hidden
            rows[#rows+1]={id=raid.id,label=Line.wrap(r.tier:format(raid.rank,name),LABEL)[1],
                value=open and w.adam.page.is_open or w.adam.page.locked,select=function() return o.go(raid.id) end}
        end
        return rows
    end
    return self
end
return Page
