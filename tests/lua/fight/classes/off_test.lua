-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
local M=dofile('tests/lua/main/isolation.lua')('fight.classes')
-- The loader's stub stands for the class screen and the class tree: it answers nothing.
assert(M.class_tree_screen.is_open()==nil)
print('fight.classes_off_test ok')
