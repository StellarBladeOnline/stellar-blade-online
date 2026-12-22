-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/page.lua: the class page (export classes_page), a page on the SBO menu's Modes tab
-- (ui/kit/hub_help.lua says its shape). No title while classes are off here (the player's own save, Online): no row
-- then. One row a class under its pair's heading, then No class. Select picks nothing and says that the class changes
-- at Lieutenant Aria (her class screen, ui/choice/; Schizo, 15 December). Left and right name the class's skills.
-- Words: the classes table of ui/text/.
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Page={}
-- The words for a refusal of choice.lua, in t. One with no word shows as it is.
function Page.why(t,why,n)
    local text=t['why_'..why]
    return text and text:format(n) or why
end
-- The names of a class's skills, then its self-heal, in t.
function Page.tools(t,class)
    local names={}
    for i,id in ipairs(Skills.list(class.id)) do names[i]=t.tools[id] end
    if Classes.dresses(class.id) then names[#names+1]=t.field_dressing end
    return table.concat(names,', ')
end
-- o: state() (choice.lua's), online() (optional): true on the Online save, where No class is gone once a class is picked
-- (Schizo, 17 December).
function Page.new(o)
    local self={}
    function self.title(w)
        local id,why=o.state()
        if id or not why then return w.classes.title end
    end
    function self.rows(w)
        local t,now,rows,pair=w.classes,o.state(),{},nil
        local function add(id,label,step)
            rows[#rows+1]={id=id or 'none',label=label,value=id==now and t.chosen or '',step=step,
                select=function() return false,t.why_trainer end}
        end
        for _,c in ipairs(Classes.LIST) do
            if c.pair~=pair then
                pair=c.pair
                rows[#rows+1]={id='h_'..pair,head=true,label=t.pairs[pair]}
            end
            add(c.id,t.names[c.id],function() return true,Page.tools(t,c) end)
        end
        if not (o.online and o.online() and now) then add(nil,t.none) end
        return rows
    end
    return self
end
return Page
