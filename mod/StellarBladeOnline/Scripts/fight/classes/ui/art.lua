-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/art.lua: the pictures of the class screen (choice/view.lua) and of the class tree (tree/view.lua),
-- data only. FRAME: SB's own textures under /Game/Art/UI/Texture/ (the pak listing of build 26123051), kept in memory by
-- core/keep.lua: paths(). PAINTING: SB's painting behind each class and how much larger than the screen it is drawn (some
-- have clear bars at their edges). They are up to 3840 x 2160, so shell.lua loads the one shown off the game thread and
-- nothing keeps it. The other pictures are SBO's own drawings, white on alpha, files of Scripts\fight\classes:
-- emblems (a class, 200 x 200), heroes (the same emblem, 512 x 512), icons (a skill), kinds (a kind of node, by its word
-- in ui/text's steps.kinds, and the self-heal every class but the Vitalist has), variants (by its skill) and tiers (the
-- emblems of the difficulty tiers, copies of story.adam's). pictures() lists them all.
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Art={}
local T='/Game/Art/UI/Texture/'
local function object(p) return T..p..'.'..p:match('[^/]+$') end
Art.FRAME={slot='Common/Slot/Slot_Nomal',focus='Common/Slot/Slot_Focus',line='Common/Slot/Slot_Line_Hover',
    dots='Common/edge_box_pattern',fade='Album/T_Thumbnail_Bottom_BG',glow='Common/blur_circle',
    ring='Skill/circle_set',rim='Skill/circle_dot',centre='Skill/frame_center',node='Skill/frame_normal',
    full='Skill/frame_get',variant='Skill/frame_normal_p',hover='Skill/Skill_Slot_Hover'}
local ORDER={'slot','focus','line','dots','fade','glow','ring','rim','centre','node','full','variant','hover'}
Art.PAINTING={
    vitalist={'046',1.26},overseer={'019',1.16},exoguard={'037',1},mechanist={'023',1.1},
    descender={'001',1},lancer={'015',1},tachyon={'010',1.1},splicer={'032',1.08},
}
-- The colour of each pair of classes (classes.lua's pair), linear as the engine takes it.
local function linear(byte) local c=byte/255; return c<=0.04045 and c/12.92 or ((c+0.055)/1.055)^2.4 end
local function rgb(r,g,b) return {R=linear(r),G=linear(g),B=linear(b),A=1} end
Art.ROLE={healing=rgb(143,227,200),defense=rgb(127,196,255),attack=rgb(255,154,134),balanced=rgb(232,201,135)}
Art.KINDS={'cooldown','healing','shield','damage','time','range','cost','charges','less','beta','targets'}
Art.DRESSING='dressing'
Art.TIERS={'dawn','dusk','eclipse','abyss','void','extinction'}
function Art.frame(key) return object(Art.FRAME[key]) end
-- A class's painting: its path and its size over the screen's.
function Art.painting(class)
    local p=Art.PAINTING[class]
    if p then return object('ArtBook/ArtBook_World_'..p[1]),p[2] end
end
-- What the keep holds.
function Art.paths()
    local out={}
    for i,key in ipairs(ORDER) do out[i]=Art.frame(key) end
    return out
end
-- SBO's drawings as {folder, name}, in the order they are read: what the class screen shows first.
function Art.pictures()
    local out={}
    local function add(folder,name) out[#out+1]={folder,name} end
    for _,c in ipairs(Classes.LIST) do add('emblems',c.id) end
    for _,c in ipairs(Classes.LIST) do for _,id in ipairs(Skills.list(c.id)) do add('icons',id) end end
    add('kinds',Art.DRESSING)
    for _,c in ipairs(Classes.LIST) do add('heroes',c.id) end
    for _,name in ipairs(Art.TIERS) do add('tiers',name) end
    for _,kind in ipairs(Art.KINDS) do add('kinds',kind) end
    for _,c in ipairs(Classes.LIST) do for _,id in ipairs(Skills.list(c.id)) do add('variants',id) end end
    return out
end
return Art
