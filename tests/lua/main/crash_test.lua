-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The crash reports' question through main.lua with crash_reports=ask (online/crash/ask.lua, ui/kit/guide.lua and
-- online/saves/saves.lua for real on fixture.lua's fake kit): the guide, then this question, then the coop saves'
-- question. The pad, the keys and the mouse each reach both answers; sbo ui reset and sbo off write nothing.
dofile('tests/lua/main/fixture.lua')
local function pad(...) for _,e in ipairs({...}) do pd.q[#pd.q+1]=e end; loops[1].f() end -- 1 up, 2 down, 5 A, 6 B.
local function focus() for _,r in ipairs(kit_views.crash.rows) do if r.st=='focus' then return r.l end end end
local function start()
    settings_text,status_text,link_mode,in_world,at_title='chat=on\ncrash_reports=ask\n',plain,'none',false,true
    saves_info={saves='main',convert='idle',slot='none',steamid='76561198000000001'}
    load_main(true)
    kit_ready=true; quarter()
end
local function opened()
    start()
    assert(kit_shown.crash and not kit_shown.guide and not kit_shown.saves and kit_holder=='crash')
    assert(focus()=="Don't send")
end
local function answered(value,how)
    assert(not kit_shown.crash and settings_text=='chat=on\ncrash_reports='..value..'\n',how..': '..settings_text)
    clock=clock+0.25; loops[1].f(); quarter()
    assert(not kit_shown.crash and kit_shown.saves and kit_holder=='saves',how..': the coop saves\' question then')
    sbo('ui','reset')
end

-- The order at the first run: the guide, this question, the coop saves' question.
link_files['sbo-guide.txt']=nil
start()
assert(kit_shown.guide and not kit_shown.crash and not kit_shown.saves,'The guide first')
quarter(); quarter(); assert(not kit_shown.crash and not kit_shown.saves,'Both wait for it')
key('ESCAPE'); quarter()
assert(kit_shown.crash and not kit_shown.saves and kit_holder=='crash','Then the crash reports\' question')
quarter(); quarter(); assert(not kit_shown.saves,'The coop saves\' question waits for it')
key('ESCAPE'); answered('off','Esc')

link_files['sbo-guide.txt']='x\n'
-- The pad.
opened(); pad(5); assert(kit_shown.crash,'A in its first second: nothing')
clock=clock+1; pad(2); assert(focus()=='Send crash reports'); pad(5); answered('on','the pad: down, A')
opened(); pad(1); pad(1); clock=clock+1; pad(5); answered('off','the pad: A on the first row')
opened(); pad(6); answered('off','the pad: B')
-- The keys.
opened(); key('DOWN_ARROW'); assert(focus()=='Send crash reports')
clock=clock+1; key('RETURN'); answered('on','the arrow, Enter')
opened(); key('S'); key('W'); clock=clock+1; key('SPACE'); answered('off','S, W, Space')
-- The mouse.
for i,value in ipairs({'off','on'}) do
    opened(); clock=clock+1
    kit_views.crash.rows[i].hover=true; key('LEFT_MOUSE_BUTTON'); answered(value,'a click on row '..i)
end
-- sbo ui reset and sbo off: nothing written; not asked again in this Lua load.
local ASK='chat=on\ncrash_reports=ask\n'
opened(); sbo('ui','reset'); assert(not kit_shown.crash and settings_text==ASK)
quarter(); assert(not kit_shown.crash and settings_text==ASK)
opened(); sbo('off'); key('ESCAPE'); assert(settings_text==ASK,'sbo off: its keys do nothing')
io.stdout:write('crash_test ok\n')
