-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/icons.lua, data: an icon for every skill. No two skills of a class share one. Each is an SB
-- name. The paths a screen of some skills wants from the keep are each ones the keep takes.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Icons=require('fight.classes.ui.tree.icons')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Keep=require('core.keep')
for id in pairs(Nodes) do
    local n=Icons.SKILL[id]
    assert(n and n:match('^SI_[%w_]+$'),id)
end
for id in pairs(Icons.SKILL) do assert(Nodes[id],id..': no such skill') end
for class in pairs(Skills.OF) do
    local seen={}
    for _,id in ipairs(Skills.list(class)) do
        assert(not seen[Icons.SKILL[id]],class..' shares '..Icons.SKILL[id])
        seen[Icons.SKILL[id]]=true
    end
end
assert(Icons.icon('brace')=='/Game/Art/UI/Texture/Skill/skill_icon/SI_JustParry1.SI_JustParry1',Icons.icon('brace'))
assert(Icons.art('get')=='/Game/Art/UI/Texture/Skill/frame_get.frame_get',Icons.art('get'))
assert(Icons.art('focus')=='/Game/Art/UI/Texture/Skill/frame_forcus.frame_forcus')
local paths=Icons.paths({'brace'})
assert(#paths==12,#paths) -- The icon, 6 frames and the background, the ring's 4 and the middle.
assert(Icons.art('wedge')=='/Game/Art/UI/Texture/Skill/sector_whole.sector_whole')
assert(Icons.art('ring')=='/Game/Art/UI/Texture/Skill/circle_set.circle_set')
for _,p in ipairs(paths) do assert(Keep.path_ok(p),p) end
assert(#Icons.paths({'heal_pulse','vital_strike','second_wind'})==14)
print('classes tree icons_test ok')
