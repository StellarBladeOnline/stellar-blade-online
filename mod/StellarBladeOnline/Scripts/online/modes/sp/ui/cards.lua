-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The upgrade cards on screen (cards/cards.lua's shown()): a row of three above the wave counter. The fight goes on
-- under it: no pause, no cursor, no game input taken. Each card has its name, what it gives and what it costs in SP's
-- English. A team card shows its votes.
-- Input, read each frame with the player controller's IsInputKeyDown only while the row is up. The game gets each press
-- as well:
-- - Keyboard and mouse: 1, 2 or 3 held for HOLD s takes that card. A tap takes nothing.
-- - Gamepad: with RB held, D-pad Left marks the next card and D-pad Right takes the marked one. SB, the class wheel, the
--   chat (LB) and the two wheels (D-pad held) leave no single button free. D-pad Up and Down use her items.
-- A key that was down as the row came up counts once it was let go. The row hides, with no input, under a menu of the
-- game or of SBO, in our photo mode and after sbo off. The group is made once and never rebuilt for a new offer.
local T=require('ui.text')
local View={}
View.HOLD=0.4
View.PLACE={x=1440,y=1640,w=1728,h=340} -- Kit layout units (3840 by 2160).
View.KEYS={{'One','NumPadOne'},{'Two','NumPadTwo'},{'Three','NumPadThree'}}
View.SHOULDER,View.NEXT,View.TAKE='Gamepad_RightShoulder','Gamepad_DPad_Left','Gamepad_DPad_Right'
local CARD,GAP,TOP,PAD=560,24,56,20
local RIGHT={X=1,Y=0}

-- o: kit() (the UI kit or nil), theme (ui.kit.kit's THEME), settings (ui_language), cards (cards.lua's object), off()
-- (true after sbo off), world() (true while our HUD may show), down() (gives a function: a key's name to its down state,
-- or nil when no input can be read), log(line).
function View.new(o)
    local self={}
    local added,failed,shown=false,false,false
    local held={} -- By card: when its key went down, or false for one that does not count until it is let go.
    local pad={}

    local function add(kit)
        added=true
        kit.add('sp_cards',View.PLACE,function(b)
            local v={title=b.text(0,0,'','hint',o.theme.white),left=b.text(View.PLACE.w,0,'','hint',o.theme.white,RIGHT),
                keys=b.text(0,TOP+246,'','status',o.theme.grey)}
            for i=1,3 do
                local x=(i-1)*(CARD+GAP)
                b.image(x,TOP,CARD,236,nil,o.theme.panel)
                v[i]={mark=b.image(x,TOP,CARD,6,nil,o.theme.beta),name=b.text(x+PAD,TOP+14,'','name',o.theme.text),
                    votes=b.text(x+CARD-PAD,TOP+18,'','hint',o.theme.text,RIGHT),
                    up=b.text(x+PAD,TOP+64,'','status',o.theme.teal,nil,{wrap=CARD-2*PAD}),
                    down=b.text(x+PAD,TOP+148,'','status',o.theme.burst,nil,{wrap=CARD-2*PAD})}
            end
            return v
        end)
    end
    local function step()
        local kit=o.kit()
        if not kit then return end
        if not added then add(kit) end
        local s=not o.off() and o.world() and not kit.paused() and not kit.menu_held() and not kit.holding()
            and o.cards.shown() or nil
        if shown~=(s~=nil) then
            shown=s~=nil
            held,pad={false,false,false},{next=true,take=true}
            kit.show('sp_cards',shown)
        end
        local v=s and kit.view('sp_cards')
        if not v then return end
        local w=T.pick(kit.language(),o.settings.ui_language).sp.cards
        v.title.set(s.picked and s.team and w.voted or s.team and w.team or w.own)
        v.left.set(w.left:format(math.ceil(s.left)))
        v.keys.set(s.picked and '' or w.keys)
        for i,d in ipairs(s.cards) do
            local c=v[i]
            c.name.set(i..'  '..d.name)
            c.up.set('+ '..d.up)
            c.down.set('- '..d.down)
            c.votes.set(s.votes and w.votes:format(s.votes[i]) or '')
            c.mark.show(s.mark==i)
            c.mark.tint(s.picked and o.theme.teal or o.theme.beta)
        end
    end
    local function input(now)
        local down=o.down()
        if not down then return end
        for i,names in ipairs(View.KEYS) do
            if not (down(names[1]) or down(names[2])) then held[i]=nil
            elseif held[i]==nil then held[i]=now
            elseif held[i] and now-held[i]>=View.HOLD then held[i]=false; return o.cards.pick(i) end
        end
        local shoulder=down(View.SHOULDER)
        local next_,take=down(View.NEXT),down(View.TAKE)
        local was=pad
        pad={next=next_,take=take}
        if not shoulder then return end
        if take and not was.take then o.cards.confirm()
        elseif next_ and not was.next then o.cards.move() end
    end
    local function guarded(run,...)
        if failed then return end
        local ok,e=pcall(run,...)
        if ok then return end
        failed=true
        o.log('STOP: cards: '..tostring(e))
        local kit=o.kit()
        if kit and added then pcall(kit.show,'sp_cards',false) end
    end
    -- Every 250 ms, and once more after a press so the mark follows it.
    function self.tick() guarded(step) end
    -- Each frame, now in seconds. It reads nothing while the row is down.
    function self.frame(now)
        if not shown or failed then return end
        guarded(function()
            local kit,s=o.kit(),o.cards.shown()
            if not s or not kit or kit.holding() then return end
            local mark,picked=s.mark,s.picked
            input(now)
            s=o.cards.shown()
            if not s or s.mark~=mark or s.picked~=picked then step() end
        end)
    end
    return self
end
return View
