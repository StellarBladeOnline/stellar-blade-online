-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's interact button for SBO's own interactions (a hall seat, the Xion lift, the modules' spots: main/input.lua):
-- its keys, a press, SB's gate and SB's glyph. Ghidra, build 26123051:
-- - SB's interact action is Interaction_Key (its text at 0x145c0b778). Its default keys are F and
--   Gamepad_RightTrigger (DefaultInput.ini of SB/Config, every row bCustomizeKey=True: the player rebinds them).
-- - SBBlueprintLibrary::GetKeyMappingsFromInputAction(FName action, bool, bool pad) (native entry 0x145d68920: name
--   0x145d61b08, exec 0x142666a80; impl FUN_14250f910) gives the action's live keys of the player's input object
--   (FUN_144667910), main keys first, for the pad (pad true) or the keyboard (its AZERTY layout picked by SB).
-- - SBBlueprintLibrary::GetTextureFromKeymapping(mapping, FName platform, FName tag) (native entry 0x145d68b60: name
--   0x145d61108, exec 0x142665f90; impl FUN_142510260) gives the key's glyph from UIKeyImageAssetTable; platform None
--   is the current platform (FUN_14250e800). SB's own HUD draws its glyphs so (WB_MainHUD_Dpad's UpdateItem_UseHealIcon).
-- - The gate: ASBPlayerController::InputActionStateMap (TMap<FName, uint8>, controller +0x6b0, its property params at
--   0x145eb1450). The interaction manager's tick FUN_141b35720 writes Interaction_Key's byte through FUN_141b3cdd0:
--   1 while an interactable of SB's is in reach, else 0. SB's bindings' predicate FUN_142047190 drops the action while
--   it reads 0. So 1: SB's prompt has the press; 0 or absent: SB does nothing with it and the press is ours.
-- - A press: APlayerController::IsInputKeyDown(FKey) reads whether the key is down now, so a tap that went down and up
--   within one frame is missed. APlayerController::WasInputKeyJustPressed(FKey) (its name 0x146614d20, exec
--   0x1448d6860, impl FUN_14466d590 on the PlayerInput at controller +0x3f0) reads the presses counted since the last
--   input pass (the key state's +0x28), so it has that tap too. Either counts as held for the poll.
-- o: {find=fn(path) -> object (core/unreal.lua's find), controller=fn -> the player controller or nil,
--     name=fn(text) -> FName, log=fn(line)}.
-- Interact.new(o) -> {poll() -> true once at a press, idle(), sb_has() -> true while SB's gate reads 1,
--     glyph(pad) -> SB's Texture2D or nil, the key's name}. Every engine call runs in pcall; a refusal is one line a
--     Lua load. The keys and glyphs are kept until idle(), which main/input.lua runs while no hint shows: a rebind in
--     SB's options (the game paused, so no hint) is read at the next hint.
local U=require('core.unreal')
local Interact={}
Interact.ACTION='Interaction_Key'
Interact.LIB='/Script/SB.Default__SBBlueprintLibrary'
Interact.KEYS={'F','Gamepad_RightTrigger'} -- The defaults (DefaultInput.ini): the keyboard's, the pad's.

function Interact.new(o)
    local self,said={},{}
    local function once(key,line) if not said[key] then said[key]=true; o.log(line) end end
    -- SB's mappings of the action for the pad or the keyboard: {{key=name, map=mapping}, ...}; the default on a refusal.
    local maps={}
    local function mappings(pad)
        if maps[pad] then return maps[pad] end
        local list={}
        local ok,e=pcall(function()
            U.each(o.find(Interact.LIB):GetKeyMappingsFromInputAction(o.name(Interact.ACTION),true,pad),function(_,m)
                local k=U.text(U.value_of(m.Key).KeyName)
                if k and k~='None' then list[#list+1]={key=k,map=m} end
            end)
        end)
        if not ok or #list==0 then
            once('keys','interact keys: SB gives no key of '..Interact.ACTION..(ok and '' or ' ('..U.why(e)..')')
                ..': F and the right trigger count')
            list={{key=Interact.KEYS[pad and 2 or 1]}}
        end
        maps[pad]=list
        return list
    end
    local idle=true -- Nothing read since the last idle().
    local keys,was=nil,true -- was: a key held or tapped at the last poll; true at the start, so a held key is no press.
    local function held()
        if not keys then
            local list={}
            for _,pad in ipairs({false,true}) do
                for _,m in ipairs(mappings(pad)) do list[#list+1]={KeyName=o.name(m.key)} end
            end
            keys=list
        end
        local pc=o.controller()
        if not pc then return false end
        for _,k in ipairs(keys) do
            if pc:IsInputKeyDown(k)==true or pc:WasInputKeyJustPressed(k)==true then return true end
        end
        return false
    end
    function self.poll()
        idle=false
        local ok,now=pcall(held)
        now=ok and now==true
        local pressed=now and not was
        was=now
        return pressed
    end
    local glyphs={}
    function self.idle() -- Each frame without a hint: nothing made unless something was read since.
        if not idle then keys,was,maps,glyphs,idle=nil,true,{},{},true end
    end
    function self.sb_has()
        local value
        local ok,e=pcall(function()
            U.value_of(o.controller().InputActionStateMap):ForEach(function(k,v)
                if U.text(k)==Interact.ACTION then value=U.value_of(v) end
            end)
        end)
        if not ok then once('gate','interact gate: SB\'s InputActionStateMap does not read ('..U.why(e)
            ..'): the press counts as ours') end
        return value==1
    end
    function self.glyph(pad)
        idle=false
        local g=glyphs[pad]
        if g and (g.tex==nil or U.valid(g.tex)) then return g.tex,g.key end
        local m=mappings(pad)[1]
        local tex
        if m.map then
            local ok,t=pcall(function()
                return U.valid(o.find(Interact.LIB):GetTextureFromKeymapping(m.map,o.name('None'),o.name('None')))
            end)
            tex=ok and t or nil
            if not tex then once('glyph','interact glyph: SB gives no texture for '..m.key
                ..(ok and '' or ' ('..U.why(t)..')')..': its name shows') end
        end
        glyphs[pad]={tex=tex,key=m.key}
        return tex,m.key
    end
    return self
end
return Interact
