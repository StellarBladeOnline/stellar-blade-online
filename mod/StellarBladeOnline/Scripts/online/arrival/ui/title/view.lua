-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/ui/title/view.lua: draws the title (motion.lua) in one group of the kit. Its letters are pictures: a
-- text that changes its size has each sign drawn anew in each frame. Its opacity is the tint's alpha.
-- load() brings in one picture a call, for the group as the kit has it now: a build of the kit's root after a map
-- change has none. The images hold them, so the engine does not free them. A picture that is not there ends that. The
-- game's name is then plain text.
local Motion=require('online.arrival.ui.title.motion')
local View={}
-- o: kit, group its name, place its place, import(name) a picture's texture, nil when it is too early and false when
-- there is none.
function View.new(o)
    local self={}
    local kit,parts=o.kit,Motion.parts()
    local seen,loaded,failed=nil,0,false -- The view the pictures are in, how many.
    kit.add(o.group,o.place,function(b)
        local v={back={},online={},front={}}
        local function images(list)
            for i,r in ipairs(parts[list]) do
                v[list][i]={o=b.image(0,0,10,10,nil,{R=1,G=1,B=1,A=0}),a=0}
                v[list][i].o.show(false)
            end
        end
        images('back')
        for i in ipairs(parts.online) do
            v.online[i]={o=b.text(1920,1080,'','splash',{R=1,G=1,B=1,A=0},{X=0.5,Y=0.5}),a=0}
        end
        images('front')
        v.plain=b.text(1920,1080,'','splash',{R=1,G=1,B=1,A=1},{X=0.5,Y=0.5},{shadow={3,3,0,0,0,0.6}})
        return v
    end)
    function self.load()
        local v=kit.view(o.group)
        if not v then return end
        if v~=seen then seen,loaded,failed=v,0,false end
        local name=Motion.PICTURES[loaded+1]
        if failed or not name then return end
        local t=o.import(name)
        if t==nil then return end
        for i,r in ipairs(parts.back) do
            if t and r.picture==name then t=v.back[i].o.texture(t) and t end
        end
        loaded,failed=loaded+1,not t
    end
    function self.ready() return seen~=nil and seen==kit.view(o.group) and loaded==#Motion.PICTURES and not failed end
    -- On change only: the kit compares a colour by its table.
    local function tint(w,set,colour,a)
        if w.a==a and w.colour==colour then return end
        w.a,w.colour=a,colour
        set({R=colour.R,G=colour.G,B=colour.B,A=a})
    end
    local function images(views,list)
        for i,r in ipairs(list) do
            local w=views[i]
            w.o.show(r.a>0)
            if r.a>0 then
                w.o.size(r.w,r.h)
                w.o.move(r.x,r.y)
                w.o.turn(r.turn)
                tint(w,w.o.tint,r.colour,r.a)
            end
        end
    end
    -- The title t s after it came. plain: the name as text in its place, or nil. back: its return.
    function self.draw(t,plain,back)
        local v=kit.view(o.group)
        if not v then return end
        v.plain.set(plain or '')
        local at=back and Motion.back or Motion.at
        at(t,parts)
        if plain then
            for _,list in ipairs({parts.back,parts.online,parts.front}) do for _,r in ipairs(list) do r.a=0 end end
        end
        images(v.back,parts.back)
        images(v.front,parts.front)
        for i,r in ipairs(parts.online) do
            local w=v.online[i].o
            w.show(r.a>0)
            if r.a>0 then
                w.set(r.sign)
                w.move(r.x,r.y)
                tint(v.online[i],w.color,Motion.ONLINE,r.a)
            end
        end
    end
    return self
end
return View
