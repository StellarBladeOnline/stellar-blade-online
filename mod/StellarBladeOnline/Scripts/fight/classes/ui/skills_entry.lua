-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/skills_entry.lua: the class tree's entry on SB's own Skills page (the pause menu's tab 5,
-- WB_NewSkill_Master). While that page shows and a class is played, a key hint 'Class Tree' stands left of SB's hints
-- (Enter Training, Reset Skill Tree, Exit) and C on the keyboard or R3 on the pad opens the class tree screen
-- (Schizo 15 Dec 2026). SB's Skills logic does not read either: its input handler FUN_14bdfb7e0 acts on the confirm
-- action, UI_LeftTrigger, UI_RightTrigger, UI_R_Triangle (reset), UI_F_Square (training) and UI_GameMenuSkill only
-- (Ghidra, build 26123051). The hint on a pad is SB's own hint part with UI_RightThumbstick (SB draws R3's glyph for the
-- pad it reads); on the keyboard SB's key icon KeyIcon_KeyBoard_C and the label, as the kit draws its key hints. The
-- press: R3 an edge of the closet's pad bits (4), read each frame; C a call of key() from main/keys.lua. Either runs
-- o.open() once, which closes the pause menu and asks the screen (wiring.lua).
-- o: kit, words() (ui/text's), keep (core/keep.lua), log(line), page() -> the pause menu's tab or nil, bits() -> the
-- pad bits or nil, pad() -> true while the last device is a pad, playing() -> true while a class is played, open().
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local Entry={GROUP='class_skills_hint',SKILLS=5,R3=4}
-- Left of SB's first hint ('F Enter Training' starts about x 2650 in a 3840 capture of the page), on its row.
Entry.RIGHT,Entry.Y=2610,1990
Entry.ICON=80 -- SB's keyboard key icons are 80 by 80 (ui/kit/kit.lua's KEY).
Entry.KEY='/Game/Art/UI/Texture/Interaction/PC/KeyIcon_KeyBoard_C.KeyIcon_KeyBoard_C'
-- A label's width estimate in kit units: closet/equip/hints.lua's numbers (its frame 24, a glyph 96, a column 32, a CJK
-- character two). shortcut: estimated, no geometry while paused; tune at the game check.
function Entry.width(label)
    local cols=0
    for _,ch in utf8.codes(label) do cols=cols+((ch>=0x1100 and ch<=0xD7A3 or ch>=0xF900 and ch<=0xFFEF) and 2 or 1) end
    return 24+96+32*cols
end
function Entry.new(o)
    local kit,log=o.kit,o.log or function() end
    local self={}
    local P,parts=Parts.new(kit,log,'class skills hint'),{}
    local shown,last_bits,said=false,nil,false
    kit.add(Entry.GROUP,{x=0,y=0,w=3840,h=2160,fixed=true},function(b)
        return {key=b.image(0,Entry.Y+10,Entry.ICON,Entry.ICON,nil,THEME.clear),
            label=b.text(0,Entry.Y+50,'','hint',THEME.text,{X=0,Y=0.5})}
    end)
    local function on_page() return o.page()==Entry.SKILLS and o.playing() end
    local function hide()
        if not shown then return end
        shown=false
        for _,rec in pairs(parts) do kit.drop(rec) end
        parts={}
        kit.show(Entry.GROUP,false)
    end
    local function draw()
        local v=kit.view(Entry.GROUP)
        if not v then return end
        local label=o.words().classes.screen.skills
        local x=Entry.RIGHT-Entry.width(label)
        if o.pad() then
            P.sync(parts,Entry.GROUP,{Parts.hint(x,Entry.Y,label,'UI_RightThumbstick')},1)
        else
            for _,rec in pairs(parts) do kit.drop(rec) end
            parts={}
        end
        local game=kit.alive(parts[1])
        local t=not game and o.keep.serves(Entry.KEY) and o.keep.get(Entry.KEY)
        v.key.show(not game)
        if not game then
            v.key.move(x,Entry.Y+10)
            v.key.tint(t and v.key.texture(t) and THEME.white or THEME.clear)
        end
        v.label.move(x+Entry.ICON+16,Entry.Y+50)
        v.label.set(game and '' or (t and '' or '[C] ')..label)
    end
    local function press(how)
        if not on_page() then return false end
        log('class skills hint: '..how..' on the Skills page')
        hide()
        o.open()
        return true
    end
    -- Each frame: the hint shown on the Skills page with a class, hidden elsewhere; an R3 press there opens the screen.
    function self.frame()
        if kit.off() or not kit.ready() then return end
        local bits=o.bits()
        local r3=bits~=nil and bits&Entry.R3~=0
        local edge=r3 and last_bits==false -- Pressed now, seen up at the last frame: a press, not a hold.
        if bits then last_bits=r3 else last_bits=nil end
        if not on_page() then return hide() end
        if edge then return press('R3') end
        if not shown then
            shown=true
            kit.show(Entry.GROUP,true)
            if not said then said=true; log('class skills hint: shown on the Skills page') end
        end
        draw()
    end
    -- C on the keyboard (main/keys.lua's class_skills_key): true when it opened the screen.
    function self.key() return press('C') end
    function self.stop() hide() end
    return self
end
return Entry
