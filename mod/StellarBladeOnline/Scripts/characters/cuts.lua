-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Written by tools/characters/cuts_table.py from tools/characters/data/cuts.json: do not edit. The Lily cuts of
-- EVE's suits in the container zSBO_LilyCuts_P (native/src/characters/cut.h swaps SB's suit for them in SB's
-- dress): suits gives each suit's object path its cut per skin group of characters/skins.lua. A suit with no
-- skin material has one cut for every group, in the folder all.
local Skins=require('characters.skins')
local Cuts={}
Cuts.suits={
    ['/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_09.CH_P_EVE_09',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_09.CH_P_EVE_09',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_09.CH_P_EVE_09',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_09.CH_P_EVE_09',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_09.CH_P_EVE_09',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10']={
        lily='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_20.CH_P_EVE_20',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_20.CH_P_EVE_20',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_20.CH_P_EVE_20',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_20.CH_P_EVE_20',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_20.CH_P_EVE_20',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49.CH_P_EVE_49']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_49.CH_P_EVE_49',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_49.CH_P_EVE_49',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_49.CH_P_EVE_49',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_49.CH_P_EVE_49',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_49.CH_P_EVE_49',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50.CH_P_EVE_50']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_50.CH_P_EVE_50',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_50.CH_P_EVE_50',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_50.CH_P_EVE_50',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_50.CH_P_EVE_50',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_50.CH_P_EVE_50',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_Fusion/CH_P_EVE_Fusion.CH_P_EVE_Fusion']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_Fusion.CH_P_EVE_Fusion',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_Fusion.CH_P_EVE_Fusion',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_Fusion.CH_P_EVE_Fusion',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_Fusion.CH_P_EVE_Fusion',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_Fusion.CH_P_EVE_Fusion',
    },
    ['/Game/Art/Character/PC/CH_P_EVE_Fusion/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc']={
        lily='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc',
        lily_yorha='/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc',
        lily_rainy='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc',
        lily_offduty='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc',
        lily_stargazer='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc',
    },
}
local is={}
for _,by in pairs(Cuts.suits) do for _,cut in pairs(by) do is[cut]=true end end
-- The cut of SB's suit (its object path) for the Lily row id (a roster id of skins.lua's rows), nil for none.
function Cuts.of(suit,id)
    local by,group=Cuts.suits[suit],Skins.rows[id]
    return by and group and by[group] or nil
end
-- Whether a mesh (its object path) is one of the cuts.
function Cuts.is(path) return is[path]==true end
return Cuts
