-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/targets.lua: the pool is larger while it is held, never smaller than the game's own, and gets
-- that value back once. It answers how much larger the pool got.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Targets=require('online.arrival.movie.targets')
local value,said=400,{}
local pc={}
local hold=Targets.new({unreal={controller=function() return pc end,find=function(p)
    assert(p=='/Script/Engine.Default__KismetSystemLibrary')
    return {GetConsoleVariableIntValue=function(_,n) assert(n=='r.RenderTargetPoolMin') return value end,
        ExecuteConsoleCommand=function(_,_,line,who)
            assert(who==pc) said[#said+1]=line value=tonumber(line:match('^r%.RenderTargetPoolMin (%d+)$'))
        end}
end}})
assert(hold(false)==0 and #said==0 and hold(true)==Targets.KEEP-400 and hold(true)==0)
assert(#said==1 and value==Targets.KEEP)
hold(false); hold(false); assert(#said==2 and value==400)
value=5000; assert(hold(true)==0 and value==5000); hold(false); assert(value==5000)
pc=nil; assert(not pcall(hold,true)); pc={}; hold(false); assert(value==5000,'nothing was held')
print('arrival targets_test ok')
