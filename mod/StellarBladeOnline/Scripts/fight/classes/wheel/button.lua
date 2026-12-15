-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wheel/button.lua: the grenade button, held, opens the class wheel. The native part takes the hold from
-- the game while Lua asks it ("tool on" with the player's buttons) and polls sbo_tool each frame
-- (native/src/fight/classes/wheel/hold.h). Lua asks it only where a tool may be used: anywhere else the button stays
-- the game's. Also the native part's list of the grenades carried, the choice of one and the locked enemy's distance.
local Keys=require('fight.classes.wheel.keys')
local Button={}
Button.SETTINGS=8 -- The pause menu's Settings tab: the buttons are read again once it was left.
-- Seconds without a poll after a wheel that did not open. The native part gives the button back after 0.5 s of them, so
-- for 2 s a hold opens the game's own wheel.
Button.REST=2.5
Button.AGAIN=5 -- Seconds between two reads of input settings that do not read.
-- The pad's buttons that SB's hint widget has a glyph for. The grenade action itself has none.
local ICONS={[0x0001]='UI_DPad_Up',[0x0002]='UI_DPad_Down',[0x0004]='UI_DPad_Left',[0x0008]='UI_DPad_Right'}
local POLL,LOCK={0,0,0,0,0},{} -- As many arguments as each export hands back at most.
for i=1,60 do LOCK[i]=0 end
-- o: native(name) a DLL export, or nil and why; ask(line) a request; status() the native status text; off() a why_ word
-- where no tool may be used, or nil; page() the pause menu's tab; open(device, held) the class wheel, true or false;
-- named(alias) a grenade's name in the player's language, or nil; clock() seconds; log(text).
function Button.new(o)
    local self={}
    local poll,poll_why=o.native('sbo_tool')
    local lock=o.native('sbo_tool_lock')
    if type(poll)~='function' then poll=nil end
    if type(lock)~='function' then lock=nil end
    if not poll then o.log('button: the grenade button stays the game\'s: no sbo_tool ('..tostring(poll_why)..')') end
    local keys,read_at,seen,said=nil,0,false,nil -- The buttons, the next read, the Settings tab seen, the last error.
    local sent,why=nil,nil -- The last request and why no tool may be used, as of the last tick.
    local down,rest=nil,0 -- The hold: true, false once released, nil when there is none or it was lost.
    local function held() return down end
    local function buttons()
        local now=o.clock()
        if keys or now<read_at then return keys end
        local ok,got=pcall(Keys.read)
        if ok then keys,said=got,nil; return keys end
        read_at=now+Button.AGAIN
        if said~=got then said=got; o.log('button: the input settings do not read: '..tostring(got)) end
    end
    -- Each 250 ms: the request for where EVE is.
    function self.tick()
        if not poll then return end
        local settings=o.page()==Button.SETTINGS
        if seen and not settings then keys=nil end
        seen,why=settings,o.off()
        -- Out of a coop save the title's own settings may change them.
        if why=='save' or why=='online' then keys=nil end
        local k=not why and buttons()
        local line=k and ('tool on %d %d %d'):format(k.pad,k.keys[1],k.keys[2]) or 'tool off'
        -- The native part starts off. After a Lua reload it may still be on.
        if sent==nil and line=='tool off' and not o.status():find('\ntool=armed ') then sent=line end
        if line~=sent and o.ask(line) then sent=line end
    end
    -- Each frame: the native part's word on the hold.
    function self.frame()
        if not poll or o.clock()<rest then return end
        local n=select('#',poll(table.unpack(POLL)))
        if n==1 or n==2 then
            down=true
            if not o.open(n==1 and 'pad' or 'key',held) then down,rest=nil,o.clock()+Button.REST end
        elseif n==4 then down=false
        elseif n==5 or n==0 and down then down=nil end -- Lost. A release stays one until the next hold.
    end
    -- The grenades carried: {{name=, count=, slot=}, ...}, or nil while the native part says none.
    function self.grenades()
        local items=o.status():match('\ntool=%a+ sel=%-?%d+ items=([^\r\n]*)')
        if not items then return nil end
        local out={}
        for slot,alias,count in items:gmatch('(%d+):([%w_]+):(%d+)') do
            out[#out+1]={name=o.named(alias) or alias,count=math.tointeger(tonumber(count)),
                slot=math.tointeger(tonumber(slot))}
        end
        return out
    end
    function self.grenade(slot) return o.ask('tool grenade '..slot) end
    -- Whether EVE is locked on to an enemy within metres.
    function self.locked(metres)
        local n=lock and select('#',lock(table.unpack(LOCK))) or 0
        return n>0 and n<=metres
    end
    -- The held button of a device, for the wheel's hint: the key's name, or SB's UI action (nil: no glyph known).
    function self.hint(device)
        if device=='key' then return {key=keys and keys.name} end
        return {icon=keys and ICONS[keys.pad]}
    end
    -- What holding the button does, for sbo class.
    function self.line()
        if not poll then return 'the game\'s (no native part)' end
        if why or not keys then return 'the game\'s ('..(why or 'not read yet')..')' end
        local no=#keys.no>0 and table.concat(keys.no,', ')..' cannot hold it' or nil
        if keys.pad==0 and keys.keys[1]==0 then return 'the game\'s ('..(no or 'no button is bound')..')' end
        local state=o.status():match('\ntool=(%a+)') or 'off'
        return (state=='armed' and 'opens the class wheel' or 'the game\'s (native part: '..state..')')
            ..(no and '; '..no or '')
    end
    return self
end
return Button
