-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/respec.lua: a respec clears one class's tree at Lieutenant Aria. It costs Beta Seeds =
-- BASE + ceil(XP spent in that tree / PER) and gives all that XP back (Schizo, 15 December). The two skills open from
-- the start stay open at zero steps with their variant. Every other skill closes. A variant is bought once (Schizo,
-- 15 December): a closed skill's bought variant goes to kept, and the skill has it again, off, once reopened.
-- p below is a class line of store.lua: {earned, xp, skills={[id]=bought}, resets, kept={[id]=true}}. free is
-- store.lua's FREE. In Online a respec is free while the XP spent in the tree is under FREE_UNDER (Schizo, 17
-- December).
local Respec={BASE=100,PER=256,KEY='class-respec-',FREE_UNDER=5000}
-- The XP spent in the tree.
function Respec.spent(p) return p.earned-p.xp end
-- online_free: the save is the Online save.
function Respec.price(spent,online_free)
    if online_free and spent<Respec.FREE_UNDER then return 0 end
    return Respec.BASE+(spent+Respec.PER-1)//Respec.PER
end
-- The ledger key of the next respec of a class that had resets of them: SP's ledger takes each key once.
function Respec.key(class,resets) return Respec.KEY..class..'-'..(resets+1) end
-- Whether p holds anything a respec clears: XP spent, a skill opened or a step bought.
function Respec.any(p,free)
    if Respec.spent(p)>0 then return true end
    for id,bought in pairs(p.skills) do
        if not free[id] then return true end
        for _,n in ipairs(bought) do if n>0 then return true end end
    end
    return false
end
-- The class line after the respec. p is not changed.
function Respec.clear(p,free)
    local q={earned=p.earned,xp=p.earned,skills={},resets=(p.resets or 0)+1,kept={}}
    for id in pairs(p.kept or {}) do q.kept[id]=true end
    for id,bought in pairs(p.skills) do
        if not free[id] and bought.variant~=nil then q.kept[id]=true end
        if free[id] then
            local zero={}
            for i in ipairs(bought) do zero[i]=0 end
            zero.variant=bought.variant
            q.skills[id]=zero
        end
    end
    return q
end
return Respec
