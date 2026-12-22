-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/objective/objective.lua: the first hour's next target, for the HUD objective line (ui/objective_hud.lua)
-- and the map icons (export tour's target()). Lily's tour stop or social step while one is her current quest; else
-- Aria while the character has no class and has not met her; else nothing while that is not known yet; else Adam while
-- his framing line is still to hear; else nil.
local Objective={}
-- v: {at (the chain's current quest id or nil), class (true: a class is set or Aria was met, false: neither, nil:
-- fight.classes absent), wait (true: fight.classes' Online class record is not read yet), adam (true: Adam's talk is
-- still to do, false: done, nil: story.adam absent)}. Returns 'tour', 'social', 'aria', 'adam' or nil.
function Objective.target(v)
    if v.at=='tour' or v.at=='social' then return v.at end
    if v.class==false then return 'aria' end
    if v.wait then return nil end -- Aria may still be first: never Adam before her.
    if v.adam==true then return 'adam' end
    return nil
end
-- The world markers (Q14): each of Aria and Adam until the first talk with them, whatever Lily's current quest. v as
-- target()'s. Returns a list of 'aria' and 'adam', in that order.
function Objective.marks(v)
    local out={}
    if v.class==false then out[#out+1]='aria' end
    if v.adam==true then out[#out+1]='adam' end
    return out
end
return Objective
