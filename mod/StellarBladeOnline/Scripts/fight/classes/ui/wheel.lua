-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/wheel.lua: the class wheel on the kit's wheel (ui/kit/wheel.lua, the runtime's M.wheel). Page 1 has
-- the tools of the class, each with its name, x2 while it holds two charges, and ready or the seconds left. The next
-- page has the grenades EVE carries, once the native part names them. It opens on the tools with nothing pointed at. A
-- chosen tool is used (use), which checks it and says a refusal. Nothing pauses. Words: the classes table of ui/text/.
local Kit=require('ui.kit.wheel')
local Classes=require('fight.classes.classes')
local Wheel={}
-- The page's slots for the grenades in rows ({{name=the words to show, count=, slot=what grenade() takes}, ...}).
local function grenades(rows)
    local slots={}
    for i,g in ipairs(rows) do slots[i]={id={grenade=g.slot},label=g.name..' x'..g.count} end
    return slots
end
-- o: wheel() the kit's wheel; words() the player's; off() a why_ word while no tool may be used here, or nil and the
-- class; left(id) a tool's seconds, then those its effect runs and its charges; use(i) uses tool i; grenades() the
-- owned ones' rows, nil while the native part has not said them; grenade(slot) chooses one; hint(device) the held
-- button's {icon=} or {key=}; log(text).
function Wheel.new(o)
    local self={}
    local tools,off={},nil -- The tools' slots and off()'s word, as the last open and tick left them.
    local function label(t)
        for _,s in ipairs(tools) do
            local name,left,_,charges=t.tools[s.tool],o.left(s.tool)
            if charges==2 then name=name..' x2' end
            s.label=left>0 and t.left:format(name,math.ceil(left)) or t.ready:format(name)
        end
    end
    local function closed(why,id)
        if not id then return o.log('wheel: closed ('..why..')') end
        o.log('wheel: '..(id.tool and 'tool '..id.tool or 'grenade '..id.grenade)..' ('..why..')')
        if id.tool then o.use(id.tool) else o.grenade(id.grenade) end
    end
    -- device: 'pad' or 'key', what opens it. held() whether the grenade button is down: true, false (released: the slot
    -- pointed at is used) or nil (lost: nothing is). Without held the wheel stays until a click, A, Esc or B.
    -- true, or false and a why_ word.
    function self.open(device,held)
        local why,class=o.off()
        if why then return false,why end
        local wheel,t=o.wheel(),o.words().classes
        tools,off={},nil
        for i,tool in ipairs(Classes.BY[class].tools) do tools[i]={id={tool=i},tool=tool.id} end
        label(t)
        local groups,rows={{title=t.page_tools,slots=tools}},o.grenades()
        if rows and rows[1] then groups=Kit.pages({groups[1],{title=t.page_grenades,slots=grenades(rows)}}) end
        local b=held and o.hint(device)
        local ok,_,en=wheel.open({pages=groups,title=t.names[class],device=device,held=held or wheel.is_open,
            hint=b and {icon=b.icon,text=(b.key and '['..b.key..'] ' or '')..t.release},guard=function() return off end,closed=closed})
        if ok then return true end
        o.log('wheel: not opened: '..tostring(en))
        return false,'wheel'
    end
    -- Each 250 ms: the seconds on the open wheel, which the kit draws again as often. It closes with nothing used once
    -- no tool may be used here.
    function self.tick()
        local wheel=o.wheel()
        if not (wheel and wheel.is_open()) then return end
        off=o.off()
        label(o.words().classes)
    end
    return self
end
return Wheel
