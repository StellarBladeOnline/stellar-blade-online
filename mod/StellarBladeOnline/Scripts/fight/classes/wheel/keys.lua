-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of closet/equip/hints.lua's walk of the input settings' ActionMappings (Hints.pad_key).
-- fight/classes/wheel/keys.lua: the player's own buttons of the grenade action, as the native part takes them
-- (native/src/fight/classes/wheel/hold.h): XInput bits for the pad and virtual keys for the keyboard and mouse. A
-- button the class wheel uses itself, or a key with Shift, Ctrl, Alt or Cmd, cannot hold it open: it stays the game's.
local U=require('core.unreal')
local Keys={}
Keys.ACTION='Item_UseUtil' -- A tap throws the grenade, a hold opens the grenade wheel.
local SETTINGS='/Script/Engine.Default__InputSettings'
-- The pad's buttons by their engine names, as ui/pad.h's PadKeys reads them. It reads no trigger and no Start button.
local PAD={Gamepad_DPad_Up=0x0001,Gamepad_DPad_Down=0x0002,Gamepad_DPad_Left=0x0004,Gamepad_DPad_Right=0x0008,
    Gamepad_Special_Left=0x0020,Gamepad_LeftThumbstick=0x0040,Gamepad_RightThumbstick=0x0080,
    Gamepad_FaceButton_Left=0x4000,Gamepad_FaceButton_Top=0x8000}
-- shortcut: the keys whose place depends on the keyboard's layout (Tilde, Comma and the like) are left out, add them
-- when a player binds one.
local KEYS={SpaceBar=0x20,LeftShift=0xA0,RightShift=0xA1,LeftControl=0xA2,RightControl=0xA3,LeftAlt=0xA4,RightAlt=0xA5,
    Tab=0x09,CapsLock=0x14,Enter=0x0D,BackSpace=0x08,Insert=0x2D,Delete=0x2E,Home=0x24,End=0x23,PageUp=0x21,
    PageDown=0x22,Left=0x25,Up=0x26,Right=0x27,Down=0x28,MiddleMouseButton=0x04,ThumbMouseButton=0x05,
    ThumbMouseButton2=0x06}
for c=string.byte('A'),string.byte('Z') do KEYS[string.char(c)]=c end
for i,name in ipairs({'One','Two','Three','Four','Five','Six','Seven','Eight','Nine'}) do
    KEYS[name],KEYS['NumPad'..name]=0x30+i,0x60+i
end
KEYS.Zero,KEYS.NumPadZero=0x30,0x60
for i=1,12 do KEYS['F'..i]=0x6F+i end
-- The wheel's own buttons: they turn its page, use a tool or close it.
for _,name in ipairs({'Q','E','A'}) do KEYS[name]=nil end
-- buttons: {{name=the engine's, with=true for a combination}, ...}. {pad=bits, keys={key, key}, no=the names that
-- cannot hold the wheel, name=the first key's}: 0 for none.
function Keys.of(buttons)
    local out,n={pad=0,keys={0,0},no={}},0
    for _,b in ipairs(buttons) do
        if b.name=='None' then -- An empty slot of the key settings.
        elseif PAD[b.name] then out.pad=out.pad|PAD[b.name]
        elseif KEYS[b.name] and not b.with and n<2 then n=n+1; out.keys[n],out.name=KEYS[b.name],out.name or b.name
        else out.no[#out.no+1]=b.name..(b.with and ' with another key' or '') end
    end
    return out
end
-- The action's buttons from the input settings. Raises when they cannot be read.
function Keys.read()
    local buttons={}
    U.each(U.find(SETTINGS).ActionMappings,function(_,m)
        if U.text(m.ActionName)~=Keys.ACTION then return end
        local key=U.value_of(m.Key)
        buttons[#buttons+1]={name=U.text(key.KeyName),
            with=m.bShift==true or m.bCtrl==true or m.bAlt==true or m.bCmd==true}
    end)
    return Keys.of(buttons)
end
return Keys
