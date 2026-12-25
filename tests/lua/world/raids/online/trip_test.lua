-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/online/trip.lua: one raid from Adam and back over fakes: the refusals, the way out, the boss, the pay
-- sent again, a death, the way home.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Trip=require('world.raids.online.trip')
local Zones=require('world.raids.zones.list')
local List=require('world.raids.online.list')
local W=require('ui.text').en
local R=W.raids
local WORLDS=require('core.worlds')
local XION='/game/sbo_world/xion_p'
local OUT={map='E03_WasteLand_P',camp='WLA_10_EnvS_179',at='1 2 3 4'}
-- The shipped list: each raid's rank is its zone's, each body has a title, one map after the other.
do
    local seen,last={},nil
    for _,r in ipairs(List.LIST) do
        local z=Zones.of(r.zone)
        assert(z.fixed and r.rank==z.max and r.mission>=1 and r.mission<=15,r.id)
        assert(require('world.raids.zones.bodies').name(r.id,r.rank,W),r.id)
        assert(z.world==last or not seen[z.world],'one map after the other')
        last,seen[z.world]=z.world,true
        assert(r.out.map and r.out.camp,r.id)
        local x,y,_,yaw=r.out.at:match('^(%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)$')
        x,y=z.at[1]-tonumber(x),z.at[2]-tonumber(y)
        local off=(math.deg(math.atan(y,x))-tonumber(yaw)+540)%360-180
        local far=(x*x+y*y)^0.5/100
        assert(far>=40 and far<90 and math.abs(off)<10,r.id..': she arrives in sight of the spot')
    end
    assert(List.of('gigas').mission==3 and List.of('gigas').rank==1)
end
local function world()
    local w={clock=0,status='raid=idle why=none tier=0',asks={},told={},calls={},ever={[3]=true},online=true,off=false,
        mode='none',me={map=XION,at={X=0,Y=0,Z=0}},quiet=true,enters=0,rows=true,titles={}}
    local list={{id='gigas',mission=3,zone='W3',rank=1,out=OUT},{id='stalker',mission=5,zone='W1',rank=3,out=OUT},
        {id='elder',mission=15,zone='G2',rank=5}}
    w.api={ready=function() return true end,busy=function() return w.busy==true end,character=function() return 'c1' end,
        call=function(verb,url,body,on) w.calls[#w.calls+1]={verb=verb,url=url,body=body,on=on} return true end}
    w.trip=Trip.new({list=list,xion=XION,api=function() return w.api end,
        out=function(at,name,still,on) w.out={at=at,name=name,still=still,on=on} return w.no_out==nil,w.no_out end,
        enter=function() w.enters=w.enters+1 return true,'asked' end,me=function() return w.me end,
        status=function() return w.status..'\n'..(w.warm or '') end,
        ask=function(line)
            w.asks[#w.asks+1]=line
            local paths=line:match('^raid warm (/.*)$')
            if paths then w.warm='raid_warm=ready '..paths end
            return true
        end,
        online=function() return w.online end,off=function() return w.off end,mode=function() return w.mode end,
        blocked=function() return w.loading end,elsewhere=function() return w.mission==true end,
        quiet=function(late) return w.quiet or late and w.fighting==true,not w.quiet and 'a fight' or nil end,
        rows=function() return w.rows==true,w.rows end,ever=function(i) return w.ever and w.ever[i]==true end,
        title=function(n) w.titles[#w.titles+1]=n end,words=function() return W end,
        tell=function(f) w.told[#w.told+1]=f(W) end,log=function() end,clock=function() return w.clock end})
    function w.tick(n) for _=1,n or 1 do w.clock=w.clock+0.25 w.trip.tick() end end
    function w.stand(dx)
        local z=Zones.of('W3')
        w.me={map=WORLDS.WasteLandA,at={X=z.at[1]+(dx or 0)*100,Y=z.at[2],Z=z.at[3]}}
    end
    function w.last() return w.calls[#w.calls] end
    -- To the fight with Gigas.
    function w.fight()
        assert(w.trip.go('gigas')==true) w.last().on(201,{run='00000000000000aa'})
        w.tick() w.out.on(true) w.tick() w.stand(50) w.tick(3)
        assert(w.trip.state().phase=='spawn',w.trip.state().phase)
        w.status='raid=up why=none tier=1' w.tick()
        assert(w.trip.state().phase=='up')
    end
    return w
end
-- What is offered: a raid with a place, once the record is read; its mission not done: locked.
do
    local w=world()
    local l=w.trip.list()
    assert(#l==2 and l[1].id=='gigas' and l[1].how=='open' and l[1].world=='WasteLandA' and l[2].how=='locked')
    local function no(id,why) local ok,said=w.trip.go(id) assert(ok==false and said==why,said) end
    no('stalker',W.adam.page.locked_why:format(5)) no('elder',R.unavailable) no('nobody',R.unavailable)
    w.mode='host' no('gigas',R.online.single) w.mode=nil no('gigas',W.adam.page.server.wait) w.mode='none'
    w.mission=true no('gigas',W.adam.page.server.wait) w.mission=nil
    w.rows='missing' no('gigas',R.missing) w.rows='no_rows' no('gigas',R.online.no_rows) w.rows=true
    w.stand() no('gigas',R.online.from_xion) w.me={map=XION,at={X=0,Y=0,Z=0}}
    w.busy=true no('gigas',W.adam.page.server.wait) w.busy=nil
    w.online=false no('gigas',R.unavailable) w.online=true
    w.off=true no('gigas',R.unavailable) w.off=false
    assert(#w.calls==0 and w.trip.state().phase=='idle')
    w.ever=nil assert(#w.trip.list()==0,'no record: no raid')
    -- The server refuses: said, nothing loads.
    w.ever={[3]=true}
    assert(w.trip.go('gigas')==true and w.last().url=='/v1/me/raids/start' and w.last().body.raid=='gigas'
        and w.last().body.character=='c1')
    no('gigas',R.under_way)
    w.last().on(409,{error='locked'})
    assert(w.trip.state().phase=='idle' and #w.told==1 and w.out==nil)
end
-- A whole raid: out, the boss once she is near, the kill, the pay sent again until the server answers, home.
do
    local w=world()
    w.fight()
    assert(w.out.at==OUT and w.out.name==R.wasteland and w.out.still()==true)
    assert(w.told[#w.told]==R.near and w.titles[1]=='Gigas' or #w.titles<=1)
    local spawn=w.asks[#w.asks]
    assert(spawn:find('^raid spawn 1 985040102 0 0 2889 %-5080 2246 0 '),spawn)
    w.tick() assert(#w.titles>=1)
    w.status='raid=killed why=none tier=1 killer=1' w.tick(2)
    assert(w.last().url=='/v1/me/raids/done' and w.last().body.run=='00000000000000aa')
    local n=#w.calls
    w.tick(20) assert(#w.calls==n,'one call at a time')
    for _,a in ipairs({{0},{409,{error='too_soon'}},{503},{429}}) do
        w.last().on(a[1],a[2])
        w.tick(8) assert(#w.calls==n) w.tick(Trip.POST*4) n=n+1
        assert(#w.calls==n and w.last().url=='/v1/me/raids/done')
    end
    assert(w.enters>=2,'the way home does not wait for the pay')
    w.online=nil w.tick(2) assert(w.trip.state().phase=='home','a load ends nothing')
    w.online,w.me=true,{map=XION,at={X=0,Y=0,Z=0}} w.tick(2)
    assert(w.trip.state().phase=='pay','home, not paid yet')
    w.last().on(200,{verdict='ok',paid=25,seeds=125,first=true})
    assert(w.told[#w.told]==R.paid:format(25,125))
    w.tick()
    assert(w.trip.state().phase=='idle' and w.asks[#w.asks]=='raid warm off')
    -- The day's cap reached: the kill counts, no seeds.
    w.status='raid=idle why=none tier=0' w.fight() w.status='raid=killed why=none tier=1 killer=1' w.tick(2)
    w.last().on(200,{verdict='ok',paid=0,seeds=900})
    assert(w.told[#w.told]==R.capped and w.told[#w.told-1]==R.online.home)
    local e=w.enters
    w.tick(Trip.REST*4-4) assert(w.enters==e,'time to look at the kill')
    w.quiet=false w.tick(20) assert(w.enters==e,'something holds her')
    w.quiet=true w.tick(8) assert(w.enters==e+1)
    w.tick(Trip.HOME*4+4) assert(w.enters==e+2,'asked again until she is there')
    -- A fight that never ends holds her FIGHT s, not for good.
    w=world() w.fight() w.quiet,w.fighting=false,true w.status='raid=killed why=none tier=1 killer=1' w.tick(2)
    w.tick((Trip.REST+Trip.FIGHT)*4-8) assert(w.enters==0,'the fight holds her')
    w.tick(16) assert(w.enters==1,'the fight held her for good')
    -- No answer at home: said once, and she can drop the kill.
    w=world() w.fight() w.status='raid=killed why=none tier=1 killer=1' w.tick(2)
    w.last().on(0) local n=#w.told assert(w.told[n]:find(W.adam.page.server.words.no_answer,1,true))
    w.tick(Trip.POST*4) w.last().on(0) assert(#w.told==n)
    w.me={map=XION,at={X=0,Y=0,Z=0}} w.tick(2)
    assert(w.trip.leave()==true and w.trip.state().phase=='idle')
end
-- Far away, a refused spawn, a death, past the leash: the boss is asked again once she is near. No pay for a kill that
-- is not hers.
do
    local w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick() w.out.on(true) w.tick()
    w.stand(150) w.tick(4)
    assert(#w.asks==1 and w.asks[1]:find('^raid warm /'),'the classes load ahead')
    w.stand(80) w.tick(2) assert(w.trip.state().phase=='spawn')
    w.status='raid=refused why=zone tier=1' w.tick()
    assert(w.trip.state().phase=='near')
    local n=#w.asks
    w.tick(8) assert(#w.asks==n) w.tick(16) assert(#w.asks==n+1 and w.trip.state().phase=='spawn')
    w.status='raid=up why=none tier=1' w.tick()
    w.status='raid=gone why=eve tier=1' w.tick()
    assert(w.trip.state().phase=='near' and w.told[#w.told]==R.online.again)
    w.tick(24) assert(w.trip.state().phase=='spawn') w.status='raid=up why=none tier=1 guid=2' w.tick()
    w.stand(120) w.tick()
    assert(w.asks[#w.asks]=='raid drop' and w.trip.state().phase=='near')
    w.stand(10) w.tick(24) w.status='raid=up why=none tier=1 guid=3' w.tick()
    w.status='raid=killed why=none tier=1 killer=0' w.tick()
    assert(w.trip.state().phase=='near')
    for _,c in ipairs(w.calls) do assert(c.url~='/v1/me/raids/done') end
end
-- She leaves: the boss goes, the run is given up, she goes home. A session that begins ends the raid the same way.
for _,how in ipairs({'leave','session'}) do
    local w=world()
    w.fight()
    if how=='leave' then assert(w.trip.leave()==true) else w.mode='host' w.tick() end
    assert(w.last().url=='/v1/me/raids/giveup' and w.asks[#w.asks]=='raid drop' and w.trip.state().phase=='home')
    assert(w.trip.leave()==false)
    w.tick(2) assert(w.enters==1)
end
-- No way out: tried again while the start's call closes, then given up where she stands. A load that ends elsewhere:
-- home at once.
do
    local w=world()
    w.no_out='another call runs'
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick(40)
    assert(w.trip.state().phase=='idle' and w.told[#w.told]==R.online.no_load and w.last().url=='/v1/me/raids/giveup')
    w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick() w.out.on(false,'SB started no reload')
    assert(w.trip.state().phase=='idle' and w.enters==0)
    w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick() w.out.on(true)
    w.me={map='/game/art/bg/worldmap/level_p/e04',at={X=0,Y=0,Z=0}}
    w.tick(Trip.ARRIVE*4+8)
    assert(w.trip.state().phase=='home' and w.enters>=1)
end
-- A mode not read is no session. A native fault ends the raid. A mission she starts ends it, no boss, no way home of its
-- own. The way out has a deadline. No boss under a loading screen. A boss left by a Lua reload goes.
do
    local w=world() w.fight()
    w.mode=nil w.tick(3) assert(w.trip.state().phase=='up')
    w.status='raid=fault why=read tier=1' w.tick()
    assert(w.trip.state().phase=='home' and w.last().url=='/v1/me/raids/giveup')
    w=world() w.fight() w.mission=true w.tick()
    assert(w.trip.state().phase=='idle' and w.asks[#w.asks-1]=='raid drop' and w.enters==0)
    w=world() w.fight() w.status='raid=killed why=none tier=1 killer=1' w.tick() w.mission=true w.tick(40)
    assert(w.trip.state().phase=='pay' and w.enters==0 and w.last().url=='/v1/me/raids/done')
    w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick(Trip.OUT*4-4)
    assert(w.trip.state().phase=='out') w.tick(8) assert(w.trip.state().phase=='idle')
    w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick() w.out.on(true) w.stand(50)
    w.loading='a load' w.tick(40) assert(w.trip.state().phase=='near' and #w.asks==0)
    w=world() w.status='raid=up why=none tier=3' w.tick(3) assert(#w.asks==1 and w.asks[1]=='raid drop')
end
-- sbo off and another save in play end it at once; the slot line not read during the load does not.
do
    local w=world()
    w.fight() w.off=true w.tick()
    assert(w.trip.state().phase=='idle' and w.asks[#w.asks]=='raid warm off' and w.asks[#w.asks-1]=='raid drop')
    w=world()
    assert(w.trip.go('gigas')) w.last().on(201,{run='00000000000000aa'}) w.tick() w.out.on(true)
    w.online=false w.tick() assert(w.trip.state().phase=='arrive')
    w.online=true w.stand() w.tick(3) w.online=nil w.tick() assert(w.trip.state().phase=='spawn')
    w.online=false w.tick() assert(w.trip.state().phase=='idle')
    -- An answer that comes after the raid ended says nothing.
    w=world() w.fight() w.status='raid=killed why=none tier=1 killer=1' w.tick(2)
    local late,n=w.last().on,#w.told
    w.off=true w.tick() n=#w.told late(200,{paid=25,seeds=25}) assert(#w.told==n and w.trip.state().phase=='idle')
end
print('world.raids online trip_test ok')
