-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/textures.lua: the textures give up what the render targets took, half of theirs at most, and
-- get the game's own value back once. Nothing changes when nothing was taken or when no limit is set.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Textures=require('online.arrival.movie.textures')
local value,said=4000,{}
local pc={}
local hold=Textures.new({unreal={controller=function() return pc end,find=function(p)
    assert(p=='/Script/Engine.Default__KismetSystemLibrary')
    return {GetConsoleVariableIntValue=function(_,n) assert(n=='r.Streaming.PoolSize') return value end,
        ExecuteConsoleCommand=function(_,_,line,who)
            assert(who==pc) said[#said+1]=line value=tonumber(line:match('^r%.Streaming%.PoolSize (%d+)$'))
        end}
end}})
hold(false,0); assert(#said==0); hold(true,1600); hold(true,1600); assert(#said==1 and value==2400)
hold(false,0); hold(false,0); assert(#said==2 and value==4000)
value=2001; hold(true,1600); assert(value==1000,'half stays'); hold(false,0); assert(value==2001)
hold(true,0); assert(value==2001 and #said==4,'nothing was taken'); hold(false,0); assert(#said==4)
value=-1; hold(true,1600); hold(false,0); assert(value==-1 and #said==4,'no limit is set')
value=3000; pc=nil; assert(not pcall(hold,true,1600)); pc={}; hold(false,0); assert(value==3000,'nothing was held')
print('arrival textures_test ok')
