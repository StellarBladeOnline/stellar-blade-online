-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.density's copy of tests/lua/online/modes/nightop/waves_test.lua's W.settle checks, on fight/density/settle.lua.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local settle=require('fight.density.settle')
local function near(a,b,what) assert(math.abs(a-b)<0.01,what..': '..a..' not '..b) end
local P0={X=1000,Y=2000,Z=390}
local spot={X=P0.X+1400,Y=P0.Y,Z=P0.Z+100}
local function bearing(p) return math.deg(math.atan(p.Y-P0.Y,p.X-P0.X)) end
-- A fake navmesh: floor(x,y) is the floor's Z there (nil: none), found within 5 m up or down of the point asked, or
-- 15 m in the tall box; wall is the metres from the start at which the walk towards the spot stops (nil: none). The
-- start stands 90 cm over the floor at P0.
local function fake_nav(floor,wall)
    return {project=function(p,tall)
            local z=floor(p.X,p.Y)
            return z and math.abs(z-p.Z)<=(tall and 1500 or 500) and {X=p.X,Y=p.Y,Z=z} or nil
        end,
        ray=function(a,b)
            local d=math.sqrt((b.X-a.X)^2+(b.Y-a.Y)^2)
            if not wall or d<=wall*100 then return false,{X=b.X,Y=b.Y,Z=b.Z} end
            local f=wall*100/d
            return true,{X=a.X+(b.X-a.X)*f,Y=a.Y+(b.Y-a.Y)*f,Z=a.Z}
        end}
end
local function flat() return P0.Z-90 end
local function out(p) return math.sqrt((p.X-P0.X)^2+(p.Y-P0.Y)^2) end
local at=assert(settle(P0,spot,fake_nav(flat)))
assert(at.X==spot.X and at.Y==spot.Y and at.Z==spot.Z,'Flat open floor: the spot itself')
at=assert(settle(P0,spot,fake_nav(function(x,y) return out({X=x,Y=y})<500 and P0.Z-90 or P0.Z+210 end)))
assert(at.Z==P0.Z+400,'Higher floor: '..at.Z)
at=assert(settle(P0,spot,fake_nav(function(x,y) return out({X=x,Y=y})<500 and P0.Z-90 or P0.Z+710 end)))
assert(at.Z==P0.Z+900,'A slope: '..at.Z)
at=assert(settle(P0,spot,fake_nav(flat,9)))
near(out(at),750,'1.5 m back from the wall')
near(bearing(at)-bearing(spot),0,'On the same bearing')
near(out(assert(settle(P0,spot,fake_nav(flat,6.5)))),500,'5 m kept')
local none,why,short=settle(P0,spot,fake_nav(flat,6.4))
assert(none==nil and why=='blocked',tostring(why))
near(out(short),490,'The point it would have had')
none,why,short=settle(P0,spot,fake_nav(flat,3.4))
assert(none==nil and why=='blocked' and short==nil,tostring(short))
none,why=settle(P0,spot,fake_nav(function(x,y) return out({X=x,Y=y})<500 and P0.Z-90 or nil end))
assert(none==nil and why=='no floor',tostring(why))
none,why=settle(P0,spot,fake_nav(function() return nil end))
assert(none==nil and why=='no navmesh under the start',tostring(why))
print('fight.density settle_test ok')
