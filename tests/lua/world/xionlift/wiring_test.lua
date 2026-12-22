-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Xion lift's lines in the runtime, with world/xionlift/lift.lua stubbed (lift_test tests it): the 250 ms pass
-- ticks it and shows its hint (SB's interact key, then Operate) while EVE stands in its cabin; SB's interact button
-- (RT here), menu_key and View held 1 s press it there instead of opening the SBO menu, its answer logged; the frame
-- loop runs its ride; sbo off stops it. Away from the cabin menu_key opens the SBO menu as before.
dofile('tests/lua/main/fixture.lua')
local T=require('ui.text')
local lift={ticks=0,frames=0,presses=0,stops=0,near_now=false}
package.loaded['world.xionlift.lift']={new=function(o)
    lift.o=o
    return {tick=function() lift.ticks=lift.ticks+1 end,frame=function() lift.frames=lift.frames+1 end,
        near=function() return lift.near_now end,
        hint=function() if lift.near_now then return {word='lift_operate'} end end,
        press=function() lift.presses=lift.presses+1; return true,'sbo lift: the ride down to SBO Xion starts' end,
        stop=function() lift.stops=lift.stops+1 end,status=function() return true,'lift status' end}
end}
load_main(true)
in_world,kit_ready=true,true
assert(lift.o and lift.o.store and type(lift.o.sboxion)=='function' and lift.o.engine,'The lift is built with the link')
quarter()
assert(lift.ticks==1 and not kit_shown.line_hint,'Ticked; no hint away from the cabin')
loops[1].f()
assert(lift.frames>=1,'Its frame runs each frame')
lift.near_now=true
quarter()
assert(kit_shown.line_hint and kit_views.line_hint.text.s=='F  '..T.en.lift_operate,
    tostring(kit_views.line_hint and kit_views.line_hint.text.s))
key('F5')
assert(lift.presses==1 and not kit_shown.sbo_menu
    and last()=='[SBO] OK: sbo lift: the ride down to SBO Xion starts\n',
    last())
pd.q[#pd.q+1]=7 -- View held 1 s.
loops[1].f()
assert(lift.presses==2,'View held 1 s presses it too')
local down=false
cv.PC.IsInputKeyDown=function(_,k) return down and k.KeyName=='Gamepad_RightTrigger' end
cv.PC.WasInputKeyJustPressed=function() return false end
loops[1].f(); down=true; loops[1].f(); down=false; loops[1].f()
assert(lift.presses==3,'RT, SB\'s interact button on a pad, presses it too')
cv.PC.IsInputKeyDown,cv.PC.WasInputKeyJustPressed=nil,nil
lift.near_now=false
key('F5')
assert(lift.presses==3 and kit_shown.sbo_menu,'Away from the cabin menu_key opens the SBO menu')
sbo('off')
assert(lift.stops==1,'sbo off stops the lift')
io.stdout:write('xionlift_wiring_test ok\n') -- The fixture's print keeps lines for last().
