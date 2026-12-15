-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The day/night cycle through main.lua (fixture.lua's fake world/daynight/daynight.lua; world/daynight/daynight_test
-- tests the module): what it is built with (the native asks and status, the setting, SB's state it reads, the plugin's
-- path, the star material from the keep), its 250 ms pass with sbo off, sbo daynight and its words.
dofile('tests/lua/main/fixture.lua')
local USE='[SBO] STOP: Use: sbo daynight [on | off | status | hour <h> | light <n>]\n'
settings_text,status_text,in_world='',plain,true
local Floodlight,flood=require('world.daynight.floodlight'),nil -- What the drone's floodlight is built with.
local made=Floodlight.new
Floodlight.new=function(f) flood=f; return made(f) end
load_main(true)
local o=dn.o
assert(o.settings.daynight==true and o.status()==status_text and o.store=='store sbo-sky.txt')
assert(o.world({GetWorld=function() return {GetAddress=function() return 0x5000 end} end})==0x5000)
package.loaded.UEHelpers.GetPlayer=function() return nil end -- No EVE (the title): no streaming level asked.
assert(o.level('/Game/Art/BG/WorldMap/SubLevel/B07/B07_Skysphere_02')==nil)
package.loaded.UEHelpers.GetPlayer=nil
assert(o.ask('sky off') and asked[#asked]=='sky off')
assert(o.cps=='mod/StellarBladeOnline\\..\\..\\..\\CPS\\Plugins\\activate_day_night_cycle.cps',o.cps)
-- SB's state it reads: photo mode, Night Operation, the lobby in Xion's training room only.
assert(o.cutscene==nil and o.screen==nil)
assert(type(o.floodlight.pass)=='function' and o.floodlight.status()=='drone light off')
assert(o.photo()=='0' and o.night()==false and o.lobby()==false)
photo_mode,nr.running=true,true
assert(o.photo()=='1' and o.night()==true)
photo_mode,nr.running=false,nil
-- A private match's pinned minute (online.lobby's match_hour: the link line's hour=), nil without one.
assert(o.match_hour()==nil)
fake_link.hour=function() return 600 end
assert(o.match_hour()==600)
fake_link.hour=function() return nil end
sb.target={key='xion'}; assert(o.lobby()==true)
sb.target={key='hotel'}; assert(o.lobby()==false,'A hall lobby has its own row')
sb.target=nil
-- The floodlight's cutscene: the status line's theater, or EVE held by a level sequence. Its drones: none, with no
-- lookup by name, while the class is not in memory.
do
    local before,held=status_text,false
    local eve={type=function() return 'UObject' end,IsValid=function() return true end,IsA=function() return true end,
        IsAttachedToLevelSequenceWithoutPlayable=function() return held end}
    local UE,U=package.loaded.UEHelpers,require('core.unreal')
    local class_at,actors_of,controller,her=U.class_at,U.actors_of,U.controller,U.her
    U.her=function(p) return p end
    UE.GetPlayer=function() return eve end
    assert(flood.cutscene()==false)
    held=true; assert(flood.cutscene()==true)
    held=false; status_text=before..'theater=play\n'; assert(flood.cutscene()==true)
    status_text=before..'theater=none\n'; assert(flood.cutscene()==false)
    status_text=before..'theater=-\n'; assert(flood.cutscene()==true,'A theater whose name is not read')
    -- A talk EVE walks in (Lily's) is no cutscene; one that holds her is.
    status_text=before..'theater=Subtitle_POD_ArriveDED_01_566E\n'; assert(flood.cutscene()==false)
    held=true; assert(flood.cutscene()==true); held=false
    UE.GetPlayer=nil; status_text=before
    local class,path,by_path,by_class=nil,nil,'soft path','class hash'
    U.controller=function() return eve end
    U.class_at=function(p) path=p; return class,by_path end
    U.actors_of=function(c,name) assert(c==class and name=='CH_Drone_BP_C'); return {'drone'},by_class end
    assert(#flood.drones()==0 and path:find('/CH_Drone_BP.CH_Drone_BP_C',1,true))
    assert(select(2,flood.drones())==false)
    by_path='walk (no pawn)'; assert(select(2,flood.drones())==true,'A lookup by name walks'); by_path='soft path'
    class={}; assert(flood.drones()[1]=='drone' and select(2,flood.drones())==false)
    by_class='walk'; assert(select(2,flood.drones())==true)
    U.class_at,U.actors_of,U.controller,U.her=class_at,actors_of,controller,her
end
-- The keep (core/keep.lua): the star material wanted, stars_ready() false until the keep settled; then find() gives
-- the keep's object with no lookup and load() loads nothing.
do
    local Keep,Rule=require('core.keep'),require('world.daynight.rule')
    assert(Keep.wanted(Rule.STARS) and o.stars_ready()==false)
    assert(Keep.wanted(Rule.TERRACE.cube),"The Terrace's day cube is the keep's too")
    local star={type=function() return 'UObject' end,IsValid=function() return true end,
        GetFullName=function() return 'Material '..Rule.STARS end}
    local kf=dofile('tests/lua/core/keep_fake.lua')(function() return star,true end)
    Keep.want({Rule.STARS}) -- keep_fake starts the keep over.
    Keep.slow()
    kf.settle()
    assert(o.stars_ready() and o.find(Rule.STARS)==star and o.load(Rule.STARS)==nil)
    Keep.reset()
end
-- Each 250 ms pass, with sbo off as it stands.
quarter(); assert(dn.slows[#dn.slows]==false)
-- The drone light's fade, each frame.
local framed=dn.frames or 0
loops[1].f(); assert(dn.frames==framed+1)
-- sbo daynight: alone or status, on, off, hour <h>; anything else is its usage line.
sbo('daynight'); assert(last()=='[SBO] OK: daynight: test\n',last())
sbo('daynight','status'); assert(last()=='[SBO] OK: daynight: test\n',last())
sbo('daynight','hour','13.5')
assert(dn.words[1][1]=='hour' and dn.words[1][2]=='13.5' and last()=='[SBO] OK: dn hour\n')
sbo('daynight','off'); sbo('daynight','on')
assert(dn.words[2][1]=='off' and dn.words[3][1]=='on' and #dn.words==3)
for _,bad in ipairs({{'hour'},{'on','x'},{'status','x'},{'sometimes'},{'hour','3','x'},{'light'}}) do
    sbo('daynight',table.unpack(bad))
    assert(last()==USE and #dn.words==3,last())
end
sbo('daynight','light','900')
assert(dn.words[4][1]=='light' and dn.words[4][2]=='900' and last()=='[SBO] OK: dn light\n')
-- The SBO shared world (online/mmo): its joined flag in the status reads as not solo once its pass read it.
local was=status_text
assert(o.solo()==true)
status_text=was..'\nrealm=on joined=1 map=77c240fe r=77c240fe ch=1 n=0 rtt=0 mid=0 far=0 err=- note=0:- until=0\n'
quarter()
assert(o.solo()==false)
status_text=was
quarter()
assert(o.solo()==true)
-- sbo off: the next passes give off.
sbo('off'); quarter(); assert(dn.slows[#dn.slows]==true)
io.stdout:write('main daynight_test ok\n')
