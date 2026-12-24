-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The class skills' rows (fight/classes/rows/list.lua) against native/src/fight/classes/classes_rows.h's
-- kClassesRecipe and kClassesPatches: table, name and ID of each row, then the field, kind and value of each patch, in
-- order. A patch is either checked or a number that Lua writes into the live row, with the same value before: one of
-- progress/skill_nodes.lua before any step, or what a give or a sum row of passives/list.lua holds. The first step of a
-- Burst skill that several skills share is Lua's too: SBOClass_BurstCast before. So is a field of looks/list.lua: the
-- show of the game that stands there before ours. Every row that classes.lua, a node or
-- passives/list.lua names is one of them. Those of classes.lua last as long as the class page says. No check names the
-- two fields of a Burst skill that are left to Lua, its cooldown and its cost.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local L=require('fight.classes.rows.list')
local f=assert(io.open('native/src/fight/classes/classes_rows.h'))
local src=f:read('a')
f:close()
assert(tonumber(src:match('kStasisSpeed = ([%d.]+)f;'))==L.SPEED,'the stasis speed')

-- One patch: {offset, Kind::kind, number, text}, // Field. A long text is split into literals, one a line.
local patches={}
local block=assert(src:match('constexpr Patch kClassesPatches%[%] = {\n(.-)\n};'))
for at,kind,number,text,field in block:gmatch('{(0x%x+), Kind::(%w+), ([^,]+),%s*(.-)},%s*// ([%w_]+)') do
    local v
    if text=='nullptr' then
        number=number:gsub('(%d)f','%1'):gsub('kStasisSpeed',tostring(L.SPEED))
        v=load('return '..number)()
    else
        local parts={}
        for part in text:gsub('\\"','\1'):gmatch('"([^"]*)"') do parts[#parts+1]=part end
        v=table.concat(parts):gsub('\1','"')
    end
    patches[#patches+1]={kind=kind,value=v,field=field}
end
local _,written=block:gsub('Kind::','')
assert(#patches==written and written>0,#patches..' patches read of '..written)

local TABLES={filter='TargetFilterTable',effect='EffectTable',result='SkillResultTable',step='SkillActiveStepTable',
    skill='SkillTable',character='CharacterTable',projectile='ProjectileTable'}
local KINDS={f='f32',e='u8',b='u8',n='name',s='string',N='names',i='i32'}
-- The fields Lua writes for the steps bought, with their value before any: 'SBOClass_Row.Field'.
local Steps,Skills=require('fight.classes.progress.steps'),require('fight.classes.progress.skill_nodes')
local live={}
for id in pairs(Skills) do
    for _,e in ipairs(Steps.rows(id)) do live[e[1]..'.'..e[2]]=e[3] end
end
-- What the passives give (1 before the first) and add up (0): written before each ask.
local Passives=require('fight.classes.passives.list')
local alias={}
for _,r in ipairs(L.ROWS) do alias[r[3]]=r[2] end
for _,id in pairs(Passives.GIVES) do live[alias[id]..'.CalculationValue']=1 end
for _,sum in pairs(Passives.SUMS) do
    for _,id in ipairs(sum.rows) do live[alias[id]..'.CalculationValue']=0 end
end
-- What looks/shows.lua writes: the first value of each, a list as the header's text, true and false as 1 and 0.
local looks={}
for _,l in pairs(require('fight.classes.looks.list').LOOKS) do
    for row,r in pairs(l.rows or {}) do
        for field,v in pairs(r.fields) do
            local was=v[1]
            if type(was)=='table' then was=table.concat(was,'|')
            elseif type(was)=='boolean' then was=was and 1 or 0 end
            looks[row..'.'..field]=was
        end
    end
end
local function same(kind,a,b) return kind=='f32' and math.abs(a-b)<1e-6 or a==b end
local by_id,n,used,written={},0,0,{} -- written: the live fields the header gives.
local of={} -- By row: the one it copies.
for t,name,donor,id,first,count in assert(src:match('constexpr Row kClassesRecipe%[%] = {\n(.-)\n};'))
    :gmatch('{Table::(%a+), "([%w_]+)", "([%w_]+)", (%d+)u,%s*(%d+),%s*(%d+)}') do
    n=n+1
    local r=assert(L.ROWS[n],'Lua lacks '..name)
    assert(r[1]==TABLES[t] and r[2]==name and r[3]==tonumber(id),name)
    assert(not by_id[r[3]],name..': its ID twice')
    by_id[r[3]]=r
    if r[1]~='CharacterTable' then of[name]=donor end
    local checked=0
    for i=1,tonumber(count) do
        local p=patches[tonumber(first)+i]
        used=used+1
        local base=live[name..'.'..p.field]
            or p.field=='FirstSkillActiveAlias' and (name:find('^SBOClass_Burst%d$') and 'SBOClass_BurstCast'
                or name=='SBOClass_BlinkStrike' and 'SBOClass_BlinkCast')
            or looks[name..'.'..p.field]
        if base then
            written[name..'.'..p.field]=base
            assert(same(p.kind,base,p.value),name..' '..p.field..': '..base..', the header '..tostring(p.value))
        else
            checked=checked+1
            local c=assert(r[4][checked],name..' does not check '..p.field)
            assert(c[1]==p.field and KINDS[c[2]]==p.kind and c[4]==true,name..': '..c[1])
            assert(same(p.kind,c[3],p.value),name..' '..c[1]..': '..tostring(c[3])..', the header '..tostring(p.value))
            -- Lua may write these two into a live skill row. A read-back after a Lua reload would then differ.
            assert(c[1]~='CoolTime' and c[1]~='UseEnergyAmount',name..' checks '..c[1])
        end
    end
    assert(#r[4]==checked,name..': '..#r[4]..' checks, '..checked..' patches to check')
end
assert(n==250 and #L.ROWS==n and used==#patches,n..' rows, '..used..' patches')
-- Every field of the steps is in a row that exists and starts at its value before any step: the header gives it to the
-- row or to the one it copies. Every row asked with a skill is an effect.
local names={}
for _,r in ipairs(L.ROWS) do if r[1]~='CharacterTable' then names[r[2]]=r end end
for key in pairs(live) do
    local row,field=key:match('^([%w_]+)%.([%w_]+)$')
    assert(names[row],key..': no such row')
    while row and not written[row..'.'..field] do row=of[row] end
    assert(row and same('f32',written[row..'.'..field],live[key]),key..': the header does not give it')
end
local asked=0
local function ask(also)
    for _,id in ipairs(type(also)=='table' and also or {also}) do
        asked=asked+1
        assert(by_id[id] and by_id[id][1]=='EffectTable',tostring(id)..': no row to ask')
    end
end
for _,skill in pairs(Skills) do
    ask(skill.row)
    for _,node in ipairs(skill.nodes) do
        ask(node.also)
        ask(node.last and node.last.also)
        ask(node.last and node.last.third)
    end
end
assert(asked==39,asked..' rows asked')
-- The passives' holders and the row that ends them. It names the flag of each: a holder without it would never end.
ask(Passives.END)
local FLAGS='|'..by_id[Passives.END][4][1][3]..'|'
local function ends(id)
    ask(id)
    local r=by_id[id]
    while r[4][1]==nil or r[4][1][1]~='Flag' do r=assert(names[of[r[2]]],r[2]..' has no flag of ours') end
    assert(FLAGS:find('|'..r[4][1][3]..'|',1,true),r[2]..': '..r[4][1][3]..' is not ended')
end
for _,id in pairs(Passives.NEEDS) do ends(id) end
for _,p in pairs(Passives.PASSIVES) do for _,id in ipairs(p.hold or {}) do ends(id) end end
for _,sum in pairs(Passives.SUMS) do for _,id in ipairs(sum.rows) do ends(id) end end

-- A tool's row. Its life is the time classes.lua gives, where the tool's row itself runs that long.
local function life(id)
    local r=assert(by_id[id],id..' is in no row')
    if live[r[2]..'.LifeTime'] then return live[r[2]..'.LifeTime'] end
    for _,c in ipairs(r[4]) do if c[1]=='LifeTime' then return c[3] end end
end
local OWN={sentry=true,shield_boost=true,brace=true,barrier=true,ricochet=true,counter_window=true,
    slow_field=true}
local seen=0
for _,class in ipairs(require('fight.classes.classes').LIST) do
    for _,tool in ipairs(class.tools) do
        local rows=type(tool.row)=='table' and {table.unpack(tool.row)} or {tool.row}
        for _,id in ipairs(type(tool.lock)=='table' and tool.lock or {tool.lock}) do rows[#rows+1]=id end
        for _,id in ipairs(tool.shot or {}) do rows[#rows+1]=id end -- Long Shot's drone shot, nearest then locked.
        for i,id in ipairs(rows) do
            local s=life(id)
            seen=seen+1
            local active=type(tool.active)=='table' and tool.active[(i-1)%3+1] or tool.active
            assert(not OWN[tool.id] or s==active,tool.id..': '..tostring(s)..' s, not '..active)
        end
    end
end
assert(seen==27,seen..' tool rows')
print('classes rows list_test ok')
