-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's camp phone screen at a booth (online/session/phone.lua) with fakes for the native reads and SB's Cancel.
-- Covered: no read away from a booth; the hint once a pass saw the screen open, gone when it closes or EVE walks off;
-- the press that opened the screen (no earlier pass saw it open) left to SB; a press after such a pass asks SB's close
-- once, swallows a second press, opens the coop line once the screen reads closed; a close SB refused (the screen shut
-- or busy meanwhile) leaves the press; the 2 s give-up with one line and no coop line; the native part off: one line,
-- no hint.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Phone=require('online.session.phone')
assert(Phone.WAIT==2)
local function rig()
    local r={reads=0,closes=0,opened=0,lines={},screen='closed',answer='asked'}
    r.phone=Phone.new({
        state=function() r.reads=r.reads+1; return r.screen end,
        close=function() r.closes=r.closes+1; return r.answer end,
        open_line=function() r.opened=r.opened+1 end,
        log=function(line) r.lines[#r.lines+1]=line end})
    return r
end

-- Away from a booth: no read, no hint, a press is not the phone's.
local r=rig()
r.phone.pass(1,false)
assert(r.reads==0 and r.phone.hint()==nil and r.phone.press(1.1)==false and r.closes==0)

-- At a booth with the screen shut: read, no hint.
r.phone.pass(1.25,true)
assert(r.reads==1 and r.phone.hint()==nil)

-- R2 opens SB's screen at 1.3: no pass saw it open yet, so the same press is SB's.
assert(r.phone.press(1.3)==false and r.closes==0)
r.screen='open'
r.phone.pass(1.5,true)
local h=r.phone.hint()
assert(type(h)=='table' and h.phone==true)
-- A press in the same instant as the pass that first saw it: not earlier, so still SB's.
assert(r.phone.press(1.5)==false and r.closes==0)
-- R2 again later: SB's close asked once, the hint gone, a second press swallowed with no second ask.
assert(r.phone.press(1.6)==true and r.closes==1 and r.phone.hint()==nil)
assert(r.phone.press(1.7)==true and r.closes==1)
-- Still closing at the next pass: nothing opened yet.
r.screen='closing'
r.phone.pass(1.75,true)
assert(r.opened==0)
-- Closed: the coop line opens once.
r.screen='closed'
r.phone.pass(2.25,true)
assert(r.opened==1)
r.phone.pass(2.5,true)
assert(r.opened==1 and r.phone.hint()==nil and r.phone.press(2.6)==false and r.closes==1)

-- The screen closed by Circle between two passes: SB's close does nothing, the press is not the phone's.
r=rig()
r.screen='open'
r.phone.pass(1,true)
r.screen,r.answer='closed','none'
assert(r.phone.press(1.1)==false and r.closes==1 and r.phone.hint()==nil)
r.phone.pass(1.25,true)
assert(r.opened==0)

-- EVE walks off with the screen open (a warp from it): the hint goes, a press is not the phone's.
r=rig()
r.screen='open'
r.phone.pass(1,true)
r.phone.pass(1.25,false)
assert(r.phone.hint()==nil and r.phone.press(1.3)==false and r.closes==0)

-- Busy or closing: no hint, no close.
r=rig()
r.screen='busy'
r.phone.pass(1,true)
assert(r.phone.hint()==nil and r.phone.press(1.1)==false and r.closes==0)

-- The screen never closes: one line at 2 s, no coop line, then the press is free again.
r=rig()
r.screen='open'
r.phone.pass(1,true)
assert(r.phone.press(1.1)==true)
r.screen='closing'
r.phone.pass(2.9,true)
assert(r.opened==0)
local before=#r.lines
r.phone.pass(3.1,true)
assert(r.opened==0 and #r.lines==before+1)
assert(r.lines[#r.lines]=='phone: SB\'s phone screen still closing 2 s after its close: the coop line stays shut',
    r.lines[#r.lines])
r.phone.pass(3.35,true)
assert(#r.lines==before+1)

-- The native part off: one line for the run, no hint.
r=rig()
r.screen='off'
r.phone.pass(1,true)
r.phone.pass(1.25,true)
assert(r.phone.hint()==nil and r.phone.press(1.3)==false and r.closes==0)
local offs=0
for _,line in ipairs(r.lines) do if line:find('off',1,true) then offs=offs+1 end end
assert(offs==1,table.concat(r.lines,'\n'))
-- nil (an older DLL without sbo_phone): the same.
r=rig()
r.screen=nil
r.phone.pass(1,true)
assert(r.phone.hint()==nil and #r.lines==1)

print('online.session.phone_test ok')
