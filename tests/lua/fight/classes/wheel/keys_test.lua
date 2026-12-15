-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wheel/keys.lua: the grenade action's buttons as XInput bits and virtual keys; the ones that cannot hold
-- the wheel; the read of the input settings.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Keys=require('fight.classes.wheel.keys')
local function of(...)
    local list={}
    for i,n in ipairs({...}) do list[i]={name=n} end
    local k=Keys.of(list)
    return ('%d %d %d %s'):format(k.pad,k.keys[1],k.keys[2],table.concat(k.no,','))
end
assert(of()=='0 0 0 ')
assert(of('Gamepad_DPad_Down','R')=='2 82 0 ',of('Gamepad_DPad_Down','R'))
assert(of('None','R','None')=='0 82 0 ',of('None','R','None'))
assert(of('Gamepad_DPad_Up','Gamepad_RightThumbstick')=='129 0 0 ')
assert(of('ThumbMouseButton','F4')=='0 5 115 ' and of('Two','NumPadNine')=='0 50 105 ' and of('Zero')=='0 48 0 ')
-- the wheel's own buttons and the ones the native part cannot read stay the game's
for _,n in ipairs({'Q','E','A','RightMouseButton','LeftMouseButton','Escape','Gamepad_LeftShoulder',
        'Gamepad_RightShoulder','Gamepad_FaceButton_Bottom','Gamepad_FaceButton_Right','Gamepad_LeftTrigger',
        'Gamepad_Special_Right','Tilde'}) do
    assert(of(n)=='0 0 0 '..n,of(n))
end
assert(of('Gamepad_DPad_Down','Q')=='2 0 0 Q','The pad still opens it')
assert(of('R','T','G')=='0 82 84 G')
assert(Keys.of({{name='Q'},{name='T'},{name='R'}}).name=='T' and Keys.of({}).name==nil)
local k=Keys.of({{name='R',with=true},{name='T'}})
assert(k.keys[1]==84 and k.no[1]=='R with another key')
-- the input settings: this action's rows alone
local rows={{ActionName='Item_UseHeal',Key={KeyName='T'}},{ActionName='Item_UseUtil',Key={KeyName='R'},bShift=false},
    {ActionName='Item_UseUtil',Key={KeyName='G'},bCtrl=true},
    {ActionName='Item_UseUtil',Key={KeyName='Gamepad_DPad_Down'}}}
local settings
require('core.unreal').find=function(path)
    assert(path=='/Script/Engine.Default__InputSettings')
    return settings or error('unavailable')
end
assert(not pcall(Keys.read))
settings={ActionMappings=rows}
k=Keys.read()
assert(k.pad==2 and k.keys[1]==82 and k.keys[2]==0 and #k.no==1 and k.no[1]=='G with another key')
print('classes keys_test ok')
