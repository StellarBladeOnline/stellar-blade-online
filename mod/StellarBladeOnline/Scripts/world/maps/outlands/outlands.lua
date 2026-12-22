-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands (a staff test tool of the Online world, left out of the usage line): the Online world map of the Wasteland,
-- Exile's Road and the Great Desert. Its persistent level /Game/SBO_World/Outlands_P streams SB's Wasteland and Great
-- Desert tiles (the Desert moved by +5418, -126 m) and SBO's copied tiles of Exile's Road from the player's own game
-- files. The level is in the zSBO_Outlands test pak, built outside the mod and never shipped with it. SB's world rows,
-- its zones and its levels are not touched: story mode and Coop sessions keep SB's Wasteland and Great Desert. Online
-- only: the native part takes the warp on the Online save alone and so does this file.
-- The pak gate (core/pak_gate.lua), once a Lua load: the container's .utoc must name SBO_World and Outlands_P.umap,
-- with its .pak and .ucas beside it. Each region pak of data.lua's REGION_PAKS must name its level the same way. With
-- no pak nothing is asked: most players have none.
-- The rows (native/src/world/maps/outlands/outlands_rows.h's outlands batch, world/maps/outlands/data.lua): one world
-- row and two type-5 zone rows, asked in the world before the first warp of a game run (Online only: no title batch
-- on the coop save files), then read back. A refusal is logged once a Lua load.
-- sbo outlands <point>, on the Online save: in another map, with the pak and the rows in, the request "outlands enter
-- <zone FName index> <x> <y> <z> <yaw>" for the native part (native/src/world/maps/outlands/outlands.h), which runs
-- its guards and SB's URL warp in one frame and puts EVE at the point, in the point's zone (data.lua's POINTS). Inside
-- Outlands the point is reached by a put (engine.lua's put, declared to the SBO relay first), no load. The point xion
-- warps back to SBO Xion's city point through the same request; it needs SBO Xion's rows, not Outlands' pak.
-- Arrival, once a load of Outlands and after each put: the hold (world/maps/outlands/arrival.lua) holds her input and
-- holds her in the air until the tiles around her are in (8 s at most) and the ground under the point is found, then
-- puts her on the ground; the recovery restarts with the point as its arrival point.
-- Each pass of the stay: falls and deaths (world/maps/outlands/recover.lua, its copy of SBO Xion's): EVE under
-- data.lua's FLOOR is put back on the last place she walked on, or on the stay's arrival point through the arrival
-- hold; a dead EVE gets SB's in-place respawn. The switch-off (world/maps/outlands/switchoff.lua) hides SB's logic
-- actors of the kept tiles.
-- Nothing is read in any other map.
-- sbo outlands status: the pak, the rows, the native part's last answer, EVE's place, the nearest point, the recovery,
-- the hold and the switch-off. sbo outlands recover [on|death|off], inside Outlands: the recovery's mode until the next
-- arrival. sbo outlands water, inside Outlands: SB's water height at EVE's place. sbo outlands clouds on|off, inside
-- Outlands: r.VolumetricCloud 1 or 0 for the clouds' frame-time check, back to 1 when she leaves and at sbo off.
local Enemy=require('core.enemy')
local PakGate=require('core.pak_gate')
local D=require('world.maps.outlands.data')
local Recover=require('world.maps.outlands.recover')
local Arrival=require('world.maps.outlands.arrival')
local SwitchOff=require('world.maps.outlands.switchoff')
local Outlands={}
Outlands.ROWS=Enemy.rows(D.ROWS)
-- rows/rows.h's refusals of a gate that stayed shut (busy, net, unread): a later ask may pass, so nothing is decided.
local SHUT={busy=true,net=true,unread=true}
local ANSWER=10 -- s for the native part's answer.
local function place(at) return string.format('(%.0f, %.0f, %.0f)',at.X,at.Y,at.Z) end
local function round(v) return math.floor(v+0.5) end

-- o: log(m), status() the native status text, ask(line) its request (ok, why), paks (SB/Content/Paks, or nil) and
-- read (core/link.lua's files.read) for the pak gate, online() (true while the Online save is loaded), me() our EVE
-- as core/where.lua last read her ({at=, map=}, or nil), photo() main/base.lua's photo_state (optional) and world,
-- the engine calls (world/maps/outlands/engine.lua; a fake in the tests).
function Outlands.new(o)
    local log,world=o.log,o.world
    local function say(m) log('outlands: '..m) end
    local arrival=Arrival.new({log=say,world=world})
    local recover=Recover.new({log=say,status=o.status,photo=o.photo,world=world,hold=arrival})
    local switchoff=SwitchOff.new({log=say,world=world})
    local e=Enemy.new({log=function(m) log('outlands '..m) end,ask=o.ask,status=o.status},
        {word='outlands',name='Outlands',command='sbo outlands',tag='[OL]',rows=Outlands.ROWS,ids={}})
    local pak,pak_why=nil,nil -- The test pak's version (false: none, with why), looked for once a Lua load.
    local verdict=nil -- true: the rows in and read back; false: refused (said); nil: nothing decided yet.
    local asked=nil -- The point the last warp asked for, for the arrival it starts.
    local stay=nil -- The stay in Outlands, one world load: {}; nil elsewhere.
    local self={}
    -- The test paks' version (the map's, then each region pak's, joined by '_'), or nil and why there is none.
    function self.gate()
        if pak==nil then
            pak,pak_why=PakGate.find(o.paks,o.read,D.PAK,{D.UMAP})
            for _,r in ipairs(D.REGION_PAKS) do
                if not pak then break end
                local v,why=PakGate.find(o.paks,o.read,r[1],{r[2]})
                if v then pak=pak..'_'..v else pak,pak_why=nil,why end
            end
            pak=pak or false
        end
        return pak or nil,pak_why
    end
    -- true once the rows are in and read back, false when refused, nil while nothing is decided.
    function self.ok() return verdict end
    local function decided(fine)
        if fine then
            if verdict~=true then say('rows: '..#Outlands.ROWS..'/'..#Outlands.ROWS..' in') end
            verdict=true
            return
        end
        local s=Enemy.parse(o.status(),'outlands')
        local why=s and (s.state=='rows' and 'they read back other than written'
            or (s.state=='fault' or s.state=='refused' and not SHUT[s.why]) and s.line)
        if why then
            say('rows: refused ('..why..'): sbo outlands stays off')
            verdict=false
        end
    end
    -- A request for the native part. Its answer comes from the outlandswarp line once its asks= grew.
    local awaited=nil -- {asks=<the line's asks at the request>, due=}
    local function request(line)
        local s=Enemy.parse(o.status(),'outlandswarp')
        if not s then
            return false,'sbo-status.txt has no outlandswarp line: the native part is off, or older than sbo outlands'
        end
        if s.state=='fault' then return false,'stopped by a fault this game run ('..tostring(s.where)..')' end
        local sent,said=o.ask(line)
        if not sent then return false,'not asked: '..tostring(said) end
        awaited={asks=s.asks,due=os.clock()+ANSWER}
        say('asked of the native part: '..line)
        return true
    end
    local function answer(now)
        local s=Enemy.parse(o.status(),'outlandswarp')
        if s and (s.asks>awaited.asks or s.state=='fault') then
            awaited=nil
            say('the native part answers: '..s.line)
        elseif now>=awaited.due then
            awaited=nil
            say('no answer of the native part in '..ANSWER..' s ('..(s and s.line or 'no outlandswarp line')
                ..'): sbo-link.log says why')
        end
    end
    -- The warp to point named name: its zone's FName index, then the request.
    local function warp(name,point)
        local index=world.zone_index(point.zone)
        if not index then
            return false,'sbo outlands: '..point.zone..' is no name in this game (its rows are not in): nothing was '
                ..'asked'
        end
        local sent,said=request(string.format('outlands enter %d %d %d %d %d',index,round(point.X),round(point.Y),
            round(point.Z),round(point.Yaw)))
        if not sent then return false,'sbo outlands: '..said end
        asked=name
        return true,'sbo outlands: the warp to '..name..' is asked ([OL] lines follow)'
    end
    -- sbo outlands <point>: the checks, then a put inside Outlands, or the rows (asked when they are not in yet) and
    -- the native request from another map.
    function self.enter(name)
        local point=D.POINTS[name]
        if not point then return false,'sbo outlands: no point '..tostring(name) end
        if not o.online() then
            return false,'sbo outlands runs only on the Online save (Outlands is Online only): nothing was asked'
        end
        if point.map then return warp(name,point) end -- SBO Xion's point: its own rows, no pak of ours.
        local me=o.me()
        if me and me.map==D.MAP then
            local ok,put=pcall(world.put,{X=point.X,Y=point.Y,Z=point.Z+D.LIFT},point.Yaw)
            if not ok or put==false then
                return false,'sbo outlands: the put to '..name..' was refused ('..(ok and 'K2_TeleportTo'
                    or tostring(put))..')'
            end
            say('put at '..name..' '..place(point))
            recover.arrive(name,point)
            arrival.start(name,point)
            return true,'sbo outlands: EVE is put at '..name
        end
        local version,none=self.gate()
        if not version then
            return false,'sbo outlands needs the zSBO_Outlands test pak in Paks\\~mods ('..tostring(none)
                ..'): nothing was asked'
        end
        if verdict==false then
            return false,'sbo outlands: the Outlands rows were refused this game run ([OL] lines): nothing was asked'
        end
        local busy=e.busy()
        if busy then return false,busy end
        return e.rows(function(fine,message)
            decided(fine)
            if not fine then return false,message end
            return warp(name,point)
        end)
    end
    local function arrive(me)
        stay={}
        local name=asked and D.POINTS[asked] and not D.POINTS[asked].map and asked or nil
        local point=name and D.POINTS[name] or {X=me.at.X,Y=me.at.Y,Z=me.at.Z,Yaw=0}
        asked=nil
        say(string.format('arrived, map %s, EVE at %s, pak %s',D.UMAP,place(me.at),tostring(self.gate() or 'none')))
        recover.arrive(name or 'here',not name and point or nil)
        arrival.start(name or 'here',point)
        switchoff.forget()
    end
    -- sbo outlands status: one line.
    function self.status()
        local version,none=self.gate()
        local rows,native=Enemy.parse(o.status(),'outlands'),Enemy.parse(o.status(),'outlandswarp')
        local parts={'pak '..(version or 'none ('..tostring(none)..')'),
            'rows '..(verdict==false and 'refused' or (verdict or rows and rows.state=='rows') and 'in'
                or rows and rows.state or 'no line'),
            native and native.line or 'no outlandswarp line'}
        local me=o.me()
        if me and me.map==D.MAP then
            local best,far=nil,math.huge
            for _,name in ipairs(D.ORDER) do
                local p=D.POINTS[name]
                local d=math.sqrt((me.at.X-p.X)^2+(me.at.Y-p.Y)^2)
                if not p.map and d<far then best,far=name,d end
            end
            parts[#parts+1]=string.format('EVE at %s, nearest point %s %.1f m',place(me.at),best,far/100)
            if stay then
                for _,part in ipairs({recover.status(),arrival.status(),switchoff.status()}) do
                    parts[#parts+1]=part
                end
            end
        else
            parts[#parts+1]='EVE is not in Outlands'..(me and ' (map '..me.map..')' or '')
        end
        return true,'outlands: '..table.concat(parts,'; ')
    end
    -- sbo outlands water: SB's water height at EVE's place (world.water), said and logged. It is the probe of SB's
    -- ocean carried in from another map: NO_WATER away from SB's swim boxes, a box's top inside one. Any other value
    -- where no box is would be the carried ocean, near 11758 cm for SB's ocean of Eidos 7 (SB adds its waves).
    function self.water()
        local me=o.me()
        if not (me and me.map==D.MAP) then return false,'sbo outlands water: EVE is not in Outlands' end
        local ok,h=pcall(world.water,me.at)
        if not ok or type(h)~='number' then return false,'sbo outlands water: the call failed ('..tostring(h)..')' end
        local line=string.format('SB\'s water height at %s is %.0f cm%s',place(me.at),h,
            h<=D.NO_WATER and ' (no water)' or '')
        say('water: '..line)
        return true,'sbo outlands water: '..line
    end
    -- sbo outlands clouds on|off: r.VolumetricCloud 1 or 0 (world.clouds), for the clouds' frame-time check, said and
    -- logged with the value read back. SB never sets the variable back, so a 0 of ours goes back to 1 when EVE
    -- leaves Outlands and at sbo off.
    local clouds_off=false
    local function clouds_back(why)
        if not clouds_off then return end
        clouds_off=false
        local ok,now=pcall(world.clouds,1)
        say('clouds: r.VolumetricCloud 1 asked ('..why..'), reads '..tostring(ok and now or 'nothing: '..tostring(now)))
    end
    function self.clouds(word)
        local me=o.me()
        if not (me and me.map==D.MAP) then return false,'sbo outlands clouds: EVE is not in Outlands' end
        local want=word=='on' and 1 or 0
        local ok,now=pcall(world.clouds,want)
        if not ok or (now~=nil and type(now)~='number') then
            return false,'sbo outlands clouds: the call failed ('..tostring(now)..')'
        end
        if now==nil then return false,'sbo outlands clouds: no player controller, nothing was set' end
        clouds_off=now==0
        local line='r.VolumetricCloud '..want..' asked, reads '..now
        say('clouds: '..line)
        return now==want,'sbo outlands clouds: '..line
    end
    -- sbo outlands recover [on|death|off]: the recovery's mode, or its state with no word.
    function self.recover(word)
        if not stay then return false,'sbo outlands recover: EVE is not in Outlands' end
        local ok,line=recover.mode(word)
        return ok,ok and 'sbo outlands recover: '..line or line
    end
    -- Each 250 ms pass: the wait for the rows and their read-back, the native answer awaited, then the arrival, the
    -- hold, the recovery and the switch-off while EVE's map is Outlands. In any other map it reads nothing. A map
    -- change gives her input back, ends the recovery and forgets the switch-off.
    local off=false
    function self.tick()
        if off then return end
        local _,message=e.tick()
        if message then say(tostring(message)) end
        if awaited then answer(os.clock()) end
        local me=o.me()
        if me and me.map==D.MAP then
            if not stay then arrive(me) end
            local ok,why=pcall(recover.tick)
            if not ok then say('recovery: '..tostring(why)) end
            arrival.tick()
            switchoff.tick()
        elseif stay then
            stay=nil
            arrival.stop('a map change')
            recover.stop('a map change')
            switchoff.forget()
            say('left, map '..(me and me.map or 'none'))
            clouds_back('a map change')
        end
    end
    -- sbo off: the hold, the recovery and the rows' wait ended, SB's actors back as they were. Rows already in stay for
    -- the game run.
    function self.stop()
        off,stay,awaited=true,nil,nil
        arrival.stop('sbo off')
        recover.stop('sbo off')
        e.stop()
        switchoff.close('sbo off')
        clouds_back('sbo off')
    end
    return self
end
return Outlands
