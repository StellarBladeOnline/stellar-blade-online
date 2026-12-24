-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/residents/stand.lua: the bodies and props of cast.lua while EVE is in SBO Xion. Each is a display body: a plain
-- actor, collision off, no SB character, no row, no AI. So nothing of it can fight, die or reach a save and SB shows no
-- Talk prompt on it. Each one stands on its own while EVE is near it, one made a pass at most. Its mesh and idle load
-- off the game thread. One that is late or missing on this PC is said once and asked for again after SOON ticks, then
-- each RETRY. The others stand without it. The actors' paths stay in the store, so the next Lua load removes what this
-- one left.
-- A prop with parts (post.lua) gets one more of them a pass once it stands. A late part goes to the end of its line.
local Cast=require('world.residents.cast')
-- NEAR, FAR: cm within which one is made, past which it goes (story/adam/body/stand.lua's, as SOON and RETRY: 250 ms
-- ticks). HELLO, AWAY: cm within which one greets EVE, past which it greets her again.
local Stand={NEAR=15000,FAR=16000,SOON=8,RETRY=120,HELLO=400,AWAY=1200}

-- o: me() (core/where.lua's), online() true on the Online save, off() true after sbo off, talking(key) true while that
-- one's talk is open, game (game.lua's, or a fake: load(path, clip) an object, false while it loads or nil,
-- spawn(r, got) a body, add(d, p, got) one more part on it, same(d), remove(d), sweep(path, mesh)), gestures(d) (gestures.lua's for a body with an idle),
-- store (core/link.lua's), log(m).
function Stand.new(o)
    local self={}
    local here={} -- By key: {d=, gestures=, greeted=, turn=}.
    local said,late,again={},{},{}
    local swept=false
    local function save()
        local out={}
        for _,r in ipairs(Cast.LIST) do
            if here[r.key] then out[#out+1]=here[r.key].d.path..'|'..r.mesh end
        end
        pcall(o.store.save,table.concat(out,';'))
    end
    local function gone(r)
        pcall(o.game.remove,here[r.key].d)
        here[r.key]=nil
        save()
    end
    local function off(r,why)
        late[r.key]=again[r.key] and Stand.RETRY or Stand.SOON
        again[r.key]=true
        if not said[r.key] then o.log('no '..r.key..': '..tostring(why)) end
        said[r.key]=true
    end
    -- true when it stands now, so this pass makes no other one.
    local function build(r)
        if late[r.key] then
            late[r.key]=late[r.key]>1 and late[r.key]-1 or nil
            return
        end
        local mesh=o.game.load(r.mesh,r.static)
        local idle=not r.idle or o.game.load(r.idle,true)
        local face=not r.face or o.game.load(r.face)
        if mesh==nil or idle==nil or face==nil then return off(r,'not loaded yet or missing on this PC') end
        if not (mesh and idle and face) then return end
        local ok,d=pcall(o.game.spawn,r,{mesh=mesh,idle=idle,face=face})
        if not ok then return off(r,d) end
        here[r.key]={d=d,gestures=r.idle and o.gestures(d),turn=0}
        again[r.key]=nil
        save()
        o.log(r.key..' stands')
        return true
    end
    -- Its gestures: a greeting when EVE comes close, a talk clip after the other while its talk is open.
    local function live(r,s,cm)
        if not s.gestures then return end
        if r.talk and o.talking(r.key) then
            if not s.gestures.busy() then
                s.turn=s.turn%#r.talk+1
                s.gestures.show(r.talk[s.turn])
            end
        elseif cm>Stand.AWAY then s.greeted=nil
        elseif cm<=Stand.HELLO and not s.greeted then
            s.greeted=true
            if r.hello then s.gestures.show(r.hello) end
        end
        s.gestures.tick()
    end
    -- One more of its parts, if any is left. A late one is asked for again after SOON ticks, then each RETRY.
    local function dress(r,s)
        if s.wait then
            s.wait=s.wait>1 and s.wait-1 or nil
            return
        end
        if not s.left then
            s.left,s.late={},{}
            for i,p in ipairs(r.parts) do s.left[i]=p end
        end
        local p=s.left[1]
        if not p then return end
        local got,why={},nil
        for _,k in ipairs({'mesh','clip','look'}) do
            if p[k] then
                got[k]=o.game.load(p[k],not (p.skinned and k=='mesh'))
                if got[k]==false then return end
                if got[k]==nil then why=p[k]:match('[^.]+$')..' is not loaded yet or missing on this PC' end
            end
        end
        if not why then
            local ok,e=pcall(o.game.add,s.d,p,got)
            why=not ok and e or nil
        end
        table.remove(s.left,1)
        if not why then
            if not s.left[1] then o.log(r.key..' is complete') end
            return
        end
        if not s.late[p] then o.log(r.key..' lacks a part: '..tostring(why)) end
        s.wait=s.late[p] and Stand.RETRY or Stand.SOON
        s.late[p]=true
        s.left[#s.left+1]=p
    end
    local function far(at,r)
        local dx,dy,dz=at.X-r.at.X,at.Y-r.at.Y,at.Z-r.at.Z-Cast.FOOT
        return math.sqrt(dx*dx+dy*dy+dz*dz)
    end
    -- Every 250 ms, after sbo off too.
    function self.tick()
        if not swept then
            swept=true
            local ok,line=pcall(o.store.load)
            for path,mesh in (ok and line or ''):gmatch('([^|;]+)|([^|;]+)') do pcall(o.game.sweep,path,mesh) end
        end
        local m=not o.off() and o.me()
        local inside=m and m.map==Cast.MAP
        local made=false
        for _,r in ipairs(Cast.LIST) do
            local s=here[r.key]
            if s and not o.game.same(s.d) then -- The map was loaded again.
                gone(r)
                s=nil
            end
            local cm=inside and (not r.online or o.online()) and far(m.at,r)
            if not cm or cm>Stand.FAR then
                if s then gone(r) end
                late[r.key]=nil
            elseif s then
                live(r,s,cm)
                if r.parts then dress(r,s) end
            elseif cm<=Stand.NEAR and not made then made=build(r) end
        end
    end
    function self.stands(key) return here[key]~=nil end
    -- Its actor, its face (nil without one of its own) and the way it faces while it stands, else nil.
    function self.body(key)
        local s=here[key]
        return s and o.game.same(s.d) and {actor=s.d.actor,face=s.d.face,yaw=Cast.of(key).yaw} or nil
    end
    -- One of its acts by name, now. Nothing for one that does not stand or has no such act.
    function self.act(key,name)
        local s,r=here[key],Cast.of(key)
        local clip=s and s.gestures and r.acts and r.acts[name]
        if not clip then return end
        s.gestures.show(clip)
        s.gestures.tick()
    end
    return self
end
return Stand
