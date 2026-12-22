-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The function wheel: its pages on the kit's wheel (ui/kit/wheel.lua, the runtime's M.wheel), held open by D-pad Right
-- (main/input.lua) or closet_key (main/keys.lua). Each slot is an entry of NAMES (M.menu_wheel, the runtime's own,
-- then the modules' M.gunmode_wheel, M.bike_wheel, M.mission_wheel, M.sboxion_wheel, M.camp_wheel, M.chat_wheel and
-- M.sp_wheel: {title=function(words) -> its name or nil, run=function(device) -> ok, message, shown}; device: 'pad'
-- or 'key', the wheel's opener; shown false: a refusal that says nothing). An entry that is absent, off (its stub gives
-- no title) or whose title raises gets no slot. While mission_wheel has a title (Leave mission, inside a mission), the
-- warps (sboxion_wheel, camp_wheel) get none either: Leave mission sits in their place, right before them in NAMES. More than 6 slots go on pages (ui/kit/wheel.lua's Wheel.pages:
-- 7 give 4 and 3). The release runs the entry pointed at, resolved again then: one gone since the open runs nothing. A
-- fight or a cutscene (guard) refuses the open and closes the open wheel. Refusals and the entries' shown words go on
-- screen. Logs functions: lines.
local T,Wheel=require('ui.text'),require('ui.kit.wheel')
local F={}
F.NAMES={'menu_wheel','gunmode_wheel','bike_wheel','mission_wheel','sboxion_wheel','camp_wheel','chat_wheel','sp_wheel'}
F.WARPS={sboxion_wheel=true,camp_wheel=true} -- No slot while mission_wheel has a title.
-- An entry's name in w's words, or nil: absent, off or raising.
local function title(e,w)
    if type(e)~='table' then return nil end
    local ok,t=pcall(e.title,w)
    return ok and type(t)=='string' and t or nil
end
-- Entry name's slot name in w's words, or nil: no title, or a warp while mission_wheel has one.
local function label(entry,name,w)
    if F.WARPS[name] and title(entry('mission_wheel'),w) then return nil end
    return title(entry(name),w)
end
-- The wheel's pages in w's words: the entries with a slot, NAMES in order, split by Wheel.pages.
function F.page(entry,w)
    local slots={}
    for _,name in ipairs(F.NAMES) do
        local t=label(entry,name,w)
        if t then slots[#slots+1]={id=name,label=t} end
    end
    return Wheel.pages({{title=w.functions.title,slots=slots}})
end
-- The SBO menu's entry (M.menu_wheel, main/ui.lua): menu_key's open (main/input.lua's M.open_menu: the lobby menu in
-- the SBO lobby world, the SBO menu on its Online tab elsewhere, its refusals reported and said) once the wheel gave
-- the input back (0.15 s after its release), within 1 s. tick runs each frame (main/frame.lua).
-- o: {open=function() -> menu_key's open, held=function() -> true while a screen holds the input, clock=function() -> s}.
function F.menu(o)
    local due
    local self={title=function(w) return w.row.menu end} -- The SBO menu row's own words.
    function self.run() due=o.clock()+1; return true,'the SBO menu opens on its Online tab',false end
    function self.tick()
        if not due or o.clock()<due and o.held() then return end
        due=nil
        o.open()
    end
    return self
end
F.FIGHT=1 -- Seconds between two fight reads (ui/kit/hub.lua's Hub.COMBAT): the read walks the actors.
-- read() at most once each s seconds of clock(); between, its last answer (true or false).
function F.every(s,read,clock)
    local at,last=-math.huge,false
    return function()
        local now=clock()
        if now>=at+s then at,last=now,read() and true or false end
        return last
    end
end
-- o: {wheel=function() -> M.wheel or nil, words=function() -> the player's words, entry=function(name) -> M[name],
-- guard=function() -> why the wheel must not open or stay open (a fight, a cutscene) or nil, log=function(line),
-- say=function(text, en)}.
function F.new(o)
    local self={}
    local open=false -- Our page is on the wheel (the emote wheel uses the same one).
    local function closed(why,id,device)
        open=false
        if not id then return o.log('functions: closed ('..tostring(why)..')') end
        local e=o.entry(id)
        if not label(o.entry,id,o.words()) then return o.log('functions: '..id..' is off') end
        local ran,ok,message,shown=pcall(e.run,device)
        if not ran then ok,message,shown=false,ok,nil end
        o.log('functions: '..id..' ('..tostring(why)..'): '..tostring(message))
        if shown then o.say(shown,message)
        elseif shown==nil and not ok then o.say(tostring(message),message) end
    end
    -- device: 'pad' (D-pad Right held) or 'key' (key: the F-key's number, 1 to 12, whose release plays).
    function self.press(device,key)
        local wheel=o.wheel()
        if not wheel or wheel.is_open() then return end
        local w=o.words()
        local why=o.guard()
        if why then
            o.log('functions: not opened: '..why)
            return o.say(w.functions.busy,T.en.functions.busy)
        end
        local ok,word,en=wheel.open({pages=F.page(o.entry,w),title=w.functions.title,device=device,key=key,
            dpad='right',guard=o.guard,closed=function(why,id) return closed(why,id,device) end})
        if ok then open=true; return end
        o.log('functions: not opened: '..tostring(en))
        o.say(w.functions[word] or tostring(en),T.en.functions[word] or en)
    end
    function self.is_open() return open end
    return self
end
return F
