-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of fight.bosses' boss bar name (fight/bosses/enemy.lua's boss_name): the live TextBlock SB writes
-- the boss's name in once a boss binds (TextBlock_BossName under /Engine/Transient), looked for again at most every
-- LOOK s while none is held, set to the raid zone boss's title when it shows another text. A read that fails forgets the
-- blocks and never raises. Game thread only.
local U=require('core.unreal')
local valid,text=U.valid,U.text
local BOSS_TEXT,LOOK,LIVE='TextBlock_BossName',10,'/Engine/Transient'
return function(clock,log)
    local boss,next_look={},0
    return function(name)
        local held=false
        for _,t in ipairs(boss) do held=held or valid(t)~=nil end
        local now=clock()
        if not held and now>=next_look then
            next_look,boss=now+LOOK,{}
            U.each(FindAllOf('TextBlock') or {},function(_,t)
                t=valid(t)
                if t and text(t:GetFName())==BOSS_TEXT and text(t:GetFullName()):find(LIVE,1,true) then
                    boss[#boss+1]=t
                end
            end)
        end
        for _,t in ipairs(boss) do
            -- After a map load a held block can be another object at the same place (fight.bosses runs its copy
            -- under pcall): a failed read forgets them all, looked for again at the next LOOK.
            local fine,e=pcall(function()
                local shown=valid(t) and text(t:GetText())
                if shown and shown~='' and shown~=name then
                    t:SetText(FText(name))
                    log('raid zone: boss name '..shown..' -> '..name)
                end
            end)
            if not fine then
                log('raid zone: boss name unread, looked for again: '..tostring(e))
                boss={}
                break
            end
        end
    end
end
