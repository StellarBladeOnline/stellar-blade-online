-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A class skill is its own class's alone: each has one class, the wheel of a class asks no row of another one, no other
-- class opens it or buys a step of it, no progress file gives it to another. Second wind is the Vitalist's: it stands on
-- no Burst button and no wheel, so sbo class burst cannot give it away either. wiring_test.lua checks the same through
-- main.lua.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Nodes=require('fight.classes.progress.skill_nodes')
local Store=require('fight.classes.progress.store')
local owner={}
for _,c in ipairs(Classes.LIST) do
    for _,id in ipairs(Skills.list(c.id)) do
        assert(not owner[id],id..' is a skill of two classes')
        owner[id]=c.id
    end
end
local rows={} -- By row: the class whose tool asks it.
for _,c in ipairs(Classes.LIST) do
    for _,t in ipairs(c.tools) do
        assert(owner[t.id]==c.id,t.id)
        for _,r in ipairs(type(t.row)=='table' and t.row or {t.row}) do rows[r]=c.id end
    end
end
for id in pairs(Nodes) do assert(owner[id],id..' has no class') end
assert(owner.second_wind=='vitalist' and rows[9101002]==nil)
for class,list in pairs(Skills.OF) do
    for _,id in ipairs(list) do assert(id~='second_wind',class) end
end
-- the store: a class with all the XP it wants and tier 6 opens and improves its own skills alone
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
for _,c in ipairs(Classes.LIST) do
    local file=HEAD..c.id..' earned=900000 xp=900000\n'
    local store=Store.new({save=function() return 'a' end,read=function() return file end,
        write=function(_,text) file=text return true end,keep=function() return true end,tier=function() return 6 end,
        day=function() return '2026-12-14' end,clock=os.clock,say=function() end,log=function() end})
    for id,own in pairs(owner) do
        local before=file
        local ok,why=store.buy(c.id,id)
        if own==c.id then assert(ok or why=='open',id) assert(store.buy(c.id,id,1),id)
        else
            assert(ok==false and why=='class' and file==before,c.id..' opened '..id)
            ok,why=store.buy(c.id,id,1)
            assert(ok==false and why=='class' and file==before,c.id..' improved '..id)
            local steps='0'..('.0'):rep(#Nodes[id].nodes-1)
            assert(Store.parse(HEAD..own..' earned=1 xp=1 '..id..'='..steps..'\n'),id)
            assert(not Store.parse(HEAD..c.id..' earned=1 xp=1 '..id..'='..steps..'\n'),c.id..' '..id)
        end
    end
end
-- the wheel: every skill of every class open, each number of a slot
local class,asks=nil,{}
local use=require('fight.classes.tools.use').new({state=function() return class,nil,'a' end,
    bought=function() return {} end,
    cooldown=require('fight.classes.tools.cooldown').new({clock=os.clock,paused=function() return false end}),
    rows=function() return true end,barred=function() end,target=function() return 1,'pc' end,
    enemy=function() return true end,locked=function() return false end,tier=function() return 0 end,
    linked=function() return false end,apply=function(_,_,row) asks[#asks+1]=row end,log=function() end})
for _,c in ipairs(Classes.LIST) do
    class,asks=c.id,{}
    for i=1,6 do use.ready(); use.use(i) end
    assert(#asks==#c.tools,c.id)
    for _,r in ipairs(asks) do assert(rows[r]==c.id,c.id..' asked '..r) end
end
print('classes own_test ok')
