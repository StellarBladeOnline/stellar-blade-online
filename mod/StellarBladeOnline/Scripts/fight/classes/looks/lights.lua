-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/lights.lua: the lights of a class skill (list.lua) on EVE's own body, on the game thread. A start
-- puts them in a queue. Each begins in the first frame after its time and ends after its seconds.
-- A light is a UNiagaraComponent that UNiagaraFunctionLibrary's SpawnSystemAttached makes on a socket of her mesh. It
-- is made inactive, gets its colours and values and starts then: a colour set after the start is ignored. The engine
-- does not end it by itself (bAutoDestroy false), so what is held here is there until it is taken away. Her body of
-- another world took its lights with it: they are forgotten, never touched.
-- core/keep.lua holds the systems. Nothing is loaded here. One that is not in memory gives no light.
-- Only the body that eve() gives gets one, the player's own. A friend's or an Online player's body never does.
local U=require('core.unreal')
local List=require('fight.classes.looks.list')
local Lights={}
local SNAP=2 -- EAttachLocation::SnapToTarget.
local AT,TURN={X=0,Y=0,Z=0},{Pitch=0,Yaw=0,Roll=0}
-- o: eve() her character, nil without one; off() whether no light may show: the module off, EVE down or in a cutscene;
-- paused() whether the game is paused or in photo mode: no light begins or ends then; get(path) a system the keep
-- holds, nil until it is in memory; clock() in seconds; log(text).
function Lights.new(o)
    local self={}
    local queue,lit={},{} -- What waits {id, light, due} and what shines {id, component, ends}.
    local on=nil -- The address of the body they are for.
    local time,last=0,nil -- Seconds without the pauses, and the clock when they were counted.
    local failed={} -- What was logged once.
    local function fail(id,why)
        why='looks: a light of '..id..' failed: '..tostring(why)
        if not failed[why] then failed[why]=true o.log(why) end
    end
    local function drop()
        queue,lit,on={},{},nil
    end
    local function away(e)
        local ok,why=pcall(function() if U.valid(e[2]) then e[2]:K2_DestroyComponent(e[2]) end end)
        if not ok then fail(e[1],why) end
    end
    -- Her character and its address, nil while there is none.
    local function body()
        local ok,eve,at=pcall(function()
            local her=o.eve()
            return her,her and U.address(her)
        end)
        if ok and eve then return eve,at end
    end
    -- One that cannot be read counts as off.
    local function off()
        local ok,is=pcall(o.off)
        return not ok or is
    end
    local function begin(eve,id,l)
        local system=assert(o.get(l.system),l.system..' is not in memory')
        local c=assert(U.valid(U.find('/Script/Niagara.Default__NiagaraFunctionLibrary'):SpawnSystemAttached(system,
            eve.Mesh,FName(l.socket),AT,TURN,SNAP,false,false,0,false)),'not made')
        lit[#lit+1]={id,c,time+l.seconds}
        for name,v in pairs(l.colours) do c:SetVariableLinearColor(FName(name),{R=v[1],G=v[2],B=v[3],A=1}) end
        for name,v in pairs(l.values) do
            if type(v)=='boolean' then c:SetVariableBool(FName(name),v) else c:SetVariableFloat(FName(name),v) end
        end
        c:Activate(true)
        if l.scale then c:SetWorldScale3D({X=l.scale,Y=l.scale,Z=l.scale}) end
    end
    local function has(id)
        for _,e in ipairs(queue) do if e[1]==id then return true end end
        for _,e in ipairs(lit) do if e[1]==id then return true end end
        return false
    end
    -- The lights of a skill that starts now, by its id. A passive may start again before they are over: those go on.
    -- None for a skill whose move has no row yet: their times are those of the move.
    function self.start(id)
        local look=List.LOOKS[id]
        if not (look and look.lights) or look.move and not look.rows or has(id) or off() then return end
        local eve,at=body()
        if not eve then return end
        if at~=on then drop() on=at end
        if not (queue[1] or lit[1]) then last=o.clock() end
        for _,l in ipairs(look.lights) do queue[#queue+1]={id,l,time+l.at} end
    end
    -- Each frame.
    function self.frame()
        if not (queue[1] or lit[1]) then return end
        local now=o.clock()
        local passed=now-last
        last=now
        if o.paused() then return end
        time=time+passed
        local eve,at=body()
        if at~=on then return drop() end
        if off() then return self.stop() end
        for i=#lit,1,-1 do
            if time>=lit[i][3] then away(table.remove(lit,i)) end
        end
        local i=1
        while queue[i] do
            if time>=queue[i][3] then
                local e=table.remove(queue,i)
                local ok,why=pcall(begin,eve,e[1],e[2])
                if not ok then fail(e[1],why) end
            else i=i+1 end
        end
    end
    -- Every light off now: sbo off, the module off.
    function self.stop()
        if not (queue[1] or lit[1]) then return end
        local _,at=body()
        if at==on then for _,e in ipairs(lit) do away(e) end end
        drop()
    end
    return self
end
return Lights
