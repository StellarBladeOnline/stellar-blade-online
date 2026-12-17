-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/ui/card.lua: the sanction card on SB's own popup, WB_Common_Popup (ui/kit/parts.lua's popup, as
-- online/session/join.lua drives it), over every group of ours. Its fields (the pak of build 26123051): TitleText the
-- card's title, DescText its lines (reason, rule, end, appeal), MessageText the signature (SBO staff and the case
-- number), ButtonType 1 (Close): one button, ButtonTextBlock_1 its word after RefreshAll. When SB's popup cannot be made
-- (logged once) the kit's panel shows the same words. The card of online.saves' hold shows over the paused game: SB's
-- loading fade dims the screen first (o.dim, its FGuid sent with "saves online dim" so the hold ends it), its button is
-- Return to title ("saves online kick"). A refused sign-in's card has no pause and no dim: its button closes it. While
-- it shows it holds the game's input with the mouse cursor, taken again if the game takes it back; main/keys.lua and
-- main/input.lua give it every key, pad button and click first. Select, back and a left click on the button press it,
-- from ARM s after it shows: a press made in play before it opened does nothing.
local Parts=require('ui.kit.parts')
local Card=require('online.notices.card')
local View={GROUP='sanction',POPUP='sanction_popup',ARM=1}
-- Seconds from a press to SB's popup removed (its Accept animation plays first), then to the game's input back.
local GONE,BACK=0.25,0.15
-- The dim: SB's loading fade from 0 to DIM over FADE s, back to 0 over FADE s at its end, LIFETIME s at most (the hold
-- ends it first: online.saves' kCardSafetyMs is 120 s), tag 0 (None: online.lobby and online.entry lift tag Load only).
View.DIM,View.FADE,View.LIFETIME=0.7,0.5,130

-- o: {kit=, theme=, words() the language table, request(line) -> ok, why, dim() -> {A,B,C,D} or nil and why (SB's fade
-- made, online/notices/engine.lua), quiet() (the loading widget's throbber and tip hidden), log(line), clock() s
-- (os.clock by default)}.
function View.new(o)
    local kit=o.kit
    local clock=o.clock or os.clock
    local self={}
    local id,hold,pop,ready_at,leaving,back_at=nil,false,nil,0,nil,nil
    local now_card,quiet_said=nil,false -- The card on screen, for a remake; the quiet's failure logged once.
    local pressed=nil -- The id of the last hold's card whose button was pressed (Card.watch shows it no more).
    local P=Parts.new(kit,o.log or function() end,'card')
    kit.warm_part(Parts.ASSET.popup)
    kit.add(View.GROUP,{x=1170,y=780,w=1500,h=600,hit=true,pivot={X=0.5,Y=0.5}},function(b)
        b.panel(0,0,1500,600)
        return {title=b.text(48,36,'','title'),about=b.text(48,136,'','body'),sign=b.text(48,400,'','body'),
            rows={b.row(24,470,1452)}}
    end)
    kit.add(View.POPUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function() return {} end)
    -- The id of the card on screen (Card.watch's), nil for none.
    function self.shown() return id end
    function self.pressed() return pressed end
    function self.is_open() return id~=nil end
    -- The card c shown, held (online.saves' hold shows: the dim unless dimmed, Return to title) or not. true once on
    -- screen; false while neither SB's popup nor the panel can show (the kit off or not up).
    function self.show(c,held,card_id,dimmed)
        if kit.off() or not kit.ready() then return false end
        local all=o.words()
        local w=all.card
        local t=Card.texts(w,c)
        local button=held and w.button or all.ask.close
        if pop then kit.drop(pop) end
        pop=nil
        if not P.broken.popup then
            kit.show(View.POPUP,true)
            pop=P.make(View.POPUP,'popup',0,0,3840,2160,function(x) -- Filled before its Construct.
                x.TitleText=FText(t.title)
                x.DescText=FText(t.desc)
                x.MessageText=FText(t.sign)
                x.ButtonType=1 -- Close: one button.
            end,true)
            if not pop then kit.show(View.POPUP,false) end
        end
        if not (pop or P.broken.popup) then return false end
        if pop then
            P.call(pop,'popup RefreshAll',function(x) x:EventNotification('RefreshAll') end)
            P.call(pop,'popup button',function(x) x.ButtonTextBlock_1:SetText(FText(button)) end)
        else
            local v=kit.view(View.GROUP)
            if v then
                v.title.set(t.title)
                v.about.set(t.desc)
                v.sign.set(t.sign)
                v.rows[1].set(button,'','focus')
            end
            kit.show(View.GROUP,true,clock())
        end
        if held and not hold and not dimmed then -- The dim once a hold: its FGuid to the native part, which ends it.
            local ok,guid,why=pcall(o.dim) -- A failed call leaves the card with no dim.
            if not ok then guid,why=nil,guid end
            if guid then
                o.request(string.format('saves online dim %d %d %d %d',guid[1],guid[2],guid[3],guid[4]))
            else o.log('card: no dim: '..tostring(why)) end
        end
        id,hold,ready_at,back_at,now_card=card_id,held,clock()+View.ARM,nil,c
        kit.input(true,View.POPUP,true,true)
        if pop then kit.refocus() end -- The popup's Construct took the focus.
        kit.sound('popup_open')
        o.log('card: '..c.kind..' shown'..(held and ' over the hold' or ''))
        return true
    end
    -- Taken away: SB's popup plays how ('accept' or 'close') and goes GONE s later, the game's input BACK s later.
    function self.hide(how)
        if not id then return end
        id,hold,back_at=nil,false,clock()+BACK
        if pop then
            local rec=pop
            pop=nil
            P.call(rec,'popup '..how,function(x) x:PlayAnimation(how=='accept' and x.Accept or x.close,0,1,0,1,false) end)
            if leaving then kit.drop(leaving.rec) end
            leaving={rec=rec,at=clock()+GONE}
        else kit.show(View.GROUP,false,clock()) end
        kit.sound(how=='accept' and 'popup_confirm' or 'popup_close')
    end
    -- The button: the hold's Return to title asked, or the sign-in's card closed.
    local function press()
        if hold then
            pressed=id
            local ok,why=o.request('saves online kick')
            o.log('card: Return to title '..(ok and 'asked' or 'not asked: '..tostring(why)))
        end
        self.hide(hold and 'accept' or 'close')
    end
    -- A key, a pad button or a mouse button while it shows: 'select', 'back' or 'click' (on the button only) press it,
    -- from ARM s after it showed. Every other word does nothing.
    function self.nav(what)
        if not id or clock()<ready_at then return end
        if what=='click' then
            local hit=false
            if pop then P.call(pop,'popup click',function(x) hit=x.Button_Positive:IsHovered()==true end)
            else local v=kit.view(View.GROUP); hit=v~=nil and v.rows[1].hovered()==true end
            if not hit then return end
        elseif what~='select' and what~='back' then return end
        press()
    end
    -- Each pass: a popup a root build took made again, the loading widget kept quiet under a hold's dim, an answered one
    -- removed, the game's input back, once due.
    function self.slow()
        local now=clock()
        if id and hold then
            local ok,why=pcall(o.quiet)
            if not ok and not quiet_said then
                quiet_said=true
                o.log('card: the dim keeps its throbber and tips: '..tostring(why))
            end
        end
        if id and pop and not kit.alive(pop) then
            local was=id
            id,pop=nil,nil
            self.show(now_card,hold,was)
        end
        if leaving and now>=leaving.at then
            kit.drop(leaving.rec)
            leaving=nil
            if not pop then kit.show(View.POPUP,false) end
        end
        if back_at and now>=back_at then
            back_at=nil
            if not id then kit.input(false,View.POPUP) end
        end
    end
    -- sbo off: nothing more (kit.stop gives the game its input back and takes the popup).
    function self.stop() id,pop,leaving,back_at,hold=nil,nil,nil,nil,false end
    return self
end
return View
