-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Stellar Closet: the slot taxonomy. Pure Lua, no engine calls, so tests run offline.
--
-- Every wearable sits in one slot. Each slot has:
--   layer  0 base (the body and what is painted on it), 1 mid, 2 outer, 3 accents and hardware, 99 the FullOutfit
--          override. A shown piece hides the body regions that shown pieces on higher layers cover.
--   group  "body" slots are the ones a FullOutfit suppresses; "head" and "weapon" slots survive it.
--   kind   how the piece is made: "mesh" (a component of its own: one of the ghost's parts), "swap" (replaces one of
--          EVE's own meshes: hair, face, ears, weapon), "skin" (painted on the base body: tattoos, makeup, tan),
--          "colour" (a colour on what is there: eyes, nails, skin tone) or "body" (the base body or one of its own
--          details). Only "mesh" costs a ghost part.
--   menu   the region it belongs to (Slots.MENUS; Weapon and FullOutfit sit in "weapon" and "full").
--   sub    its subcategory in that region's Slots.MENUS subs (nil in a region with none).
--   glyph  the picture its menu tiles show: closet/ui/icons/<glyph>.png (tools/closet_icons/ renders it). Slots of
--          one kind share one (every tattoo slot shows "tattoo").
-- A left and a right piece have a slot each (EarringL, EarringR). A pair is one item in the L slot that also occupies
-- the R slot. The order of Slots.LIST is the deterministic apply order inside a layer.
local Slots = {}

Slots.FULL_OUTFIT = 'FullOutfit'

-- The closet's regions, in screen order: {id, subs}. Head is the Head page's; the others are the Body page's (Mix and
-- Match), Base Body first and Skin and Shape (Body) last (Schizo 5 Dec 2026). A region with subs shows one row of
-- subcategories (each slot's sub, Slots.in_menu(menu, sub)); one without lists its slots flat. Weapon and FullOutfit
-- sit in the menus "weapon" and "full", which are no region.
Slots.MENUS = {
    {id = 'head', subs = {'hair', 'face', 'eyes', 'piercings', 'accessories'}},
    {id = 'base'},
    {id = 'torso', subs = {'clothing', 'piercings', 'tattoos'}},
    {id = 'hips'},
    {id = 'intimate', subs = {'hair', 'piercings', 'decals'}},
    {id = 'arms'},
    {id = 'legs'},
    {id = 'body', subs = {'skin', 'shape'}},
}

-- {id, layer, group, kind, menu, glyph, sub, hidden}
Slots.LIST = {
    -- Layer 0: the base body and what is painted on it.
    {'BaseBody', 0, 'body', 'body', 'base', 'body'},
    {'SkinSuit', 0, 'body', 'mesh', 'body', 'skin_suit', 'skin'},
    {'SkinTone', 0, 'body', 'colour', 'body', 'skin_tone', 'skin'},
    {'TanLines', 0, 'body', 'skin', 'body', 'tan_lines', 'skin'},
    {'SkinShine', 0, 'body', 'skin', 'body', 'shine', 'skin'},
    {'Dermal', 0, 'body', 'skin', 'body', 'glow', 'skin'},          -- body glows and LEDs
    {'TattooFull', 0, 'body', 'skin', 'body', 'tattoo', 'skin'},
    {'TattooChest', 0, 'body', 'skin', 'torso', 'tattoo', 'tattoos'},
    {'TattooStomach', 0, 'body', 'skin', 'torso', 'tattoo', 'tattoos'},
    {'TattooBack', 0, 'body', 'skin', 'torso', 'tattoo', 'tattoos'},
    {'TattooShoulders', 0, 'body', 'skin', 'torso', 'tattoo', 'tattoos'},
    {'DecalChest', 0, 'body', 'skin', 'torso', 'tattoo', 'tattoos'},
    {'TattooUpperArm', 0, 'body', 'skin', 'arms', 'tattoo'},
    {'TattooForearm', 0, 'body', 'skin', 'arms', 'tattoo'},
    {'TattooHand', 0, 'body', 'skin', 'arms', 'tattoo'},
    {'Fingernails', 0, 'body', 'colour', 'arms', 'nails'},
    {'TattooHips', 0, 'body', 'skin', 'hips', 'tattoo'},
    {'TattooLowerBack', 0, 'body', 'skin', 'hips', 'tattoo'},
    {'TattooButt', 0, 'body', 'skin', 'hips', 'tattoo'},
    {'DecalButt', 0, 'body', 'skin', 'hips', 'tattoo'},
    {'PubicHair', 0, 'body', 'skin', 'intimate', 'curl', 'hair'},
    {'Anus', 0, 'body', 'body', 'intimate', 'body', nil, true},   -- no sub names it: hidden from the rows
    {'TattooPubic', 0, 'body', 'skin', 'intimate', 'tattoo', 'decals'},
    {'DecalPubic', 0, 'body', 'skin', 'intimate', 'tattoo', 'decals'},
    {'TattooThigh', 0, 'body', 'skin', 'legs', 'tattoo'},
    {'TattooCalf', 0, 'body', 'skin', 'legs', 'tattoo'},
    {'TattooFoot', 0, 'body', 'skin', 'legs', 'tattoo'},
    {'Toenails', 0, 'body', 'colour', 'legs', 'nails'},
    -- Layer 1: mid
    {'UndergarmentTop', 1, 'body', 'mesh', 'torso', 'bra', 'clothing'},
    {'UndergarmentBottom', 1, 'body', 'mesh', 'hips', 'underwear'},
    {'Legs', 1, 'body', 'mesh', 'legs', 'legwear'},             -- stockings, socks, leggings
    -- Layer 2: outer
    {'Chest', 2, 'body', 'mesh', 'torso', 'top', 'clothing'},
    {'Pants', 2, 'body', 'mesh', 'hips', 'bottoms'},
    {'Shoes', 2, 'body', 'mesh', 'legs', 'shoes'},
    {'Gloves', 2, 'body', 'mesh', 'arms', 'gloves'},
    {'Sleeves', 2, 'body', 'mesh', 'arms', 'sleeves'},
    {'Belt', 2, 'body', 'mesh', 'hips', 'belt'},
    {'Garter', 2, 'body', 'mesh', 'hips', 'band'},
    {'ThighStraps', 2, 'body', 'mesh', 'legs', 'band'},
    {'Outerwear', 2, 'body', 'mesh', 'torso', 'jacket', 'clothing'},
    {'Cape', 2, 'body', 'mesh', 'torso', 'cape', 'clothing'},
    -- Layer 3: accents and hardware
    {'Collar', 3, 'body', 'mesh', 'torso', 'collar', 'clothing'},
    {'Necklace', 3, 'body', 'mesh', 'torso', 'necklace', 'clothing'},
    {'ChestHardware', 3, 'body', 'mesh', 'torso', 'harness', 'clothing'},   -- harness, straps
    {'NippleL', 3, 'body', 'mesh', 'torso', 'piercing', 'piercings'},
    {'NippleR', 3, 'body', 'mesh', 'torso', 'piercing', 'piercings'},
    {'Navel', 3, 'body', 'mesh', 'torso', 'piercing', 'piercings'},
    {'BraceletL', 3, 'body', 'mesh', 'arms', 'bracelet'},
    {'BraceletR', 3, 'body', 'mesh', 'arms', 'bracelet'},
    {'Rings', 3, 'body', 'mesh', 'arms', 'ring'},
    {'Armbands', 3, 'body', 'mesh', 'arms', 'band'},
    {'ClitPiercing', 3, 'body', 'mesh', 'intimate', 'piercing', 'piercings'},
    {'LabiaPiercing', 3, 'body', 'mesh', 'intimate', 'piercing', 'piercings'},
    {'AnalPlug', 3, 'body', 'mesh', 'intimate', 'jewel', 'piercings'},
    {'AnkletL', 3, 'body', 'mesh', 'legs', 'bracelet'},
    {'AnkletR', 3, 'body', 'mesh', 'legs', 'bracelet'},
    -- Head: survives a FullOutfit.
    -- A trailing true hides the slot from its menu's rows (Slots.in_menu); the slot itself stays.
    {'Face', 3, 'head', 'swap', 'head', 'face', 'face'},
    {'Hair', 3, 'head', 'swap', 'head', 'hair', 'hair'},
    {'Ponytail', 3, 'head', 'swap', 'head', 'ponytail', 'hair'},
    {'Eyes', 3, 'head', 'colour', 'head', 'eyes', 'eyes'},
    {'EarringL', 3, 'head', 'mesh', 'head', 'earring', 'accessories'},
    {'Glasses', 3, 'head', 'mesh', 'head', 'glasses', 'accessories'},
    {'Headwear', 3, 'head', 'mesh', 'head', 'headwear', 'accessories'},
    {'Mask', 3, 'head', 'mesh', 'head', 'mask', 'accessories'},
    {'Ears', 3, 'head', 'swap', 'head', 'ears', 'face', true},
    {'Makeup', 3, 'head', 'skin', 'head', 'makeup', 'face', true},
    {'FaceTattoo', 3, 'head', 'skin', 'head', 'tattoo', 'face', true},
    {'HairAccessory', 3, 'head', 'mesh', 'head', 'hair_accessory', 'accessories', true},
    {'EarringR', 3, 'head', 'mesh', 'head', 'earring', 'accessories', true},
    {'BrowPiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings'},
    {'NosePiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings'},
    {'SeptumPiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings'},
    {'BridgePiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings'},
    {'LipPiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings', true},
    {'TonguePiercing', 3, 'head', 'mesh', 'head', 'piercing', 'piercings', true},
    {'Weapon', 3, 'weapon', 'swap', 'weapon', 'weapon'},
    -- Override
    {Slots.FULL_OUTFIT, 99, 'override', 'mesh', 'full', 'full_outfit'},
}

-- Anatomical regions of a base or inner mesh (its material slots are named Mat_<Region> by convention).
Slots.REGIONS = {'HeadNeck', 'TorsoUpper', 'TorsoLower', 'Pelvis', 'ArmUpper', 'Forearm', 'Hand', 'Thigh', 'Calf',
    'Foot'}

Slots.BY_ID = {}
for index, entry in ipairs(Slots.LIST) do
    Slots.BY_ID[entry[1]] = {id = entry[1], layer = entry[2], group = entry[3], kind = entry[4], menu = entry[5],
        glyph = entry[6], sub = entry[7], hidden = entry[8] == true, order = index}
end

Slots.IS_REGION = {}
for _, region in ipairs(Slots.REGIONS) do Slots.IS_REGION[region] = true end

function Slots.known(id) return Slots.BY_ID[id] ~= nil end
function Slots.layer(id) return Slots.BY_ID[id] and Slots.BY_ID[id].layer end
function Slots.group(id) return Slots.BY_ID[id] and Slots.BY_ID[id].group end
function Slots.order(id) return Slots.BY_ID[id] and Slots.BY_ID[id].order end
function Slots.kind(id) return Slots.BY_ID[id] and Slots.BY_ID[id].kind end
function Slots.menu(id) return Slots.BY_ID[id] and Slots.BY_ID[id].menu end
function Slots.hidden(id) return Slots.BY_ID[id] and Slots.BY_ID[id].hidden end
function Slots.glyph(id) return Slots.BY_ID[id] and Slots.BY_ID[id].glyph end
function Slots.sub(id) return Slots.BY_ID[id] and Slots.BY_ID[id].sub end

-- The slot ids of one menu region, in LIST order (its screen order), the hidden slots left out; with sub, only that
-- subcategory's.
function Slots.in_menu(menu, sub)
    local out = {}
    for _, entry in ipairs(Slots.LIST) do
        if entry[5] == menu and not entry[8] and (sub == nil or entry[7] == sub) then out[#out + 1] = entry[1] end
    end
    return out
end

-- Sorts slot ids into apply order: layer first, then their place in LIST.
function Slots.sort(ids)
    table.sort(ids, function(a, b)
        local la, lb = Slots.layer(a), Slots.layer(b)
        if la ~= lb then return la < lb end
        return Slots.order(a) < Slots.order(b)
    end)
    return ids
end

return Slots
