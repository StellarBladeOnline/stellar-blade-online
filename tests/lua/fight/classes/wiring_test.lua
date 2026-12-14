-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wiring.lua through main.lua (fixture.lua): the module is on, its exports are set, sbo class is a word
-- and its page is on the SBO menu's Modes tab on a coop save. One file a coop save, kept over a Lua reload. No class
-- and no page on the player's own save, in Online, before the Steam link, after sbo off; with no native link sbo class
-- still answers. The tools' rows (export class_rows) are ticked at each 250 ms pass with sbo off's flag and asked at
-- the title only, with whether the save files are the coop ones.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
local files,status={},''
local function load(link)
    load_main(link)
    assert(not M.off_modules['fight.classes'],tostring(M.off_modules['fight.classes']))
    if not M.link then return end
    M.link.status=function() return status end
    M.link.read_file=function(n) return files[n] end
    M.link.write_file=function(n,text) files[n]=text; return true end
end
local COOP='mod=x steamid=7656\nslot=coop index=2 marker=none saves=coop\n'
status=COOP
load(true)
assert(M.classes~=Loader.STUB and M.classes_page~=Loader.STUB and type(M.commands.class)=='function')
assert(M.classes.state()==nil and M.classes_page.title(W)=='Class')
assert(M.run('class','pick','lancer')==true and M.classes.state()=='lancer')
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
-- the page stands on the Modes tab
local modes
for _,tab in ipairs(M.hub_tabs()) do if tab.id=='modes' then modes=tab end end
assert(modes.title(W)==W.hub.tabs.modes)
-- another coop save, then the first again after a Lua reload
status=COOP:gsub('index=2','index=0')
assert(M.classes.state()==nil and M.run('class','pick','tachyon')==true)
assert(files['sbo-class-7656-0.txt']=='v1 class=tachyon\n')
status=COOP
load(true)
assert(M.classes.state()=='lancer')
-- where classes are off: the state says why, the page has no title and nothing is written
local function refused(why,text)
    local id,no=M.classes.state()
    assert(id==nil and no==why,tostring(no))
    assert(M.classes_page.title(W)==nil)
    local ok,no2=M.classes.pick('vitalist')
    assert(ok==false and no2==why)
    local ran,said=M.run('class','pick','vitalist')
    assert(ran==false and said:find(text,1,true),said)
end
status='mod=x steamid=7656\nslot=main index=2 marker=none saves=main\n'
refused('save','coop save only')
status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'
refused('online','is refused in Online')
status=COOP:gsub('saves=coop','saves=online') -- The Online save's name in use until the game restarts.
refused('online','is refused in Online')
status='slot=coop index=2 marker=none saves=coop\n'
refused('link','Steam link')
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
status=COOP
M.off=true
refused(M.OFF,M.OFF)
M.off=false
-- The tools' rows
load(true)
local rows=M.class_rows
assert(rows and rows~=Loader.STUB and rows.ready()==false)
local ticks,titles={},{}
rows.tick=function(off) ticks[#ticks+1]=off end
rows.title=function(shown,coop) titles[#titles+1]={shown,coop} end
quarter()
assert(#ticks==1 and ticks[1]==false,tostring(ticks[1]))
assert(#titles==0 or titles[#titles][1]==false,'no title')
at_title,saves_info=true,{saves='coop'}
quarter()
assert(#ticks==2 and titles[#titles][1]==true and titles[#titles][2]==true)
saves_info={saves='main'}
quarter()
assert(titles[#titles][1]==true and titles[#titles][2]==false)
local before=#titles
M.off=true
quarter()
assert(ticks[#ticks]==true and #titles==before,'asked after sbo off')
M.off=false
at_title,saves_info=false,{}
load(false)
assert(M.link==nil)
local id,no=M.classes.state()
assert(id==nil and no=='link' and M.classes_page.title(W)==nil)
assert(M.run('class')==true)
io.stdout:write('classes wiring_test ok\n')
