-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Xion's residents (world/residents/): the people and props of SBO's places in SBO Xion (cast.lua) and
-- Kasim's hair salon (salon.lua, export salon_spot, in main/input.lua's M.SPOTS). Kaya's press is Survival Protocol's
-- shop (export sp_spots), Nova's is the raid kiosk (export raid_kiosk): here they only stand and move. Nova's gestures
-- follow world.raids' talk box (export nova_talk). main/pass.lua calls M.residents_tick every 250 ms, after sbo off
-- too, so they leave.
return {
uses={'world.raids'},
exports={'residents_tick','residents_act','residents_body','salon_spot'},
new=function(M)
local log=function(m) M.print('[SBO][XION] residents: '..tostring(m)..'\n') end
local me=require('core.where').me
local U,Keep=require('core.unreal'),require('core.keep')
local Cast=require('world.residents.cast')
Keep.want(Cast.clips())
local game=nil -- game.lua, loaded at the first build: it reads the engine (UEHelpers).
local function engine() game=game or require('world.residents.game') return game end
local Gestures=require('world.residents.gestures')
local stand=require('world.residents.stand').new({me=me,
    online=function() return M.online()==true end,off=function() return M.off end,
    talking=function(key) return key=='nova' and M.nova_talk.is_open()==true end,
    game={load=function(...) return engine().load(...) end,spawn=function(...) return engine().spawn(...) end,
        add=function(...) return engine().add(...) end,
        same=function(d) return engine().same(d) end,remove=function(d) return engine().remove(d) end,
        sweep=function(...) return engine().sweep(...) end},
    gestures=function(d)
        return Gestures.new({anim=function() return U.valid(d.anim) end,idle=function() return d.idle end,
            clip=Keep.get,secs=function(clip) return clip.SequenceLength end,slot=engine().slot,now=os.clock})
    end,
    store=M.link and M.link.store('sbo-residents.txt') or {load=function() end,save=function() end},log=log})
M.residents_tick=stand.tick
M.residents_act=function(key,name) if not M.off then stand.act(key,name) end end -- For the arrival's movie.
M.residents_body=stand.body
local open_salon=nil -- The native part's sbo_salon_open, loaded at its first use; false: none.
local Salon=require('world.residents.salon')
M.salon_spot=Salon.new({me=me,shown=function() return M.off~=true and M.online()==true end,
    open=function()
        if open_salon==nil then
            open_salon=M.link and M.folder
                and package.loadlib(M.folder..'\\StellarBladeOnline.dll','sbo_salon_open') or false
        end
        if not open_salon then return nil,'no native part' end
        return Salon.WORDS[select('#',open_salon(0,0,0,0))] -- Its answer is its result count of 4 arguments.
    end,
    refused=function(why) M.report(false,why); M.say(why) end})
end,
}
