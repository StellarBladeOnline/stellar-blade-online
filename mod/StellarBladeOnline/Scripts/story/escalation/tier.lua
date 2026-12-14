-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/tier.lua: the escalation tier of one coop save, 0 to 6. Closed until the player opens it, which
-- takes a finished story. There is no way back. A kill of a raid boss above the tier raises it by one (beaten()).
-- The file (o.read, o.write) is one line: v1 tier=<0-6> last=<key of the kill that raised it|->. No file: closed. A
-- file that does not parse or cannot be read: closed and never written over, so a player's progress is not lost. One
-- that cannot be read (another program holds it) is read again every AGAIN s and a kill waits for it meanwhile.
-- A save whose story reads unfinished for STOOD s is closed with a file too: a new game in that slot found the old
-- save's. The file stays.
local Tier={TOP=6,STOOD=3,AGAIN=1} -- STOOD: s the same story answer stands before it counts (a load keeps the last's).

-- The file's line: {tier, last}, or nil.
function Tier.parse(text)
    local n,last=(text or ''):match('^v1 tier=([0-6]) last=(%S+)%s*$')
    if not n then return nil end
    return {tier=math.tointeger(tonumber(n)),last=last~='-' and last or nil}
end
function Tier.text(s) return string.format('v1 tier=%d last=%s\n',s.tier,s.last or '-') end

-- o: save() the save's key (its own file), nil off a coop save, in Online and after sbo off; read(key) that file's
-- text, or nil and true when it is there and cannot be read; write(key, text) true once on disk; finished() whether the
-- story is finished, nil when not read; say(id, ...) a notice; clock() in seconds; log(m).
function Tier.new(o)
    local self={}
    local key,s,broken=nil,nil,false -- The save's key, its {tier, last} (nil: closed), a file we must not touch.
    local again=nil -- When the file that cannot be read is read again.
    local answer,since=nil,0 -- finished()'s answer and since when it stands.
    local unwritten=false -- The failed write was logged.
    local function load()
        local k=o.save()
        if k==key and not (again and o.clock()>=again) then return end
        if k~=key then key,s,broken,answer,again=k,nil,false,nil,nil end
        if not k then return end
        local text,unread=o.read(k)
        s=Tier.parse(text)
        again=text==nil and unread and o.clock()+Tier.AGAIN or nil
        local was=broken
        broken=not s and (text~=nil or unread==true)
        if broken and not was then
            o.log('the file of save '..k..' does not parse or cannot be read: closed, the file stays')
        end
    end
    local function unfinished() return answer==false and o.clock()-since>=Tier.STOOD end
    local function put(new)
        if o.write(key,Tier.text(new)) then s,unwritten=new,false return true end
        if not unwritten then unwritten=true o.log('the tier was not written') end
        return false
    end
    -- Every 250 ms.
    function self.tick()
        load()
        local now=nil
        if key then now=o.finished() end
        if now~=answer then answer,since=now,o.clock() end
    end
    -- 0 to 6, or nil while closed.
    function self.tier()
        load()
        return s and not unfinished() and s.tier or nil
    end
    -- nosave, open (the tier second), broken, ready (it may be opened), unfinished or wait (the story is not read yet).
    function self.state()
        load()
        if not key then return 'nosave' end
        if s and not unfinished() then return 'open',s.tier end
        if broken then return 'broken' end
        if answer==nil or o.clock()-since<Tier.STOOD then return 'wait' end
        return answer and 'ready' or 'unfinished'
    end
    -- Opens it at tier 0: true, or false and the state that refuses (unwritten: the file was not written).
    function self.open()
        local state=self.state()
        if state~='ready' then return false,state end
        if not put({tier=0}) then return false,'unwritten' end
        o.log('opened at tier 0 on save '..key)
        return true
    end
    -- A kill by EVE of a raid boss of boss tier b under kill key k: the tier after it, nil while closed (nil and true on
    -- an unfinished story: it stays so, nothing to wait for), false when the file cannot be read now or the raise was
    -- not written (the caller tries again). The same key never raises twice.
    function self.beaten(b,k)
        load()
        if key and unfinished() then return nil,true end
        if again then return false end
        if not s then return nil end
        if k~=s.last and b>s.tier then
            if not put({tier=s.tier+1,last=k}) then return false end
            o.log('tier '..s.tier..' by '..k)
            o.say('raised',s.tier)
        end
        return s.tier
    end
    return self
end
return Tier
