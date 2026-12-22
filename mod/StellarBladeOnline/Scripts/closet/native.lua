-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's own entry points of StellarBladeOnline.dll (native/src/closet), bound once by closet/wiring.lua's new
-- and set on M as the closet's exports. main/boot.lua keeps the ones other modules read (the emote wheel's reads, the
-- mouse wheel). M.folder unknown or the DLL not loaded: each export below stays as the comments say for an older DLL.
return function(M)
local log=M.log
local dll=M.folder and M.folder..'\\StellarBladeOnline.dll'
local loaded,why=false,'mod folder unknown'
if dll and package and package.loadlib then loaded,why=package.loadlib(dll,'*') end
-- The pad reads: M.pad_bits() X, L3, R3 and Back held as bits, 1 X, 2 L3, 4 R3, 8 Back (sbo_padbits, 16 arguments:
-- 1 + the bits, 1 not in front; an older DLL never gives 8). M.pad_levels() the right stick's x and y (-1 to 1, up and
-- right positive), the left and right triggers (0 to 1) and the left stick's x and y (-1 to 1), from six sbo_levels
-- calls of 390 arguments (1 + 65 * which + a level of 0 to 64, which 0 to 5 in that order; at rest not in front). An
-- older DLL without them: said once, both nil.
-- The closet camera's held keys: M.held_keys() the keys and mouse buttons held as bits, 1 right mouse, 2 middle mouse,
-- 4 Shift, 8 I, 16 J, 32 K, 64 L, 128 U, 256 O, 512 left mouse (sbo_keys, 1024 arguments: 1 + the bits, 1 not in
-- front; an older DLL never gives 512). UE4SS's binds see a key's press only. An older DLL without it: said once, nil.
-- M.nav_held() the menu keys held now as bits, 1 up (Up arrow, W, Z), 2 down (Down arrow, S), 4 left (Left arrow, A,
-- Q), 8 right (Right arrow, D), 0 none (sbo_nav, 16 arguments: 1 + the bits, 1 not in front; an older DLL never gives
-- 4 or 8). An older DLL without it: said once, nil. M.nav_presses() the Up and Down arrow presses since the last call,
-- as up and down (0 to 16 each, the rest at the next call), counted from the game window's key messages: UE4SS's binds
-- miss a press shorter than their poll (sbo_navpress, 290 arguments: 2 + up + 17 * down; 1 not in front or no
-- subclass of the game window, then nil). An older DLL without it: said once, nil. M.nav_presses_drop() forgets every
-- press counted so far, a closet page opening (sbo_navdrop, 1 argument; it drops the left clicks too); an older DLL
-- without it: said once, nil.
-- M.left_clicks() the left mouse button presses since the last call, then its double clicks (0 to 16 each, the rest at
-- the next call), counted from the game window's messages: UE4SS's left mouse bind ran no click on the closet's pages
-- in a game check. A double click is the second press of an OS double click (WM_LBUTTONDBLCLK), never a press
-- (sbo_clicks, 290 arguments: 2 + the presses + 17 * the doubles; 1 not in front or no subclass of the game window,
-- then nil; an older DLL gives no double). An older DLL without it: said once, nil.
M.pad_bits,M.pad_levels,M.held_keys,M.nav_held=nil,nil,nil,nil
M.nav_presses,M.nav_presses_drop,M.left_clicks=nil,nil,nil
if loaded then
    local zeros={}
    for i=1,1024 do zeros[i]=0 end
    local fns,missing={},{}
    for _,name in ipairs({'sbo_padbits','sbo_levels','sbo_keys','sbo_nav','sbo_navpress','sbo_navdrop',
        'sbo_clicks'}) do
        local f,fn_why=package.loadlib(dll,name)
        if type(f)=='function' then fns[name]=f else missing[name]=name..': '..tostring(fn_why) end
    end
    local closet=missing.sbo_padbits or missing.sbo_levels
    if closet then log('Native pad bits and levels unavailable: '..closet)
    else
        function M.pad_bits() return select('#',fns.sbo_padbits(table.unpack(zeros,1,16)))-1 end
        function M.pad_levels()
            local got={32,32,0,0,32,32}
            for _=1,6 do
                local n=select('#',fns.sbo_levels(table.unpack(zeros,1,390)))-1
                got[n//65+1]=n%65
            end
            return (got[1]-32)/32,(got[2]-32)/32,got[3]/64,got[4]/64,(got[5]-32)/32,(got[6]-32)/32
        end
    end
    if missing.sbo_keys then log('Native held keys unavailable: '..missing.sbo_keys)
    else function M.held_keys() return select('#',fns.sbo_keys(table.unpack(zeros,1,1024)))-1 end end
    if missing.sbo_nav then log('Native menu keys unavailable: '..missing.sbo_nav)
    else function M.nav_held() return select('#',fns.sbo_nav(table.unpack(zeros,1,16)))-1 end end
    if missing.sbo_navpress then log('Native arrow presses unavailable: '..missing.sbo_navpress)
    else
        function M.nav_presses()
            local n=select('#',fns.sbo_navpress(table.unpack(zeros,1,290)))-2
            if n>=0 then return n%17,n//17 end
        end
    end
    if missing.sbo_navdrop then log('Native arrow presses unavailable: '..missing.sbo_navdrop)
    else function M.nav_presses_drop() fns.sbo_navdrop(0) end end
    if missing.sbo_clicks then log('Native left clicks unavailable: '..missing.sbo_clicks)
    else
        function M.left_clicks()
            local n=select('#',fns.sbo_clicks(table.unpack(zeros,1,290)))-2
            if n>=0 then return n%17,n//17 end
        end
    end
end
-- The closet's hold on SB's Equipment and Hair Salon input (closet/equip/page.lua, native/src/closet/equip_hold.h), run
-- by the native part on the game thread: one export a level, n 0 (sbo_equip_hold_off: SB gets every action), 1
-- (_all: none but the pause key), 2 (_camera: none of the triggers and Cancel) or 3 (_pick: no Confirm, in the Hair
-- Salon neither trigger). How many of two arguments come back is the answer: 'set', or 'off' (not the pinned game build, sbo off, a
-- slot that would not swap, or after its fault). Another mod's hook in a slot stays: ours calls it. An older DLL
-- without the export: nil and why.
local HOLDS={[0]='sbo_equip_hold_off','sbo_equip_hold_all','sbo_equip_hold_camera','sbo_equip_hold_pick'}
local native_hold,hold_why={},{}
if loaded then
    for n,name in pairs(HOLDS) do native_hold[n],hold_why[n]=package.loadlib(dll,name) end
end
function M.pause_hold(n)
    local f=native_hold[n]
    if type(f)~='function' then
        return nil,'the native part has no '..tostring(HOLDS[n])..' ('..tostring(hold_why[n] or why)..')'
    end
    local got=select('#',f(0,0))
    if got==1 then return 'set' end
    if got==2 then return 'off' end
    return nil,HOLDS[n]..' answered '..got
end
-- The closet's top hold (closet/equip/page.lua's Custom and Stock sort, native/src/closet/equip_hold.h keeps_top):
-- while on, SB's UI_FaceButton_Top (its sort) is kept from SB and its presses counted. M.pause_top(on) answers as
-- M.pause_hold (sbo_equip_top_on or _off, 2 arguments). M.top_presses() the kept presses since the last call (0 to 16,
-- the rest at the next call; sbo_equip_top_read, 18 arguments: 2 + presses, 1 off then nil). An older DLL without
-- them: nil and why.
local TOPS={[true]='sbo_equip_top_on',[false]='sbo_equip_top_off',read='sbo_equip_top_read'}
local native_top,top_why={},{}
if loaded then
    for k,name in pairs(TOPS) do native_top[k],top_why[k]=package.loadlib(dll,name) end
end
function M.pause_top(on)
    local k=on==true -- Its own local: t[on==true] inside a concatenation read nil under Lua 5.4.5 here.
    local name,f=TOPS[k],native_top[k]
    if type(f)~='function' then
        return nil,'the native part has no '..name..' ('..tostring(top_why[k] or why)..')'
    end
    local got=select('#',f(0,0))
    if got==1 then return 'set' end
    if got==2 then return 'off' end
    return nil,name..' answered '..got
end
function M.top_presses()
    local f=native_top.read
    if type(f)~='function' then return nil,'the native part has no sbo_equip_top_read' end
    local got=select('#',f(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0))
    if got>=2 then return got-2 end
    return nil,'sbo_equip_top_read answered '..got
end
-- The page presses (closet/equip/page.lua pages its own lists, native/src/closet/equip_hold.h PagePresses): SB's L2
-- and R2 (UI_LeftTrigger and UI_RightTrigger, pad or SB's keys) kept by a hold level, and at any level the keys 1 and 3
-- from the game window's messages, a press once. M.page_presses() the presses since the last call as
-- up (L2) and down (R2), 0 to 16 each, the rest at the next call
-- (sbo_equip_page_read, 290 arguments: 2 + up + 17 * down, 1 off then nil). An older DLL without it: nil and why.
local PAGE_ZEROS={}
for i=1,290 do PAGE_ZEROS[i]=0 end
local page_read=loaded and package.loadlib(dll,'sbo_equip_page_read')
function M.page_presses()
    if type(page_read)~='function' then return nil,'the native part has no sbo_equip_page_read' end
    local n=select('#',page_read(table.unpack(PAGE_ZEROS)))-2
    if n>=0 then return n%17,n//17 end
    return nil,'sbo_equip_page_read answered 1'
end
-- The closet's stick hold (closet/equip/page.lua's camera mode, native/src/closet/equip_hold.h pauses_sticks): while
-- on, SB's right stick turns and zooms the studio no more (the closet camera pans with it). M.pause_sticks(on)
-- answers as M.pause_hold (sbo_equip_sticks_on or _off, 2 arguments). An older DLL without them: nil and why.
local STICKS={[true]='sbo_equip_sticks_on',[false]='sbo_equip_sticks_off'}
local native_sticks,sticks_why={},{}
if loaded then
    for k,name in pairs(STICKS) do
        native_sticks[k],sticks_why[k]=package.loadlib(dll,name)
    end
end
function M.pause_sticks(on)
    local k=on==true
    local name,f=STICKS[k],native_sticks[k]
    if type(f)~='function' then
        return nil,'the native part has no '..name..' ('..tostring(sticks_why[k] or why)..')'
    end
    local got=select('#',f(0,0))
    if got==1 then return 'set' end
    if got==2 then return 'off' end
    return nil,name..' answered '..got
end
-- The SBO menu's Closet row (closet/wiring.lua's closet_open, native/src/closet/pause_open.h), run by the native part
-- on the game thread: SB's pause menu asked for on its Equipment page. How many of four arguments come back is the
-- answer: 'opened' (SB took the request, or one already waits: the menu opens at its next UI tick unless SB's own check
-- there refuses), 'shown' (the menu was open: now on Equipment), 'locked' (nothing changed: SB's tab lock, not playing,
-- a cutscene or photo mode) or 'off' (not the pinned game build, sbo off, or after its fault). An older DLL without
-- the export: nil and why.
local OPEN={'opened','shown','locked','off'}
local native_open,open_why=nil,why
if loaded then native_open,open_why=package.loadlib(dll,'sbo_pause_open_equip') end
function M.pause_open_equip()
    if type(native_open)~='function' then
        return nil,'the native part has no sbo_pause_open_equip ('..tostring(open_why)..')'
    end
    local n=select('#',native_open(0,0,0,0))
    if OPEN[n] then return OPEN[n] end
    return nil,'sbo_pause_open_equip answered '..n
end
-- The closet's presets (closet/presets.lua): the game's equipped suit, hair, earring and face accessory of our EVE
-- (native/src/closet/sb_equip.h), read by the native part on the game thread, one character a call: how many of 129
-- arguments come back is 1 + the character, 1 at the text's end, 0 off (not the pinned game build, sbo off, or after
-- its fault). The text ('5=BS_05:0 8=- 10=- 11=-', 'none' with no EVE), or nil and why (off, an older DLL).
local native_sb,sb_why=nil,why
if loaded then native_sb,sb_why=package.loadlib(dll,'sbo_closet_sb') end
function M.closet_sb()
    if type(native_sb)~='function' then return nil,'the native part has no sbo_closet_sb ('..tostring(sb_why)..')' end
    local zeros,out={},{}
    for i=1,129 do zeros[i]=0 end
    for _=1,600 do -- The native text holds 511 characters at most.
        local n=select('#',native_sb(table.unpack(zeros)))
        if n==0 then return nil,'sbo_closet_sb is off (not the pinned game build, sbo off, or after its fault)' end
        if n==1 then return table.concat(out) end
        out[#out+1]=string.char(n-1)
    end
    return nil,'sbo_closet_sb gave no end'
end
end
