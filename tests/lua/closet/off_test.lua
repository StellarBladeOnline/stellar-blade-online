-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
local M=dofile('tests/lua/main/isolation.lua')('closet')
assert(M.off_modules.closet and M.closet_open.shown()==nil,
    'closet off: its open answers nothing, so the SBO menu lists no Closet row')
assert(M.closet_equip.shown()==nil,'closet off: the Equipment page answers nothing, so the routes of main fall through')
assert(M.closet_online_look()==nil and M.closet_wear_look('c1',nil)==nil and M.closet_studio_look(nil)==nil
    and M.closet_online_character('c1')==nil,
    'closet off: the look exports answer nothing, so the select-screen branch sends no look and dresses nothing')
print('closet_off_test ok')
