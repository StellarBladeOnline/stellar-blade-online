// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight/classes/wheel/grenade.h: the status line's grenades and the guard of a choice.
#include "fight/classes/wheel/grenade.h"

#include <cassert>

using namespace sbo::class_wheel;

int main() {
  std::string items;
  add_item(items, 0, "Item_A_Grenade", 3);
  add_item(items, 1, "Item_B_Grenade", 0); // None carried.
  add_item(items, 2, "", 1);               // An unread name.
  add_item(items, 3, "Two words", 1);      // The line could not carry it.
  add_item(items, 4, "Item_C", 12);
  assert(items == "0:Item_A_Grenade:3,4:Item_C:12");
  assert(status_line("armed", 4, items) == "tool=armed sel=4 items=0:Item_A_Grenade:3,4:Item_C:12");
  assert(status_line("off", -1, "") == "tool=off sel=-1");
  // FUN_141e70cd0 is called only with a name of the list, a grenade left and a slot that has one.
  assert(may_pick(0, 1, 1, 1) && may_pick(4, 5, 2, 3));
  assert(!may_pick(-1, 5, 1, 1) && !may_pick(5, 5, 1, 1));
  assert(!may_pick(0, 0, 1, 1) && !may_pick(0, kMaxGrenades + 1, 1, 1));
  assert(!may_pick(0, 5, 0, 1) && !may_pick(0, 5, 1, 0));
  return 0;
}
