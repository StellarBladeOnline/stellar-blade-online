-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo outlands (world/maps/outlands/commands.lua): alone it asks the camp point, with a point name that point;
-- status, water and recover (alone or with on, death or off) go to their calls; another word or one too many is
-- refused with the use line, which lists the twelve points; without the Steam link every word says so.
-- Outlands (world/maps/outlands/outlands.lua) over a fake world, the fake pak files and the status text: sbo
-- outlands' refusals (not the Online save, no such point, no pak, rows refused, a fault, no outlandswarp line, a zone
-- the game has not made), each asking nothing; from SBO Xion the rows read back, then the request with the point's
-- zone index, place in whole centimetres and yaw, the Wasteland points in the WL zone and the Desert points in the GD
-- zone; the native answer relayed once, no answer said after 10 s; the point xion asked with SBO Xion's zone and no
-- pak; nothing read outside Outlands; at the arrival the hold at the asked point, the recovery at that point and the
-- switch-off's first sweep; an arrival with nothing asked holds at EVE's own place; inside Outlands a point is a put 10
-- cm over it, then the hold and the recovery restart there; a refused put says so; a put-back to the arrival point
-- starts the hold there again; the hold holds her in the air and lets her go at its end; a map change lets her go,
-- gives her input back and ends the recovery; sbo off lets her go, gives her input back and puts SB's actors back. sbo
-- outlands water: SB's water height at EVE's place said and logged, with "(no water)" at -1048576; refused outside
-- Outlands and when the call fails. sbo outlands clouds on|off: r.VolumetricCloud 1 or 0 asked, said and logged with
-- the value read back; refused outside Outlands, with no player controller and when the call fails; a 0 of ours set
-- back to 1 when she leaves and at sbo off, never twice.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local clock=100
os.clock=function() return clock end
local next_address=0x70000
local function object(t)
    next_address=next_address+0x100
    local at=next_address
    t.type=t.type or function() return 'UObject' end
    t.IsValid=t.IsValid or function() return true end
    t.GetAddress=t.GetAddress or function() return at end
    return t
end
package.loaded.UEHelpers={}
-- EVE for core/enemy.lua's rows flow: a map to keep while the rows are asked.
local eve=object({GetWorld=function()
    return {GetFullName=function() return 'World /Game/SBO_World/Xion_P.Xion_P' end}
end})
package.loaded['core.player']={her=function() return eve end}
local Outlands=require('world.maps.outlands.outlands')
local Commands=require('world.maps.outlands.commands')
local D=require('world.maps.outlands.data')

-- The commands.
local calls={}
local Cmd=Commands.new({outlands={enter=function(name) calls[#calls+1]='enter '..name; return true,'in' end,
    status=function() calls[#calls+1]='status'; return true,'line' end,
    water=function() calls[#calls+1]='water'; return true,'height' end,
    clouds=function(word) calls[#calls+1]='clouds '..tostring(word); return true,'set' end,
    recover=function(word) calls[#calls+1]='recover '..tostring(word); return true,'mode' end}})
local USE='Use: sbo outlands [camp|rim|x7|plana|planb|outer|passage|oasis|labgate|proof|north|xion|status|water|'
    ..'clouds on|off|recover [on|death|off]]'
local ok,line=Cmd.outlands()
assert(ok and line=='in' and calls[1]=='enter camp',line)
for i,name in ipairs(D.ORDER) do
    ok=Cmd.outlands(name)
    assert(ok and calls[1+i]=='enter '..name,calls[1+i])
end
ok,line=Cmd.outlands('status')
assert(ok and line=='line' and calls[14]=='status')
ok,line=Cmd.outlands('recover')
assert(ok and calls[15]=='recover nil')
for i,word in ipairs({'on','death','off'}) do
    ok=Cmd.outlands('recover',word)
    assert(ok and calls[15+i]=='recover '..word)
end
ok,line=Cmd.outlands('water')
assert(ok and line=='height' and calls[19]=='water')
ok,line=Cmd.outlands('clouds','off')
assert(ok and line=='set' and calls[20]=='clouds off')
ok,line=Cmd.outlands('clouds','on')
assert(ok and line=='set' and calls[21]=='clouds on')
for _,words in ipairs({{'roof'},{'camp','now'},{'status','now'},{'water','now'},{'recover','up'},
        {'recover','on','now'},{'leave'},{'clouds'},{'clouds','death'},{'clouds','on','now'},{'water','on'}}) do
    ok,line=Cmd.outlands(table.unpack(words))
    assert(not ok and line==USE and #calls==21,line)
end
ok,line=Commands.new({}).outlands('camp')
assert(not ok and line=='sbo outlands needs the Steam link and the native part',line)

-- The two tables with the rows in, as the native part writes them. A list field reads as a converted Lua list.
local tables={}
for _,t in ipairs({'WorldTable','ZoneTable'}) do
    local rows={}
    for _,r in ipairs(Outlands.ROWS) do
        if r.table==t then
            rows[r.name]={ID=r.id}
            for _,c in ipairs(r.checks) do rows[r.name][c[1]]=c[2]=='N' and {} or c[3] end
        end
    end
    tables[t]=object({rows=rows,IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,
        FindRow=function(self,name) return self.rows[name] end})
end
local classes={}
StaticFindObject=function(path)
    local t=path:match('^/Game/Local/Data/(%a+)%.%a+$')
    if t then return tables[t] end
    if path:find('^/Script/') then
        classes[path]=classes[path] or object({path=path})
        return classes[path]
    end
end
-- The pak's three files (tests/lua/world/maps/sboxion/title_test.lua's .utoc).
local function utoc(names)
    local t='-==--==--==--==-'..string.pack('<BBI2I4I4I4I4I4I4I4I4',2,0,0,144,2,1,12,0,32,65536,0)
    t=t..('\0'):rep(144-#t)..('\0'):rep(2*22)..string.pack('<I5I3I3B',0,4096,4096,0)
    return t..'../../../\0SB\0Content\0'..table.concat(names,'\0')..'\0'
end
local PAKS='C:\\G\\SB\\Content\\Paks'
local files={}
local function read(path,limit,offset) return files[path] and files[path]:sub((offset or 0)+1,(offset or 0)+limit) end
-- The map's pak, the Great Desert's and Exile's Road's region paks (desert and road default to on).
local function pak(on,desert,road)
    files[PAKS..'\\~mods\\zSBO_Outlands.utoc']=on and utoc({'SBO_World','Outlands_P.umap'}) or nil
    files[PAKS..'\\~mods\\zSBO_Outlands.pak'],files[PAKS..'\\~mods\\zSBO_Outlands.ucas']='',('\0'):rep(64)
    if desert==nil then desert=on end
    files[PAKS..'\\~mods\\zSBO_Outlands_Desert.utoc']=desert and utoc({'SBO_World','Outlands','Desert_P.umap'}) or nil
    files[PAKS..'\\~mods\\zSBO_Outlands_Desert.pak'],files[PAKS..'\\~mods\\zSBO_Outlands_Desert.ucas']='',('\0'):rep(64)
    if road==nil then road=on end
    files[PAKS..'\\~mods\\zSBO_Outlands_ExilesRoad.utoc']=road
        and utoc({'SBO_World','Outlands','Land','ExilesRoad_x0_y0.umap'}) or nil
    files[PAKS..'\\~mods\\zSBO_Outlands_ExilesRoad.pak'],files[PAKS..'\\~mods\\zSBO_Outlands_ExilesRoad.ucas']=
        '',('\0'):rep(64)
end

-- The fake world: every engine call counted by name.
local count={}
local function counted(name) count[name]=(count[name] or 0)+1 end
local function total() local n=0; for _,c in pairs(count) do n=n+c end; return n end
local ZONES={Zone_SBO_Outlands_WL=4661,Zone_SBO_Outlands_GD=4662,Zone_SBO_Xion=4660}
local me=nil -- EVE as core/where.lua gives her.
local puts,holds,freezes,refuse={},{},{},false
local water_cm,water_fails=-1048576,false
local cloud_value,cloud_fails,cloud_pc,cloud_sets=1,false,true,{} -- r.VolumetricCloud as the fake console holds it.
local world={
    zone_index=function(alias) counted('zone_index'); return ZONES[alias] end,
    move=function()
        counted('move')
        return me and {at={X=me.at.X,Y=me.at.Y,Z=me.at.Z},yaw=0,mode=1,time=clock,pawn=0x7000,half=90}
    end,
    put=function(at,yaw)
        counted('put')
        puts[#puts+1]={at=at,yaw=yaw}
        if refuse then return false end
        me.at={X=at.X,Y=at.Y,Z=at.Z}
        return true
    end,
    black=function() counted('black'); return true end,
    hold=function(on) counted('hold'); holds[#holds+1]=on; return on and 'pc' or nil end,
    freeze=function(on) counted('freeze'); freezes[#freezes+1]=on; return on and 'mode none' or 3 end,
    pending=function() counted('pending'); return 0,300 end,
    ground=function() counted('ground'); return 0 end,
    class=function() counted('class'); return nil,'soft path' end,
    actors=function() counted('actors'); return {} end,
    key=function(a) return a end,
    off=function(a) return {actor=a} end,
    back=function() counted('back'); return true end,
    controller=function() return {} end,
    standalone=function() return true end,
    screen=function() return nil end,
    hide=function() return nil end,
    revived=function() return nil end,
    respawn=function() end,
    water=function(at) counted('water'); if water_fails then error('no SBBlueprintLibrary') end; return water_cm end,
    clouds=function(value)
        counted('clouds')
        if cloud_fails then error('no KismetSystemLibrary') end
        if not cloud_pc then return nil end
        cloud_sets[#cloud_sets+1]=value
        cloud_value=value
        return cloud_value
    end,
}
local logs,asked={},{}
local online=true
local rows_line,warp_line='outlands=rows added=3/3 asks=1 spawns=? char=0/0 skills=0/0 stance=0/0','outlandswarp=off'
local ENGINE='engine=on remote=0 0 none warp=idle me=2610 zonetype=5 area=Zone_SBO_Outlands_WL rest=0::0 starts=0 '
    ..'theater=none'
local function new()
    logs,asked,count,puts,holds={},{},{},{},{}
    return Outlands.new({log=function(m) logs[#logs+1]=m end,
        status=function() return 'mod=v\n'..ENGINE..'\n'..rows_line..'\n'..warp_line..'\nlast=x\n' end,
        ask=function(l) asked[#asked+1]=l; return true,'asked the native part: '..l end,paks=PAKS,read=read,
        online=function() return online end,me=function() return me end,photo=function() return '0' end,world=world})
end
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return l end end end
local function times(text) local n=0; for _,l in ipairs(logs) do if l:find(text,1,true) then n=n+1 end end; return n end
local function pass(x,seconds) for _=1,math.floor(seconds*4+0.5) do clock=clock+0.25; x.tick() end end
local XION='/game/sbo_world/xion_p'
pak(true)

-- Refusals: nothing asked.
me={at={X=-8304,Y=7201,Z=225},map=XION}
local x=new()
online=false
ok,line=x.enter('camp')
assert(not ok and line=='sbo outlands runs only on the Online save (Outlands is Online only): nothing was asked',line)
online=true
ok,line=x.enter('roof')
assert(not ok and line=='sbo outlands: no point roof',line)
pak(false)
ok,line=new().enter('camp')
assert(not ok and line:find('sbo outlands needs the zSBO_Outlands test pak',1,true),line)
-- The map's pak without the Desert's region pak: Outlands_P lists the Desert's levels, so nothing is asked.
pak(true,false)
ok,line=new().enter('camp')
assert(not ok and line:find('sbo outlands needs the zSBO_Outlands test pak',1,true)
    and line:find('zSBO_Outlands_Desert.utoc',1,true),line)
-- The same without Exile's Road's region pak.
pak(true,true,false)
ok,line=new().enter('camp')
assert(not ok and line:find('sbo outlands needs the zSBO_Outlands test pak',1,true)
    and line:find('zSBO_Outlands_ExilesRoad.utoc',1,true),line)
pak(true)
warp_line='outlandswarp=fault asks=1 where=SB.exe+0x10 (a read)'
x=new()
ok,line=x.enter('camp')
assert(not ok and line=='sbo outlands: stopped by a fault this game run (SB.exe+0x10 (a read))',line)
warp_line=''
ok,line=x.enter('camp')
assert(not ok and line:find('no outlandswarp line',1,true),line)
warp_line='outlandswarp=off'
ZONES.Zone_SBO_Outlands_WL=nil
ok,line=x.enter('camp')
assert(not ok and line:find('Zone_SBO_Outlands_WL is no name in this game',1,true),line)
ZONES.Zone_SBO_Outlands_WL=4661
assert(#asked==0,'A refused command asks nothing')
-- Rows refused for the game run: said once, then each sbo outlands refused.
rows_line='outlands=off'
x=new()
ok,line=x.enter('camp')
assert(ok and line:find('Outlands rows asked of the native part',1,true) and #asked==1,line)
asked={}
rows_line='outlands=refused added=1/3 asks=1 spawns=? why=id table=ZoneTable row=Zone_SBO_Outlands_WL'
pass(x,1)
assert(times('sbo outlands stays off')==1 and #asked==0,logs[#logs])
ok,line=x.enter('rim')
assert(not ok and line:find('rows were refused this game run',1,true) and times('sbo outlands stays off')==1,line)
rows_line='outlands=rows added=3/3 asks=1 spawns=? char=0/0 skills=0/0 stance=0/0'

-- The warp from SBO Xion: the rows read back, then the request; a Desert point in the Desert's zone.
x=new()
ok,line=x.enter('camp')
assert(ok and asked[1]=='outlands enter 4661 13150 12276 103 -10',tostring(asked[1])..' '..tostring(line))
assert(line=='sbo outlands: the warp to camp is asked ([OL] lines follow)' and logged('outlands: rows: 3/3 in'),line)
pass(x,1)
assert(not logged('the native part answers'))
warp_line='outlandswarp=entered asks=1'
pass(x,1)
assert(times('outlands: the native part answers: outlandswarp=entered asks=1')==1,logs[#logs])
ok=x.enter('passage')
assert(ok and asked[2]=='outlands enter 4662 521804 -52040 -18210 -31' and times('outlands: rows: 3/3 in')==1,asked[2])
pass(x,11)
assert(times('outlands: no answer of the native part in 10 s (outlandswarp=entered asks=1)')==1,logs[#logs])
-- The way back to SBO Xion: its zone, no pak of ours needed.
pak(false)
x=new()
ok=x.enter('xion')
assert(ok and asked[1]=='outlands enter 4660 -8304 7201 225 -233',asked[1])
pak(true)
-- Nothing outside Outlands.
x=new()
pass(x,30)
assert(total()==0 and #logs==0,'Nothing outside Outlands: '..total()..' reads, '..#logs..' lines')

-- The arrival at the asked point: the hold, the recovery and the first sweep.
ok=x.enter('oasis')
assert(ok)
me={at={X=588013,Y=-10688,Z=-20356},map=D.MAP}
pass(x,0.25)
assert(logged('outlands: arrived, map /Game/SBO_World/Outlands_P, EVE at (588013, -10688, -20356), pak'),logs[#logs])
assert(logged('outlands: recovery on: floor Z -26000, arrival point oasis (588013, -10688, -20356)'))
assert(logged('outlands: arrival: oasis (588013, -10688, -20356), move input held, EVE held in the air (mode none) '
    ..'until her ground is in'))
assert(holds[1]==true and freezes[1]==true and count.class==8,'The hold and the first sweep')
-- The tiles are in after 1 s: she walks, her input comes back.
pass(x,1)
assert(holds[2]==false and freezes[2]==false
    and logged('outlands: arrival: move input given back, EVE let go in mode 3 (tiles in after 1.00 s, EVE walks at'))
local ok2,status=x.status()
assert(ok2 and status:find('EVE at (588013, -10688, -20356), nearest point oasis 0.0 m; recovery on',1,true)
    and status:find('arrival hold none; switch-off 0 actors, 0 of 48 classes found',1,true),status)
-- Inside Outlands a point is a put 10 cm over it, then the hold and the recovery there; no request.
local n=#asked
ok,line=x.enter('labgate')
assert(ok and line=='sbo outlands: EVE is put at labgate' and #asked==n,line)
assert(#puts==1 and puts[1].at.X==612365.04 and puts[1].at.Z==-22556.793+10 and puts[1].yaw==-179.3603)
assert(logged('outlands: recovery on: floor Z -26000, arrival point labgate (612365, -680, -22557)'))
assert(holds[3]==true and logged('outlands: arrival: labgate (612365, -680, -22557), move input held'))
refuse=true
ok,line=x.enter('camp')
assert(not ok and line=='sbo outlands: the put to camp was refused (K2_TeleportTo)',line)
refuse=false
-- sbo outlands water inside Outlands: SB's water height at her place, said and logged.
ok,line=x.water()
assert(ok and line=='sbo outlands water: SB\'s water height at (612365, -680, -22547) is -1048576 cm (no water)',line)
assert(logged('outlands: water: SB\'s water height at (612365, -680, -22547) is -1048576 cm (no water)'))
water_cm=1380.5
ok,line=x.water()
assert(ok and line=='sbo outlands water: SB\'s water height at (612365, -680, -22547) is 1380 cm',line)
water_fails=true
ok,line=x.water()
assert(not ok and line:find('sbo outlands water: the call failed (',1,true),line)
water_fails=false
-- sbo outlands clouds inside Outlands: the value asked and read back.
ok,line=x.clouds('off')
assert(ok and line=='sbo outlands clouds: r.VolumetricCloud 0 asked, reads 0' and cloud_sets[1]==0,line)
assert(logged('outlands: clouds: r.VolumetricCloud 0 asked, reads 0'))
ok,line=x.clouds('on')
assert(ok and line=='sbo outlands clouds: r.VolumetricCloud 1 asked, reads 1' and cloud_sets[2]==1,line)
cloud_fails=true
ok,line=x.clouds('off')
assert(not ok and line:find('sbo outlands clouds: the call failed (',1,true),line)
cloud_fails,cloud_pc=false,false
ok,line=x.clouds('off')
assert(not ok and line=='sbo outlands clouds: no player controller, nothing was set' and #cloud_sets==2,line)
cloud_pc=true
ok,line=x.clouds('off')
assert(ok and cloud_value==0 and #cloud_sets==3,line)
-- sbo outlands recover: refused outside, its modes inside.
ok,line=x.recover('death')
assert(ok and line=='sbo outlands recover: recovery mode death: falls are not caught, deaths are',line)
-- A map change: her input back, the recovery ended.
me={at={X=-8304,Y=7201,Z=225},map=XION}
pass(x,0.25)
assert(holds[4]==false and logged('outlands: arrival: move input given back, EVE let go in mode 3 (a map change)')
    and logged('outlands: left, map /game/sbo_world/xion_p'),logs[#logs])
-- The clouds she turned off come back with the map change, once.
assert(cloud_value==1 and #cloud_sets==4
    and logged('outlands: clouds: r.VolumetricCloud 1 asked (a map change), reads 1'))
pass(x,0.5)
assert(#cloud_sets==4)
ok,line=x.clouds('off')
assert(not ok and line=='sbo outlands clouds: EVE is not in Outlands' and #cloud_sets==4,line)
ok,line=x.recover('on')
assert(not ok and line=='sbo outlands recover: EVE is not in Outlands',line)
local reads=count.water
ok,line=x.water()
assert(not ok and line=='sbo outlands water: EVE is not in Outlands' and count.water==reads,line)
-- An arrival with nothing asked holds at her own place.
x=new()
me={at={X=100000,Y=-8000,Z=-2900},map=D.MAP}
pass(x,0.25)
assert(logged('outlands: recovery on: floor Z -26000, arrival point here (100000, -8000, -2900)')
    and logged('outlands: arrival: here (100000, -8000, -2900), move input held'),logs[#logs])
-- A fall with no ground point: the recovery's put-back to the arrival point starts the arrival hold there again.
local y=new()
me={at={X=100000,Y=-8000,Z=D.FLOOR-1},map=D.MAP}
pass(y,0.75)
assert(times('outlands: arrival: here (100000, -8000, -26001), move input held')==2
    and logged('to the arrival point here (100000, -8000, -26001), no ground point'),logs[#logs])
y.stop()
me={at={X=100000,Y=-8000,Z=-2900},map=D.MAP}
x=new()
pass(x,0.25)
-- sbo off: her input back, the clouds back, nothing ticked after it.
ok=x.clouds('off')
assert(ok and cloud_value==0)
x.stop()
assert(holds[#holds]==false and freezes[#freezes]==false
    and logged('outlands: arrival: move input given back, EVE let go in mode 3 (sbo off)'))
assert(cloud_value==1 and logged('outlands: clouds: r.VolumetricCloud 1 asked (sbo off), reads 1'))
local before=total()
pass(x,5)
assert(total()==before,'Nothing after sbo off')
print('outlands_test ok')
