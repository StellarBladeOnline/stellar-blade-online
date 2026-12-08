-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/announcer.lua's run modifiers (A.setMods): compact chips (a plate, an icon and the name) in
-- the right column under the enemy roster. They cover none of the partner card and its status strip
-- (online/partner/hud.lua: x 96-840, y 8-316), the feed, chat and chat pad (online/session: x 96-1896, y 330-1400),
-- the hazard banner (x 1536-2304, y 240-330), the roster (right edge, y 330-830) or EVE's HP (bottom-left). Layout
-- units: the viewport is 3840x2160 slate units. Fake UMG objects record each slot's anchors, alignment, size and
-- position.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local SW,SH=3840,2160

-- Any fake UE object: every unknown method returns another fake object; fields can be set.
local function obj(t)
    return setmetatable(t or {},{__index=function() return function() return obj() end end})
end
local widgets={}
local function widget(name)
    local w=obj({name=name,shown=0,text=''})
    w.SetRenderOpacity=function(self,v) self.shown=v end
    w.SetText=function(self,v) self.text=v end
    w.Font=obj({OutlineSettings=obj()})
    widgets[name]=w
    return w
end
local function slot(w)
    local s=obj()
    s.SetAnchors=function(_,a) w.anchor=a.Minimum end
    s.SetAlignment=function(_,a) w.align=a end
    s.SetSize=function(_,v) w.size=v end
    s.SetPosition=function(_,v) w.pos=v end
    w.Slot=s
    return s
end
local canvas
local env=setmetatable({},{__index=_G})
env._G=env
env.require=require
env.FindFirstOf=function() return obj() end
env.StaticFindObject=function() return obj() end
env.StaticConstructObject=function(_,_,name)
    if name=='RL_Canvas' then
        canvas=obj({AddChildToCanvas=function(_,child) return slot(child) end})
        return canvas
    end
    return widget(name)
end
env.FName=function(s) return s end
env.FText=function(s) return s end
env.ExecuteWithDelay=function() end
env.ExecuteInGameThread=function(fn) fn() end
local A=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/announcer.lua','t',env))()
A.init({log=function() end,try=function(fn,...) local ok,v=pcall(fn,...) if ok then return v end end,
    valid=function(x) return x~=nil end,safe=function(_,fn,...) return pcall(fn,...) end})

A.setMods({{name='Juggernaut Plating',up='Eve deals 20% more damage',down='Enemies have 50% more HP'},
    {name='Glass Cannon',up='Eve deals double damage',down='Eve takes double damage'}})

-- A widget's box on the screen. Text sizes itself: its width is about 0.62 of its size per character.
local function box(w)
    assert(w and rawget(w,'anchor') and rawget(w,'pos'),'not on the canvas: '..tostring(w and w.name))
    local width,height
    if rawget(w,'size') then width,height=w.size.X,w.size.Y
    else width,height=#tostring(w.text)*w.Font.Size*0.62,w.Font.Size end
    local al=rawget(w,'align') or {X=0,Y=0}
    local x=w.anchor.X*SW+w.pos.X-al.X*width
    local y=w.anchor.Y*SH+w.pos.Y-al.Y*height
    return {x,y,x+width,y+height}
end
local function overlaps(a,b) return a[1]<b[3] and b[1]<a[3] and a[2]<b[4] and b[2]<a[4] end
local KEEP_CLEAR={
    {'partner card and status strip',{96,8,840,316}},
    {'feed, chat and chat pad',{96,330,1896,1400}},
    {'hazard banner',{1536,240,2304,330}},
    {'enemy roster',{2800,330,SW,830}},
    {"EVE's HP",{0,1700,1400,SH}},
    {'wave counter',{1400,2000,2440,SH}},
}
for i=1,2 do
    local parts={plate=widgets['RL_ModPlate'..i],icon=widgets['RL_ModIcon'..i],name=widgets['RL_ModName'..i]}
    for what,w in pairs(parts) do
        assert(w,'chip '..i..' has no '..what)
        assert(w.shown==1,'chip '..i..': its '..what..' is not shown')
        local b=box(w)
        assert(b[1]>=0 and b[2]>=0 and b[3]<=SW and b[4]<=SH,'chip '..i..': its '..what..' leaves the screen')
        for _,k in ipairs(KEEP_CLEAR) do
            assert(not overlaps(b,k[2]),string.format('chip %d: its %s (%.0f,%.0f-%.0f,%.0f) covers the %s',i,what,
                b[1],b[2],b[3],b[4],k[1]))
        end
        if what~='plate' then
            local p=box(parts.plate)
            assert(b[1]>=p[1] and b[2]>=p[2] and b[3]<=p[3] and b[4]<=p[4],'chip '..i..': its '..what..' sticks out of its plate')
        end
    end
    assert(rawget(widgets,'RL_ModUp'..i)==nil and widgets['RL_ModDown'..i]==nil,'chip '..i..' still has the up and down lines')
end
assert(widgets.RL_ModName1.text=='JUGGERNAUT PLATING','chip 1 shows '..tostring(widgets.RL_ModName1.text))
assert(not overlaps(box(widgets.RL_ModPlate1),box(widgets.RL_ModPlate2)),'the two chips overlap')

-- Clearing hides every part of both chips. So does A.hide.
A.setMods({})
for i=1,2 do
    for _,k in ipairs({'RL_ModPlate','RL_ModIcon','RL_ModName'}) do assert(widgets[k..i].shown==0,k..i..' still shown') end
end
A.setMods({{name='Glass Cannon',up='u',down='d'}})
A.hide()
assert(widgets.RL_ModPlate1.shown==0,'A.hide left the plate on screen')
print('online.modes.sp.legacy.mod_chips_test ok')
