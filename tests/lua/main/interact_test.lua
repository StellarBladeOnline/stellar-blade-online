-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- main/interact.lua on a fake SBBlueprintLibrary and player controller: SB's interact keys for the pad and the
-- keyboard (a rebound key polled, the old one not), the defaults with one line when SB's call is refused, a press on the
-- rising edge only (never for a key already held when the polling starts), SB's gate (Interaction_Key's byte in the
-- controller's InputActionStateMap: 1 SB has something in reach), SB's glyph for each device and the key's name when
-- SB gives no texture.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Interact=require('main.interact')
assert(Interact.ACTION=='Interaction_Key' and Interact.KEYS[1]=='F' and Interact.KEYS[2]=='Gamepad_RightTrigger')

local function name(s) return {ToString=function() return s end,s=s} end
-- SB's mappings, by device: pad true or false; each {Key={KeyName=}}.
local maps={[false]={'F'},[true]={'Gamepad_RightTrigger'}}
local refuse,calls,textures=false,{},{}
local function mapping(k) return {Key={KeyName=name(k)},k=k} end
local lib={}
function lib:GetKeyMappingsFromInputAction(action,main,pad)
    calls[#calls+1]='maps '..action.s..' '..tostring(main)..' '..tostring(pad)
    if refuse then error('refused') end
    local list={}
    for _,k in ipairs(maps[pad]) do list[#list+1]=mapping(k) end
    return list
end
function lib:GetTextureFromKeymapping(map,platform,tag)
    calls[#calls+1]='texture '..map.k..' '..platform.s..' '..tag.s
    return textures[map.k]
end
local down,gate={},nil
local pc={InputActionStateMap={ForEach=function(self,f)
    if gate=='raise' then error('no map') end
    f({get=function() return name('Jump') end,type=function() return 'LocalUnrealParam' end},1)
    if gate~=nil then f(name('Interaction_Key'),gate) end
end}}
function pc:IsInputKeyDown(key) return down[key.KeyName.s]==true end
local tapped={}
function pc:WasInputKeyJustPressed(key) return tapped[key.KeyName.s]==true end
local logs={}
local I=Interact.new{find=function(path) assert(path==Interact.LIB,path); return lib end,
    controller=function() return pc end,name=name,log=function(s) logs[#logs+1]=s end}

-- The keys of both devices; a press on the rising edge only.
assert(I.poll()==false,'nothing held')
assert(table.concat(calls,'|')=='maps Interaction_Key true false|maps Interaction_Key true true',table.concat(calls,'|'))
down.F=true; assert(I.poll()==true,'F pressed'); assert(I.poll()==false,'held: once')
down.F=nil; assert(I.poll()==false)
down.Gamepad_RightTrigger=true; assert(I.poll()==true,'RT pressed'); down.Gamepad_RightTrigger=nil
calls={}; I.poll(); assert(#calls==0,'the keys are kept until idle')
-- A tap that went down and up within one frame is a press, once; one that started before the first poll is none.
tapped.F=true; assert(I.poll()==true,'a short tap'); assert(I.poll()==false,'read twice'); tapped.F=nil
assert(I.poll()==false); I.idle(); tapped.F=true; assert(I.poll()==false,'tapped at the start'); tapped.F=nil; I.poll()
-- A key already held when polling starts is no press: it must go up first.
I.idle(); down.F=true; assert(I.poll()==false,'held at the start'); down.F=nil; I.poll()
down.F=true; assert(I.poll()==true); down.F=nil
-- A rebind in SB's options (the hint hides while paused, so idle runs): G is polled, F no more.
maps[false]={'G'}; I.idle(); I.poll()
down.F=true; assert(I.poll()==false,'F no more'); down.F=nil
down.G=true; assert(I.poll()==true,'G now'); down.G=nil
-- SB's call refused: the defaults, one line.
refuse=true; I.idle(); I.poll()
down.F=true; assert(I.poll()==true,'F by default'); down.F=nil; I.poll()
I.idle(); I.poll()
local n=0
for _,l in ipairs(logs) do if l:find('interact keys: SB',1,true) then n=n+1 end end
assert(n==1,'one line: '..table.concat(logs,'|'))
refuse=false; maps[false]={'F'}; I.idle()

-- SB's gate: 1 SB has something in reach; 0 or absent (nil) not; an unreadable map counts as none, one line.
gate=1; assert(I.sb_has()==true)
gate=0; assert(I.sb_has()==false)
gate=nil; assert(I.sb_has()==false,'absent')
gate='raise'; assert(I.sb_has()==false); assert(I.sb_has()==false)
n=0
for _,l in ipairs(logs) do if l:find('interact gate',1,true) then n=n+1 end end
assert(n==1,'one line for the map')
gate=nil

-- SB's glyph for the device (pad true or false), kept per device until idle; no texture: the key's name.
local tex_f={IsValid=function() return true end,type=function() return 'Texture2D' end}
local tex_rt={IsValid=function() return true end,type=function() return 'Texture2D' end}
textures={F=tex_f,Gamepad_RightTrigger=tex_rt}
calls={}
local t,k=I.glyph(false); assert(t==tex_f and k=='F')
assert(table.concat(calls,'|')=='maps Interaction_Key true false|texture F None None',table.concat(calls,'|'))
t,k=I.glyph(true); assert(t==tex_rt and k=='Gamepad_RightTrigger')
calls={}; I.glyph(false); I.glyph(true); assert(#calls==0,'kept')
textures={}; I.idle()
t,k=I.glyph(false); assert(t==nil and k=='F','no texture: the name')
refuse=true; I.idle(); t,k=I.glyph(true); assert(t==nil and k=='Gamepad_RightTrigger','refused: the default name')
print('interact_test: ok')
