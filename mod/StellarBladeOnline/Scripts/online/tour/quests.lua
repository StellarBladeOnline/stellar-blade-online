-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Lily's quests in their order (online/tour/chain.lua walks them). id: the quest and its words (ui/text's
-- tour.quests). screen: the quest is done once the screen it names closes again, so Lily never talks over it; without
-- it, done as soon as its signal reads true (wiring.lua's sees). pays: Beta Seeds Lily gives at its end, once on a
-- coop save: the price of one tier 1 colour in Survival Protocol's shop (online/modes/sp/economy/rules.lua).
-- The last one ends in the story's first area, Eidos 7 (core/regions.lua).
return {
    {id='character',screen=true},
    {id='closet',screen=true},
    {id='wheel',screen=true},
    {id='chat',screen=true},
    {id='gun'},
    {id='clerk',screen=true,pays=15},
    {id='seeds',screen=true},
    {id='story'},
}
