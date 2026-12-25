-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's lines on the right edge of the screen: the waiting notice and, under it, the group of the run.
-- The group: a line for each other player (party(), ui/party.lua), hidden as the waiting notice is. Each is a kit group
-- of its own. They end above SP's enemy roster (its head at y 330 of 2160).
-- The waiting notice:
-- Only in a run we host with no one linked while a player may still join it: "open to join (1/<places>)". No line
-- while idle: an SBO host session with no run shows none. None once the run takes no one (Only me, past the last wave
-- to join in, the end). Hidden when linked, as a guest, with the game paused (its menus, a cutscene) or one of its menus held
-- while the world runs on (no_pause: kit.menu_held), out of a world or in our own photo mode (main/pass.lua's
-- hud_shown). The groups are added at the first tick that has the kit
-- (the kit builds its root again once). The first error logs and turns the line off for this Lua load.
local T=require('ui.text')
local Party=require('online.modes.sp.ui.party')
local Notice={}
local SIDE,TOP,W,H=96,60,1000,60 -- Kit layout units (3840 wide): in from the right edge, down from the top.
local RIGHT={X=1,Y=0.5}
local MOST=3 -- The other players of a run.
local GREY={back=true,away=true,wait=true,way=true}
-- The line's key in the words (w.sp.notice), or nil for no line. st: the SP link's status ({mode, linked}); door: true
-- while a player may join our run; installed: false when Survival Protocol is not installed.
function Notice.which(st,door,installed)
    if installed and door and st.mode=='host' and not st.linked then return 'open' end
end
-- o: kit() (the UI kit or nil), theme (ui.kit.kit's THEME), settings (ui_language), cap (a run's places), status() (the SP relay's status),
-- installed() (true while SP is installed), off() (true after sbo off: no line), door() (coop.lua's open), party()
-- (ui/party.lua's lines), world()
-- (true while our HUD may show), log(line).
function Notice.new(o)
    local self={}
    local added,failed,line,shown,drawn,crowd=false,false,nil,nil,nil,nil -- drawn: the view that has the line.
    local function step()
        local kit=o.kit()
        if not kit then return end
        if not added then
            added=true
            kit.add('sp_notice',{x=3840-SIDE-W,y=TOP,w=W,h=H,pivot={X=1,Y=0}},function(b)
                return {line=b.text(W,H/2,'','body',o.theme.text,RIGHT)}
            end)
            kit.add('sp_party',{x=3840-SIDE-W,y=TOP+H,w=W,h=MOST*H,pivot={X=1,Y=0}},function(b)
                local v={}
                for i=1,MOST do v[i]=b.text(W,(i-0.5)*H,'','body',o.theme.text,RIGHT) end
                return v
            end)
        end
        local clear=not o.off() and o.world() and not kit.paused() and not kit.menu_held()
        local key=clear and Notice.which(o.status(),o.door(),o.installed()) or nil
        local lines=clear and o.party() or {}
        if crowd~=(#lines>0) then crowd=#lines>0; kit.show('sp_party',crowd) end
        local rows=crowd and kit.view('sp_party')
        if rows then
            local w=T.pick(kit.language(),o.settings.ui_language)
            for i=1,MOST do -- The kit writes a text or a colour on a change only.
                local l=lines[i]
                rows[i].set(l and Party.text(l,w) or '')
                if l then rows[i].color(l.key=='down' and o.theme.error or GREY[l.key] and o.theme.grey or o.theme.text) end
            end
        end
        if shown~=(key~=nil) then shown=key~=nil; kit.show('sp_notice',shown) end
        local view=key and kit.view('sp_notice')
        if not view then return end
        local w=T.pick(kit.language(),o.settings.ui_language)
        local text=w.sp.notice[key]:format(1,o.cap)
        -- A rebuilt root gives a new view: its line is empty.
        if text~=line or view~=drawn then line,drawn=text,view; view.line.set(text) end
    end
    -- Every 250 ms (main/pass.lua's SP tick).
    function self.tick()
        if failed then return end
        local ok,e=pcall(step)
        if not ok then failed=true; o.log('STOP: notice: '..tostring(e)) end
    end
    return self
end
return Notice
