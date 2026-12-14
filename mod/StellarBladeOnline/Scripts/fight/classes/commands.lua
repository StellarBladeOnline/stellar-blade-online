-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class [status|pick <class|none>|tool <1-3>|wheel|ready|band <a|b|c|auto>]. status:
-- the class of this save, its tools with their cooldowns and the seconds left, whether their rows are in, what the held
-- grenade button does and the tier band. pick: as the class page does (ui/page.lua). tool: as the wheel does. wheel:
-- opens the class wheel with no button held. Two test words, refused with a friend linked: ready ends the cooldowns,
-- band fixes the tier band (auto: the tiers' again). The console speaks English: the words of en.
-- o: state() and pick(id) (choice.lua's); use(i), band(), fix(band) and ready() (tools/use.lua's); left(id)
-- (tools/use.lua's); button() what the held grenade button does (wheel/button.lua's); rows() whether the tools' rows
-- are in; open() opens the class wheel, true or false and why.
local Classes=require('fight.classes.classes')
local Page=require('fight.classes.ui.page')
local Use=require('fight.classes.tools.use')
local t=require('ui.text').en.classes
local Commands={}
local ids={}
for i,c in ipairs(Classes.LIST) do ids[i]=c.id end
local USE='Use: sbo class [status|pick <'..table.concat(ids,'|')..'|none>|tool <1-3>|wheel|ready|band <a|b|c|auto>]'
local BAND={auto=0,a=1,b=2,c=3}
function Commands.new(o)
    local self={}
    local function line()
        local id,why=o.state()
        if not id then return 'class: none'..(why and ' ('..Page.why(t,why)..')' or '') end
        local tools={}
        for i,tool in ipairs(Classes.BY[id].tools) do
            local left,runs=o.left(tool.id)
            tools[i]=t.tools[tool.id]..' '..tool.cooldown..' s: '..(left>0 and 'ready in '..math.ceil(left)..' s'
                or 'ready')..(runs>0 and ', runs '..math.ceil(runs)..' s more' or '')
        end
        local band,fixed=o.band()
        return 'class: '..id..' ('..table.concat(tools,'; ')..'), rows '..(o.rows() and 'in' or 'not in')
            ..', grenade button: '..o.button()..', band '..Use.BANDS[band]..(fixed and ' (fixed)' or '')
    end
    self.class=function(sub,name,extra)
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' and name==nil then return true,line() end
        if sub=='tool' and (name=='1' or name=='2' or name=='3') then
            local id,i=o.state(),math.tointeger(tonumber(name))
            if id and not Classes.BY[id].tools[i] then return false,'class '..id..' has no tool '..i end
            local ok,why,n=o.use(i)
            if not ok then return false,Page.why(t,why,n) end
            return true,'class tool: '..t.tools[Classes.BY[id].tools[i].id]
        end
        if sub=='wheel' and name==nil then
            local ok,why=o.open()
            if not ok then return false,Page.why(t,why) end
            return true,'class wheel: open. A or a left click uses the tool pointed at, B or Esc closes it'
        end
        if sub=='ready' and name==nil or sub=='band' and BAND[name or ''] then
            local ok
            if sub=='ready' then ok=o.ready() else ok=o.fix(name~='auto' and BAND[name] or nil) end
            if not ok then return false,'sbo class '..sub..' is a test word: not with a friend linked' end
            return true,line()
        end
        if sub~='pick' or not (name=='none' or Classes.BY[name or '']) then return false,USE end
        local ok,why,n=o.pick(name~='none' and name or nil)
        if not ok then return false,Page.why(t,why,n) end
        return true,line()
    end
    return self
end
return Commands
