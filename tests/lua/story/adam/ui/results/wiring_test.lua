-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/wiring.lua's results page, through main.lua (fixture.lua): shows_results() is true while the kit can show
-- it. A result opens it in SBO Xion only, with the HUD shown, no Play loading, no warp, no other screen and no box
-- open. The run is marked seen once. It is open_screen(), Enter closes it; the class emblem comes from
-- ui/results/emblems. sbo adam results opens it with made-up values and marks nothing; sbo ui reset and sbo off close it.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local Where=require('core.where')
local W=require('ui.text').en
local View=require('story.adam.ui.results.view')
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
local files,find,controller={},U.find,U.controller
U.find=function(p)
    if p~='/Script/Engine.Default__KismetRenderingLibrary' then return find(p) end
    return engine({ImportFileAsTexture2D=function(_,_,path)
        files[#files+1]=path
        return engine({GetFullName=function() return path end})
    end})
end
U.controller=function() return controller() or engine({}) end
load_main(true)
assert(not M.off_modules['story.adam'],tostring(M.off_modules['story.adam']))
local map,warp='/game/sbo_world/xion_p','idle'
Where.me=function() return {map=map,at={X=0,Y=0,Z=0}} end
M.online=function() return true end
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..
    'engine=ok warp='..warp..'\nmission_starts=100000000000000\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
M.classes={state=function() return 'vitalist' end}
M.tell=function() end
local result,seen=nil,{}
M.escalation={top=function() return 1 end,run=function() end,resumable=function() end,invite=function() end,
    open=function(i) return i==1 end,done_at=function() return false end,name=function() end,framing=function() return true end,
    mark_framing=function() end,start=function() return true end,result=function() return result end,
    result_seen=function(r) seen[#seen+1]=r result=nil end}
local frames={}
LoopInGameThreadWithDelay=function(_,f) -- The page's only: other modules start loops too.
    if debug.getinfo(f,'S').source:find('results[/\\]view.lua') then frames[#frames+1]=f end
end
kit_ready=true
local function pass(n)
    for _=1,n do
        clock=clock+0.25
        M.adam_talk.tick()
        for i=#frames,1,-1 do if frames[i]() then table.remove(frames,i) end end
    end
end
local function first() return {run='r1',mission=2,tier=1,verdict='ok',first=true,xp=400,opened={3},members={},home=true} end
assert(M.adam.shows_results()==true)
M.off=true; assert(M.adam.shows_results()==false); M.off=nil
local kit_off=M.kit.off
M.kit.off=function() return true end; assert(M.adam.shows_results()==false); M.kit.off=kit_off

-- what keeps it from opening, each alone
M.hud_shown=true
result=first()
local function kept(what) pass(3); assert(not M.adam_talk.is_open() and #seen==0,what) end
map='/game/art/bg/worldmap/x_p'; kept('another map'); map='/game/sbo_world/xion_p'
warp='busy'; kept('a warp'); warp='idle'
M.hud_shown=false; kept('the HUD hidden'); M.hud_shown=true
local loading=M.entry_flow.loading
M.entry_flow.loading=function() return true end; kept('a Play loads'); M.entry_flow.loading=loading
for _,k in ipairs({'approval','lobby','code_box','box','saves_ui','wheel','sanction_card'}) do
    local had=rawget(M,k)
    M[k]=setmetatable({is_open=function() return true end},{__index=had}); kept(k); M[k]=had
end
-- Their modules stand in uses: modules_test.py sees plain reads only.
local uses=table.concat(dofile('mod/StellarBladeOnline/Scripts/story/adam/wiring.lua').uses,' ')
for _,name in ipairs({'online.session','online.lobby','online.saves','online.notices'}) do
    assert(uses:find(name,1,true),name..' is read and not in uses')
end
local open_screen=M.open_screen
M.open_screen=function() return {} end; kept('another screen of ours'); M.open_screen=open_screen
local paused,held=M.kit.paused,M.kit.menu_held
M.kit.paused=function() return true end; kept('paused'); M.kit.paused=paused
M.kit.menu_held=function() return true end; kept('a menu of the game'); M.kit.menu_held=held
-- nothing in the way: the class emblem from its own folder, once
pass(3)
assert(M.adam_talk.is_open() and M.open_screen()==M.adam_talk and seen[1]=='r1' and #seen==1 and kit_shown[View.GROUP])
assert(kit_input and kit_holder==View.GROUP)
local class=0
for _,f in ipairs(files) do if f:find('story\\adam\\ui\\results\\emblems\\vitalist.png',1,true) then class=class+1 end end
assert(class==1)
local v=kit_views[View.GROUP]
assert(v.kicker.s==W.adam.screen.memory:format(2) and v.xp.n.s=='+400')
pass(2); key('SPACE'); assert(not M.adam_talk.is_open()); pass(4)
assert(not kit_input and not kit_shown[View.GROUP] and #frames==0 and #seen==1)
-- the test word
local ok,said=M.commands.adam('results','13')
assert(ok and said=='adam results: mission 13, made-up values' and M.adam_talk.is_open() and #seen==1)
assert(v.kicker.s==W.adam.screen.memory:format(13) and v.name~=nil)
ok,said=M.commands.adam('results'); assert(ok==false and said=='adam results: busy')
M.ui_reset(); assert(not M.adam_talk.is_open() and not kit_shown[View.GROUP]); pass(4)
assert(M.commands.adam('results') and M.adam_talk.is_open())
M.off=true; pass(1); assert(not M.adam_talk.is_open() and not kit_shown[View.GROUP] and not kit_input); M.off=nil
io.stdout:write('adam results wiring_test ok\n')
