-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/ui/notice.lua over a fake kit and fake state: the open line in a solo run while hosting unlinked, its
-- count of a run's places. No line while the run takes no one. Nothing when linked, in a menu,
-- in a menu held while the world runs on (no_pause), in photo mode (no world HUD), in a cutscene (game paused), as a
-- guest or with no link. Nothing after a HUD error.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Notice=require('online.modes.sp.ui.notice')

local function fake()
    local f={mode='host',linked=false,installed=true,off=false,door=true,world=true,paused=false,held=false,shown={},
        groups={},places={},party={}}
    local kit={}
    function kit.add(name,place,build)
        local b={text=function()
            local t={}
            t.set=function(s) t.text=s; if name=='sp_notice' then f.line=s end end
            t.color=function(c) t.look=c end
            return t
        end}
        f.places[name],f.groups[name]=place,build(b)
        if name=='sp_notice' then f.place=place end
    end
    function kit.view(name) return f.groups[name] end
    function kit.show(name,on) f.shown[name]=on end
    function kit.paused() return f.paused end
    function kit.menu_held() return f.held end
    function kit.language() return 'en' end
    function kit.off() return false end
    f.notice=Notice.new({
        kit=function() return kit end,
        theme={text=0,grey=1,error=2},
        party=function() return f.party end,
        settings={ui_language='english'},
        cap=2,
        status=function() return {mode=f.mode,linked=f.linked} end,
        installed=function() return f.installed end,
        off=function() return f.off end,
        door=function() return f.door end,
        world=function() return f.world end,
        log=function(m) f.logged=m end,
    })
    return f
end

-- open_text_in_solo_run: the count's cap is the run's.
local f=fake()
f.notice.tick()
assert(f.line=='SP host \u{B7} open to join (1/2)',tostring(f.line))
assert(f.shown.sp_notice==true)
assert(f.place.pivot.X==1,'right edge: pivot on the right')
assert(f.place.x+f.place.w==3840-96,'right edge: x+w')

-- hidden_when_closed: no run, a run for me only or one past its last wave to join in shows no line.
f=fake(); f.door=false
f.notice.tick()
assert(f.shown.sp_notice==false and f.line==nil,tostring(f.line))

-- hidden_when_linked_or_menu
local function hidden(set)
    local g=fake(); set(g); g.notice.tick()
    assert(g.shown.sp_notice==false,'shown')
end
hidden(function(g) g.linked=true end)
hidden(function(g) g.paused=true end)  -- menu or cutscene: the game is paused
hidden(function(g) g.held=true end)  -- a menu held while the world runs on (no_pause)
hidden(function(g) g.world=false end)  -- title screen or own photo mode
hidden(function(g) g.mode='guest' end)
hidden(function(g) g.mode='none' end)
hidden(function(g) g.installed=false end) -- an SBO host without Survival Protocol
hidden(function(g) g.off=true end)
-- sbo off takes a shown line away.
f=fake(); f.notice.tick(); assert(f.shown.sp_notice==true)
f.off=true; f.notice.tick(); assert(f.shown.sp_notice==false)
-- It goes when the state changes.
f=fake(); f.notice.tick(); assert(f.shown.sp_notice==true)
f.linked=true; f.notice.tick(); assert(f.shown.sp_notice==false)
f.linked=false; f.notice.tick(); assert(f.shown.sp_notice==true)
-- the_group: under the waiting notice, above SP's roster (y 330), a line for each other player. A free line is empty.
-- Hidden with no one, in a menu and after sbo off.
f=fake(); f.linked=true; f.notice.tick()
assert(f.shown.sp_party==false and f.shown.sp_notice==false)
local at,line=f.places.sp_party,f.places.sp_notice
assert(at.y>=line.y+line.h and at.y+at.h<=330 and at.x==line.x)
f.party={{name='Ada',hp=82,key='fight'},{name='Bea',key='down'},{name='',key='back'}}; f.notice.tick()
local rows=f.groups.sp_party
assert(f.shown.sp_party==true and rows[1].text=='Ada \u{B7} 82 % \u{B7} fighting' and rows[1].look==0,rows[1].text)
assert(rows[2].text=='Bea \u{B7} DOWN' and rows[2].look==2 and rows[3].text=='Partner \u{B7} reconnecting' and rows[3].look==1)
f.party={{name='Ada',hp=5,key='wait'}}; f.notice.tick()
assert(rows[1].text=='Ada \u{B7} 5 % \u{B7} waiting' and rows[2].text=='' and rows[3].text=='')
f.held=true; f.notice.tick(); assert(f.shown.sp_party==false); f.held=false; f.notice.tick(); assert(f.shown.sp_party)
f.off=true; f.notice.tick(); assert(f.shown.sp_party==false)
-- Without a kit nothing is read.
local g=Notice.new({kit=function() return nil end,status=function() error('read') end})
g.tick()
-- A HUD error logs once and stops it.
g=fake(); g.notice=Notice.new({kit=function() error('boom') end,log=function(m) g.logged=m end})
g.notice.tick(); assert(g.logged and g.logged:find('boom')); g.logged=nil
g.notice.tick(); assert(not g.logged)
io.stdout:write('online.modes.sp ui notice_test ok\n')
