-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/mapmarks/skin.lua: the picture and the words of SBO's icons on SB's map. SB draws them as it draws its own: the
-- native part gives each one SB's type 10 with the tag Shop and the title key KEY..id. SB's icon widget then shows its
-- shop picture, and SB's text table has no words for the key. So after SB's own WB_Map_Icon SetIconType this sets the
-- picture, and after WB_Map_Pointer OnFocus the name and the line under it. Its click runs TrackCustom or UnTrackCustom
-- there, as at SB's own icons: SB plays its sound, and o.follow hears which place it was. An icon with another key is SB's and never
-- touched: SB reuses the widgets and leaves an old key in one whose next icon has none, so the type counts too.
--
-- SB drops a Blueprint nothing references, so the keep (core/keep.lua) holds both classes and the pictures. Every
-- engine call runs in pcall on the game thread. The first error stops this until the next Lua load, with one log line:
-- the icons then keep SB's shop picture. tests/lua/world/mapmarks/skin_test.lua covers it over fakes.
local U=require('core.unreal')
local Keep=require('core.keep')
local Skin={KEY='UI_SBO_Map_',TYPE=10} -- mapmarks.h's kTitle and kType.
local MAP='/Game/Art/UI/Widget/GameMenu/Map/'
local ICON=MAP..'WB_Map_Icon.WB_Map_Icon_C'
local POINTER=MAP..'WB_Map_Pointer.WB_Map_Pointer_C'
local SHOWN,HIDDEN=3,1 -- ESlateVisibility: HitTestInvisible, as SB shows Text_Desc; Collapsed.
local function texture(name)
    return '/Game/Art/UI/Texture/Map/'..(name:find('^Icon_Pin_') and 'Pin/' or '')..name..'.'..name
end
-- o: {log=function(line), picture=function(id) a picture's name or nil, pictures={names}, words=function(id) the name
-- and the line under it, or nil, follow=function(id,on) the player follows that place from now on, or no more}.
function Skin.new(o)
    local hooked,failed,stopped=false,false,false
    local paths={ICON,POINTER}
    for _,name in ipairs(o.pictures) do paths[#paths+1]=texture(name) end
    Keep.want(paths)
    local function fail(e)
        failed=true
        o.log('STOP: '..tostring(e)..'; the map keeps SB\'s pictures until the mod reloads')
    end
    -- The widget and our id, or nil for one of SB's.
    local function ours(ctx,kind)
        local w=U.valid(ctx)
        if not w or tonumber(U.value_of(w[kind]))~=Skin.TYPE then return nil end
        local key=U.text(U.value_of(w.TitleStringKey))
        if type(key)~='string' or key:sub(1,#Skin.KEY)~=Skin.KEY then return nil end
        return w,key:sub(#Skin.KEY+1)
    end
    local function hook(f)
        return function(ctx)
            if failed or stopped then return end
            local ok,e=pcall(f,ctx)
            if not ok then fail(e) end
        end
    end
    local on_icon=hook(function(ctx)
        local w,id=ours(ctx,'IconType')
        local name=w and o.picture(id)
        local picture=name and Keep.get(texture(name))
        if picture then w.MapIcon:SetBrushFromTexture(picture,false) end
    end)
    local on_focus=hook(function(ctx)
        local w,id=ours(ctx,'FocusTargetType')
        if not w then return end
        local name,line=o.words(id)
        if not name then return end
        w.Text_Title:SetText(FText(name))
        w.Text_Desc:SetText(FText(line or ''))
        w.Text_Desc:SetVisibility(line and SHOWN or HIDDEN)
    end)
    local function on_track(on)
        return hook(function(ctx)
            local w,id=ours(ctx,'FocusTargetType')
            if w then o.follow(id,on) end
        end)
    end
    local self={}
    -- Once a Lua load, as soon as the keep holds both classes. Nothing after that.
    function self.tick()
        if hooked or stopped or not Keep.serves(ICON) then return end
        hooked=true
        local ok,e=pcall(function()
            assert(Keep.get(ICON) and Keep.get(POINTER),'the map\'s icon classes are not in memory')
            RegisterHook(ICON..':SetIconType',on_icon)
            RegisterHook(POINTER..':OnFocus',on_focus)
            RegisterHook(POINTER..':TrackCustom',on_track(true))
            RegisterHook(POINTER..':UnTrackCustom',on_track(false))
            o.log('hooks on: WB_Map_Icon_C:SetIconType, WB_Map_Pointer_C:OnFocus, TrackCustom, UnTrackCustom')
        end)
        if not ok then fail(e) end
    end
    function self.stop() stopped=true end
    return self
end
return Skin
