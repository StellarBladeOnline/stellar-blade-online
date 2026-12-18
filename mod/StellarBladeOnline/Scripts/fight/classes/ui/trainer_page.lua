-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/trainer_page.lua: Lieutenant Aria's page in SBO Xion, opened at her place and by sbo class trainer.
-- The class page's rows pick and change the class (one code path with SBO menu, Modes, Class). Under them the respec
-- of the class being played: its price, the wallet on the heading, a first Select asks, a second within CONFIRM s runs
-- it. The page shape is ui/kit/model.lua's.
local Page=require('fight.classes.ui.page')
local TrainerPage={CONFIRM=3}
-- o: state() and pick(id) (choice.lua's); price() the respec's price (0: free) and the XP back, or nil
-- (classes.respec_price); respec() classes.respec's; points() the wallet, or nil while it cannot be read; clock() in
-- seconds.
function TrainerPage.new(o)
    local self={}
    local classes=Page.new(o)
    local asked=nil -- When the respec row was asked, until a second Select runs it.
    -- fight.classes' copy of world/raids/ui/page.lua's twice: fn runs on a second Select within CONFIRM s.
    local function twice(ask,fn)
        return function()
            local now=o.clock()
            if asked and now-asked<=TrainerPage.CONFIRM then asked=nil return fn() end
            asked=now
            return true,ask
        end
    end
    function self.title(w)
        if classes.title(w) then return w.classes.trainer.name end
    end
    function self.rows(w)
        local t=w.classes
        local tr=t.trainer
        local rows={{id='h_class',head=true,label=tr.class_head}}
        for _,r in ipairs(classes.rows(w)) do rows[#rows+1]=r end
        local have=o.points()
        rows[#rows+1]={id='h_respec',head=true,label=tr.respec_head,value=have and tr.wallet:format(have) or ''}
        local id=o.state()
        if not id then
            rows[#rows+1]={id='respec',label=tr.respec_none,value='',select=function() return false,t.why_none end}
            return rows
        end
        local name=t.names[id]
        local price,spent=o.price()
        local free=price==0 -- Online, under Respec.FREE_UNDER XP spent.
        local row={id='respec',label=tr.respec:format(name),
            value=free and tr.free or price and tr.price:format(price) or tr.nothing}
        if not price then
            row.select=function() return false,t.why_nothing end
        else
            local ask=free and tr.confirm_free:format(name,spent) or tr.confirm:format(name,price,spent)
            row.select=twice(ask,function()
                local ok,why,n=o.respec()
                -- asked (Online): online/record.lua says it as a notice, then the answer; a line here would stay.
                if not ok then return false,why~='asked' and Page.why(t,why,n) or nil end
                return true,free and tr.done_free:format(n) or tr.done:format(n,why)
            end)
        end
        rows[#rows+1]=row
        return rows
    end
    return self
end
return TrainerPage
