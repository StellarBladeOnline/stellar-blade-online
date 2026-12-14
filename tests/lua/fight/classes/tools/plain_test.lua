-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- With no node taken each tool is the one that passed the game test of 14 December 2026 (6b891ef76). Plain below is
-- that tool in one place: one row from classes.lua, one cooldown, 1 s between two tools. use.lua and cooldown.lua run
-- beside it through the same 40,000 random steps: uses, passes, late passes, pauses, enemies, locks, tiers, classes,
-- saves, sbo class ready. Every answer, row, log line and second must be the same.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Classes=require('fight.classes.classes')
local g
local function Plain(o)
    local self={}
    local ready,runs,gap,last,save={},{},0,o.clock(),nil
    local function seen()
        if g.key~=save then
            if save then ready,runs,gap={},{},0 end
            save=g.key
        end
    end
    function self.tick()
        local by=math.min(o.clock()-last,1)
        last=o.clock()
        if next(ready)==nil or o.paused() then return end
        for _,list in ipairs({ready,runs}) do
            for id,s in pairs(list) do list[id]=s>by and s-by or nil end
        end
        gap=math.max(0,gap-by)
    end
    function self.ready() ready,runs,gap={},{},0 return true end
    function self.left(id) seen() return math.max(ready[id] or 0,gap),runs[id] or 0 end
    function self.cooling()
        seen()
        local top=0
        for _,s in pairs(ready) do top=math.max(top,s) end
        return top>0 and top or nil
    end
    function self.use(i)
        seen()
        local tool=Classes.BY[g.id].tools[i]
        if not tool then return false,'class' end
        local left=self.left(tool.id)
        if left>0 then return false,'wait',math.ceil(left) end
        if tool.near and not o.enemy(tool.near) then return false,'enemy' end
        local band=g.tier>=5 and 3 or g.tier>=3 and 2 or 1
        local row,active=tool.lock and o.locked(tool.near) and tool.lock or tool.row,tool.active
        if type(row)=='table' then row,active=row[band],active[band] end
        o.apply(1,2,row)
        ready[tool.id],runs[tool.id],gap=tool.cooldown,active>0 and active or nil,1
        o.log(tool.id..': row '..row..' asked, band '..('abc'):sub(band,band))
        return true
    end
    return self
end
-- One side's own records over the shared g.
local function side(new)
    local out={}
    local o={state=function() return g.id,nil,g.key end,clock=function() return g.now end,
        paused=function() out[#out+1]='paused?' return g.paused end,rows=function() return true end,
        barred=function() end,target=function() return 2,1 end,enemy=function(m) return g.enemy<=m end,
        locked=function(m) return g.lock<=m end,tier=function() return g.tier end,linked=function() return false end,
        apply=function(pc,guid,row) out[#out+1]=pc..' '..guid..' '..row end,log=function(m) out[#out+1]=m end,
        taken=function() return g.taken end}
    return new(o),out
end
math.randomseed(20261214)
local R=math.random
for _,taken in ipairs({false,{0,0,0}}) do
    g={now=0,id='vitalist',key='a',tier=0,enemy=5,lock=99,taken=taken or nil}
    local was,a=side(Plain)
    local is,b=side(function(o)
        o.cooldown=require('fight.classes.tools.cooldown').new(o)
        return require('fight.classes.tools.use').new(o)
    end)
    local uses,refused=0,{}
    local function same(...)
        local x,y=table.pack(was[...](select(2,...))),table.pack(is[...](select(2,...)))
        for i=1,(...)=='left' and 2 or 3 do -- left's third answer, the charges held, is new.
            assert(x[i]==y[i],table.concat({...},' ')..': '..tostring(x[i])..', now '..tostring(y[i]))
        end
        return x[1],x[2]
    end
    for step=1,20000 do
        local what=R(100)
        if what<=20 then
            local ok,why=same('use',R(3))
            if ok then uses=uses+1 else refused[why]=true end
        elseif what<=90 then
            for _=1,R(12) do
                g.now=g.now+(R(40)==1 and 30 or R(20,30)/100)
                was.tick() is.tick()
            end
        elseif what<=92 then g.paused=not g.paused
        elseif what<=94 then g.enemy,g.lock=R(1,45),R(1,60)
        elseif what<=96 then g.tier=R(0,6)
        elseif what==97 then g.key=({'a','b'})[R(2)]
        elseif what==98 then same('ready')
        elseif not same('cooling') then g.id=Classes.LIST[R(8)].id end
        same('cooling')
        for _,t in ipairs(Classes.BY[g.id].tools) do -- No charge but the one: 1 ready, 0 not.
            local left=same('left',t.id)
            local _,_,held=is.left(t.id)
            assert(held==1 or held==0 and left>0,t.id)
        end
        assert(#a==#b,'step '..step..': '..tostring(b[#b]))
        for i=#a,1,-1 do assert(a[i]==b[i],a[i]..', now '..tostring(b[i])) a[i],b[i]=nil,nil end
    end
    assert(uses>500 and refused.wait and refused.enemy and refused.class,uses)
end
print('classes plain_test ok')
