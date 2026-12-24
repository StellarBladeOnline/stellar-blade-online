-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/wiring.lua's missions screen, through main.lua (fixture.lua): Missions in Adam's talk opens it, the talk
-- box gone and the input the screen's; it is open_screen() and takes the keys (E and Q step the tier) and the pad's;
-- the emblems are imported from the mod folder, one a tick, in Online only and again once the engine freed them;
-- Start asks story.escalation; sbo ui reset and sbo off close it; with the UI kit without the screen's view, Missions
-- opens the page on the SBO menu's Modes tab.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local View=require('story.adam.ui.missions.view')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
FName=function(s) return s end
local Keep=require('core.keep')
Keep.get,Keep.serves=function(p) return p end,function() return true end
local function engine(t) t.type=function() return 'UObject' end t.IsValid=function() return true end return t end
package.loaded['story.adam.body.game']={load=function(p) return p.asset and engine({p.path}) or false end,spawn=function() end,
    holo=function() end,pod=function() end,same=function() return true end,remove=function() end,sweep=function() end}
local U=require('core.unreal')
local files,made,find,controller={},{},U.find,U.controller
U.find=function(p)
    if p~='/Script/Engine.Default__KismetRenderingLibrary' then return find(p) end
    return engine({ImportFileAsTexture2D=function(_,_,path)
        files[#files+1]=path
        made[#made+1]=engine({name='Texture2D /Engine/Transient.Texture2D_'..#files})
        made[#made].GetFullName=function(t) return t.name end
        return made[#made]
    end})
end
U.controller=function() return controller() or engine({}) end
load_main(true)
assert(not M.off_modules['story.adam'],tostring(M.off_modules['story.adam']))
local online=false
M.online=function() return online end
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..
    'mission_starts=100000000000000\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
M.link.me=function() return 'Tester' end
M.classes={state=function() return 'vitalist' end}
M.tell=function() end
local asked={}
M.escalation={result=function() end,top=function() return 2 end,run=function() end,resumable=function() end,invite=function() end,
    open=function(i) return i==1 end,done_at=function() return false end,name=function() end,framing=function() return true end,
    mark_framing=function() end,start=function(i,t) asked[#asked+1]=i..'@'..t return true end}
local frames={}
LoopInGameThreadWithDelay=function(_,f) -- The screen's only: other modules start loops too.
    if debug.getinfo(f,'S').source:find('missions[/\\]view.lua') then frames[#frames+1]=f end
end
kit_ready=true
local function pass(n)
    for _=1,n do
        clock=clock+0.25
        M.adam_talk.tick()
        for i=#frames,1,-1 do if frames[i]() then table.remove(frames,i) end end
    end
end
pass(3); assert(#files==0,'no emblem outside Online')
online=true; pass(9); assert(#files==7 and files[1]:find('story\\adam\\ui\\missions\\emblems\\dawn.png',1,true),files[1])
-- a map change: a new root, the old one's textures freed and other objects at their addresses. Imported again, once.
do
    local built=kit_views[View.GROUP]
    built.emblem={}; pass(9); assert(#files==7,'a new root alone: the kept ones')
    for _,t in ipairs(made) do t.name='WidgetBlueprintGeneratedClass /Game/Map/WB_Other.WB_Other' end
    built.emblem={}; pass(9); assert(#files==14,'freed emblems: '..#files)
    for i=1,6 do assert(built.tiers[i].emblem.t==made[7+i],'tier '..i) end
end
-- his talk, to Missions
local function to_screen()
    assert(M.adam.talk()); pass(1)
    for _=1,8 do if not kit_shown[View.GROUP] then M.adam_talk.nav('select') pass(1) end end
    assert(kit_shown[View.GROUP] and M.adam_talk.is_open() and M.open_screen()==M.adam_talk)
end
to_screen()
assert(not kit_shown.adam_talk and kit_input and kit_holder==View.GROUP,'the box gone, the input the screen\'s')
local v=kit_views[View.GROUP]
assert(v.title.s==W.adam.screen.title and v.squad[1].name.s=='Tester' and v.squad[1].line.s==W.classes.names.vitalist)
assert(v.tier.name.s==W.difficulty[2])
key('Q'); assert(v.tier.name.s==W.difficulty[1],'Q: the tier before'); key('E'); assert(v.tier.name.s==W.difficulty[2])
pass(2); key('SPACE'); key('SPACE'); assert(asked[1]=='1@2' and not M.adam_talk.is_open(),'Start asks, the screen closes')
pass(4); assert(not kit_input and not kit_shown[View.GROUP] and #frames==0)
-- sbo ui reset, sbo off
to_screen(); M.ui_reset(); assert(not M.adam_talk.is_open() and not kit_shown[View.GROUP]); pass(4)
to_screen(); M.off=true; pass(1); assert(not M.adam_talk.is_open() and not kit_shown[View.GROUP]); M.off=nil; pass(4)
-- no view of the screen: his page on the menu
local paged=0
M.menu.toggle=function(tab,page) assert(tab=='modes' and page==M.adam_page); paged=paged+1 return true end
kit_views[View.GROUP]=nil
assert(M.adam.talk()); pass(1)
for _=1,8 do if paged==0 then M.adam_talk.nav('select') pass(1) end end
assert(paged==1 and not kit_shown[View.GROUP])
io.stdout:write('adam missions wiring_test ok\n')
