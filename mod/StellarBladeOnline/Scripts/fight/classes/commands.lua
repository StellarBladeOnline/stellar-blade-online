-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class [status|pick <class|none>]. status: the class of this save and its tools with
-- their cooldowns. pick: as the class page does (ui/page.lua). The console speaks English: the page's words of en.
-- o: state() and pick(id) (choice.lua's).
local Classes=require('fight.classes.classes')
local Page=require('fight.classes.ui.page')
local t=require('ui.text').en.classes
local Commands={}
local ids={}
for i,c in ipairs(Classes.LIST) do ids[i]=c.id end
local USE='Use: sbo class [status|pick <'..table.concat(ids,'|')..'|none>]'
function Commands.new(o)
    local self={}
    local function line()
        local id,why=o.state()
        if not id then return 'class: none'..(why and ' ('..Page.why(t,why)..')' or '') end
        local tools={}
        for i,tool in ipairs(Classes.BY[id].tools) do tools[i]=t.tools[tool.id]..' '..tool.cooldown..' s' end
        return 'class: '..id..' ('..table.concat(tools,', ')..')'
    end
    self.class=function(sub,name,extra)
        if sub==nil or sub=='status' and name==nil then return true,line() end
        if sub~='pick' or extra~=nil or not (name=='none' or Classes.BY[name or '']) then return false,USE end
        local ok,why,n=o.pick(name~='none' and name or nil)
        if not ok then return false,Page.why(t,why,n) end
        return true,line()
    end
    return self
end
return Commands
