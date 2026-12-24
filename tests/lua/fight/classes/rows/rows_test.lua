-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/rows/rows.lua: the class tools' rows are asked at the title on the coop save files only, once, with
-- their seven tables. ready() is true once they are in and read back as written, by the next Lua load too. A
-- refusal that stays, a fault or a row that reads back other than written keeps it false. A gate that stayed shut
-- leaves it open. Fakes with neutral names stand in for UE4SS's globals.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
package.loaded['core.player']={her=function() return nil end} -- At the title: no EVE.
EFindName={FNAME_Find=0}
function FName(text) return {text=text} end
local Rows=require('fight.classes.rows.rows')
local by_name={}
for _,r in ipairs(Rows.ROWS) do by_name[r.table..' '..r.name]=r end -- One name stands in two tables.
assert(#Rows.ROWS==250)

-- The tables: FindRow gives the row as written, but for the field spoil names.
local spoil
local function data_table(address,name)
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        GetAddress=function() return address end,IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
        FindRow=function(_,row)
            local r=by_name[name..' '..row]
            if not r then return nil end
            local out={ID=r.id}
            for _,c in ipairs(r.checks) do
                local v=c[3]
                if c[2]=='N' then
                    v={}
                    for item in c[3]:gmatch('[^|]+') do v[#v+1]=item end
                end
                out[c[1]]=v
            end
            if spoil and spoil[1]==row then out[spoil[2]]=spoil[3] end
            return out
        end}
end
local ADDRESS={EffectTable=0x5b000,TargetFilterTable=0x59000,SkillTable=0x56000,SkillActiveStepTable=0x57000,
    SkillResultTable=0x5a000,CharacterTable=0x50000,ProjectileTable=0x5e000}
local TABLES={}
for name,address in pairs(ADDRESS) do TABLES[name]=data_table(address,name) end
local classes={}
function StaticFindObject(path)
    if path:find('^/Script/') then
        classes[path]=classes[path] or {path=path,IsValid=function() return true end,type=function() return 'UObject' end}
        return classes[path]
    end
    return TABLES[path:match('%.(%w+)$')]
end
local IN='classes=rows added=250/250 char=1/1 skills=9/9 stance=0/0\n'
local function new(line)
    local t={said={},asked={},line=line}
    t.rows=Rows.new({log=function(m) t.said[#t.said+1]=m end,status=function() return t.line end,
        ask=function(l) t.asked[#t.asked+1]=l return true,'asked' end})
    function t.heard(words) return table.concat(t.said,'\n'):find(words,1,true)~=nil end
    -- Passes until done() or 5 s.
    function t.run(done)
        local t0=os.clock()
        while not done() and os.clock()-t0<5 do t.rows.tick(false) end
        assert(done(),table.concat(t.said,' | '))
    end
    return t
end

-- Only at the title and only on the coop save files. Then once, with the seven tables and nothing else.
local a=new('classes=off\n')
a.rows.tick(false)
a.rows.title(false,true)
a.rows.title(true,false)
a.rows.title(false,false)
assert(#a.asked==0 and not a.rows.ready())
a.rows.title(true,true)
assert(#a.asked==1 and a.asked[1]:find('^classes rows '),tostring(a.asked[1]))
local length=#'classes rows'
for name,address in pairs(ADDRESS) do
    local word=(' %s=0x%x'):format(name,address)
    assert(a.asked[1]:find(word,1,true),a.asked[1])
    length=length+#word
end
assert(#a.asked[1]==length,a.asked[1])
a.rows.title(true,true)
assert(#a.asked==1 and not a.rows.ready())
a.line=IN
a.run(a.rows.ready)
assert(a.heard('250/250 authored rows'),table.concat(a.said,' | '))
a.rows.title(true,true)
assert(#a.asked==1,'once a game run')
-- sbo off: the rows stay for the game run, the tick asks nothing.
a.rows.tick(true)
a.rows.tick(true)
assert(a.rows.ready() and #a.asked==1)

-- A Lua reload: the line reads rows already. Nothing is asked again.
local b=new(IN)
b.rows.tick(false)
b.rows.title(true,true)
assert(b.rows.ready() and #b.asked==0)

-- sbo off while the answer is awaited, then on again: the next title asks again.
local c=new('classes=off\n')
c.rows.title(true,true)
c.rows.tick(true)
c.rows.tick(false)
assert(not c.rows.ready())
c.rows.title(true,true)
assert(#c.asked==2)

-- A row that reads back other than written: no tool this game run, whatever the line says later.
for _,case in ipairs({{'SBOClass_Barrier','CalculationValue',1},{'SBOClass_Sentry','ChainEffectAliasArray',
    {'Item_Heal_Grenade_Suicide'}},{'SBOClass_SlowA','ActionValue1','{}'},{'SBOClass_One1500','FarDistance',325},
    {'SBOClass_VitalStrike','FirstSkillActiveAlias','None'}}) do
    spoil=case
    local d=new('classes=off\n')
    d.rows.title(true,true)
    d.line=IN
    d.run(function() return d.heard('class tools: rows read back other than written') end)
    d.rows.tick(false)
    assert(not d.rows.ready() and d.heard(case[1]..' '..case[2]),table.concat(d.said,' | '))
    -- After a Lua reload too: read back once, nothing asked.
    local r=new(IN)
    for _=1,3 do r.rows.tick(false) end
    r.rows.title(true,true)
    local _,times=table.concat(r.said,'\n'):gsub('class tools: rows read back other than written','')
    assert(not r.rows.ready() and times==1 and #r.asked==0,table.concat(r.said,' | '))
end
-- The first step of a Burst skill that several skills share is Lua's to write: another one there is fine.
spoil={'SBOClass_Burst2','FirstSkillActiveAlias','SBOClass_WaveCast'}
local w=new(IN)
w.run(w.rows.ready)
spoil=nil

-- A refusal that stays or a fault: said once. A gate that stayed shut decides nothing.
for _,line in ipairs({'classes=refused why=id row=SBOClass_HealPulse\n','classes=fault\n'}) do
    local e=new(line)
    e.rows.tick(false)
    e.rows.tick(false)
    assert(not e.rows.ready() and #e.said==1 and e.heard('class tools: rows refused'),table.concat(e.said,' | '))
end
for _,why in ipairs({'busy','net','unread'}) do
    local g=new('classes=refused why='..why..'\n')
    g.rows.tick(false)
    assert(#g.said==0 and not g.rows.ready())
    g.line=IN
    g.rows.tick(false)
    assert(g.rows.ready())
end
print('classes rows_test ok')
