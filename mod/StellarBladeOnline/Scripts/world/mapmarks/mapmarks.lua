-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/mapmarks/mapmarks.lua: the marks handed to the native part (native/src/world/mapmarks/mapmarks.h), which lets
-- SB's own map of Xion open in SBO Xion and gives it these icons. The status line
-- mapmarks=<why> open=<0|1> marks=<n> built=<n> says what it holds.
local Mapmarks={MAX=16,AGAIN=10} -- mapmarks.h's kMaxMarks; calls before a line the DLL did not take goes again.
local OFF='mapmarks off'
local function whole(v) return string.format('%d',math.floor(v+0.5)) end
-- o: ask(line) hands the native part a line, true when it was written; status() its status text, or nil.
function Mapmarks.new(o)
    local self={}
    local sent,calls=nil,0 -- The last line written and the calls since.
    -- The marks now, {{id=,at={X,Y,Z},followed=true or nil}}; {}: SB's map stays SB's. A line goes only when they change or the native part
    -- holds another number. Returns whether the map is SBO Xion's now: EVE is there.
    function self.want(list)
        local line=('\n'..(o.status() or '')):match('\nmapmarks=([^\r\n]*)') or ''
        local held=tonumber(line:match(' marks=(%d+)'))
        if not held or line:find('^off ') or line:find('^build ') or line:find('^fault ') then
            sent=nil
            return false
        end
        local words={}
        for i=1,math.min(#list,Mapmarks.MAX) do
            local p=list[i].at
            words[i]=list[i].id..':'..whole(p.X)..':'..whole(p.Y)..':'..whole(p.Z)..(list[i].followed and ':1' or '')
        end
        local ask=words[1] and 'mapmarks set '..table.concat(words,' ') or OFF
        calls=calls+1
        if ask~=sent and (sent or held>0 or ask~=OFF) or held~=#words and calls>=Mapmarks.AGAIN then
            if o.ask(ask) then sent,calls=ask,0 end
        end
        return line:find(' open=1',1,true)~=nil
    end
    return self
end
return Mapmarks
