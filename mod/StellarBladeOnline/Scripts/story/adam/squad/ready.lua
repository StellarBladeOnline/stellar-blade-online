-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/squad/ready.lua: the Starfall Squad's ready check before a mission, pure. The leader starts it and is
-- ready. Each other member readies; one who cannot (o.can: no class, the mission locked, the tier not open) is
-- refused with that reason. The mission goes once every member is ready, or WINDOW s after the start with the members
-- ready then. Nothing calls it until the Online party exists (Q52).
local Ready={WINDOW=30}
-- o: leader (an id), members (the ids, the leader among them), can(id) true, or false and why ('no_class', 'locked',
-- 'tier'), now() in s.
function Ready.new(o)
    local self={}
    local at,ready,gone=nil,{},false
    local function member(id)
        for _,m in ipairs(o.members) do if m==id then return true end end
        return false
    end
    -- Starts the check: true, or false and why ('not_leader', 'running' or can's).
    function self.start(by)
        if by~=o.leader then return false,'not_leader' end
        if at and not gone then return false,'running' end
        local ok,why=o.can(by)
        if not ok then return false,why end
        at,ready,gone=o.now(),{[by]=true},false
        return true
    end
    -- Member id ready: true, or false and why ('not_started', 'not_member' or can's).
    function self.ready(id)
        if not at or gone then return false,'not_started' end
        if not member(id) then return false,'not_member' end
        local ok,why=o.can(id)
        if not ok then return false,why end
        ready[id]=true
        return true
    end
    -- The seconds left, nil while no check runs.
    function self.left()
        if at and not gone then return math.max(0,at+Ready.WINDOW-o.now()) end
    end
    -- Each tick: the members who go (in members' order) once the check ends, else nil.
    function self.tick()
        if not at or gone then return nil end
        local list,all={},true
        for _,id in ipairs(o.members) do
            if ready[id] then list[#list+1]=id else all=false end
        end
        if all or o.now()>=at+Ready.WINDOW then
            gone=true
            return list
        end
    end
    return self
end
return Ready
