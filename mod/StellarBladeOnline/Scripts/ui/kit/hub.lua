-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The line_hint group and slow's world flag, booth hint and late input give-back copied from ui/kit/menu.lua.
-- The SBO menu's frame controller: ui/kit/hub_model.lua lists the tabs, ui/kit/hub_view.lua draws the strip, each tab
-- (the TAB CONTRACT) draws its own rows. It opens in a world only: never with the kit off, while a map loads, while the
-- game is paused or shows a menu, in photo mode, during a cutscene, in combat or while another SBO screen holds the
-- input. open(id, p, pick) and toggle(id, p, pick) answer true alone, or false, why in English, the same in the
-- player's words and in English. p and pick go to that tab's enter when it is the tab opened: a module's page and the
-- row to land on (ui/kit/hub_help.lua). An id a listed tab has wins; else Online near a camp phone booth, else the
-- last tab, else the first. A switch or a close asks the tab to leave (tab.leave(done, forced)) and waits for done;
-- meanwhile every word goes to the tab. The world gone, the kit off or rebuilt, the game paused, photo mode, a cutscene
-- or combat (read once a second) close it forced: the tab reverts at once. The kit off at the open or at a word closes
-- it the same way. The game's input comes back 150 ms after a close.
local HubModel=require('ui.kit.hub_model')
local HubView=require('ui.kit.hub_view')
local T=require('ui.text')
local Line=require('core.line')
local P=require('ui.kit.hud_parts')
local Hub={}
Hub.BACK=0.15 -- Seconds before the game's input comes back after a close.
Hub.COMBAT=1 -- Seconds between two combat reads while open.
Hub.HINT_W,Hub.HINT_Y=700,1830 -- The booth hint's width and top, in the kit's 3840 by 2160 units.
-- shortcut: the hint's text width is estimated, about 23 units a column (Bold 40, as ui/text_test.lua counts them), not
-- measured; measure it (GetDesiredSize) if a language's line still runs past the box in the game.
local COLUMN=23
-- An SBO NPC's talk prompt, as SB shows its own on an NPC: SB's interact glyph (F, or R2 on a pad) and the word Talk
-- beside it, no panel, the glyph centred on the NPC's point on screen. Its glyph's side and the word's gap, in the
-- kit's units. shortcut: sized from Schizo's screenshot of SB's prompt on the SP clerk (16 December), not read from
-- SB's widget; read it there if it shows a size apart from SB's.
Hub.TALK_H,Hub.TALK_GAP,Hub.TALK_W=64,80,600
local GROUP,BODY,WHO=HubView.GROUP,HubView.BODY,'sbo_menu'
local WHY={off='the SBO menu is off (the UI stopped, see the log): use the sbo commands',
    world='the SBO menu opens in the game world only',
    paused='the SBO menu does not open while the game is paused or shows a menu',
    combat='the SBO menu does not open in combat',cutscene='the SBO menu does not open during a cutscene',
    photo='the SBO menu does not open in photo mode',
    busy='the SBO menu does not open while another SBO screen holds the input',
    empty='the SBO menu has no tab to show'}
local HUB={combat=true,cutscene=true,photo=true,busy=true,empty=true} -- Words of words.hub.refused, not words.refused.

-- o: {kit, words=function() -> ui/text words, settings (main.lua's), theme, actions (set, reset, act, away, bind),
-- tabs=function() -> the tabs, combat, cutscene, photo, loading, booth=function() -> booth.near's {id, class, d}
-- or nil, log, uidev=function() -> SB's input device: 1 or 2 a keyboard, 3 to 6 a pad, 5 a DualSense; nil unread,
-- glyph=function(pad) -> SB's interact glyph (a Texture2D or nil) and its key's name (main/interact.lua),
-- sb_has=function() -> true while SB's gate gives SB's interactable the interact button (main/interact.lua)}.
function Hub.new(o)
    local kit=o.kit
    -- The hint, at the bottom centre: '<menu key>  Coop line' in the item style, on a pad too: no pad route opens the
    -- booth line. A seat's or a spot's: SB's interact glyph (icon) and the word left-aligned beside it (side), else the
    -- key's name before the word (text). The box grows from its centre to fit its line (never under HINT_W).
    kit.add('line_hint',{x=(3840-Hub.HINT_W)/2,y=Hub.HINT_Y,w=Hub.HINT_W,h=90,pivot={X=0.5,Y=0.5}},function(b)
        local panel=b.panel(0,0,Hub.HINT_W,90)
        local icon=b.image(24,13,64,64)
        icon.show(false)
        return {panel=panel,text=b.text(Hub.HINT_W/2,45,'','item',nil,{X=0.5,Y=0.5}),icon=icon,
            side=b.text(108,45,'','item',nil,{X=0,Y=0.5})}
    end)
    kit.add('npc_hint',{x=0,y=0,w=Hub.TALK_W,h=Hub.TALK_H},function(b)
        local icon=b.image(0,0,Hub.TALK_H,Hub.TALK_H)
        icon.show(false)
        return {icon=icon,word=b.text(Hub.TALK_GAP,Hub.TALK_H/2,'','item',nil,{X=0,Y=0.5})}
    end)
    local v=HubView.new{kit=kit,log=o.log,theme=o.theme}
    local model=HubModel.new()
    -- list: the listed tabs ({id, tab, label}); cur: the active one; pending: the leave waiting for done.
    local menu,open,world,list,cur,pending,back_at,last_tick={},false,false,{},nil,nil,nil,nil
    local combat_at,in_combat=-math.huge,false
    local function refuse(key)
        local function word(w) return HUB[key] and w.hub.refused[key] or w.refused[key] end
        return false,WHY[key],word(o.words()),word(T.en)
    end
    local function draw()
        if not open then return end
        local words=o.words()
        local h=cur.tab.hints()
        local labels={}
        for i,e in ipairs(list) do labels[i]=e.label end
        -- SB's hint widget's resource actions, as ui/kit/menu.lua: move, select, back.
        v.draw{labels=labels,active=model.pick(list,cur.id),title=words.title,hints=h or {
            {words.hint.move,'UI_DPad_Up','UI_DPad_Down'},{words.hint.select,'Positive'},{words.hint.back,'Negative'}}}
        kit.show(BODY,not (h and #h==0))
        cur.tab.draw()
    end
    local function enter(e,p,pick)
        cur,model.last=e,e.id
        e.tab.enter(p,pick) -- A refusal is the tab's to show (M2).
        draw()
    end
    -- The tab to open on: id when listed, else Online near a booth, else the last tab, else the first.
    local function target(id)
        local booth=o.booth()
        local i=type(id)=='string' and model.pick(list,id)
        i=i or booth and model.pick(list,'online') or model.last and model.pick(list,model.last) or 1
        local e=list[i]
        if e.id=='online' and booth then
            o.log(string.format('line: booth %s (%s) at %.1f m',booth.id,booth.class,booth.d))
        end
        return e
    end
    local function finish()
        pending,open=nil,false
        cur.tab.drop()
        v.drop_all()
        kit.show(GROUP,false,os.clock())
        kit.show(BODY,false)
        kit.sound('close')
        back_at=os.clock()+Hub.BACK
    end
    -- The active tab asked to leave, then after() once it allows. Forced: it reverts at once, the frame never waits.
    local function leave(after,forced)
        if forced then
            pending=nil
            cur.tab.leave(function() end,true)
            return after()
        end
        local p={}
        pending=p
        cur.tab.leave(function(ok)
            if pending~=p then return end -- Stale: the frame closed or moved on.
            pending=nil
            if ok then after() end
        end,false)
    end
    local function switch(e)
        if e.id==cur.id then return draw() end
        leave(function() cur.tab.drop(); enter(e) end)
    end
    function menu.open(id,p,pick)
        if open then
            if not pending then switch(target(id)) end
            return true
        end
        if kit.off() then return refuse('off') end
        if not (world and kit.ready()) or o.loading() then return refuse('world') end
        if kit.paused() or kit.menu_held() then return refuse('paused') end
        if o.photo() then return refuse('photo') end
        if o.cutscene() then return refuse('cutscene') end
        if o.combat() then return refuse('combat') end
        if kit.holding() and not kit.holding(WHO) then return refuse('busy') end
        combat_at,in_combat=os.clock(),false
        list=model.list(o.tabs(),o.words())
        if #list==0 then return refuse('empty') end -- HubModel.step divides by #list.
        local e=target(id)
        open,back_at,pending=true,nil,nil
        kit.show(GROUP,true,os.clock())
        kit.input(true,WHO,true)
        if kit.off() then -- It turned off as it took the input: the menu would be open unseen.
            cur=e
            finish()
            return refuse('off')
        end
        kit.show('line_hint',false)
        kit.sound('open')
        if e.id==id then enter(e,p,pick) else enter(e) end -- A page and row for the tab asked only.
        return true
    end
    function menu.close()
        if open and not pending then leave(finish) end
    end
    function menu.toggle(id,p,pick)
        if not open then return menu.open(id,p,pick) end
        menu.close()
        return true
    end
    function menu.is_open() return open end
    function menu.tab() return open and cur.id or nil end
    function menu.capturing()
        return open and cur.tab.capturing~=nil and cur.tab.capturing()==true
    end
    -- The hall seat's, the lift's or the module spot's at ({word} or {say}) while its hint shows, else nil (menu.slow).
    local interact_at,npc_at,npc_on
    function menu.interact() return interact_at end
    function menu.capture(name)
        if not menu.capturing() then return false end
        local taken=cur.tab.capture~=nil and cur.tab.capture(name)==true
        draw()
        return taken
    end
    -- A word: tab_left and tab_right switch, a click on a strip tab switches to it; the rest goes to the tab, whose
    -- 'close' closes. While a leave waits or the tab captures a key, every word goes to the tab.
    function menu.nav(word)
        if not open then return end
        if kit.off() then return leave(finish,true) end -- Unseen: no word reaches the tab.
        if not (pending or menu.capturing()) then
            if word=='tab_left' or word=='tab_right' then
                local i=model.pick(list,cur.id) or 1
                return switch(list[model.step(list,i,word=='tab_left' and -1 or 1)])
            end
            local hit=word=='click' and v.tab_hovered()
            if hit and list[hit] then return switch(list[hit]) end
        end
        if cur.tab.nav(word)=='close' and not pending then return menu.close() end
        draw()
    end
    -- Each 250 ms: whether our HUD may show (a world, not our photo mode); at: the booth within reach, or a hall seat's
    -- {word='sit'|'stand'} or a module's spot's {say=function(words)}, whose hint shows while the menu is closed, the
    -- kit on and the game not paused. {phone=true}: SB's camp phone screen shows at a booth (online/session/phone.lua),
    -- so the hint shows over SB's paused game or held menu: R2's glyph on a pad when R2 is SB's interact key, else
    -- menu_key's name.
    function menu.slow(shown,at)
        world=shown==true
        local phone=at~=nil and at.phone==true
        local hint=world and at~=nil and not open and not kit.off() and (phone or not kit.paused()
            and not kit.menu_held())
        -- An SBO NPC's spot ({say, npc=its point}): the talk prompt at the NPC instead of the line at the bottom,
        -- unless SB's gate reads 1 (SB's own prompt shows): then the line names the route that still reaches it.
        local talk=hint and not phone and at.npc~=nil and (at.say or at.word)~=nil and not (o.sb_has and o.sb_has())
        kit.show('line_hint',hint and not talk)
        local h=hint and not talk and kit.view('line_hint')
        local n=talk and kit.view('npc_hint')
        npc_at=n and at.npc or nil
        if not npc_at then npc_on=false; kit.show('npc_hint',false) end
        interact_at=(h or n) and not phone and (at.say or at.word) and at or nil
        if n then
            -- SB's interact glyph for the device SB used last (o.uidev 3 to 6 a pad); no glyph: the key's name.
            local d=o.uidev and o.uidev()
            local tex,key=nil,o.settings.menu_key.name
            if o.glyph then tex,key=o.glyph(d~=nil and d>=3 and d<=6) end
            local drawn=tex~=nil and n.icon.texture(tex)
            n.icon.show(drawn)
            local word=o.words().line.talk
            n.word.set(drawn and word or key..'  '..word)
            n.word.move(drawn and Hub.TALK_GAP or 0,Hub.TALK_H/2)
        end
        if h then
            local w=o.words()
            local word=at.say and at.say(w) or at.word and w[at.word] or w.line.prompt
            -- The booth's hint is menu_key's name, on a pad too: the booth is SB's camp phone, whose own prompt has
            -- SB's interact button. A hall seat's and a module's spot's: SB's interact glyph for the device SB used
            -- last (o.uidev 3 to 6 a pad), the press SB's interact button (main/input.lua); no glyph: the key's name.
            -- While SB's gate reads 1 (o.sb_has: SB's own prompt has that button) the route that still reaches it:
            -- menu_key, or on a pad View held 1 s, which a DualSense (5) sends from its touchpad (native/src/ui/pad.h).
            local key,tex=o.settings.menu_key.name,nil
            local d=phone and o.uidev and o.uidev()
            if d and d>=3 and d<=6 and o.glyph then
                local t,k=o.glyph(true)
                if k=='Gamepad_RightTrigger' then tex,key=t,k end
            elseif interact_at and o.glyph then
                local d=o.uidev and o.uidev()
                local pad=d~=nil and d>=3 and d<=6
                if not (o.sb_has and o.sb_has()) then tex,key=o.glyph(pad)
                elseif pad then key=d==5 and w.line.hold_touchpad or w.line.hold_view end
            end
            local drawn=tex~=nil and h.icon.texture(tex)
            h.icon.show(drawn)
            h.side.set(drawn and word or '')
            local line=drawn and word or key..'  '..word
            h.text.set(drawn and '' or line)
            -- The glyph and the word from 108 units in, the centred text from 36; 36 at the right.
            local wide=math.max(Hub.HINT_W,(drawn and 108 or 36)+Line.columns(line)*COLUMN+36)
            local x0=(Hub.HINT_W-wide)//2
            h.panel.size(wide)
            h.icon.move(x0+24,13)
            h.side.move(x0+108,45)
        end
        if open then
            local now=os.clock()
            if now>=combat_at+Hub.COMBAT then combat_at,in_combat=now,o.combat() and true or false end
            if not world or kit.off() or not kit.ready() or kit.paused() or kit.menu_held() or o.photo() or o.cutscene()
                or in_combat or not v.alive() then
                return leave(finish,true)
            end
            list=model.list(o.tabs(),o.words())
            if not model.pick(list,cur.id) then -- Its module stopped: dropped without a leave.
                if #list==0 then return finish() end
                pending=nil
                cur.tab.drop()
                return enter(list[1])
            end
        end
        if not (open or back_at) then kit.input(false,WHO) end
        draw()
    end
    -- Each frame: the game's input back once due, then every listed tab's tick.
    function menu.tick(now)
        if back_at and now>=back_at then
            back_at=nil
            kit.input(false,WHO)
        end
        local dt=last_tick and now-last_tick or 0
        last_tick=now
        for _,e in ipairs(list) do e.tab.tick(dt) end
        -- The NPC's talk prompt follows its point on screen each frame; hidden while the point is off screen or behind.
        if not npc_at then return end
        local view=not (open or kit.off()) and kit.project(npc_at,now)
        local on,x,y=false,nil,nil
        if view then on,x,y=P.place(view,npc_on) end
        npc_on=on
        if on then kit.move('npc_hint',x-Hub.TALK_H/2,y-Hub.TALK_H/2) end
        kit.show('npc_hint',on)
    end
    -- sbo off: closed forced (kit.stop gives the game its input back), the hint hidden.
    function menu.stop()
        if open then leave(finish,true) end
        back_at=nil
        npc_at,npc_on=nil,false
        kit.show('line_hint',false)
        kit.show('npc_hint',false)
    end
    for _,k in ipairs({'set','reset','act','away','bind'}) do
        menu[k]=function(...) return o.actions[k](...) end
    end
    return menu
end
return Hub
