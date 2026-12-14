// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight/classes/wheel/lock.h: the metres to the side of the locked enemy.
#include "fight/classes/wheel/lock.h"

#include <cassert>
#include <cmath>

using namespace sbo::class_wheel;

int main() {
  const float her[3] = {100, 200, 300}, at[3] = {100, 1700, 300}, near_by[3] = {100, 200, 320};
  assert(lock_metres(her, at, 0, 0) == 15);
  assert(lock_metres(her, at, 100, 200) == 14);          // The smaller radius is taken off.
  const float out[3] = {100, 1701, 300}, slope[3] = {100, 1100, 1500};
  assert(lock_metres(her, out, 0, 0) == 16);             // A centimetre too far is out of a 15 m tool's range.
  assert(lock_metres(her, slope, 0, 0) == 15);           // The height counts.
  assert(lock_metres(her, near_by, 100, 100) == 1);      // Never 0 for a lock.
  const float far_off[3] = {100, 6300, 300}, bad[3] = {NAN, 0, 0};
  assert(lock_metres(her, far_off, 0, 0) == 0 && lock_metres(her, bad, 0, 0) == 0);
  assert(alive(1) && alive(6) && !alive(0) && !alive(2) && !alive(5));
  return 0;
}
