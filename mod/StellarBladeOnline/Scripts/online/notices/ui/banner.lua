-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/ui/banner.lua: the announcement banner on the Uplink kit (ui/kit/kit.lua), drawn as SB draws its own
-- notices. Nothing is boxed. Read in the widget exports of build 26123051's paks:
-- - the place: SB's notice column at the top centre (WB_MainHUD_Master's Overlay_Noti_TopCenter1 and 2, where its
--   quest and task notices show), above the quest notice's text (its top at about 460), so the two never overlap;
-- - under it SB's soft HUD shade at 0.4 (WB_MainHUD_SystemNoticeSlot's MoreShadow: HUD_MoreShadow, the kit's
--   more_shadow), then a flat white bar at half alpha 6 high (WB_Common_Toast_Message's bar_bottom);
-- - the level word in SB's Bold font, in the level's colour (LEVELS), over the text in Bold, white
--   (WB_MainHUD_NotiQuest's TextTitle in Bold 32 over TextBlock_QuestTitle in Bold 38: the kit's nearest styles, hint
--   and name);
-- - a black shadow under both: SB's quest notice texts have a black outline (size 2, alpha 0.8) the kit cannot set.
-- It never takes the mouse or the input. A wrapped second line starts at the block's left: the kit centres the block.
local Banner={GROUP='notices_banner'}
-- The head colour of each level, as SB's widgets store them (linear): warn the orange of its quest notice's head
-- (WB_MainHUD_NotiQuest's TextTitle, DD8B37), urgent the red of its toast message (WB_Common_Toast_Message's text_title
-- and icon, D95043). info, or a level unknown here: the kit's text white (ECECEC, the colour of the quest notice's key
-- labels).
Banner.LEVELS={warn={R=0.723055,G=0.258183,B=0.038204,A=1},urgent={R=0.693872,G=0.08022,B=0.056128,A=1}}
local X,SHADE_Y,BAR_Y,HEAD_Y,TEXT_Y=1920,150,196,222,270
local SHADE_W,SHADE_H,BAR_W,WRAP=2800,300,1200,2400
local SHADOW={2,2,0,0,0,0.8} -- Offset and linear colour: the outline's size and colour.

-- o: kit (ui/kit/kit.lua's), theme (the kit's THEME).
function Banner.new(o)
    local kit,theme=o.kit,o.theme
    local self={}
    kit.add(Banner.GROUP,{x=0,y=0,w=3840,h=2160,fixed=true},function(b)
        b.image(X-SHADE_W/2,SHADE_Y,SHADE_W,SHADE_H,'more_shadow',{R=1,G=1,B=1,A=0.4})
        b.image(X-BAR_W/2,BAR_Y,BAR_W,6,nil,{R=1,G=1,B=1,A=0.5})
        return {head=b.text(X,HEAD_Y,'','hint',theme.text,{X=0.5,Y=0},{shadow=SHADOW}),
            text=b.text(X,TEXT_Y,'','name',theme.white,{X=0.5,Y=0},{shadow=SHADOW,wrap=WRAP})}
    end)
    -- The banner's view while the kit's root is up, else nil (a map load, photo mode, a rebuild under way).
    function self.up() return kit.view(Banner.GROUP) end
    -- Its words: head, text and level ('info', 'warn' or 'urgent').
    function self.put(head,text,level)
        local v=kit.view(Banner.GROUP)
        if not v then return end
        v.head.set(head)
        v.head.color(Banner.LEVELS[level] or theme.text)
        v.text.set(text)
    end
    function self.show(now) kit.show(Banner.GROUP,true,now) end -- With the open tween from now.
    function self.hide() kit.show(Banner.GROUP,false) end
    return self
end
return Banner
