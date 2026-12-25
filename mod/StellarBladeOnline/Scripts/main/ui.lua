-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The UI on the Uplink kit, with the Steam link only: the kit, the guide, the menu, each module's groups between.
return function(M)
local print,log=M.print,M.log
-- The chat's box and feed (online/session/chat.lua's view), the partner HUD (online/partner/hud.lua's), Night
-- Operation's card and result panel (online/modes/nightop/run.lua's), score attack's card, board and result panel
-- (online/modes/scoreattack/ui/board.lua), the fishing tournament's corner board and result panel
-- (online/modes/fishing/ui/board.lua), the photo hunt's card and result panel (online/modes/photohunt/ui/board.lua),
-- the code box (online/session/join.lua), the SBO menu (ui/kit/hub.lua), the host's question
-- (online/session/join.lua) and the coop saves' question (online/saves/saves.lua) on the Uplink kit (ui/kit/kit.lua),
-- with the Steam link only: its root is built in a world or on the title screen, after one lookup a 250 ms tick. The
-- feed and the HUDs first: the menu draws over them, the questions over all.
-- Each module's groups are its build steps (main/loader.lua's build), run here at their old places.
if M.settings then
    local Ui=require('ui.kit.kit')
    M.kit=Ui.kit({log=M.ui_log,store=M.link.store('sbo-ui.txt'),scale=M.settings.ui_scale,sounds=M.settings.ui_sounds,
        uidev=M.link.uidev,held=M.link.menu_held})
    require('main.loader').build(M,'online.session','box',Ui)
    require('main.loader').build(M,'online.partner','hud',Ui)
    require('main.loader').build(M,'online.modes.nightop','hud',Ui)
    require('main.loader').build(M,'online.modes.scoreattack','hud',Ui)
    require('main.loader').build(M,'online.modes.fishing','hud',Ui)
    require('main.loader').build(M,'online.modes.photohunt','hud',Ui)
    require('main.loader').build(M,'online.modes.race','hud',Ui)
    require('main.loader').build(M,'world.maps.matrix13','hud',Ui)
    require('main.loader').build(M,'online.tour','hud',Ui) -- Lily's guide: the first hour's objective line.
    require('main.loader').build(M,'online.session','code_box',Ui)
    -- The first-launch guide (ui/kit/guide.lua): the menu's Guide row and sbo guide open it; in front of the coop
    -- saves' question, it takes the question's keys, pad, clicks and loops first (front), and the question waits for
    -- it. It never opens over another coop panel (busy).
    M.guide=require('ui.kit.guide').new({kit=M.kit,link=M.link,settings=M.settings,theme=Ui.THEME,log=log,
        folder=M.folder,
        busy=function()
            return M.menu.is_open() or M.box.is_open() or M.code_box.is_open() or M.approval.is_open()
                or M.saves_ui.is_open() or M.open_screen()~=nil
        end})
    require('main.loader').build(M,'online.session','sessions',Ui)
    -- The pages of these export names that a module set.
    local function exported(names)
        local list={}
        for _,name in ipairs(names) do if type(M[name])=='table' then list[#list+1]=M[name] end end
        return list
    end
    -- The modules' TEST TOOLS pages, read at each draw: an off module's stub gives no title, so no row. The SBO menu
    -- and the pause menu's Online page (main/input.lua) list the same.
    function M.menu_pages() return exported({'eve_page','devmenu_page','viewer_page'}) end
    -- The SBO menu's actions (ui/kit/menu.lua): a setting written, a row run in place or once the menu closed, a key
    -- taken. While the Coop sessions are off, Find a session's open refuses: the log says why.
    local actions=require('ui.kit.menu').new({kit=M.kit,link=M.link,settings=M.settings,look=M.look,online=M.online,
        puppet=require('main.loader').view(M,'puppet'),run=M.run,log=log,
        chat=require('main.loader').view(M,'box'),code=require('main.loader').view(M,'code_box'),guide=M.guide,
        sessions=setmetatable({open=function(...)
            if M.off_modules['online.session'] then return false,'Coop sessions are off until the mod reloads' end
            return M.sessions.open(...)
        end},{__index=require('main.loader').view(M,'sessions')})})
    -- The SBO menu's body (ui/kit/hub_view.lua) and its three sets of rows
    -- (ui/kit/rows.lua): main for the Online, Shop, Modes and Help tabs, list and side for the Settings tab.
    local HubView,Rows=require('ui.kit.hub_view'),require('ui.kit.rows')
    HubView.body{kit=M.kit,theme=Ui.THEME}
    local parts=require('ui.kit.parts').new(M.kit,log,'hub')
    local function rows(slots,layout)
        return Rows.new{kit=M.kit,parts=parts,group=HubView.BODY,slots=slots,layout=layout}
    end
    local main=rows('rows',{x=160,y=300,w=1640,count=11})
    local side=rows('side',{x=600,y=300,w=1450,count=11})
    local list=rows('list',{x=160,y=300,w=400,count=11})
    local function guide_words()
        return require('ui.text.guide').pick(M.kit and M.kit.language(),M.settings and M.settings.ui_language)
    end
    local function close() M.menu.close() end
    local function sound(name) M.kit.sound(name) end -- Menu sounds off: the kit plays none.
    local function booth() return M.booth.near(require('core.where').me()) end
    local online=require('ui.kit.hub_online').new({rows=main,link=M.link,words=M.words,ctx=M.online_ctx,
        actions=actions,chat=require('main.loader').view(M,'box'),booth=booth,
        lobby_menu={shown=M.sbo.in_lobby,open=function()
            local ok,why=M.lobby.open('menu')
            if ok then M.sbo.to_menu() else M.report(false,why) end
        end},
        -- The Closet row (closet/wiring.lua's closet_open, read at call time): an off closet's stub answers nil.
        closet_shown=function() return M.closet_open.shown()==true end,
        closet=function() return M.closet_open.open() end,
        close=close,sound=sound,log=log,mouse_wheel=function() return M.mouse_wheel and M.mouse_wheel() end})
    local settings=require('ui.kit.hub_settings').new({rows=side,list=list,words=M.words,guide_words=guide_words,
        ctx=M.online_ctx,actions=actions,sound=sound,log=log})
    local help=require('ui.kit.hub_help').new({rows=main,words=M.words,guide_words=guide_words,actions=actions,
        pages=M.menu_pages,close=close,sound=sound,version=M.VERSION,log=log})
    -- The Modes tab (ui/kit/hub_help.lua, plain): the modules' MODES pages, read at each draw. An off module's stub
    -- gives no title, so no row; with no titled page no tab. Survival Protocol's, the world tiers' and the raid bosses'
    -- have no title without SP's SBO mode, Lily's none off a save of ours, the classes' none off a coop save
    -- (the class tree's none without a class either), Difficulty's none in Online.
    local modes=require('ui.kit.hub_help').new({id='modes',plain=true,rows=main,words=M.words,
        pages=function() return exported({'tour_page','classes_page','class_tree_page','sp_page','tiers_page',
            'escalation_page','raid_page','adam_page'}) end,
        close=close,sound=sound,log=log})
    -- The Shop tab's rows: the team shop and Night Operation's shop, an off module's left out (its stub opens nothing).
    -- An open is read at call time and runs in pcall: a throw is a refusal, logged once per shop.
    function M.shops()
        local list={}
        for _,s in ipairs({{'team','world.teamshop','teamshop'},{'night','online.modes.nightop','nightop_shop'}}) do
            local id,mod,field=s[1],s[2],s[3]
            if not M.off_modules[mod] and M[field]~=nil then
                list[#list+1]={id=id,open=function()
                    local ran,ok,msg=pcall(function() return M[field].open() end)
                    if ran then return ok,msg end
                    M.shop_logged=M.shop_logged or {}
                    if not M.shop_logged[id] then M.shop_logged[id]=true; log('shop '..id..': open raised: '..tostring(ok)) end
                    return false,tostring(ok)
                end}
            end
        end
        return list
    end
    local shop=require('ui.kit.hub_shop').new({rows=main,words=M.words,shops=M.shops,sound=sound,
        sbo_slot=function(what) return M.sbo_slot(what) end,held=function() return M.kit.holding('sbo_menu') end,
        say=function(text) M.say(text) end})
    -- The SBO menu's tabs in order. Stellar Closet has a row on the Online tab, no tab. Modes shows only while one of
    -- its pages has a title. In Online (M.online) no Help tab with its test tools and no Settings tab (main/lock.lua):
    -- the pause menu's Online page holds the presence rows. With pause_tab=off the Settings tab holds them, alone with
    -- the mutes (online_model's M.ONLINE).
    function M.hub_tabs()
        local tabs={online}
        tabs[#tabs+1]=shop
        tabs[#tabs+1]=modes
        if not M.online() or not M.settings.pause_tab then tabs[#tabs+1]=settings end
        if not M.online() then tabs[#tabs+1]=help end
        return tabs
    end
    -- The kit's wheel (ui/kit/wheel.lua), over the menu: the emote wheel (eve/ui/wheel.lua) opens it. Built behind a
    -- guard: a wheel that does not load or build is off until the mod reloads. Its open refuses, its other calls do
    -- nothing (main/loader.lua's stub). The kit, the menu and the keys go on.
    local built,wheel=pcall(function()
        return require('ui.kit.wheel').new({kit=M.kit,theme=Ui.THEME,words=M.words,reads=M.wheel_reads})
    end)
    if not built then
        log('wheel: off until the mod reloads: '..tostring(wheel))
        wheel=setmetatable({open=function() return false,'off','the wheel did not build' end},
            {__index=require('main.loader').STUB})
    end
    M.wheel=wheel
    -- The pause menu's Equipment page controller (M.closet_equip): main/input.lua's pad_event and main/keys.lua's
    -- binds hand it their words while it shows.
    require('main.loader').build(M,'closet','equip',Ui)
    -- combat and cutscene copied from the closet's old menu (November 2026, since removed), each read in pcall: no EVE,
    -- no fight.
    local U,UE,Player=require('core.unreal'),require('UEHelpers'),require('core.player')
    local NEAR=3000 -- cm: an engaged enemy that near is combat (the old closet menu's Menu.NEAR).
    local function cutscene()
        local ok,yes=pcall(function()
            local theater=(M.link.status() or ''):match('theater=(%S+)')
            if theater and theater~='none' and theater~='fault' then return true end
            local eve=U.her(UE.GetPlayer())
            return eve~=nil and eve:IsAttachedToLevelSequenceWithoutPlayable()==true
        end)
        return ok and yes==true
    end
    local function combat()
        local ok,yes=pcall(function()
            local eve=U.her(UE.GetPlayer())
            return eve~=nil and (eve:IsBattle()==true or Player.engaged(eve,NEAR))
        end)
        return ok and yes==true
    end
    -- The function wheel (main/functions.lua) on the kit's wheel: D-pad Right held and closet_key open it. Its slots,
    -- read at each open: an off module's stub gives no title, so a blank slot. A fight (read once a second, as the SBO
    -- menu reads it) or a cutscene (each frame) refuses it and closes it.
    local Functions=require('main.functions')
    local fight=Functions.every(Functions.FIGHT,combat,os.clock)
    M.functions=Functions.new({wheel=function() return M.wheel end,words=M.words,
        entry=function(n) return M[n] end,
        guard=function() return fight() and 'a fight' or cutscene() and 'a cutscene' or nil end,log=log,say=M.say})
    -- Pad chat's guard (LB + D-pad Left, main/input.lua): a fight is an engaged enemy near only. EVE's own IsBattle
    -- does not count: LB is SB's Guard and puts her in battle stance (game run of 4 Dec 2026).
    local enemies=Functions.every(Functions.FIGHT,function()
        local ok,yes=pcall(function()
            local eve=U.her(UE.GetPlayer())
            return eve~=nil and Player.engaged(eve,NEAR)
        end)
        return ok and yes==true
    end,os.clock)
    M.chat_guard=function() return enemies() and 'a fight' or cutscene() and 'a cutscene' or nil end
    -- The SBO menu (ui/kit/hub.lua): it adds the booth hint and its strip (sbo_menu).
    M.menu=require('ui.kit.hub').new({kit=M.kit,words=M.words,settings=M.settings,theme=Ui.THEME,actions=actions,
        tabs=M.hub_tabs,combat=combat,cutscene=cutscene,photo=function() return M.photo_state()~='0' end,
        loading=function() return not M.hud_shown end,booth=booth,log=log,uidev=M.link.uidev,
        glyph=function(pad) return M.interact.glyph(pad) end, -- SB's interact glyph (main/input.lua's M.interact).
        sb_has=function() return M.interact.sb_has() end})
    -- The function wheel's SBO menu entry (main/functions.lua's F.menu): menu_key's open (main/input.lua's M.open_menu).
    M.menu_wheel=Functions.menu({open=function() return M.open_menu() end,held=function() return M.kit.holding() end,
        clock=os.clock})
    -- The SBO menu's HUD entry (ui/kit/menu_hud.lua), next to the D-pad marker: main/frame.lua ticks it. The shared entry
    -- and the shared kit are never off, so its Construct hook's guard is sbo off.
    local MenuHud=require('ui.kit.menu_hud')
    M.menu_hud=MenuHud.new(MenuHud.helpers({log=M.ui_log,hook_hud=function(path,cb)
        RegisterHook(path..':Construct',function(ctx) if M.off then return end; cb(ctx) end)
    end}))
    -- The full screens, over the menu and under the host's question: the class screens, Adam's missions, the character
    -- creator.
    require('main.loader').build(M,'fight.classes','screens',Ui)
    require('main.loader').build(M,'story.adam','screens',Ui)
    require('main.loader').build(M,'characters','creator',Ui)
    require('main.loader').build(M,'online.session','create',Ui)
    -- The title's Online flow, over the title menu; the crash reports' and the coop saves' questions over it.
    require('main.loader').build(M,'online.entry','flow',Ui)
    require('main.loader').build(M,'online.crash','ask',Ui) -- Before the saves' step, which reads its export.
    require('main.loader').build(M,'online.saves','saves',Ui)
    require('main.loader').build(M,'online.lobby','screens',Ui)
    require('main.loader').build(M,'online.notices','banner',Ui) -- The banner draws over every group of ours,
    require('main.loader').build(M,'online.notices','card',Ui) -- the sanction card over the banner: it is built last.
end
end
