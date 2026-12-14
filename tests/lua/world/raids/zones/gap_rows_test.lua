-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of fight.classes' tests of its rows (tests/lua/fight/classes/rows/list_test.lua and rows_test.lua).
-- world/raids/zones/gap_rows.lua against native/src/world/raids/gap_rows.h: name and ID of each row, then the field,
-- kind and value of each patch, in order. gap.lua's two gaps name these rows, each with three different Flags. Then the
-- ask: at the title on the coop save files only, once, with EffectTable only, at its turn or after 5 s.
-- ready() is true once the rows are in and read back as written, by the next Lua load too. Fakes with neutral names
-- stand in for UE4SS's globals.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
package.loaded['core.player']={her=function() return nil end} -- At the title: no EVE.
EFindName={FNAME_Find=0}
function FName(text) return {text=text} end
local Rows=require('world.raids.zones.gap_rows')
local Gap=require('world.raids.zones.gap')
local f=assert(io.open('native/src/world/raids/gap_rows.h'))
local src=f:read('a')
f:close()

local patches={}
local block=assert(src:match('constexpr Patch kRaidgapPatches%[%] = {\n(.-)\n};'))
for kind,number,text,field in block:gmatch('{0x%x+, Kind::(%w+), ([^,]+),%s*(.-)},%s*// ([%w_]+)') do
    patches[#patches+1]={kind=kind,field=field,value=text=='nullptr' and tonumber((number:gsub('f$',''))) or text:sub(2,-2)}
end
local _,written=block:gsub('Kind::','')
assert(#patches==written and written>0,#patches..' patches read of '..written)
local KINDS={f='f32',e='u8',n='name'}
local n,used,flags=0,0,{}
for name,id,first,count in assert(src:match('constexpr Row kRaidgapRecipe%[%] = {\n(.-)\n};'))
    :gmatch('{Table::effect, "([%w_]+)", "[%w_]+", (%d+)u, (%d+), (%d+)}') do
    n=n+1
    local r=assert(Rows.LIST[n],'Lua lacks '..name)
    assert(r[1]=='EffectTable' and r[2]==name and r[3]==tonumber(id),name)
    assert(#r[4]==tonumber(count),name..': '..#r[4]..' checks, '..count..' patches')
    for i,c in ipairs(r[4]) do
        local p=patches[tonumber(first)+i]
        used=used+1
        assert(c[1]==p.field and KINDS[c[2]]==p.kind and c[3]==p.value and c[4]==true,name..': '..c[1])
        if c[1]=='Flag' then flags[r[3]]=c[3] end
    end
end
assert(n==6 and #Rows.LIST==n and used==#patches,n..' rows, '..used..' patches')
-- gap.lua's two gaps are these rows: one stat each, three different Flags in a gap.
for g,ids in ipairs({Gap.ONE,Gap.FAR}) do
    local seen={}
    assert(#ids==3)
    for i,id in ipairs(ids) do
        assert(id==9103000+(g-1)*3+i and flags[id] and not seen[flags[id]],id)
        seen[flags[id]]=true
    end
end

-- The table: FindRow gives the row as written, but for the field spoil names.
local by_name,spoil={},nil
for _,r in ipairs(Rows.ROWS) do by_name[r.name]=r end
local effects={type=function() return 'UObject' end,IsValid=function() return true end,
    GetAddress=function() return 0x5b000 end,IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
    FindRow=function(_,name)
        local r=by_name[name]
        if not r then return nil end
        local out={ID=r.id}
        for _,c in ipairs(r.checks) do out[c[1]]=c[3] end
        if spoil and spoil[1]==name then out[spoil[2]]=spoil[3] end
        return out
    end}
local classes={}
function StaticFindObject(path)
    if path:find('^/Script/') then
        classes[path]=classes[path] or {path=path,IsValid=function() return true end,type=function() return 'UObject' end}
        return classes[path]
    end
    return path:match('%.(%w+)$')=='EffectTable' and effects or nil
end
local IN='raidgap=rows added=6/6 char=0/0 skills=0/0 stance=0/0\n'
local function new(line,early)
    local t={said={},asked={},line=line}
    t.rows=Rows.new({log=function(m) t.said[#t.said+1]=m end,status=function() return t.line end,
        ask=function(l) t.asked[#t.asked+1]=l return true,'asked' end,turn=function() return not early end})
    function t.heard(words) return table.concat(t.said,'\n'):find(words,1,true)~=nil end
    function t.run(done) -- Passes until done() or 5 s.
        local t0=os.clock()
        while not done() and os.clock()-t0<5 do t.rows.tick(false) end
        assert(done(),table.concat(t.said,' | '))
    end
    return t
end
-- Only at the title, only on the coop save files. Then once, with the one table.
local a=new('raidgap=off\n')
a.rows.tick(false)
a.rows.title(false,true)
a.rows.title(true,false)
assert(#a.asked==0 and not a.rows.ready())
a.rows.title(true,true)
assert(#a.asked==1 and a.asked[1]=='raidgap rows EffectTable=0x5b000',tostring(a.asked[1]))
a.line=IN
a.run(a.rows.ready)
a.rows.title(true,true)
assert(#a.asked==1,'once a game run')
a.rows.tick(true) -- sbo off: the rows stay for the game run.
a.rows.tick(true)
assert(a.rows.ready() and #a.asked==1)
-- Before its turn: nothing asked for 5 s of one visit of the title, then asked all the same.
local early,clock,now=new('raidgap=off\n',true),os.clock,100
os.clock=function() return now end
early.rows.title(true,true); now=104; early.rows.title(true,true)
early.rows.title(false,true); now=106; early.rows.title(true,true); now=110.9; early.rows.title(true,true)
assert(#early.asked==0,'asked before its turn')
now=111; early.rows.title(true,true)
assert(#early.asked==1)
os.clock=clock
-- A Lua reload: the line reads rows already. Nothing is asked again.
local b=new(IN)
b.rows.tick(false)
b.rows.title(true,true)
assert(b.rows.ready() and #b.asked==0)
-- sbo off while the answer is awaited, then on again: the next title asks again.
local c=new('raidgap=off\n')
c.rows.title(true,true)
c.rows.tick(true)
c.rows.tick(false)
assert(not c.rows.ready())
c.rows.title(true,true)
assert(#c.asked==2)
-- A row that reads back other than written: no gap rule this game run.
for _,case in ipairs({{'SBORaid_Melee1','Flag','TestBuff'},{'SBORaid_Take2','CalculationValue',-50}}) do
    spoil=case
    local d=new(IN)
    for _=1,3 do d.rows.tick(false) end
    local _,times=table.concat(d.said,'\n'):gsub('rows read back other than written','')
    assert(not d.rows.ready() and times==1 and d.heard(case[1]..' '..case[2]),table.concat(d.said,' | '))
end
spoil=nil
-- A refusal that stays or a fault: said once. A gate that stayed shut decides nothing.
for _,line in ipairs({'raidgap=refused why=id row=SBORaid_Take1\n','raidgap=fault\n'}) do
    local e=new(line)
    e.rows.tick(false)
    e.rows.tick(false)
    assert(not e.rows.ready() and #e.said==1 and e.heard('raid gap: rows refused'),table.concat(e.said,' | '))
end
for _,why in ipairs({'busy','net','unread'}) do
    local g=new('raidgap=refused why='..why..'\n')
    g.rows.tick(false)
    assert(#g.said==0 and not g.rows.ready())
    g.line=IN
    g.rows.tick(false)
    assert(g.rows.ready())
end
print('raids gap_rows_test ok')
