-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online entry's wiring (online/entry/wiring.lua) over the main fixture: entry_api's ready() once the sign-in holds
-- (the realm= line's signin=1) with the flow closed off the title; a 403 banned to a call of another caller of the API
-- client (here the play rules' GET /v1/rules) reaches the Online flow, which then holds the ban: ready() is false, so
-- the play rules, her outfit, Survival Protocol and online.notices ask nothing more.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M -- main.lua's state table, as main.lua hands it to the loader.
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
local api=M.entry_api
assert(type(api)=='table' and type(M.entry_card)=='function' and M.entry_card()==nil)
M.at_title=false
assert(api.ready()==false,'no sign-in yet')
status_text='realm=off signin=1\n'
assert(api.ready()==true,'the sign-in holds, no ban is known')
-- The play rules ask once the sign-in holds: the call the native part gets.
local before=#asked
M.entry.tick()
local n
for i=before+1,#asked do n=n or asked[i]:match('^entry api (%d+) GET /v1/rules$') end
assert(n,'the play rules asked the server')
link_files['sbo-entry-api.txt']='sbo-api '..n..' 403\n{"error":"banned","reason":"Speed hack"}'
M.entry.tick()
assert(api.ready()==false,'a 403 banned to any caller: the flow holds the ban')
assert(M.entry_card()==nil,'only a call of the flow counts for the sanction card')
print('online/entry wiring_test ok')
