-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/announcer.lua's run modifiers (A.setMods): chips (a plate, an icon, the name and two short
-- lines: the modifier's upShort and downShort) in the right column under the enemy roster. The full up and down text
-- is the roll splash's. Every modifier of online/modes/sp/legacy/generated.lua has both short lines and fits its plate.
-- The plate stays narrow. They cover none of the partner card and its status strip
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

A.setMods({{name='Juggernaut Plating',up='Eve deals 20% more damage',down='Enemies have 50% more HP',
    upShort='Damage +20%',downShort='Enemy HP +50%'},
    {name='Glass Cannon',up='Eve deals double damage',down='Eve takes double damage',upShort='Damage x2',
    downShort='Damage taken x2'},
    -- The three upgrade cards of a run.
    {name='Monk',up='u',down='d'},{name='Quickdraw',up='u',down='d'},{name='Bullet Hell',up='u',down='d'}})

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
    -- SB's own skill point gauge ('12 SP', a bar, '58%') that shows after a kill; seen in game 2026-12-08.
    {"game's skill point gauge",{3280,980,3760,1060}},
}
for i=1,5 do
    local parts={plate=widgets['RL_ModPlate'..i],icon=widgets['RL_ModIcon'..i],name=widgets['RL_ModName'..i],
        up=widgets['RL_ModUp'..i],down=widgets['RL_ModDown'..i]}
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
    local n,u,d=box(parts.name),box(parts.up),box(parts.down)
    assert(n[4]<=u[2] and u[4]<=d[2],'chip '..i..': its name, upside and downside lines overlap')
end
assert(widgets.RL_ModName1.text=='JUGGERNAUT PLATING','chip 1 shows '..tostring(widgets.RL_ModName1.text))
assert(widgets.RL_ModUp1.text=='+ Damage +20%','chip 1 upside: '..tostring(widgets.RL_ModUp1.text))
assert(widgets.RL_ModDown2.text=='- Damage taken x2','chip 2 downside: '..tostring(widgets.RL_ModDown2.text))
-- A chip is a short card, not the splash: at most 480 wide.
assert(widgets.RL_ModPlate1.size.X<=480,'the chip plate is '..widgets.RL_ModPlate1.size.X..' wide')

-- Every modifier SP can roll fits its plate, in either chip.
local G=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/generated.lua','t',{}))()
assert(#G.MODS>0,'generated.lua has no modifiers')
for _,d in ipairs(G.MODS) do
    for _,k in ipairs({'upShort','downShort'}) do
        assert(type(d[k])=='string' and #d[k]>0 and #d[k]<=24,d.name..': its '..k..' is missing or over 24 characters')
    end
    A.setMods({d,d,d,d,d})
    for i=1,5 do
        local p=box(widgets['RL_ModPlate'..i])
        for _,k in ipairs({'RL_ModName','RL_ModUp','RL_ModDown'}) do
            local b=box(widgets[k..i])
            assert(b[1]>=p[1] and b[3]<=p[3],string.format('%s: its %s line (%.0f wide) sticks out of plate %d',
                d.name,k,b[3]-b[1],i))
        end
    end
end
for i=1,4 do
    assert(not overlaps(box(widgets['RL_ModPlate'..i]),box(widgets['RL_ModPlate'..i+1])),'chips '..i..' and '..i+1 ..' overlap')
end

-- Clearing hides every part of the chips. So does A.hide.
A.setMods({})
for i=1,5 do
    for _,k in ipairs({'RL_ModPlate','RL_ModIcon','RL_ModName','RL_ModUp','RL_ModDown'}) do
        assert(widgets[k..i].shown==0,k..i..' still shown')
    end
end
A.setMods({{name='Glass Cannon',up='u',down='d'}})
A.hide()
assert(widgets.RL_ModPlate1.shown==0,'A.hide left the plate on screen')
assert(widgets.RL_ModUp1.shown==0 and widgets.RL_ModDown1.shown==0,'A.hide left the upside or downside on screen')
print('online.modes.sp.legacy.mod_chips_test ok')
