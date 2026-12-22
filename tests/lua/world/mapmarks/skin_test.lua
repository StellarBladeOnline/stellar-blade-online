-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/mapmarks/skin.lua over fake widgets: no hook before the keep serves the classes, then both once; our icons get
-- their picture and words, SB's own are never touched (another key, or an old key of ours in a widget with another
-- type), a click on ours tells which place it was, the first error stops it with one log line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local ICON='/Game/Art/UI/Widget/GameMenu/Map/WB_Map_Icon.WB_Map_Icon_C'
local POINTER='/Game/Art/UI/Widget/GameMenu/Map/WB_Map_Pointer.WB_Map_Pointer_C'
local serves,wanted=false,{}
package.loaded['core.keep']={want=function(p) for _,x in ipairs(p) do wanted[x]=true end end,
    serves=function(p) return serves and wanted[p]==true end,get=function(p) return serves and wanted[p] and p or nil end}
local hooks,logs,follows={},{},{}
RegisterHook=function(path,f) assert(not hooks[path],'hooked twice') hooks[path]=f end
FText=function(s) return s end
local function object(t)
    t.type=function() return 'UObject' end
    t.IsValid=function() return true end
    return t
end
local Skin=require('world.mapmarks.skin')
local function new()
    return Skin.new({log=function(l) logs[#logs+1]=l end,pictures={'Icon_Pin_Star','Icon_Map_Shop'},
        picture=function(id) return ({aria='Icon_Pin_Star',vending='Icon_Map_Shop'})[id] end,
        follow=function(id,on) follows[#follows+1]=id..'='..tostring(on) end,
        words=function(id) if id=='aria' then return 'Lieutenant Aria','Train' elseif id=='vending' then return 'Shop' end end})
end
local function icon(kind,key)
    local w=object({IconType=kind,TitleStringKey=key})
    w.MapIcon={SetBrushFromTexture=function(_,t,size) assert(size==false) w.picture=t end}
    return w
end
local function pointer(kind,key)
    local w=object({FocusTargetType=kind,TitleStringKey=key})
    w.Text_Title={SetText=function(_,t) w.title=t end}
    w.Text_Desc={SetText=function(_,t) w.line=t end,SetVisibility=function(_,v) w.seen=v end}
    return w
end
local s=new()
s.tick()
assert(next(hooks)==nil and #logs==0,'nothing before the keep')
serves=true
s.tick() s.tick()
local on_icon,on_focus=hooks[ICON..':SetIconType'],hooks[POINTER..':OnFocus']
assert(on_icon and on_focus and #logs==1)
local w=icon(10,'UI_SBO_Map_aria') on_icon(w)
assert(w.picture=='/Game/Art/UI/Texture/Map/Pin/Icon_Pin_Star.Icon_Pin_Star',w.picture)
w=icon(10,'UI_SBO_Map_vending') on_icon(w)
assert(w.picture=='/Game/Art/UI/Texture/Map/Icon_Map_Shop.Icon_Map_Shop',w.picture)
for _,theirs in ipairs({icon(10,'UI_Map_Shop'),icon(5,'UI_SBO_Map_aria'),icon(10,'UI_SBO_Map_nobody')}) do
    on_icon(theirs) assert(theirs.picture==nil)
end
w=pointer(10,'UI_SBO_Map_aria') on_focus(w)
assert(w.title=='Lieutenant Aria' and w.line=='Train' and w.seen==3)
w=pointer(10,'UI_SBO_Map_vending') on_focus(w)
assert(w.title=='Shop' and w.line=='' and w.seen==1)
w=pointer(4,'UI_SBO_Map_aria') on_focus(w) assert(w.title==nil)
-- a click: on, then off; SB's own icons are SB's
local on,off=hooks[POINTER..':TrackCustom'],hooks[POINTER..':UnTrackCustom']
on(pointer(10,'UI_SBO_Map_aria')) off(pointer(10,'UI_SBO_Map_aria')) on(pointer(13,'')) on(pointer(10,'UI_Map_Shop'))
assert(table.concat(follows,' ')=='aria=true aria=false',table.concat(follows,' '))
-- an error: one line, nothing after it
w=object({IconType=10,TitleStringKey='UI_SBO_Map_aria'}) on_icon(w)
assert(#logs==2 and logs[2]:find('^STOP')) on_icon(w)
w=icon(10,'UI_SBO_Map_aria') on_icon(w) assert(w.picture==nil and #logs==2)
-- sbo off before the first tick: no hook
hooks={} s=new() s.stop() s.tick() assert(next(hooks)==nil)
print('mapmarks_skin_test ok')
