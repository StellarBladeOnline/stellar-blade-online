-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's own DLL entry points (closet/native.lua) over a fake package.loadlib: each export hands back as many of
-- its arguments as the native part would, after a check of how many it was given. An older DLL (missing export): one
-- log line or nil and why, nothing called.
local run=dofile('tests/lua/closet/run.lua')

-- f: the fake DLL's state. missing[name]: that export is not in the DLL. answer[name]: how many arguments come back
-- (a function of the call is asked each time). most[name]: how many arguments it must be given. calls: the names
-- called, in order.
local MOST={sbo_padbits=16,sbo_levels=390,sbo_keys=1024,sbo_nav=16,sbo_navpress=290,sbo_navdrop=1,
    sbo_clicks=290,sbo_equip_top_read=18,sbo_equip_page_read=290,sbo_pause_open_equip=4,sbo_closet_sb=129}
local function dll()
    local f={missing={},answer={},calls={},said={}}
    package.loadlib=function(path,name)
        assert(path=='X\\StellarBladeOnline.dll',tostring(path))
        if name=='*' then return true end
        if f.missing[name] then return nil,'not exported' end
        return function(...)
            local most=MOST[name] or 2
            assert(select('#',...)==most,name..': '..most..' arguments, the most it hands back')
            f.calls[#f.calls+1]=name
            local a=f.answer[name] or 1
            if type(a)=='function' then a=a() end
            return table.unpack({...},1,a)
        end
    end
    function f.load()
        local M={folder='X',log=function(m) f.said[#f.said+1]=m end}
        package.loaded['closet.native']=nil
        require('closet.native')(M)
        return M
    end
    function f.logged(line)
        for _,l in ipairs(f.said) do if l==line then return true end end
        return false
    end
    return f
end

run('native_test',{
    -- pause_hold: one export a level, 0 off, 1 all, 2 camera, 3 pick, each called with 2 arguments; 1 back is 'set',
    -- 2 'off', any other count nil and why. An older DLL without them: nil and why, nothing called.
    pause_hold_maps_the_answers=function()
        local f=dll()
        local M=f.load()
        ok(M.pause_hold(1)=='set' and M.pause_hold(0)=='set' and M.pause_hold(2)=='set' and M.pause_hold(3)=='set')
        eq(table.concat(f.calls,' '),
            'sbo_equip_hold_all sbo_equip_hold_off sbo_equip_hold_camera sbo_equip_hold_pick')
        f.answer.sbo_equip_hold_all=2; eq(M.pause_hold(1),'off')
        f.answer.sbo_equip_hold_all=0
        local word,why=M.pause_hold(1)
        eq(word,nil) eq(why,'sbo_equip_hold_all answered 0')
        f=dll()
        f.missing.sbo_equip_hold_all,f.missing.sbo_equip_top_on,f.missing.sbo_equip_top_read=true,true,true
        M=f.load()
        word,why=M.pause_hold(1)
        eq(word,nil) eq(why,'the native part has no sbo_equip_hold_all (not exported)')
        word,why=M.pause_top(true)
        eq(word,nil) eq(why,'the native part has no sbo_equip_top_on (not exported)')
        eq(M.top_presses(),nil) eq(#f.calls,0,'nothing called')
    end,
    -- The top hold (M.pause_top, M.top_presses): on and off as the levels; the presses are 2 less than the count back,
    -- 1 back (off) is nil.
    pause_top_counts_the_kept_presses=function()
        local f=dll()
        local M=f.load()
        ok(M.pause_top(true)=='set' and M.pause_top(false)=='set')
        f.answer.sbo_equip_top_on=2; eq(M.pause_top(true),'off')
        f.answer.sbo_equip_top_read=5; eq(M.top_presses(),3)
        f.answer.sbo_equip_top_read=2; eq(M.top_presses(),0)
        f.answer.sbo_equip_top_read=1; eq(M.top_presses(),nil)
        eq(table.concat(f.calls,' '),'sbo_equip_top_on sbo_equip_top_off sbo_equip_top_on sbo_equip_top_read'
            ..' sbo_equip_top_read sbo_equip_top_read')
    end,
    -- The page presses (M.page_presses): SB's kept L2 and R2 as up and down, 2 + up + 17 * down back; 1 back (off)
    -- and an older DLL without the export: nil and why.
    page_presses_reads_up_and_down=function()
        local f=dll()
        local M=f.load()
        f.answer.sbo_equip_page_read=2+3+17*2
        local up,down=M.page_presses()
        eq(up,3) eq(down,2)
        f.answer.sbo_equip_page_read=2; up,down=M.page_presses(); eq(up,0) eq(down,0)
        f.answer.sbo_equip_page_read=1; eq(M.page_presses(),nil)
        eq(#f.calls,3)
        f=dll()
        f.missing.sbo_equip_page_read=true
        M=f.load()
        local none,why=M.page_presses()
        eq(none,nil) eq(why,'the native part has no sbo_equip_page_read') eq(#f.calls,0,'nothing called')
    end,
    -- The stick hold (M.pause_sticks): on and off as the levels; an older DLL without it: nil and why.
    pause_sticks_maps_the_answers=function()
        local f=dll()
        local M=f.load()
        ok(M.pause_sticks(true)=='set' and M.pause_sticks(false)=='set')
        f.answer.sbo_equip_sticks_on=2; eq(M.pause_sticks(true),'off')
        eq(table.concat(f.calls,' '),'sbo_equip_sticks_on sbo_equip_sticks_off sbo_equip_sticks_on')
        f=dll()
        f.missing.sbo_equip_sticks_on=true
        local word,why=f.load().pause_sticks(true)
        eq(word,nil) eq(why,'the native part has no sbo_equip_sticks_on (not exported)')
    end,
    -- sbo_pause_open_equip called with 4 arguments; 1 back is 'opened', 2 'shown', 3 'locked', 4 'off', any other
    -- count nil and why. An older DLL without it: nil and why, nothing called.
    pause_open_equip_maps_the_answers=function()
        local f=dll()
        local M=f.load()
        for n,word in ipairs({'opened','shown','locked','off'}) do
            f.answer.sbo_pause_open_equip=n
            eq(M.pause_open_equip(),word,n)
        end
        eq(#f.calls,4)
        f.answer.sbo_pause_open_equip=0
        local word,why=M.pause_open_equip()
        eq(word,nil) eq(why,'sbo_pause_open_equip answered 0')
        f=dll()
        f.missing.sbo_pause_open_equip=true
        word,why=f.load().pause_open_equip()
        eq(word,nil) eq(why,'the native part has no sbo_pause_open_equip (not exported)')
        eq(#f.calls,0,'nothing called')
    end,
    -- sbo_closet_sb called with 129 arguments until it answers 1; each answer before is 1 + a character. Off (0 back):
    -- nil and why. An older DLL without it: nil and why.
    closet_sb_reads_the_text=function()
        local f=dll()
        local text,at='5=BS_05:0 8=- 10=- 11=-',0
        f.answer.sbo_closet_sb=function()
            at=at+1
            if at>#text then at=0; return 1 end
            return 1+text:byte(at)
        end
        local M=f.load()
        eq(M.closet_sb(),'5=BS_05:0 8=- 10=- 11=-')
        text='none'
        eq(M.closet_sb(),'none','a second read: a new text')
        f.answer.sbo_closet_sb=0
        local got,why=M.closet_sb()
        eq(got,nil) ok(why:find('is off',1,true),tostring(why))
        f=dll()
        f.missing.sbo_closet_sb=true
        got,why=f.load().closet_sb()
        eq(got,nil) eq(why,'the native part has no sbo_closet_sb (not exported)')
    end,
    -- M.pad_bits() gives X, L3, R3 and Back held as bits (1, 2, 4, 8) from sbo_padbits' 16 arguments, M.pad_levels()
    -- the right stick's x and y (-1 to 1), the triggers (0 to 1) and the left stick's x and y (-1 to 1) from six
    -- sbo_levels calls of 390, each answer saying which level it is. An older DLL without them: one log line, both
    -- nil.
    pad_bits_and_levels=function()
        local f=dll()
        local bits,levels,n=0,{1+32,1+65+32,1+130,1+195,1+260+32,1+325+32},0
        f.answer.sbo_padbits=function() return 1+bits end
        f.answer.sbo_levels=function() n=n+1; return levels[(n-1)%6+1] end
        local M=f.load()
        eq(M.pad_bits(),0,'nothing held')
        bits=5; eq(M.pad_bits(),5,'X and R3')
        bits=13; eq(M.pad_bits(),13,'X, R3 and Back')
        local rx,ry,lt,rt,lx,ly=M.pad_levels()
        ok(rx==0 and ry==0 and lt==0 and rt==0 and lx==0 and ly==0 and n==6,'at rest, in six calls')
        -- Out of order: each answer says which level it is.
        levels,n={1+130+64,1+195+16,1+325+64,1+64,1+65,1+260},0
        rx,ry,lt,rt,lx,ly=M.pad_levels()
        ok(rx==1 and ry==-1 and lt==1 and rt==0.25 and lx==-1 and ly==1,table.concat({rx,ry,lt,rt,lx,ly},' '))
        f=dll()
        f.missing.sbo_padbits=true
        M=f.load()
        ok(M.pad_bits==nil and M.pad_levels==nil and M.held_keys~=nil)
        ok(f.logged('Native pad bits and levels unavailable: sbo_padbits: not exported'),table.concat(f.said,'|'))
    end,
    -- M.held_keys() gives the bits of sbo_keys' 1024 arguments (1 right mouse, 2 middle mouse, 4 Shift, 8 I, 16 J,
    -- 32 K, 64 L, 128 U, 256 O, 512 left mouse). An older DLL without it: one log line, nil, the pad's reads still
    -- load.
    held_keys=function()
        local f=dll()
        local bits=0
        f.answer.sbo_keys=function() return 1+bits end
        local M=f.load()
        eq(M.held_keys(),0,'nothing held')
        bits=1+4+64; eq(M.held_keys(),69,'right mouse, Shift and L')
        bits=1023; eq(M.held_keys(),1023,'all ten: the left mouse too')
        f=dll()
        f.missing.sbo_keys=true
        M=f.load()
        ok(M.held_keys==nil and M.pad_bits~=nil)
        ok(f.logged('Native held keys unavailable: sbo_keys: not exported'),table.concat(f.said,'|'))
    end,
    -- M.nav_held() gives the bits of sbo_nav's 16 arguments (1 up, 2 down, 4 left, 8 right). An older DLL without
    -- it: one log line, nil.
    nav_held=function()
        local f=dll()
        local bits=0
        f.answer.sbo_nav=function() return 1+bits end
        local M=f.load()
        eq(M.nav_held(),0,'nothing held')
        bits=2; eq(M.nav_held(),2,'down held')
        bits=3; eq(M.nav_held(),3,'both')
        bits=12; eq(M.nav_held(),12,'left and right held (a slider repeat)')
        f=dll()
        f.missing.sbo_nav=true
        M=f.load()
        ok(M.nav_held==nil and M.held_keys~=nil)
        ok(f.logged('Native menu keys unavailable: sbo_nav: not exported'),table.concat(f.said,'|'))
    end,
    -- M.nav_presses() gives up and down from sbo_navpress's 290 arguments (2 + up + 17 * down), nil while it answers
    -- 1 (not in front, no subclass). M.nav_presses_drop(): sbo_navdrop forgets every press counted so far. An older
    -- DLL without them: one log line each, nil.
    nav_presses=function()
        local f=dll()
        f.answer.sbo_navpress=2
        local M=f.load()
        local u,d=M.nav_presses()
        ok(u==0 and d==0,'no press')
        f.answer.sbo_navpress=2+3+17*16
        u,d=M.nav_presses()
        ok(u==3 and d==16,'3 up, 16 down: '..tostring(u)..' '..tostring(d))
        f.answer.sbo_navpress=1
        eq(M.nav_presses(),nil,'not in front: nil')
        M.nav_presses_drop()
        eq(f.calls[#f.calls],'sbo_navdrop','dropped once')
        f=dll()
        f.missing.sbo_navpress,f.missing.sbo_navdrop=true,true
        M=f.load()
        ok(M.nav_presses==nil and M.nav_presses_drop==nil and M.nav_held~=nil,'no count without the exports')
        ok(f.logged('Native arrow presses unavailable: sbo_navpress: not exported'),table.concat(f.said,'|'))
        ok(f.logged('Native arrow presses unavailable: sbo_navdrop: not exported'),table.concat(f.said,'|'))
    end,
    -- M.left_clicks() gives the presses and the double clicks from sbo_clicks's 290 arguments (2 + the presses + 17 *
    -- the doubles), nil while it answers 1 (not in front, no subclass). An older DLL without it: one log line, nil.
    left_clicks=function()
        local f=dll()
        f.answer.sbo_clicks=2
        local M=f.load()
        local c,d=M.left_clicks()
        eq(c,0,'no press'); eq(d,0,'no double')
        f.answer.sbo_clicks=2+16; eq(M.left_clicks(),16,'16 presses')
        f.answer.sbo_clicks=2+1+17; c,d=M.left_clicks()
        eq(c,1,'a press'); eq(d,1,'and a double click')
        f.answer.sbo_clicks=2+16+17*16; c,d=M.left_clicks()
        eq(c,16,'16 presses'); eq(d,16,'16 double clicks')
        f.answer.sbo_clicks=1; eq(M.left_clicks(),nil,'not in front: nil')
        f=dll()
        f.missing.sbo_clicks=true
        M=f.load()
        ok(M.left_clicks==nil and M.nav_presses~=nil,'no count without the export')
        ok(f.logged('Native left clicks unavailable: sbo_clicks: not exported'),table.concat(f.said,'|'))
    end,
    -- No DLL (the mod folder unknown): every export stays nil or answers nil and why.
    no_dll_no_exports=function()
        local f=dll()
        local M={log=function(m) f.said[#f.said+1]=m end}
        package.loaded['closet.native']=nil
        require('closet.native')(M)
        ok(M.pad_bits==nil and M.held_keys==nil and M.left_clicks==nil)
        local word,why=M.pause_hold(1)
        eq(word,nil) ok(why:find('mod folder unknown',1,true),tostring(why))
        eq(#f.calls,0)
    end,
})
