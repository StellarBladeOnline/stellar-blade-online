-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Warp to Xion's function wheel entry: without the zSBO_Xion pak it asks nothing and says so, with it it asks sbo xion.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local E,T=require('world.maps.sboxion.ui.wheel'),require('ui.text')
local asked,entered,ver,online=nil,nil,nil,false
local e=E.new({run=function(n) asked=n; return true,'asked' end,gate=function() return ver,'no pak found' end,
    words=function() return T.en end,online=function() return online end,
    enter=function(n) entered=n; return true,'entered' end})
local ok,m,shown=e.run()
assert(ok==false and asked==nil and entered==nil and m:find('zSBO_Xion') and shown==T.en.xion.no_pak,
    'No pak: nothing asked, why said')
online=true; assert(e.run()==false and asked==nil and entered==nil,'No pak on the Online save: nothing either')
online=false; ver=3; assert(e.run()==true and asked=='xion' and entered==nil and e.title(T.en)==T.en.xion.wheel,
    'Coop: sbo xion')
asked=nil; online=true
assert(select(2,e.run())=='entered' and entered=='city' and asked==nil,'Online: the city arrival, no sbo xion (locked)')
-- The module lists its export, which the loader sets to the stub (a blank slot) when the module is off.
local listed=false
for _,x in ipairs(require('world.maps.sboxion.wiring').exports) do listed=listed or x=='sboxion_wheel' end
local STUB=require('main.loader').STUB
assert(listed and STUB.title(T.en)==nil and STUB.run()==nil,'Listed in its wiring; the stub is a blank slot')
print('sboxion_wheel_test ok')
