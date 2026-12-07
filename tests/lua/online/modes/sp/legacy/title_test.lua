-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua's title setup with the real legacy files and fake UE4SS functions (host_test's
-- loader): with SBO installed SP leaves the title menu's WB_Lobby_Menu_Btn_ShortCut slot alone (SBO's online/entry
-- uses it): no SetVisibility, no SetText, no PressAccept hook on WB_Lobby_Menu_Slot_C:EventNotification. The dev Test
-- Map slot is still hidden. Loaded by SBO's legacy/host.lua the slot is SBO's whatever SP's own check of SBO's install
-- reads (StellarBladeOnline.dll, StellarBladeOnline : 1 in mods.txt): SP never writes or hooks it there either.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local say=print
local SEP=package.config:sub(1,1)

local function mkdir(path)
    os.execute(SEP=='\\' and ('mkdir "'..path..'"') or ("mkdir -p '"..path.."'"))
end
local function write(path,text)
    local f=assert(io.open(path,'wb'))
    f:write(text)
    f:close()
end
-- A Mods folder with mods.txt and an empty SP folder StellarBladeOnline\SurvivalProtocol; with sbo,
-- StellarBladeOnline.dll and StellarBladeOnline : 1.
local function mods(sbo)
    local root=os.tmpname()
    os.remove(root)
    mkdir(root..SEP..'StellarBladeOnline'..SEP..'SurvivalProtocol')
    write(root..SEP..'mods.txt','RoguelikeMode : 0\n'..(sbo and 'StellarBladeOnline : 1\n' or ''))
    if sbo then write(root..SEP..'StellarBladeOnline'..SEP..'StellarBladeOnline.dll','') end
    return root..SEP..'StellarBladeOnline'
end

-- Fake widgets: each write kept in calls.
local function widget(name,kids,vis,text)
    local w={kids=kids or {},vis=vis or 4,text=text,calls={}}
    function w:IsValid() return true end
    function w:GetAddress() return self end
    function w:GetFName() return {ToString=function() return name end} end
    function w:GetFullName() return 'WB_Lobby_C /Engine/Transient.GameEngine.'..name end
    function w:IsInViewport() return true end
    function w:GetChildrenCount() return #self.kids end
    function w:GetChildAt(i) return self.kids[i+1] end
    function w:GetVisibility() return self.vis end
    function w:SetVisibility(v) self.vis=v self.calls[#self.calls+1]='SetVisibility '..v end
    function w:GetText() local t=self.text return {ToString=function() return t end} end
    function w:SetText(t) self.text=t self.calls[#self.calls+1]='SetText '..tostring(t) end
    return w
end

local hooks={}
RegisterHook=function(path) hooks[#hooks+1]=path return 1,2 end
NotifyOnNewObject=function() end
RegisterKeyBind=function() end
RegisterLoadMapPreHook=function() end
RegisterLoadMapPostHook=function() end
ExecuteWithDelay=function() end
ExecuteInGameThread=function() end
local found={}
StaticFindObject=function(path) return found[path] end
FindFirstOf=function() return nil end
FindAllOf=function() return nil end
StaticConstructObject=function() return nil end
LoadAsset=function() return nil end
FName=function(s) return s end
FText=function(s) return s end
Key=setmetatable({},{__index=function(_,k) return k end})
ModifierKey=setmetatable({},{__index=function(_,k) return k end})
print=function() end
local randomseed=math.randomseed
math.randomseed=function() end

local Host=require('online.modes.sp.legacy.host')

-- Loads SP, puts a fake title in its widget cache and runs SP's queued timers a few rounds.
local function title(sbo)
    local n=#hooks
    local legacy=Host.start({folder=mods(sbo),off=function() return false end,log=function() end})
    assert(legacy.loaded==true,tostring(legacy.why))
    local env=legacy.env
    assert(env.RL_SBO.installed()==sbo,'RL_SBO.installed() is not '..tostring(sbo))
    local tb=widget('TextBlock_Menu',nil,4,'ShortCut')
    local slot=widget('WB_Lobby_Menu_Btn_ShortCut',{tb},sbo and 4 or 1) -- the value the old code wrote with SBO installed was 1
    local old=widget('WB_Lobby_Menu_Btn_TestMap',nil,4)
    local set=widget('WB_Lobby_Menu_Set',{slot,old})
    local lobby=widget('WB_Lobby',{set})
    lobby.WB_Lobby_Menu_Set=set
    found['/Game/Art/UI/Widget/Lobby/WB_Lobby_Menu_Slot.WB_Lobby_Menu_Slot_C']=widget('slot class')
    found['/Game/Art/UI/Widget/Lobby/WB_Lobby.WB_Lobby_C']=widget('lobby class')
    env.rlWCache.lobby=lobby
    for _=1,6 do
        for _,it in ipairs(env.RL_TQ) do it[1]=0 end
        env.RL_TQ_NEXT=0
        legacy.frame()
    end
    local hooked=false
    for i=n+1,#hooks do if hooks[i]:find('WB_Lobby_Menu_Slot_C:EventNotification',1,true) then hooked=true end end
    return slot,tb,old,hooked
end

-- a. Inside SBO while SP's check reads SBO as not installed: the ShortCut slot is still SBO's.
local slot,tb,old,hooked=title(false)
assert(#slot.calls==0,'SBO unread, slot written: '..table.concat(slot.calls,' | '))
assert(#tb.calls==0,'SBO unread, text written: '..table.concat(tb.calls,' | '))
assert(not hooked,'SBO unread: SP hooked the slot\'s EventNotification')
assert(old.vis==1,'SBO unread: Test Map shown')

-- b. With SBO installed: the ShortCut slot is SBO's.
slot,tb,old,hooked=title(true)
assert(#slot.calls==0,'SBO, slot written: '..table.concat(slot.calls,' | '))
assert(#tb.calls==0,'SBO, text written: '..table.concat(tb.calls,' | '))
assert(not hooked,'SBO: SP hooked the slot\'s EventNotification')
assert(old.vis==1 and old.calls[1]=='SetVisibility 1','SBO: Test Map not hidden')

math.randomseed=randomseed
say('online/modes/sp/legacy/title_test ok')
