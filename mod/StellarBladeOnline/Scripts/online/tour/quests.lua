-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Lily's quests on the Online save in their order (online/tour/chain.lua walks them; Schizo's answer to Q18, 17 Dec).
-- id: the quest and its words (ui/text's tour.quests: name, how, and say, Lily's line when she gives it; a quest
-- without say is given without a line until her line is approved). screen: the quest is done once the screen it
-- names closes again, so Lily never talks over it; without it, done as soon as its signal reads true (wiring.lua's
-- sees). opt: an optional stop, given and listed only after the first story mission (the chain's first_mission()).
-- The story itself starts at Adam, never by a walk Lily asks for.
return {
    {id='tour'},
    {id='social'},
    {id='adam'},
    {id='closet',screen=true,opt=true},
    {id='wheel',screen=true,opt=true},
    {id='gun',opt=true},
    {id='clerk',screen=true,opt=true},
}
