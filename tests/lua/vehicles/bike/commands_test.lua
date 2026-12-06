-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- vehicles/bike/commands.lua: coop bike tune changes a riding value in solo and on the host of a Coop session; the
-- guest of a Coop session reads the values only (her decision of 2026-12-05). main/lock.lua refuses tune in Online.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local tuned={}
local guest=false
local c=require('vehicles.bike.commands').new({guest=function() return guest end,
    bike={tune=function(a,b) tuned[#tuned+1]={a,b}; return true,'tuned' end,toggle=function() return true end,
        status=function() return 'bike: status' end}})
assert(c.bike('tune','top','3000')==true and tuned[1][1]=='top','Solo: changed')
guest=true
local ok,why=c.bike('tune','top','2000')
assert(ok==false and why=='coop bike tune changes a riding value on the host of the Coop session only' and #tuned==1)
assert(c.bike('tune')==true and #tuned==2 and tuned[2][1]==nil,'The guest reads the values')
assert(c.bike()==true and c.bike('status')==true,'Her ride and its status stay open')
print('commands_test ok')
