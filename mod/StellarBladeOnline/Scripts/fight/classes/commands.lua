-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class [status|pick <class|none>|tool <1-3>|tree|take <1-3>|reset|wheel|ready|band
-- <a|b|c|auto>|burst <1-4> <skill|auto>|burst fill]. status: the class of this save, its tools with their cooldowns, x2
-- while one holds two charges, and the seconds left, whether their rows are in, what the held grenade button does, the
-- four Burst buttons with the native part's burst line and the tier band. pick: as the class page does (ui/page.lua).
-- tool: as the wheel does. tree: the class's level, its XP and points, the nodes taken and the next one of each branch.
-- take: the next node of that branch. reset: all points back. These two as the class tree page does
-- (ui/tree_page.lua), asked once. wheel: opens the class wheel with no button held. Test words, refused with a
-- friend linked: ready ends the cooldowns, band fixes the tier band (auto: the tiers' again), burst puts any class's
-- skill on a Burst button (auto: the class's own again) or fills the Burst gauge. The console speaks English: the words
-- of en.
-- o: state() and pick(id) (choice.lua's); use(i), band(), fix(band) and ready() (tools/use.lua's); left(id)
-- (tools/use.lua's); progress (progress/progress.lua's); button() what the held grenade button does
-- (wheel/button.lua's); burst: line() the four buttons, put(i, id) a skill on button i (nil: the class's own) and
-- fill() the gauge, both true, or false and why, with no why while a friend is linked; rows() whether the tools' rows
-- are in; open() opens the class wheel, true or false and why.
local Classes=require('fight.classes.classes')
local Page=require('fight.classes.ui.page')
local TreePage=require('fight.classes.ui.tree_page')
local Nodes=require('fight.classes.progress.nodes')
local Tree=require('fight.classes.progress.tree')
local Use=require('fight.classes.tools.use')
local Skills=require('fight.classes.burst.skills')
local t=require('ui.text').en.classes
local NOT_LINKED='sbo class %s is a test word: not with a friend linked'
local Commands={}
local ids={}
for i,c in ipairs(Classes.LIST) do ids[i]=c.id end
local USE='Use: sbo class [status|pick <'..table.concat(ids,'|')..'|none>|tool <1-3>|tree|take <1-3>'
    ..'|reset|wheel|ready|band <a|b|c|auto>|burst <1-4> <skill|auto>|burst fill]'
local BAND={auto=0,a=1,b=2,c=3}
local BURST={auto=true} -- What may go on a Burst button.
for _,list in pairs(Skills.OF) do for _,id in ipairs(list) do BURST[id]=true end end
function Commands.new(o)
    local self={}
    local function line()
        local id,why=o.state()
        local burst=', Burst buttons: '..o.burst.line()
        if not id then return 'class: none'..(why and ' ('..Page.why(t,why)..')' or '')..burst end
        local tools,taken={},(o.progress.of(id) or {}).tree
        for i,tool in ipairs(Classes.BY[id].tools) do
            local left,runs,charges=o.left(tool.id)
            tools[i]=t.tools[tool.id]..(charges==2 and ' x2 ' or ' ')..Tree.tool(id,taken,i).cooldown..' s: '
                ..(left>0 and 'ready in '..math.ceil(left)..' s' or 'ready')
                ..(runs>0 and ', runs '..math.ceil(runs)..' s more' or '')
        end
        local band,fixed=o.band()
        return 'class: '..id..' ('..table.concat(tools,'; ')..'), rows '..(o.rows() and 'in' or 'not in')
            ..', grenade button: '..o.button()..burst..', band '..Use.BANDS[band]..(fixed and ' (fixed)' or '')
    end
    local function tree(id)
        local p=o.progress.of(id)
        if not p then return false,'class progress: '..o.progress.state() end
        local out={}
        for b,branch in ipairs(Nodes.LIST[id]) do
            local names={}
            for n=1,p.tree[b] do names[n]=t.nodes[branch[n].id] end
            local node=branch[p.tree[b]+1]
            if node then
                local why,n=o.progress.why(id,b,p.tree[b]+1)
                names[#names+1]='next '..t.nodes[node.id]..' ('..(why and TreePage.why(t,why,n)
                    or t.tree.cost:format(p.tree[b]+1))..')'
            end
            out[b]=b..' '..(t.tools[branch.tool] or t.tree.both)..': '..table.concat(names,', ')
        end
        return true,'class tree: '..id..' level '..p.level..', XP '..p.xp..', points '..p.points..'; '
            ..table.concat(out,'; ')
    end
    self.class=function(sub,name,extra,more)
        if sub=='burst' and more==nil then
            local i=(name=='1' or name=='2' or name=='3' or name=='4') and math.tointeger(tonumber(name))
            local ok,why
            if i and BURST[extra or ''] then ok,why=o.burst.put(i,extra~='auto' and extra or nil)
            elseif name=='fill' and extra==nil then ok,why=o.burst.fill()
            else return false,USE end
            if not ok then return false,why and Page.why(t,why) or NOT_LINKED:format(sub) end
            return true,i and 'class burst: button '..i..' gets '..(extra=='auto' and 'the skill of the class' or extra)
                or 'class burst: 2400 Burst asked, it comes in 3.5 s'
        end
        if extra~=nil then return false,USE end
        if sub==nil or sub=='status' and name==nil then return true,line() end
        if sub=='tool' and (name=='1' or name=='2' or name=='3') then
            local id,i=o.state(),math.tointeger(tonumber(name))
            if id and not Classes.BY[id].tools[i] then return false,'class '..id..' has no tool '..i end
            local ok,why,n=o.use(i)
            if not ok then return false,Page.why(t,why,n) end
            return true,'class tool: '..t.tools[Classes.BY[id].tools[i].id]
        end
        if (sub=='tree' or sub=='reset') and name==nil or sub=='take' and (name=='1' or name=='2' or name=='3') then
            local id,off=o.state()
            if not id then return false,Page.why(t,off or 'class') end
            if sub~='tree' then
                local b,p=math.tointeger(tonumber(name)),o.progress.of(id)
                if b and p and p.tree[b]==4 then return false,'branch '..b..' is full' end
                local ok,why,n
                if b then ok,why,n=o.progress.take(id,b,p and p.tree[b]+1) else ok,why,n=o.progress.reset(id) end
                if not ok then return false,TreePage.why(t,why,n) end
            end
            return tree(id)
        end
        if sub=='wheel' and name==nil then
            local ok,why=o.open()
            if not ok then return false,Page.why(t,why) end
            return true,'class wheel: open. A or a left click uses the tool pointed at, B or Esc closes it'
        end
        if sub=='ready' and name==nil or sub=='band' and BAND[name or ''] then
            local ok
            if sub=='ready' then ok=o.ready() else ok=o.fix(name~='auto' and BAND[name] or nil) end
            if not ok then return false,NOT_LINKED:format(sub) end
            return true,line()..(sub=='ready' and '. The game\'s own cooldown of a Burst button runs on' or '')
        end
        if sub~='pick' or not (name=='none' or Classes.BY[name or '']) then return false,USE end
        local ok,why,n=o.pick(name~='none' and name or nil)
        if not ok then return false,Page.why(t,why,n) end
        return true,line()
    end
    return self
end
return Commands
