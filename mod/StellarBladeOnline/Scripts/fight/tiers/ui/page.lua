-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/ui/page.lua: the world tiers page (export tiers_page), a page on the SBO menu's Modes tab
-- (ui/kit/model.lua says its shape). Its title is nil while SP has no SBO mode installed: no row then. Rows: this
-- save's setting (Select turns it over), the state (on, held or off; Select says why) and the seeds of the open kills
-- (Select pays them now).
-- Words: the tiers table of ui/text/.
-- WHY: the words for a reason (tiers.lua's and its wiring's English, which the log and the console keep) or a hold word
-- (native/src/fight/tiers/tiers.h). A reason not listed (Survival Protocol's own, a file error) shows as it is.
local Page={WHY={load='why_load',net='why_net',zone='why_zone',theater='why_theater',photo='why_photo',
    ['off on this save']='why_off',['waiting for the line of the host of the Coop session']='why_wait',
    ['off on the host of the Coop session']='why_host',['world tiers run on a coop save only']='why_save',
    ['not a coop save']='why_save',['no memory mission in play']='why_save',
    ['the Steam link is not ready yet']='why_steam',['a race is on']='why_race',
    ['Survival Protocol is not installed']='why_missing',['not ticked yet']='why_starting',
    ['world tiers: refused after sbo off, until the game restarts']='why_stopped'}}
local function words(t,why) return t[Page.WHY[why]] or why end
-- o: installed() (true with SP's SBO mode), state() (fight/tiers/tiers.lua's: want, why, native, held, save, open),
-- set(on) and pay() (its own: ok and why).
function Page.new(o)
    local self={}
    function self.title(w) if o.installed()==true then return w.tiers.title end end
    function self.rows(w)
        local t,s=w.tiers,o.state()
        local state=s.native=='held' and t.held or s.native=='on' and t.active or t.off
        return {
            {id='save',label=t.save,value=s.save and t.on or t.off,select=function()
                local ok,why=o.set(not s.save)
                if not ok then return false,words(t,why) end
                return true,s.save and t.now_off or t.now_on
            end},
            {id='state',label=t.state,value=state,select=function()
                if s.native=='held' then return false,words(t,s.held) end
                if s.native=='on' then return true,t.active end
                return false,words(t,s.why)
            end},
            {id='pay',label=t.pay,value=t.seeds:format(s.open or 0),select=function()
                local paid,why=o.pay()
                if not paid then return false,words(t,why) end
                return true,t.seeds:format(paid)
            end},
        }
    end
    return self
end
return Page
