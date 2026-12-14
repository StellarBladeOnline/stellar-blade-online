-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/page.lua: the class page (export classes_page), a page on the SBO menu's Modes tab
-- (ui/kit/hub_help.lua says its shape). No title while classes are off here (the player's own save, Online): no row
-- then. One row a class under its pair's heading, then No class. Select chooses: the detail line says what the class's
-- tools do, or why not. Left and right name its tools and choose nothing. The value is the class's level.
-- Words: the classes table of ui/text/.
local Classes=require('fight.classes.classes')
local Page={}
-- The words for a refusal of choice.lua, in t. One with no word shows as it is.
function Page.why(t,why,n)
    local text=t['why_'..why]
    return text and text:format(n) or why
end
-- The names of a class's tools, in t.
function Page.tools(t,class)
    local names={}
    for i,tool in ipairs(class.tools) do names[i]=t.tools[tool.id] end
    return table.concat(names,', ')
end
-- o: state() and pick(id) (choice.lua's); level(id) a class's level, nil while its progress cannot be read.
function Page.new(o)
    local self={}
    function self.title(w)
        local id,why=o.state()
        if id or not why then return w.classes.title end
    end
    function self.rows(w)
        local t,now,rows,pair=w.classes,o.state(),{},nil
        local function add(id,label,note,step)
            local level=id and o.level(id)
            local value=id==now and (level and t.chosen_level or t.chosen) or level and t.level or ''
            rows[#rows+1]={id=id or 'none',label=label,value=value:format(level),step=step,select=function()
                local ok,why,n=o.pick(id)
                if not ok then return false,Page.why(t,why,n) end
                return true,note
            end}
        end
        for _,c in ipairs(Classes.LIST) do
            if c.pair~=pair then
                pair=c.pair
                rows[#rows+1]={id='h_'..pair,head=true,label=t.pairs[pair]}
            end
            add(c.id,t.names[c.id],t.notes[c.id],function() return true,Page.tools(t,c) end)
        end
        add(nil,t.none,t.note_none)
        return rows
    end
    return self
end
return Page
